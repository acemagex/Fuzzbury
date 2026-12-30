// A test that starts Edge calls this first of all:
//
//   require('../hidden.js')();
//
// On Windows it starts the same test once more on a desktop of its own, which is never shown, and passes its output and
// its exit code on. What a program starts inherits its desktop, so Edge lands there too. On the author's desktop Windows
// would keep a small empty window in Alt+Tab for each of Edge's tabs, even after Edge has ended. Costs about a second.
'use strict';
const path = require('path');
const { spawnSync } = require('child_process');

// As a Windows program takes its command line apart.
const quoted = (text) => `"${text.replace(/(\\*)"/g, '$1$1\\"').replace(/(\\+)$/, '$1$1')}"`;

module.exports = () => {
  if (process.platform !== 'win32' || process.env.FUZZBURY_HIDDEN) return;
  const { status, error } = spawnSync('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(__dirname, 'hidden.ps1')], {
    stdio: ['ignore', 'inherit', 'inherit'], windowsHide: true,
    env: { ...process.env, FUZZBURY_HIDDEN: [process.execPath, ...process.execArgv, ...process.argv.slice(1)].map(quoted).join(' '), FUZZBURY_HIDDEN_FOR: String(process.pid) },
  });
  if (error) console.error('no hidden desktop: ' + error.message);
  process.exit(status === null ? 1 : status);
};
