#!/bin/bash
# Blocks destructive git commands. Matches git only at command position, so text that
# merely mentions them (grep patterns, heredocs, commit messages) passes.
# Push: never master/main; if $AGENT_BRANCH_PREFIX is set, only to <prefix>* branches. Force: only --force-with-lease (no bare --force, -f, +refspec, --force-if-includes alone).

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
  # Strip --force-with-lease[=...] so only lease-guarded force pushes pass.
  plain_args="$(printf "%s" "$args" | perl -pe "s/(?<=\\s)--force-with-lease(=\\S*)?(?=\\s)//g")"
  [[ "$plain_args" =~ [[:space:]](--force[^[:space:]]*|-f|-[a-zA-Z]*f[a-zA-Z]*)[[:space:]] || "$plain_args" =~ [[:space:]]\+ ]] \
    && block "$seg" "force push (only --force-with-lease is allowed)"
  [[ "$args" =~ (^|[[:space:]:/])(master|main)[[:space:]] ]] && block "$seg" "push to master/main"
  [[ -n "${AGENT_BRANCH_PREFIX:-}" ]] || continue
  [[ "$args" =~ [[:space:]:](${AGENT_BRANCH_PREFIX}[^[:space:]]+)[[:space:]] ]] && continue
  branch=$(git -C "${gitdir:-.}" branch --show-current 2>/dev/null)
  [[ "$branch" == "${AGENT_BRANCH_PREFIX}"* ]] || block "$seg" "push allowed only to ${AGENT_BRANCH_PREFIX}* branches (current: '${branch:-unknown}')"
done < <(printf '%s\n' "$COMMAND" | perl -pe 's/&&|\|\||[;|&(]/\n/g')

exit 0
