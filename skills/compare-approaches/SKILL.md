---
name: compare-approaches
description: "Structured comparison of two or more technical approaches. Builds a decision matrix from constraints, evaluates tradeoffs, and produces a recommendation. Use when the user is weighing alternatives — frameworks, architectures, migration paths, testing strategies."
---

# compare-approaches — Structured Technical Comparison

Compare two or more approaches against the constraints that actually matter. Not a pros/cons list — a decision matrix weighted by the user's context.

## Arguments

`$ARGUMENTS` contains the approaches to compare and/or the decision context. If vague, ask one clarifying question, then proceed.

## Process

### 1. Frame the Decision

Identify from the conversation or arguments:
- **What** is being decided (e.g., "testing framework", "migration strategy", "UI architecture")
- **Candidates** — the approaches being compared (minimum 2)
- **Context** — repo, team, existing stack, timeline

If the user hasn't named candidates, propose 2-3 based on the problem space.

### 2. Extract Constraints

Before comparing, surface the constraints that will actually drive the decision. Ask the user to confirm or adjust. Common constraint categories:

- **Existing investment** — what's already built, team familiarity, migration cost
- **Timeline** — how soon this needs to ship
- **Team** — who maintains it, skill distribution
- **Technical fit** — integration with current stack, performance requirements
- **Organizational** — what's allowed, what's already decided elsewhere

Weight each constraint: **must-have** vs **nice-to-have**. If the user doesn't specify, infer from context and state your assumptions.

### 3. Build the Matrix

For each candidate, evaluate against each constraint. Use concrete evidence:
- Read relevant code in the repo if applicable
- Check existing patterns and dependencies
- Search for prior art or decisions (git log, docs, Confluence, Slack)

Do not hand-wave. If you don't know how a candidate performs on a constraint, say so and investigate or flag it.

### 4. Present Comparison

Format as a table:

```
| Constraint (weight) | Approach A | Approach B | Approach C |
|---|---|---|---|
| Existing investment (must) | ... | ... | ... |
| Timeline (must) | ... | ... | ... |
| Team familiarity (nice) | ... | ... | ... |
```

Below the table:
- **Recommendation**: Pick one. State it clearly.
- **Key tradeoff**: The one thing you give up with this choice.
- **When to revisit**: Under what conditions this decision should change.

### 5. If the user pushes back

Don't defend — re-examine. Ask which constraint they weight differently than you assumed, update the matrix, and re-evaluate.
