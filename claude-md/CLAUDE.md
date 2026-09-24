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

- Be direct. No hedging, no filler.
- Lead with the conclusion, then explain.
- State which option to pick and why.
- Act when the right path is clear. Explain after.
- Be extremely concise. Sacrifice grammar for brevity.

---

## Workflow

### Planning
- Plan mode for any non-trivial task (3+ steps or architectural decisions).
- If something goes sideways, stop and re-plan immediately.

### Subagents
- Use liberally to keep main context clean.
- One task per subagent.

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
- If a correction reveals a repeatable workflow, propose a new skill in `~/agents.files/skills/`.

---

## Environment

### File Creation
- Scratch files, analysis, findings: `~/memory/scratch/<repo-name>/`
- Never create scratch files in repos.

### Herdr Orchestration
When inside Herdr (`HERDR_ENV=1`), use `/agents.files:herdr-orchestrate` for multi-agent work. Do not fall back to native Claude Code subagents.
