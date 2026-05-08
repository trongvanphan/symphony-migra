# Symphony Pi — Elixir Implementation

This directory contains the Elixir/OTP implementation of Symphony Pi: the orchestration service that polls Linear, creates per-issue workspaces, and runs `pi-coding-agent` in RPC mode.

See [`../SPEC.md`](../SPEC.md) for the language-agnostic behavior spec.

## Environment

- Elixir: `1.19.x` (OTP 28) via `mise`.
- Install deps: `mix setup`.
- Main quality gate: `make all` (format check, lint, coverage, dialyzer).

## Key Architecture

| Component | Module | Notes |
|---|---|---|
| Orchestrator | `SymphonyElixir.Orchestrator` | Stateful GenServer; owns poll tick, dispatch, retry, reconciliation |
| Config | `SymphonyElixir.Config` | Typed access to `WORKFLOW.md` front matter; use this, not ad-hoc env reads |
| Workspace | `SymphonyElixir.Workspace` | Per-issue directory lifecycle; path-safety enforced via `PathSafety` |
| Agent backend | `SymphonyElixir.Pi.RpcBackend` | Runs `pi` in RPC mode |
| Auto-review | `SymphonyElixir.AutoReview` | Optional LLM review pass before human handoff (configurable in `WORKFLOW.md`) |
| Web layer | `SymphonyElixirWeb` | Phoenix LiveView status dashboard + observability API |

## Codebase-Specific Conventions

- Run Pi from `elixir/` root so it picks up this `AGENTS.md` automatically.
- Project-local Pi resources live under `.pi/`:
  - `.pi/skills/` — reusable skill pack (commit, land, linear, push, etc.)
  - `.pi/extensions/symphony/` — development copy of the Symphony Pi extension
- The published Pi package manifest in `package.json` exposes bundled skills for `pi install`.
- Runtime config is loaded from `WORKFLOW.md` front matter via `SymphonyElixir.Workflow` and `SymphonyElixir.Config`.
- Keep the implementation aligned with [`../SPEC.md`](../SPEC.md):
  - The implementation may be a superset of the spec.
  - The implementation must not conflict with the spec.
  - If behavior changes meaningfully, update the spec in the same PR.
- Workspace safety is critical:
  - Never run Pi with cwd set to the source repo.
  - Workspaces must stay under the configured workspace root.
- Orchestrator behavior is stateful and concurrency-sensitive; preserve retry, reconciliation, and cleanup semantics.
- Follow [`docs/logging.md`](docs/logging.md) for logging conventions and required `issue_id`, `issue_identifier`, `session_id` context fields.

## Tests and Validation

Run targeted tests while iterating, then full gates before handoff:

```bash
make all           # fmt-check + lint + coverage (100% threshold) + dialyzer
make test          # unit tests only
make e2e           # live end-to-end — requires LINEAR_API_KEY and pi on PATH
mix specs.check    # verify all public def have @spec
```

> `make e2e` requires `export LINEAR_API_KEY=…` and `pi` (or `$SYMPHONY_LIVE_PI_COMMAND`) on PATH.

## Required Rules

- Public functions (`def`) in `lib/` must have an adjacent `@spec`.
- `defp` specs are optional.
- `@impl` callback implementations are exempt from local `@spec` requirement.
- Keep changes narrowly scoped; avoid unrelated refactors.
- Follow existing module/style patterns in `lib/symphony_elixir/*`.

## PR Requirements

- PR body must follow [`../.github/pull_request_template.md`](../.github/pull_request_template.md) exactly.
- Validate PR body locally when needed:

```bash
mix pr_body.check --file /path/to/pr_body.md
```

## Docs Update Policy

If behavior/config changes, update docs in the same PR:

- `README.md` for project concept and run instructions.
- [`../SPEC.md`](../SPEC.md) for behavior and parity-contract changes.
- `WORKFLOW.md` for workflow/config contract changes.
