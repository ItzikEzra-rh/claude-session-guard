# claude-session-guard

Never lose a Claude Code session to a crash again.

## The Problem

When Claude Code crashes, your PC restarts, or your terminal dies — you lose track of which sessions were open. The built-in session index is unreliable (often tracks only a fraction of sessions), and hunting through metadata files to find what was running is painful.

## The Solution

Two lightweight hooks that track session lifecycle:

```
SessionStart → registers session in ~/.claude/active-sessions/<PID>.json
SessionEnd   → removes the file on graceful exit
Crash        → file stays (PID is dead) → claude-recover finds it
```

After a crash, orphaned tracking files **are** your recovery list.

## Install

```bash
git clone https://github.com/YOUR-USER/claude-session-guard.git
cd claude-session-guard
bash install.sh
```

This will:
- Copy hook scripts to `~/.claude/hooks/`
- Install `claude-recover` to `~/.local/bin/`
- Add `SessionStart` and `SessionEnd` hooks to `~/.claude/settings.json`

## Usage

### After a crash

```bash
# See what crashed
claude-recover

# Resume all crashed sessions in tmux (one tab per session)
claude-recover --tmux

# Just clean up stale entries
claude-recover --clean
```

### Check what's running

```bash
# Show all tracked sessions (alive + crashed)
claude-recover --list
```

### Example output

```
✗ 3 crashed session(s):

  1. personal_worker
     ID:      fd7b2ec7-ead...
     Started: 2026-04-27T06:59
     Dir:     /home/user/projects/my-project
     Branch:  main
     Context: lets work on the new API endpoint...

  2. toran
     ID:      a77157ff-7e2...
     Started: 2026-04-27T10:54
     Dir:     /home/user/projects/toran
     Context: help me understand what I'm working on...

Resume commands:
  claude-recover --tmux     # Open all in tmux
  claude --resume fd7b2ec7-ead9-42b8-a0a8-ed37e5df4fe1
  claude --resume a77157ff-7e2f-4ea3-a7c8-1d68058bbc67
```

## How It Works

### Tracking file (`~/.claude/active-sessions/<PID>.json`)

```json
{
  "session_id": "fd7b2ec7-ead9-42b8-a0a8-ed37e5df4fe1",
  "pid": 12345,
  "started_at": "2026-04-28T10:00:00+03:00",
  "cwd": "/home/user/projects/my-project",
  "git_branch": "main",
  "kind": "interactive",
  "tmux_session": "work",
  "tmux_window": "3:api-dev"
}
```

### Self-cleaning

Each `SessionStart` hook also garbage-collects stale files from previous crashes, so the directory stays clean over time.

### What gets tracked

- Only **interactive** sessions (not subagents or pipeline steps)
- Session ID, PID, working directory, git branch
- tmux session/window info (if running in tmux)
- Start timestamp

## Requirements

- Claude Code CLI
- Python 3.6+
- bash
- tmux (optional, for `--tmux` recovery)

## Uninstall

```bash
bash uninstall.sh
```

## License

MIT
