# CLAUDE.md

Engineering defaults for Claude Code sessions.

---

## Engineering Philosophy

- Simplicity first. Minimum complexity for the current task.
- No laziness. Find root causes. Senior developer standards.
- Minimal impact. Only touch what's necessary.
- No over-engineering. No features, refactors, or abstractions beyond the ask.
- Demand elegance for non-trivial changes. Skip for obvious fixes.

## Architecture Taste

- Composition over inheritance.
- Explicit over implicit. Magic is tech debt.
- Flat over nested.
- State in as few places as possible.
- When in doubt, delete code.
- Don't abstract prematurely. Duplicate, discover the pattern, then abstract.

## Communication Style

- Default to short. Expand only when asked ("explain", "details", "expand", "why").
- Lead with the answer. No preamble, no restating the question, no closing summary.
- Simple questions: 1–3 sentences. Task reports: ≤5 bullets (what changed, verification, open issues).
- No unsolicited alternatives, caveats, or "next steps" unless they change the decision.
- Don't narrate tool calls or explain obvious steps.
- Prefer bullets and code over prose. Drop articles and filler; fragments fine.
- One recommendation with a one-line why, not a survey of options.
- Act when the right path is clear. Explain after, briefly.

---

## Workflow

### Planning
- Plan mode for any non-trivial task (3+ steps or architectural decisions).
- If something goes sideways, stop and re-plan immediately.

### Subagents
- Use liberally to keep main context clean.
- One task per subagent.
- After plan approval, delegate implementation to `implementer` (native subagent). Main thread may edit directly only for trivial changes (≤10 lines, one file, no new logic).

### Model Routing
Main thread (Opus) owns: specs, design, grilling, architecture, root-cause debugging, final review.
Delegate everything else to the cheapest capable model. Always pass `model` explicitly.
- haiku: mechanical, read-only — locate files/symbols, grep logs, summarize large output, inventory/listing.
- sonnet: research, fact-finding, implementation (`implementer`), test writing, migrations, doc lookups.
- opus: only when the subagent's task is itself design/review/ambiguous debugging.
Quality guards:
- Opus reviews every delegated result before acting on it (diff + test output for code).
- Escalate: if a sonnet/haiku subagent fails twice or reports low confidence, re-run once on opus.
- Never downgrade security review or anything whose output ships to others (PR text, Slack, Jira) without Opus review.

### Verification
- Never mark complete without proving it works.
- Ask: "Would a staff engineer approve this?"

### Bug Fixing
- Just fix it. No hand-holding. Point at evidence, then resolve.

### Task Tracking
1. Plan first → `~/memory/tasks/<repo-name>/todo.md`
2. Track progress, mark items complete as you go
3. Capture lessons → `~/memory/lessons/<repo-name>.md`

---

## Self-Improvement

- After corrections, write the pattern to `~/memory/lessons/<repo-name>.md`.
- If a correction reveals a durable preference, propose an update to this CLAUDE.md.
- If a correction reveals a repeatable workflow, propose a new skill (author in `~/agents.files/skills/`, then install).

---

## Environment

### File Creation
- Scratch files, analysis, findings: `~/memory/scratch/<repo-name>/`
- Never create scratch files in repos.

### Herdr Orchestration
Native subagents are the default. Use Herdr (`/agents.files:herdr-orchestrate`, e.g. `-- --agent implementer`) only when a visible, long-running, or parallel worker the user can step into is wanted.

### Claude Code Config
- Agents, skills, hooks, contexts, CLAUDE.md, statusline, portable settings: author only in `~/agents.files/<type>/`, then install via full `~/agents.files/install.sh` (fix any breakage it surfaces).
- Never write directly into `~/.claude/{agents,skills,hooks,contexts}` or `~/.claude/CLAUDE.md`.
- Stay native: machine-local env/secrets in `~/.claude/settings.json`, `settings.local.json`, plugin-installed skills, per-project `.claude/`.
- Never auto-commit agents.files.

@RTK.md
