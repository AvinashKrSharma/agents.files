const fs = require('fs');

// UserPromptSubmit hook: file-driven workflow skills must start in a fresh session.
// Blocks /<skill> when this session already ran tools (i.e. holds earlier work).
// Escape hatch: herdr-handoff-split "<cmd>" (fresh split), or /clear, then rerun.
const GATED = ['poc-to-prod', 'poc-sync', 'stack-next', 'stack-split', 'stack-sync'];
const RE = new RegExp(`^\\s*/(?:[\\w.-]+:)?(${GATED.join('|')})(?=\\s|$)`);

let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }
const m = RE.exec(input.prompt || '');
if (!m || !input.transcript_path) process.exit(0);

let lines = [];
try { lines = fs.readFileSync(input.transcript_path, 'utf8').split('\n'); } catch { process.exit(0); }

const usedTools = lines.some(l => {
  let e; try { e = JSON.parse(l); } catch { return false; }
  const c = e.type === 'assistant' && e.message && e.message.content;
  return Array.isArray(c) && c.some(x => x.type === 'tool_use');
});

if (usedTools) {
  console.log(JSON.stringify({
    decision: 'block',
    reason: `fresh-session-gate: /${m[1]} must start in a fresh session (this one already holds other work). Hand off instead: ask Claude to run  herdr-handoff-split "${input.prompt.trim()}" --replace  (or /clear and resend if not in Herdr).`,
  }));
}
