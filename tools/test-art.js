// Builds every drawing in art/, packs it, and reads the pack back: each look of each pet, thing and room has to be
// the one that tools/art.js draws. tools/check.js runs this too.
//
//   node tools/test-art.js
//
// The boards' form is read right here, by the places that art/README.md names and not by the packer's own code.
// LÖVE's form is read in LÖVE (tests/art/love/). It is found as in tools/test-luas.js.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const root = path.dirname(__dirname);
const GROUND = 5; // the colour under every look, so that shadows show; the same as in tests/art/love/main.lua

function loveProgram() {
  if (process.env.FUZZBURY_LOVE) return process.env.FUZZBURY_LOVE;
  const r = spawnSync('git', ['worktree', 'list', '--porcelain'], { cwd: root, encoding: 'utf8' });
  const first = /^worktree (.+)$/m.exec(r.stdout || ''); // a task's folder has no local/tools/ of its own
  return path.join(first ? first[1].trim() : root, 'local', 'tools', 'love-11.5', 'love-11.5-win64', 'lovec.exe');
}

const add = (sum, px) => { for (const v of px) sum = (sum * 31 + v) % 2147483647; return sum; };

// What is looked at: every tick of the breath, and every tick of every moment at two times of the breath.
function* looks(breathLength, moments) {
  for (let t = 0; t < breathLength; t++) yield { tick: t };
  for (const m of moments) for (let s = 0; s < m.length; s++) { yield { tick: s, moment: m, since: s }; yield { tick: s + Math.floor(breathLength / 2), moment: m, since: s }; }
  yield { tick: 0, flip: true };
}

// The facts beside the frames: moments with their weights, a thing's place, a room's floor and middle.
const facts = (kind, moments, place) => moments.map((m) => `, ${m.name} ${m.weight}`).join('') + (kind === 'things' ? ', ' + place : '');

// ---- How it should be: drawn by tools/art.js, in the coat itself ----

function expected(art, all) {
  const said = [];
  for (const kind of ['species', 'things', 'signs']) for (const it of all[kind]) {
    const d = art.drawing(`${kind}/${it.name}.txt`);
    for (const name of Object.keys(d.ages).sort()) for (const coat of Object.keys(d.coats).length ? Object.keys(d.coats) : ['usual']) {
      const age = d.ages[name], ground = art.drawGround(age);
      let sum = 7, n = 0;
      for (const l of looks(age.breath.length, age.moments)) {
        const to = art.layer(ground.w, ground.h);
        to.px.fill(GROUND);
        art.blend(to, ground, 0, 0, l.flip, true);
        art.blend(to, art.drawAge(d, name, coat, art.pose(age, l.tick, l.moment && { at: l.tick - l.since, move: l.moment })), 0, 0, l.flip, true);
        sum = add(sum, to.px); n++;
      }
      said.push(`${kind}/${it.name} ${name} ${coat}: ${n} looks ${sum}${facts(kind, age.moments, d.place)}`);
    }
  }
  for (const it of all.rooms) {
    const d = art.steps(`rooms/${it.name}.txt`);
    const empty = art.emptyRoom(d, Object.keys(d.coats)[0]);
    said.push(`rooms/${it.name}: ${add(7, empty.px)} empty, ${add(7, art.picture(`rooms/${it.name}.txt`, { tick: 0, length: 1, still: true }).px)} furnished, floor ${d.floor}, middle ${d.middle.join(' ')}`);
  }
  return said;
}

// ---- The boards' form, read like the program in C does ----

function pocket(files, PAD) {
  const text = (b, at) => { let e = at; while (b[e] && e < at + 16) e++; return b.toString('latin1', at, e); };
  const colours = files.get('pocket/colours.bin');
  if (colours.toString('latin1', 0, 4) !== 'FZC1') throw new Error('colours.bin has another mark');
  const darker = (c) => colours[8 + c * 6 + 4], lighter = (c) => colours[8 + c * 6 + 5];

  function open(name) {
    const b = files.get(`pocket/${name}.bin`), u8 = (at) => b.readUInt8(at), u16 = (at) => b.readUInt16LE(at), u32 = (at) => b.readUInt32LE(at);
    if (b.toString('latin1', 0, 4) !== 'FZA1') throw new Error(`${name}.bin has another mark`);
    const d = { bits: u8(4), place: ['floor', 'wall', 'flat'][u8(22)], floor: u16(24), middle: [26, 28, 30, 32].map(u16), coats: [], ages: {}, things: [] };
    for (let i = 0; i < u8(6); i++) { const at = u32(8) + i * 20, list = u32(at + 16); d.coats.push({ name: text(b, at), colours: b.subarray(list, list + u8(5)) }); }
    for (let i = 0; i < u16(20); i++) { const at = u32(16) + i * 24; d.things.push({ name: text(b, at), x: b.readInt16LE(at + 16), y: b.readInt16LE(at + 18), coat: u8(at + 20), flip: u8(at + 21) === 1 }); }
    for (let i = 0; i < u8(7); i++) {
      const at = u32(12) + i * 48, breaths = u16(at + 26), age = { w: u16(at + 16), h: u16(at + 18), shadow: u16(at + 22), length: u16(at + 24), breath: [], moments: [] };
      for (let k = 0; k < breaths; k++) age.breath.push([u16(u32(at + 36) + k * 4), u16(u32(at + 36) + k * 4 + 2)]);
      for (let k = 0; k < u16(at + 28); k++) {
        const m = u32(at + 40) + k * 28, steps = [];
        for (let s = 0; s < u16(m + 20); s++) { const p = u32(m + 24) + s * 2 * (1 + breaths); steps.push(Array.from({ length: 1 + breaths }, (_, j) => u16(p + j * 2))); }
        age.moments.push({ name: text(b, m), weight: u16(m + 16), length: u16(m + 18), steps });
      }
      age.frame = (n) => { const f = u32(at + 32) + n * 12; return { x: b.readInt16LE(f), y: b.readInt16LE(f + 2), w: u16(f + 4), h: u16(f + 6), row: (y) => u32(at + 44) + u16(u32(f + 8) + y * 2) }; };
      if (u16(at + 20) < 1) throw new Error(`${name}.bin has an age without frames`);
      d.ages[text(b, at)] = age;
    }
    d.paint = (to, age, n, coat, x, y, flip) => {
      const f = age.frame(n), mask = (1 << d.bits) - 1;
      for (let r = 0; r < f.h; r++) for (let at = f.row(r), a = 0; a < f.w; at++) for (let run = (b[at] >> d.bits) + 1; run; run--, a++) {
        const v = b[at] & mask, Y = y + f.y + r, X = flip ? x - f.x - a - 1 : x + f.x + a;
        if (!v || X < 0 || Y < 0 || X >= to.w || Y >= to.h) continue;
        const c = coat.colours[v], i = Y * to.w + X;
        to.px[i] = c === 1 ? darker(to.px[i]) : c === 2 ? lighter(to.px[i]) : c;
      }
    };
    d.stand = (to, age, n, coat, x, y, flip) => { if (age.shadow !== 65535) d.paint(to, age, age.shadow, coat, x, y, flip); d.paint(to, age, n, coat, x, y, flip); };
    return d;
  }
  const stretch = (steps, tick) => steps.findIndex((s) => (tick -= s[0]) < 0);
  const canvas = (w, h) => ({ w, h, px: new Uint8Array(w * h).fill(GROUND) });

  const said = [];
  for (const kind of ['species', 'things', 'signs']) for (const file of [...files.keys()].filter((f) => f.startsWith(`pocket/${kind}/`))) {
    const name = file.slice(7, -4), d = open(name);
    for (const ageName of Object.keys(d.ages).sort()) for (const coat of d.coats) {
      const age = d.ages[ageName];
      let sum = 7, n = 0;
      for (const l of looks(age.length, age.moments)) {
        const breath = stretch(age.breath, l.tick % age.length), to = canvas(age.w + PAD * 2, age.h + PAD * 2);
        const frame = l.moment ? l.moment.steps[stretch(l.moment.steps, l.since)][1 + breath] : age.breath[breath][1];
        d.stand(to, age, frame, coat, PAD + age.w / 2, PAD + age.h, l.flip);
        sum = add(sum, to.px); n++;
      }
      said.push(`${name} ${ageName} ${coat.name}: ${n} looks ${sum}${facts(kind, age.moments, d.place)}`);
    }
  }
  for (const file of [...files.keys()].filter((f) => f.startsWith('pocket/rooms/'))) {
    const name = file.slice(7, -4), d = open(name), age = d.ages.one, to = canvas(age.w, age.h);
    d.paint(to, age, 0, d.coats[0], 0, 0);
    const empty = add(7, to.px);
    for (const t of d.things) { const thing = open('things/' + t.name); thing.stand(to, thing.ages.one, thing.ages.one.breath[0][1], thing.coats[t.coat], t.x, t.y, t.flip); }
    said.push(`${name}: ${empty} empty, ${add(7, to.px)} furnished, floor ${d.floor}, middle ${d.middle.join(' ')}`);
  }
  return said;
}

// The boards' letters and colour names, against art/font.txt and art/palette.txt.
function pocketRest(files, art) {
  const wrong = [], glyphs = art.glyphs(), b = files.get('pocket/letters.bin'), c = files.get('pocket/colours.bin');
  const count = b.readUInt16LE(8), high = b[4];
  if (b.toString('latin1', 0, 4) !== 'FZL1' || count !== Object.keys(glyphs).length + 1) wrong.push('letters.bin has another mark or number of letters');
  for (let i = 0; i < count; i++) {
    const at = 12 + i * 12, ch = String.fromCodePoint(b.readUInt32LE(at)), w = b.readUInt16LE(at + 4), rows = b.readUInt32LE(at + 8), wide = Math.ceil(w / 8);
    for (let y = 0; y < high; y++) for (let x = 0; x < w; x++) {
      const on = (b[rows + y * wide + (x >> 3)] & (128 >> (x & 7))) !== 0, drawn = ch !== ' ' && ((glyphs[ch][y] || '')[x] || '.') !== '.';
      if (on !== drawn && !wrong.includes(`the letter "${ch}"`)) wrong.push(`the letter "${ch}"`);
    }
  }
  const colours = c.readUInt16LE(4);
  art.families.forEach((name, i) => {
    const at = 8 + colours * 6 + i * 16, line = 8 + (3 + i * 4) * 6;
    if (c.toString('latin1', at, at + 16).replace(/\0+$/, '') !== name || c.subarray(line, line + 3).join() !== art.rgb[art.color(i, art.LINE)].join()) wrong.push(`the colour "${name}"`);
  });
  if (c[7] !== art.families.length) wrong.push('the number of families');
  return wrong;
}

// ---- All together ----

// Prints what happened. Gives the problems, whether LÖVE was missing, and what was packed.
function testArt() {
  let art, packer, made;
  try {
    art = require('./art.js');
    packer = require('./art-pack.js');
    made = packer.pack();
  } catch (e) { return { problems: ['art: ' + e.message], missing: false }; }
  if (made.problems.length) return { problems: made.problems.map((p) => 'art: ' + p), missing: false };

  const problems = [], right = expected(art, made.all);
  const compare = (form, said) => {
    const wrong = [...right.filter((l) => !said.includes(l)), ...said.filter((l) => !right.includes(l))];
    if (wrong.length) problems.push(`art: ${form} shows something else than the drawings: ${wrong.slice(0, 4).join('; ')}`);
  };
  try {
    compare('the pack for the boards', pocket(made.files, art.PAD));
    for (const w of pocketRest(made.files, art)) problems.push(`art: the pack for the boards has something else for ${w}`);
  } catch (e) { problems.push('art: the pack for the boards: ' + e.message); }

  packer.write(made);
  const program = loveProgram(), missing = !fs.existsSync(program);
  if (missing) {
    console.log('art: the pack for LÖVE was NOT TESTED, LÖVE 11.5 is not at ' + program);
    if (process.env.GITHUB_ACTIONS === 'true') problems.push('art: the pack for LÖVE was not tested');
  } else {
    const r = spawnSync(program, [path.join(root, 'tests', 'art', 'love'), path.join(root, 'build', 'pack', 'love')], { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 2 * 60 * 1000 });
    const said = (r.stdout || '').split(/\r?\n/).filter(Boolean);
    if (r.error || r.status !== 0 || said.pop() !== 'read to the end') problems.push(`art: LÖVE could not read the pack: ${r.error ? r.error.message : ((r.stdout || '') + (r.stderr || '')).trim().slice(-600)}`);
    else compare('the pack for LÖVE', said);
  }
  if (!problems.length) console.log(`art: ${right.length} lists of looks are the same in the drawings, on the boards${missing ? '' : ' and in LÖVE'}`);
  return { problems, missing, made };
}

module.exports = { testArt };

if (require.main === module) {
  const { problems } = testArt();
  for (const p of problems) console.error('  - ' + p);
  process.exitCode = problems.length ? 1 : 0;
}
