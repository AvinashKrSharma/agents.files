#!/bin/bash
# Blocks destructive git commands. Matches git only at command position, so text that
# merely mentions them (grep patterns, heredocs, commit messages) passes.
# Push: allowed only to avinash-sharma-* branches (legacy sharma-* still allowed for existing PRs), never forced, never master/main.

INPUT=$(cat)
COMMAND=$(echo "$INPUT" | jq -r '.tool_input.command')
DIR=$(echo "$INPUT" | jq -r '.cwd // empty')

block() {
  echo "BLOCKED: '$1' — $2. The user has prevented you from doing this." >&2
  exit 2
}

DANGEROUS=(
  '^reset[[:space:]].*--hard'
  '^clean[[:space:]]+-[a-zA-Z]*f'
  '^branch[[:space:]].*-D'
  '^checkout[[:space:]]+\.'
  '^restore[[:space:]]+\.'
)

# One segment per line: split on ; && || | & ( and newlines.
while IFS= read -r seg; do
  seg="${seg#"${seg%%[![:space:]]*}"}"

  if [[ "$seg" =~ ^cd[[:space:]]+([^[:space:]]+) ]]; then
    DIR="${BASH_REMATCH[1]/#\~/$HOME}"
    continue
  fi

  [[ "$seg" =~ ^(rtk[[:space:]]+)?git([[:space:]]+-C[[:space:]]+([^[:space:]]+))?[[:space:]]+(.*)$ ]] || continue
  sub="${BASH_REMATCH[4]}"
  gitdir="${BASH_REMATCH[3]:-$DIR}"
  gitdir="${gitdir/#\~/$HOME}"

  for pattern in "${DANGEROUS[@]}"; do
    [[ "$sub" =~ $pattern ]] && block "$seg" "matches '$pattern'"
  done

  [[ "$sub" =~ ^push([[:space:]]|$) ]] || continue
  args=" ${sub#push} "
  [[ "$args" =~ [[:space:]](--force[^[:space:]]*|-f|-[a-zA-Z]*f[a-zA-Z]*)[[:space:]] || "$args" =~ [[:space:]]\+ ]] \
    && block "$seg" "force push"
  [[ "$args" =~ (^|[[:space:]:/])(master|main)[[:space:]] ]] && block "$seg" "push to master/main"
  [[ "$args" =~ [[:space:]:]((avinash-)?sharma-[^[:space:]]+)[[:space:]] ]] && continue
  branch=$(git -C "${gitdir:-.}" branch --show-current 2>/dev/null)
  [[ "$branch" == avinash-sharma-* || "$branch" == sharma-* ]] || block "$seg" "push allowed only to avinash-sharma-* branches (current: '${branch:-unknown}')"
done < <(printf '%s\n' "$COMMAND" | perl -pe 's/&&|\|\||[;|&(]/\n/g')

exit 0
