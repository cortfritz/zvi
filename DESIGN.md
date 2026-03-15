# All-Agents Dashboard -- Design

## System Overview

Every Claude Code session automatically registers itself via:

1. **Hook** (`~/.claude/hooks/agent-register.sh`) -- fires on `SessionStart`, `Stop`, `PostToolUse` to create/update session metadata mechanically
2. **CLAUDE.md instructions** -- tell the LLM to write rich context files (mission, todos, current operation, docs)

Registry lives at `~/.claude/agent-registry/{session_id}/`.

## Registry Directory Structure Per Session

```
~/.claude/agent-registry/
  {session_id}/
    session.md       # Hook-written: status, cwd, timestamps
    mission.md       # LLM-written: what this session is doing
    todos.md         # LLM-written: task checklist
    current.md       # LLM-written: what it's doing right now
    activity.md      # Hook-written: tool use timeline
    docs/            # LLM-written: copies of plans, PRDs, arch docs
      *.md
    inbox/           # Dashboard-written: messages TO the session
      {timestamp}.md
```

## File Ownership

| File | Written By | Reliability |
|------|-----------|-------------|
| session.md | Hook | Mechanical, always |
| activity.md | Hook | Mechanical, always |
| mission.md | LLM via CLAUDE.md | Best-effort |
| todos.md | LLM via CLAUDE.md | Best-effort |
| current.md | LLM via CLAUDE.md | Best-effort |
| docs/*.md | LLM via CLAUDE.md | Best-effort |
| inbox/*.md | Phoenix dashboard | Mechanical |

## Communication: Dashboard -> Session

### For running sessions (inbox pattern):

1. Phoenix app writes `~/.claude/agent-registry/{session_id}/inbox/{timestamp}.md`
2. CLAUDE.md instructs sessions to check inbox before each prompt
3. Session reads message, acts on it, deletes the file

### For idle/finished sessions (resume pattern):

1. Phoenix app runs: `claude --resume {session_id} -p "message"`
2. This continues the session with the new prompt
3. The hook fires again, updating registry files

## Phoenix LiveView App

### Dependencies

- `phoenix` / `phoenix_live_view`
- `file_system` -- watches `~/.claude/agent-registry/` for changes
- `nimble_parsec` or manual parsing for frontmatter
- `yaml_elixir` -- parse YAML frontmatter from markdown files

### Pages

1. **Dashboard** (`/`) -- grid of all sessions, color-coded by status (active/idle/stale)
2. **Session Detail** (`/sessions/{id}`) -- mission, todos, current op, activity timeline, docs
3. **Message Composer** -- send messages to a session's inbox or resume idle sessions

### LiveView Architecture

- `AgentRegistry.Watcher` -- GenServer using `:file_system` to watch registry dir
- On file change, broadcasts via PubSub to LiveView processes
- LiveViews subscribe and re-read relevant files
- Parsing module reads frontmatter + markdown body from registry files

### Session Status Logic

- **active**: `session.md` has `status: active` and `updated_at` within last 2 minutes
- **idle**: `session.md` has `status: idle`
- **stale**: `updated_at` older than 30 minutes with no activity

### Sending Messages

For a running session:
```elixir
def send_to_session(session_id, message) do
  timestamp = DateTime.utc_now() |> DateTime.to_iso8601()
  path = Path.join([registry_dir(), session_id, "inbox", "#{timestamp}.md"])
  File.write!(path, message)
end
```

For an idle session:
```elixir
def resume_session(session_id, message) do
  System.cmd("claude", ["--resume", session_id, "-p", message],
    stderr_to_stdout: true)
end
```
