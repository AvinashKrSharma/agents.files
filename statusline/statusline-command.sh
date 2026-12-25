#!/usr/bin/env bash
# Claude Code status line — mirrors p10k lean prompt style
# Input: JSON from stdin

input=$(cat)

cwd=$(echo "$input" | jq -r '.workspace.current_dir // .cwd // ""')
model=$(echo "$input" | jq -r '.model.display_name // ""')
remaining=$(echo "$input" | jq -r '.context_window.remaining_percentage // empty')

# Worktree: present only in linked worktrees (not the main working tree)
worktree=$(echo "$input" | jq -r '.workspace.git_worktree // empty')

# Effort level: present when model supports reasoning effort
effort=$(echo "$input" | jq -r '.effort.level // empty')

# Rate limits: 5-hour session limit, when available
rate_5h=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // empty')

# Shorten home directory to ~
home="$HOME"
short_cwd="${cwd/#$home/\~}"

# Git branch (skip lock to avoid blocking)
git_branch=""
if [ -n "$cwd" ] && [ -d "$cwd/.git" ] || git -C "$cwd" rev-parse --git-dir >/dev/null 2>&1; then
  git_branch=$(GIT_OPTIONAL_LOCKS=0 git -C "$cwd" symbolic-ref --short HEAD 2>/dev/null || git -C "$cwd" rev-parse --short HEAD 2>/dev/null)
fi

# Build output
# Colors: cyan=dir, yellow=git, magenta=worktree, blue=model, green=effort, dim=context/rate
printf "\033[36m%s\033[0m" "$short_cwd"

if [ -n "$git_branch" ]; then
  printf "  \033[33m%s\033[0m" "$git_branch"
fi

# Worktree name — only shown when inside a linked worktree
if [ -n "$worktree" ]; then
  printf "  \033[35mwt:%s\033[0m" "$worktree"
fi

# Model — white on red background on Opus so expensive sessions stand out
if [ -n "$model" ]; then
  case "$model" in
    *Opus*|*opus*) printf "  \033[1;97;41m %s \033[0m" "$model" ;;
    *) printf "  \033[34m%s\033[0m" "$model" ;;
  esac
fi

# Effort level — only shown when model exposes it
if [ -n "$effort" ]; then
  printf "  \033[32meffort:%s\033[0m" "$effort"
fi

if [ -n "$remaining" ]; then
  printf "  \033[2mctx: %s%%\033[0m" "$(printf '%.0f' "$remaining")"
fi

# 5-hour rate limit — only shown when Claude.ai subscription data is present
if [ -n "$rate_5h" ]; then
  printf "  \033[2m5h: %s%%\033[0m" "$(printf '%.0f' "$rate_5h")"
fi
