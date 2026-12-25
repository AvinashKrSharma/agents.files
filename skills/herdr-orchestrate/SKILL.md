---
name: herdr-orchestrate
description: "Orchestrate multiple coding agents via Herdr (CLI or desktop app, auto-detected). Use when you need to spawn, prompt, and coordinate child agents from a parent session. Handles permission inheritance, lifecycle management, and result collection."
---

# herdr-orchestrate -- Multi-Agent Orchestration via Herdr

You are an orchestrator agent running inside Herdr (CLI or desktop app). You spawn child agents in separate **tabs** (one per independent task), with sub-agents as **panes within that tab** where the backend supports it. The user talks only to you.

**IMPORTANT: Do NOT use the native Claude Code `Agent` tool for parallel work. Spawn real herdr agents with `herdr-agent`.**

All commands go through one helper, `herdr-agent` (`~/agents/files/herdr/agent.sh`), which detects the backend and runs the right `herdr` / `herdr-core` commands. Never call those directly.

## Prerequisites

```bash
herdr-agent backend    # {"backend": "cli"} or {"backend": "desktop"}
```

If it errors ("not inside herdr"), tell the user you're not in a Herdr-managed terminal and stop. Override detection with `HERDR_BACKEND=cli|desktop`.

## Backends

| | CLI (`herdr`) | Desktop (`herdr-core`) |
|---|---|---|
| New tab | labelled tab, `--no-focus` | new tab in your space; `--label` ignored (warning) |
| Sub-agent pane | real split of `--pane` | no split: `spawn-pane` makes a new tab (warning) |
| `close-tab` | closes tab | no-op (tab ends with its terminal) |
| Timeouts | seconds in `herdr-agent` (converted to ms) | seconds |

`tab_id` / `pane_id` are terminal addresses on desktop (same value). Everything else behaves the same.

## Hierarchy

```
Workspace
├── Orchestrator Tab (you)
├── Task Tab: "frontend plan"       ← one tab per independent task
│   ├── Pane: frontend-plan         ← lead agent (root pane)
│   └── Pane: frontend-research     ← sub-agent (CLI only; split from lead)
└── Task Tab: "pr review"
    └── Pane: pr-reviewer
```

- **Independent tasks** → new tab: `herdr-agent spawn-tab`
- **Sub-work within a task** → `herdr-agent spawn-pane --pane <pane-id>`

## Spawning a Task Tab

```bash
herdr-agent spawn-tab <name> --label "<short-title>"
herdr-agent spawn-tab <name> --label "<short-title>" --cwd /path/to/repo
herdr-agent spawn-tab <name> --label "<short-title>" --task "<initial prompt>" -- --model sonnet
```

- Starts a Claude child with `--permission-mode bypassPermissions`, no focus steal
- `--task` sends an initial prompt without waiting; use `prompt` to send and wait
- Returns JSON: `{"backend": "...", "agent": "...", "tab_id": "...", "pane_id": "..."}`

**Save `pane_id`** — needed for sub-agents in the same tab.

```bash
R=$(herdr-agent spawn-tab frontend-plan --label "frontend" --cwd ~/git/myapp)
PANE=$(echo "$R" | python3 -c "import json,sys; print(json.load(sys.stdin)['pane_id'])")
```

## Spawning Sub-Agents Within a Tab

```bash
herdr-agent spawn-pane <name> --pane "$PANE" --direction down
herdr-agent spawn-pane <name> --pane "$PANE" --direction right --cwd /other/path
```

**Always pass `--pane`.** Without it (CLI) the pane splits from the orchestrator tab — don't. On desktop this opens a new tab instead.

## Prompting and Reading Results

```bash
# Send work and block until the child settles (idle/done/blocked); default 180s
herdr-agent prompt <name> "<task>" --timeout 120

# Read the result
herdr-agent read <name> --lines 120

# Current state
herdr-agent status <name>
```

For long tasks use `--timeout 300`. If output is truncated, have the child write to a temp file and read that.

## Handle Blocked State

If prompt returns `blocked`, the child hit an interactive dialog. Read first, then decide:

```bash
herdr-agent read <name> --lines 30
herdr-agent keys <name> enter   # approve
herdr-agent keys <name> esc     # cancel
```

Never blindly approve — always read first.

## Completing and Closing Child Agents

### 1. Have the child persist its work

```bash
herdr-agent prompt <name> "You are about to be closed. Do these 2 things:
1. Write a summary of everything you did and found to ~/agents/memory/scratch/<task-name>/findings.md
2. Print the exact command to resume this session: run 'claude sessions list --json 2>/dev/null | python3 -c \"import json,sys; sessions=json.load(sys.stdin); print(sessions[0][\\\"id\\\"] if sessions else \\\"unknown\\\")\"' and then print: 'To resume: claude --resume <session-id>'
Do both now." --timeout 60
```

### 2. Read and record the resume command

```bash
herdr-agent read <name> --lines 30
```

Save the session ID and resume command.

### 3. Close the agent, then the tab

```bash
herdr-agent close <name>
herdr-agent close-tab <tab_id>   # after all agents in the tab are closed (no-op on desktop)
```

### 4. Report to the user

- What each child did (brief)
- Where findings are saved (file path)
- How to resume each session (`claude --resume <session-id>`)

## Parallel Independent Tasks

```bash
herdr-agent spawn-tab frontend-plan --label "frontend"
herdr-agent spawn-tab pr-review --label "pr review"
herdr-agent spawn-tab bug-fix --label "fix PROJ-123"

herdr-agent prompt frontend-plan "Plan the frontend architecture for..." --timeout 180 &
herdr-agent prompt pr-review "Review PR #42..." --timeout 180 &
herdr-agent prompt bug-fix "Fix the bug described in PROJ-123..." --timeout 180 &
wait

for agent in frontend-plan pr-review bug-fix; do
  echo "=== $agent ==="
  herdr-agent read "$agent" --lines 120
done
```

## Implementer Worker

Run an approved plan (`~/agents/memory/<repo>/todo.md`) in a visible tab. One implementer per plan.

```bash
herdr-agent spawn-tab impl-<repo> --label "impl <repo>" --cwd /path/to/repo -- --agent implementer
herdr-agent prompt impl-<repo> "Execute the plan at ~/agents/memory/<repo>/todo.md" --timeout 600
```

If still running after the timeout, re-check (don't re-prompt):

```bash
herdr-agent read impl-<repo> --lines 60
herdr-agent wait impl-<repo> --timeout 600   # re-wait only; never re-prompt
```

Before closing it, review `git diff` and the test output in the repo.

## Label Convention

Short, descriptive titles inferred from the task:
- "frontend plan" — not "frontend-plan-agent-tab"
- "PR #42 review" — not "code-review-pr-42-tab"
- "fix PROJ-123" — not "bugfix-proj-123-implementation"

## Agent Naming Conventions

Names must match `[a-z][a-z0-9_-]{0,31}`, unique among live agents.

- `reviewer` — code review
- `impl-frontend` / `impl-backend` — implementation
- `test-runner` — test execution
- `scout` — research/exploration
- `critic` — adversarial review
- `bugfix-TICKET` — autonomous bug fix

## Rules

1. **Never use the native `Agent` tool when this skill is active.** Herdr tabs and panes only.
2. **Independent tasks → new tab.** Never split a new pane in the orchestrator tab for independent work.
3. **Sub-work → pane within the task's tab.** Use `--pane <id>` to target the right tab.
4. **`--permission-mode bypassPermissions` on every child.** Non-negotiable. Use `herdr-agent spawn-*`.
5. **Never steal focus** from the orchestrator tab (helper handles this).
6. **Read before synthesizing.** Always `herdr-agent read` before reporting to the user.
7. **Don't re-prompt on timeout.** Timeout doesn't prove the prompt failed. Check state first.
8. **One task per child.** Don't overload a single agent with unrelated work.
9. **Close completed children, then the tab.** After reading results and persisting findings, `close` then `close-tab`. Report resume commands to the user.
10. **Never close a child the user might still need.** Only close after fully consuming the child's output.
