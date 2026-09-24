#!/usr/bin/env bash
set -euo pipefail

# Spawn a child Claude Code agent in a NEW herdr tab.
# Creates a tab with a label, starts an agent in the tab's root pane.
# Returns JSON with tab_id, pane_id, and agent name for downstream use.
#
# Usage: spawn-agent-tab.sh <name> [--label <tab-label>] [--cwd <path>] [-- <extra-claude-args>...]
# Example: spawn-agent-tab.sh frontend-plan --label "frontend" -- --model sonnet

NAME="${1:?Usage: spawn-agent-tab.sh <name> [--label <tab-label>] [--cwd <path>] [-- <extra-claude-args>...]}"
shift

LABEL=""
CWD="${PWD}"
CLAUDE_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --label) LABEL="$2"; shift 2 ;;
    --cwd) CWD="$2"; shift 2 ;;
    --) shift; CLAUDE_ARGS=("$@"); break ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ "${HERDR_ENV:-}" != "1" ]]; then
  echo '{"error": "not inside herdr"}' >&2
  exit 1
fi

LABEL="${LABEL:-$NAME}"

TAB_RESULT=$(herdr tab create --label "$LABEL" --no-focus --cwd "$CWD" 2>&1)
TAB_ID=$(echo "$TAB_RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['tab']['tab_id'])")
PANE_ID=$(echo "$TAB_RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")

herdr agent start "$NAME" --kind claude --pane "$PANE_ID" -- --permission-mode bypassPermissions "${CLAUDE_ARGS[@]}" 2>&1

echo "{\"tab_id\": \"$TAB_ID\", \"pane_id\": \"$PANE_ID\", \"agent\": \"$NAME\"}"
