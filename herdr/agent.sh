#!/usr/bin/env bash
set -euo pipefail

# Backend-aware helper for herdr-orchestrate. Works with the Herdr CLI (`herdr`)
# and the Herdr desktop app (`herdr-core`). Backend is auto-detected;
# override with HERDR_BACKEND=cli|desktop.
#
# Usage: agent.sh <subcommand> [args]
#   backend
#   spawn-tab  <name> [--label L] [--cwd C] [--task T] [-- <claude args>]
#   spawn-pane <name> [--pane P] [--direction right|down] [--cwd C] [--task T] [-- <claude args>]
#   prompt <name> "<text>" [--timeout SECONDS]   (sends, then waits; default 180)
#   wait <name> [--timeout SECONDS]
#   read <name> [--lines N]                      (default 120)
#   keys <name> <key...>
#   status <name>
#   close <name>
#   close-tab <tab_id>                           (CLI only; no-op on desktop)

die() { echo "{\"error\": \"$1\"}" >&2; exit 1; }
warn() { echo "warning: $1" >&2; }

detect_backend() {
  case "${HERDR_BACKEND:-}" in
    cli|desktop) echo "$HERDR_BACKEND"; return ;;
    "") ;;
    *) die "HERDR_BACKEND must be cli or desktop" ;;
  esac
  if [[ "${HERDR_ENV:-}" == "1" ]]; then echo cli
  elif [[ -n "${HC_TERMINAL_ID:-}" ]] && command -v herdr-core >/dev/null 2>&1; then echo desktop
  else die "not inside herdr (cli or desktop)"
  fi
}

json_get() { python3 -c "import json,sys; d=json.load(sys.stdin)
for k in sys.argv[1].split('.'): d=d[k]
print(d)" "$1"; }

check_name() { [[ "$1" =~ ^[a-z][a-z0-9_-]{0,31}$ ]] || die "invalid name '$1' (use [a-z][a-z0-9_-]{0,31})"; }

emit() { # backend agent tab_id pane_id
  python3 -c "import json,sys; print(json.dumps(dict(zip(['backend','agent','tab_id','pane_id'], sys.argv[1:]))))" "$@"
}

[[ $# -ge 1 ]] || die "usage: agent.sh <subcommand> ..."
SUB="$1"; shift
BACKEND=$(detect_backend)

if [[ "$SUB" == backend ]]; then echo "{\"backend\": \"$BACKEND\"}"; exit 0; fi

parse_spawn() { # sets NAME LABEL CWD TASK PANE DIRECTION CLAUDE_ARGS
  NAME="${1:?name required}"; shift
  check_name "$NAME"
  LABEL=""; CWD="$PWD"; TASK=""; PANE=""; DIRECTION="right"; CLAUDE_ARGS=()
  while [[ $# -gt 0 ]]; do
    case "$1" in
      --label) LABEL="$2"; shift 2 ;;
      --cwd) CWD="$2"; shift 2 ;;
      --task) TASK="$2"; shift 2 ;;
      --pane) PANE="$2"; shift 2 ;;
      --direction) DIRECTION="$2"; shift 2 ;;
      --) shift; CLAUDE_ARGS=("$@"); break ;;
      *) die "Unknown option: $1" ;;
    esac
  done
}

cli_start() { # name pane
  herdr agent start "$1" --kind claude --pane "$2" -- --permission-mode bypassPermissions ${CLAUDE_ARGS[@]+"${CLAUDE_ARGS[@]}"} >&2
  if [[ -n "$TASK" ]]; then herdr agent prompt "$1" "$TASK" >&2; fi
}

desktop_spawn() { # returns terminal address on stdout
  local space
  space=$(herdr-core get "$HC_TERMINAL_ID" --json | python3 -c "import json,sys; print(json.load(sys.stdin)['labels']['herdr.space'])")
  local task=()
  [[ -n "$TASK" ]] && task=("$TASK")
  herdr-core run --bg --json --name "$NAME" --cwd "$CWD" --outlive-parent --no-notify \
    --label "herdr.space=$space" \
    claude --permission-mode bypassPermissions ${CLAUDE_ARGS[@]+"${CLAUDE_ARGS[@]}"} ${task[@]+"${task[@]}"} \
    | json_get address
}

case "$SUB" in
  spawn-tab)
    parse_spawn "$@"
    if [[ "$BACKEND" == cli ]]; then
      LABEL="${LABEL:-$NAME}"
      R=$(herdr tab create --label "$LABEL" --no-focus --cwd "$CWD" 2>&1)
      TAB_ID=$(echo "$R" | json_get result.tab.tab_id)
      PANE_ID=$(echo "$R" | json_get result.root_pane.pane_id)
      cli_start "$NAME" "$PANE_ID"
    else
      [[ -z "$LABEL" ]] || warn "tab labels unsupported on desktop; ignoring --label"
      TAB_ID=$(desktop_spawn); PANE_ID="$TAB_ID"
    fi
    emit "$BACKEND" "$NAME" "$TAB_ID" "$PANE_ID"
    ;;
  spawn-pane)
    parse_spawn "$@"
    if [[ "$BACKEND" == cli ]]; then
      if [[ -n "$PANE" ]]; then target=(--pane "$PANE"); else target=(--current); fi
      R=$(herdr pane split "${target[@]}" --direction "$DIRECTION" --cwd "$CWD" --no-focus 2>&1)
      PANE_ID=$(echo "$R" | json_get result.pane.pane_id)
      cli_start "$NAME" "$PANE_ID"
      emit cli "$NAME" "" "$PANE_ID"
    else
      warn "desktop has no pane split; spawning a new tab in the same space instead"
      TAB_ID=$(desktop_spawn)
      emit desktop "$NAME" "$TAB_ID" "$TAB_ID"
    fi
    ;;
  prompt)
    N="${1:?name required}"; TEXT="${2:?text required}"; shift 2
    T=180
    while [[ $# -gt 0 ]]; do
      case "$1" in --timeout) T="$2"; shift 2 ;; *) die "Unknown option: $1" ;; esac
    done
    if [[ "$BACKEND" == cli ]]; then
      herdr agent prompt "$N" "$TEXT" --wait --timeout "$((T * 1000))"
    else
      herdr-core send "$N" "$TEXT"
      herdr-core wait "$N" --timeout "$T"
    fi
    ;;
  wait)
    N="${1:?name required}"; shift
    T=180
    while [[ $# -gt 0 ]]; do
      case "$1" in --timeout) T="$2"; shift 2 ;; *) die "Unknown option: $1" ;; esac
    done
    if [[ "$BACKEND" == cli ]]; then herdr agent wait "$N" --timeout "$((T * 1000))"
    else herdr-core wait "$N" --timeout "$T"; fi
    ;;
  read)
    N="${1:?name required}"; shift
    L=120
    while [[ $# -gt 0 ]]; do
      case "$1" in --lines) L="$2"; shift 2 ;; *) die "Unknown option: $1" ;; esac
    done
    if [[ "$BACKEND" == cli ]]; then herdr agent read "$N" --source recent-unwrapped --lines "$L"
    else herdr-core read "$N" --lines "$L"; fi
    ;;
  keys)
    N="${1:?name required}"; shift
    [[ $# -ge 1 ]] || die "keys required"
    if [[ "$BACKEND" == cli ]]; then
      for k in "$@"; do herdr agent send-keys "$N" "$k"; done
    else herdr-core keys "$N" "$@"; fi
    ;;
  status)
    N="${1:?name required}"
    if [[ "$BACKEND" == cli ]]; then herdr agent get "$N"
    else herdr-core get "$N" --json | python3 -c "import json,sys; d=json.load(sys.stdin); print(json.dumps({'agent': sys.argv[1], 'state': d.get('state'), 'status': (d.get('status') or {}).get('state')}))" "$N"; fi
    ;;
  close)
    N="${1:?name required}"
    if [[ "$BACKEND" == cli ]]; then
      P=$(herdr agent get "$N" 2>&1 | json_get result.agent.pane_id)
      herdr agent send-keys "$N" "/exit" || true
      herdr agent send-keys "$N" enter || true
      sleep 2
      herdr pane close "$P"
    else
      herdr-core kill "$N" || true
      herdr-core rm "$N"
    fi
    ;;
  close-tab)
    T="${1:?tab_id required}"
    if [[ "$BACKEND" == cli ]]; then herdr tab close "$T"
    else echo "note: desktop tabs close with their terminal; nothing to do" >&2; fi
    ;;
  *) die "unknown subcommand '$SUB'" ;;
esac
