#!/usr/bin/env bash
set -euo pipefail

# Spawn a child Claude Code agent in a NEW tab (Herdr CLI or desktop; auto-detected).
# Usage: spawn-agent-tab.sh <name> [--label <tab-label>] [--cwd <path>] [--task <text>] [-- <extra-claude-args>...]
# Returns JSON with tab_id, pane_id, and agent. See agent.sh.
exec "$(dirname "$(realpath "$0")")/agent.sh" spawn-tab "$@"
