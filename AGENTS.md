# Symphony

Symphony orchestrates coding agents to get project work done by polling Linear and dispatching per-issue agent sessions.

## Repository Layout

| Path | Purpose |
|---|---|
| [`SPEC.md`](SPEC.md) | Language-agnostic behavior spec. Source of truth for orchestrator contracts. |
| [`elixir/`](elixir/) | Active Elixir/OTP implementation (Symphony Pi). See [`elixir/AGENTS.md`](elixir/AGENTS.md). |
| [`elixir-multi/`](elixir-multi/) | Multi-backend implementation supporting Claude Code CLI, GitHub Copilot CLI, OpenCode, and Codex. See [`elixir-multi/AGENTS.md`](elixir-multi/AGENTS.md). |
| [`elixir-backup-old/`](elixir-backup-old/) | Legacy Codex-based implementation. **Do not edit.** |
| [`.github/pull_request_template.md`](.github/pull_request_template.md) | Required PR body format for all changes. |

## Key Rules

- Implementation in `elixir/` must not conflict with `SPEC.md`. If behavior changes meaningfully, update both in the same PR.
- All work happens inside `elixir/`. Do not modify `elixir-backup-old/`.
- For build, test, and coding conventions, see [`elixir/AGENTS.md`](elixir/AGENTS.md).
