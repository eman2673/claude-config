#!/bin/bash
# PreToolUse hook: Prevent direct edits to auto-generated files
# The tsoa-client package is auto-generated and should not be edited manually

INPUT=$(cat)
FILE_PATH=$(echo "$INPUT" | jq -r '.tool_input.file_path // empty')

if [ -z "$FILE_PATH" ]; then
  exit 0
fi

# Block edits to tsoa-client generated output
if echo "$FILE_PATH" | grep -q "packages/tsoa-client/src/"; then
  echo "Blocked: packages/tsoa-client/src/ is auto-generated. Run 'pnpm -F tsoa-client build' to regenerate." >&2
  exit 2
fi

exit 0
