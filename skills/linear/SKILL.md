---
name: linear
description: >
  Full Linear integration — fetch issues, create issues and subtasks, update state, assignee,
  and labels, and list workspace metadata. Use to gather requirements, track progress, and
  keep Linear in sync throughout the development cycle.
user-invocable: true
argument-hint: '[issue-key e.g. BOOM-123]'
---

# Linear Skill

When user-invoked with an issue key, fetch and present that issue. When preloaded into an
agent, the full operation set below is available — use whichever operation fits the context.

---

## Fetch Issue

```bash
gql -e linear -v issueId="<issue-key>" scripts/gql/queries/linear/get-issue.graphql
```

Use `get-issue-with-children.graphql` instead when you need subtasks:

```bash
gql -e linear -v issueId="<issue-key>" scripts/gql/queries/linear/get-issue-with-children.graphql
```

### Present fetched issue as

```markdown
## BOOM-123: [Title]

**Status**: [status] | **Type**: [label] | **Assignee**: [name]
**Parent**: [parent key — parent title] (if applicable)

### Description

[Full description text]

### Acceptance Criteria

- [Extracted criteria]

### Subtasks

- [ ] BOOM-124: [title] ([status])

### Recent Discussion

- [Author] (date): [comment summary]

### Linked Resources

- PR: [url] (if any)
- Figma: [url] (if mentioned)
- Confluence: [url] (if mentioned)
```

---

## Fetch My Issues

```bash
gql -e linear scripts/gql/queries/linear/get-my-issues.graphql
```

Returns all issues assigned to the authenticated user, with state and priority.

---

## Fetch Workspace Metadata

Required before creating issues or updating state — provides team IDs and workflow state IDs:

```bash
gql -e linear scripts/gql/queries/linear/get-metadata.graphql
```

Returns: team IDs/names, all workflow state IDs/names per team, and the current viewer's ID.

---

## Update Issue State

Use `get-metadata.graphql` first to find the target `stateId` and `teamId`:

```bash
gql -e linear \
  -v issueId="<issue-node-id>" \
  -v assigneeId="<user-node-id>" \
  -v teamId="<team-node-id>" \
  -v stateId="<state-node-id>" \
  scripts/gql/queries/linear/update-issue-assignee-state.graphql
```

Common state transitions:

- After PR created → move to **In Review**
- After PR merged → move to **Done**

Note: `issueId` here is the node ID (from `get-issue`), not the human-readable key like `BOOM-123`.

---

## Update Issue Label

```bash
gql -e linear \
  -v issueId="<issue-node-id>" \
  -v labelId="<label-node-id>" \
  scripts/gql/queries/linear/update-issue-label.graphql
```

To find the "Task" label ID:

```bash
gql -e linear scripts/gql/queries/linear/get-task-label.graphql
```

---

## Create Issue

```bash
gql -e linear \
  -v teamId="<team-node-id>" \
  -v title="<title>" \
  -v description="<markdown description>" \
  scripts/gql/queries/linear/create-issue.graphql
```

---

## Create Subtask

```bash
gql -e linear \
  -v teamId="<team-node-id>" \
  -v title="<title>" \
  -v description="<markdown description>" \
  -v parentId="<parent-issue-node-id>" \
  -v labelId="<label-node-id>" \
  scripts/gql/queries/linear/create-subtask.graphql
```

---

## Ad-hoc Queries

If none of the existing query files cover what you need, write a temporary query inline:

```bash
gql -e linear "query { viewer { id name } }"
```

Or write to a temp file for more complex queries:

```bash
cat > /tmp/linear-query.graphql << 'GQL'
query GetIssuesByLabel($labelId: ID!) {
  issues(filter: { labels: { id: { eq: $labelId } } }) {
    nodes { id identifier title state { name } }
  }
}
GQL

gql -e linear -v labelId="<id>" /tmp/linear-query.graphql
```

If a new query is broadly useful, add it permanently to `scripts/gql/queries/linear/`.

---

## Troubleshooting

- Issue not found: key format should be lowercase, e.g. `boom-123`
- Auth error: verify `$LINEAR_TOKEN` is set — `echo $LINEAR_TOKEN | head -c 5`
- Node IDs vs. keys: mutations require node IDs (from `get-issue` or `get-metadata`),
  not human-readable keys like `BOOM-123`
