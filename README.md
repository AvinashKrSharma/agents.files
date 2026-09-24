# agents.files

Opinionated Claude Code skills, agents, and hooks. Not a generic toolkit — this encodes a specific engineering taste: adversarial reviews, systematic verification, minimal-change fixes, structured planning.

Install what fits your workflow. Ignore what doesn't.

## Quick Start

```bash
# Clone
git clone https://github.com/YOUR_USER/agents.files.git ~/agents.files

# Install everything (plugin + agents + contexts)
~/agents.files/install.sh
```

That's it. Skills are available as `/agents.files:code-review`, agents are in `~/.claude/agents/`, contexts in `~/.claude/contexts/`, and hooks are wired via the plugin system.

## Install Options

```bash
# Full install (recommended)
./install.sh

# Individual components
./install.sh --plugin      # skills + hooks only (via Claude Code plugin)
./install.sh --agents      # agents only (symlinked to ~/.claude/agents/)
./install.sh --contexts    # context modes only (symlinked to ~/.claude/contexts/)
./install.sh --hooks       # manual hook symlinks (use if not using plugin system)

# Remove everything
./install.sh --uninstall
```

### Alternative: Plugin-only install (no clone needed)

```bash
# From GitHub (skills + hooks only, no agents/contexts)
claude plugin install YOUR_USER/agents.files

# From local directory
claude plugin install ~/agents.files
```

### Alternative: Zero-config for your team

Add to your project's `.claude/settings.json`:

```json
{
  "extraKnownMarketplaces": {
    "ai-files": {
      "source": { "source": "github", "repo": "YOUR_USER/agents.files" }
    }
  },
  "enabledPlugins": {
    "agents.files@ai-files": true
  }
}
```

Every developer trusting the settings file gets the plugin auto-installed.

## What's Included

### Skills

| Skill | What it does |
|-------|-------------|
| **code-review** | Adversarial multi-agent PR review. 3 parallel reviewers + debate agent to filter false positives. Reads project CLAUDE.md for conventions. |
| **review-tests** | Test quality audit. Usefulness over coverage, correctness first, edge cases, readability. Framework-agnostic. |
| **summarize-post** | Critical article summarization. TL;DR, key claims, author's agenda, gaps, verdict. |
| **design-doc** | Adversarial design doc sparring partner. Iterative narrowing: constraints, approaches, holes, detailed design, skeptical review. |
| **verify** | Pre-PR verification. Auto-detects build tool, runs lint/build/test/format, then chains into code-review for a local adversarial review before pushing. |
| **herdr-orchestrate** | Multi-agent orchestration via Herdr. Spawn, prompt, and coordinate child agents from a parent session. Handles permission inheritance and lifecycle. |

### Agents

| Agent | Model | Write Access | Purpose |
|-------|-------|-------------|---------|
| **code-reviewer** | Opus | No | Executes the full code-review skill methodology (3 reviewers + debate + scoring). Read-only. |
| **planner** | Opus | No | Maps blast radius, proposes phased implementation. |

### Contexts

Mode switches. Reference in prompts: `Read @~/.claude/contexts/review.md then review this diff.`

| Context | Mode |
|---------|------|
| **dev** | Implementation. Write code first, explain after. |
| **review** | Read-only. Report findings, never modify files. |
| **research** | Read widely. Use subagents. Cite file:line. |

### Hooks

Registered automatically via the plugin system (`hooks/hooks.json`). If installing manually, see `./install.sh --hooks` for wiring instructions.

| Hook | Event | What it does |
|------|-------|-------------|
| **suggest-compact.js** | `PreToolUse` (Edit\|Write) | Counts tool calls, suggests `/compact` at 50 calls |
| **session-end.js** | `SessionEnd` | Structured session summary in `~/memory/sessions/` |
| **block-stray-files.sh** | `PreToolUse` (Write) | Blocks stray `.md`/`.txt` in repos (allows CLAUDE.md, README, .claude/) |

## Philosophy

- **Adversarial > single-pass.** code-review and design-doc argue against their own findings. False positives erode trust faster than missed bugs.
- **Convention-aware.** Skills read the project's CLAUDE.md for rules instead of hardcoding them. Works in any repo that has one.
- **Bounded agents.** Review agents have no Edit access. Build-fixer caps at 10 turns. Scope prevents runaway.
- **Minimal-change.** Build-fixer fixes one error at a time. Checkpoint creates one commit. Nothing does more than asked.

## Structure

```
agents.files/
├── .claude-plugin/
│   └── plugin.json            # Plugin manifest
├── skills/
│   ├── code-review/SKILL.md
│   ├── review-tests/SKILL.md
│   ├── summarize-post/SKILL.md
│   ├── design-doc/SKILL.md
│   ├── verify/SKILL.md
│   ├── herdr-orchestrate/SKILL.md
├── agents/
│   ├── code-reviewer.md
│   └── planner.md
├── contexts/
│   ├── dev.md
│   ├── review.md
│   └── research.md
├── hooks/
│   ├── hooks.json             # Plugin hook declarations
│   ├── suggest-compact.js
│   ├── session-end.js
│   └── block-stray-files.sh
├── install.sh                 # One-command setup
└── README.md
```

## License

MIT
