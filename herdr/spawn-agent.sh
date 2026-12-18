#!/usr/bin/env bash
set -euo pipefail

# Spawn a child Claude Code agent in a new pane (Herdr CLI; desktop falls back to a new tab).
# Usage: spawn-agent.sh <name> [--direction right|down] [--cwd <path>] [--pane <pane-id>] [--task <text>] [-- <extra-claude-args>...]
# Without --pane on the CLI, splits the current pane. See agent.sh.
exec "$(dirname "$(realpath "$0")")/agent.sh" spawn-pane "$@"
