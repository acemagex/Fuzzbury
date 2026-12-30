// The one check to run before a pull request; GitHub runs the same.
//
//   node tools/check.js
//
// 1. Knowledge pages: format, links, every page listed (tools/check-knowledge.ps1)
// 2. Secrets in every tracked file (tools/secret-scan.ps1)
// 3. Size limits, so that instructions and pages stay short
// 4. Nothing personal: no path with a user name in it, and no folder that only the author's PC has
// 5. No LÖVE and no platform's name in what all platforms share: core/, game/ and content/ (tools/check-platforms.js)
// 6. The tests of core/, game/ and content/, in every Lua that is here (tools/test-luas.js). GitHub has all four
// 7. The drawings in art/: each can be drawn, with colours of the palette, and the pack shows the same (tools/test-art.js);
//    none is too much for a pocket board, and every letter with an accent is known (tools/check-content.js)
// 8. The game without a window or a sound: adopts, cares, jumps ahead, damages saves, restarts (tools/test-game.js)
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync, execFileSync } = require('child_process');
const { testLuas } = require('./test-luas.js');
const { testArt } = require('./test-art.js');
const { testGame } = require('./test-game.js');
const { checkPlatforms } = require('./check-platforms.js');
const { checkContent } = require('./check-content.js');

const root = path.dirname(__dirname);
const KB = 1024;
// What every session loads, all together. Move detail into a knowledge page instead of raising it.
const ALWAYS_LOADED = ['AGENTS.md', 'CLAUDE.md', 'knowledge/lessons/core.md'];
const ALWAYS_LOADED_MAX = 7 * KB;
const PAGE_MAX = 10 * KB;
const NOW_MAX = 2 * KB;

const problems = [];
const size = (file) => Buffer.byteLength(fs.readFileSync(path.join(root, file), 'utf8').replace(/\r\n/g, '\n'));

function script(name) {
  const r = spawnSync('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join('tools', name)], { cwd: root, encoding: 'utf8' });
  const said = ((r.stdout || '') + (r.stderr || '')).trim();
  if (said) console.log(said);
  if (r.status !== 0) problems.push(`${name} failed${r.error ? ': ' + r.error.message : ''}`);
}

// Tracked files, and new ones that git doesn't ignore: a page counts before it is committed.
const files = execFileSync('git', ['-c', 'core.quotePath=false', 'ls-files', '--cached', '--others', '--exclude-standard'], { cwd: root, encoding: 'utf8' })
  .split('\n').filter((f) => f && fs.existsSync(path.join(root, f)));
if (!files.includes('AGENTS.md')) problems.push('git listed no AGENTS.md, so the file list is wrong');

script('check-knowledge.ps1');
script('secret-scan.ps1');

const loaded = ALWAYS_LOADED.reduce((sum, f) => sum + size(f), 0);
console.log(`loaded into every session: ${loaded} of ${ALWAYS_LOADED_MAX} bytes`);
if (loaded > ALWAYS_LOADED_MAX) problems.push(`${ALWAYS_LOADED.join(', ')} together are ${loaded} bytes; the limit is ${ALWAYS_LOADED_MAX}`);

for (const f of files.filter((f) => f.startsWith('knowledge/') && f.endsWith('.md') && !f.includes('/archive/'))) {
  const max = f === 'knowledge/now.md' ? NOW_MAX : PAGE_MAX;
  if (size(f) > max) problems.push(`${f} is ${size(f)} bytes; the limit is ${max}. Split it, or cut it down`);
}

const onlyHere = /\b[A-Z]:[\\/]Programming\b|\bws\.js\b/;
const personal = /[A-Za-z]:[\\/]Users[\\/](?!<user>)[^\\/\s"'`]+|\/(?:home|Users)\/(?!<user>)[a-z][\w.-]+\//;
for (const f of files.filter((f) => /\.(md|js|json|lua|html|css|yml|ps1|sh|txt|toml)$/.test(f) && f !== 'tools/check.js')) {
  fs.readFileSync(path.join(root, f), 'utf8').split('\n').forEach((line, i) => {
    if (personal.test(line)) problems.push(`${f}:${i + 1} holds a path with a user name; write <user> or a relative path`);
    if (onlyHere.test(line)) problems.push(`${f}:${i + 1} names something that only the author's PC has. It belongs in CLAUDE.local.md`);
  });
}

problems.push(...checkPlatforms());

const luas = testLuas();
problems.push(...luas.problems);

const art = testArt();
problems.push(...art.problems);
if (art.made) problems.push(...checkContent(art.made));

problems.push(...testGame().problems); // packs the drawings itself

if (problems.length) {
  console.error(`\n${problems.length} problem(s):\n` + problems.map((p) => '  - ' + p).join('\n'));
  process.exit(1);
}
console.log(luas.missing.length ? `All checks passed, but core/ and game/ were NOT tested on ${luas.missing.join(', ')}. GitHub does that.` : 'All checks passed.');
