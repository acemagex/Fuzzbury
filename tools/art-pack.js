// Packs the drawings in art/ into what the game loads: build/pack/love/ for LÖVE, build/pack/pocket/ for the boards.
// Both hold the same frames and the same numbers. Their form is described in art/README.md; a reader depends on
// that form and on nothing else, so a change to it is a change to every reader.
//
//   node tools/art.js pack
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const art = require('./art.js');
const { PAD, SHADE, LIT, FIRST, BASE, DARK, LIGHT, OWN } = art;

const FORM = 1; // goes up when a reader has to change
const TICKS = 10; // a second
const NAME_MAX = 15; // and a zero behind it, on the boards
const FOLDERS = ['species', 'things', 'signs', 'rooms']; // of art/, with one file for each drawing
const SHEET = 512; // a picture's width, unless one frame is wider
const OUT = path.join(art.root, 'build', 'pack');

const list = (folder) => fs.readdirSync(path.join(art.ART, folder)).filter((f) => f.endsWith('.txt')).sort().map((f) => f.slice(0, -4));
const stop = (file, what) => { throw new Error(`${file}: ${what}`); };

// ---- One drawing as numbers: { name, place, coats, ages: [{ name, w, h, shadow, breath, moments, frames }] } ----
// A pixel is a number of the drawing's own, and each coat says which colour of the palette that is.

// Cuts a layer down to what is painted. x and y: its corner, seen from where the drawing stands.
function cut(img, standX, standY) {
  let l = img.w, t = img.h, r = -1, b = -1;
  for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) if (img.px[y * img.w + x]) { l = Math.min(l, x); r = Math.max(r, x); t = Math.min(t, y); b = Math.max(b, y); }
  if (r < 0) { l = r = standX; t = b = standY; } // nothing at all: one empty pixel
  const w = r - l + 1, h = b - t + 1, px = new Uint8Array(w * h);
  for (let y = 0; y < h; y++) px.set(img.px.subarray((t + y) * img.w + l, (t + y) * img.w + l + w), y * w);
  return { x: l - standX, y: t - standY, w, h, px };
}

// A movement as stretches of time in which nothing changes: [{ ticks, does }]
function stretches(move, file) {
  if (!(move.length >= 1)) stop(file, `"${move.name || 'breath'}" needs its length in ticks`);
  for (const f of move.frames) if (!(f.from >= 0 && f.to >= f.from && f.to < move.length)) art.fail(f.line, `ticks ${f.from}-${f.to} are outside of a movement of ${move.length}`);
  const out = [];
  for (let t = 0; t < move.length; t++) {
    const does = art.active(move, t), last = out[out.length - 1];
    if (last && last.does.length === does.length && last.does.every((f, i) => f === does[i])) last.ticks++;
    else out.push({ ticks: 1, does });
  }
  return out;
}

// A misspelt part would only show as something missing.
function checkMoves(age) {
  for (const f of [age.breath, ...age.moments].flatMap((m) => m.frames)) {
    const p = art.arrange(age, [f]);
    for (const [name, variant] of Object.entries(p.variant)) if (!age.parts.some((q) => q.name === name && q.variant === variant)) art.fail(f.line, `no part called "${name}/${variant}"`);
    for (const word of f.does.filter((w, i) => !/^-?[\d.]+(,|$)/.test(w) && !w.includes('=') && w !== 'squash')) {
      for (const name of age.groups[word] || [word]) if (!age.parts.some((q) => q.name === name)) art.fail(f.line, `no part or group called "${name}"`);
    }
    if (p.squash.some((row) => !(row >= 0 && row < age.h))) art.fail(f.line, 'squash needs a row of the drawing');
  }
}

// Every colour name has to be known, also in the coats that no picture shows.
function checkColours(d) {
  for (const line of d.lines) if (line.words[0] === 'coat') for (const word of Object.values(art.split(line.words.slice(2)).opt)) {
    if (!art.families.includes(word)) art.fail(line, `no colour called "${word}" in the palette`);
  }
  const coats = Object.values(d.coats);
  for (const line of d.lines) if (line.words[0] === 'letters') for (const w of line.words.slice(1)) for (const coat of coats.length ? coats : [null]) art.paint(w.slice(2), coat, line);
}

function ageOf(d, name) {
  const age = d.ages[name], frames = [], known = new Map();
  if (!(age.w > 0 && age.h > 0) || age.w % 2) art.fail(age.line, 'a drawing needs a size, and an even width, so that its middle lies between two pixels');
  checkMoves(age);
  const add = (img) => {
    const f = cut(img, PAD + age.w / 2, PAD + age.h), key = [f.x, f.y, f.w, f.h, Buffer.from(f.px).toString('latin1')].join();
    if (!known.has(key)) { known.set(key, frames.length); frames.push(f); }
    return known.get(key);
  };
  const show = (does) => add(art.drawAge(d, name, OWN, art.arrange(age, does)));
  const breath = stretches(age.breath, d.file).map((b) => ({ ticks: b.ticks, does: b.does, frames: [show(b.does)] }));
  const moments = age.moments.map((m) => ({
    name: m.name, weight: m.weight, length: m.length,
    // One frame for each step of the breath, which goes on meanwhile.
    steps: stretches(m, d.file).map((s) => ({ ticks: s.ticks, frames: breath.map((b) => show([...b.does, ...s.does])) })),
  }));
  const shadow = age.ground.length ? add(art.drawGround(age)) : -1;
  return { name, w: age.w, h: age.h, shadow, length: age.breath.length, breath, moments, frames };
}

// Gives every colour that is used a small number, the same in all ages, and each coat the list of what they are.
function number(d, ages) {
  const used = [...new Set(ages.flatMap((a) => a.frames.flatMap((f) => [...f.px])))].sort((a, b) => a - b).filter(Boolean);
  const own = Object.keys(art.ownNames(d)), small = new Uint8Array(256);
  used.forEach((c, i) => { small[c] = i + 1; });
  for (const a of ages) for (const f of a.frames) f.px = f.px.map((c) => small[c]);
  const wear = (coat) => used.map((c) => {
    if (c < FIRST || art.familyOf(c) < art.families.length) return c;
    const name = own[art.familyOf(c) - art.families.length];
    return art.color(art.paint(name, coat, d.lines[0]).family, art.toneOf(c));
  });
  const coats = Object.entries(d.coats).map(([name, coat]) => ({ name, colours: wear(coat) }));
  return coats.length ? coats : [{ name: 'usual', colours: used }];
}

function drawn(file, name) {
  const d = art.drawing(file);
  checkColours(d);
  const ages = Object.keys(d.ages).map((a) => ageOf(d, a));
  if (!ages.length) stop(file, 'nothing is drawn in it');
  return { name, place: d.place, ages, coats: number(d, ages) };
}

function room(name) {
  const file = `rooms/${name}.txt`, d = art.steps(file);
  checkColours(d);
  if (!d.middle || !d.floor) stop(file, 'a room needs "floor" and "middle"');
  const img = art.emptyRoom(d, OWN);
  if (img.px.some((c) => !c)) stop(file, 'the empty room has holes');
  // A room is placed by its upper left corner.
  const ages = [{ name: 'one', w: d.w, h: d.h, shadow: -1, length: 1, breath: [{ ticks: 1, frames: [0] }], moments: [], frames: [cut(img, 0, 0)] }];
  const things = d.steps.filter((s) => s.line && s.line.words[0] === 'put').map(({ line }) => {
    const { plain, opt } = art.split(line.words.slice(1)), [x, y] = art.pair(plain[1], line);
    const thing = plain[0].replace(/^things\//, ''), coats = Object.keys(art.drawing(`things/${thing}.txt`).coats);
    if (opt.coat && !coats.includes(opt.coat)) art.fail(line, `"${thing}" has no coat called "${opt.coat}"`);
    return { name: thing, x, y, coat: opt.coat ? coats.indexOf(opt.coat) : 0, coatName: opt.coat || coats[0] || 'usual', flip: plain.includes('flip') };
  });
  return { name, place: 'flat', floor: d.floor, middle: d.middle, things, ages, coats: number(d, ages) };
}

// The palette from number 1 on: red, green, blue, how solid, and its number one tone darker and lighter.
// Shade and lit are see-through colours, for where nobody can look up what lies beneath: the mix that comes
// closest to a change of tone, over all colours.
function colours() {
  const mix = (steps) => {
    const pairs = [0, 1, 2].map((k) => art.families.flatMap((_, f) => steps.map(([a, b]) => [art.rgb[art.color(f, a)][k], art.rgb[art.color(f, b)][k]])));
    let best = null;
    for (let solid = 0.05; solid < 0.95; solid += 0.01) {
      const mixed = pairs.map((p) => Math.max(0, Math.min(255, Math.round(p.reduce((n, [a, b]) => n + (b - a * (1 - solid)) / solid, 0) / p.length))));
      const off = pairs.reduce((n, p, k) => n + p.reduce((m, [a, b]) => m + (a * (1 - solid) + mixed[k] * solid - b) ** 2, 0), 0);
      if (!best || off < best.off) best = { off, colour: [...mixed, Math.round(solid * 255)] };
    }
    return best.colour;
  };
  return art.rgb.slice(1).map((c, i) => {
    const n = i + 1;
    const seen = n === SHADE ? mix([[BASE, DARK], [LIGHT, BASE]]) : n === LIT ? mix([[DARK, BASE], [BASE, LIGHT]]) : [...c, 255];
    return [...seen, art.toned(n, -1), art.toned(n, 1)];
  });
}

function letters() {
  const all = art.glyphs(), { gap, base } = art.glyphs.measure;
  if (!all['□']) stop('font.txt', 'the box "□" is missing, which stands for every letter that isn\'t drawn');
  const chars = [' ', ...Object.keys(all).sort((a, b) => a.codePointAt(0) - b.codePointAt(0))];
  const height = Math.max(...Object.values(all).map((g) => g.length));
  return {
    gap, base, height,
    list: chars.map((ch) => ({ ch, w: art.letterWidth(ch), on: (x, y) => ch !== ' ' && ((all[ch][y] || '')[x] || '.') !== '.' })),
  };
}

// ---- Everything in art/, and what is wrong with it ----

function collect() {
  const problems = [], names = {};
  const all = (folder, make) => list(folder).map((name) => {
    try {
      if (!/^[a-z][a-z0-9-]*$/.test(name)) stop(`${folder}/${name}.txt`, 'a name has small letters, digits and hyphens');
      const it = make(`${folder}/${name}.txt`, name);
      for (const n of [it.name, ...art.families, ...it.coats.map((c) => c.name), ...it.ages.flatMap((a) => [a.name, ...a.moments.map((m) => m.name)])]) {
        if (n.length > NAME_MAX) stop(`${folder}/${name}.txt`, `"${n}" is longer than ${NAME_MAX} letters`);
      }
      return it;
    } catch (e) { problems.push(e.message); return null; }
  });
  names.species = all('species', drawn);
  for (const s of names.species) if (s) for (const age of ['baby', 'adult', 'elder']) if (!s.ages.some((a) => a.name === age)) problems.push(`species/${s.name}.txt: core/ needs the age "${age}"`);
  for (const s of names.species) if (s) for (const a of s.ages) if (!a.moments.some((m) => m.name === 'blink')) problems.push(`species/${s.name}.txt: the age "${a.name}" needs a "blink", with which the game shuts its eyes`);
  names.things = all('things', drawn);
  names.signs = all('signs', drawn);
  names.rooms = all('rooms', (_, name) => room(name));
  for (const name of list('pictures')) {
    try { art.picture(`pictures/${name}.txt`, { tick: 0, length: 1, still: true }); } catch (e) { problems.push(e.message); }
  }
  try { names.letters = letters(); } catch (e) { problems.push(e.message); }
  names.colours = colours();
  return { problems, ...names };
}

// ---- LÖVE: grey pictures, whose grey is the pixel's number, and tables in Lua ----

const KEY = /^[A-Za-z_][A-Za-z0-9_]*$/;
function lua(v, deep) {
  if (v === null || v === undefined) return 'nil';
  if (typeof v !== 'object') return JSON.stringify(v);
  const inside = Array.isArray(v) ? v.map((x) => lua(x, deep + 1)) : Object.entries(v).filter(([, x]) => x !== undefined)
    .map(([k, x]) => (k === 'list' ? x.map((y) => lua(y, deep + 1)).join(', ') : `${KEY.test(k) ? k : `[${JSON.stringify(k)}]`} = ${lua(x, deep + 1)}`)).filter(Boolean);
  const line = `{ ${inside.join(', ')} }`;
  if (!inside.length) return '{}';
  if (line.length < 110 && !line.includes('\n')) return line;
  // Long lists of plain numbers stay together, everything else gets a line of its own.
  if (Array.isArray(v) && v.every((x) => typeof x !== 'object')) return line;
  const pad = '  '.repeat(deep + 1);
  return `{\n${inside.map((x) => pad + x + ',\n').join('')}${'  '.repeat(deep)}}`;
}
const table = (v) => Buffer.from(`return ${lua(v, 0)}\n`);

// Puts frames beside each other with one empty pixel between them. Gives each its x and y in the picture.
function sheet(frames) {
  const most = Math.max(SHEET, ...frames.map((f) => f.w));
  let x = 0, y = 0, tall = 0, W = 0;
  const at = frames.map((f) => {
    if (x && x + f.w > most) { x = 0; y += tall + 1; tall = 0; }
    const place = [x, y];
    x += f.w + 1; tall = Math.max(tall, f.h); W = Math.max(W, x - 1);
    return place;
  });
  const H = y + tall, raw = Buffer.alloc((W + 1) * H);
  frames.forEach((f, i) => { for (let b = 0; b < f.h; b++) for (let a = 0; a < f.w; a++) raw[(at[i][1] + b) * (W + 1) + 1 + at[i][0] + a] = f.px[b * f.w + a]; });
  return { at, png: art.pngFile(W, H, 0, null, raw) };
}

function forLove(all, files) {
  const save = (folder, it) => {
    const ages = {};
    for (const a of it.ages) {
      const { at, png } = sheet(a.frames), picture = `${folder}/${it.name}${it.ages.length > 1 ? '-' + a.name : ''}.png`;
      files.set('love/' + picture, png);
      ages[a.name] = {
        picture, w: a.w, h: a.h, shadow: a.shadow < 0 ? undefined : a.shadow + 1,
        breath: { length: a.length, list: a.breath.map((b) => [b.ticks, b.frames[0] + 1]) },
        moments: a.moments.map((m) => ({ name: m.name, weight: m.weight, length: m.length, list: m.steps.map((s) => [s.ticks, ...s.frames.map((f) => f + 1)]) })),
        frames: a.frames.map((f, i) => [...at[i], f.w, f.h, -f.x, -f.y]),
      };
    }
    files.set(`love/${folder}/${it.name}.lua`, table({
      name: it.name, place: folder === 'things' ? it.place : undefined, floor: it.floor,
      middle: it.middle && Object.fromEntries(['x', 'y', 'w', 'h'].map((k, i) => [k, it.middle[i]])),
      coats: it.coats.map((c) => ({ name: c.name, list: c.colours })), ages,
      things: it.things && it.things.map((t) => ({ name: t.name, x: t.x, y: t.y, coat: t.coatName, flip: t.flip || undefined })),
    }));
  };
  for (const folder of FOLDERS) for (const it of all[folder]) save(folder, it);

  // The form of love.graphics.newImageFont: white letters, and a column of another colour before and after each.
  const L = all.letters, W = L.list.reduce((n, l) => n + l.w + 1, 1), raw = Buffer.alloc((W + 1) * L.height);
  const column = (x) => { for (let y = 0; y < L.height; y++) raw[y * (W + 1) + 1 + x] = 2; };
  let x = 0;
  column(0);
  for (const l of L.list) {
    for (let y = 0; y < L.height; y++) for (let a = 0; a < l.w; a++) if (l.on(a, y)) raw[y * (W + 1) + 2 + x + a] = 1;
    x += l.w + 1;
    column(x);
  }
  files.set('love/letters.png', art.pngFile(W, L.height, 3, [[0, 0, 0], [255, 255, 255], [255, 0, 255]], raw));
  files.set('love/pack.lua', table({
    form: FORM, ticks: TICKS,
    letters: { picture: 'letters.png', letters: L.list.map((l) => l.ch).join(''), wide: L.list.map((l) => l.w), gap: L.gap, height: L.height, base: L.base },
    species: all.species.map((s) => s.name), things: all.things.map((s) => s.name), signs: all.signs.map((s) => s.name), rooms: all.rooms.map((s) => s.name),
    families: Object.fromEntries(art.families.map((name, f) => [name, art.color(f, art.LINE)])),
    colours: all.colours,
  }));
}

// ---- Pocket boards: tables that can be read where they lie, without unpacking them first ----

// Bytes in order, each kind of number at a multiple of its size, and places that are filled in later.
function bytes() {
  let b = Buffer.alloc(4096), n = 0;
  const room = (k) => { while (n + k > b.length) b = Buffer.concat([b, Buffer.alloc(b.length)]); };
  const o = {
    at: () => n,
    align: (k) => { while (n % k) o.u8(0); return n; },
    u8: (v) => { check(v, 0, 255); room(1); b.writeUInt8(v, n); n += 1; },
    u16: (v) => { check(v, 0, 65535); room(2); b.writeUInt16LE(v, n); n += 2; },
    i16: (v) => { check(v, -32768, 32767); room(2); b.writeInt16LE(v, n); n += 2; },
    u32: (v) => { room(4); b.writeUInt32LE(v, n); n += 4; },
    later: () => { const place = n; o.u32(0); return () => { b.writeUInt32LE(n, place); }; },
    text: (s, k) => { room(k); b.write(s, n, 'latin1'); n += k; },
    done: () => Buffer.from(b.subarray(0, n)),
  };
  const check = (v, low, high) => { if (!Number.isInteger(v) || v < low || v > high) throw new Error(`${v} doesn't fit into the boards' form (${low} to ${high})`); };
  return o;
}

function forPocket(it) {
  const o = bytes(), values = it.coats[0].colours.length + 1, bits = Math.ceil(Math.log2(values)), most = 1 << (8 - bits);
  o.text('FZA' + FORM, 4);
  o.u8(bits); o.u8(values); o.u8(it.coats.length); o.u8(it.ages.length);
  const coatsAt = o.later(), agesAt = o.later(), thingsAt = o.later();
  o.u16((it.things || []).length); o.u8(art.PLACES.indexOf(it.place)); o.u8(0);
  o.u16(it.floor || 0); for (const n of it.middle || [0, 0, 0, 0]) o.u16(n);
  o.u16(0);

  coatsAt();
  const coats = it.coats.map((c) => { o.text(c.name, 16); return o.later(); });
  agesAt();
  const ages = it.ages.map((a) => {
    o.text(a.name, 16);
    o.u16(a.w); o.u16(a.h); o.u16(a.frames.length); o.u16(a.shadow < 0 ? 65535 : a.shadow);
    o.u16(a.length); o.u16(a.breath.length); o.u16(a.moments.length); o.u16(0);
    return { a, frames: o.later(), breath: o.later(), moments: o.later(), data: o.later() };
  });
  thingsAt();
  for (const t of it.things || []) { o.text(t.name, 16); o.i16(t.x); o.i16(t.y); o.u8(t.coat); o.u8(t.flip ? 1 : 0); o.u16(0); }

  for (const { a, frames, breath, moments, data } of ages) {
    // Rows first, in memory: the same row in two frames is kept once.
    const kept = new Map(), rows = [];
    let size = 0;
    const row = (px) => {
      const key = Buffer.from(px).toString('latin1');
      if (!kept.has(key)) {
        const out = [];
        for (let x = 0; x < px.length;) { let n = 1; while (n < most && x + n < px.length && px[x + n] === px[x]) n++; out.push(px[x] | ((n - 1) << bits)); x += n; }
        kept.set(key, size); rows.push(...out); size += out.length;
        if (size > 65536) stop(it.name, `the age "${a.name}" has more than 64 KB of different rows, too many for the boards' form`);
      }
      return kept.get(key);
    };
    o.align(4); frames();
    const places = a.frames.map((f) => { o.i16(f.x); o.i16(f.y); o.u16(f.w); o.u16(f.h); return o.later(); });
    moments();
    const steps = a.moments.map((m) => { o.text(m.name, 16); o.u16(m.weight); o.u16(m.length); o.u16(m.steps.length); o.u16(0); return o.later(); });
    breath();
    for (const b of a.breath) { o.u16(b.ticks); o.u16(b.frames[0]); }
    a.moments.forEach((m, i) => { o.align(4); steps[i](); for (const s of m.steps) { o.u16(s.ticks); for (const f of s.frames) o.u16(f); } });
    a.frames.forEach((f, i) => { o.align(2); places[i](); for (let y = 0; y < f.h; y++) o.u16(row(f.px.subarray(y * f.w, (y + 1) * f.w))); });
    data();
    for (const v of rows) o.u8(v);
  }
  it.coats.forEach((c, i) => { coats[i](); o.u8(0); for (const v of c.colours) o.u8(v); });
  return o.done();
}

function lettersForPocket(L) {
  const o = bytes();
  o.text('FZL' + FORM, 4);
  o.u8(L.height); o.u8(L.base); o.u8(L.gap); o.u8(0);
  o.u16(L.list.length); o.u16(0);
  const places = L.list.map((l) => { o.u32(l.ch.codePointAt(0)); o.u16(l.w); o.u16(0); return o.later(); });
  L.list.forEach((l, i) => {
    places[i]();
    for (let y = 0; y < L.height; y++) for (let x = 0; x < l.w; x += 8) { let v = 0; for (let k = 0; k < 8; k++) if (x + k < l.w && l.on(x + k, y)) v |= 128 >> k; o.u8(v); }
  });
  return o.done();
}
function coloursForPocket(all) {
  const o = bytes();
  o.text('FZC' + FORM, 4);
  o.u16(all.length + 1); o.u8(TICKS); o.u8(art.families.length);
  for (const c of [[0, 0, 0, 0, 0, 0], ...all]) for (const v of c) o.u8(v);
  for (const name of art.families) o.text(name, 16);
  return o.done();
}

// ---- All files ----

// Gives { problems, files: Map of name and bytes, all }. Without problems, everything is in the files.
function pack() {
  const all = collect(), files = new Map();
  // One fault comes up again in every picture that shows the drawing.
  if (all.problems.length) return { problems: [...new Set(all.problems)], files, all };
  try {
    forLove(all, files);
    for (const folder of FOLDERS) for (const it of all[folder]) files.set(`pocket/${folder}/${it.name}.bin`, forPocket(it));
    files.set('pocket/letters.bin', lettersForPocket(all.letters));
    files.set('pocket/colours.bin', coloursForPocket(all.colours));
  } catch (e) { return { problems: [e.message], files, all }; }
  return { problems: [], files, all };
}
// The same number means the same files, on any computer.
function fingerprint(files) {
  const sum = crypto.createHash('sha256');
  for (const name of [...files.keys()].sort()) sum.update(name + '\n' + files.get(name).length + '\n').update(files.get(name));
  return sum.digest('hex').slice(0, 12);
}
const sizeOf = (files, start) => [...files].filter(([name]) => name.startsWith(start)).reduce((n, [, b]) => n + b.length, 0);

function write(made) {
  const { problems, files, all } = made || pack();
  if (problems.length) throw new Error(problems.join('\nart: '));
  fs.rmSync(OUT, { recursive: true, force: true }); // so that nothing stays from a drawing that is gone
  for (const [name, data] of files) {
    fs.mkdirSync(path.dirname(path.join(OUT, name)), { recursive: true });
    fs.writeFileSync(path.join(OUT, name), data);
  }
  const kb = (start) => (sizeOf(files, start) / 1024).toFixed(1).padStart(7) + ' KB';
  const row = (what, love, pocket) => console.log(`${what.padEnd(18)}${kb('love/' + love)}${kb('pocket/' + pocket)}`);
  console.log(`${'build/pack/'.padEnd(18)}${'love/'.padStart(10)}${'pocket/'.padStart(10)}`);
  for (const s of all.species) row(s.name, `species/${s.name}`, `species/${s.name}.`);
  row(`${all.things.length} things`, 'things/', 'things/');
  row(`${all.signs.length} signs`, 'signs/', 'signs/');
  row(`${all.rooms.length} room(s)`, 'rooms/', 'rooms/');
  row('everything', '', '');
  console.log(`fingerprint ${fingerprint(files)}`);
}

module.exports = { FORM, pack, write, fingerprint, sizeOf };
