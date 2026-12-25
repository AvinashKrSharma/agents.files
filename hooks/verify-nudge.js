const fs = require('fs');

// Stop hook: blocks once when this turn changed code (directly or via `implementer`)
// but ran no tests/typecheck/lint and no `verify` agent. Second stop passes
// (stop_hook_active), so Claude can state why no check applies.
let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }
if (input.stop_hook_active || !input.transcript_path) process.exit(0);

const VERIFY = /\b(test|tests|jest|vitest|pytest|playwright|tsc|typecheck|lint|eslint|go test|cargo (test|check)|make (check|test)|bash -n|node --check|--check)\b/;
// Notes, plans, lessons and docs don't need a test run.
const NON_CODE = /(\.mdx?|\.txt)$|\/memory\/|\/lessons\//;

let lines;
try { lines = fs.readFileSync(input.transcript_path, 'utf8').trim().split('\n'); } catch { process.exit(0); }

let changed = false, verified = false;
for (let i = lines.length - 1; i >= 0; i--) {
  let e; try { e = JSON.parse(lines[i]); } catch { continue; }
  const content = e.message && e.message.content;
  if (e.type === 'user' && !e.isSidechain && (typeof content === 'string' ||
      (Array.isArray(content) && content.some(c => c.type === 'text')))) break;
  if (e.type !== 'assistant' || !Array.isArray(content)) continue;
  for (const c of content) {
    if (c.type !== 'tool_use') continue;
    const inp = c.input || {};
    if (/^(Edit|Write|NotebookEdit)$/.test(c.name) && !NON_CODE.test(inp.file_path || inp.notebook_path || '')) changed = true;
    if (c.name === 'Agent' && inp.subagent_type === 'implementer') changed = true;
    if (c.name === 'Agent' && inp.subagent_type === 'verify') verified = true;
    if (c.name === 'Bash' && VERIFY.test(inp.command || '')) verified = true;
  }
}

if (changed && !verified) {
  console.log(JSON.stringify({
    decision: 'block',
    reason: 'verify-gate: code changed this turn (directly or via implementer) but no tests/typecheck/lint or `verify` agent ran. Run the relevant check (or the `verify` subagent for non-trivial changes) before finishing. If no check applies, say why in one line and stop.',
  }));
}
