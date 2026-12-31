// Gathers everything that the player for the boards carries, into one file that becomes part of the program:
//
//   node pocket/files.js          build/pocket/files.bin: the game, compiled, its drawings and its sounds
//   node pocket/files.js tests    build/pocket/files-tests.bin: that, and what pocket/tests.lua needs
//
// It needs `node tools/art.js pack` before, and FUZZBURY_LUA55, a Lua 5.5 with 32 bits (tools/get-luas.sh).
//
// The form, read by main/files.c: "FZF1", how many, then for each file, sorted by name, where its name is, where it
// begins and how long it is. All numbers have 32 bits, the lowest byte first. Then come the names, each with a zero behind
// it, and the files. Each begins at a multiple of 4, as compiled Lua has to when it is read where it lies.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { root, build, filesIn, program } = require('../tools/game.js');
const { makeSounds } = require('../tools/sounds.js');

const OUT = path.join(build, 'pocket');
const text = (file) => Buffer.from(fs.readFileSync(file, 'utf8').replace(/\r\n/g, '\n'));

// Compiles files, given as { name: text }, on Lua 5.5 with 32 bits: it makes the very code that a board's own Lua would make.
function compile(files) {
  const lua = process.env.FUZZBURY_LUA55, folder = path.join(OUT, 'compile'), names = Object.keys(files);
  if (!lua || !fs.existsSync(lua)) throw new Error('FUZZBURY_LUA55 has to name a Lua 5.5 with 32 bits: tools/get-luas.sh');
  fs.rmSync(folder, { recursive: true, force: true });
  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(path.join(folder, 'names.txt'), names.join('\n') + '\n');
  names.forEach((name, i) => fs.writeFileSync(path.join(folder, `${i + 1}.lua`), files[name]));
  const r = spawnSync(lua, [path.join(__dirname, 'compile.lua'), folder], { encoding: 'utf8' });
  if (r.status !== 0) throw new Error('compile.lua: ' + (r.stderr || r.error));
  const made = Object.fromEntries(names.map((name, i) => [name, fs.readFileSync(path.join(folder, `${i + 1}.code`))]));
  fs.rmSync(folder, { recursive: true });
  return made;
}

// All of them, as { name: bytes }.
function gather(tests) {
  const lua = {}, files = {};
  for (const [name, from] of program()) if (/^(core|game|content|art)\/.*\.lua$/.test(name)) lua[name] = text(from);
  const drawings = path.join(build, 'pack', 'pocket');
  for (const f of filesIn(drawings)) files['art/' + f] = fs.readFileSync(path.join(drawings, f));
  for (const [name, wav] of makeSounds()) files[`sounds/${name}.wav`] = wav;
  if (tests) {
    for (const f of ['day', 'lines', 'note', 'platform']) lua[`tests/game/${f}.lua`] = text(path.join(root, 'tests', 'game', f + '.lua'));
    lua['pocket/tests.lua'] = text(path.join(__dirname, 'tests.lua'));
    // The tests of core/ load every file themselves, as text.
    for (const folder of ['core', 'tests/core']) {
      for (const f of filesIn(path.join(root, folder))) if (/^(saves\/)?[^/]+\.(lua|txt)$/.test(f)) files[`text/${folder}/${f}`] = text(path.join(root, folder, f));
    }
  }
  return { ...files, ...compile(lua) };
}

function join(files) {
  const names = Object.keys(files).sort((a, b) => Buffer.compare(Buffer.from(a), Buffer.from(b)));
  const padded = (bytes) => Buffer.concat([bytes, Buffer.alloc(-bytes.length & 3)]);
  const list = Buffer.alloc(8 + names.length * 12), texts = padded(Buffer.from(names.map((n) => n + '\0').join('')));
  list.write('FZF1', 'latin1');
  list.writeUInt32LE(names.length, 4);
  const parts = [list, texts];
  let name = list.length, at = list.length + texts.length;
  names.forEach((n, i) => {
    [name, at, files[n].length].forEach((value, k) => list.writeUInt32LE(value, 8 + i * 12 + k * 4));
    parts.push(padded(files[n]));
    name += Buffer.byteLength(n) + 1;
    at += parts[parts.length - 1].length;
  });
  return Buffer.concat(parts);
}

const tests = process.argv[2] === 'tests';
const files = gather(tests), all = join(files), sizes = {};
for (const [name, bytes] of Object.entries(files)) {
  const kind = /^art\/.*\.bin$/.test(name) ? 'drawings' : name.startsWith('sounds/') ? 'sounds' : /^(tests|text|pocket)\//.test(name) ? 'tests' : 'compiled Lua';
  sizes[kind] = (sizes[kind] || 0) + bytes.length;
}
fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, tests ? 'files-tests.bin' : 'files.bin'), all);
console.log(`${Object.keys(files).length} files, ${(all.length / 1024).toFixed(0)} KB: ${Object.entries(sizes).map(([kind, n]) => `${kind} ${(n / 1024).toFixed(0)}`).join(', ')}`);
