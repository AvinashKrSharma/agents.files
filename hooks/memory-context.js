const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

// SessionStart hook: if ~/agents/memory/<repo>/ exists for the repo you opened (worktrees resolve to the
// main checkout's name), add its path and a short listing of plans to the session context.
let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }

const git = (...args) => {
  try { return execFileSync('git', ['-C', input.cwd || process.cwd(), ...args], { encoding: 'utf8', stdio: ['ignore', 'pipe', 'ignore'] }).trim(); }
  catch { return ''; }
};
const common = git('rev-parse', '--path-format=absolute', '--git-common-dir');
if (!common) process.exit(0);
const name = path.basename(path.dirname(common));
const dir = path.join(process.env.AGENTS_HOME || path.join(os.homedir(), 'agents'), 'memory', name);
let entries;
try { entries = fs.readdirSync(dir, { withFileTypes: true }); } catch { process.exit(0); }

const items = entries
  .filter(e => e.name !== 'scratch' && !e.name.startsWith('.'))
  .map(e => {
    const p = path.join(dir, e.name);
    let mtime = 0; try { mtime = fs.statSync(p).mtimeMs; } catch {}
    return { name: e.name + (e.isDirectory() ? '/' : ''), mtime };
  })
  .sort((a, b) => b.mtime - a.mtime)
  .slice(0, 12);
if (!items.length) process.exit(0);

const ago = ms => { const d = Math.floor((Date.now() - ms) / 86400000); return d <= 0 ? 'today' : `${d}d ago`; };
const text = [
  `Plans and notes for this repo live in ~/agents/memory/${name}/ (scratch/reports in ~/agents/memory/${name}/scratch/). Most recent:`,
  ...items.map(i => `- ${i.name} (${ago(i.mtime)})`),
  'Read a plan only if the task relates to it; do not load them all.',
].join('\n');

console.log(JSON.stringify({ hookSpecificOutput: { hookEventName: 'SessionStart', additionalContext: text } }));
