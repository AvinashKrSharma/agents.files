# agents.files

Portable Claude Code config: CLAUDE.md, skills, agents, hooks, contexts, statusline, portable settings.

Scope rule: nothing machine- or company-specific lives here. Model gateway env, API key helpers, MCP servers, and work skills stay machine-local or in a separate private overlay (`~/agents.work`).

## Install

Fresh Mac: run `~/dotfiles/mac-install.sh` — installs deps (jq, node, rtk, herdr), clones this repo, runs the installer, then `rtk init -g` and `herdr integration install claude`.

Manual:

```bash
git clone https://github.com/AvinashKrSharma/agents.files.git ~/agents.files
~/agents.files/install.sh           # symlink everything into ~/.claude, merge settings/portable.json
~/agents.files/install.sh --check   # missing deps, dangling links, unresolved @imports
~/agents.files/install.sh --uninstall
```

Partial: `--skills --agents --contexts --hooks --settings --herdr --claude-md --statusline`.

Settings are deep-merged into `~/.claude/settings.json` with jq (backup at `settings.json.bak`); local keys (env, apiKeyHelper, extra plugins) are preserved.

## Contents

| Path | What |
|---|---|
| `claude-md/CLAUDE.md` | Global engineering defaults → `~/.claude/CLAUDE.md` |
| `skills/` | Skills → `~/.claude/skills/` |
| `agents/implementer.md` | Executes an approved plan; never commits |
| `agents/verify.md` | Fresh-context verifier; per-criterion PASS/FAIL with evidence |
| `contexts/` | `dev`, `review`, `research` mode prompts |
| `hooks/suggest-compact.js` | PreToolUse Edit\|Write: suggests `/compact` after many calls |
| `hooks/block-stray-files.sh` | PreToolUse Write: blocks stray `.md`/`.txt` in repos |
| `hooks/block-dangerous-git.sh` | PreToolUse Bash: blocks push, reset --hard, clean -f, branch -D |
| `hooks/verify-nudge.js` | Stop: reminds when a turn edited files but ran no checks |
| `hooks/session-end.js` | SessionEnd: stub summary in `~/memory/sessions/` |
| `herdr/wt.sh` → `herdr-wt` | N (≤5) parallel Claude sessions, one worktree each |
| `herdr/eod.sh` → `herdr-eod` | Background read-only research/triage agent → scratch report |
| `herdr/spawn-agent*.sh` | Spawn child agents in herdr panes/tabs |
| `settings/portable.json` | statusline, hooks, model, auto mode, typescript-lsp, read-only allowlist |

## Permissions

Default mode is `auto`. The `cy` shell function (dotfiles) runs `--dangerously-skip-permissions` only inside containers, worktrees, or `/tmp`.
