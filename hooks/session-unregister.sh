#!/usr/bin/env bash
set -euo pipefail

ACTIVE_DIR="${HOME}/.claude/active-sessions"
CLAUDE_PID="$PPID"

rm -f "${ACTIVE_DIR}/${CLAUDE_PID}.json"

exit 0
