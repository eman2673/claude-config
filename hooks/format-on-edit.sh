#!/bin/bash
# PostToolUse hook: Auto-format files after Edit or Write operations
# Reads tool input from stdin, extracts file_path, runs Prettier on it

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

if [ -z "$FILE_PATH" ]; then
  exit 0
fi

# Only format files that Prettier handles
case "$FILE_PATH" in
  *.ts|*.tsx|*.js|*.jsx|*.json|*.css|*.md|*.yaml|*.yml)
    pnpm exec prettier --write "$FILE_PATH" 2>/dev/null
    ;;
esac

exit 0
