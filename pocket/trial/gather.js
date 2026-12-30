// Gathers what the trial runs: the files of core/, content/ and game/ that never call LÖVE, what the drawings
// say about themselves (build/pack/love/*.lua), and the trial's own files.
//
//   node pocket/trial/gather.js        writes build/trial/files.bin, which goes into the program for the board
//   node pocket/trial/gather.js compile   that, and the same files compiled: code.bin and lines.bin (needs FUZZBURY_LUA55)
//   node pocket/trial/gather.js pc     runs the trial on the Luas that are here: LuaJIT, FUZZBURY_LUA51, _LUA55, _LUAU
//                                      with "repaired" only the repaired files, with "verbose" every call in a file
//
// A file that repairs.js names is in there twice: as it is, under plain/, and repaired. Nothing in game/ is changed.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const root = path.resolve(__dirname, '..', '..');
const OUT = path.join(root, 'build', 'trial');
const WITH_LOVE = ['conf', 'main', 'paint', 'parts', 'sound', 'synth'].map((n) => `game/${n}.lua`);
const REPAIRS = require('./repairs.js');

function under(folder) {
  return fs.readdirSync(path.join(root, folder), { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1))
    .flatMap((f) => (f.isDirectory() ? under(`${folder}/${f.name}`) : [`${folder}/${f.name}`])).filter((f) => f.endsWith('.lua'));
}

// The width of each letter, from the boards' own pack; its form: art/README.md.
function letters() {
  const bytes = fs.readFileSync(path.join(root, 'build/pack/pocket/letters.bin')), widths = [];
  if (bytes.toString('latin1', 0, 4) !== 'FZL1') throw new Error('letters.bin has another form');
  for (let i = 0, at = 12; i < bytes.readUInt16LE(8); i++, at += 12) widths.push(`[${bytes.readUInt32LE(at)}] = ${bytes.readUInt16LE(at + 4)}`);
  return `return { gap = ${bytes[6]}, ${widths.join(', ')} }\n`;
}

function gather() {
  const files = {};
  const add = (name, from) => { files[name] = fs.readFileSync(path.join(root, from || name), 'utf8').replace(/\r\n/g, '\n'); };
  for (const folder of ['core', 'content', 'game']) for (const f of under(folder)) if (!WITH_LOVE.includes(f)) add(f);
  for (const f of under('build/pack/love')) add(f.replace('build/pack/love', 'art'), f);
  add('pocket/trial/play.lua');
  add('pocket/trial/paint.lua');
  files['letters.lua'] = letters();
  for (const [name, changes] of Object.entries(REPAIRS)) {
    files['plain/' + name] = files[name];
    for (const [from, to] of changes) {
      if (files[name].split(from).length !== 2) throw new Error(`${name} doesn't have this exactly once: ${from}`);
      files[name] = files[name].replace(from, () => to);
    }
  }
  return files;
}

// "<path> <where> <bytes>" for each file, a zero, then what is in them. Each begins at a multiple of four, as compiled
// code has to when it is read where it lies.
function blob(files) {
  const padded = (bytes) => Buffer.concat([bytes, Buffer.alloc(4 - bytes.length % 4)]); // with one zero at least
  let at = 0;
  const parts = Object.entries(files).map(([name, content]) => {
    const bytes = Buffer.from(content), line = `${name} ${at} ${bytes.length}\n`, part = padded(bytes);
    at += part.length;
    return { line, part };
  });
  return Buffer.concat([padded(Buffer.from(parts.map((p) => p.line).join(''))), ...parts.map((p) => p.part)]);
}

// The same files, compiled by Lua 5.5 with 32 bits (compile.lua): code.bin without line numbers, lines.bin with them.
function compile(files) {
  const folder = path.join(OUT, 'compile'), names = Object.keys(files);
  fs.mkdirSync(folder, { recursive: true });
  fs.writeFileSync(path.join(folder, 'names.txt'), names.join('\n') + '\n');
  names.forEach((name, i) => fs.writeFileSync(path.join(folder, `${i + 1}.lua`), files[name]));
  const r = spawnSync(process.env.FUZZBURY_LUA55, [path.join(__dirname, 'compile.lua'), folder], { encoding: 'utf8' });
  if (r.status !== 0) throw new Error('compile.lua: ' + (r.stderr || r.error));
  for (const ending of ['code', 'lines']) {
    const made = Object.fromEntries(names.map((name, i) => [name, fs.readFileSync(path.join(folder, `${i + 1}.${ending}`))]));
    fs.writeFileSync(path.join(OUT, ending + '.bin'), blob(made));
    sizes(made, ending === 'code' ? 'COMPILED without line numbers' : 'COMPILED with line numbers');
  }
}

function sizes(files, how) {
  const parts = { 'core/': /^core/, 'content/': /^content/, 'game/ without LÖVE': /^game/, "the drawings' tables": /^art/, "the trial's paint.lua": /paint/ };
  const all = Object.entries(parts).map(([what, test]) => [what, Object.entries(files).reduce((n, [name, content]) => n + (test.test(name) ? Buffer.byteLength(content) : 0), 0)]);
  console.log(`${how}: ${all.map(([what, n]) => `${what} ${n}`).join(', ')}, together ${all.reduce((n, [, m]) => n + m, 0)} bytes`);
}

function onPc(files, options) {
  const listed = spawnSync('git', ['worktree', 'list', '--porcelain'], { cwd: root, encoding: 'utf8' }).stdout || '';
  const first = /^worktree (.+)$/m.exec(listed); // the main folder has LÖVE, a task's folder doesn't
  const love = process.env.FUZZBURY_LOVE || path.join(first ? first[1].trim() : root, 'local', 'tools', 'love-11.5', 'love-11.5-win64', 'lovec.exe');
  const luas = [
    { key: 'luajit', program: love, args: [path.join(root, 'tests', 'core', 'love')] },
    { key: 'lua51', program: process.env.FUZZBURY_LUA51 },
    { key: 'lua55', program: process.env.FUZZBURY_LUA55 },
    { key: 'luau', program: process.env.FUZZBURY_LUAU },
  ];
  const verbose = options.includes('verbose');
  const quoted = (text) => `"${[...Buffer.from(text)].map((b) => (b >= 32 && b < 127 && b !== 34 && b !== 92 ? String.fromCharCode(b) : '\\' + String(b).padStart(3, '0'))).join('')}"`;
  const list = Object.entries(files).map(([name, text]) => `["${name}"] = ${quoted(text)},\n`).join('');
  for (const lua of luas) {
    if (!lua.program || !fs.existsSync(lua.program)) {
      console.log(`${lua.key}: not here`);
      continue;
    }
    for (const repaired of options.includes('repaired') ? [true] : [false, true]) {
      const file = path.join(OUT, 'all.lua');
      const name = `${lua.key}-${repaired ? 'repaired' : 'plain'}${verbose ? '-verbose' : ''}`;
      fs.writeFileSync(file, `FUZZBURY_REPAIRED, FUZZBURY_VERBOSE = ${repaired}, ${verbose}\nFUZZBURY_FILES = {\n${list}}\n`
        + fs.readFileSync(path.join(__dirname, 'pc.lua'), 'utf8'));
      const r = spawnSync(lua.program, [...(lua.args || []), file], { encoding: 'utf8', windowsHide: true, timeout: 5 * 60 * 1000, maxBuffer: 1 << 29 });
      const said = ((r.stdout || '') + (r.stderr || '') + (r.error ? r.error.message : '')).replace(/\r/g, '');
      fs.writeFileSync(path.join(OUT, name + '.txt'), said);
      console.log(`===== ${name}: exit ${r.status}\n${verbose ? '(in the file)' : said}`);
    }
  }
}

const files = gather();
fs.mkdirSync(OUT, { recursive: true });
fs.writeFileSync(path.join(OUT, 'files.bin'), blob(files));
sizes(files, 'TEXT');
if (process.argv[2] === 'compile') compile(files);
if (process.argv[2] === 'pc') onPc(files, process.argv.slice(3));
