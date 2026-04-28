#!/usr/bin/env bash
set -euo pipefail

echo "=== claude-session-guard uninstaller ==="
echo ""

# Remove hook scripts
rm -f "${HOME}/.claude/hooks/session-register.sh"
rm -f "${HOME}/.claude/hooks/session-unregister.sh"
echo "Removed hook scripts."

# Remove recovery script
rm -f "${HOME}/.local/bin/claude-recover"
echo "Removed claude-recover."

# Remove hooks from settings.json
SETTINGS_FILE="${HOME}/.claude/settings.json"
if [ -f "$SETTINGS_FILE" ]; then
  python3 << 'PYEOF'
import json, os

settings_file = os.path.expanduser("~/.claude/settings.json")
with open(settings_file) as f:
    settings = json.load(f)

hooks = settings.get("hooks", {})

for event in ["SessionStart", "SessionEnd"]:
    if event in hooks:
        hooks[event] = [
            entry for entry in hooks[event]
            if not any("session-register.sh" in h.get("command", "") or
                       "session-unregister.sh" in h.get("command", "")
                       for h in entry.get("hooks", []))
        ]
        if not hooks[event]:
            del hooks[event]

if not hooks:
    del settings["hooks"]

with open(settings_file, "w") as f:
    json.dump(settings, f, indent=2)
PYEOF
  echo "Removed hooks from settings.json."
fi

# Optionally remove tracking data
echo ""
read -p "Remove tracking data (~/.claude/active-sessions/)? [y/N] " -n 1 -r
echo
if [[ $REPLY =~ ^[Yy]$ ]]; then
  rm -rf "${HOME}/.claude/active-sessions"
  echo "Removed tracking data."
fi

echo ""
echo "=== Uninstall complete ==="
