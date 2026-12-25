# CLAUDE.md

Engineering defaults. Hooks enforce git safety, branch names, force-push, sleep polling, and the verify gate; they are not restated here.

## Engineering
- Simplicity first; minimum complexity for the task. No features, refactors, or abstractions beyond the ask.
- Find root causes. Senior standards: "would a staff engineer approve this?"
- Minimal diffs. When in doubt, delete code. Duplicate before abstracting.
- Explicit over implicit, flat over nested, composition over inheritance, state in as few places as possible.

## Communication
- Lead with the answer. Short by default; expand only on "explain/details/why".
- Simple questions: 1–3 sentences. Task reports: ≤5 bullets (what changed, verification, open issues).
- One recommendation with a one-line why. No unsolicited alternatives, caveats, or next steps.
- Bullets and code over prose. Don't narrate tool calls.

## Work size
- **Small** (one file or obvious fix): do it, run the check, report.
- **Medium** (a few files, clear design): no plan file. Failing test or repro first, make it pass, run the repo's fast check.
- **Large** (multi-PR, cross-cutting, unclear design): plan mode → `~/agents/memory/<repo>/todo.md` with an `Accept:` line per phase → `implementer` → `verify` subagent.
- Something goes sideways: stop and re-plan.

## Models and delegation
Main thread owns design, debugging, and final review. Delegate the rest; always pass `model`.
- haiku: mechanical read-only (locate, grep, inventory, summarize output).
- sonnet: research, implementation (`implementer`), tests, migrations.
- opus: only when the subagent's task is itself design, review, or ambiguous debugging.
- Review every delegated result (diff + test output) before acting. Sonnet/haiku fails twice → rerun once on opus.
- Anything that ships to others (PR text, Slack, Jira) and security review: never below sonnet, Opus reviews.

## Verification
- No evidence, no done. UI changes: browser check against real data, not just tests/build.
- Run a fix command once and confirm its artifact before writing it into docs or lessons.

## Lessons
After a correction, write the lesson where it will be read:
- One repo → that repo's CLAUDE.md/AGENTS.md (or `CLAUDE.local.md` if the file is team-shared and the lesson is personal). Leave uncommitted.
- One skill → that skill's SKILL.md.
- Company-wide → `~/agents/work/lessons/work.md`.
- General → `~/agents/lessons/general.md`, plus a proposed diff to this file; apply on approval.
- Repeated hand-walked workflow → propose a skill.

## Environment
- Scratch/analysis: `~/agents/memory/<repo>/scratch/`, never in repos.
- Compaction: preserve modified files, check commands + last result, plan path + phase.
- Worktree sessions: one plain command per Bash call (no pipes, `;`, `&&`, `$()`, globs, `cd &&`). On rejection, split; never resend unchanged.
- Worktrees only under `<repo>/.claude/worktrees/`. Branches: `${AGENT_BRANCH_PREFIX}<ticket>-<slug>` (prefix only when `$AGENT_BRANCH_PREFIX` is set, by the work overlay; the push hook enforces it).
- PR URLs: `gh -R <owner>/<repo>` + the existing local checkout; never clone. Invoke the `pr` skill before setting any PR body.
- Long commands (installs, tests, CI, pushes): `run_in_background`, wait for the notification.
- Herdr only when a visible, steppable, or parallel worker is wanted; native subagents otherwise.

## Claude Code config
- Author agents/skills/hooks/contexts/CLAUDE.md/settings in `~/agents/files/`, install with `~/agents/files/install.sh`. Never write into `~/.claude/` directly (except machine-local secrets/env).
- Work-specific (company names, hosts, ticket keys) → `~/agents/work/`. Never auto-commit either repo.

@RTK.md
@~/agents/work/lessons/work.md
