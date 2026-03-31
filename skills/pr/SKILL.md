---
name: pr
description: >
  Creates a pull request following Boom's conventions — conventional commit title, Linear issue
  link, PR template with description, type of change, and testing notes. Enables auto-merge for
  low/medium complexity. Moves the Linear issue to "In Review".
user-invocable: true
argument-hint: '[issue-key] [low|medium|high]'
---

# Create Pull Request

Launch the `publisher` agent with the provided arguments:

**Arguments**: `$ARGUMENTS`

- First token: issue key (e.g. `BOOM-123`), optional
- Second token: complexity (`low`, `medium`, or `high`), optional

The `publisher` agent handles all steps: pre-flight checks, branch push, PR creation, auto-merge
(for low/medium complexity), and moving the Linear issue to "In Review".
