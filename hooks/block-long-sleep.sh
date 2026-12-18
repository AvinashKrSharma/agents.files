#!/bin/bash
# Blocks `sleep N` with N >= 60s (also 1m, 90s, 1h). Long sleeps re-cache the prompt; use run_in_background.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command // empty')

while read -r n unit; do
  case "$unit" in m) n=$((n * 60)) ;; h) n=$((n * 3600)) ;; d) n=$((n * 86400)) ;; esac
  if [[ "$n" -ge 60 ]]; then
    echo "Blocked: sleep >= 60s. Use run_in_background and wait for the completion notification instead of polling." >&2
    exit 2
  fi
done < <(printf '%s\n' "$COMMAND" | perl -nle 'while (/(?:^|[\s;&|(])sleep\s+(\d+)(?:\.\d+)?([smhd]?)(?=[\s;&|)]|$)/g) { print "$1 $2" }')

exit 0
