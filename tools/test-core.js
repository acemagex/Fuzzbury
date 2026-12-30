// Runs the tests of core/ in every Lua that is here. tools/check.js runs them too.
//
//   node tools/test-core.js
//
// core/ has to work in LuaJIT (the game), Lua 5.5 (pocket boards) and Lua 5.1 (closest to Roblox).
// - LuaJIT comes with LÖVE 11.5: local/tools/love-11.5/ in the main folder, or FUZZBURY_LOVE = path of lovec.exe
// - 5.1 and 5.5 come with the Python package lupa 2.9: unpacked in local/tools/lupa-2.9/ in the main folder,
//   or installed, or FUZZBURY_LUPA = the folder that holds it
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const root = path.dirname(__dirname);
const onGitHub = process.env.GITHUB_ACTIONS === 'true';

// `needed`: on GitHub, a missing one is a failure. lupa waits for the author's yes (issue 4);
// after it, .github/workflows/checks.yml fetches it, and these two become true.
const LUAS = [
  { name: 'LuaJIT', needed: true, start: love },
  { name: 'Lua 5.1', needed: false, start: () => lupa('lua51') },
  { name: 'Lua 5.5', needed: false, start: () => lupa('lua55') },
];

// A task's folder has no local/ of its own; git lists the main folder first.
function mainFolder() {
  const r = spawnSync('git', ['worktree', 'list', '--porcelain'], { cwd: root, encoding: 'utf8' });
  const first = /^worktree (.+)$/m.exec(r.stdout || '');
  return first ? first[1].trim() : root;
}
const tool = (...parts) => path.join(mainFolder(), 'local', 'tools', ...parts);

function run(program, args) {
  return spawnSync(program, args, { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 5 * 60 * 1000 });
}

// Each gives what the program did, or { missing: why }.
function love() {
  const exe = process.env.FUZZBURY_LOVE || tool('love-11.5', 'love-11.5-win64', 'lovec.exe');
  if (!fs.existsSync(exe)) return { missing: 'LÖVE 11.5 is not at ' + exe };
  return run(exe, [path.join(root, 'tests', 'core', 'love'), root]);
}

function lupa(which) {
  const folder = process.env.FUZZBURY_LUPA || tool('lupa-2.9');
  const args = ['-I', path.join(root, 'tests', 'core', 'lupa_run.py'), root, which];
  if (fs.existsSync(folder)) args.push(folder);
  const r = run('python', args);
  if (r.error && r.error.code === 'ENOENT') return { missing: 'there is no Python' };
  if (r.status === 3) return { missing: 'the Python package lupa is not here' };
  return r;
}

// Prints what happened. Gives the problems, and the names of the Luas that are missing.
function testCore() {
  const problems = [];
  const missing = [];
  for (const lua of LUAS) {
    const r = lua.start();
    if (r.missing) {
      console.log(`core/ on ${lua.name}: NOT TESTED, ${r.missing}`);
      missing.push(lua.name);
      if (onGitHub && lua.needed) problems.push(`the tests of core/ did not run on ${lua.name}: ${r.missing}`);
      continue;
    }
    const said = ((r.stdout || '') + (r.stderr || '')).trim();
    console.log(`core/ on ${lua.name}: ${said}`);
    // The exit code alone could come from a program that never got to the tests.
    const count = /^(\d+) passed, (\d+) failed/m.exec(said);
    if (r.error) problems.push(`core/ on ${lua.name}: ${r.error.message}`);
    else if (!count || Number(count[1]) + Number(count[2]) === 0) problems.push(`core/ on ${lua.name}: the tests did not run to the end`);
    else if (r.status !== 0 || count[2] !== '0') problems.push(`core/ on ${lua.name}: ${count[2]} test(s) failed`);
  }
  return { problems, missing };
}

module.exports = { testCore };

if (require.main === module) {
  const { problems } = testCore();
  for (const p of problems) console.error('  - ' + p);
  process.exitCode = problems.length ? 1 : 0;
}
