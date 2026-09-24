#!/bin/bash
# Block creation of .md/.txt files in repo unless they're in an allowed list
input=$(cat)
file_path=$(echo "$input" | jq -r '.tool_input.file_path // empty')

if [[ -z "$file_path" ]]; then exit 0; fi

# Allow known files
case "$(basename "$file_path")" in
  README.md|CLAUDE.md|CLAUDE.local.md|AGENTS.md|CHANGELOG.md|CONTRIBUTING.md|LICENSE.md) exit 0 ;;
esac

# Allow files in allowed directories
case "$file_path" in
  */.claude/*|*/.github/*) exit 0 ;;
  "$HOME/.claude/"*|"$HOME/memory/"*|"$HOME/agents.files/"*) exit 0 ;;
esac

# Block .md/.txt in repo directories
if [[ "$file_path" =~ \.(md|txt)$ ]]; then
  echo '{"decision":"block","reason":"Stray .md/.txt file blocked. Use ~/memory/scratch/ for scratch files."}' >&2
  exit 2
fi

exit 0
