---
name: code-review
description: "Adversarial multi-agent PR review. Runs 3 parallel reviewers (standards, correctness, testing), an adversarial debate to filter false positives, and produces a scored PR quality report. Use when asked to review a PR, 'code review', 'check this PR before merge', or '/code-review'."
---

# code-review -- Adversarial Multi-Agent PR Review

Independent reviewers find issues, an adversarial debate agent tries to overturn each one, and the debate agent writes the final report and postable review.

## Orchestrator rules (read first)

You are a **router**, not a reviewer. Review quality must not depend on your model.

- **Never read the diff or changed files yourself.** Agents read them from the work dir.
- **Always pass `model:` explicitly on every Agent call**, exactly as listed below. Never omit it.
- Agent prompts are short: point the agent at its section of this file and the work dir. Do not paraphrase or paste methodology.
- `<SKILL_FILE>` = absolute path of this SKILL.md (the skill's base directory + `/SKILL.md`).
- `<DIR>` = `/tmp/code-review-<NUMBER>` (scratch, deleted at the end).
- `<STATE>` = `~/agents/memory/<REPO_NAME>/scratch/code-review/pr-<NUMBER>.sha` (last reviewed head SHA; kept).
- Sessions usually start in `~/git`, not inside the repo. Never rely on cwd: every `gh` call takes `-R <OWNER>/<REPO_NAME>`, every `git` call takes `-C <REPO>`. **Never clone.**
- In a worktree session, the worktree guard rejects `&&` chains and `$()`: run each command below as its own Bash call.

| Phase | Who | Model |
|-------|-----|-------|
| 0. Pre-flight | You (bash only) | -- |
| 1. Review | Small PR: 1 agent. Otherwise: A, B, C in parallel | Small: `sonnet`. A: `haiku`, B: `sonnet`, C: `sonnet` |
| 2. Debate + report | 1 agent (skipped if zero findings on a first review) | `opus` |
| 3. Show + post | You | -- |

---

## Phase 0 -- Pre-flight (you)

1. **Resolve the PR** from `$ARGUMENTS`:
   - URL `https://github.com/<OWNER>/<REPO_NAME>/pull/<NUMBER>` → parse all three.
   - `<OWNER>/<REPO_NAME>#<NUMBER>` → parse.
   - Bare number or nothing → only if cwd is inside a repo: `gh repo view --json nameWithOwner` (+ `gh pr view --json number` if no number). Otherwise ask for the PR URL and stop.
   - `--full` in `$ARGUMENTS` → force a full review (skip step 5).
2. `<REPO>` = `~/git/<REPO_NAME>`. Missing → tell the user and stop (never clone). Reviewers find CLAUDE.md / AGENTS.md there.
3. Run exactly:
   ```bash
   D=/tmp/code-review-<NUMBER>; rm -rf $D && mkdir -p $D \
   && gh pr view <NUMBER> -R <OWNER>/<REPO_NAME> --json number,title,state,isDraft,body,headRefName,headRefOid,baseRefName,files,additions,deletions > $D/meta.json \
   && gh pr diff <NUMBER> -R <OWNER>/<REPO_NAME> > $D/diff.patch \
   && git -C <REPO> fetch -q origin pull/<NUMBER>/head \
   && jq -r '"\(.title)|\(.state)|\(.isDraft)|\(.additions + .deletions)|\(.headRefOid)"' $D/meta.json
   ```
   Only read this one-line output; the last field is `<HEAD_SHA>`. Do not cat `diff.patch` or `meta.json`.
   `<REPO>`'s working tree may be on another branch: reviewers read PR code with `git -C <REPO> show <HEAD_SHA>:<path>`, not from disk.
4. If draft or not OPEN, warn and ask whether to continue.
5. **Re-review detection.** `<PREV>` = contents of `<STATE>` if it exists, else the commit of your last posted review:
   `gh api repos/<OWNER>/<REPO_NAME>/pulls/<NUMBER>/reviews --jq "[.[] | select(.user.login == \"$(gh api user --jq .login)\")] | last | .commit_id // empty"`.
   - No `<PREV>` → **first review**.
   - `<PREV>` = `<HEAD_SHA>` → tell the user nothing was pushed since the last review (suggest `--full`) and stop.
   - Otherwise → **re-review**. Run:
     ```bash
     mv $D/diff.patch $D/full.patch \
     && gh api repos/<OWNER>/<REPO_NAME>/pulls/<NUMBER>/comments > $D/prior-comments.json \
     && gh api repos/<OWNER>/<REPO_NAME>/pulls/<NUMBER>/reviews --jq '[.[] | select(.body != "") | {user: .user.login, state, commit_id, body}]' > $D/prior-reviews.json
     ```
     Then, if `git -C <REPO> merge-base --is-ancestor <PREV> <HEAD_SHA>` succeeds:
     `git -C <REPO> log -p --first-parent --no-merges --reverse <PREV>..<HEAD_SHA> > $D/diff.patch` (the author's commits since the last review; merges from the base branch excluded).
     If it fails (force-push/rebase), `cp $D/full.patch $D/diff.patch` and tell the user the history was rewritten, so the whole PR is being re-reviewed.
6. Mode: changed lines in `diff.patch` < 150 → **small**, else **full**.

---

## Phase 1 -- Review

Prompt template (fill in, nothing more):

> Review PR #<NUMBER>. Read `<SKILL_FILE>` sections "Reviewer rules (all)" and "<REVIEWER SECTION>", then follow them. Work dir: `<DIR>` (diff.patch, meta.json). Repo: `<REPO>`. PR head: `<HEAD_SHA>`. Write findings to `<DIR>/findings-<X>.txt`. Reply with only the number of findings.

- **small**: one agent, `model: "sonnet"`, sections "Reviewer A", "Reviewer B", "Reviewer C" (all three lenses), X=`all`.
- **full**: three agents in one message: A (`haiku`, X=`A`), B (`sonnet`, X=`B`), C (`sonnet`, X=`C`).

Re-review: append to the prompt: `This is a re-review: diff.patch holds only the changes since the last review; full.patch is the whole PR. Flag only issues in diff.patch.`

If every reviewer reports 0 findings **and** this is a first review, skip Phase 2. Print `## code-review: PR #<NUMBER> -- <TITLE>` + `**Score: 10/10** | **Verdict**: Ship it`, use postable body `### TL;DR\nLGTM`, go to Phase 3.

### Reviewer rules (all)

- Read-only on the repo. The only file you write is your findings file.
- Read `diff.patch` first; read surrounding code only to verify a specific concern, at the PR head: `git -C <REPO> show <HEAD_SHA>:<path>` (the working tree may be on another branch).
- Only flag issues this PR introduces or materially worsens.
- Max 10 findings, highest severity first. No prose, no summary.
- One finding per line, exactly:
  `SEVERITY | CATEGORY | file:line | claim | evidence`
  - SEVERITY: `Critical` / `High` / `Medium` / `Low`
  - CATEGORY: `correctness` / `architecture` / `tests` / `conventions`
  - evidence: the concrete code fact that proves the claim (≤ 1 sentence)
- Zero findings → write an empty file.

### Reviewer A -- Standards & History

Mechanical checks only. No judgment calls; anything needing reasoning about behavior belongs to B.

- **Project conventions**: if `<REPO>/CLAUDE.md` or `AGENTS.md` exists, extract its machine-checkable rules (forbidden imports, naming, file patterns, test conventions) and check the diff against them. No such file → skip.
- **Git history**: `git -C <REPO> log --oneline -10 -- <file>` per changed file. Flag only if this PR re-introduces code a listed commit reverted or removed.

### Reviewer B -- Correctness & Architecture

- **Bug scan**: changed lines. Logic errors, off-by-one, null dereference, missing awaits.
- **History conflicts**: `git -C <REPO> log --oneline -10 -- <file>` per changed file. Recent changes whose intent this PR contradicts.
- **Logic**: trace control flow of each changed function. Condition order, reachable branches, edge inputs (undefined, null, empty, 0, false).
- **Security**: data exposure, injection, client-side checks that must be server-enforced. Real risks only.
- **Breaking changes**: search `<REPO>` for consumers of changed exports. Call sites that needed updating but weren't. Check what data a consumer actually uses before calling it broken.

### Reviewer C -- Tests, Types & Error Handling

- **Tests**: each new code path tested? Descriptions accurate? Assertions specific (not just "renders")?
- **Silent failures**: for user data / optional fields, trace undefined/null. Explicit handling or relying on implicit behavior?
- **Types**: do new interfaces prevent invalid states? Optional props intentional (back-compat) or footguns?
- **Test quality**: if the diff adds or changes test files, also read `~/.claude/skills/review-tests/SKILL.md` Step 3 and apply it to those tests. Tests that pass when the code under test is deleted are Should fix.

---

## Phase 2 -- Debate + Report

One agent, `model: "opus"`, prompt:

> Debate PR #<NUMBER>. Read `<SKILL_FILE>` section "Debate agent" and follow it. Work dir: `<DIR>`. Repo: `<REPO>`. PR head: `<HEAD_SHA>`. <Re-review only: `Re-review of <PREV>..<HEAD_SHA>.`> Reply with only: `should_fix=<yes|no>`.

### Debate agent

Inputs: `<DIR>/findings-*.txt`, `diff.patch`, `meta.json`, code at `git -C <REPO> show <HEAD_SHA>:<path>`. Re-review also has `full.patch`, `prior-comments.json`, `prior-reviews.json`. Read-only on the repo; write only `<DIR>/report.md` and `<DIR>/postable.md`.

**1. Challenge every finding.** Read the actual code yourself; do not trust the reviewer. OVERTURN if any holds:
1. Pre-existing and not made worse by this PR.
2. Misread code: actual behavior differs from the claim.
3. False mechanism: the technical justification can't happen.
4. Scope creep: redesign / refactor / nice-to-have on a focused PR.
5. Convention over-applied: rule doesn't apply in this context.
6. Domain assumption not verified.

Verdicts: **UPHELD** (real, actionable), **WEAKENED** (merit, but lower severity — assign the corrected severity), **OVERTURNED** (drop). Merge duplicates across reviewers.

**1b. Re-review only: check prior comments.** From `prior-comments.json` and `prior-reviews.json`, take every point raised by the PR's reviewers (not the author), including review-body bullets. Check each against the code at `<HEAD_SHA>` and the author's replies in the thread:
- **Addressed**: the code now resolves it.
- **Disputed**: not changed, but the author replied with reasoning. Judge whether the reasoning holds; if it does, treat as addressed.
- **Open**: not changed and no convincing reply.

**2. Find what reviewers missed.** Read the diff with fresh eyes. Add any real issues (same format, verdict UPHELD).

**3. Score** (surviving findings only, using final severity). Each dimension starts at 10 and deducts per finding in its category: Critical −2, High −1, Medium −0.5, Low 0. Floor at 0.
- Overall = Correctness×0.35 + Architecture×0.25 + Tests×0.20 + Conventions×0.20, one decimal.
- Verdict: ≥9 Ship it · 7–8.9 Minor notes · 5–6.9 Address before merge · <5 Needs rework.

**4. Write `report.md`** (for the user only, never posted). No overturned findings, no count of them. One line per issue + one line of reasoning. No restating the diff, no preamble.

```markdown
## code-review: PR #<NUMBER> -- <TITLE>

**Score: X/10** (Correctness X · Architecture X · Tests X · Conventions X) | **Verdict**: <verdict>

### Issues (N)
1. **[Critical]** Description -- `file:line`
   > One-line reasoning
2. **[High|WEAKENED→Medium]** Description -- `file:line`
   > One-line reasoning

### Informational
- Description -- `file:line`
```

Zero surviving issues → header + score line only.

Re-review: title line becomes `## code-review (re-review <PREV:7>..<HEAD_SHA:7>): PR #<NUMBER> -- <TITLE>`, and the score covers only the new changes. Add before Issues:

```markdown
### Previous comments (X of Y addressed)
- **Open** `file:line` — original point → what's still missing
- **Disputed** `file:line` — original point → author's reasoning, and whether it holds
```

**5. Write `postable.md`**, posted as-is by a human reviewer. No scores, no UPHELD/WEAKENED labels, no mention of reviewers/debate/agents. About half the length of report.md. Direct, neutral, no filler. Omit empty sections; zero issues → TL;DR `LGTM` only.
- **Should fix**: UPHELD Critical/High
- **Good to have**: Medium, plus anything WEAKENED
- **Nit**: style, naming, cosmetic

```markdown
### TL;DR
<1-2 lines: overall take + must-address item, or "LGTM">

#### Should fix
- `file:line` — problem → fix

#### Good to have
- `file:line` — problem → fix

#### Nit
- `file:line` — problem → fix
```

Re-review: start with `#### Previous comments` listing only Open items (plus Disputed ones whose reasoning doesn't hold), one line each. All addressed → one line: `All previous comments addressed.` Open items count as Should fix in the TL;DR.

Reply `should_fix=yes` if Should fix is non-empty or any previous comment is Open, else `should_fix=no`.

---

## Phase 3 -- Show + Post (you)

1. Read `<DIR>/report.md` and `<DIR>/postable.md`. Output report.md verbatim, then:
   ```markdown
   ---
   **Preview -- review body for PR #<NUMBER>:**

   <postable.md verbatim>
   ---
   ```
2. Ask with `AskUserQuestion` (single-select, header `Post review`). **Post as comment** is always first and marked "(Recommended)"; the other options follow in table order. Never recommend approve or request changes.

   | Option | Description | Preview |
   |--------|-------------|---------|
   | Post as comment | Neutral review comment, doesn't block or approve | `💬 <you> reviewed` + body |
   | Post & request changes | Blocks merge until re-review | `🔴 <you> requested changes` + body |
   | Post & approve | Approves the PR with these notes | `✅ <you> approved these changes` + body |
   | Don't post | Stop; nothing is sent | `Nothing will be posted.` |

   Each posting option's `preview` = header line, blank line, full postable body. The header line is preview-only; never post it.
3. Run the chosen command:
   - Post as comment: `gh pr review <NUMBER> -R <OWNER>/<REPO_NAME> --comment --body-file <DIR>/postable.md`
   - Post & request changes: `gh pr review <NUMBER> -R <OWNER>/<REPO_NAME> --request-changes --body-file <DIR>/postable.md`
   - Post & approve: `gh pr review <NUMBER> -R <OWNER>/<REPO_NAME> --approve --body-file <DIR>/postable.md`
   - Don't post: go to step 7.
4. "Other" with an edit request → edit `postable.md`, re-show the preview, ask again. Otherwise never change the body.
5. If `gh` rejects approve/request-changes (e.g., your own PR), say so and re-ask with only "Post as comment" and "Don't post".
6. After posting, print `gh api repos/<OWNER>/<REPO_NAME>/pulls/<NUMBER>/reviews --jq '.[-1].html_url'`.
7. Always (posted or not): `mkdir -p "$(dirname <STATE>)" && echo <HEAD_SHA> > <STATE>`, then `rm -rf <DIR>`.
