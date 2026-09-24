const fs = require('fs');
const path = require('path');

const sessionsDir = path.join(process.env.HOME, 'memory', 'sessions');
fs.mkdirSync(sessionsDir, { recursive: true });

const date = new Date().toISOString().split('T')[0];
const sessionId = process.env.CLAUDE_SESSION_ID || 'unknown';
const shortId = sessionId.slice(0, 8);
const filePath = path.join(sessionsDir, `${date}-${shortId}-session.md`);

const template = `# Session: ${date} (${shortId})
## Working Directory
${process.env.CLAUDE_PROJECT_DIR || process.cwd()}

## What Was Done
<!-- filled by Claude or manually -->

## In Progress
<!-- incomplete work -->

## Notes for Next Session
<!-- context to carry forward -->

## Key Files Touched
<!-- list of files -->

Last Updated: ${new Date().toISOString()}
`;

if (!fs.existsSync(filePath)) {
  fs.writeFileSync(filePath, template);
  console.error(`[Hook] Session summary saved: ${filePath}`);
}
