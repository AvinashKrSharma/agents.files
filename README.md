# agents.files

Portable Claude Code config: CLAUDE.md, skills, agents, hooks, contexts, statusline, portable settings.

Scope rule: nothing machine- or company-specific lives here. Model gateway env, API key helpers, MCP servers, and work skills stay machine-local or in a separate private overlay (`~/agents/work`).

## Install

Fresh Mac: run `~/dotfiles/mac-install.sh` — installs deps (jq, node, rtk, herdr), clones this repo, runs the installer, then `rtk init -g` and `herdr integration install claude`.

Manual:

```bash
git clone https://github.com/AvinashKrSharma/agents.files.git ~/agents/files
~/agents/files/install.sh           # symlink everything into ~/.claude, merge settings/portable.json
~/agents/files/install.sh --check   # missing deps, dangling links, unresolved @imports
~/agents/files/install.sh --uninstall
```

`--leaks` greps tracked files for machine/work strings (absolute home paths, plus regexes in `~/agents/work/denylist.txt`); `--check` includes it and a pre-commit hook (`.githooks/`, wired by the installer) runs it.

Partial: `--skills --agents --contexts --hooks --settings --herdr --claude-md --statusline`.

Settings are deep-merged into `~/.claude/settings.json` with jq (backup at `settings.json.bak`); local keys (env, apiKeyHelper, extra plugins) are preserved.

## Claude Code cloud

Repo is private. Create a fine-grained read-only PAT (Contents: read, this repo only) and set it as `GH_TOKEN` in the cloud environment's env vars. Setup script:

```bash
command -v jq >/dev/null || sudo apt-get install -y jq || apt-get install -y jq
git clone "https://x-access-token:${GH_TOKEN}@github.com/AvinashKrSharma/agents.files.git" ~/agents/files
~/agents/files/install.sh --cloud   # everything except herdr; checks jq + node only
```

Limits: no herdr, no rtk (`@RTK.md` import stays unresolved; the installer warns, harmless), `~/agents/memory` is ephemeral per session.

## Layout assumptions

| Path | Role |
|---|---|
| `~/agents/files` | this repo (public-safe, no company or identity specifics) |
| `~/agents/work` | optional private overlay: work skills, lessons, settings, `denylist.txt`. Its own `install.sh` merges `settings/work.json`. Absent on non-work machines; the `@~/agents/work/...` import in CLAUDE.md just goes unresolved |
| `~/agents/memory/<repo>/` | plans (`todo.md`) and `scratch/`; never inside repos |
| `~/agents/lessons/general.md` | general lessons |

Repo checkout locations (e.g. `~/git`) are per-machine and live in the overlay, not here.

Env knobs: `AGENT_BRANCH_PREFIX` (if set, the push hook only allows `<prefix>*` branches; always blocks main/master and non-lease force pushes). Set it from the overlay's `settings/work.json`.

## Contents

| Path | What |
|---|---|
| `claude-md/CLAUDE.md` | Global engineering defaults → `~/.claude/CLAUDE.md` |
| `skills/` | Skills → `~/.claude/skills/` |
| `agents/implementer.md` | Executes an approved plan; never commits |
| `agents/verify.md` | Fresh-context verifier; per-criterion PASS/FAIL with evidence |
| `contexts/` | `dev`, `review`, `research` mode prompts |
| `hooks/suggest-compact.js` | PreToolUse Edit\|Write: suggests `/compact` after many calls |
| `hooks/block-dangerous-git.sh` | PreToolUse Bash: blocks push, reset --hard, clean -f, branch -D |
| `hooks/verify-nudge.js` | Stop: blocks once when a turn changed code but ran no checks |
| `hooks/ui-gate.js` | Stop + `gh pr create`: blocks UI changes without a passing `ui-check` report (repos with a `## UI check` section only) |
| `hooks/memory-context.js` | SessionStart: lists `~/agents/memory/<repo>/` plans in context when you open a repo (worktrees resolve to the main checkout) |
| `agents/ui-check.md` | Playwright MCP check of changed screens on the dev server; SHA-stamped report + screenshots |
| `herdr/wt.sh` → `herdr-wt` | N (≤5) parallel Claude sessions, one worktree each |
| `herdr/eod.sh` → `herdr-eod` | Background read-only research/triage agent → scratch report |
| `herdr/agent.sh` → `herdr-agent` (+ `spawn-agent*.sh` shims) | Spawn/prompt/close child agents; auto-detects Herdr CLI vs desktop app |
| `settings/portable.json` | statusline, hooks, model, auto mode, typescript-lsp, read-only allowlist |

## Permissions

Default mode is `auto`. The `cy` shell function (dotfiles) runs `--dangerously-skip-permissions` only inside containers, worktrees, or `/tmp`.
