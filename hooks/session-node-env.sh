#!/bin/bash
# SessionStart: put the repo's fnm-managed node on PATH for every Bash tool call, so git
# hooks (pre-push), yarn and MCP-adjacent tooling find it. No-op when fnm is absent.
[ -n "$CLAUDE_ENV_FILE" ] && command -v fnm >/dev/null 2>&1 || exit 0
cat >> "$CLAUDE_ENV_FILE" <<'ENV'
eval "$(fnm env --shell bash)" >/dev/null 2>&1
fnm use --silent-if-unchanged >/dev/null 2>&1 || true
ENV
exit 0
