#!/usr/bin/env bash
set -euo pipefail

ACTIVE_DIR="${HOME}/.claude/active-sessions"
SESSIONS_DIR="${HOME}/.claude/sessions"

# Find Claude's PID by walking up the process tree
CLAUDE_PID=""
CHECK_PID="$$"
for _ in 1 2 3 4 5; do
  PARENT=$(ps -o ppid= -p "$CHECK_PID" 2>/dev/null | tr -d ' ')
  [ -z "$PARENT" ] && break
  if [ -f "${SESSIONS_DIR}/${PARENT}.json" ]; then
    CLAUDE_PID="$PARENT"
    break
  fi
  CHECK_PID="$PARENT"
done

CLAUDE_PID="${CLAUDE_PID:-$PPID}"

rm -f "${ACTIVE_DIR}/${CLAUDE_PID}.json"

exit 0
