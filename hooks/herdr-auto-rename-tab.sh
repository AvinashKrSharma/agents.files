#!/usr/bin/env bash
set -euo pipefail

# Auto-rename herdr tab after first Claude Code response.
# Wired to the Stop hook. Runs once per session.

[ "${HERDR_ENV:-}" = "1" ] || exit 0
[ -n "${HERDR_PANE_ID:-}" ] || exit 0

INPUT=$(cat)

SESSION_ID=$(printf '%s' "$INPUT" | python3 -c "import json,sys; print(json.load(sys.stdin).get('session_id',''))" 2>/dev/null) || exit 0
[ -n "$SESSION_ID" ] || exit 0

MARKER="/tmp/herdr-tab-renamed-${SESSION_ID}"
[ ! -f "$MARKER" ] || exit 0
touch "$MARKER"

# Background the expensive work so the hook returns fast
(
  TAB_ID=$(herdr pane get "$HERDR_PANE_ID" 2>/dev/null | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['pane']['tab_id'])" 2>/dev/null) || exit 0

  CONTEXT=$(printf '%s' "$INPUT" | python3 -c "
import json, sys
d = json.load(sys.stdin)
parts = []
for key in ['title', 'message', 'last_assistant_message', 'assistant_response']:
    v = d.get(key, '')
    if v:
        parts.append(v[:300])
if parts:
    print(' '.join(parts)[:500])
" 2>/dev/null) || exit 0

  [ -n "$CONTEXT" ] || exit 0

  MAX_LEN=12

  LABEL=$(env -u HERDR_ENV -u HERDR_PANE_ID -u HERDR_SOCKET_PATH claude -p \
    --model haiku \
    --no-session-persistence \
    --max-turns 1 \
    "You are a tab labeler. Given this session context, generate a short tab label (max $MAX_LEN chars, lowercase, spaces ok) that captures what the session is about. Use complete words — never truncate. Reply with ONLY the label, nothing else. No quotes, no explanation.

Context:
$CONTEXT" 2>/dev/null | tr -d '\n' | head -c "$MAX_LEN") || true

  if [ -n "$LABEL" ] && [ "${#LABEL}" -ge 2 ]; then
    herdr tab rename "$TAB_ID" "$LABEL" >/dev/null 2>&1 || true
  fi
) &
disown
