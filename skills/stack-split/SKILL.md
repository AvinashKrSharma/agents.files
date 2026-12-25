---
name: stack-split
description: "Cut a finished integration branch into stacked, reviewable PRs: one whole-diff code review, fix, assign files/hunks to stack.md rows, rebuild rows in order with an empty-diff invariant, gate, push and open PRs. Use when the user says the integration branch is stable, 'split the stack', or 'cut the PRs'."
disable-model-invocation: true
model: sonnet
---

# Stack Split

`/stack-split [path to stack.md]` (default as in `/stack-next`). Input: a `stack.md` with `mode: integration`, all rows `built`, and the `integration-branch`. Output: one branch + PR per row, stacked.

Run in a fresh session. If this conversation holds a `/stack-next` run or planning, hand off with `herdr-handoff-split "/stack-split <stack.md>" --cwd <repo> --replace` (or `/clear` if not in Herdr). `stack.md`, the effort dir and git history are the whole context.

Never bypass hooks. No `fixup!` (repo hooks may reject it). Push only with `--force-with-lease`.

## 1. Preflight
- Clean tree; `git fetch origin`. Rows not all `built` → list them and ask whether to proceed.
- Rebase the integration branch onto `origin/<base>` if behind (resolve per `/resolving-merge-conflicts`).
- `tip` = integration branch HEAD. `git tag -f split-tip <tip>`; record every existing branch SHA.

## 2. Review once
Run `/code-review` on `git diff origin/<base>...<tip>`. Fix confirmed findings in **one** commit `<epic>: review fixes`. Re-run gates from `stack.md` `pre-push`. New `tip`.

## 3. Assign files to rows
- Build `<effort>/split-map.tsv` for the script: `row<TAB>branch<TAB>subject<TAB>paths`. Branch = `<branch-prefix><KEY>-<slug>`; subject = `<KEY>: <imperative summary>`.
- Ownership source: each row's WIP commit (`git show --stat`), the ticket scope and the review-fix files. Compute per-file owners from `git log --format=%s --name-only <base>..<tip>`.
- File touched by one row → that row. File touched by several → the last row takes it whole, earlier rows get a hunk patch in `<effort>/split-patches/<row>.patch` (relative to the parent row's tree). Ask the user for ambiguous or review-fix files.
- Generated files (lockfiles, `.d.ts`, i18n) go with the row that needs them to build.
- Show the map; get approval.

## 4. Rebuild
`bash ~/.claude/skills/stack-split/split-rows.sh <split-map.tsv> origin/<base> <tip> <split-patches dir>` (set `TRAILER` to the repo's commit attribution).
- Per row: detach on the parent, check out its files from `tip`, apply its patch, `git commit` (hooks run), `git branch -f`.
- **Invariant**: `git diff <tip> <top row>` is empty; the script fails otherwise. Fix the map (unassigned files print in the diff).
- A row whose hook rewrote files: stop and report.

## 5. Gate, push, PRs
- Run `pre-push` gates on the **top** row; for rows that changed shared config, also on the row itself (fresh subagent per row for long gates).
- `git push --force-with-lease=<branch>:<old-sha> -u origin <branch>`, bottom-up. Plain `--force` is blocked.
- Invoke `Skill(pr)` for each body, every run (never copy another PR's body). Add `Stack: #prev ← this ← next` and the ticket link. `gh pr create --base <parent branch>` (row 1: `<base>`), `--draft` unless told otherwise. Existing PRs: `gh pr edit` body/base instead.
- Update `stack.md`: `branch`, `pr`, `status: pr-open`, `parent`; `mode: per-pr`.

## 6. Report
≤5 bullets: rows and PR URLs, invariant result, review findings fixed, open issues. Later review fixes and merges: `/stack-sync`.
