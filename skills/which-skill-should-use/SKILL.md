---
name: which-skill-should-use
description: Ask which skill or flow fits your situation. A router over all installed skills.
disable-model-invocation: true
---

# Which Skill Should I Use?

You don't remember every skill, so ask.

A **flow** is a path through the skills. Most paths run along one **main flow**, and two **on-ramps** merge onto it. Everything else is standalone, or a vocabulary layer that runs underneath.

## The main flow: idea → ship

The route most work travels. You have an idea and want it built.

1. **`/grill-with-docs`** sharpens the idea by interview. Start here whenever you are **working in a working directory**: it's stateful, retaining what it learns in `GLOSSARY.md` and ADRs. (No working directory? Use `/grill-me` instead, covered under Standalone. Both run the same `/grilling` primitive; `grill-with-docs` is the one that leaves a paper trail, which makes it the better of the two whenever a repo is there to leave it in.)
2. **Branch: can you settle every question in conversation?** If a question needs a runnable answer (state, business logic, a UI you have to see), detour through a prototype, bridged by **`/handoff`** in both directions (a prototype lives in its own directory, which is exactly what `/handoff` is for; see Phase boundaries):
   - **`/handoff`** out, then open a fresh session against that file,
   - **`/prototype`** to answer the question with throwaway code,
   - **`/handoff`** back what you learned, and reference it from the original idea thread.
3. **Branch: is this a multi-session build?**
   - **Yes** → **`/to-spec`** (turn the thread into a spec), then **`/to-tickets`** to split it into tracer-bullet tickets, each declaring its **blocking edges**. Then work the tickets one of two ways:
     - **`/implement`** per ticket, **`/clear`ing context between each one**. On a local tracker that's one file per ticket under `.scratch/<feature>/issues/`, worked blockers-first by hand; on a real tracker the edges become native blocking links, so any ticket whose blockers are done can be grabbed. Each ticket is self-contained, so the last one's context is disposable.
   - **No** → **`/implement`** right here, in the same context window.

   Either way, the code gets built by driving **TDD** (one red-green slice at a time) and closes out with **`/code-review`**, a two-axis review (Standards + Spec) of the diff. `/implement` runs TDD per ticket and runs one `/code-review` over the diff.

4. **`/save-analysis`** captures findings from any investigation or research phase as structured markdown.

### Context hygiene

Keep steps 1–3 in **one unbroken context window** (don't compact or clear until after `/to-tickets`) so the grilling, spec, and tickets all build on the same thinking. Each `/implement` then starts fresh, working from the ticket.

## On-ramps

A starting situation that generates work, then merges onto the main flow.

- **Bugs and requests piling up** → **`/triage`**. It moves issues through triage roles and produces agent-ready issues, which **`/implement`** later picks up.

  Triage is only for issues **you didn't create**: bug reports, incoming feature requests, anything that arrives raw. Tickets that `/to-tickets` produced are already agent-ready, so **don't triage them**.

- **A huge, foggy effort: a greenfield project or a huge feature build, too big for one session** → **`/wayfinder`**, the most cognitively demanding flow here. When the way from here to the destination isn't visible yet, it charts a **shared map** of **decision tickets** on the issue tracker and resolves them one at a time, producing **decisions, not deliverables**, until the fog is pushed back and the way is clear.

  When the map clears, **it hands off, it doesn't build**: merge onto the main flow at **`/to-spec`**, which collapses the map's linked decisions into a buildable plan, then `/to-tickets` and `/implement` as usual.

- **New to a repo** → **`/onboard-repo`** to get oriented before diving in.

## Codebase health

Not feature work, just upkeep.

- **`/improve-codebase-architecture`** runs whenever you have a spare moment to keep the codebase good for agents to operate in. It surfaces **deepening opportunities**; picking one _generates an idea_ you can take into the main flow at `/grill-with-docs`. It's the survey that finds the candidates; **`/codebase-design`** (below) is the bench you design the chosen one on.

## Decision-making

- **`/compare-approaches`**: structured comparison of two or more technical approaches. Builds a decision matrix from constraints, evaluates tradeoffs, produces a recommendation. Use when weighing alternatives — frameworks, architectures, migration paths.
- **`/design-doc`**: adversarial design doc sparring partner. Not a ghostwriter — a stress-tester. Iterative narrowing through constraints, approaches, holes, and detailed design.

## Vocabulary underneath

Two references that run *beneath* the other skills, each the single source of truth for its vocabulary. Reach for them directly when the **words**, not the process, are the problem; or let the skills above pull them in.

- **`/grilling`** is the interview primitive itself: rounds, the frontier, facts are the agent's job and decisions are yours. `/grill-me` and `/grill-with-docs` are the two named ways in, and `/triage`, `/wayfinder` and `/improve-codebase-architecture` all run it internally. Reach for it directly only when you want the interview with no wrapper around it.
- **`/codebase-design`** is the deep-module vocabulary (module, interface, depth, seam, adapter, leverage, locality) for designing a module's *shape*: a lot of behaviour behind a small interface at a clean seam.

## Phase boundaries

A **phase** is a chunk of work inside a session: the grilling, the implementation, the QA. At the **boundary** between two of them you have five options:

- **Continue**: stay put. Costs nothing, loses nothing.
- **`/clear`**: empty the window, when nothing here matters to what's next.
- **`/handoff`** writes a portable markdown file. Narrow: only for a **new harness**, a **new directory**, a **colleague**, or forking a side task **mid-phase**.
- **Subagent**: send a tightly-scoped task to its own window and get a report back.
- **`/compact`** compresses this context and seeds a fresh session with it. The **default**, at the bottom of the tree rather than the first reach.

Make the decision **at** a boundary; mid-phase, continue or split the rest into subagents.

## Standalone

Off the main flow entirely.

- **`/grill-me`**: the same relentless interview as `/grill-with-docs`, but **stateless**: saves nothing locally and builds no `GLOSSARY.md`. Reach for it when you are **not working in a working directory**. If you are in a working directory, use `/grill-with-docs` instead.
- **`/prototype`**: a small, throwaway program that answers one design question. The answer folds into the real code; the prototype itself is kept as a **primary source** on a `prototype/<name>` branch.
- **`/teach`**: learn a concept over multiple sessions, using the current directory as a stateful workspace.
- **`/wizard`**: for steps only a **human** can take: provisioning infrastructure, setting up credentials, clicking through dashboards. Generates an interactive bash script.
- **`/summarize-post`**: critically summarize a blog post or article. Extracts key claims, evidence, author's agenda, and gaps.
- **`/draft-message`**: draft a message for Slack or other communication.

## Review & QA

- **`/code-review`**: adversarial multi-agent PR review. 3 parallel reviewers, debate, scored report.
- **`/review-tests`**: review test files for quality — usefulness over coverage, correctness, edge cases.
- **`/resolving-merge-conflicts`**: resolve git merge/rebase conflicts.

## DevOps & Safety

- **`/git-guardrails-claude-code`**: set up hooks to block dangerous git commands before they execute.

## Multi-agent

- **`/herdr-orchestrate`**: orchestrate multiple coding agents via Herdr. Use when you need to spawn, prompt, and coordinate child agents from a parent session.
