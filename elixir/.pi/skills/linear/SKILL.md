---
name: linear
description: Query or mutate Linear data during a Symphony Pi run. Use when a task requires raw Linear reads or writes such as comments, state transitions, attachments, or issue metadata.
---

# Linear

Use this skill for raw Linear operations during a Symphony Pi session.

## Primary tool

Prefer `linear_graphql` when Symphony Pi is managing the agent session. Symphony Pi injects that tool automatically for orchestrated runs and it reuses the service’s configured Linear credentials.

Prefer `sync_workpad` for large workpad comment updates. It lets the agent write the workpad to a local file and then create or update the Linear comment without pasting the full body back into prompt context.

If `linear_graphql` is unavailable, fall back to a configured Linear MCP server if the environment provides one.

## Tool input

```json
{
  "query": "query or mutation document",
  "variables": {
    "optional": "graphql variables object"
  }
}
```

## Rules

- Send one GraphQL operation per tool call.
- **Every variable declared in the operation header MUST be used in the body.** Linear rejects queries with unused variables (`GRAPHQL_VALIDATION_FAILED`).
- Treat a top-level `errors` array as a failed operation.
- Query only the fields you need.
- Resolve the internal issue id before broader follow-up mutations when possible.
- For mutations, `id` is always a **top-level argument** — never inside `input`. Example: `issueUpdate(id: $issueId, input: { stateId: $stateId })`.

## Common workflows

### Read an issue by id or identifier

```graphql
query GetIssue($issueId: String!) {
  issue(id: $issueId) {
    id
    identifier
    title
    url
    description
    state {
      id
      name
      type
    }
    project {
      id
      name
    }
  }
}
```

### Inspect team states before changing status

```graphql
query GetWorkflowState($issueId: String!, $stateName: String!) {
  issue(id: $issueId) {
    team {
      states(filter: { name: { eq: $stateName } }, first: 1) {
        nodes {
          id
          name
          type
        }
      }
    }
  }
}
```

### Update a comment (`id` is a top-level arg, NOT inside `input`)

```graphql
mutation UpdateComment($commentId: String!, $body: String!) {
  commentUpdate(id: $commentId, input: { body: $body }) {
    success
  }
}
```
