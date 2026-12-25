---
name: monthly-review
description: "Monthly agent-setup review: spend, tool economy, skill usage, CLAUDE.md pruning. Use when asked for 'monthly review', 'prune my setup', or '/monthly-review'."
disable-model-invocation: true
---

Run a monthly review of the Claude Code setup. Report terse findings; propose changes, never apply them without approval.

1. **Spend:** `rtk cc-economics` (spend vs rtk savings). Compare with last month's entry in `~/agents/lessons/monthly-review.md`.
2. **Baseline context:** `cd /tmp && claude -p --model haiku --output-format json "reply ok"` → report `cache_read_input_tokens` (fixed per-session cost from CLAUDE.md, skills, MCP tool defs).
3. **Usage:** run `~/agents/memory/scratch/claude-setup-audit/usage.py` (or re-create it: count `Skill`, `mcp__*`, `Agent` tool_use in `~/.claude/projects/**/*.jsonl`, last 30d). List skills/MCP servers with 0 uses → cut candidates.
4. **CLAUDE.md prune:** for global and the active repo's CLAUDE.md, flag each rule that (a) duplicates a hook/check, (b) the model already follows unprompted, or (c) never traced to a real failure. Propose removals as a diff.
5. **Lessons:** read `~/agents/lessons/general.md`; propose promoting durable ones into `~/agents/files/claude-md/CLAUDE.md` (diff, approval required) and deleting the rest.
6. Append a dated summary (spend, baseline tokens, cuts proposed/applied) to `~/agents/lessons/monthly-review.md`.
