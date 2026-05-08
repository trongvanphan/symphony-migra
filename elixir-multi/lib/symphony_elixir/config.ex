defmodule SymphonyElixir.Config do
  @moduledoc """
  Runtime configuration loaded from `WORKFLOW.md`.
  """

  alias SymphonyElixir.Config.Schema
  alias SymphonyElixir.Workflow

  @default_prompt_template """
  You are working on a Linear issue.

  Identifier: {{ issue.identifier }}
  Title: {{ issue.title }}

  Body:
  {% if issue.description %}
  {{ issue.description }}
  {% else %}
  No description provided.
  {% endif %}
  """

  @spec settings() :: {:ok, Schema.t()} | {:error, term()}
  def settings do
    case Workflow.current() do
      {:ok, %{config: config}} when is_map(config) ->
        with {:ok, parsed} <- Schema.parse(config) do
          {:ok, apply_runtime_overrides(parsed)}
        end

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec settings!() :: Schema.t()
  def settings! do
    case settings() do
      {:ok, settings} ->
        settings

      {:error, reason} ->
        raise ArgumentError, message: format_config_error(reason)
    end
  end

  @spec max_concurrent_agents_for_state(term()) :: pos_integer()
  def max_concurrent_agents_for_state(state_name) when is_binary(state_name) do
    config = settings!()

    Map.get(
      config.agent.max_concurrent_agents_by_state,
      Schema.normalize_issue_state(state_name),
      config.agent.max_concurrent_agents
    )
  end

  def max_concurrent_agents_for_state(_state_name), do: settings!().agent.max_concurrent_agents

  @doc """
  Returns the agent backend module for the currently configured `agent_backend.kind`.

  May be overridden in tests via `Application.put_env(:symphony_multi, :backend_module_override, MyModule)`.
  """
  @spec backend_module() :: module()
  def backend_module do
    case Application.get_env(:symphony_multi, :backend_module_override) do
      module when is_atom(module) and not is_nil(module) ->
        module

      _ ->
        kind = settings!().agent_backend.kind || "claude"
        SymphonyElixir.AgentBackend.backend_module(kind)
    end
  end

  @type codex_runtime_settings :: %{
          approval_policy: String.t() | map(),
          thread_sandbox: String.t(),
          turn_sandbox_policy: map()
        }

  @doc """
  Returns Codex app-server policy settings (approval_policy, thread_sandbox,
  turn_sandbox_policy) resolved for the given workspace.

  Only relevant when `agent_backend.kind == "codex"`.
  """
  @spec codex_runtime_settings(Path.t() | nil, keyword()) ::
          {:ok, codex_runtime_settings()} | {:error, term()}
  def codex_runtime_settings(workspace \\ nil, opts \\ []) do
    with {:ok, settings} <- settings() do
      with {:ok, turn_sandbox_policy} <-
             Schema.resolve_runtime_turn_sandbox_policy(settings, workspace, opts) do
        {:ok,
         %{
           approval_policy: settings.codex.approval_policy,
           thread_sandbox: settings.codex.thread_sandbox,
           turn_sandbox_policy: turn_sandbox_policy
         }}
      end
    end
  end

  @doc """
  Returns the effective stall timeout in milliseconds for the active backend.

  For the `codex` backend, uses `codex.stall_timeout_ms`.
  For all other backends, uses `agent_backend.stall_timeout_ms`.
  """
  @spec stall_timeout_ms() :: non_neg_integer()
  def stall_timeout_ms do
    s = settings!()

    case s.agent_backend.kind do
      "codex" -> s.codex.stall_timeout_ms
      _ -> s.agent_backend.stall_timeout_ms
    end
  end

  @spec workflow_prompt() :: String.t()
  def workflow_prompt do
    case Workflow.current() do
      {:ok, %{prompt_template: prompt}} ->
        if String.trim(prompt) == "", do: @default_prompt_template, else: prompt

      _ ->
        @default_prompt_template
    end
  end

  @spec server_port() :: non_neg_integer() | nil
  def server_port do
    case Application.get_env(:symphony_multi, :server_port_override) do
      port when is_integer(port) and port >= 0 -> port
      _ -> settings!().server.port
    end
  end

  @spec validate!() :: :ok | {:error, term()}
  def validate! do
    with {:ok, settings} <- settings() do
      validate_semantics(settings)
    end
  end

  @spec set_runtime_overrides(map()) :: :ok
  def set_runtime_overrides(overrides) when is_map(overrides) do
    Application.put_env(:symphony_multi, :workflow_runtime_overrides, overrides)
    :ok
  end

  @spec clear_runtime_overrides() :: :ok
  def clear_runtime_overrides do
    Application.delete_env(:symphony_multi, :workflow_runtime_overrides)
    :ok
  end

  defp validate_semantics(settings) do
    cond do
      is_nil(settings.tracker.kind) ->
        {:error, :missing_tracker_kind}

      settings.tracker.kind not in ["linear", "memory"] ->
        {:error, {:unsupported_tracker_kind, settings.tracker.kind}}

      settings.tracker.kind == "linear" and not is_binary(settings.tracker.api_key) ->
        {:error, :missing_linear_api_token}

      settings.tracker.kind == "linear" and not is_binary(settings.tracker.project_slug) ->
        {:error, :missing_linear_project_slug}

      SymphonyElixir.AgentBackend.backend_module(settings.agent_backend.kind) ==
          {:error, :unsupported_backend} ->
        {:error, {:unsupported_backend_kind, settings.agent_backend.kind}}

      true ->
        :ok
    end
  end

  defp format_config_error(reason) do
    case reason do
      {:invalid_workflow_config, message} ->
        "Invalid WORKFLOW.md config: #{message}"

      {:missing_workflow_file, path, raw_reason} ->
        "Missing WORKFLOW.md at #{path}: #{inspect(raw_reason)}"

      {:workflow_parse_error, raw_reason} ->
        "Failed to parse WORKFLOW.md: #{inspect(raw_reason)}"

      :workflow_front_matter_not_a_map ->
        "Failed to parse WORKFLOW.md: workflow front matter must decode to a map"

      other ->
        "Invalid WORKFLOW.md config: #{inspect(other)}"
    end
  end

  defp apply_runtime_overrides(settings) do
    overrides = Application.get_env(:symphony_multi, :workflow_runtime_overrides, %{})
    apply_auto_review_overrides(settings, Map.get(overrides, :auto_review, %{}))
  end

  defp apply_auto_review_overrides(settings, overrides) when map_size(overrides) == 0, do: settings

  defp apply_auto_review_overrides(settings, overrides) do
    auto_review =
      settings.auto_review
      |> maybe_override(:enabled, overrides)
      |> maybe_override(:model, overrides)
      |> maybe_override(:thinking, overrides)

    %{settings | auto_review: auto_review}
  end

  defp maybe_override(struct, key, overrides) do
    case Map.fetch(overrides, key) do
      {:ok, value} -> Map.put(struct, key, value)
      :error -> struct
    end
  end
end
