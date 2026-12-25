---
name: poc-sync
description: "Port new changes from a UX POC app into an already-productionized feature: diff the POC since the last synced SHA, map each change to our kit/view/container files, triage against deliberate differences, implement, gate, land on the integration branch (or the owning PR after review), and log the sync. Use when the user says the POC was updated, 'sync with the POC', or passes a poc-sync.md path."
disable-model-invocation: true
---

# POC Sync

`/poc-sync [path to poc-sync.md]` (default: the only `~/agents/memory/<repo>/*/poc-sync.md` for the current repo; if several, ask which).

Follow-up to `/poc-to-prod`: the feature already exists in prod code; the POC keeps moving. The POC is a **behavioural/visual reference only**. Never copy its code, deps or hex colours.

## Inputs (all in the effort dir, next to `stack.md`)
- `poc-sync.md`: `poc-repo`, `poc-branch`, `poc-module`, `last-synced` SHA, target repo/package, in-scope and out-of-scope POC paths, **deliberate differences**, and a log table.
- `poc-map.md`: POC file → our file(s) with the owning stack row in `[brackets]`, plus format and chart-library equivalences.
- `stack.md`: rows, branches, PRs, statuses, pre-push gates.

Missing `poc-sync.md` or `poc-map.md` → build them first (map from a quick read of both trees; differences from the user and prior PR "Known gaps"), confirm with the user, then continue.

## 1. Diff (you, bash)
- `git -C <poc-repo> fetch -q && git -C <poc-repo> log --oneline <last-synced>..<poc-branch> -- <in-scope paths>`.
- Empty → report "nothing to sync since <last-synced>" and stop.
- Save `git diff <last-synced>..<poc-branch> -- <in-scope paths>` to `~/agents/memory/<repo>/scratch/poc-sync/<new-sha>.patch`.

## 2. Change table (subagent, haiku)
Give it the patch path, the commit log and `poc-map.md`. It writes `~/agents/memory/<repo>/scratch/poc-sync/<new-sha>.md` as one row per behavioural/visual change:
`POC commit | POC file:line | change (exact values: px, ms, formats, copy) | our file(s) via map | owning row`.
Unmapped POC files get `our file = ?`. No judgement, no code.

## 3. Triage (you)
Mark each row **apply** or **N/A (reason)**. N/A when: it hits a deliberate difference, out-of-scope path, mock/data-only drift, or has no data source on our side. Fill `?` rows by reading our tree; add new mappings to `poc-map.md`. If a row needs a product decision, ask (one batched question), else decide.

## 4. Implement (subagent `implementer`, sonnet)
Plan = the apply rows. Rules: visual changes in the kit or the `*View`, data changes in containers / `*.derive.ts`; repo conventions (AGENTS.md / CLAUDE.md) win over the POC; RTL for each visible rule. No Storybook stories. One commit per owning row on a wip branch off the stack tip.

## 5. Gate
`pre-push` commands from `stack.md`, then `/code-review` on the wip diff, fix confirmed findings, then the `verify` subagent with the apply rows as acceptance criteria. Compare the dev server (or a Playwright screenshot from the package harness) against the POC dev server for the changed panels.

## 6. Land
- **Integration branch exists** (`stack.md` `mode: integration`, rows not yet split) → add one commit per owning row on the integration branch (`<KEY>: wip poc-sync <summary>`). `/stack-split` distributes them later.
- **Already split**, per owning row, check review activity (`gh pr view <N> --json reviews,comments`):
  - **No review yet** → rebuild via `/stack-split` (it re-cuts rows from the final tree; no inline folding).
  - **Reviewed** → push the row's commit on top of its branch, then `/stack-sync` to restack the rows above.
- New scope (no owning row) → new row in `stack.md` via `/stack-next`.
Never bypass hooks; respect the repo's git guardrails.

## 7. Record + stop
- `poc-sync.md`: set `last-synced` to the new POC SHA; append a log row (date, range, applied, N/A with reasons, landed in).
- Report ≤5 bullets: POC range, applied count, N/A count, PRs touched, open issues. Stop.
