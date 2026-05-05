defmodule SymphonyElixir.AgentBackend.Claude do
  @moduledoc """
  Agent backend for Claude Code CLI in headless mode.

  Each turn launches `claude -p "<prompt>" --output-format stream-json` as a
  one-shot subprocess in the per-issue workspace. The agent runs autonomously
  and exits when finished.

  ## Session resumption

  The first turn captures the `session_id` from Claude's NDJSON output. All
  subsequent turns in the same worker run pass `--resume <session_id>`, so
  Claude retains full conversation context across turns.

  ## Configuration

  In WORKFLOW.md front matter:

      agent_backend:
        kind: claude
        approval_mode: auto-approve     # sets --dangerously-skip-permissions
        claude:
          model: "claude-sonnet-4-20250514"
          allowed_tools:
            - Bash
            - Read
            - Write
            - Edit
            - Glob
            - Grep

  ## Environment

  Set `ANTHROPIC_API_KEY` (or configure Bedrock/Vertex with the appropriate
  env vars — see `USAGE.md`).
  """

  @behaviour SymphonyElixir.AgentBackend

  require Logger
  alias SymphonyElixir.{Config, PathSafety}

  @port_line_bytes 1_048_576
  @max_stream_log_bytes 1_000

  # ── Behaviour callbacks ────────────────────────────────────────────────────

  @impl SymphonyElixir.AgentBackend
  @spec start_session(Path.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def start_session(workspace, _opts) do
    with {:ok, canonical_workspace} <- validate_workspace(workspace) do
      {:ok,
       %{
         workspace: canonical_workspace,
         session_id: nil
       }}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec run_turn(map(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_turn(%{workspace: workspace, session_id: session_id} = session, prompt, issue, opts) do
    on_message = Keyword.get(opts, :on_message, &default_on_message/1)
    settings = Config.settings!()
    backend_cfg = Map.get(settings, :agent_backend, %{})
    claude_cfg = backend_cfg |> Map.get(:claude, %{})

    cmd_args = build_args(prompt, session_id, settings, claude_cfg)

    Logger.info(
      "Launching Claude turn for issue_id=#{issue.id} issue_identifier=#{issue.identifier} " <>
        "workspace=#{workspace} resume=#{not is_nil(session_id)}"
    )

    case launch_subprocess(workspace, cmd_args) do
      {:ok, port} ->
        metadata = port_metadata(port)

        emit(on_message, :session_started, %{session_id: session_id}, metadata)

        case stream_turn(port, on_message, settings, metadata) do
          {:ok, result} ->
            new_session_id = result[:session_id] || session_id
            Logger.info("Claude turn completed for issue_id=#{issue.id} session_id=#{new_session_id}")
            {:ok, Map.put(result, :session, %{session | session_id: new_session_id})}

          {:error, _} = err ->
            err
        end

      {:error, reason} ->
        Logger.error("Failed to launch Claude for issue_id=#{issue.id}: #{inspect(reason)}")
        emit(on_message, :startup_failed, %{reason: reason}, %{})
        {:error, reason}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec stop_session(map()) :: :ok
  def stop_session(_session), do: :ok

  # ── Command construction ───────────────────────────────────────────────────

  defp build_args(prompt, session_id, settings, claude_cfg) do
    base = [resolve_command(settings), "-p", prompt, "--output-format", "stream-json"]

    base
    |> maybe_add_resume(session_id)
    |> add_permission_flags(settings)
    |> add_tool_flags(claude_cfg)
    |> maybe_add_model(claude_cfg)
  end

  defp resolve_command(settings) do
    case settings.agent_backend.command do
      cmd when is_binary(cmd) and cmd != "" -> cmd
      _ -> "claude"
    end
  end

  defp maybe_add_resume(args, nil), do: args
  defp maybe_add_resume(args, session_id) when is_binary(session_id), do: args ++ ["--resume", session_id]

  defp add_permission_flags(args, settings) do
    mode = settings.agent_backend.approval_mode || "auto-approve"

    case mode do
      "auto-approve" -> args ++ ["--dangerously-skip-permissions"]
      "approve-edits" -> args ++ ["--allowedTools", default_tool_list()]
      _ -> args
    end
  end

  defp add_tool_flags(args, claude_cfg) do
    case Map.get(claude_cfg, :allowed_tools) || Map.get(claude_cfg, "allowed_tools") do
      tools when is_list(tools) and tools != [] ->
        # Only add if not already added via permission flags
        if "--allowedTools" in args do
          # Replace the default list with the configured one
          replace_allowed_tools(args, Enum.join(tools, ","))
        else
          args ++ ["--allowedTools", Enum.join(tools, ",")]
        end

      _ ->
        args
    end
  end

  defp replace_allowed_tools(args, tools_string) do
    idx = Enum.find_index(args, &(&1 == "--allowedTools"))

    if idx do
      args
      |> List.replace_at(idx + 1, tools_string)
    else
      args
    end
  end

  defp maybe_add_model(args, claude_cfg) do
    case Map.get(claude_cfg, :model) || Map.get(claude_cfg, "model") do
      model when is_binary(model) and model != "" -> args ++ ["--model", model]
      _ -> args
    end
  end

  defp default_tool_list do
    "Bash,Read,Write,Edit,Glob,Grep"
  end

  # ── Process launching ──────────────────────────────────────────────────────

  defp launch_subprocess(workspace, [executable | args]) do
    resolved = System.find_executable(executable)

    if is_nil(resolved) do
      {:error, {:agent_not_found, executable}}
    else
      port =
        Port.open(
          {:spawn_executable, String.to_charlist(resolved)},
          [
            :binary,
            :exit_status,
            :stderr_to_stdout,
            args: Enum.map(args, &String.to_charlist/1),
            cd: String.to_charlist(workspace),
            line: @port_line_bytes
          ]
        )

      {:ok, port}
    end
  end

  # ── NDJSON stream processing ───────────────────────────────────────────────

  defp stream_turn(port, on_message, settings, metadata) do
    timeout_ms = settings.agent_backend.timeout_ms || settings.codex.turn_timeout_ms
    receive_loop(port, on_message, timeout_ms, "", metadata, %{session_id: nil})
  end

  defp receive_loop(port, on_message, timeout_ms, pending_line, metadata, acc) do
    receive do
      {^port, {:data, {:eol, chunk}}} ->
        line = pending_line <> to_string(chunk)
        handle_line(port, on_message, line, timeout_ms, metadata, acc)

      {^port, {:data, {:noeol, chunk}}} ->
        receive_loop(port, on_message, timeout_ms, pending_line <> to_string(chunk), metadata, acc)

      {^port, {:exit_status, 0}} ->
        {:ok, Map.put(acc, :result, :turn_completed)}

      {^port, {:exit_status, status}} ->
        {:error, {:port_exit, status}}
    after
      timeout_ms ->
        stop_port(port)
        {:error, :turn_timeout}
    end
  end

  defp handle_line(port, on_message, line, timeout_ms, metadata, acc) do
    case Jason.decode(line) do
      {:ok, payload} ->
        {event, new_acc} = classify_event(payload, acc)

        if event do
          emit(on_message, event, %{payload: payload, raw: line}, metadata)
        end

        case event do
          :turn_completed ->
            stop_port(port)
            {:ok, Map.put(new_acc, :result, :turn_completed)}

          :turn_failed ->
            stop_port(port)
            {:error, {:turn_failed, payload}}

          _ ->
            receive_loop(port, on_message, timeout_ms, "", metadata, new_acc)
        end

      {:error, _} ->
        log_non_json_line(line)
        receive_loop(port, on_message, timeout_ms, "", metadata, acc)
    end
  end

  # Maps Claude Code NDJSON event types to Symphony's normalized events.
  # Claude stream-json emits objects with a "type" field.
  defp classify_event(%{"type" => "system", "subtype" => "init", "session_id" => sid}, acc) do
    {:session_started, Map.put(acc, :session_id, sid)}
  end

  defp classify_event(%{"type" => "result", "subtype" => "success"}, acc) do
    {:turn_completed, acc}
  end

  defp classify_event(%{"type" => "result", "subtype" => "error_max_turns"}, acc) do
    {:turn_completed, acc}
  end

  defp classify_event(%{"type" => "result"} = payload, acc) do
    is_error = Map.get(payload, "is_error", false)
    if is_error, do: {:turn_failed, acc}, else: {:turn_completed, acc}
  end

  defp classify_event(%{"type" => "assistant"}, acc) do
    {:notification, acc}
  end

  defp classify_event(%{"type" => "tool_use"}, acc) do
    {:notification, acc}
  end

  defp classify_event(%{"type" => "tool_result"}, acc) do
    {:notification, acc}
  end

  defp classify_event(_payload, acc) do
    {nil, acc}
  end

  # ── Helpers ────────────────────────────────────────────────────────────────

  defp validate_workspace(workspace) when is_binary(workspace) do
    expanded = Path.expand(workspace)
    expanded_root = Path.expand(Config.settings!().workspace.root)

    with {:ok, canonical_workspace} <- PathSafety.canonicalize(expanded),
         {:ok, canonical_root} <- PathSafety.canonicalize(expanded_root) do
      canonical_root_prefix = canonical_root <> "/"

      cond do
        canonical_workspace == canonical_root ->
          {:error, {:invalid_workspace_cwd, :workspace_root, canonical_workspace}}

        String.starts_with?(canonical_workspace <> "/", canonical_root_prefix) ->
          {:ok, canonical_workspace}

        true ->
          {:error, {:invalid_workspace_cwd, :outside_workspace_root, canonical_workspace, canonical_root}}
      end
    else
      {:error, {:path_canonicalize_failed, path, reason}} ->
        {:error, {:invalid_workspace_cwd, :path_unreadable, path, reason}}
    end
  end

  defp port_metadata(port) when is_port(port) do
    case :erlang.port_info(port, :os_pid) do
      {:os_pid, os_pid} -> %{codex_app_server_pid: to_string(os_pid)}
      _ -> %{}
    end
  end

  defp emit(on_message, event, details, metadata) when is_function(on_message, 1) do
    message =
      metadata
      |> Map.merge(details)
      |> Map.put(:event, event)
      |> Map.put(:timestamp, DateTime.utc_now())

    on_message.(message)
  end

  defp stop_port(port) when is_port(port) do
    case :erlang.port_info(port) do
      :undefined ->
        :ok

      _ ->
        try do
          Port.close(port)
          :ok
        rescue
          ArgumentError -> :ok
        end
    end
  end

  defp log_non_json_line(line) do
    text = line |> String.trim() |> String.slice(0, @max_stream_log_bytes)

    if text != "" do
      if String.match?(text, ~r/\b(error|warn|warning|failed|fatal|panic|exception)\b/i) do
        Logger.warning("Claude stream output: #{text}")
      else
        Logger.debug("Claude stream output: #{text}")
      end
    end
  end

  defp default_on_message(_), do: :ok
end
