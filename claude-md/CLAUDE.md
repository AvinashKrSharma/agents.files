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
- UI changes: browser check against real data, not just tests/build.
- Non-trivial changes: run the `verify` subagent (fresh context) before reporting done. No evidence, no done.
- Run a fix command once and confirm its artifact before putting it in docs, warnings or lessons.
- Ask: "Would a staff engineer approve this?"

### Bug Fixing
- Just fix it. No hand-holding. Point at evidence, then resolve.

### Task Tracking
1. Plan first → `~/memory/tasks/<repo-name>/todo.md`, each phase with an `Accept:` line (evidence that proves done)
2. Track progress, mark items complete as you go
3. Capture lessons per Self-Improvement below

---

## Self-Improvement

After a correction, capture the lesson where it will be read:
- Repo-specific → add it to that repo's CLAUDE.md (or AGENTS.md) directly. Leave uncommitted; user reviews in the diff.
- General → append to `~/lessons/general.md`, then show a diff proposing the rule for `~/agents.files/claude-md/CLAUDE.md`. Apply only after approval.
- Work-wide (company, not one repo) → `~/agents.work/lessons/`.
- Repeatable workflow → propose a new skill (author in `~/agents.files/skills/`, or `~/agents.work/skills/` if work-specific, then install).

---

## Environment

### File Creation
- Scratch files, analysis, findings: `~/memory/scratch/<repo-name>/`
- Never create scratch files in repos.

### Compaction
When compacting, preserve: modified files, test/check commands and their last result, current plan path and phase.

### Git & GitHub
- Worktree sessions: one plain command per Bash call. No pipes, `;`, `&&`, `$()`, globs, `source`, or `cd <dir> &&` — the worktree guard rejects them. On rejection, split the command; never resend it unchanged.
- Invoke the `pr` skill before any `gh pr create` or `gh pr edit` that sets a body.
- PR URLs: parse owner/repo, use `gh -R <owner>/<repo>` and `~/git/<repo>`. Never clone.
- Long commands (installs, test runs, CI, pushes): `run_in_background` and wait for the notification. Never `sleep N; tail` or `while …; sleep` loops.
- Worktrees only under `<repo>/.claude/worktrees/`.
- New branches: `AvinashKrSharma-<ticket>-<slug>` (gh username; overrides repo `<LAST_NAME>-` conventions). The push hook rejects other prefixes and allows force only as `--force-with-lease`.

### Herdr Orchestration
Native subagents are the default. Use Herdr (`/agents.files:herdr-orchestrate`, e.g. `-- --agent implementer`) only when a visible, long-running, or parallel worker the user can step into is wanted.

### Claude Code Config
- Agents, skills, hooks, contexts, CLAUDE.md, statusline, portable settings: author only in `~/agents.files/<type>/`, then install via full `~/agents.files/install.sh` (fix any breakage it surfaces).
- Never write directly into `~/.claude/{agents,skills,hooks,contexts}` or `~/.claude/CLAUDE.md`.
- Stay native: machine-local env/secrets in `~/.claude/settings.json`, `settings.local.json`, plugin-installed skills, per-project `.claude/`.
- Work-specific skills/lessons (company names, internal hosts, ticket keys): `~/agents.work/`, never agents.files.
- Never auto-commit agents.files.

@RTK.md
