defmodule SymphonyElixir.AgentBackend.OpenCode do
  @moduledoc """
  Agent backend for OpenCode (SST) CLI in headless mode.

  Each turn launches `opencode run "<prompt>"` as a one-shot subprocess in the
  per-issue workspace. The agent runs autonomously in non-interactive mode,
  auto-approving tool calls, and exits when finished.

  ## Configuration

  In WORKFLOW.md front matter:

      agent_backend:
        kind: opencode       # this is the default if agent_backend: is omitted
        opencode:
          model: "anthropic/claude-sonnet-4-20250514"
          output_format: "json"

  ## Environment

  Set the API key for your chosen model provider:

  - `ANTHROPIC_API_KEY` for Anthropic models
  - `OPENAI_API_KEY` for OpenAI models
  - `GOOGLE_API_KEY` for Google models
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
      {:ok, %{workspace: canonical_workspace}}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec run_turn(map(), String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def run_turn(%{workspace: workspace} = _session, prompt, issue, opts) do
    on_message = Keyword.get(opts, :on_message, &default_on_message/1)
    settings = Config.settings!()
    backend_cfg = Map.get(settings, :agent_backend, %{})
    opencode_cfg = backend_cfg |> Map.get(:opencode, %{})

    cmd_args = build_args(prompt, settings, opencode_cfg)

    Logger.info(
      "Launching OpenCode turn for issue_id=#{issue.id} issue_identifier=#{issue.identifier} " <>
        "workspace=#{workspace}"
    )

    case launch_subprocess(workspace, cmd_args) do
      {:ok, port} ->
        metadata = port_metadata(port)
        emit(on_message, :session_started, %{}, metadata)

        case stream_turn(port, on_message, settings, metadata) do
          {:ok, result} ->
            Logger.info("OpenCode turn completed for issue_id=#{issue.id}")
            {:ok, result}

          {:error, _} = err ->
            err
        end

      {:error, reason} ->
        Logger.error("Failed to launch OpenCode for issue_id=#{issue.id}: #{inspect(reason)}")
        emit(on_message, :startup_failed, %{reason: reason}, %{})
        {:error, reason}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec stop_session(map()) :: :ok
  def stop_session(_session), do: :ok

  # ── Command construction ───────────────────────────────────────────────────

  defp build_args(prompt, settings, opencode_cfg) do
    executable = resolve_command(settings)
    base = [executable, "run", prompt]

    base
    |> add_permission_flags(settings)
    |> maybe_add_model(opencode_cfg)
    |> maybe_add_output_format(opencode_cfg)
  end

  defp resolve_command(settings) do
    case settings.agent_backend.command do
      cmd when is_binary(cmd) and cmd != "" -> cmd
      _ -> "opencode"
    end
  end

  defp maybe_add_model(args, opencode_cfg) do
    case Map.get(opencode_cfg, :model) || Map.get(opencode_cfg, "model") do
      model when is_binary(model) and model != "" -> args ++ ["--model", model]
      _ -> args
    end
  end

  defp maybe_add_output_format(args, opencode_cfg) do
    case Map.get(opencode_cfg, :output_format) || Map.get(opencode_cfg, "output_format") do
      fmt when is_binary(fmt) and fmt != "" -> args ++ ["--format", fmt]
      _ -> args
    end
  end

  defp add_permission_flags(args, settings) do
    mode = settings.agent_backend.approval_mode || "auto-approve"

    case mode do
      "auto-approve" -> args ++ ["--dangerously-skip-permissions"]
      _ -> args
    end
  end

  # ── Process launching ──────────────────────────────────────────────────────

  defp launch_subprocess(workspace, [executable | args]) do
    resolved = System.find_executable(executable)

    if is_nil(resolved) do
      {:error, {:agent_not_found, executable}}
    else
      cmd_string =
        [executable | args]
        |> Enum.map(fn arg ->
          if String.contains?(arg, " ") or String.contains?(arg, "\n") do
            "'" <> String.replace(arg, "'", "'\\''") <> "'"
          else
            arg
          end
        end)
        |> Enum.join(" ")

      Logger.info("Executing OpenCode command:\n#{cmd_string}\nin workspace: #{workspace}")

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

  # ── Stream processing ──────────────────────────────────────────────────────

  defp stream_turn(port, on_message, settings, metadata) do
    timeout_ms = settings.agent_backend.timeout_ms || settings.codex.turn_timeout_ms
    receive_loop(port, on_message, timeout_ms, "", metadata)
  end

  defp receive_loop(port, on_message, timeout_ms, pending_line, metadata) do
    receive do
      {^port, {:data, {:eol, chunk}}} ->
        line = pending_line <> to_string(chunk)
        handle_line(port, on_message, line, timeout_ms, metadata)

      {^port, {:data, {:noeol, chunk}}} ->
        receive_loop(port, on_message, timeout_ms, pending_line <> to_string(chunk), metadata)

      {^port, {:exit_status, 0}} ->
        emit(on_message, :turn_completed, %{result: :turn_completed}, metadata)
        {:ok, %{result: :turn_completed}}

      {^port, {:exit_status, status}} ->
        emit(on_message, :turn_failed, %{exit_status: status}, metadata)
        {:error, {:port_exit, status}}
    after
      timeout_ms ->
        stop_port(port)
        {:error, :turn_timeout}
    end
  end

  defp handle_line(port, on_message, line, timeout_ms, metadata) do
    # Try to parse as JSON first; fall back to plain text notification
    case Jason.decode(line) do
      {:ok, payload} ->
        emit(on_message, :notification, %{payload: payload}, metadata)

        # OpenCode may emit a final result JSON with an "error" key
        if Map.has_key?(payload, "error") do
          stop_port(port)
          emit(on_message, :turn_failed, %{payload: payload}, metadata)
          {:error, {:turn_failed, payload}}
        else
          receive_loop(port, on_message, timeout_ms, "", metadata)
        end

      {:error, _} ->
        log_output_line(line)
        emit(on_message, :notification, %{raw: line}, metadata)
        receive_loop(port, on_message, timeout_ms, "", metadata)
    end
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

  defp log_output_line(line) do
    text = line |> String.trim() |> String.slice(0, @max_stream_log_bytes)

    if text != "" do
      if String.match?(text, ~r/\b(error|warn|warning|failed|fatal|panic|exception)\b/i) do
        Logger.warning("OpenCode output: #{text}")
      else
        Logger.debug("OpenCode output: #{text}")
      end
    end
  end

  defp default_on_message(_), do: :ok
end
