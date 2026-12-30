// The program's icon in every size and form, from art/pictures/icon.txt.
//
//   node tools/icon.js     icon.ico, icon.icns and a few PNGs into build/icon/, to look at
//
// For builds: png(size), ico(), icns(), iphone() and iphoneApp() give the bytes.
'use strict';
const fs = require('fs');
const path = require('path');
const art = require('./art.js');

let source;
function drawing() {
  return source || (source = art.picture('pictures/icon.txt', { tick: 0, length: 1, still: true }));
}

// The icon with `size` pixels a side: red, green, blue, how solid. Each pixel is the average of what lies beneath
// it, so sizes that are no multiple of the drawing work too. `margin` is the empty edge, as a part of the size.
function pixels(size, margin = 0) {
  const { w, h, px } = drawing(), out = Buffer.alloc(size * size * 4);
  if (w !== h) throw new Error('art/pictures/icon.txt has to be a square');
  const step = w / (size * (1 - 2 * margin)), start = -size * margin * step;
  // Which pixels of the drawing a stretch covers, and how much of each.
  const cover = (at) => {
    const from = start + at * step, to = from + step, list = [];
    for (let i = Math.max(0, Math.floor(from)); i < Math.min(w, Math.ceil(to)); i++) list.push([i, Math.min(to, i + 1) - Math.max(from, i)]);
    return list;
  };
  const covers = Array.from({ length: size }, (_, i) => cover(i));
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    const sum = [0, 0, 0];
    let solid = 0;
    for (const [sy, high] of covers[y]) for (const [sx, wide] of covers[x]) {
      const colour = px[sy * w + sx], part = high * wide;
      if (!colour) continue; // empty: it must not darken the edge
      solid += part;
      for (let i = 0; i < 3; i++) sum[i] += art.rgb[colour][i] * part;
    }
    if (!solid) continue;
    const at = (y * size + x) * 4;
    for (let i = 0; i < 3; i++) out[at + i] = Math.round(sum[i] / solid);
    out[at + 3] = Math.round(255 * Math.min(1, solid / (step * step)));
  }
  return out;
}

function png(size, margin) {
  const from = pixels(size, margin), row = size * 4, raw = Buffer.alloc((row + 1) * size);
  for (let y = 0; y < size; y++) from.copy(raw, y * (row + 1) + 1, y * row, (y + 1) * row);
  return art.pngFile(size, size, 6, null, raw); // 6: red, green, blue, how solid
}

// One picture as Windows has it inside an icon: from the lowest row up, blue first, then an empty mask.
function bitmap(size) {
  const from = pixels(size), head = Buffer.alloc(40), rows = [], mask = Buffer.alloc(Math.ceil(size / 32) * 4 * size);
  head.writeUInt32LE(40, 0);
  head.writeInt32LE(size, 4);
  head.writeInt32LE(size * 2, 8); // the picture and the mask together
  head.writeUInt16LE(1, 12);
  head.writeUInt16LE(32, 14);
  head.writeUInt32LE(size * size * 4 + mask.length, 20);
  for (let y = size - 1; y >= 0; y--) {
    const row = Buffer.from(from.subarray(y * size * 4, (y + 1) * size * 4));
    for (let x = 0; x < row.length; x += 4) [row[x], row[x + 2]] = [row[x + 2], row[x]];
    rows.push(row);
  }
  return Buffer.concat([head, ...rows, mask]);
}

function ico() {
  const list = [16, 20, 24, 32, 40, 48, 64, 256].map((size) => [size, size < 256 ? bitmap(size) : png(size)]);
  const head = Buffer.alloc(6 + 16 * list.length);
  head.writeUInt16LE(1, 2);
  head.writeUInt16LE(list.length, 4);
  let at = head.length;
  list.forEach(([size, bytes], i) => {
    const line = 6 + 16 * i;
    head[line] = head[line + 1] = size & 255; // 256 is written as 0
    head.writeUInt16LE(1, line + 4);
    head.writeUInt16LE(32, line + 6);
    head.writeUInt32LE(bytes.length, line + 8);
    head.writeUInt32LE(at, line + 12);
    at += bytes.length;
  });
  return Buffer.concat([head, ...list.map(([, bytes]) => bytes)]);
}

// For a Mac, whose icons keep an empty edge of about a tenth.
function icns() {
  const kinds = { icp4: 16, icp5: 32, ic07: 128, ic08: 256, ic09: 512, ic10: 1024, ic11: 32, ic12: 64, ic13: 256, ic14: 512 };
  const parts = Object.entries(kinds).map(([kind, size]) => {
    const bytes = png(size, 0.09), head = Buffer.alloc(8);
    head.write(kind, 'latin1');
    head.writeUInt32BE(bytes.length + 8, 4);
    return Buffer.concat([head, bytes]);
  });
  const head = Buffer.alloc(8);
  head.write('icns', 'latin1');
  head.writeUInt32BE(8 + parts.reduce((n, p) => n + p.length, 0), 4);
  return Buffer.concat([head, ...parts]);
}

// For the home screen of an iPhone, which cuts the corners itself and shows what is see-through as black: Android's
// drawing, whose ground goes on around the pet, with less of its edge.
function middle(side) {
  const { w, h, px } = art.picture('pictures/icon-android.txt', { tick: 0, length: 1, still: true });
  const left = (w - side) / 2, top = (h - side) / 2, found = { w: side, h: side, px: [] };
  for (let y = 0; y < side; y++) for (let x = 0; x < side; x++) found.px.push(px[(top + y) * w + left + x]);
  if (!found.px.every(Boolean)) throw new Error('art/pictures/icon-android.txt has to fill its square');
  return found;
}
const iphone = () => art.png(middle(60), 3); // for the web page: 180 pixels

// For an app Apple wants 1024 pixels, and none that could be see-through: only red, green and blue.
function iphoneApp() {
  const { w, px } = middle(64), scale = 16, size = w * scale, row = size * 3 + 1, raw = Buffer.alloc(row * size);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    raw.set(art.rgb[px[Math.floor(y / scale) * w + Math.floor(x / scale)]], y * row + 1 + x * 3);
  }
  return art.pngFile(size, size, 2, null, raw); // 2: red, green, blue
}

module.exports = { png, ico, icns, iphone, iphoneApp };

if (require.main === module) {
  const out = path.join(art.root, 'build', 'icon');
  fs.mkdirSync(out, { recursive: true });
  const files = { 'icon.ico': ico(), 'icon.icns': icns(), 'iphone.png': iphone(), 'iphone-app.png': iphoneApp(), ...Object.fromEntries([16, 24, 32, 48, 64, 256].map((n) => [`${n}.png`, png(n)])) };
  for (const [name, bytes] of Object.entries(files)) fs.writeFileSync(path.join(out, name), bytes);
  console.log(Object.entries(files).map(([name, bytes]) => `${path.join('build', 'icon', name)}  ${(bytes.length / 1024).toFixed(1)} KB`).join('\n'));
}
