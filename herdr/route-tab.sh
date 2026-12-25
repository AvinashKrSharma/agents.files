#!/usr/bin/env bash
# Name a Claude tab after its first prompt and move it to the space Haiku picks.
# Usage: herdr-route-tab <terminal> "<prompt>"   (run detached by hooks/herdr-tab-name.js)
# Only tabs still called by their number are touched (F2 names are kept).
# Herdr has no tab.move into another space (herdrdev/herdr-app#192); this uses the
# park -> space.select -> keep route from that thread. Single-terminal tabs only move.
set -uo pipefail
T=$1 TASK=$2
exec >>"${TMPDIR:-/tmp}/herdr-route-tab.log" 2>&1
LOCK=${TMPDIR:-/tmp}/herdr-route-tab.$T.lock
mkdir "$LOCK" 2>/dev/null || exit 0 # already routing this terminal
trap 'rmdir "$LOCK"' EXIT
echo "--- $(date '+%F %T') $T: $TASK"

do_() { herdr-app do "$@" >/dev/null; }
tab_json() { herdr-app ls | jq -c --arg t "$T" '[.spaces[] | . as $s | .tabs[] | select(any(.terminals[]; .terminal == $t)) | {space: $s.id, id, name, n: (.terminals | length)}][0] // empty'; }
pane_of() { herdr-app ls | jq -r --arg t "$T" '[.spaces[].tabs[].terminals[] | select(.terminal == $t) | .pane][0] // empty'; }
wait_pane() { # gone|here
  for _ in $(seq 50); do
    p=$(pane_of)
    { [[ $1 == gone && -z $p ]] || [[ $1 == here && -n $p ]]; } && return 0
    sleep 0.1
  done
  return 1
}

TAB=$(tab_json); [[ -n $TAB ]] || exit 0
[[ $(jq -r .name <<<"$TAB") =~ ^[0-9]+$ ]] || exit 0
TAB_ID=$(jq -r .id <<<"$TAB"); FROM=$(jq -r .space <<<"$TAB")

# Ask Haiku for the space and a short name.
WS=$(herdr-app ls | jq -r '.spaces[] | "- \(.name): \([.tabs[].name | select(test("^[0-9]+$") | not)] | if length == 0 then "(no named tabs)" else join(", ") end)"')
P="Route a task to one of these workspaces. Each line is a workspace name and its open tabs.
$WS
Task: ${TASK:0:1500}
Reply with JSON only, no code fence: {\"space\": \"<exact workspace name>\", \"name\": \"<2-5 word Title Case tab name>\"}"
OUT=$(HERDR_TAB_NAMING=1 claude -p --model haiku --no-session-persistence "$P" 2>/dev/null | sed -n '/{/,/}/p')
NAME=$(jq -r '.name // empty' <<<"$OUT" 2>/dev/null | cut -c1-40)
TO=$(herdr-app ls | jq -r --arg n "$(jq -r '.space // empty' <<<"$OUT" 2>/dev/null)" '[.spaces[] | select(.name == $n) | .id][0] // empty')
echo "haiku: $OUT"
[[ -n $NAME ]] || exit 0
do_ tab.rename --id "$TAB_ID" --name "$NAME"
[[ -z $TO || $TO == "$FROM" ]] && exit 0
[[ $(jq -r .n <<<"$TAB") == 1 ]] || { echo "split tab; not moving"; exit 0; }

# Move: park the terminal, show the target space, give it a tab there.
BACK=$(herdr-app status | jq -r .tab)
do_ terminal.park --terminal "$T" || exit 1
wait_pane gone || { echo "park did not apply"; exit 1; }
do_ space.select --id "$TO"
do_ terminal.keep --terminal "$T"
wait_pane here || { do_ space.select --id "$FROM"; do_ terminal.keep --terminal "$T"; echo "keep failed; returned"; exit 1; }
do_ tab.rename --id "$(tab_json | jq -r .id)" --name "$NAME"
# Follow the tab if you were on it; otherwise go back to what you were looking at.
[[ $BACK == "$TAB_ID" ]] || do_ tab.select --id "$BACK"
echo "moved to $TO"
