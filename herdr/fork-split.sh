#!/usr/bin/env bash
set -euo pipefail

# Fork the current Claude session into a right split of the current pane.
# Works with the Herdr CLI (`herdr`) and the Herdr desktop app (`herdr-app` + `herdr-core`).
# Backend is auto-detected; override with HERDR_BACKEND=cli|desktop.

die() { echo "fork-split: $1" >&2; exit 1; }

# --key: run inside the new right split created by a herdr-app keybinding
# (keys.json → pane.split right, argv herdr-fork-split --key). Works while the
# source Claude is mid-turn, since Claude never sees the command.
# Source = left neighbor → its terminal → claude pid → ~/.claude/sessions/<pid>.json.
if [[ "${1:-}" == "--key" ]]; then
  herdr-app do pane.go --direction left >/dev/null
  SRC_PANE=$(herdr-app status | jq -r .focused_pane)
  herdr-app do pane.focus --terminal "$HC_TERMINAL_ID" >/dev/null
  SRC_TERM=$(herdr-app ls | jq -r --arg p "$SRC_PANE" \
    'first(.. | objects | select(.pane? == $p and has("terminal")) | .terminal)')
  PID=$(hc get "$SRC_TERM" | jq -r '.foreground.pid // empty')
  SID=$(jq -r '.sessionId // empty' "$HOME/.claude/sessions/$PID.json" 2>/dev/null || true)
  if [[ -z "$SID" ]]; then
    echo "fork-split: no Claude session in pane left of this one" >&2
    exec "${SHELL:-zsh}" -l
  fi
  exec claude --resume "$SID" --fork-session
fi

backend="${HERDR_BACKEND:-}"
if [[ -z "$backend" ]]; then
  if [[ "${HERDR_ENV:-}" == "1" ]]; then backend=cli
  elif [[ -n "${HC_TERMINAL_ID:-}" ]] && command -v herdr-app >/dev/null 2>&1; then backend=desktop
  else die "not inside herdr (cli or desktop)"
  fi
fi

case "$backend" in
  cli)
    SID=$(herdr pane current | jq -r .result.pane.agent_session.value)
    [[ -n "$SID" && "$SID" != null ]] || die "no agent session on current pane"
    NEW=$(herdr pane split --current --direction right --no-focus | jq -r .result.pane.pane_id)
    herdr pane run "$NEW" claude --resume "$SID" --fork-session
    ;;
  desktop)
    SID="${CLAUDE_CODE_SESSION_ID:?CLAUDE_CODE_SESSION_ID not set}"
    PANE=$(herdr-app ls | jq -r --arg t "$HC_TERMINAL_ID" \
      'first(.. | objects | select(.terminal? == $t and has("pane")) | .pane)')
    [[ -n "$PANE" && "$PANE" != null ]] || die "no pane for terminal $HC_TERMINAL_ID"
    ARGV=$(jq -cn --arg s "$SID" '["claude","--resume",$s,"--fork-session"]')
    NEW=$(herdr-app do pane.split:right --pane "$PANE" --argv "$ARGV" | jq -r .pane)
    ;;
  *) die "HERDR_BACKEND must be cli or desktop" ;;
esac

echo "forked $SID -> pane $NEW ($backend)"
