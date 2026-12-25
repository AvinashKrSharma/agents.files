#!/usr/bin/env bash
set -euo pipefail

# agents.files installer
# Symlinks skills, agents, contexts, hooks, and config into ~/.claude/
#
# Usage:
#   ./install.sh              # install everything
#   ./install.sh --skills     # skills only
#   ./install.sh --agents     # agents only
#   ./install.sh --contexts   # contexts only
#   ./install.sh --hooks      # hooks only (symlink)
#   ./install.sh --settings   # merge portable settings into settings.json
#   ./install.sh --herdr      # herdr config only
#   ./install.sh --claude-md  # CLAUDE.md only
#   ./install.sh --statusline # statusline script only
#   ./install.sh --cloud      # install everything except herdr (Claude Code cloud)
#   ./install.sh --leaks      # grep tracked files for machine/work-specific strings
#   ./install.sh --check      # report missing deps, dangling links, broken @imports
#   ./install.sh --uninstall  # remove everything

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
AGENTS_HOME="${AGENTS_HOME:-${HOME}/agents}"
CLAUDE_DIR="${HOME}/.claude"
HERDR_DIR="${HOME}/.config/herdr"
SKILLS_DIR="${CLAUDE_DIR}/skills"
AGENTS_DIR="${CLAUDE_DIR}/agents"
CONTEXTS_DIR="${CLAUDE_DIR}/contexts"
HOOKS_DIR="${CLAUDE_DIR}/hooks"
SETTINGS_FILE="${CLAUDE_DIR}/settings.json"
PORTABLE_SETTINGS="${SCRIPT_DIR}/settings/portable.json"
CLOUD=0

RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[0;33m'
BLUE='\033[0;34m'
NC='\033[0m'

info()  { echo -e "${BLUE}[info]${NC}  $1"; }
ok()    { echo -e "${GREEN}[ok]${NC}    $1"; }
warn()  { echo -e "${YELLOW}[warn]${NC}  $1"; }
err()   { echo -e "${RED}[err]${NC}   $1"; }

# ---------------------------------------------------------------------------
# Helpers
# ---------------------------------------------------------------------------

ensure_dir() {
  [[ -d "$1" ]] || mkdir -p "$1"
}

symlink_item() {
  local src="$1" dst="$2" name
  name="$(basename "$dst")"
  ensure_dir "$(dirname "$dst")"
  if [[ -L "$dst" ]]; then
    rm "$dst"
  elif [[ -e "$dst" ]]; then
    warn "${name} already exists (not a symlink). Backing up to ${dst}.bak"
    mv "$dst" "${dst}.bak"
  fi
  ln -s "$src" "$dst"
  ok "$name"
}

# ---------------------------------------------------------------------------
# Install components
# ---------------------------------------------------------------------------

install_claude_md() {
  info "Installing CLAUDE.md..."
  for f in "$SCRIPT_DIR"/claude-md/*.md; do
    [[ -f "$f" ]] || continue
    symlink_item "$f" "$CLAUDE_DIR/$(basename "$f")"
  done
}

install_statusline() {
  info "Installing statusline..."
  symlink_item "$SCRIPT_DIR/statusline/statusline-command.sh" "$CLAUDE_DIR/statusline-command.sh"
  symlink_item "$SCRIPT_DIR/statusline/subagent-statusline.sh" "$CLAUDE_DIR/subagent-statusline.sh"
}

install_skills() {
  info "Installing skills to ${SKILLS_DIR}/"
  ensure_dir "$SKILLS_DIR"
  for d in "$SCRIPT_DIR"/skills/*/; do
    [[ -d "$d" ]] || continue
    local name
    name="$(basename "$d")"
    symlink_item "$d" "$SKILLS_DIR/$name"
  done
}

install_agents() {
  info "Installing agents to ${AGENTS_DIR}/"
  ensure_dir "$AGENTS_DIR"
  for f in "$SCRIPT_DIR"/agents/*.md; do
    [[ -f "$f" ]] || continue
    symlink_item "$f" "$AGENTS_DIR/$(basename "$f")"
  done
}

install_contexts() {
  info "Installing contexts to ${CONTEXTS_DIR}/"
  ensure_dir "$CONTEXTS_DIR"
  for f in "$SCRIPT_DIR"/contexts/*.md; do
    [[ -f "$f" ]] || continue
    symlink_item "$f" "$CONTEXTS_DIR/$(basename "$f")"
  done
}

install_herdr() {
  info "Installing Herdr helpers..."
  ensure_dir "${HOME}/.local/bin"
  for f in "$SCRIPT_DIR"/herdr/*.sh; do
    [[ -f "$f" ]] || continue
    local name
    name="$(basename "$f" .sh)"
    symlink_item "$f" "${HOME}/.local/bin/herdr-${name}"
  done
}

install_hooks() {
  info "Installing hooks to ${HOOKS_DIR}/"
  ensure_dir "$HOOKS_DIR"
  for f in "$SCRIPT_DIR"/hooks/*.js "$SCRIPT_DIR"/hooks/*.sh; do
    [[ -f "$f" ]] || continue
    symlink_item "$f" "$HOOKS_DIR/$(basename "$f")"
  done
}

install_settings() {
  info "Merging portable settings into ${SETTINGS_FILE}..."

  if ! command -v jq &>/dev/null; then
    err "jq not found — cannot merge settings. Install jq and re-run."
    return 1
  fi

  if [[ ! -f "$PORTABLE_SETTINGS" ]]; then
    err "Portable settings not found at ${PORTABLE_SETTINGS}"
    return 1
  fi

  local node_bin="${HOME}/.local/share/fnm/aliases/default/bin/node"
  [[ -x "$node_bin" ]] || node_bin="node"  # not `command -v`: fnm multishell paths are ephemeral

  if [[ ! -f "$SETTINGS_FILE" ]]; then
    warn "settings.json not found — creating from portable settings"
    ensure_dir "$CLAUDE_DIR"
    echo '{}' > "$SETTINGS_FILE"
  else
    cp "$SETTINGS_FILE" "${SETTINGS_FILE}.bak"
    info "Backed up to ${SETTINGS_FILE}.bak"
  fi

  local merge_expr
  read -r -d '' merge_expr <<'JQ' || true
def is_aifiles:
  .hooks[0].command as $cmd |
  ($fps | map(. as $fp | $cmd | test($fp)) | any);
def merge_hooks($existing_hooks; $portable_hooks):
  (($existing_hooks | keys) + ($portable_hooks | keys) | unique) as $events |
  $existing_hooks |
  reduce ($events[]) as $event (
    .;
    ((.[$event] // []) | map(select(is_aifiles | not))) as $preserved |
    .[$event] = ($preserved + ($portable_hooks[$event] // []))
  ) | with_entries(select(.value | length > 0));
. as $existing |
($existing * $portable) |
.hooks = merge_hooks(($existing.hooks // {}); ($portable.hooks // {}))
JQ

  local tmpfile
  tmpfile="$(mktemp)"

  # Hook fingerprints = every file in hooks/ (+ the retired session-end), so re-runs replace instead of duplicate.
  local fps
  fps="$( (ls "$SCRIPT_DIR/hooks"; echo session-end.js) | jq -R . | jq -s .)"

  if jq --slurpfile portable "$PORTABLE_SETTINGS" --arg node "$node_bin" --argjson fps "$fps" \
    ". as \$existing | \$portable[0] as \$portable | (\$portable | .hooks |= (. // {} | map_values(map(.hooks |= map(.command |= (if startswith(\"node \") then \$node + .[4:] else . end)))))) as \$portable | ${merge_expr}" \
    "$SETTINGS_FILE" > "$tmpfile" 2>&1; then
    mv "$tmpfile" "$SETTINGS_FILE"
    ok "settings.json merged"
  else
    cat "$tmpfile" >&2
    rm -f "$tmpfile"
    err "jq merge failed — settings.json unchanged. Backup at ${SETTINGS_FILE}.bak"
    return 1
  fi

  # Spot-check
  local sc_count
  sc_count=$(jq '[.hooks.PreToolUse[]?.hooks[]?.command | select(test("suggest-compact"))] | length' "$SETTINGS_FILE")
  [[ "$sc_count" -ge 1 ]] && ok "  hooks wired" \
                          || warn "  suggest-compact hook missing"
}

# ---------------------------------------------------------------------------
# Check
# ---------------------------------------------------------------------------

check() {
  local bad=0 dep link imp
  local deps="jq node rtk herdr"
  [[ $CLOUD -eq 1 ]] && deps="jq node"
  for dep in $deps; do
    command -v "$dep" &>/dev/null && ok "dep: $dep" || { err "missing dep: $dep"; bad=1; }
  done
  while IFS= read -r link; do
    err "dangling link: $link"; bad=1
  done < <(find "$SKILLS_DIR" "$AGENTS_DIR" "$CONTEXTS_DIR" "$HOOKS_DIR" "$CLAUDE_DIR"/*.md -maxdepth 1 -type l ! -exec test -e {} \; -print 2>/dev/null)
  while IFS= read -r imp; do
    [[ -e "$CLAUDE_DIR/$imp" || -e "${imp/#\~/$HOME}" ]] || { err "unresolved import in CLAUDE.md: @$imp"; bad=1; }
  done < <(grep -oE '^@[^ ]+' "$CLAUDE_DIR/CLAUDE.md" 2>/dev/null | sed 's/^@//')
  leaks || bad=1
  [[ $bad -eq 0 ]] && ok "check clean" || return 1
}

# Leak guard: tracked files must not match generic patterns or the private denylist
# (~/agents/work/denylist.txt, one extended regex per line, kept outside this repo).
leaks() {
  local pats hit=0 deny="${AGENTS_HOME}/work/denylist.txt"
  pats='/Users/|/home/[a-z]'
  [[ -f "$deny" ]] && pats="$pats|$(grep -vE '^(#|$)' "$deny" | paste -sd'|' -)"
  if git -C "$SCRIPT_DIR" grep -nIiE "$pats" -- . ':!install.sh' ':!.githooks'; then
    err "leak guard: matches above are machine/work-specific"; hit=1
  fi
  return $hit
}

# ---------------------------------------------------------------------------
# Uninstall
# ---------------------------------------------------------------------------

uninstall() {
  info "Uninstalling agents.files..."

  # CLAUDE.md
  for f in "$SCRIPT_DIR"/claude-md/*.md; do
    [[ -f "$f" ]] || continue
    local target="$CLAUDE_DIR/$(basename "$f")"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed $(basename "$f")"
    fi
  done

  # Statusline
  local sl_target="$CLAUDE_DIR/statusline-command.sh"
  if [[ -L "$sl_target" ]]; then
    rm "$sl_target"
    ok "Removed statusline-command.sh"
  fi
  local ssl_target="$CLAUDE_DIR/subagent-statusline.sh"
  if [[ -L "$ssl_target" ]]; then
    rm "$ssl_target"
    ok "Removed subagent-statusline.sh"
  fi

  # Skills
  for d in "$SCRIPT_DIR"/skills/*/; do
    [[ -d "$d" ]] || continue
    local name target
    name="$(basename "$d")"
    target="$SKILLS_DIR/$name"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed skill: $name"
    fi
  done

  # Agents
  for f in "$SCRIPT_DIR"/agents/*.md; do
    [[ -f "$f" ]] || continue
    local target="$AGENTS_DIR/$(basename "$f")"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed agent: $(basename "$f")"
    fi
  done

  # Contexts
  for f in "$SCRIPT_DIR"/contexts/*.md; do
    [[ -f "$f" ]] || continue
    local target="$CONTEXTS_DIR/$(basename "$f")"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed context: $(basename "$f")"
    fi
  done

  # Herdr helpers
  for f in "$SCRIPT_DIR"/herdr/*.sh; do
    [[ -f "$f" ]] || continue
    local name target
    name="$(basename "$f" .sh)"
    target="${HOME}/.local/bin/herdr-${name}"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed herdr helper: herdr-${name}"
    fi
  done

  # Hooks
  for f in "$SCRIPT_DIR"/hooks/*.js "$SCRIPT_DIR"/hooks/*.sh; do
    [[ -f "$f" ]] || continue
    local target="$HOOKS_DIR/$(basename "$f")"
    if [[ -L "$target" ]]; then
      rm "$target"
      ok "Removed hook: $(basename "$f")"
    fi
  done

  # Settings
  if [[ -f "${SETTINGS_FILE}.bak" ]]; then
    warn "settings.json was modified by install. Backup at ${SETTINGS_FILE}.bak"
    warn "To restore: cp ${SETTINGS_FILE}.bak ${SETTINGS_FILE}"
  fi

  ok "Uninstall complete."
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------

install_all() {
  echo ""
  echo "  agents.files installer"
  echo "  ==================="
  echo ""

  mkdir -p "$AGENTS_HOME/memory" "$AGENTS_HOME/lessons"
  info "Data dirs: $AGENTS_HOME/{memory,lessons}"
  echo ""
  install_claude_md
  echo ""
  install_statusline
  echo ""
  install_skills
  echo ""
  install_agents
  echo ""
  install_contexts
  echo ""
  install_hooks
  echo ""
  install_settings
  echo ""
  git -C "$SCRIPT_DIR" config core.hooksPath .githooks 2>/dev/null || true
  if [[ $CLOUD -eq 0 ]]; then
    install_herdr
    echo ""
  fi

  ok "Installation complete!"
  echo ""
  info "Config:   CLAUDE.md, statusline-command.sh, subagent-statusline.sh"
  info "Skills:   $(ls "$SCRIPT_DIR/skills" | wc -l | tr -d ' ') in ~/.claude/skills/"
  info "Agents:   implementer (in ~/.claude/agents/)"
  info "Contexts: Read @~/.claude/contexts/review.md in prompts"
  info "Hooks:    suggest-compact, block-dangerous-git, block-long-sleep, verify-nudge, ui-gate, memory-context, fresh-session-gate"
  info "Settings: portable settings merged into settings.json"
  [[ $CLOUD -eq 0 ]] && info "Herdr:    shell helpers in ~/.local/bin/"
  echo ""
  info "To uninstall: $0 --uninstall"
  echo ""
}

case "${1:-all}" in
  --skills)     install_skills ;;
  --agents)     install_agents ;;
  --contexts)   install_contexts ;;
  --hooks)      install_hooks ;;
  --settings)   install_settings ;;
  --herdr)      install_herdr ;;
  --claude-md)  install_claude_md ;;
  --statusline) install_statusline ;;
  --cloud)      CLOUD=1; install_all; check || warn "check issues above (@RTK.md is expected in cloud)" ;;
  --check)      check ;;
  --leaks)      leaks && ok "no leaks" ;;
  --uninstall)  uninstall ;;
  all|*)        install_all ;;
esac
