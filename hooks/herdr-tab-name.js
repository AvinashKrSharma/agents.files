const fs = require('fs');
const os = require('os');
const { spawn } = require('child_process');

// UserPromptSubmit hook: on a Herdr desktop tab's first prompt, name the tab after the
// task and move it to the space Haiku picks (herdr-route-tab). Tabs already named
// (F2, or an earlier prompt) are left alone. Runs detached: the prompt is never delayed.
if (process.env.HERDR_TAB_NAMING || !process.env.HC_TERMINAL_ID) process.exit(0);

let input = {};
try { input = JSON.parse(fs.readFileSync(0, 'utf8')); } catch { process.exit(0); }
const prompt = (input.prompt || '').trim();
if (prompt.split(/\s+/).length < 3) process.exit(0);

spawn(`${os.homedir()}/.local/bin/herdr-route-tab`, [process.env.HC_TERMINAL_ID, prompt], {
  detached: true,
  stdio: 'ignore',
}).unref();
