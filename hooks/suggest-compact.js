const fs = require('fs');
const path = require('path');

const sessionId = process.env.CLAUDE_SESSION_ID || 'default';
const counterFile = path.join(process.env.HOME, 'memory', 'sessions', `compact-counter-${sessionId}.json`);
const threshold = parseInt(process.env.COMPACT_THRESHOLD || '30');

let data = { count: 0 };
try { data = JSON.parse(fs.readFileSync(counterFile, 'utf8')); } catch {}
data.count++;

fs.mkdirSync(path.dirname(counterFile), { recursive: true });
fs.writeFileSync(counterFile, JSON.stringify(data));

if (data.count === threshold) {
  console.error(`[Hook] ${threshold} tool calls reached. /compact if continuing the same task; /rename + /clear if switching tasks.`);
} else if (data.count > threshold && (data.count - threshold) % 25 === 0) {
  console.error(`[Hook] ${data.count} tool calls. /compact if same task; /rename + /clear if switching.`);
}
