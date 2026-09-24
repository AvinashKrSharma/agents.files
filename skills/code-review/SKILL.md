---
name: code-review
description: "Adversarial multi-agent PR review. Runs 3 parallel reviewers (standards, correctness, testing), an adversarial debate to filter false positives, and produces a scored PR quality report. Use when asked to review a PR, 'code review', 'check this PR before merge', or '/code-review'."
---

# code-review -- Adversarial Multi-Agent PR Review

Runs three independent code reviewers in parallel, each with a different focus. Then an adversarial debate agent challenges every finding to filter out false positives, misread code, pre-existing issues, and scope creep. Finally, a scorer grades the PR across four dimensions and produces a verdict.

## Arguments

`$ARGUMENTS` may contain a PR number (e.g., `1234`). If empty, detect the current branch's open PR:

```bash
gh pr view --json number,title,state,isDraft --jq '{number, title, state, isDraft}'
```

If no open PR is found, tell the user and stop.

## Architecture

| Phase | Agent(s) | Model | Purpose |
|-------|----------|-------|---------|
| 0. Pre-flight | Orchestrator (you) | -- | Validate PR, gather context |
| 1. Review | 3 parallel agents | Sonnet | Standards, Correctness, Testing |
| 2. Debate | 1 sequential agent | Sonnet | Adversarially challenge all findings |
| 3. Score | 1 sequential agent | Haiku | Compute PR quality score |
| 4. Report | Orchestrator (you) | -- | Compile final report |
| 5. Post | Orchestrator (you) | -- | Ask user, optionally post to PR |

---

## Phase 0 -- Pre-flight

Gather everything the reviewers need. Do this yourself (no agent needed).

1. **Resolve PR number:**
   - If `$ARGUMENTS` has a number, use it
   - Otherwise: `gh pr view --json number --jq '.number'`
   - If PR is draft or closed, warn and ask if the user wants to continue

2. **Fetch PR metadata:**
   ```bash
   gh pr view <NUMBER> --json number,title,state,isDraft,body,headRefName,baseRefName,files,commits
   ```

3. **Fetch the diff:**
   ```bash
   gh pr diff <NUMBER>
   ```

4. **Locate CLAUDE.md / AGENTS.md** at the repo root. These contain project conventions, forbidden imports, naming rules, and patterns. If none exist, note this — the standards reviewer will work from the diff alone.

5. **Build the context block:**
   ```
   PR: #<number> -- <title>
   Branch: <head> -> <base>
   Files changed: <count>
   ```

---

## Phase 1 -- Three Parallel Reviewers

Launch all three reviewers simultaneously using the `Agent` tool in a single message. Each agent gets the context block from Phase 0 plus its methodology below.

Every reviewer prompt must include:
- The PR context block
- Instructions to run `gh pr diff <NUMBER>` and read the changed files
- The path to CLAUDE.md (if it exists)
- Explicit instruction: "This is read-only research. Do NOT edit any files."
- Explicit instruction: "Return findings as a list. For each: file:line, description, category, severity (Critical/High/Medium/Low), and reasoning."

**Convention loading:** If a CLAUDE.md exists, instruct Reviewer A to read it and extract: forbidden imports, naming conventions, file patterns, testing conventions, and any other machine-readable rules. These become the "project convention checklist" for that review. If no CLAUDE.md exists, Reviewer A focuses on general best practices only.

### Reviewer A -- Standards & History

Focus areas:
- **Project convention compliance**: Check the diff against every rule in CLAUDE.md. Look for: forbidden imports, naming convention violations, file naming patterns, required patterns (e.g., specific test setup, specific component patterns). Only flag rules actually violated by the changes — not pre-existing issues.
- **Shallow bug scan**: Read only the changed lines. Look for logic errors, off-by-one, null dereference, missing awaits.
- **Git history**: Run `git log --oneline -10 -- <file>` for each changed file. Look for recent reverts, known issues, patterns that conflict with this PR's approach.

### Reviewer B -- Correctness & Architecture

Focus areas:
- **Logic correctness**: Read each changed function/component. Trace control flow. Are conditions ordered correctly? Are all branches reachable? Edge-case inputs (undefined, null, empty string, 0, false)?
- **Security**: Data exposure, injection risks, client-side assumptions that should be server-enforced. Only flag real risks, not theoretical ones.
- **Breaking changes**: Are interface changes backwards compatible? Search for consumers of changed exports. Are there call sites that need updating but weren't?

Important: verify claims by reading the actual code. If you think a consumer is missing an update, check what data that consumer operates on before calling it a bug.

### Reviewer C -- Tests, Types & Error Handling

Focus areas:
- **Test coverage quality**: For each new code path, is there a test? Are test descriptions accurate? Do tests assert the right thing (not just "something renders")?
- **Silent failures**: For every function that receives user data or optional fields, trace what happens with undefined/null. Explicit handling vs implicit behavior?
- **Type design**: Are new interfaces designed to prevent invalid states? Is an optional prop intentionally optional (backwards compat) or accidentally so (footgun)?

---

## Phase 2 -- Adversarial Debate

Launch a single agent after all three reviewers complete. Pass it the full findings from all three.

The debate agent's job is to try to OVERTURN every finding. It must read the actual diff and files itself — not just trust the reviewers' descriptions.

For each finding, the debate agent asks:
1. **Pre-existing?** Did this PR introduce the issue, or was it already there? If pre-existing and the PR doesn't make it worse, OVERTURN.
2. **Misread code?** Did the reviewer correctly read what the code does? Check the actual lines. If the reviewer was wrong about the behavior, OVERTURN.
3. **False mechanism?** Did the reviewer fabricate a technical mechanism to justify severity? (e.g., claiming a race condition that can't happen). If the technical claim is wrong, OVERTURN.
4. **Scope creep?** Is this an API redesign suggestion, a refactoring proposal, or a "nice to have" on a focused PR? If yes, OVERTURN.
5. **Convention over-applied?** Did the reviewer mechanically apply a rule without checking whether it applies in this context? If yes, OVERTURN.
6. **Domain assumption failure?** Did the reviewer assume something about the business domain without verifying? If yes, OVERTURN.

Verdicts:
- **UPHELD**: Survives all challenges. Real, actionable issue.
- **WEAKENED**: Has some merit but severity was overstated or mechanism was wrong.
- **OVERTURNED**: False positive. Should not appear in the final report as an issue.

The debate agent must also look for issues ALL THREE reviewers missed. Read the diff with fresh eyes.

---

## Phase 3 -- PR Scorer

Launch a Haiku agent after the debate completes. Pass it:
- The list of UPHELD and WEAKENED findings (with severity)
- The PR metadata (files changed, size)
- The number of OVERTURNED findings (more overturns = cleaner PR)

Four dimension scores (0-10 each):

| Dimension | What it measures | Scoring guide |
|-----------|-----------------|---------------|
| **Correctness** | Bugs, logic errors, edge case gaps | 10 = no issues; -2 per Critical, -1 per High, -0.5 per Medium |
| **Test Coverage** | New code paths tested, assertion quality | 10 = comprehensive; -1 per untested path, -0.5 per weak assertion |
| **Conventions** | Project convention compliance | 10 = fully compliant; -1 per real violation |
| **Architecture** | Breaking changes, consumer impact, type safety | 10 = safe; -2 per breaking change, -1 per missed consumer |

**Overall** = weighted average: Correctness 35%, Architecture 25%, Test Coverage 20%, Conventions 20%

Verdicts:
- **9-10**: Ship it
- **7-8**: Minor notes, merge with awareness
- **5-6**: Address issues before merge
- **< 5**: Needs rework

---

## Phase 4 -- Report

Compile the final report yourself.

```markdown
## code-review: PR #<NUMBER>

**<TITLE>**

**Verdict**: <Merge / Minor notes / Address before merge / Needs rework>

---

### Issues to Address (N found)

1. **[Critical]** Description -- `file:line`
   > Reasoning from debate

2. **[High]** Description -- `file:line`
   > Reasoning

### Informational (not blocking)
- Description -- `file:line`
```

If the score is 9-10 with zero upheld issues:

```markdown
## code-review: PR #<NUMBER>

**Score: X/10** | **Verdict: Approved**
```

---

## Phase 5 -- Post to PR

After presenting the report, ask the user:

> "Post this review as a comment on PR #\<NUMBER\>? (yes/no)"

If yes, post the full report as a GitHub PR comment:

```bash
gh pr comment <NUMBER> --body "<full report markdown>"
```

If no, stop.
