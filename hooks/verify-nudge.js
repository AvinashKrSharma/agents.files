const fs = require('fs');

// Stop hook: non-blocking reminder when this turn edited files but ran no verification.
let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }
if (input.stop_hook_active || !input.transcript_path) process.exit(0);

const VERIFY = /\b(test|tests|jest|vitest|pytest|playwright|tsc|typecheck|lint|eslint|go test|cargo (test|check)|make (check|test)|bash -n|--check)\b/;

let lines;
try { lines = fs.readFileSync(input.transcript_path, 'utf8').trim().split('\n'); } catch { process.exit(0); }

let edited = false, verified = false;
for (let i = lines.length - 1; i >= 0; i--) {
  let e; try { e = JSON.parse(lines[i]); } catch { continue; }
  const content = e.message && e.message.content;
  if (e.type === 'user' && !e.isSidechain && (typeof content === 'string' ||
      (Array.isArray(content) && content.some(c => c.type === 'text')))) break;
  if (e.type !== 'assistant' || !Array.isArray(content)) continue;
  for (const c of content) {
    if (c.type !== 'tool_use') continue;
    if (/^(Edit|Write|NotebookEdit)$/.test(c.name)) edited = true;
    if (c.name === 'Bash' && VERIFY.test((c.input && c.input.command) || '')) verified = true;
    if (c.name === 'Agent' && /verif/i.test(JSON.stringify(c.input || {}))) verified = true;
  }
}

if (edited && !verified) {
  console.log(JSON.stringify({ systemMessage: 'verify-nudge: files edited this turn but no tests/typecheck/lint or verify agent ran.' }));
}
