#!/usr/bin/env bash
set -euo pipefail

# Spin up N parallel Claude sessions, each in its own git worktree + herdr workspace.
# Cap is 5: parallelism beyond your review rate just queues unreviewed diffs.
#
# Usage: herdr-wt <name> [N=3] [-- <extra-claude-args>...]   e.g. herdr-wt auth-fix 3 -- --model sonnet
#        herdr-wt --rm <name>                                  remove that name's worktree workspaces

if [[ "${1:-}" == "--rm" ]]; then
  NAME="${2:?Usage: herdr-wt --rm <name>}"
  herdr workspace list | python3 -c "
import json,sys
for w in json.load(sys.stdin)['result']['workspaces']:
    if w['label'].startswith('$NAME-'): print(w['workspace_id'])" | while read -r ws; do
    herdr worktree remove --workspace "$ws" --force >/dev/null && echo "removed $ws"
  done
  echo "branches left: $(git branch --list "wt/$NAME-*" | tr -d ' ' | tr '\n' ' ')"
  exit 0
fi

NAME="${1:?Usage: herdr-wt <name> [N] [-- <claude-args>...]}"; shift
N=3; [[ "${1:-}" =~ ^[0-9]+$ ]] && { N="$1"; shift; }
[[ "${1:-}" == "--" ]] && shift
(( N >= 1 && N <= 5 )) || { echo "N must be 1-5" >&2; exit 1; }
git rev-parse --show-toplevel >/dev/null

for i in $(seq 1 "$N"); do
  RES=$(herdr worktree create --cwd "$PWD" --branch "wt/$NAME-$i" --label "$NAME-$i")
  PANE=$(echo "$RES" | python3 -c "import json,sys; print(json.load(sys.stdin)['result']['root_pane']['pane_id'])")
  # new pane's shell needs a moment before it accepts an agent
  for _ in $(seq 1 20); do
    herdr agent start "$NAME-$i" --kind claude --pane "$PANE" -- --permission-mode auto "$@" >/dev/null 2>&1 && break
    sleep 0.5
  done
  echo "$NAME-$i → pane $PANE"
done
