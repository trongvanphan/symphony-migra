defmodule SymphonyElixir.AgentBackend do
  @moduledoc """
  Behaviour for coding agent backends.

  Each backend wraps a specific coding agent CLI/protocol into a common
  session-lifecycle interface that the AgentRunner drives.

  ## Session Model

  All backends implement three callbacks:

    - `start_session/2` — prepare any state needed before turns begin; for
      one-shot backends (Claude, Copilot, OpenCode) this stores workspace path
      and config only — no subprocess is launched yet.
    - `run_turn/4` — execute one agent turn for the given prompt and issue.
      The backend launches a subprocess (or sends a JSON-RPC request for Codex),
      streams events back via the `on_message` callback, and returns
      `{:ok, turn_result}` or `{:error, reason}`.
    - `stop_session/1` — tear down any lingering subprocess or state.

  ## Backend Registry

  Use `backend_module/1` to look up the module for a given `kind` string.
  """

  @type session :: map()
  @type turn_result :: {:ok, map()} | {:error, term()}
  @type on_message :: (map() -> :ok)

  @doc """
  Initialize a session in the given workspace directory.
  Returns `{:ok, session}` on success.
  """
  @callback start_session(workspace :: Path.t(), opts :: keyword()) ::
              {:ok, session()} | {:error, term()}

  @doc """
  Run one agent turn with the given prompt and issue context.
  Calls `opts[:on_message]` for each structured event emitted by the agent.
  Returns `{:ok, turn_result}` on success, `{:error, reason}` on failure.
  """
  @callback run_turn(session(), prompt :: String.t(), issue :: map(), opts :: keyword()) ::
              turn_result()

  @doc """
  Tear down the session and any running subprocesses.
  Always returns `:ok` — errors are logged and suppressed.
  """
  @callback stop_session(session()) :: :ok

  @doc """
  Returns the backend module for the given `kind` string.
  Returns `{:error, :unsupported_backend}` for unknown kinds.
  """
  @spec backend_module(String.t()) :: module() | {:error, :unsupported_backend}
  def backend_module("codex"), do: SymphonyElixir.AgentBackend.Codex
  def backend_module("claude"), do: SymphonyElixir.AgentBackend.Claude
  def backend_module("copilot"), do: SymphonyElixir.AgentBackend.Copilot
  def backend_module("opencode"), do: SymphonyElixir.AgentBackend.OpenCode
  def backend_module(_), do: {:error, :unsupported_backend}

  @doc """
  Returns the list of supported backend kind strings.
  """
  @spec supported_kinds() :: [String.t()]
  def supported_kinds, do: ["codex", "claude", "copilot", "opencode"]
end
