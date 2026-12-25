---
name: stack-sync
description: "Restack a linear PR stack described by stack.md: after a lower PR changed, rebase every descendant onto its updated parent; after a parent squash-merged, rebase the child onto base and retarget its PR. Use when the user says 'restack', 'sync the stack', 'PR N merged', or after addressing review feedback on a lower PR."
disable-model-invocation: true
model: sonnet
---

# Stack Sync

Keep a linear stack (rows in `stack.md`, see `/stack-next`) consistent with its parents. Never touches `base` itself. Only for split stacks; while an integration branch is unsplit, rebase it onto `origin/<base>` instead (see `/stack-split`).

## Process

### 1. Read state
- Load `stack.md`; `cd` to its repo; require a clean working tree (else stop and tell the user).
- `git fetch origin --prune`.
- For every row with a PR: `gh pr view <N> --json state,baseRefName,headRefOid,mergeCommit`. Mark rows whose PR is `MERGED` as `merged` in stack.md.

### 2. Retarget children of merged parents (squash-merge safe)
For the first open row whose parent row is `merged`:
- `old_parent` = the merged parent's **last known tip**: `git rev-parse origin/<parent-branch>` if it still exists, else the PR's `headRefOid`.
- `git switch <top-of-stack>` then `git rebase --update-refs --onto origin/<base> <old_parent>`. This drops the parent's commits, which landed on base as one squash commit, and moves every descendant branch in one pass.
- `gh pr edit <child PR> --base <base>`; set the row's `parent` to the base branch name (e.g. `master`).

### 3. Cascade
Walk the remaining open rows top-down. For each child whose parent tip moved, meaning `git merge-base --is-ancestor <parent> <child>` fails:
- `old_tip` = the changed parent's tip **before** its rewrite, which is the commit the child currently forks from. Use `git merge-base <parent-old-ref> <child>`, the remote ref `origin/<parent>` before the force-push, or the reflog `<parent>@{1}`.
- One pass from the top: `git switch <top-of-stack>`, then `git rebase --update-refs --onto <changed-parent> <old_tip>`. Every intermediate branch ref moves with it.
- Never use plain `git rebase <parent>` here. After an amend or rewrite it replays the parent's old commits and conflicts.

### 4. Conflicts
On any conflict, follow `/resolving-merge-conflicts`. Use the tickets and PRs as the source of intent. Never `--abort` silently. If the intent is genuinely ambiguous, stop and ask.

### 5. Verify + push
- For each rewritten branch, run the stack.md `pre-push` commands. A changed lockfile or shared file gets at least lint+build on the top branch.
- `git push --force-with-lease=<branch>:<expected-old-sha> origin <branch>` for each rewritten branch, bottom-up. Plain `--force`/`-f` is forbidden (the hook blocks it). Branches must carry the configured prefix.
- Update stack.md: parents, statuses.

### 6. Report
≤5 bullets: what merged, what was retargeted or rebased, conflicts resolved, and gate results. Then stop.
