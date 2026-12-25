const fs = require('fs');
const os = require('os');
const path = require('path');

// PreToolUse Edit|Write: suggest /compact after N edits in this session.
// Session id comes from hook stdin (there is no CLAUDE_SESSION_ID env var).
let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch {}
if (!input.session_id) process.exit(0);

const counterFile = path.join(os.tmpdir(), `claude-compact-${input.session_id}.json`);
const threshold = parseInt(process.env.COMPACT_THRESHOLD || '30');

let data = { count: 0 };
try { data = JSON.parse(fs.readFileSync(counterFile, 'utf8')); } catch {}
data.count++;
fs.writeFileSync(counterFile, JSON.stringify(data));

if (data.count === threshold || (data.count > threshold && (data.count - threshold) % 25 === 0)) {
  console.error(`[Hook] ${data.count} edits this session. /compact if same task; /rename + /clear if switching.`);
}
