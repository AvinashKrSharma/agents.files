#!/usr/bin/env bash
# Rebuild stack rows from a final integration tip. Honors commit hooks (real `git commit`).
# usage: split-rows.sh <map.tsv> <base-sha> <integration-tip> [patch-dir]
# map.tsv, one row per line, in stack order, TAB-separated: row-id  branch  commit-subject  paths (space-separated)
#   paths: files taken whole from <integration-tip> (absent in tip => deleted). A shared file split across
#   rows: leave it out of paths and put a patch (relative to the parent row's tree) in <patch-dir>/<row-id>.patch;
#   the last row touching the file takes it whole.
# env: TRAILER=<extra commit-message paragraph, e.g. attribution line>
# Needs a clean tree. Leaves the repo on the top row's branch. Never pushes.
set -euo pipefail
map=$1; base=$2; tip=$3; patches=${4:-}
git diff --quiet && git diff --cached --quiet || { echo "dirty tree"; exit 1; }
git rev-parse --verify -q "$tip^{commit}" >/dev/null
git tag -f split-tip "$tip" >/dev/null
parent=$base; last=
while IFS=$'\t' read -r row branch subject paths; do
  [ -z "${row:-}" ] && continue
  git checkout -q --detach "$parent"
  for p in $paths; do
    if git cat-file -e "$tip:$p" 2>/dev/null; then git checkout "$tip" -- "$p"; else git rm -q --ignore-unmatch -- "$p"; fi
  done
  if [ -n "$patches" ] && [ -f "$patches/$row.patch" ]; then
    git apply --3way --index "$patches/$row.patch" || { echo "PATCH FAIL $row"; exit 1; }
  fi
  args=(-m "$subject"); [ -n "${TRAILER:-}" ] && args+=(-m "$TRAILER")
  git commit -q --allow-empty "${args[@]}" || { echo "COMMIT FAIL $row (hook?)"; exit 1; }
  parent=$(git rev-parse HEAD); last=$branch
  git branch -f "$branch" "$parent"
  echo "ROW $row $branch $(git rev-parse --short "$parent")"
done < "$map"
git checkout -q "$last"
if git diff --quiet "$tip" HEAD; then echo "INVARIANT OK: top row == $tip"; else
  echo "INVARIANT FAIL: unassigned or mis-split files:"; git diff --stat "$tip" HEAD; exit 1; fi
