defmodule SymphonyElixir.AgentBackend.Codex do
  @moduledoc """
  Agent backend that drives Codex in app-server (JSON-RPC 2.0 over stdio) mode.

  This is the original Symphony agent integration. It maintains a persistent
  subprocess across all turns in a worker run, communicating via a bidirectional
  JSON-RPC stream.

  ## Configuration

  Configure via the `codex:` section in WORKFLOW.md:

      agent_backend:
        kind: codex

      codex:
        command: codex app-server
        approval_policy: never
        thread_sandbox: workspace-write
  """

  @behaviour SymphonyElixir.AgentBackend

  alias SymphonyElixir.Codex.AppServer

  @impl SymphonyElixir.AgentBackend
  @spec start_session(Path.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def start_session(workspace, opts) do
    AppServer.start_session(workspace, opts)
  end

  @impl SymphonyElixir.AgentBackend
  @spec run_turn(map(), String.t(), map(), keyword()) ::
          {:ok, map(), map()} | {:error, term()}
  def run_turn(session, prompt, issue, opts) do
    case AppServer.run_turn(session, prompt, issue, opts) do
      {:ok, result} -> {:ok, result, session}
      {:error, reason} -> {:error, reason}
    end
  end

  @impl SymphonyElixir.AgentBackend
  @spec stop_session(map()) :: :ok
  def stop_session(session) do
    AppServer.stop_session(session)
  end
end
