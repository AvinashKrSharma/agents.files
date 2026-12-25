---
name: stack-next
description: "Implement the next ticket of a stacked-PR effort. Default (integration mode): build it as a WIP commit on one integration branch, run gates + a browser check, mark it built, no push. per-pr mode: branch off the previous slice, gates, open a PR, then stop. Use when the user says 'next slice', 'stack next', or passes a stack.md path."
disable-model-invocation: true
---

# Stack Next

One ticket per run, then **stop**. Integration mode (default): WIP commit on one integration branch, no push or PR; `/stack-split` cuts PRs later. `per-pr` mode: one PR per run, stop for review.

**Fresh session per run.** `stack.md`, the ticket, and the effort's `spec.md` / `reuse-map.md` / `decisions.md` are the whole context. If this conversation already holds other work (planning, an earlier ticket), don't start. Hand off the same command with `herdr-handoff-split` (see step 6).

Input: path to a `stack.md` (default: the only `~/agents/memory/<repo>/*/stack.md` for the current repo; if several, ask which).

## stack.md format

```markdown
# Stack: <effort>
repo: <abs repo path>
base: master
mode: integration   # integration | per-pr (default integration)
integration-branch: <branch-prefix><KEY>-<slug>   # integration mode only
epic: <KEY or none>
branch-prefix: <value of $AGENT_BRANCH_PREFIX, else empty>
pre-push:
- <command, e.g. yarn turbo run lint build --filter=@scope/pkg>
- <command>

| # | key | slug | branch | parent | pr | status |
|---|-----|------|--------|--------|----|--------|
| 1 | PROJ-1 | scaffold | | master | | todo |
| 2 | PROJ-2 | list-view | | (1) | | todo |
```

`status`: `todo` → `in-progress` → `built` (integration mode) → `pr-open` → `merged`; per-pr skips `built`. `parent` `(N)` = row N's branch.

## Process

### 1. Pick the ticket
- First row with `status: todo` whose parent row is `built`, `pr-open` or `merged` (or parent is `base`). If a row is `in-progress`, resume it instead.
- per-pr: if the parent is `pr-open` and its branch has moved on the remote since last run, tell the user to run `/stack-sync` first and stop.
- Fetch the ticket from the tracker (see the repo's `docs/agents/issue-tracker.md`; Jira → `getJiraIssue` view `evidence`). Its body is the spec for this slice. Also read the effort's local `spec.md` and `reuse-map.md` if they sit next to `stack.md`.

### 2. Branch
- `git fetch origin`.
- **integration**: if `integration-branch` doesn't exist, create it from `origin/<base>`; else `git switch` to it. Rows stay on this one branch; mark the row `in-progress`.
- **per-pr**: parent branch = `origin/<base>` for row 1 or merged parents, else the parent row's branch. `git switch -c <branch-prefix><KEY>-<slug> <parent>`. Record branch + `in-progress` in stack.md.
- Work in the repo the stack.md names. If the user is in a worktree, stay in it.

### 3. Implement
Integration mode: dispatch a fresh `implementer` subagent (sonnet) with the ticket, spec, reuse-map and the overrides below. Follow `/implement` **with these overrides** (they win over implement's defaults):
- **Test-after, not TDD.** Ignore "use /tdd". Implement the behaviour, then write tests per the repo's testing setup (its AGENTS.md / CLAUDE.md and referenced docs). Tests assert external behaviour, not implementation.
- **Repo standards are the bar.** Re-read the repo's AGENTS.md/CLAUDE.md and the docs they say to read before testing/APIs/new packages. Follow forbidden-import lists, styling/theming rules, i18n, naming.
- **Reuse first.** Before writing any component/hook/util/API call, search the repo (and `reuse-map.md`) for an existing one. New code only when nothing fits; say why in the PR.
- **Scope = this ticket only.** Don't pre-build later slices. Everything user-visible stays behind the effort's feature flag if one exists.
- Integration: one WIP commit `<KEY>: wip <summary>` (no `fixup!`; repo hooks may reject it). per-pr: one commit `<KEY>: <imperative summary>` plus the repo's commit attribution.

### 4. Gate
- Run every `pre-push` command from stack.md (long ones with `run_in_background`). Fix failures at the root; never bypass hooks (`--no-verify` is forbidden).
- **Browser gate** (both modes, UI changes): run the `ui-check` agent with the ticket's acceptance criteria. It loads every changed screen on the dev server against real data, exercises filters/time ranges, checks console errors and failed requests, and writes a SHA-stamped report + screenshots. When fidelity isn't behaviour-only, it compares against the POC. Fix and rerun until clean.
- per-pr: run `/code-review` (or the repo's review skill) on the diff vs the parent branch; fix confirmed findings. Integration mode skips per-ticket review; one review runs at `/stack-split`.
- Run the `verify` subagent if available, with the ticket's acceptance criteria as the plan.

### 5. Push + PR (per-pr only; integration mode skips to 6)
- `git push -u origin <branch>`.
- Invoke `Skill(pr)` now, on every run, even if it was loaded earlier in the session (compaction drops it). Write the body from the skill, never by copying a previous PR's body. Before `gh pr create`, check the body against the skill (repo template headings, Verification with **Not verified:** line, Door + Blast Radius). Add at the top of the description section: `Stack: #<prev PR> ← this ← (next)` and the ticket link. Note anything reused vs new.
- `gh pr create --base <parent branch> --head <branch> --title "<KEY>: <title>"` (`--draft` unless the user said otherwise). Base is the parent branch, **never** `base` unless row 1 / parent merged.
- If the previous PR exists, edit its body's Stack line to point at this PR.

### 6. Record + stop
- integration: `status: built`. No push, no PR. Report ≤5 bullets: commit, what it delivers, gates + browser result, open issues. When all rows are `built`, say so and suggest `/stack-split`.
- per-pr: `pr: #N`, `status: pr-open`. Report ≤5 bullets: PR URL, what it delivers, gates result, open issues.
- Update `<effort>/handoff.md`: the row just finished, open issues the next row must know about, and the next command.
- Then **stop**. Never start the next ticket in this session.
- **Auto-chain (integration mode only)**: if the row is `built`, every gate passed, and nothing needs the user, run `herdr-handoff-split "/stack-next <stack.md path>" --cwd <repo> --replace`. The next ticket starts in a fresh split.
- **Don't chain** when: per-pr mode (a PR waits for review), a gate failed or was skipped, an open issue needs a decision, or all rows are `built`. In that last case suggest `/stack-split` but don't launch it, since it pushes and opens PRs. In each of these cases, report and stop. If `herdr-handoff-split` exits 2 (not inside Herdr), tell the user to `/clear` and run the next command.
