#!/usr/bin/env bash
set -euo pipefail

# End-of-day read-only agent: research/triage in the background, report waits in scratch next morning.
# Plan mode = no edits, no side effects.
#
# Usage: herdr-eod "<task>" [repo-dir=$PWD]   e.g. herdr-eod "triage open flaky-test issues and rank by impact"

TASK="${1:?Usage: herdr-eod \"<task>\" [repo-dir]}"
DIR="${2:-$PWD}"
REPO="$(basename "$(git -C "$DIR" rev-parse --show-toplevel 2>/dev/null || echo "$DIR")")"
OUT="${AGENTS_HOME:-$HOME/agents}/memory/$REPO/scratch/eod-$(date +%F-%H%M).md"
mkdir -p "$(dirname "$OUT")"

cd "$DIR"
nohup claude -p --permission-mode plan --model sonnet \
  "$TASK. Read-only: do not edit files or post anywhere. End with a concise report: findings, evidence (file:line, commands), recommended next steps." \
  > "$OUT" 2>&1 &
echo "eod agent pid $! → $OUT"
