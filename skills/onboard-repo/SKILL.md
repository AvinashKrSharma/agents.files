---
name: onboard-repo
description: "Fast onboarding to an unfamiliar repo. Scans structure, stack, conventions, and key patterns, then delivers a concise briefing. Use when the user says 'onboard me', 'walk me through this repo', or is exploring a new codebase."
disable-model-invocation: true
---

# onboard-repo — Fast Repo Onboarding

Scan a repository and deliver a concise briefing so the user can start working in it immediately. Optimized for speed — surface what matters, skip what doesn't.

## Arguments

`$ARGUMENTS` may contain a repo path. If empty, use the current working directory.

## Process

Run these investigations in parallel where possible using sub-agents:

### 1. Identity
- Repo name, primary language(s), framework(s)
- Monorepo or single package? If monorepo, list packages with one-line descriptions.
- `package.json` / `Cargo.toml` / `go.mod` / equivalent — key dependencies

### 2. Build & Run
- How to install dependencies
- How to run locally (dev server, build, etc.)
- How to run tests (unit, integration, e2e — whatever exists)
- CI/CD setup (what runs on PR, what runs on merge)

### 3. Architecture (keep brief)
- Entry points — where does execution start?
- Directory structure — what lives where, 1-2 sentence per top-level dir
- Key patterns — state management, routing, API layer, data fetching
- Shared utilities or internal packages worth knowing about

### 4. Conventions
- CLAUDE.md / CONTRIBUTING.md / code style configs — summarize rules
- Naming patterns (files, components, tests)
- Import conventions, barrel files, path aliases

### 5. Testing
- What frameworks are used (Jest, Cypress, Playwright, etc.)
- Where tests live (co-located, separate dir, separate repo)
- How to run a single test file

### 6. Gotchas
- Anything non-obvious: env vars needed, specific node version, local services required
- Known pain points visible from config (complex webpack, custom babel, monkeypatches)

## Output Format

Deliver as a single briefing, using headers matching the sections above. Keep each section to 3-5 bullet points max. Total output should be scannable in under 2 minutes.

End with:
> **Ready to go.** Ask me about any specific area to go deeper.
