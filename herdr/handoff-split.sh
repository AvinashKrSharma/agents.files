#!/usr/bin/env bash
set -euo pipefail

# Hand off to a fresh Claude session in a right split of the current pane.
# Usage: herdr-handoff-split "<first prompt, e.g. /stack-next ~/agents/memory/x/y/stack.md>" [--cwd DIR] [--replace]
# --replace: close the calling pane a few seconds later (its session stays resumable via
#            `claude --resume`), so chained hand-offs don't pile up panes.
# Exit 2 = not inside herdr (caller falls back to "/clear, then run <cmd>").
# Backend auto-detected; override with HERDR_BACKEND=cli|desktop.

die() { echo "herdr-handoff-split: $1" >&2; exit "${2:-1}"; }

CMD="${1:?usage: herdr-handoff-split \"<first prompt>\" [--cwd DIR] [--replace]}"; shift
CWD="$PWD"; REPLACE=0
while [[ $# -gt 0 ]]; do
  case "$1" in --cwd) CWD="$2"; shift 2 ;; --replace) REPLACE=1; shift ;; *) die "unknown option: $1" ;; esac
done

backend="${HERDR_BACKEND:-}"
if [[ -z "$backend" ]]; then
  if [[ "${HERDR_ENV:-}" == "1" ]]; then backend=cli
  elif [[ -n "${HC_TERMINAL_ID:-}" ]] && command -v herdr-app >/dev/null 2>&1; then backend=desktop
  else die "not inside herdr" 2
  fi
fi

case "$backend" in
  cli)
    PANE=$(herdr pane current | jq -r .result.pane.pane_id)
    NEW=$(herdr pane split --current --direction right --cwd "$CWD" --no-focus | jq -r .result.pane.pane_id)
    herdr pane run "$NEW" claude "$CMD"
    ;;
  desktop)
    PANE=$(herdr-app ls | jq -r --arg t "$HC_TERMINAL_ID" \
      'first(.. | objects | select(.terminal? == $t and has("pane")) | .pane)')
    [[ -n "$PANE" && "$PANE" != null ]] || die "no pane for terminal $HC_TERMINAL_ID"
    # pane.split has no folder arg: cd in a login shell, then exec claude.
    ARGV=$(jq -cn --arg d "$CWD" --arg c "$CMD" \
      '["zsh","-lc","cd \"$1\" && exec claude \"$2\"","handoff",$d,$c]')
    NEW=$(herdr-app do pane.split --direction right --pane "$PANE" --argv "$ARGV" | jq -r .pane)
    ;;
  *) die "HERDR_BACKEND must be cli or desktop" ;;
esac

echo "handed off to pane $NEW ($backend): $CMD"

if [[ "$REPLACE" == 1 ]]; then
  if [[ "$backend" == cli ]]; then CLOSE=(herdr pane close "$PANE")
  else CLOSE=(herdr-app do pane.close --pane "$PANE"); fi
  nohup bash -c 'sleep 5; "$@"' close "${CLOSE[@]}" >/dev/null 2>&1 &
  echo "closing this pane ($PANE) in 5s; resume with: claude --resume ${CLAUDE_CODE_SESSION_ID:-<session-id>}"
fi
