#!/bin/bash
# PreToolUse hook: Block npm commands and suggest pnpm
# Exit code 2 = block the action

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

if echo "$COMMAND" | grep -qE '^[[:space:]]*npm[[:space:]]'; then
  echo "Blocked: Use pnpm instead of npm in this monorepo." >&2
  exit 2
fi

exit 0
