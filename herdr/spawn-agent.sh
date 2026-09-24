#!/usr/bin/env bash
set -euo pipefail

# Spawn a child Claude Code agent in a new herdr pane.
# Inherits parent's trust via --permission-mode bypassPermissions.
#
# Usage: spawn-agent.sh <name> [--direction right|down] [--cwd <path>] [--pane <pane-id>] [-- <extra-claude-args>...]
# Example: spawn-agent.sh reviewer --direction right -- --model sonnet
# Example: spawn-agent.sh sub-task --pane w1:pA --direction down

NAME="${1:?Usage: spawn-agent.sh <name> [--direction right|down] [--cwd <path>] [--pane <pane-id>] [-- <extra-claude-args>...]}"
shift

DIRECTION="right"
CWD="${PWD}"
TARGET_PANE=""
CLAUDE_ARGS=()

while [[ $# -gt 0 ]]; do
  case "$1" in
    --direction) DIRECTION="$2"; shift 2 ;;
    --cwd) CWD="$2"; shift 2 ;;
    --pane) TARGET_PANE="$2"; shift 2 ;;
    --) shift; CLAUDE_ARGS=("$@"); break ;;
    *) echo "Unknown option: $1" >&2; exit 1 ;;
  esac
done

if [[ "${HERDR_ENV:-}" != "1" ]]; then
  echo '{"error": "not inside herdr"}' >&2
  exit 1
fi

if [[ -n "$TARGET_PANE" ]]; then
  SPLIT_RESULT=$(herdr pane split --pane "$TARGET_PANE" --direction "$DIRECTION" --cwd "$CWD" --no-focus 2>&1)
else
  SPLIT_RESULT=$(herdr pane split --current --direction "$DIRECTION" --cwd "$CWD" --no-focus 2>&1)
fi
PANE_ID=$(echo "$SPLIT_RESULT" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['pane']['pane_id'])")

herdr agent start "$NAME" --kind claude --pane "$PANE_ID" -- --permission-mode bypassPermissions "${CLAUDE_ARGS[@]}" 2>&1
