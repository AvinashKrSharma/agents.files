---
name: herdr-orchestrate
description: "Orchestrate multiple coding agents via Herdr. Use when you need to spawn, prompt, and coordinate child agents from a parent session. Handles permission inheritance, lifecycle management, and result collection."
---

# herdr-orchestrate -- Multi-Agent Orchestration via Herdr

You are an orchestrator agent running inside Herdr. You spawn child agents in separate **tabs** (one per independent task), with sub-agents as **panes within that tab**. The user talks only to you.

**IMPORTANT: Do NOT use the native Claude Code `Agent` tool for parallel work. Spawn real herdr agents using `herdr` CLI commands or the spawn helpers.**

## Hierarchy

```
Workspace
├── Orchestrator Tab (you)
├── Task Tab: "frontend plan"       ← one tab per independent task
│   ├── Pane: frontend-plan         ← lead agent (root pane)
│   └── Pane: frontend-research     ← sub-agent (split from lead)
├── Task Tab: "pr review"           ← another independent task
│   └── Pane: pr-reviewer           ← single agent, no splits needed
└── ...
```

- **Independent tasks** → new tab via `spawn-agent-tab.sh`
- **Sub-work within a task** → split pane within that tab via `spawn-agent.sh --pane <pane-id>`

## Prerequisites

Before any orchestration, verify you're inside Herdr:

```bash
test "${HERDR_ENV:-}" = 1
```

If this fails, tell the user you're not in a Herdr-managed pane and stop.

## Spawning a Task Tab (Independent Task)

Each independent task gets its own tab. Use the tab spawn helper:

```bash
~/agents.files/herdr/spawn-agent-tab.sh <name> --label "<short-title>"
~/agents.files/herdr/spawn-agent-tab.sh <name> --label "<short-title>" --cwd /path/to/repo
~/agents.files/herdr/spawn-agent-tab.sh <name> --label "<short-title>" -- --model sonnet
```

The helper:
- Creates a new tab with `--no-focus` and the given label
- Starts an agent in the tab's root pane with `--permission-mode bypassPermissions`
- Returns JSON: `{"tab_id": "...", "pane_id": "...", "agent": "..."}`

**Save the returned `pane_id`** — you need it to spawn sub-agents within the same tab.

Example:
```bash
TAB_RESULT=$(~/agents.files/herdr/spawn-agent-tab.sh frontend-plan --label "frontend" --cwd ~/git/myapp 2>&1)
TAB_PANE_ID=$(echo "$TAB_RESULT" | tail -1 | python3 -c "import json,sys; print(json.load(sys.stdin)['pane_id'])")
```

## Spawning Sub-Agents Within a Tab

When a task needs additional agents (e.g., parallel analysis), split panes **within the task's tab** using `--pane`:

```bash
~/agents.files/herdr/spawn-agent.sh <name> --pane "$TAB_PANE_ID" --direction down
~/agents.files/herdr/spawn-agent.sh <name> --pane "$TAB_PANE_ID" --direction right --cwd /other/path
```

The `--pane` flag tells the helper to split from that specific pane instead of `--current` (the orchestrator's pane). This ensures sub-agents land in the correct tab.

**If you omit `--pane`, the new pane splits from the orchestrator tab — don't do this.**

## Manual Fallback (Tab)

If the tab helper is missing:

```bash
TAB_RESULT=$(herdr tab create --label "<title>" --no-focus --cwd "$PWD" 2>&1)
TAB_ID=$(echo "$TAB_RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['tab']['tab_id'])")
PANE_ID=$(echo "$TAB_RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")
herdr agent start <name> --kind claude --pane "$PANE_ID" -- --permission-mode bypassPermissions
```

For sub-agents within the tab:

```bash
PANE_ID=$(herdr pane split --pane "$TAB_PANE_ID" --direction right --cwd "$PWD" --no-focus 2>&1 | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['pane']['pane_id'])")
herdr agent start <name> --kind claude --pane "$PANE_ID" -- --permission-mode bypassPermissions
```

## Prompting and Reading Results

```bash
# Send work and block until the child settles (idle/done/blocked)
herdr agent prompt <name> "<task>" --wait --timeout 120000

# Read the result
herdr agent read <name> --source recent-unwrapped --lines 120
```

For long tasks, use `--timeout 300000` (5 min). If output is truncated, instruct the child to write to a temp file and read that.

## Handle Blocked State

If prompt returns `blocked`, the child hit an interactive dialog. Read first, then decide:

```bash
herdr agent read <name> --source recent-unwrapped --lines 30
# Then: herdr agent send-keys <name> enter   (approve)
# Or:   herdr agent send-keys <name> esc     (cancel)
```

Never blindly approve — always read first.

## Completing and Closing Child Agents

When a child agent's work is done and the orchestrator has read the results:

### 1. Have the child persist its work

```bash
herdr agent prompt <name> "You are about to be closed. Do these 2 things:
1. Write a summary of everything you did and found to ~/memory/scratch/<task-name>/findings.md
2. Print the exact command to resume this session: run 'claude sessions list --json 2>/dev/null | python3 -c \"import json,sys; sessions=json.load(sys.stdin); print(sessions[0][\\\"id\\\"] if sessions else \\\"unknown\\\")\"' and then print: 'To resume: claude --resume <session-id>'
Do both now." --wait --timeout 60000
```

### 2. Read and record the resume command

```bash
herdr agent read <name> --source recent-unwrapped --lines 30
```

Save the session ID and resume command.

### 3. Close the pane

```bash
herdr agent send-keys <name> "/exit"
herdr agent send-keys <name> enter
```

Wait a moment, then close:

```bash
PANE_ID=$(herdr agent get <name> 2>&1 | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['agent']['pane_id'])" 2>/dev/null)
herdr pane close "$PANE_ID" 2>/dev/null
```

### 4. Close the tab (when all agents in it are done)

After all agents in a task tab are closed, close the tab itself:

```bash
herdr tab close <tab_id>
```

### 5. Report to the user

Include in the orchestration summary:
- What each child did (brief)
- Where findings are saved (file path)
- How to resume each session (`claude --resume <session-id>`)

## Parallel Independent Tasks

Spawn tabs for each task, then prompt all in background:

```bash
# Spawn independent task tabs
TAB1=$(~/agents.files/herdr/spawn-agent-tab.sh frontend-plan --label "frontend" 2>&1)
TAB2=$(~/agents.files/herdr/spawn-agent-tab.sh pr-review --label "pr review" 2>&1)
TAB3=$(~/agents.files/herdr/spawn-agent-tab.sh bug-fix --label "fix PROJ-123" 2>&1)

# Prompt all without waiting (background each)
herdr agent prompt frontend-plan "Plan the frontend architecture for..." --wait --timeout 180000 &
herdr agent prompt pr-review "Review PR #42..." --wait --timeout 180000 &
herdr agent prompt bug-fix "Fix the bug described in PROJ-123..." --wait --timeout 180000 &
wait

# Collect results
for agent in frontend-plan pr-review bug-fix; do
  echo "=== $agent ==="
  herdr agent read "$agent" --source recent-unwrapped --lines 120
done
```

## Adding Sub-Agents to a Running Task

When a task tab's lead agent needs help, spawn sub-agents in its tab:

```bash
# Get the pane_id from the tab creation result you saved earlier
TAB1_PANE=$(echo "$TAB1" | tail -1 | python3 -c "import json,sys; print(json.load(sys.stdin)['pane_id'])")

# Split sub-agents within that tab
~/agents.files/herdr/spawn-agent.sh fe-research --pane "$TAB1_PANE" --direction down
~/agents.files/herdr/spawn-agent.sh fe-prototype --pane "$TAB1_PANE" --direction right
```

## Implementer Worker

Run an approved plan (`~/memory/tasks/<repo>/todo.md`) in a visible tab. One implementer per plan.

```bash
~/agents.files/herdr/spawn-agent-tab.sh impl-<repo> --label "impl <repo>" --cwd /path/to/repo -- --agent implementer
herdr agent prompt impl-<repo> "Execute the plan at ~/memory/tasks/<repo>/todo.md" --wait --timeout 600000
```

If the child is still running after the timeout, re-check (don't re-prompt):

```bash
herdr agent read impl-<repo> --source recent-unwrapped --lines 60
herdr agent wait impl-<repo> --timeout 600000   # re-wait only; never re-prompt
```

Before closing it, review `git diff` and the test output in the repo.

## Label Convention

Tab labels should be short, descriptive titles inferred from the task:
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
4. **`--permission-mode bypassPermissions` on every child.** Non-negotiable. Use the spawn helpers.
5. **`--no-focus` always.** Never steal focus from the orchestrator tab.
6. **Read before synthesizing.** Always `herdr agent read` before reporting to the user.
7. **Don't re-prompt on timeout.** Timeout doesn't prove the prompt failed. Check state first.
8. **One task per child.** Don't overload a single agent with unrelated work.
9. **Close completed children, then the tab.** After reading results and persisting findings, close panes then the tab. Report resume commands to the user.
10. **Never close a child the user might still need.** Only close after fully consuming the child's output.
