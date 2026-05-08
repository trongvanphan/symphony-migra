defmodule SymphonyElixir.AgentBackend do
  @moduledoc """
  Behaviour for agent runtime backends.

  Implementations wrap a specific coding agent CLI or protocol into a common
  session-lifecycle interface that AgentRunner drives.

  Supported backends: `claude`, `copilot`, `opencode`, `codex`.
  """

  @doc """
  Start a new agent session in the given workspace.

  Returns an opaque session map that must be passed to `run_turn/4` and `stop_session/1`.
  """
  @callback start_session(workspace :: Path.t(), opts :: keyword()) ::
              {:ok, session :: map()} | {:error, term()}

  @doc """
  Execute a single turn (prompt) within an existing session.

  The `session` is the map returned by `start_session/2`.
  The `prompt` is the rendered workflow prompt string.
  The `issue` is the Linear issue map (used for context/logging).
  Options may include an `:on_message` callback for streaming updates.

  Returns `{:ok, result, updated_session}` where `updated_session` carries
  any state changes (e.g., session_id on first Claude turn) that must be
  threaded into the next continuation turn.
  """
  @callback run_turn(session :: map(), prompt :: String.t(), issue :: map(), opts :: keyword()) ::
              {:ok, result :: map(), updated_session :: map()} | {:error, term()}

  @doc """
  Stop a session and release its resources.

  Must be safe to call even if the session has already stopped.
  """
  @callback stop_session(session :: map()) :: :ok

  @doc """
  Returns the backend module for the given `kind` string.

  Returns `{:error, :unsupported_backend}` for unknown kinds.
  """
  @spec backend_module(String.t()) :: module() | {:error, :unsupported_backend}
  def backend_module("claude"), do: SymphonyElixir.AgentBackend.Claude
  def backend_module("copilot"), do: SymphonyElixir.AgentBackend.Copilot
  def backend_module("opencode"), do: SymphonyElixir.AgentBackend.OpenCode
  def backend_module("codex"), do: SymphonyElixir.AgentBackend.Codex
  def backend_module(_), do: {:error, :unsupported_backend}

  @doc """
  Returns the list of supported backend kind strings.
  """
  @spec supported_kinds() :: [String.t()]
  def supported_kinds, do: ["claude", "copilot", "opencode", "codex"]
end
