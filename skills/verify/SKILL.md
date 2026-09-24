---
name: verify
description: "Pre-PR verification workflow. Auto-detects build tools, runs lint/build/test/format, then runs a local code review via the code-review skill. Reports READY or NOT READY."
---

# verify -- Pre-PR Verification

Run verification checks before creating a PR. Auto-detects the build tool, runs mechanical checks, then performs a local adversarial code review on uncommitted or branch changes.

## Arguments

`$ARGUMENTS` can be:
- A package/module name (e.g., `my-package`)
- `quick` — lint + build only
- `full` — lint + build + test + format
- `pre-pr` — full + diff scan + local code review
- Empty — defaults to `full`

## Process

### Step 1: Detect Build Tool

Check the repo root for build tool indicators:

| File | Tool | Commands |
|------|------|----------|
| `package.json` + `yarn.lock` | Yarn | `yarn lint`, `yarn build`, `yarn test` |
| `package.json` + `package-lock.json` | npm | `npm run lint`, `npm run build`, `npm test` |
| `package.json` + `pnpm-lock.yaml` | pnpm | `pnpm lint`, `pnpm build`, `pnpm test` |
| `build.sbt` | SBT | `sbt compile`, `sbt test`, `sbt scalafmtCheck` |
| `build.gradle` / `build.gradle.kts` | Gradle | `./gradlew build`, `./gradlew test` |
| `Cargo.toml` | Cargo | `cargo clippy`, `cargo test`, `cargo fmt --check` |
| `Makefile` | Make | `make lint`, `make build`, `make test` |
| `pyproject.toml` / `setup.py` | Python | `ruff check .`, `pytest`, `black --check .` |

If the project is a monorepo (lerna.json, turbo.json, pnpm-workspace.yaml), scope commands to the specified package when possible.

Also check for a project CLAUDE.md — it may specify exact build/test/lint commands to use.

### Step 2: Run Mechanical Checks

**Quick mode:** lint, build
**Full mode:** lint, build, test, format check
**Pre-PR mode:** full + Steps 3 and 4

For each step: report PASS or FAIL with output. Stop on first FAIL unless mode is `full` or `pre-pr`.

### Step 3: Diff Scan (pre-pr mode only)

Run `git diff main...HEAD` and scan for:
- TODO/FIXME/HACK comments in new code
- `console.log` / `print` / `debugger` statements
- Commented-out code blocks
- Large files (>500 lines added)
- Commit hygiene: WIP or single-word commits that should be squashed

### Step 4: Local Code Review (pre-pr mode only)

Run the `code-review` skill against the local branch changes. This is the same adversarial multi-agent review that would run on a PR, but executed locally before pushing.

Since there's no PR yet, adapt Phase 0:
- Use `git diff main...HEAD` instead of `gh pr diff`
- Use `git log main..HEAD --oneline` for commit context
- Build the context block from the local branch state

Then execute Phases 1-4 of the code-review skill as written (3 parallel reviewers, adversarial debate, scoring, report).

If the code review produces any CRITICAL findings, the verdict is NOT READY regardless of mechanical checks.

### Step 5: Verdict

```
READY for PR — all checks passed, code review score: X/10
```

or

```
NOT READY — N issues found:
- [FAIL] lint: 3 errors in src/foo.ts
- [WARN] TODO found in new code: src/bar.ts:42
- [CRITICAL] code-review: null dereference in handleAuth — src/auth.ts:87
```
