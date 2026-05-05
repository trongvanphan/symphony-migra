# Symphony Usage Guide — Multi-Agent Backend Support

Symphony is an autonomous orchestration daemon that polls Linear for work items, creates isolated
per-issue workspaces, and delegates coding tasks to a **pluggable agent backend**. This guide covers
how to configure and run Symphony with any of the supported agent backends.

## Supported Agent Backends

| Backend | Kind | CLI Command | Protocol |
|---------|------|-------------|----------|
| **OpenCode** (default) | `opencode` | `opencode run "<prompt>"` | One-shot subprocess, JSON output |
| **Claude Code** | `claude` | `claude -p "<prompt>" --output-format stream-json` | One-shot subprocess, NDJSON stream, session resume |
| **GitHub Copilot** | `copilot` | `copilot -p "<prompt>" -s --no-ask-user` | One-shot subprocess, text output |
| **Codex** | `codex` | `codex app-server` | Persistent subprocess, JSON-RPC 2.0 over stdio |

## Quick Start

### 1. Prerequisites

- **Elixir** 1.19+ / OTP 28 (install via [mise](https://mise.jdx.dev/))
- **Linear API Key** — Settings → Security & access → Personal API keys
- **At least one supported agent CLI** installed and authenticated

Install your chosen agent:

```bash
# OpenCode (default)
go install github.com/sst/opencode@latest
# — or —
brew install opencode

# Claude Code
npm install -g @anthropic-ai/claude-code
claude auth login

# GitHub Copilot
gh extension install github/gh-copilot
# — or —
npm install -g @githubnext/github-copilot-cli

# Codex (OpenAI)
npm install -g @openai/codex
```

### 2. Build and Run

```bash
git clone https://github.com/openai/symphony
cd symphony/elixir
mise trust && mise install
mise exec -- mix setup
mise exec -- mix build
mise exec -- ./bin/symphony ./WORKFLOW.md
```

### 3. Minimal WORKFLOW.md

```yaml
---
tracker:
  kind: linear
  project_slug: "your-project-slug"
workspace:
  root: ~/code/symphony-workspaces
hooks:
  after_create: |
    git clone --depth 1 git@github.com:your-org/your-repo.git .
agent:
  max_concurrent_agents: 5
  max_turns: 20
agent_backend:
  kind: opencode
---

You are working on a Linear ticket `{{ issue.identifier }}`

Title: {{ issue.title }}
Description: {{ issue.description }}
```

---

## Configuration Reference

All configuration lives in the YAML front matter of `WORKFLOW.md`.

### `agent_backend` — Agent Backend Selection

| Field | Type | Default | Description |
|-------|------|---------|-------------|
| `kind` | string | `"opencode"` | Which agent to use: `opencode`, `claude`, `copilot`, or `codex` |
| `command` | string | (per-backend) | Override the base command executable |
| `approval_mode` | string | `"auto-approve"` | Unified permission mode (see below) |
| `timeout_ms` | integer | `3600000` | Turn timeout in milliseconds (1 hour) |
| `stall_timeout_ms` | integer | `300000` | Stall detection timeout (5 min, 0 to disable) |
| `read_timeout_ms` | integer | `5000` | Startup/sync timeout |

#### Unified Permission Model (`approval_mode`)

Symphony provides a unified permission model that translates to each backend's native flags:

| `approval_mode` | OpenCode | Claude Code | Copilot | Codex |
|-----------------|----------|-------------|---------|-------|
| `"auto-approve"` | (default auto) | `--dangerously-skip-permissions` | `--allow-all` | `approval_policy: "never"` |
| `"approve-edits"` | (read-only tools) | `--allowedTools Read,Glob,Grep,Edit,Write` | `--allow-tool=...` | `approval_policy: "on-request"` |
| `"manual"` | (prompt mode) | (default interactive) | (default interactive) | `approval_policy: "untrusted"` |

> **Note**: `"auto-approve"` is recommended for unattended orchestration. Symphony runs agents in
> isolated per-issue workspaces, so auto-approval is safe within that boundary.

### Backend-Specific Configuration

Each backend has an optional nested config block for backend-specific tuning.

---

### OpenCode Configuration

```yaml
agent_backend:
  kind: opencode
  command: opencode  # default
  opencode:
    model: "anthropic/claude-sonnet-4-20250514"
    output_format: "json"
```

| Field | Default | Description |
|-------|---------|-------------|
| `model` | (provider default) | LLM model identifier (e.g. `google/gemini-2.5-pro`, `anthropic/claude-sonnet-4-20250514`, `openai/gpt-4o`) |
| `output_format` | `"json"` | Output format for parsing |

**Environment Variables**:

| Variable | Purpose |
|----------|---------|
| `OPENAI_API_KEY` | Required if using OpenAI models |
| `ANTHROPIC_API_KEY` | Required if using Anthropic models |
| `GOOGLE_API_KEY` | Required if using Google models |

---

### Claude Code Configuration

```yaml
agent_backend:
  kind: claude
  command: claude  # default
  claude:
    allowed_tools:
      - Bash
      - Read
      - Write
      - Edit
      - Glob
      - Grep
    model: "claude-sonnet-4-20250514"
```

| Field | Default | Description |
|-------|---------|-------------|
| `allowed_tools` | `["Bash", "Read", "Write", "Edit", "Glob", "Grep"]` | Tools the agent can use |
| `model` | (default from config) | Claude model to use |

**Continuation Behavior**: Symphony uses `--resume <session_id>` for continuation turns,
preserving full conversation context across turns. The session ID is captured from the first
turn's NDJSON output.

**Environment Variables**:

| Variable | Purpose |
|----------|---------|
| `ANTHROPIC_API_KEY` | Required — API key for Claude |
| `CLAUDE_CODE_USE_BEDROCK` | Set to `1` for AWS Bedrock |
| `CLAUDE_CODE_USE_VERTEX` | Set to `1` for Google Vertex AI |

---

### GitHub Copilot Configuration

```yaml
agent_backend:
  kind: copilot
  command: copilot  # default
  copilot:
    model: "gpt-4o"
    silent: true
```

| Field | Default | Description |
|-------|---------|-------------|
| `model` | (provider default) | Model to use for generation |
| `silent` | `true` | Suppress decorations/stats in output |

**Authentication**: Copilot CLI uses GitHub OAuth. Authenticate first with `copilot auth` on a
machine with a browser, then transfer credentials to your server environment.

**Environment Variables**:

| Variable | Purpose |
|----------|---------|
| `GITHUB_TOKEN` | GitHub authentication token |

---

### Codex Configuration (Legacy / Backward Compatible)

Symphony retains full backward compatibility with the existing `codex:` config key:

```yaml
# Option A: New unified format
agent_backend:
  kind: codex
  codex:
    command: codex --config 'model="gpt-5.5"' app-server
    approval_policy: never
    thread_sandbox: workspace-write
    turn_sandbox_policy:
      type: workspaceWrite

# Option B: Legacy format (still works)
codex:
  command: codex app-server
  approval_policy: never
  thread_sandbox: workspace-write
```

> When `agent_backend:` is absent and `codex:` is present, Symphony automatically defaults to
> the Codex backend for backward compatibility.

**Environment Variables**:

| Variable | Purpose |
|----------|---------|
| `OPENAI_API_KEY` | Required for Codex |

---

## Complete WORKFLOW.md Examples

### Example: OpenCode with Gemini

```yaml
---
tracker:
  kind: linear
  project_slug: "my-project-abc123"
  active_states:
    - Todo
    - In Progress
    - Rework
  terminal_states:
    - Done
    - Closed
    - Cancelled
    - Canceled
    - Duplicate
polling:
  interval_ms: 10000
workspace:
  root: ~/code/my-workspaces
hooks:
  after_create: |
    git clone --depth 1 git@github.com:my-org/my-repo.git .
    npm install
agent:
  max_concurrent_agents: 3
  max_turns: 15
agent_backend:
  kind: opencode
  approval_mode: auto-approve
  opencode:
    model: "google/gemini-2.5-pro"
---

You are working on a Linear ticket `{{ issue.identifier }}`

Title: {{ issue.title }}
Description: {{ issue.description | default: "No description provided." }}
```

### Example: Claude Code

```yaml
---
tracker:
  kind: linear
  project_slug: "my-project-abc123"
workspace:
  root: ~/code/my-workspaces
hooks:
  after_create: |
    git clone --depth 1 git@github.com:my-org/my-repo.git .
agent:
  max_concurrent_agents: 5
  max_turns: 20
agent_backend:
  kind: claude
  approval_mode: auto-approve
  claude:
    allowed_tools:
      - Bash
      - Read
      - Write
      - Edit
      - Glob
      - Grep
    model: "claude-sonnet-4-20250514"
---

You are working on a Linear ticket `{{ issue.identifier }}`

{{ issue.description | default: "No description provided." }}
```

### Example: GitHub Copilot

```yaml
---
tracker:
  kind: linear
  project_slug: "my-project-abc123"
workspace:
  root: ~/code/my-workspaces
hooks:
  after_create: |
    git clone --depth 1 git@github.com:my-org/my-repo.git .
agent:
  max_concurrent_agents: 3
  max_turns: 10
agent_backend:
  kind: copilot
  approval_mode: auto-approve
  copilot:
    model: "gpt-4o"
---

You are working on a Linear ticket `{{ issue.identifier }}`

{{ issue.description | default: "No description provided." }}
```

---

## Agent Backend Architecture

### How Backends Work

Symphony uses an `AgentBackend` behaviour that all backends implement:

```
┌──────────────┐     ┌─────────────────┐     ┌──────────────────────┐
│              │     │                 │     │   Agent Backend      │
│ Orchestrator │────▶│  Agent Runner   │────▶│  (one of 4 backends) │
│              │     │                 │     │                      │
│ • Polls      │     │ • Manages turns │     │ • start_session/2    │
│ • Dispatches │     │ • Checks state  │     │ • run_turn/4         │
│ • Reconciles │     │ • Emits events  │     │ • stop_session/1     │
└──────────────┘     └─────────────────┘     └──────────────────────┘
```

### Session Model Differences

**Codex** (persistent session):
```
start_session → [thread/start] → run_turn₁ → run_turn₂ → ... → stop_session
                                   │            │
                            (same subprocess, same thread)
```

**Claude / Copilot / OpenCode** (one-shot per turn):
```
start_session → run_turn₁ ──────────── → run_turn₂ ──────────── → stop_session
                   │                        │
              (subprocess₁ → exit)    (subprocess₂ → exit)
                                       (--resume session_id for Claude)
```

### Normalized Events

Regardless of backend, the Agent Runner emits a consistent set of events to the Orchestrator:

| Event | Description |
|-------|-------------|
| `:session_started` | Backend session initialized |
| `:turn_completed` | Turn finished successfully |
| `:turn_failed` | Turn finished with error |
| `:turn_cancelled` | Turn was cancelled (reconciliation) |
| `:notification` | Progress update from agent |
| `:approval_auto_approved` | Approval request was auto-approved |

---

## Switching Backends

To switch from one backend to another, update your `WORKFLOW.md` front matter:

```diff
 agent_backend:
-  kind: codex
-  codex:
-    command: codex app-server
-    approval_policy: never
+  kind: claude
+  approval_mode: auto-approve
+  claude:
+    model: "claude-sonnet-4-20250514"
```

Symphony detects `WORKFLOW.md` changes dynamically and reloads configuration without restart.
New agent sessions will use the updated backend; in-flight sessions continue with their
original backend until they complete.

---

## Migrating from Codex-Only Setup

If you have an existing `WORKFLOW.md` with a `codex:` section:

1. **No changes required** — your existing config keeps working as-is.
2. **To switch backends**, add an `agent_backend:` section (see examples above).
3. The `codex:` key is still supported as a backward-compatible fallback.
4. If both `agent_backend:` and `codex:` are present, `agent_backend:` takes priority.

---

## Environment Variables Summary

| Variable | Backend(s) | Purpose |
|----------|-----------|---------|
| `LINEAR_API_KEY` | All | Linear API authentication |
| `ANTHROPIC_API_KEY` | Claude, OpenCode | Anthropic API key |
| `OPENAI_API_KEY` | Codex, OpenCode | OpenAI API key |
| `GOOGLE_API_KEY` | OpenCode | Google API key |
| `GITHUB_TOKEN` | Copilot | GitHub authentication |
| `CLAUDE_CODE_USE_BEDROCK` | Claude | Use AWS Bedrock (set to `1`) |
| `CLAUDE_CODE_USE_VERTEX` | Claude | Use Google Vertex AI (set to `1`) |

---

## Troubleshooting

### Agent not found

```
** (RuntimeError) Agent backend command not found: opencode
```

Ensure the agent CLI is installed and available on `$PATH`. Test with:

```bash
which opencode    # or claude, copilot, codex
```

### Authentication failures

Each backend requires its own authentication:

- **OpenCode**: Set the appropriate API key env var for your model provider
- **Claude Code**: Run `claude auth login` or set `ANTHROPIC_API_KEY`
- **Copilot**: Run `copilot auth` (requires browser access)
- **Codex**: Set `OPENAI_API_KEY`

### Turn timeout

```
Codex session ended with error: :turn_timeout
```

The agent exceeded `agent_backend.timeout_ms` (default: 1 hour). Increase the timeout or
ensure the agent can complete within the time limit:

```yaml
agent_backend:
  timeout_ms: 7200000  # 2 hours
```

### Stall detection

```
stalled for 300000ms without agent activity
```

No events received from the agent for `stall_timeout_ms` (default: 5 min). This usually
means the agent subprocess is hung. Symphony will kill it and schedule a retry. To adjust:

```yaml
agent_backend:
  stall_timeout_ms: 600000  # 10 minutes
  # or 0 to disable stall detection
```

### Backend-specific debugging

Enable debug logging to see raw agent output:

```bash
SYMPHONY_LOG_LEVEL=debug ./bin/symphony ./WORKFLOW.md
```

---

## CLI Reference

```bash
# Basic usage
./bin/symphony ./WORKFLOW.md

# With web dashboard
./bin/symphony ./WORKFLOW.md --port 4000

# With custom log directory
./bin/symphony ./WORKFLOW.md --logs-root /var/log/symphony

# Combined
./bin/symphony ./WORKFLOW.md --port 4000 --logs-root /var/log/symphony
```

### Web Dashboard

When started with `--port`, Symphony serves:

| URL | Description |
|-----|-------------|
| `/` | LiveView dashboard with running sessions, retries, tokens |
| `/api/v1/state` | JSON snapshot of current orchestrator state |
| `/api/v1/<issue>` | JSON details for a specific issue |
| `/api/v1/refresh` | Force a poll tick |

---

## Dynamic Tool: `linear_graphql`

Symphony injects a `linear_graphql` tool into agent sessions, allowing the agent to make raw
Linear GraphQL queries without needing its own API token:

```graphql
mutation {
  issueUpdate(id: "...", input: { stateId: "..." }) {
    issue { id title }
  }
}
```

This tool is available regardless of the selected agent backend. It uses Symphony's configured
`LINEAR_API_KEY` for authentication.
