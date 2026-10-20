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
- `<DIR>` = `/tmp/code-review-<NUMBER>`.

| Phase | Who | Model |
|-------|-----|-------|
| 0. Pre-flight | You (bash only) | -- |
| 1. Review | Small PR: 1 agent. Otherwise: A, B, C in parallel | Small: `sonnet`. A: `haiku`, B: `sonnet`, C: `sonnet` |
| 2. Debate + report | 1 agent (skipped if zero findings) | `sonnet` |
| 3. Show + post | You | -- |

---

## Phase 0 -- Pre-flight (you)

1. Resolve PR number: `$ARGUMENTS` if it has one, else `gh pr view --json number --jq '.number'`. No open PR → tell the user and stop.
2. Run exactly, from inside the repo (`gh` needs it):
   ```bash
   D=/tmp/code-review-<NUMBER>; rm -rf $D && mkdir -p $D \
   && gh pr view <NUMBER> --json number,title,state,isDraft,body,headRefName,baseRefName,files,additions,deletions > $D/meta.json \
   && gh pr diff <NUMBER> > $D/diff.patch \
   && jq -r '"\(.title)|\(.state)|\(.isDraft)|\(.additions + .deletions)"' $D/meta.json
   ```
   Only read this one-line output. Do not cat `diff.patch` or `meta.json`.
3. If draft or not OPEN, warn and ask whether to continue.
4. Note the repo root (`git rev-parse --show-toplevel` from the user's cwd) as `<REPO>`. Reviewers find CLAUDE.md / AGENTS.md there.
5. Mode: changed lines < 150 → **small**, else **full**.

---

## Phase 1 -- Review

Prompt template (fill in, nothing more):

> Review PR #<NUMBER>. Read `<SKILL_FILE>` sections "Reviewer rules (all)" and "<REVIEWER SECTION>", then follow them. Work dir: `<DIR>` (diff.patch, meta.json). Repo: `<REPO>`. Write findings to `<DIR>/findings-<X>.txt`. Reply with only the number of findings.

- **small**: one agent, `model: "sonnet"`, sections "Reviewer A", "Reviewer B", "Reviewer C" (all three lenses), X=`all`.
- **full**: three agents in one message: A (`haiku`, X=`A`), B (`sonnet`, X=`B`), C (`sonnet`, X=`C`).

If every reviewer reports 0 findings, skip Phase 2. Print `## code-review: PR #<NUMBER> -- <TITLE>` + `**Score: 10/10** | **Verdict**: Ship it`, use postable body `### TL;DR\nLGTM`, go to Phase 3.

### Reviewer rules (all)

- Read-only on the repo. The only file you write is your findings file.
- Read `diff.patch` first; read surrounding code in `<REPO>` only to verify a specific concern.
- Only flag issues this PR introduces or materially worsens.
- Max 10 findings, highest severity first. No prose, no summary.
- One finding per line, exactly:
  `SEVERITY | CATEGORY | file:line | claim | evidence`
  - SEVERITY: `Critical` / `High` / `Medium` / `Low`
  - CATEGORY: `correctness` / `architecture` / `tests` / `conventions`
  - evidence: the concrete code fact that proves the claim (≤ 1 sentence)
- Zero findings → write an empty file.

### Reviewer A -- Standards & History

- **Project conventions**: if `<REPO>/CLAUDE.md` or `AGENTS.md` exists, extract its machine-checkable rules (forbidden imports, naming, file patterns, test conventions) and check the diff against them. Otherwise general best practices only.
- **Shallow bug scan**: changed lines only. Logic errors, off-by-one, null dereference, missing awaits.
- **Git history**: `git -C <REPO> log --oneline -10 -- <file>` per changed file. Recent reverts or patterns that conflict with this PR.

### Reviewer B -- Correctness & Architecture

- **Logic**: trace control flow of each changed function. Condition order, reachable branches, edge inputs (undefined, null, empty, 0, false).
- **Security**: data exposure, injection, client-side checks that must be server-enforced. Real risks only.
- **Breaking changes**: search `<REPO>` for consumers of changed exports. Call sites that needed updating but weren't. Check what data a consumer actually uses before calling it broken.

### Reviewer C -- Tests, Types & Error Handling

- **Tests**: each new code path tested? Descriptions accurate? Assertions specific (not just "renders")?
- **Silent failures**: for user data / optional fields, trace undefined/null. Explicit handling or relying on implicit behavior?
- **Types**: do new interfaces prevent invalid states? Optional props intentional (back-compat) or footguns?

---

## Phase 2 -- Debate + Report

One agent, `model: "opus"`, prompt:

> Debate PR #<NUMBER>. Read `<SKILL_FILE>` section "Debate agent" and follow it. Work dir: `<DIR>`. Repo: `<REPO>`. Reply with only: `should_fix=<yes|no>`.

### Debate agent

Inputs: `<DIR>/findings-*.txt`, `diff.patch`, `meta.json`, code in `<REPO>`. Read-only on the repo; write only `<DIR>/report.md` and `<DIR>/postable.md`.

**1. Challenge every finding.** Read the actual code yourself; do not trust the reviewer. OVERTURN if any holds:
1. Pre-existing and not made worse by this PR.
2. Misread code: actual behavior differs from the claim.
3. False mechanism: the technical justification can't happen.
4. Scope creep: redesign / refactor / nice-to-have on a focused PR.
5. Convention over-applied: rule doesn't apply in this context.
6. Domain assumption not verified.

Verdicts: **UPHELD** (real, actionable), **WEAKENED** (merit, but lower severity — assign the corrected severity), **OVERTURNED** (drop). Merge duplicates across reviewers.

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

Reply `should_fix=yes` if Should fix is non-empty, else `should_fix=no`.

---

## Phase 3 -- Show + Post (you)

1. Read `<DIR>/report.md` and `<DIR>/postable.md`. Output report.md verbatim, then:
   ```markdown
   ---
   **Preview -- review body for PR #<NUMBER>:**

   <postable.md verbatim>
   ---
   ```
2. Ask with `AskUserQuestion` (single-select, header `Post review`). Recommended option first with "(Recommended)": `should_fix=yes` → **Post & request changes**, else **Post & approve**.

   | Option | Description | Preview |
   |--------|-------------|---------|
   | Post as comment | Neutral review comment, doesn't block or approve | `💬 <you> reviewed` + body |
   | Post & request changes | Blocks merge until re-review | `🔴 <you> requested changes` + body |
   | Post & approve | Approves the PR with these notes | `✅ <you> approved these changes` + body |
   | Don't post | Stop; nothing is sent | `Nothing will be posted.` |

   Each posting option's `preview` = header line, blank line, full postable body. The header line is preview-only; never post it.
3. Run the chosen command:
   - Post as comment: `gh pr review <NUMBER> --comment --body-file <DIR>/postable.md`
   - Post & request changes: `gh pr review <NUMBER> --request-changes --body-file <DIR>/postable.md`
   - Post & approve: `gh pr review <NUMBER> --approve --body-file <DIR>/postable.md`
   - Don't post: stop.
4. "Other" with an edit request → edit `postable.md`, re-show the preview, ask again. Otherwise never change the body.
5. If `gh` rejects approve/request-changes (e.g., your own PR), say so and re-ask with only "Post as comment" and "Don't post".
6. After posting, print `gh api repos/<owner>/<repo>/pulls/<NUMBER>/reviews --jq '.[-1].html_url'`, then `rm -rf <DIR>`.
