defmodule SymphonyElixir.Preflight do
  @moduledoc """
  Pre-flight validation for Symphony Multi.

  Checks that the configured agent backend CLI is available on PATH
  before starting the orchestrator.
  """

  alias SymphonyElixir.Config

  @known_models MapSet.new([
                  "claude-opus-4-5",
                  "claude-sonnet-4-5",
                  "claude-haiku-4-5",
                  "claude-opus-4-20250514",
                  "claude-sonnet-4-20250514",
                  "claude-haiku-3-5-20241022",
                  "claude-opus-3-5-20241022",
                  "claude-3-7-sonnet-20250219",
                  "gpt-4o",
                  "gpt-4o-mini",
                  "gpt-4-turbo",
                  "o1",
                  "o1-mini",
                  "o3",
                  "o3-mini",
                  "gemini-2.5-pro",
                  "gemini-2.5-flash",
                  "anthropic/claude-sonnet-4-20250514",
                  "anthropic/claude-opus-4-20250514",
                  "openai/gpt-4o",
                  "openai/o3"
                ])

  @spec validate_workflow() :: :ok | {:error, String.t()}
  def validate_workflow do
    case Config.settings() do
      {:ok, settings} -> validate_backend_cli(settings)
      {:error, reason} -> {:error, "Workflow validation failed: #{inspect(reason)}"}
    end
  end

  @spec available_model_ids(String.t()) :: {:ok, MapSet.t(String.t())} | {:error, term()}
  def available_model_ids(_command) do
    {:ok, @known_models}
  end

  defp validate_backend_cli(settings) do
    executable = backend_executable(settings)

    if is_nil(System.find_executable(executable)) do
      {:error,
       "Backend CLI not found: #{executable}. Install it and ensure it is on PATH. " <>
         "For Claude: https://claude.ai/download, Copilot: `npm install -g @github/copilot-cli`, " <>
         "OpenCode: https://opencode.ai"}
    else
      :ok
    end
  end

  defp backend_executable(settings) do
    kind = settings.agent_backend.kind || "claude"
    command = settings.agent_backend.command

    cond do
      is_binary(command) and command != "" -> command
      kind == "codex" -> "bash"
      kind == "copilot" -> "copilot"
      kind == "opencode" -> "opencode"
      true -> "claude"
    end
  end
end
