# Zvi

A real-time dashboard for tracking and communicating with multiple Claude Code sessions.

Zvi gives you a bird's-eye view of every Claude Code agent running on your machine -- what each one is working on, its task list, current operation, and activity timeline. You can also send messages to running agents or resume idle ones directly from the browser.

## How It Works

Two mechanisms keep the dashboard fed with data:

**Hooks (mechanical, always fires):** A shell script at `~/.claude/hooks/agent-register.sh` runs on every `SessionStart`, `Stop`, and `PostToolUse` event. It writes `session.md` (status, timestamps, working directory) and `activity.md` (tool use timeline) into a per-session directory under `~/.claude/agent-registry/{session_id}/`.

**CLAUDE.md instructions (LLM-written, best-effort):** Global instructions in `~/.claude/CLAUDE.md` tell each Claude Code session to maintain richer files in its registry directory: `mission.md`, `todos.md`, `current.md`, and copies of planning documents in `docs/`. These are written by the LLM itself, so they contain the kind of high-level context a human operator actually wants to see.

The Phoenix LiveView app watches the registry directory using `file_system` and pushes updates to connected browsers in real time via PubSub.

## Registry Structure

```
~/.claude/agent-registry/
  {session_id}/
    session.md       # Hook: status, cwd, timestamps
    mission.md       # LLM: overall goal and approach
    todos.md         # LLM: task checklist
    current.md       # LLM: what it's doing right now
    activity.md      # Hook: tool use timeline
    docs/            # LLM: architecture, PRDs, plans
    inbox/           # Dashboard: messages TO the agent
```

## Communicating With Agents

**Running agents (inbox drop):** The dashboard writes a markdown file into the agent's `inbox/` directory. The CLAUDE.md instructions tell agents to check their inbox before processing each prompt and incorporate any messages found there.

**Idle agents (resume):** For sessions that have finished responding, the dashboard can invoke `claude --resume {session_id} -p "message"` to continue the conversation.

**API endpoint:** `POST /api/sessions/:id/message` with a `message` parameter drops a message into any agent's inbox, useful for scripting or external integrations.

## Setup

### 1. Install the hook

The hook script should already be at `~/.claude/hooks/agent-register.sh`. If not:

```bash
# The script is also in this repo at DESIGN.md for reference
chmod +x ~/.claude/hooks/agent-register.sh
```

Make sure `~/.claude/settings.json` includes the hooks configuration:

```json
{
  "hooks": {
    "SessionStart": [{"matcher": "", "hooks": [{"type": "command", "command": "~/.claude/hooks/agent-register.sh"}]}],
    "Stop": [{"matcher": "", "hooks": [{"type": "command", "command": "~/.claude/hooks/agent-register.sh"}]}],
    "PostToolUse": [{"matcher": "", "hooks": [{"type": "command", "command": "~/.claude/hooks/agent-register.sh", "timeout": 5}]}]
  }
}
```

### 2. Install the CLAUDE.md additions

The Agent Registry section should already be in `~/.claude/CLAUDE.md`. This tells every new Claude Code session to write mission, todos, current operation, and docs files to the registry.

### 3. Run the dashboard

```bash
cd zvi
mix setup
mix phx.server
```

Visit [http://localhost:4000](http://localhost:4000).

## Pages

- **Dashboard** (`/`) -- Grid of all agent sessions, color-coded by status (active/idle/stale), filterable. Shows project name, mission summary, current operation, and task progress.
- **Session Detail** (`/sessions/:id`) -- Full view of a single agent: mission, todos, current operation, activity timeline, attached documents, and a message composer.

## Requirements

- Elixir 1.15+
- Claude Code with hooks support

---

## About the Name

Zvi Aharoni (1921--2012) was a Mossad field operative best known for his role in tracking down Adolf Eichmann in Buenos Aires in 1960. Working from fragmentary leads, Aharoni methodically located and positively identified Eichmann, enabling the team that captured him and brought him to trial in Jerusalem. Aharoni's particular skill was patient, systematic surveillance -- maintaining awareness of a target's movements, patterns, and status over extended periods, then acting on that intelligence at the right moment.

This project does something similar for a less consequential domain: it tracks the movements and status of Claude Code agents across your machine, maintaining a live picture of what each one is doing, and lets you direct them when the moment calls for it.
