defmodule SymphonyElixir.AgentBackend.Copilot do
  @moduledoc """
  Agent backend for GitHub Copilot CLI in headless mode.

  Each turn launches `copilot -p "<prompt>" -s --no-ask-user` as a one-shot
  subprocess in the per-issue workspace. The agent runs autonomously and exits
  when finished.

  ## Authentication

  GitHub Copilot CLI uses OAuth. Authenticate on a machine with browser access
  via `copilot auth` and transfer the credentials to your server environment.

  ## Configuration

  In WORKFLOW.md front matter:

      agent_backend:
        kind: copilot
        approval_mode: auto-approve     # sets --allow-all
        copilot:
          model: "gpt-4o"
          silent: true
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
    copilot_cfg = backend_cfg |> Map.get(:copilot, %{})

    cmd_args = build_args(prompt, settings, copilot_cfg)

    Logger.info(
      "Launching Copilot turn for issue_id=#{issue.id} issue_identifier=#{issue.identifier} " <>
        "workspace=#{workspace}"
    )

    case launch_subprocess(workspace, cmd_args) do
      {:ok, port} ->
        metadata = port_metadata(port)
        emit(on_message, :session_started, %{}, metadata)

        case stream_turn(port, on_message, settings, metadata) do
          {:ok, result} ->
            Logger.info("Copilot turn completed for issue_id=#{issue.id}")
            {:ok, result}

          {:error, _} = err ->
            err
        end

      {:error, reason} ->
        Logger.error("Failed to launch Copilot for issue_id=#{issue.id}: #{inspect(reason)}")
        emit(on_message, :startup_failed, %{reason: reason}, %{})
        {:error, reason}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec stop_session(map()) :: :ok
  def stop_session(_session), do: :ok

  # ── Command construction ───────────────────────────────────────────────────

  defp build_args(prompt, settings, copilot_cfg) do
    executable = resolve_command(settings)
    base = [executable, "-p", prompt]

    base
    |> maybe_add_silent(copilot_cfg)
    |> add_no_ask_user()
    |> add_permission_flags(settings)
    |> maybe_add_model(copilot_cfg)
  end

  defp resolve_command(settings) do
    case settings.agent_backend.command do
      cmd when is_binary(cmd) and cmd != "" -> cmd
      _ -> "copilot"
    end
  end

  defp maybe_add_silent(args, copilot_cfg) do
    silent = Map.get(copilot_cfg, :silent) || Map.get(copilot_cfg, "silent")
    if silent != false, do: args ++ ["-s"], else: args
  end

  defp add_no_ask_user(args), do: args ++ ["--no-ask-user"]

  defp add_permission_flags(args, settings) do
    mode = settings.agent_backend.approval_mode || "auto-approve"

    case mode do
      "auto-approve" -> args ++ ["--allow-all"]
      "approve-edits" -> args ++ ["--allow-tool=file", "--allow-tool=shell"]
      _ -> args
    end
  end

  defp maybe_add_model(args, copilot_cfg) do
    case Map.get(copilot_cfg, :model) || Map.get(copilot_cfg, "model") do
      model when is_binary(model) and model != "" -> args ++ ["--model", model]
      _ -> args
    end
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

  # ── Stream processing ──────────────────────────────────────────────────────

  defp stream_turn(port, on_message, settings, metadata) do
    timeout_ms = settings.agent_backend.timeout_ms || settings.codex.turn_timeout_ms
    receive_loop(port, on_message, timeout_ms, "", metadata)
  end

  defp receive_loop(port, on_message, timeout_ms, pending_line, metadata) do
    receive do
      {^port, {:data, {:eol, chunk}}} ->
        line = pending_line <> to_string(chunk)
        log_output_line(line)
        emit(on_message, :notification, %{raw: line}, metadata)
        receive_loop(port, on_message, timeout_ms, "", metadata)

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
        Logger.warning("Copilot output: #{text}")
      else
        Logger.debug("Copilot output: #{text}")
      end
    end
  end

  defp default_on_message(_), do: :ok
end
