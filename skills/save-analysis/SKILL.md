---
name: save-analysis
description: Use when you've completed a codebase analysis, feature investigation, technology evaluation, or research task and want to persist the findings as structured markdown in the project's scratch directory.
---

# Save Analysis

## Overview

Persists analysis findings to `~/memory/scratch/<repo-name>/YYYY-MM-DD-<topic-slug>.md`.

## Steps

1. **Derive repo name**: `basename $(git rev-parse --show-toplevel)` from the working directory
2. **Date**: today in `YYYY-MM-DD` format
3. **Infer topic slug**: lowercase, hyphen-separated, max 5 words, describes the subject (not the action)
4. **Construct path**: `~/memory/scratch/<repo-name>/<date>-<topic-slug>.md`
5. **Write file** using the format below — preserve all structure (tables, code blocks, headers) from the analysis

## File Format

```markdown
# <Topic Title>

**Date:** YYYY-MM-DD
**Repo:** <repo-name>
**Subject:** <one-line description of what was analyzed>

## Summary

<2-4 sentence summary of key findings>

## Analysis

<main findings — preserve full structure from the analysis output>

## Verdict

<conclusions and recommendations>
```

## Naming Rules

- Slug: lowercase, hyphens only, max 5 words, no dates in slug
- Good: `datapipeline-test-analysis`, `cypress-migration-feasibility`, `auth-flow-review`
- Bad: `analysis`, `findings`, `2026-09-16-stuff`, `my_analysis_v2`

## Example

Repo: `my-app`, subject: auth flow review, date: 2026-09-16

→ `~/memory/scratch/my-app/2026-09-16-auth-flow-review.md`
