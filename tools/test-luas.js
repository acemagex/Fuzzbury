// Runs core/, game/ and content/ in every Lua that is here, and compares what they tell: of the same sixty lives
// (tests/core/story.lua), and of the same day in the game (tests/game/day.lua). tools/check.js runs this too.
//
//   node tools/test-luas.js                       every Lua
//   node tools/test-luas.js lua51 lua55 luau      only these; then a missing one is a failure
//   node tools/test-luas.js "phone, adopted"      everything that is drawn, sounds and gets saved in this scene of the day
//
// On a PC only LuaJIT is expected, and the others are reported as not tested. GitHub tests all four, in two
// jobs (.github/workflows/checks.yml): a Linux minute costs half as much as a Windows one.
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { spawnSync } = require('child_process');
const { program: gameFiles } = require('./game.js');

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

const inFolder = (folder) => fs.readdirSync(path.join(root, folder)).sort().map((f) => [`${folder}/${f}`, path.join(root, folder, f)]);
const PARTS = [
  { name: 'core/', run: 'tests/core/run.lua', alike: 'the same lives', files: () => ['core', 'tests/core', 'tests/core/saves'].flatMap(inFolder) },
  {
    name: 'game/ and content/', run: 'tests/game/run.lua', alike: 'the same day', // without LÖVE's own part, love2d/
    files: () => [...gameFiles().filter(([name]) => /^(core|game|content|art)\//.test(name)), ...inFolder('tests/core'),
      ...inFolder('tests/game').filter(([name]) => /\/(run|day|lines|note|fits|content|platform)\.lua$/.test(name))],
  },
];

// One file with everything in it, since Luau's program can't read files: `files` as FUZZBURY_FILES, and then `code`.
function bundle(file, files, code) {
  const texts = [];
  for (const [name, from] of files) {
    if (!/\.(lua|txt)$/.test(name)) continue;
    const text = [...fs.readFileSync(from)]
      .map((b) => (b >= 32 && b < 127 && b !== 34 && b !== 92 ? String.fromCharCode(b) : '\\' + String(b).padStart(3, '0'))).join('');
    texts.push(`["${name}"] = "${text}",\n`);
  }
  fs.writeFileSync(file, `FUZZBURY_FILES = {\n${texts.join('')}}\n${code}`);
}
const pack = (file, part, scene) => bundle(file, part.files(), `FUZZBURY_SCENE = ${scene ? JSON.stringify(scene) : 'nil'}
local run = assert((loadstring or load)(FUZZBURY_FILES["${part.run}"], "@${part.run}"))
if run() > 0 then error("tests of ${part.name} failed", 0) end\n`);

// Runs one part in one Lua. Gives { problem } or { story }.
function test(part, lua, program, file) {
  const began = Date.now();
  const r = spawnSync(program, [...(lua.args || []), file], { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 2 * 60 * 1000, maxBuffer: 1 << 28 });
  const lines = ((r.stdout || '') + (r.stderr || '')).split(/\r?\n/).filter(Boolean);
  const story = lines.filter((l) => l.startsWith('story: ')).map((l) => l.slice(7));
  console.log(`${part.name} on ${lua.name}, ${((Date.now() - began) / 1000).toFixed(1)} s: ${lines.filter((l) => !l.startsWith('story: ')).join('\n')}`);
  // The exit code alone could come from a program that never got to the tests.
  const count = /^(\d+) passed, (\d+) failed on (.+)$/m.exec(lines.join('\n'));
  if (r.error) return { problem: r.error.message };
  if (!count || Number(count[1]) + Number(count[2]) === 0) return { problem: 'the tests did not run to the end' };
  if (count[2] !== '0') return { problem: `${count[2]} test(s) failed` };
  if (!count[3].startsWith(lua.says)) return { problem: `this is ${count[3]}` };
  if (r.status !== 0 || story.length === 0) return { problem: 'it stopped before the end' };
  return { story };
}

// Where two Luas begin to tell something else: the number of the line, or -1.
function parting(one, other) {
  const at = one.story.findIndex((line, i) => line !== other.story[i]);
  return at < 0 && one.story.length !== other.story.length ? one.story.length : at;
}

// Prints what happened. Gives the problems, and the names of the Luas that weren't tested.
function testLuas(only) {
  const problems = [];
  const missing = [];
  // What GitHub's first job found out, as the second one gets it.
  const handed = onGitHub && process.env.FUZZBURY_ELSEWHERE;
  const elsewhere = handed ? JSON.parse(zlib.inflateRawSync(Buffer.from(handed, 'base64'))) : { luas: [] };
  const packed = spawnSync(process.execPath, [path.join(root, 'tools', 'art.js'), 'pack'], { cwd: root, encoding: 'utf8' });
  if (packed.status !== 0) return { problems: ['the drawings can\'t be packed: ' + (packed.stderr || '').trim()], missing, stories: [] };

  const here = [];
  for (const lua of LUAS.filter((l) => !only || only.includes(l.key))) {
    if (elsewhere.luas.includes(lua.key)) continue;
    const program = lua.program();
    if (program && fs.existsSync(program)) here.push({ lua, program });
    else {
      console.log(`${lua.name}: NOT TESTED, it isn't here${program ? ': ' + program : ''}`);
      missing.push(lua.name);
      if (onGitHub || only) problems.push(`the tests did not pass on ${lua.name}: it isn't here, and no other job of GitHub's passed them`);
    }
  }

  const folder = path.join(root, 'local', 'temp', 'test-luas-' + process.pid);
  const file = path.join(folder, 'all.lua');
  fs.mkdirSync(folder, { recursive: true });
  const stories = [];
  try {
    PARTS.forEach((part, i) => {
      pack(file, part);
      const told = [];
      if (elsewhere.luas.length) {
        console.log(`${part.name} on ${elsewhere.luas.join(', ')}: passed in GitHub's other job`);
        told.push({ name: 'the Luas of GitHub\'s other job', story: elsewhere.stories[i] });
      }
      for (const { lua, program } of here) {
        const { problem, story } = test(part, lua, program, file);
        if (problem) problems.push(`${part.name} on ${lua.name}: ${problem}`);
        else told.push({ name: lua.name, story });
      }
      let alike = told.length > 1;
      for (const one of told.slice(1)) {
        const at = parting(told[0], one);
        if (at < 0) continue;
        alike = false;
        problems.push(`${part.alike} ends differently on ${told[0].name} and ${one.name}:\n      ${told[0].story[at] || '(no more)'}\n      ${one.story[at] || '(no more)'}`);
      }
      if (alike) console.log(`${part.alike}, line for line, on ${told.map((t) => t.name).join(', ')}`);
      stories.push(told.length ? told[0].story : []);
    });
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
  return { problems, missing, stories };
}

// Everything that goes into one line of the day, on every Lua that is here.
function showScene(scene) {
  const folder = path.join(root, 'local', 'temp', 'test-luas-' + process.pid), file = path.join(folder, 'all.lua');
  fs.mkdirSync(folder, { recursive: true });
  try {
    pack(file, PARTS[1], scene);
    for (const lua of LUAS) {
      const program = lua.program();
      if (!program || !fs.existsSync(program)) continue;
      const r = spawnSync(program, [...(lua.args || []), file], { cwd: root, encoding: 'utf8', windowsHide: true, maxBuffer: 1 << 28 });
      const lines = (r.stdout || '').split(/\r?\n/).filter((l) => l.startsWith('detail: ') || l.startsWith(`story: ${scene}: `));
      console.log(`---- ${lua.name}\n${lines.join('\n') || 'there is no such scene'}`);
    }
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
}

module.exports = { testLuas, bundle, LUAS };

if (require.main === module) {
  const only = process.argv.slice(2);
  if (only.length === 1 && only[0].includes(', ')) showScene(only[0]);
  else {
    const unknown = only.filter((key) => !LUAS.some((l) => l.key === key));
    if (unknown.length) throw new Error('no such Lua: ' + unknown.join(', '));
    const { problems, stories } = testLuas(only.length ? only : null);
    for (const p of problems) console.error('  - ' + p);
    if (!problems.length && only.length && process.env.GITHUB_OUTPUT) {
      // Packed, since it goes through a variable, and Windows cuts those off after 32,767 letters.
      const text = zlib.deflateRawSync(JSON.stringify({ luas: only, stories }), { level: 9 }).toString('base64');
      if (text.length > 30000) throw new Error('too much to hand on to the other job: ' + text.length);
      fs.appendFileSync(process.env.GITHUB_OUTPUT, `tested=${text}\n`);
    }
    process.exitCode = problems.length ? 1 : 0;
  }
}
