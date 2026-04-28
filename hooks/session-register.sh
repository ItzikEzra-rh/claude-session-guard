#!/usr/bin/env bash
set -euo pipefail

ACTIVE_DIR="${HOME}/.claude/active-sessions"
SESSIONS_DIR="${HOME}/.claude/sessions"
mkdir -p "$ACTIVE_DIR"

# --- Find Claude's PID ---
# Hook runs as: Claude → bash → this script
# Walk up the process tree to find the PID that has a session file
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

# Fallback: if no session file found, use PPID and hope for the best
if [ -z "$CLAUDE_PID" ]; then
  CLAUDE_PID="$PPID"
fi

# --- Read session file (with retry — may not be written yet) ---
SESSION_FILE="${SESSIONS_DIR}/${CLAUDE_PID}.json"
SESSION_ID=""
CWD=""
KIND=""
SESSION_NAME=""

for _ in 1 2 3 4 5; do
  if [ -f "$SESSION_FILE" ]; then
    eval "$(python3 -c "
import json, sys
try:
    d = json.load(open('${SESSION_FILE}'))
    print(f'SESSION_ID={d.get(\"sessionId\", \"\")}')
    print(f'CWD={d.get(\"cwd\", \"\")}')
    print(f'KIND={d.get(\"kind\", \"\")}')
    print(f'SESSION_NAME={d.get(\"name\", \"\")}')
except: pass
" 2>/dev/null)" || true
    break
  fi
  sleep 0.1
done

# Fallback
CWD="${CWD:-$(pwd)}"
KIND="${KIND:-unknown}"

# Skip non-interactive sessions (subagents, pipeline steps)
if [ "$KIND" != "interactive" ] && [ "$KIND" != "unknown" ]; then
  exit 0
fi

# --- Gather context ---
TIMESTAMP=$(date -Iseconds)
GIT_BRANCH=$(git -C "$CWD" branch --show-current 2>/dev/null || echo "")

TMUX_SESSION=""
TMUX_WINDOW=""
if [ -n "${TMUX:-}" ]; then
  TMUX_SESSION=$(tmux display-message -p '#S' 2>/dev/null || echo "")
  TMUX_WINDOW=$(tmux display-message -p '#I:#W' 2>/dev/null || echo "")
fi

# --- Write tracking file (keyed by Claude's PID) ---
python3 -c "
import json
entry = {
    'session_id': '${SESSION_ID}',
    'pid': ${CLAUDE_PID},
    'started_at': '${TIMESTAMP}',
    'cwd': '${CWD}',
    'git_branch': '${GIT_BRANCH}',
    'kind': '${KIND}',
    'name': '${SESSION_NAME}',
    'tmux_session': '${TMUX_SESSION}',
    'tmux_window': '${TMUX_WINDOW}',
}
with open('${ACTIVE_DIR}/${CLAUDE_PID}.json', 'w') as f:
    json.dump(entry, f, indent=2)
"

# --- Garbage collect: remove files for dead PIDs ---
for f in "${ACTIVE_DIR}"/*.json; do
  [ -f "$f" ] || continue
  TRACKED_PID=$(basename "$f" .json)
  [ "$TRACKED_PID" = "$CLAUDE_PID" ] && continue
  if ! kill -0 "$TRACKED_PID" 2>/dev/null; then
    rm -f "$f"
  fi
done

exit 0
