#!/usr/bin/env bash
set -euo pipefail

ACTIVE_DIR="${HOME}/.claude/active-sessions"
SESSIONS_DIR="${HOME}/.claude/sessions"
mkdir -p "$ACTIVE_DIR"

CLAUDE_PID="$PPID"

# --- Read session file (with retry — may not be written yet) ---
SESSION_FILE="${SESSIONS_DIR}/${CLAUDE_PID}.json"
SESSION_ID=""
CWD=""
KIND=""
SESSION_NAME=""

for _ in 1 2 3 4 5; do
  if [ -f "$SESSION_FILE" ]; then
    SESSION_ID=$(python3 -c "import json; d=json.load(open('${SESSION_FILE}')); print(d.get('sessionId',''))" 2>/dev/null || true)
    CWD=$(python3 -c "import json; d=json.load(open('${SESSION_FILE}')); print(d.get('cwd',''))" 2>/dev/null || true)
    KIND=$(python3 -c "import json; d=json.load(open('${SESSION_FILE}')); print(d.get('kind',''))" 2>/dev/null || true)
    SESSION_NAME=$(python3 -c "import json; d=json.load(open('${SESSION_FILE}')); print(d.get('name',''))" 2>/dev/null || true)
    break
  fi
  sleep 0.1
done

# Fallback: use environment if session file wasn't found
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

# --- Write tracking file ---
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
