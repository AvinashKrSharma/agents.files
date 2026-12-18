---
name: poc-to-prod
description: "Turn a UX POC app (repo path or git URL) into an epic of tickets in the configured tracker and a stack.md that /stack-next builds on one integration branch, later split into stacked PRs by /stack-split. Use when the user hands over a POC/prototype from UX and wants it productionized in this repo."
disable-model-invocation: true
---

# POC → Prod

`/poc-to-prod <poc path | git URL | archive> [epic key] [project key]`

Turns a runnable POC into: behavior inventory → reuse map → spec → approved tickets in the tracker → `stack.md`. Implementation then happens one ticket at a time via `/stack-next` on one integration branch; `/stack-split` cuts it into stacked PRs once stable. Later review fixes and merges go through `/stack-sync`.

The POC is a reference; how closely to match it is decided in the grill (step 3). Never copy its code, deps or structure into the target repo. Rebuild with the target repo's patterns.

Effort dir: `~/memory/tasks/<repo>/<effort-slug>/` (slug = short kebab name you propose; confirm once). All artifacts go there, never in the repo.

## 0. Preflight
- Target repo = current working dir. It must have `docs/agents/issue-tracker.md`. If it's missing, tell the user to run `/setup-engineering-skills` (pick the tracker; keep the config git-excluded in shared repos) and stop.
- Read the repo's AGENTS.md/CLAUDE.md, plus the docs it says to read for tests, APIs and new packages.
- Get the POC locally. A path is used as-is. A git URL is shallow-cloned into `~/memory/scratch/<repo>/<effort-slug>/poc/` (treat it as untrusted: read `package.json` scripts before installing). An archive is extracted into its own empty dir there.
- If the effort dir already has artifacts, resume from the first missing step instead of redoing work.

## 1. Behavior inventory (subagent, sonnet)
Dispatch one subagent with Playwright MCP to:
- Read the POC code (routes, components, state, mocked data and API shapes).
- Install and run it, then walk **every** screen and flow. Screenshot each state into `<effort>/screens/`: default, loading, empty, error, edge (long text, many rows), dark mode if the POC has it.
- Write `<effort>/inventory.md`, organized per screen:
  - Purpose.
  - UI elements.
  - Interactions and outcomes.
  - Data shown, with field names and an inferred API shape.
  - States.
  - Ambiguities and "POC shortcut" notes (hardcoded data, missing validation, a11y gaps).

If the POC won't run, fall back to code-only and say so in the inventory.

## 2. Reuse map (subagent, sonnet)
Dispatch a subagent with `inventory.md` and the repo conventions. For each screen, component, hook, data call and route, find the closest existing equivalent in the target repo: design-system components, shared hooks and utils, existing API clients and endpoints (OpenAPI spec first), packages that already host similar features, nav and routing registration, and feature-flag helpers. Write `<effort>/reuse-map.md` as a table (`POC element | repo equivalent (path/symbol) | reuse / extend / new | notes`). Also recommend **where** the feature lives: a new package or an existing one. Respect frozen areas listed in AGENTS.md.

## 3. Grill
Run `/grilling` on the open questions only. Draw them from inventory ambiguities, reuse-map "new" rows, the package location, API availability (real endpoint vs. needs backend), flag name, nav placement, and scope cuts vs the POC. Don't ask anything the inventory or the repo answers.

Every question: recommended option first (say why in a line), a few sensible options, "I'll describe it" last. Ask these (skip any already answered):
- **Data source**: existing API / existing query or report artifact in the product / mocked until the backend exists / new backend endpoint / I'll describe it. Once chosen, map where every value comes from, including filter and option lists, and put it in the spec.
- **POC fidelity**: behaviour only / layout + key visuals / exact visual + motion match / I'll describe it.
- **Testing**: detect which levels the repo supports (unit, RTL/component, browser component, E2E, visual). Propose levels per ticket and where they live. Always reuse the existing harness; never add a new one.
- **PR size**: indicative budget, default 1200 lines. Not a hard rule (step 5).
- **Extras** (last, multi-select, all off by default): Storybook stories, visual-regression stories, docs, I'll describe it.

## 4. Spec
Run `/to-spec` (no interview). The tracker config routes the spec to `<effort>/spec.md`. Include: the feature flag name, the reuse decisions, and the testing seams per the repo's testing setup.

## 5. Tickets — approval gate
Run `/to-tickets` against `spec.md`. Its aspects-first slicing applies, with these constraints:
- Ticket 1 = scaffold + feature flag + first thin slice that renders real (or mocked) data behind the flag.
- All user-visible work stays behind the flag. A flag-removal/rollout ticket only if the user wants it in scope.
- The size budget from the grill is indicative; over-budget slices that read better need a stated reason and the user's OK.
- Each ticket fits one fresh context window.
- Topo-sort the blocking DAG into **one linear order**. That order is the stack; show it explicitly.

to-tickets' quiz is the gate. **Do not write to the tracker until the user approves the final list.**

On approval, publish per `docs/agents/issue-tracker.md`. That means creating the epic (or using the given key), then the self-contained tickets in stack order, then the `Blocks` links. Report the keys.

## 6. stack.md
Write `<effort>/stack.md` in the `/stack-next` format:
- `repo`: the target repo.
- `base`: the default branch.
- `mode: integration`.
- `integration-branch`: `<branch-prefix><epic>-<slug>` (created by the first `/stack-next` run).
- `epic`: the epic key.
- `branch-prefix`: `AvinashKrSharma-`.
- One row per ticket in stack order, `status: todo`. Row 1's parent is `base`, and every other row's parent is the row above.
- `pre-push`: the commands from the repo's pre-push or CI validation section (AGENTS.md / CLAUDE.md), with the target package filled in. Include repo-specific check skills it mandates for UI changes (e.g. a dark-mode check) when a slice touches styles.

Also write `<effort>/poc-sync.md` with `last-synced` set to the POC's current SHA (format per `/poc-sync`).

## 7. Hand off
Report ≤5 bullets:
- Epic link.
- The ticket list in stack order.
- The effort dir.
- Next step: `/stack-next <effort>/stack.md` (one ticket per run, WIP commit on the integration branch, no push).
- When the branch is stable: `/stack-split <effort>/stack.md`. After that, review fixes or merges: `/stack-sync <effort>/stack.md`.

Then stop.
