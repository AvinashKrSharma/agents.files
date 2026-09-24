---
name: review-tests
description: "Review a test PR or test file for quality — usefulness over coverage, correctness first, edge cases, readability. Use when asked to review tests, check test quality, or evaluate a test PR."
---

# review-tests -- Test Quality Audit

Review tests with the philosophy that a test suite's value is catching real bugs and documenting real behavior. Coverage numbers are irrelevant if tests don't assert meaningful things.

## Arguments

`$ARGUMENTS` can be:
- A GitHub PR URL or number: fetch the diff with `gh pr diff`
- A file path: read the file directly
- A package/directory name: find all `*.spec.*`, `*.test.*`, `*_test.*` files

## Steps

### Step 1: Identify Scope

Determine what tests to review based on the input type.

### Step 2: Verify No Production Code Changes

Hard rule: test PRs must not touch non-test files.
- Test files: `*.spec.*`, `*.test.*`, `*_test.*`, `__mocks__/*`, `__fixtures__/*`, `test/`, `tests/`, test utilities
- Exception: adding test-id attributes to components for selectors is acceptable
- If production code was changed, flag it immediately

### Step 3: Evaluate Each Test

For every test case, assess:

**Usefulness** — Would a regression in the tested behavior actually cause this test to fail? Tests that exercise code paths without asserting meaningful behavior give false confidence. A test that only checks "renders without crashing" catches almost nothing.

**Correctness** — Does the test body actually check what the `it('...')` / `test('...')` description claims? Watch for:
- Assertions that pass for the wrong reasons (testing implementation, not behavior)
- Mocks that return the happy path when the test name says "error handling"
- Tests that would pass even if the code under test were deleted

**Edge cases** — Are error paths tested? Boundary conditions? Async states (loading, error, empty)?

**Readability** — Tests are documentation. The arrange-act-assert structure should make the tested behavior obvious without reading the implementation:
- Test names describe behavior, not implementation
- Setup is minimal and clear
- Assertions are specific (not snapshot-everything)

### Step 4: Check Test Infrastructure

- Are mocks reasonable? Over-mocking hides real bugs.
- Are snapshot tests justified? Small, focused snapshots can be useful. Full-component snapshots are low-value maintenance burdens.
- Is test isolation maintained? Tests shouldn't depend on execution order.
- Are mock implementations properly reset between tests when needed?

### Step 5: Summarize

**Verdict:** Approve / Request Changes / Needs Discussion

Structure:
1. **What's good** — genuinely good testing patterns worth highlighting
2. **Issues** — with `file:line` references and specific fix suggestions
3. **Missing coverage** — behaviors that have no test but should
