const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

// UI gate, opt-in per repo: active only where CLAUDE.local.md / CLAUDE.md / AGENTS.md has a `## UI check` section.
// - Stop: blocks once when this turn changed UI files and no `ui-check` agent ran (and HEAD has no passing report).
// - PreToolUse Bash `gh pr create`: blocks when the branch changes UI files and HEAD has no PASS/SKIPPED ui-check report.
// Escape hatch for gh: prefix the command with UI_CHECK_SKIP=1 (then list the UI under "Not verified:").
// Report path (must match agents/ui-check.md): ~/agents/memory/<repo-name>/scratch/ui-check/<sha12>/report.md

const UI_FILE = /\.(tsx|jsx|scss|css|less)$/;
const NOT_UI = /(\.(test|spec|stories)\.|\/__tests__\/|\/playwright\/|\/cypress\/|\/jest\/)/;
const isUi = f => UI_FILE.test(f) && !NOT_UI.test(f);

let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }

const git = (dir, ...args) => {
  try { return execFileSync('git', ['-C', dir, ...args], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim(); }
  catch { return ''; }
};

function repoInfo(dir) {
  const top = git(dir, 'rev-parse', '--show-toplevel');
  if (!top) return null;
  const common = git(dir, 'rev-parse', '--path-format=absolute', '--git-common-dir');
  const mainRoot = common ? path.dirname(common) : top;
  const configured = [top, mainRoot].some(r => ['CLAUDE.local.md', 'CLAUDE.md', 'AGENTS.md'].some(f => {
    try { return /^## UI check\b/m.test(fs.readFileSync(path.join(r, f), 'utf8')); } catch { return false; }
  }));
  if (!configured) return null;
  const sha = git(top, 'rev-parse', '--short=12', 'HEAD');
  return { top, name: path.basename(mainRoot), sha };
}

function reportResult(info) {
  const p = path.join(process.env.AGENTS_HOME || path.join(os.homedir(), 'agents'), 'memory', info.name, 'scratch', 'ui-check', info.sha, 'report.md');
  try { return (/^Result:\s*(\w+)/m.exec(fs.readFileSync(p, 'utf8')) || [])[1] || 'UNKNOWN'; }
  catch { return null; }
}
const passing = r => r === 'PASS' || r === 'SKIPPED';

const dirtyFiles = top => [
  ...git(top, 'diff', '--name-only', 'HEAD').split('\n'),
  ...git(top, 'ls-files', '--others', '--exclude-standard').split('\n'),
].filter(Boolean);

function branchUiFiles(top) {
  const base = ['origin/HEAD', 'origin/master', 'origin/main']
    .map(ref => git(top, 'merge-base', 'HEAD', ref)).find(Boolean);
  const committed = base ? git(top, 'diff', '--name-only', `${base}...HEAD`).split('\n') : [];
  return [...committed, ...dirtyFiles(top)].filter(Boolean).filter(isUi);
}

// --- PreToolUse: gh pr create -------------------------------------------
if (input.hook_event_name === 'PreToolUse') {
  const cmd = (input.tool_input && input.tool_input.command) || '';
  if (!/(^|[;&|(]\s*|\s)(rtk\s+)?gh\s+pr\s+create\b/.test(cmd)) process.exit(0);
  if (/\bUI_CHECK_SKIP=1\b/.test(cmd)) process.exit(0);
  const info = repoInfo(input.cwd || process.cwd());
  if (!info) process.exit(0);
  const ui = branchUiFiles(info.top);
  if (!ui.length) process.exit(0);
  const r = reportResult(info);
  if (passing(r)) process.exit(0);
  console.error(`BLOCKED by ui-gate: this branch changes UI (${ui.slice(0, 3).join(', ')}${ui.length > 3 ? ', …' : ''}) and HEAD ${info.sha} has ${r ? `a ui-check report with Result: ${r}` : 'no ui-check report'}. Run the \`ui-check\` agent first and fix until PASS. If a browser check truly cannot apply, rerun with UI_CHECK_SKIP=1 prefixed and list the UI under "Not verified:" in the PR body.`);
  process.exit(2);
}

// --- Stop: UI changed this turn, no ui-check ----------------------------
if (input.stop_hook_active || !input.transcript_path) process.exit(0);
let lines;
try { lines = fs.readFileSync(input.transcript_path, 'utf8').trim().split('\n'); } catch { process.exit(0); }

const uiDirs = new Set();
let implementer = false, ran = false;
for (let i = lines.length - 1; i >= 0; i--) {
  let e; try { e = JSON.parse(lines[i]); } catch { continue; }
  const content = e.message && e.message.content;
  if (e.type === 'user' && !e.isSidechain && (typeof content === 'string' ||
      (Array.isArray(content) && content.some(c => c.type === 'text')))) break;
  if (e.type !== 'assistant' || !Array.isArray(content)) continue;
  for (const c of content) {
    if (c.type !== 'tool_use') continue;
    const inp = c.input || {};
    if (/^(Edit|Write)$/.test(c.name) && isUi(inp.file_path || '')) uiDirs.add(path.dirname(inp.file_path));
    if (c.name === 'Agent' && inp.subagent_type === 'implementer') implementer = true;
    if (c.name === 'Agent' && inp.subagent_type === 'ui-check') ran = true;
  }
}
if (ran) process.exit(0);

const repos = new Map();
for (const d of uiDirs) { const info = repoInfo(d); if (info) repos.set(info.top, info); }
if (implementer && input.cwd) {
  const info = repoInfo(input.cwd);
  if (info && dirtyFiles(info.top).some(isUi)) repos.set(info.top, info);
}
const unchecked = [...repos.values()].filter(info => !passing(reportResult(info)));
if (!unchecked.length) process.exit(0);

console.log(JSON.stringify({
  decision: 'block',
  reason: `ui-gate: UI files changed this turn in ${unchecked.map(r => r.name).join(', ')} but no \`ui-check\` agent ran. Run it with the acceptance criteria before finishing. If the change has no visible effect, say why in one line and stop.`,
}));
