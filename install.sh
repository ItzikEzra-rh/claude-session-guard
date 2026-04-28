#!/usr/bin/env bash
set -euo pipefail

# claude-session-guard installer
# Installs hooks into ~/.claude and the recovery script into ~/.local/bin

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
HOOKS_DIR="${HOME}/.claude/hooks"
ACTIVE_DIR="${HOME}/.claude/active-sessions"
BIN_DIR="${HOME}/.local/bin"
SETTINGS_FILE="${HOME}/.claude/settings.json"

echo "=== claude-session-guard installer ==="
echo ""

# 1. Create directories
echo "Creating directories..."
mkdir -p "$HOOKS_DIR"
mkdir -p "$ACTIVE_DIR"
mkdir -p "$BIN_DIR"

# 2. Copy hook scripts
echo "Installing hooks..."
cp "${SCRIPT_DIR}/hooks/session-register.sh" "${HOOKS_DIR}/session-register.sh"
cp "${SCRIPT_DIR}/hooks/session-unregister.sh" "${HOOKS_DIR}/session-unregister.sh"
chmod +x "${HOOKS_DIR}/session-register.sh"
chmod +x "${HOOKS_DIR}/session-unregister.sh"

# 3. Install recovery script
echo "Installing claude-recover to ${BIN_DIR}..."
cp "${SCRIPT_DIR}/bin/claude-recover" "${BIN_DIR}/claude-recover"
chmod +x "${BIN_DIR}/claude-recover"

# 4. Merge hooks into settings.json
echo "Configuring hooks in settings.json..."

if [ ! -f "$SETTINGS_FILE" ]; then
  echo '{}' > "$SETTINGS_FILE"
fi

python3 << 'PYEOF'
import json
import os
import sys

settings_file = os.path.expanduser("~/.claude/settings.json")
hooks_dir = os.path.expanduser("~/.claude/hooks")

with open(settings_file) as f:
    settings = json.load(f)

if "hooks" not in settings:
    settings["hooks"] = {}

hooks = settings["hooks"]

# SessionStart hook
start_hook = {
    "matcher": "*",
    "hooks": [
        {
            "type": "command",
            "command": f"bash {hooks_dir}/session-register.sh",
            "timeout": 5,
        }
    ],
}

# SessionEnd hook
end_hook = {
    "matcher": "*",
    "hooks": [
        {
            "type": "command",
            "command": f"bash {hooks_dir}/session-unregister.sh",
            "timeout": 3,
        }
    ],
}

# Add without duplicating
def has_session_guard_hook(hook_list, script_name):
    for entry in hook_list:
        for h in entry.get("hooks", []):
            if script_name in h.get("command", ""):
                return True
    return False

if "SessionStart" not in hooks:
    hooks["SessionStart"] = []
if not has_session_guard_hook(hooks["SessionStart"], "session-register.sh"):
    hooks["SessionStart"].append(start_hook)

if "SessionEnd" not in hooks:
    hooks["SessionEnd"] = []
if not has_session_guard_hook(hooks["SessionEnd"], "session-unregister.sh"):
    hooks["SessionEnd"].append(end_hook)

with open(settings_file, "w") as f:
    json.dump(settings, f, indent=2)

print("  Hooks configured successfully.")
PYEOF

# 5. Check PATH
if [[ ":$PATH:" != *":${BIN_DIR}:"* ]]; then
  echo ""
  echo "NOTE: ${BIN_DIR} is not in your PATH."
  echo "Add this to your ~/.bashrc or ~/.zshrc:"
  echo "  export PATH=\"\${HOME}/.local/bin:\${PATH}\""
fi

echo ""
echo "=== Installation complete ==="
echo ""
echo "What happens now:"
echo "  - Every new Claude session registers itself on startup"
echo "  - Graceful exits clean up the registration"
echo "  - After a crash, run: claude-recover"
echo "  - To resume crashed sessions in tmux: claude-recover --tmux"
echo ""
echo "To uninstall: bash $(realpath "${SCRIPT_DIR}/uninstall.sh")"
