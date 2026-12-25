---
name: pr-feedback
description: "Address review feedback on your own PR end to end: fetch unresolved comments, fix, push, reply, resolve threads, fix merge conflicts and CI. Use when the user says a PR 'got comments', 'address the feedback', 'fix the review comments', or pastes their PR URL with review activity."
model: sonnet
---

# pr-feedback -- Address review feedback on your PR

One pass, in order. Batch everything; never loop comment-by-comment through fetch → fix → push.

## Rules

- Sessions start in `~/git`, not in the repo. Every `gh` call takes `-R <OWNER>/<REPO_NAME>`; every `git` call takes `-C <WT>`. Never clone.
- `<DIR>` = `/tmp/pr-feedback-<NUMBER>` (scratch).
- Replies and thread resolution are visible to others: show the drafts and get one confirmation before posting (step 4).
- Push yourself (step 6). The git guardrail hook only blocks pushes to master/main and to branches without the user's prefix; never claim a push is blocked without having tried it. If a push fails, report the real error (e.g. a pre-push hook failure) and fix the cause; never use `--no-verify`.

## 1. Locate

1. Parse `<OWNER>/<REPO_NAME>/<NUMBER>` from the PR URL in `$ARGUMENTS`. Bare number → only if cwd is in a repo (`gh repo view --json nameWithOwner`); else ask for the URL.
2. `<REPO>` = `~/git/<REPO_NAME>`. Missing → stop and tell the user.
3. `gh pr view <NUMBER> -R <OWNER>/<REPO_NAME> --json headRefName,baseRefName,headRefOid,mergeable,mergeStateStatus,author`
   The PR author must be the current user (`gh api user --jq .login`); otherwise this is someone else's PR — suggest `code-review` and stop.
4. `<WT>` = the worktree on `headRefName` from `git -C <REPO> worktree list`. None →
   `git -C <REPO> fetch -q origin <headRefName>` then `git -C <REPO> worktree add ~/git/<REPO_NAME>-pr<NUMBER> <headRefName>`.
5. `<WT>` must be clean and not behind `origin/<headRefName>` (`git -C <WT> status -sb`). Dirty → stop and ask. Behind → `git -C <WT> pull --ff-only`.

## 2. Fetch (one call each, to files)

```bash
mkdir -p <DIR>
gh api graphql -F owner=<OWNER> -F repo=<REPO_NAME> -F n=<NUMBER> -f query='
query($owner:String!,$repo:String!,$n:Int!){repository(owner:$owner,name:$repo){pullRequest(number:$n){
  reviewThreads(first:100){nodes{id isResolved isOutdated path line
    comments(first:50){nodes{databaseId author{login} body createdAt}}}}
  reviews(last:50){nodes{author{login} state body submittedAt}}
  comments(last:50){nodes{author{login} body createdAt}}}}}' > <DIR>/feedback.json
gh pr checks <NUMBER> -R <OWNER>/<REPO_NAME> > <DIR>/checks.txt
```

Feedback to address = unresolved threads (skip threads where the last comment is yours and no one replied after it), plus non-empty review bodies and PR comments from others posted after your last push. Ignore bot noise (coverage, bundle-size reports) unless it's a failing gate.

## 3. Triage

For each item, read the code at the comment and decide one of:
- **Fix** — valid; note the intended change.
- **Reply** — question, or you disagree; draft a short, technical answer. Disagree only with a concrete reason.
- **Skip** — already addressed or out of scope; draft a one-line reply saying so (and offer a follow-up ticket if it's real but out of scope).

Also note: merge conflicts (`mergeable: CONFLICTING`) and failing checks from `checks.txt`.

## 4. Confirm (once)

Show a single table: `# | file:line | reviewer | ask (≤10 words) | action | draft reply`, plus conflicts/CI status. Ask with `AskUserQuestion` (header `Plan`): **Proceed (Recommended)** / **Edit plan** / **Stop**. Edits → update table, ask again.

Draft replies for Fix items are placeholders until step 7 (they get the commit SHA).

## 5. Fix

1. **Conflicts first**: `git -C <WT> fetch -q origin <baseRefName>` then `git -C <WT> merge --no-edit origin/<baseRefName>`. Conflicts → follow the `resolving-merge-conflicts` skill. Merge, never rebase (rebasing forces a force-push).
2. **Review fixes**: all Fix items. Trivial (≤10 lines, one file) inline; otherwise delegate to `implementer` with the table.
3. **CI failures** from `checks.txt` that this PR causes: get logs (`gh run view <run-id> -R <OWNER>/<REPO_NAME> --log-failed`, or the repo's CI notes in its CLAUDE.md / CLAUDE.local.md). If pre-existing or flaky, say so and don't fix. If caused by the PR: read the failing job log summary and decide the fix approach yourself, then spawn `implementer` (model sonnet) to reproduce locally, fix, and re-run the failing check. Review the returned diff + test output before pushing.
4. Run the repo's checks for touched packages (lint, typecheck, related tests). No evidence, no push.
5. Commit with the repo's message convention (check `git -C <WT> log --oneline -5`). One commit for review fixes; the merge commit stays separate.

## 6. Push

`git -C <WT> push` (name every branch when pushing a stack). Then confirm with `git -C <WT> status -sb` (not ahead of origin). If the pre-push hook fails, read its error and fix the cause (e.g. `env: node: No such file or directory` = node not on the session PATH); never bypass the hook.

## 7. Reply + resolve

`<SHA>` = `git -C <WT> rev-parse --short HEAD`. For each item, using the confirmed drafts:

- Thread reply: `gh api -X POST repos/<OWNER>/<REPO_NAME>/pulls/<NUMBER>/comments/<first-comment-databaseId>/replies -f body='<reply>'`
  Fix replies: `Done in <SHA> — <what changed, ≤1 line>.`
- Resolve **only Fix and Skip** threads: `gh api graphql -f query='mutation{resolveReviewThread(input:{threadId:"<id>"}){thread{isResolved}}}'`. Leave **Reply** threads open for the reviewer.
- Review-body / PR-comment items: one PR comment summarizing them: `gh pr comment <NUMBER> -R <OWNER>/<REPO_NAME> --body-file <DIR>/summary.md`.

## 8. Wrap up

1. If fixes changed what the PR does, update the body with the `pr` skill (end state only).
2. Re-request review from reviewers who requested changes: `gh pr edit <NUMBER> -R <OWNER>/<REPO_NAME> --add-reviewer <login>`.
3. CI: `gh pr checks <NUMBER> -R <OWNER>/<REPO_NAME> --watch` in the background. New failure → back to step 5.3, at most twice, then report.
4. `rm -rf <DIR>`. Report ≤5 bullets: items fixed / replied / skipped, conflicts, CI status, anything still open.
