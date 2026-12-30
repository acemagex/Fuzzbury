// Turns the drawings in art/ into pictures. It holds no art itself: a new pet, thing or room is a new text file.
//
//   node tools/art.js                      every picture into build/art/
//   node tools/art.js look <file> [scale]  one drawing enlarged, all ages and variants, into build/art/look/
//   node tools/art.js pack                 everything the game loads, into build/pack/ (tools/art-pack.js)
//
// How a drawing is written: art/README.md. What it should look like: knowledge/design/art-style.md.
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

const root = path.dirname(__dirname);
const ART = path.join(root, 'art');
const OUT = path.join(root, 'build', 'art');
const PAD = 12; // room around a drawing for tails and hops that leave its box
const LINE = 0, DARK = 1, BASE = 2, LIGHT = 3;
const TONE_MARK = { '*': LINE, '-': DARK, '+': LIGHT };

// ---- Palette: a pixel is 0 (empty), 1 or 2 (what lies beneath gets darker or lighter), or 3 + family * 4 + tone ----

const SHADE = 1, LIT = 2, FIRST = 3;
const families = [];
const rgb = [[0, 0, 0], [0, 0, 0], [255, 255, 255]];
for (const line of read('palette.txt')) {
  const [name, ...tones] = line.words;
  if (tones.length !== 4) fail(line, 'a colour family needs four tones: line, dark, base, light');
  families.push(name);
  for (const t of tones) rgb.push([0, 2, 4].map((i) => parseInt(t.slice(i, i + 2), 16)));
}
const color = (family, tone) => FIRST + family * 4 + tone;
const familyOf = (c) => (c - FIRST) >> 2;
const toneOf = (c) => (c - FIRST) & 3;
// The same colour one tone darker or lighter. A line stays a line.
function toned(c, by) {
  const tone = c < FIRST ? LINE : toneOf(c);
  return tone === LINE ? c : color(familyOf(c), Math.max(DARK, Math.min(LIGHT, tone + by)));
}

function paint(word, coat, line) {
  const mark = TONE_MARK[word[word.length - 1]];
  const slot = mark === undefined ? word : word.slice(0, -1);
  const worn = (coat && coat[slot]) || slot; // a number stands for the coat's own name, see ownNames
  const family = typeof worn === 'number' ? worn : families.indexOf(worn);
  if (family < 0) fail(line, `no colour called "${worn}" in the palette`);
  return { family, tone: mark === undefined ? BASE : mark, fixed: mark !== undefined };
}

// ---- Reading the text files ----

function fail(line, what) {
  throw new Error(`${line.file}:${line.no}: ${what}`);
}
function read(file) {
  const lines = [];
  if (!fs.existsSync(path.join(ART, file))) throw new Error(`there is no art/${file}`);
  fs.readFileSync(path.join(ART, file), 'utf8').split(/\r?\n/).forEach((text, i) => {
    const grid = /^\s*\| ?(.*)$/.exec(text);
    if (grid) {
      if (!lines.length) throw new Error(`${file}:${i + 1}: a grid row needs a line before it`);
      lines[lines.length - 1].grid.push(grid[1].trimEnd());
      return;
    }
    const said = /"([^"]*)"/.exec(text);
    const words = text.replace(/"[^"]*"/, '').replace(/(^|\s)#.*$/, '').trim().split(/\s+/).filter(Boolean);
    if (words.length) lines.push({ file, no: i + 1, words, grid: [], said: said && said[1] });
  });
  return lines;
}
const pair = (word, line) => {
  const p = word.split(/[,x]/).map(Number);
  if (p.length !== 2 || p.some(Number.isNaN)) fail(line, `"${word}" should be two numbers like 12,8`);
  return p;
};
function split(words) {
  const plain = [], opt = {};
  for (const w of words) {
    const m = /^([a-z]+)=(.+)$/.exec(w);
    if (m) opt[m[1]] = m[2]; else plain.push(w);
  }
  return { plain, opt };
}

// A drawing: { coats, letters, place, ages: { name: { w, h, parts, ground, groups, breath, moments } } }.
// Things have one age, called "one".
const PLACES = ['floor', 'wall', 'flat']; // stands on the floor, hangs on the wall, lies on the floor under everything
const cache = {};
function drawing(file) {
  if (cache[file]) return cache[file];
  const d = { file, lines: [], coats: {}, letters: {}, place: 'floor', ages: {} };
  let age = null, part = null, frames = null;
  const open = (name, size, line) => {
    const [w, h] = pair(size, line);
    age = d.ages[name] = { w, h, line, parts: [], ground: [], groups: {}, breath: { length: 1, frames: [] }, moments: [] };
    part = frames = null;
  };
  for (const line of read(file)) {
    const [word, ...rest] = line.words;
    if (word === 'species' || word === 'letters' || word === 'coat') {
      const { plain, opt } = split(rest);
      d.lines.push(line);
      if (word === 'coat') d.coats[plain[0]] = opt;
      if (word === 'letters') for (const w of rest) d.letters[w[0]] = w.slice(2);
    } else if (word === 'place') {
      if (!PLACES.includes(rest[0])) fail(line, `a thing's place is one of: ${PLACES.join(', ')}`);
      d.place = rest[0];
    } else if (word === 'age') open(rest[0], rest[1], line);
    else if (word === 'size') open('one', rest[0], line);
    else if (!age) fail(line, 'this needs an "age" or "size" line before it');
    else if (word === 'part') {
      const { plain, opt } = split(rest);
      const [name, variant] = plain[0].split('/');
      part = { name, variant: variant || '', opt, plain: plain.slice(1), ops: [], line };
      frames = null;
      age.parts.push(part);
    } else if (word === 'shade' || word === 'lit') { age.ground.push(line); part = frames = null; }
    else if (word === 'group') age.groups[rest[0]] = rest.slice(1);
    else if (word === 'breath') { age.breath = { length: Number(rest[0]), frames: [] }; frames = age.breath.frames; part = null; }
    else if (word === 'moment') {
      const { plain, opt } = split(rest);
      const m = { name: plain[0], length: Number(plain[1]), weight: Number(opt.weight || 1), frames: [] };
      age.moments.push(m); frames = m.frames; part = null;
    } else if (frames) {
      const [from, to] = word.split('-').map(Number);
      frames.push({ from, to: to === undefined ? from : to, does: rest, line });
    } else if (part) part.ops.push(line);
    else fail(line, `"${word}" stands outside a part`);
  }
  return (cache[file] = d);
}

// ---- Shapes ----

function smooth(points, closed) {
  const n = points.length, out = [];
  const at = (i) => (closed ? points[(i + n) % n] : points[Math.max(0, Math.min(n - 1, i))]);
  for (let i = 0; i < (closed ? n : n - 1); i++) {
    const [a, b, c, d] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
    for (let s = 0; s < 16; s++) {
      const t = s / 16;
      out.push([0, 1].map((k) => 0.5 * (2 * b[k] + (c[k] - a[k]) * t + (2 * a[k] - 5 * b[k] + 4 * c[k] - d[k]) * t * t + (3 * b[k] - a[k] - 3 * c[k] + d[k]) * t * t * t)));
    }
  }
  if (!closed) out.push(points[n - 1]);
  return out;
}
function inside(poly, x, y) {
  let hit = false;
  for (let i = 0, j = poly.length - 1; i < poly.length; j = i++) {
    const [xi, yi] = poly[i], [xj, yj] = poly[j];
    if ((yi > y) !== (yj > y) && x < ((xj - xi) * (y - yi)) / (yj - yi) + xi) hit = !hit;
  }
  return hit;
}
// Nothing of a shape is outside of the box around its points; not looking there saves most of the time.
function within(points, more, hit) {
  const [l, t] = [0, 1].map((k) => Math.min(...points.map((p) => p[k])) - more), [r, b] = [0, 1].map((k) => Math.max(...points.map((p) => p[k])) + more);
  return (x, y) => x >= l && x <= r && y >= t && y <= b && hit(x, y);
}
// Each shape answers: is this point in it?
const SHAPES = {
  oval(p, opt, line) {
    const [[cx, cy], [rx, ry]] = p.map((w) => pair(w, line));
    const n = Number(opt.n || 2);
    return (x, y) => Math.abs((x - cx) / rx) ** n + Math.abs((y - cy) / ry) ** n <= 1;
  },
  box(p, opt, line) {
    const [[l, t], [w, h]] = p.map((q) => pair(q, line));
    const r = Number(opt.r || 0);
    return (x, y) => {
      if (x < l || y < t || x > l + w || y > t + h) return false;
      const dx = Math.max(l + r - x, x - (l + w - r), 0), dy = Math.max(t + r - y, y - (t + h - r), 0);
      return dx * dx + dy * dy <= r * r || !r;
    };
  },
  curve(p, opt, line) { const poly = smooth(p.map((w) => pair(w, line)), true); return within(poly, 0, (x, y) => inside(poly, x, y)); },
  poly(p, opt, line) { const poly = p.map((w) => pair(w, line)); return within(poly, 0, (x, y) => inside(poly, x, y)); },
  rope(p, opt, line) {
    const path = smooth(p.map((w) => pair(w, line)), false);
    const widths = String(opt.w || 2).split(',').map(Number);
    const r = path.map((_, i) => {
      const at = (i / (path.length - 1)) * (widths.length - 1), k = Math.min(widths.length - 2, Math.floor(at));
      return (widths.length === 1 ? widths[0] : widths[k] + (widths[k + 1] - widths[k]) * (at - k)) / 2;
    });
    return within(path, Math.max(...r), (x, y) => path.some(([a, b], i) => (x - a) ** 2 + (y - b) ** 2 <= r[i] * r[i]));
  },
};

// ---- Drawing one part into a layer: { w, h, px, edge } ----

function layer(w, h) { return { w, h, px: new Uint8Array(w * h), edge: new Uint8Array(w * h) }; }

function drawPart(d, age, part, coat) {
  const W = age.w + PAD * 2, H = age.h + PAD * 2, out = layer(W, H);
  if (part.plain[0] === 'flip') {
    const from = age.parts.find((q) => q.name === part.plain[1] && q.variant === (part.plain[2] || ''));
    if (!from) fail(part.line, `no part called "${part.plain[1]}"`);
    const src = drawPart(d, age, from, coat);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      out.px[y * W + x] = src.px[y * W + W - 1 - x];
      out.edge[y * W + x] = src.edge[y * W + W - 1 - x];
    }
    return out;
  }
  const fam = new Int16Array(W * H).fill(-1), tone = new Uint8Array(W * H), fixed = new Uint8Array(W * H);
  const fine = [];
  for (const line of part.ops) {
    let words = line.words.slice(), both = false, on = false, cut = false;
    for (;;) {
      if (words[0] === 'both') both = true; else if (words[0] === 'on') on = true; else if (words[0] === 'cut') cut = true; else break;
      words.shift();
    }
    const kind = words.shift();
    if (kind === 'dot' || kind === 'line' || kind === 'stamp') { fine.push({ kind, words, both, line }); continue; }
    if (!SHAPES[kind]) fail(line, `no shape called "${kind}"`);
    const { plain, opt } = split(words);
    const p = cut ? null : paint(plain.shift(), coat, line);
    const hit = SHAPES[kind](plain, opt, line);
    for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
      const px = x - PAD + 0.5, py = y - PAD + 0.5, i = y * W + x;
      if (!hit(px, py) && !(both && hit(age.w - px, py))) continue;
      if (cut) { fam[i] = -1; continue; }
      if (on && fam[i] < 0) continue;
      fam[i] = p.family; tone[i] = p.tone; fixed[i] = p.fixed ? 1 : 0;
    }
  }
  const has = (x, y) => x >= 0 && y >= 0 && x < W && y < H && fam[y * W + x] >= 0;
  // A pixel that hangs on by one side only is a bump in the outline.
  for (let pass = 0; pass < 2; pass++) for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    if (has(x, y) && has(x - 1, y) + has(x + 1, y) + has(x, y - 1) + has(x, y + 1) === 1) fam[y * W + x] = -1;
  }
  const near = (word) => (word && word !== 'no' ? pair(word, part.line) : null);
  const shade = near(part.opt.shade || '1,2');
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    const i = y * W + x;
    if (fam[i] < 0) continue;
    // A plain colour turns dark along the lower right edge; one with a mark (+ - *) stays as written.
    out.px[i] = color(fam[i], !fixed[i] && shade && !has(x + shade[0], y + shade[1]) ? DARK : tone[i]);
  }
  if (part.opt.outline !== 'no') for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) {
    if (has(x, y)) continue;
    const by = [[0, 1], [0, -1], [1, 0], [-1, 0]].find(([a, b]) => has(x + a, y + b));
    if (!by) continue;
    out.px[y * W + x] = color(fam[(y + by[1]) * W + x + by[0]], part.opt.soft === 'yes' ? DARK : LINE);
    out.edge[y * W + x] = 1;
  }
  // Fine work goes on last, exactly as written.
  const set = (x, y, p, both) => {
    for (const at of both ? [x, age.w - 1 - x] : [x]) {
      const i = (y + PAD) * W + at + PAD;
      if (at + PAD < 0 || at + PAD >= W || y + PAD < 0 || y + PAD >= H) continue;
      out.px[i] = p ? color(p.family, p.tone) : 0; out.edge[i] = 0;
    }
  };
  for (const { kind, words, both, line } of fine) {
    if (kind === 'stamp') {
      const [l, t] = pair(words[0], line);
      line.grid.forEach((row, y) => [...row].forEach((ch, x) => {
        if (ch === '.' || ch === ' ') return;
        if (!d.letters[ch]) fail(line, `the letter "${ch}" has no colour: add it to "letters"`);
        set(l + x, t + y, paint(d.letters[ch], coat, line), both);
      }));
      continue;
    }
    const p = paint(words[0], coat, line), pts = words.slice(1).map((w) => pair(w, line));
    if (kind === 'dot') for (const [x, y] of pts) set(x, y, p, both);
    else for (let k = 0; k + 1 < pts.length; k++) {
      const [x0, y0] = pts[k], [x1, y1] = pts[k + 1], n = Math.max(Math.abs(x1 - x0), Math.abs(y1 - y0), 1);
      for (let s = 0; s <= n; s++) set(Math.round(x0 + ((x1 - x0) * s) / n), Math.round(y0 + ((y1 - y0) * s) / n), p, both);
    }
  }
  return out;
}

// A "coat" in which every name of the coats keeps a number of its own, behind the palette's families.
// Drawn in it, a picture still knows which pixels are "fur", even where two names share a colour.
const OWN = '(own names)';
function ownNames(d) {
  const names = [...new Set(Object.values(d.coats).flatMap((c) => Object.keys(c)))];
  if (families.length + names.length > 63) fail({ file: d.file, no: 1 }, 'too many colour names for one drawing');
  return Object.fromEntries(names.map((name, i) => [name, families.length + i]));
}
const coatOf = (d, name) => (name === OWN ? ownNames(d) : d.coats[name]);

const parts = new Map();
function partLayer(d, ageName, age, part, coatName) {
  const key = [d.file, ageName, part.name, part.variant, coatName].join('|');
  if (!parts.has(key)) parts.set(key, drawPart(d, age, part, coatOf(d, coatName)));
  return parts.get(key);
}

// What a drawing does to the ground it stands on: its shadow, or light. It never moves with the pet.
function drawGround(age) {
  const out = layer(age.w + PAD * 2, age.h + PAD * 2);
  for (const line of age.ground) {
    const { plain, opt } = split(line.words.slice(1));
    if (!SHAPES[plain[0]]) fail(line, `no shape called "${plain[0]}"`);
    const hit = SHAPES[plain[0]](plain.slice(1), opt, line);
    for (let y = 0; y < out.h; y++) for (let x = 0; x < out.w; x++) if (hit(x - PAD + 0.5, y - PAD + 0.5)) out.px[y * out.w + x] = line.words[0] === 'lit' ? LIT : SHADE;
  }
  return out;
}

// ---- Putting layers together ----

function blend(to, from, dx, dy, flip, whole) {
  for (let y = 0; y < from.h; y++) for (let x = 0; x < from.w; x++) {
    const i = y * from.w + (flip ? from.w - 1 - x : x), c = from.px[i];
    const X = x + dx, Y = y + dy;
    if (!c || X < 0 || Y < 0 || X >= to.w || Y >= to.h) continue;
    const j = Y * to.w + X;
    if (c < FIRST && to.px[j]) { to.px[j] = toned(to.px[j], c === LIT ? 1 : -1); continue; }
    // A line between two parts of one pet is softer than the one around it.
    const soft = !whole && from.edge[i] && to.px[j] && !to.edge[j];
    to.px[j] = soft ? color(familyOf(c), DARK) : c;
    to.edge[j] = soft ? 0 : from.edge[i];
  }
}

// What a pet does at a moment in time: the breath always, and now and then one small moment.
// "offset" keeps two pets from breathing in step.
function pose(age, tick, moment, offset) {
  return arrange(age, [...active(age.breath, (tick + (offset || 0)) % age.breath.length), ...(moment ? active(moment.move, tick - moment.at) : [])]);
}
const active = (move, t) => move.frames.filter((f) => t >= f.from && t <= f.to);
function arrange(age, does) {
  const p = { variant: {}, shift: {}, squash: [] };
  for (const f of does) for (let i = 0; i < f.does.length; i++) {
    const word = f.does[i], swap = /^([\w-]+)=([\w-]+)$/.exec(word);
    if (swap) p.variant[swap[1]] = swap[2];
    else if (word === 'squash') p.squash.push(Number(f.does[++i]));
    else {
      const [dx, dy] = pair(f.does[++i] || '', f.line);
      for (const name of age.groups[word] || [word]) {
        const s = p.shift[name] || [0, 0];
        p.shift[name] = [s[0] + dx, s[1] + dy];
      }
    }
  }
  return p;
}

function drawAge(d, ageName, coatName, how) {
  const age = d.ages[ageName];
  if (!age) throw new Error(`${d.file} has no age "${ageName}"`);
  const p = how || { variant: {}, shift: {}, squash: [] };
  let out = layer(age.w + PAD * 2, age.h + PAD * 2);
  for (const part of age.parts) {
    if (part.variant !== (p.variant[part.name] || '')) continue;
    const [dx, dy] = p.shift[part.name] || [0, 0];
    blend(out, partLayer(d, ageName, age, part, coatName), dx, dy);
  }
  for (const row of p.squash) {
    const next = layer(out.w, out.h), at = row + PAD;
    for (let y = 0; y < out.h; y++) {
      const from = y > at ? y : y - 1;
      if (from >= 0) next.px.set(out.px.subarray(from * out.w, (from + 1) * out.w), y * out.w);
    }
    out = next;
  }
  return out;
}

// Pets rest most of the time: a few moments, far apart, spread over the whole loop.
function plan(age, seed, length) {
  let s = seed * 7919 + 17;
  const random = () => (s = (s * 48271) % 2147483647) / 2147483647;
  const list = [], bag = age.moments.flatMap((m) => Array(m.weight).fill(m));
  if (!bag.length) return list;
  for (let at = 4 + Math.floor(random() * 22), last = null; ;) {
    let move = bag[Math.floor(random() * bag.length)];
    if (move === last && move.name !== 'blink') move = bag[Math.floor(random() * bag.length)];
    if (at + move.length >= length) return list;
    list.push({ at, move });
    last = move;
    at += move.length + 24 + Math.floor(random() * 36);
  }
}

// ---- Rooms and pictures: the same parts, plus things placed in them ----

function glyphs() {
  if (glyphs.all) return glyphs.all;
  glyphs.all = {};
  for (const line of read('font.txt')) {
    if (line.words[0] === 'measure') glyphs.measure = Object.fromEntries(Object.entries(split(line.words).opt).map(([k, v]) => [k, Number(v)]));
    else glyphs.all[line.words[0]] = line.grid;
  }
  for (const k of ['space', 'gap', 'base']) if (!((glyphs.measure || {})[k] >= 0)) fail({ file: 'font.txt', no: 1 }, `"measure" needs ${k}=<pixels>`);
  return glyphs.all;
}
const letterWidth = (ch) => (ch === ' ' ? glyphs.measure.space : Math.max(...glyphs()[ch].map((r) => r.length)));
function write(to, text, x, y, p, scale, centre) {
  const all = glyphs(), size = scale || 1, gap = glyphs.measure.gap;
  for (const ch of text) if (ch !== ' ' && !all[ch]) fail({ file: 'font.txt', no: 1 }, `no letter "${ch}"`);
  if (centre) x -= Math.floor(([...text].reduce((n, ch) => n + letterWidth(ch) + gap, -gap) * size) / 2);
  for (const ch of text) {
    if (ch !== ' ') all[ch].forEach((row, dy) => [...row].forEach((c, dx) => {
      if (c === '.' || c === ' ') return;
      for (let a = 0; a < size; a++) for (let b = 0; b < size; b++) {
        const X = x + dx * size + a, Y = y + dy * size + b;
        if (X >= 0 && Y >= 0 && X < to.w && Y < to.h) to.px[Y * to.w + X] = color(p.family, p.tone);
      }
    }));
    x += (letterWidth(ch) + gap) * size;
  }
}

// Steps of a picture file, in order. Everything but "part" stands on its own line.
const STEPS = {
  // tile left,top width x height, then the grid that repeats
  tile(to, line, d, time, coat) {
    const [l, t] = pair(line.words[1], line), [w, h] = pair(line.words[2], line), g = line.grid;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
      const row = g[y % g.length], ch = row[x % row.length];
      if (ch === '.' || t + y >= to.h || l + x >= to.w || t + y < 0 || l + x < 0) continue;
      if (!d.letters[ch]) fail(line, `the letter "${ch}" has no colour`);
      const p = paint(d.letters[ch], coat, line);
      to.px[(t + y) * to.w + l + x] = color(p.family, p.tone);
    }
  },
  // put <file> x,y [flip] [coat=..]: x is the middle of the thing, y the ground it stands on
  put(to, line) {
    const { plain, opt } = split(line.words.slice(1));
    const thing = drawing(plain[0] + '.txt'), age = thing.ages.one, [x, y] = pair(plain[1], line);
    stand(to, age, drawAge(thing, 'one', opt.coat || Object.keys(thing.coats)[0]), x, y, plain.includes('flip'));
  },
  // pet <species> <age> x,y [flip] [coat=..] [seed=..]
  pet(to, line, d, time) {
    const { plain, opt } = split(line.words.slice(1));
    const species = drawing(`species/${plain[0]}.txt`), age = species.ages[plain[1]], [x, y] = pair(plain[2], line);
    if (!age) fail(line, `no age called "${plain[1]}"`);
    line.plan = line.plan || plan(age, Number(opt.seed || line.no), time.length);
    const now = line.plan.find((m) => time.tick >= m.at && time.tick < m.at + m.move.length);
    const how = time.still ? undefined : pose(age, time.tick, now, Number(opt.seed || line.no) * 7);
    stand(to, age, drawAge(species, plain[1], opt.coat || Object.keys(species.coats)[0], how), x, y, plain.includes('flip'));
  },
  // text "words" x,y <paint> [scale=2] [centre]
  text(to, line) {
    const { plain, opt } = split(line.words.slice(1)), [x, y] = pair(plain[0], line);
    write(to, line.said, x, y, paint(plain[1], null, line), Number(opt.scale || 1), plain.includes('centre'));
  },
  // view <picture file> x,y from x,y size: a window into another picture
  view(to, line, d, time) {
    const { plain } = split(line.words.slice(1));
    const [x, y] = pair(plain[1], line), [fx, fy] = pair(plain[2], line), [w, h] = pair(plain[3], line);
    const src = picture(plain[0] + '.txt', time);
    for (let b = 0; b < h; b++) for (let a = 0; a < w; a++) {
      const X = x + a, Y = y + b;
      if (X >= 0 && Y >= 0 && X < to.w && Y < to.h) to.px[Y * to.w + X] = src.px[(fy + b) * src.w + fx + a];
    }
  },
  // swatches x,y size: the whole palette, one column for each family
  swatches(to, line) {
    const [x, y] = pair(line.words[1], line), [w, h] = pair(line.words[2], line);
    families.forEach((_, f) => { for (let t = 0; t < 4; t++) for (let b = 0; b < h; b++) for (let a = 0; a < w; a++) to.px[(y + t * h + b) * to.w + x + f * w + a] = color(f, 3 - t); });
  },
};
// Its shadow first, then the drawing: x is its middle, y the ground it stands on.
function stand(to, age, drawn, x, y, flip) {
  for (const l of [drawGround(age), drawn]) blend(to, l, x - Math.floor(age.w / 2) - PAD, y - age.h - PAD, flip, true);
}

// A room is a picture too. Its steps are read here, because their order matters and they are not parts.
const pictures = {};
function steps(file) {
  if (pictures[file]) return pictures[file];
  const d = { file, lines: [], coats: {}, letters: {}, steps: [], w: 0, h: 0, floor: 0, middle: null };
  let part = null;
  for (const line of read(file)) {
    const word = line.words[0], { plain, opt } = split(line.words.slice(1));
    if (word === 'size') [d.w, d.h] = pair(line.words[1], line);
    else if (word === 'floor') d.floor = Number(plain[0]);
    else if (word === 'middle') d.middle = [...pair(plain[0], line), ...pair(plain[1], line)];
    else if (word === 'coat') { d.lines.push(line); d.coats[plain[0]] = opt; }
    else if (word === 'letters') { d.lines.push(line); for (const w of line.words.slice(1)) d.letters[w[0]] = w.slice(2); }
    else if (word === 'part') {
      part = { name: plain[0], variant: '', opt, plain: plain.slice(1), ops: [], line };
      d.steps.push({ part });
    } else if (word === 'make') part = null;
    else if (STEPS[word]) { part = null; d.steps.push({ line, moves: word === 'pet' || word === 'view' }); }
    else if (part) part.ops.push(line);
    else fail(line, `no step called "${word}"`);
  }
  return (pictures[file] = d);
}
function follow(to, d, list, time, coat) {
  for (const s of list) {
    if (s.part) blend(to, drawPart(d, { w: d.w, h: d.h, parts: [] }, s.part, coat), -PAD, -PAD, false, true);
    else STEPS[s.line.words[0]](to, s.line, d, time, coat);
    to.edge.fill(0);
  }
  return to;
}
function picture(file, time) {
  const d = steps(file), coat = Object.values(d.coats)[0];
  // What stands still under the first pet is drawn once.
  const moving = d.steps.findIndex((s) => s.moves), first = moving < 0 ? d.steps.length : moving;
  d.base = d.base || follow(layer(d.w, d.h), d, d.steps.slice(0, first), time, coat);
  const out = layer(d.w, d.h);
  out.px.set(d.base.px);
  return follow(out, d, d.steps.slice(first), time, coat);
}
// The room without the things and pets in it.
const emptyRoom = (d, coatName) => follow(layer(d.w, d.h), d, d.steps.filter((s) => s.part || !['put', 'pet'].includes(s.line.words[0])), null, coatOf(d, coatName));

// ---- Files: PNG and GIF, both with the palette itself inside ----

const crcTable = Array.from({ length: 256 }, (_, n) => { for (let k = 0; k < 8; k++) n = n & 1 ? 0xedb88320 ^ (n >>> 1) : n >>> 1; return n >>> 0; });
function chunk(type, data) {
  const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8);
  let crc = 0xffffffff;
  for (const b of body) crc = crcTable[(crc ^ b) & 255] ^ (crc >>> 8);
  out.writeUInt32BE(data.length, 0); body.copy(out, 4); out.writeUInt32BE((crc ^ 0xffffffff) >>> 0, body.length + 4);
  return out;
}
// kind 0: grey, one byte for each pixel. kind 3: numbers of colours, which are listed inside; number 0 is empty.
function pngFile(W, H, kind, colours, raw) {
  const head = Buffer.alloc(13);
  head.writeUInt32BE(W, 0); head.writeUInt32BE(H, 4); head[8] = 8; head[9] = kind;
  const list = kind === 3 ? [chunk('PLTE', Buffer.from(colours.flat())), chunk('tRNS', Buffer.from([0]))] : [];
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), ...list, chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}
function png(img, scale) {
  const W = img.w * scale, H = img.h * scale, raw = Buffer.alloc((W + 1) * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) raw[y * (W + 1) + 1 + x] = img.px[Math.floor(y / scale) * img.w + Math.floor(x / scale)];
  return pngFile(W, H, 3, rgb, raw);
}
function lzw(data, bits) {
  const bytes = [bits], clear = 1 << bits, end = clear + 1;
  let size = bits + 1, next = end + 1, table = new Map(), hold = 0, held = 0, block = [];
  const push = (code) => {
    hold |= code << held; held += size;
    while (held >= 8) { block.push(hold & 255); hold >>>= 8; held -= 8; if (block.length === 255) { bytes.push(255, ...block); block = []; } }
  };
  push(clear);
  let prefix = data[0];
  for (let i = 1; i < data.length; i++) {
    const key = prefix * 256 + data[i], known = table.get(key);
    if (known !== undefined) { prefix = known; continue; }
    push(prefix);
    if (next === 4096) { push(clear); table = new Map(); size = bits + 1; next = end + 1; }
    else { if (next === 1 << size) size++; table.set(key, next++); }
    prefix = data[i];
  }
  push(prefix); push(end);
  if (held) block.push(hold & 255);
  if (block.length) bytes.push(block.length, ...block);
  bytes.push(0);
  return Buffer.from(bytes);
}
// Each frame holds only the box that changed; equal frames become one longer one.
function gif(frames, scale, hundredths) {
  const { w, h } = frames[0], bits = Math.max(2, Math.ceil(Math.log2(rgb.length))), W = w * scale, H = h * scale;
  const le = (n) => [n & 255, n >> 8];
  const table = Buffer.alloc(3 << bits); Buffer.from(rgb.flat()).copy(table);
  const out = [Buffer.from('GIF89a'), Buffer.from([...le(W), ...le(H), 0xf0 | (bits - 1), 0, 0]), table, Buffer.from([0x21, 0xff, 11, ...Buffer.from('NETSCAPE2.0'), 3, 1, 0, 0, 0])];
  const list = [];
  frames.forEach((f, i) => {
    let l = w, t = h, r = -1, b = -1;
    const before = i ? frames[i - 1] : null;
    for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) if (!before || before.px[y * w + x] !== f.px[y * w + x]) { l = Math.min(l, x); r = Math.max(r, x); t = Math.min(t, y); b = Math.max(b, y); }
    if (r < 0) list[list.length - 1].time += hundredths; else list.push({ f, l, t, r, b, time: hundredths });
  });
  for (const { f, l, t, r, b, time } of list) {
    const fw = (r - l + 1) * scale, fh = (b - t + 1) * scale, data = new Uint8Array(fw * fh);
    for (let y = 0; y < fh; y++) for (let x = 0; x < fw; x++) data[y * fw + x] = f.px[(t + Math.floor(y / scale)) * w + l + Math.floor(x / scale)];
    out.push(Buffer.from([0x21, 0xf9, 4, 4, ...le(time), 0, 0, 0x2c, ...le(l * scale), ...le(t * scale), ...le(fw), ...le(fh), 0]), lzw(data, bits));
  }
  out.push(Buffer.from([0x3b]));
  return Buffer.concat(out);
}

// ---- What to make ----

function save(name, data) {
  const file = path.join(OUT, name);
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, data);
  console.log(`${path.relative(root, file)}  ${Math.ceil(data.length / 1024)} KB`);
}

// Every age beside each other, then every variant of every part and each moment's frames, on a plain ground.
function look(name, scale) {
  const file = name.replace(/\.txt$/, '') + '.txt';
  if (/^(pictures|rooms)[\\/]/.test(file)) return save(`look/${path.basename(name)}.png`, png(picture(file.replace(/\\/g, '/'), { tick: 0, length: 120, still: true }), scale));
  const d = drawing(file), rows = [];
  for (const coat of Object.keys(d.coats).length ? Object.keys(d.coats) : [undefined]) rows.push(Object.keys(d.ages).map((a) => Object.assign(drawAge(d, a, coat), { ground: drawGround(d.ages[a]) })));
  const coat = Object.keys(d.coats)[0];
  for (const a of Object.keys(d.ages)) {
    const age = d.ages[a], row = [];
    for (const move of [{ frames: age.breath.frames, name: 'breath' }, ...age.moments]) {
      const seen = new Set();
      for (const f of move.frames) {
        const key = f.does.join(' ');
        if (seen.has(key)) continue;
        seen.add(key);
        row.push(drawAge(d, a, coat, pose({ ...age, breath: { length: 1, frames: [] } }, f.from, { at: 0, move })));
      }
    }
    if (row.length) rows.push(row);
  }
  const trim = PAD - 4, wide = (l) => l.w - trim * 2;
  const W = Math.max(...rows.map((r) => r.reduce((n, l) => n + wide(l), 0))), H = rows.reduce((n, r) => n + Math.max(...r.map((l) => l.h)) - trim * 2, 0);
  const out = layer(W, H);
  out.px.fill(color(Math.max(0, families.indexOf('mint')), LIGHT));
  let y = 0;
  for (const r of rows) {
    const tall = Math.max(...r.map((l) => l.h)) - trim * 2;
    let x = 0;
    for (const l of r) { for (const m of [l.ground, l]) if (m) blend(out, m, x - trim, y + tall - l.h + trim, false, true); x += wide(l); }
    y += tall;
  }
  save(`look/${path.basename(name)}.png`, png(out, scale));
}

function all() {
  for (const file of fs.readdirSync(path.join(ART, 'pictures')).filter((f) => f.endsWith('.txt')).sort()) {
    const name = file.replace('.txt', ''), lines = read('pictures/' + file);
    const make = (lines.find((l) => l.words[0] === 'make') || { words: [] }).words.slice(1);
    const { plain, opt } = split(make), scale = Number(opt.scale || 6);
    if (plain.includes('png')) save(name + '.png', png(picture('pictures/' + file, { tick: 0, length: 1, still: true }), scale));
    if (plain.includes('gif')) {
      const length = Number(opt.ticks || 120), frames = [];
      for (let tick = 0; tick < length; tick++) frames.push(picture('pictures/' + file, { tick, length }));
      save(name + '.gif', gif(frames, scale, 10));
    }
  }
}

module.exports = {
  root, ART, PAD, SHADE, LIT, FIRST, LINE, DARK, BASE, LIGHT, PLACES, OWN, families, rgb, color, familyOf, toneOf, toned, paint, fail, split, pair,
  drawing, ownNames, layer, blend, active, arrange, pose, drawAge, drawGround, steps, picture, emptyRoom, glyphs, letterWidth, pngFile, png,
};

if (require.main === module) {
  try {
    const [what, name, scale] = process.argv.slice(2);
    if (what === 'look' && name) look(name, Number(scale || 8));
    else if (what === 'pack') require('./art-pack.js').write();
    else if (!what) all();
    else { console.error('node tools/art.js, or: node tools/art.js pack, or: node tools/art.js look <file> [scale]'); process.exitCode = 2; }
  } catch (e) {
    console.error('art: ' + e.message);
    process.exitCode = 1;
  }
}
