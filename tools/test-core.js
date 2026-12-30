// Runs the tests of core/ in every Lua that is here, and compares what they tell of the same sixty lives
// (tests/core/story.lua). tools/check.js runs this too.
//
//   node tools/test-core.js                       every Lua
//   node tools/test-core.js lua51 lua55 luau      only these; then a missing one is a failure
//
// On a PC only LuaJIT is expected, and the others are reported as not tested. GitHub tests all four, in two
// jobs (.github/workflows/checks.yml): a Linux minute costs half as much as a Windows one.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const root = path.dirname(__dirname);
const onGitHub = process.env.GITHUB_ACTIONS === 'true';

// `says`: how it has to call itself, so that no other Lua is tested in its name.
const LUAS = [
  { key: 'luajit', name: 'LuaJIT', says: 'LuaJIT 2.1.', program: love, args: [path.join(root, 'tests', 'core', 'love')] },
  { key: 'lua51', name: 'Lua 5.1', says: 'Lua 5.1', program: () => process.env.FUZZBURY_LUA51 },
  { key: 'lua55', name: 'Lua 5.5 with 32 bits', says: 'Lua 5.5 with 32 bits', program: () => process.env.FUZZBURY_LUA55 },
  { key: 'luau', name: 'Luau', says: 'Luau', program: () => process.env.FUZZBURY_LUAU },
];

// LuaJIT comes with LÖVE 11.5: FUZZBURY_LOVE = path of lovec.exe, or local/tools/love-11.5/ in the main folder.
// A task's folder has no local/tools/ of its own; git lists the main folder first.
// It needs tests/core/love/ as its first argument: with any other file it shows an error window and waits.
function love() {
  if (process.env.FUZZBURY_LOVE) return process.env.FUZZBURY_LOVE;
  const r = spawnSync('git', ['worktree', 'list', '--porcelain'], { cwd: root, encoding: 'utf8' });
  const first = /^worktree (.+)$/m.exec(r.stdout || '');
  return path.join(first ? first[1].trim() : root, 'local', 'tools', 'love-11.5', 'love-11.5-win64', 'lovec.exe');
}

// One file with everything in it, since Luau's program can't read files.
function pack(file) {
  const texts = [];
  for (const folder of ['core', 'tests/core', 'tests/core/saves']) {
    for (const name of fs.readdirSync(path.join(root, folder)).filter((n) => /\.(lua|txt)$/.test(n)).sort()) {
      const text = [...fs.readFileSync(path.join(root, folder, name))]
        .map((b) => (b >= 32 && b < 127 && b !== 34 && b !== 92 ? String.fromCharCode(b) : '\\' + String(b).padStart(3, '0'))).join('');
      texts.push(`["${folder}/${name}"] = "${text}",\n`);
    }
  }
  fs.writeFileSync(file, `FUZZBURY_FILES = {\n${texts.join('')}}
local run = assert((loadstring or load)(FUZZBURY_FILES["tests/core/run.lua"], "@tests/core/run.lua"))
if run() > 0 then error("tests of core/ failed", 0) end\n`);
}

// Runs one Lua. Gives { problem } or { story }.
function test(lua, program, file) {
  const r = spawnSync(program, [...(lua.args || []), file], { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 2 * 60 * 1000 });
  const lines = ((r.stdout || '') + (r.stderr || '')).split(/\r?\n/).filter(Boolean);
  const story = lines.filter((l) => l.startsWith('story: ')).map((l) => l.slice(7));
  console.log(`core/ on ${lua.name}: ${lines.filter((l) => !l.startsWith('story: ')).join('\n')}`);
  // The exit code alone could come from a program that never got to the tests.
  const count = /^(\d+) passed, (\d+) failed on (.+)$/m.exec(lines.join('\n'));
  if (r.error) return { problem: r.error.message };
  if (!count || Number(count[1]) + Number(count[2]) === 0) return { problem: 'the tests did not run to the end' };
  if (count[2] !== '0') return { problem: `${count[2]} test(s) failed` };
  if (!count[3].startsWith(lua.says)) return { problem: `this is ${count[3]}` };
  if (r.status !== 0 || story.length === 0) return { problem: 'it stopped before the end' };
  return { story };
}

function difference(one, other) {
  const at = one.story.findIndex((line, i) => line !== other.story[i]);
  if (at < 0 && one.story.length === other.story.length) return null;
  return `the same lives end differently on ${one.name} and ${other.name}:\n      ${one.story[at] || "(no more)"}\n      ${other.story[at] || "(no more)"}`;
}

// Prints what happened. Gives the problems, and the names of the Luas that weren't tested.
function testCore(only) {
  const problems = [];
  const missing = [];
  const told = [];
  // What GitHub's first job found out, handed on by the second.
  const elsewhere = (onGitHub && process.env.FUZZBURY_ELSEWHERE && JSON.parse(process.env.FUZZBURY_ELSEWHERE)) || { luas: [] };
  const folder = path.join(root, 'local', 'temp', 'test-core-' + process.pid);
  const file = path.join(folder, 'all.lua');
  fs.mkdirSync(folder, { recursive: true });
  try {
    pack(file);
    for (const lua of LUAS.filter((l) => !only || only.includes(l.key))) {
      if (elsewhere.luas.includes(lua.key)) {
        console.log(`core/ on ${lua.name}: passed in GitHub's other job`);
        told.push({ name: lua.name, story: elsewhere.story });
        continue;
      }
      const program = lua.program();
      if (!program || !fs.existsSync(program)) {
        console.log(`core/ on ${lua.name}: NOT TESTED, it isn't here${program ? ': ' + program : ''}`);
        missing.push(lua.name);
        if (onGitHub || only) problems.push(`the tests of core/ did not pass on ${lua.name}: it isn't here, and no other job of GitHub's passed it`);
        continue;
      }
      const { problem, story } = test(lua, program, file);
      if (problem) problems.push(`core/ on ${lua.name}: ${problem}`);
      else told.push({ name: lua.name, story });
    }
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
  for (const one of told.slice(1)) {
    const unlike = difference(told[0], one);
    if (unlike) problems.push(unlike);
  }
  if (told.length > 1 && !problems.length) console.log(`the same lives end the same on ${told.map((t) => t.name).join(', ')}`);
  return { problems, missing, story: told.length ? told[0].story : [] };
}

module.exports = { testCore };

if (require.main === module) {
  const only = process.argv.slice(2);
  const unknown = only.filter((key) => !LUAS.some((l) => l.key === key));
  if (unknown.length) throw new Error('no such Lua: ' + unknown.join(', '));
  const { problems, story } = testCore(only.length ? only : null);
  for (const p of problems) console.error('  - ' + p);
  if (!problems.length && only.length && process.env.GITHUB_OUTPUT) {
    fs.appendFileSync(process.env.GITHUB_OUTPUT, `tested=${JSON.stringify({ luas: only, story })}\n`);
  }
  process.exitCode = problems.length ? 1 : 0;
}
