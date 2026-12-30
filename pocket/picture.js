// Makes a PNG of the picture that the player wrote into the emulator's log (main/screen_log.c).
//
//   node pocket/picture.js <log> <png>
//
// It stops when a row is missing or too short, or when a pixel of ours isn't 2x2 on the screen.
// What a round screen can't show comes out dark.
'use strict';
const fs = require('fs');
const zlib = require('zlib');

function read(log) {
  const lines = log.split(/\r?\n/), at = lines.findIndex((l) => /^PICTURE \S+ \d+ \d+ /.test(l));
  if (at < 0) throw new Error('there is no picture in this log');
  const [, name, w, h, form] = lines[at].split(' ');
  const image = { name, w: Number(w), h: Number(h), round: form === 'round', rows: [] };
  for (let y = 0; y < image.h; y++) {
    const line = lines[at + 1 + y];
    if (line === '=') { image.rows.push(image.rows[y - 1]); continue; }
    const row = line.split(' ').flatMap((run) => {
      const [count, colour] = run.split(':').map((n) => parseInt(n, 16));
      return Array(count).fill(colour);
    });
    if (row.length !== image.w || row.some(Number.isNaN)) throw new Error(`row ${y} of the picture is broken: ${line.slice(0, 60)}`);
    image.rows.push(row);
  }
  if (lines[at + 1 + image.h] !== 'PICTURE END') throw new Error('the picture has no end');
  return image;
}

function check(image) {
  for (let y = 0; y < image.h; y++) for (let x = 0; x < image.w; x++) {
    if (image.rows[y][x] !== image.rows[y & ~1][x & ~1]) throw new Error(`not at double size at ${x},${y}`);
  }
}

function png(image) {
  const { w, h } = image, raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const c = image.rows[y][x], at = y * (w * 3 + 1) + 1 + x * 3;
    const seen = !image.round || Math.hypot(x + 0.5 - w / 2, y + 0.5 - h / 2) <= w / 2;
    if (seen) raw.set([(c >> 11) * 255 / 31, (c >> 5 & 63) * 255 / 63, (c & 31) * 255 / 31].map(Math.round), at);
  }
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length, 0); body.copy(out, 4); out.writeUInt32BE(zlib.crc32(body), body.length + 4);
    return out;
  };
  const head = Buffer.alloc(13);
  head.writeUInt32BE(w, 0); head.writeUInt32BE(h, 4); head[8] = 8; head[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

const [log, file] = process.argv.slice(2);
if (!log || !file) {
  console.error('node pocket/picture.js <log> <png>');
  process.exitCode = 2;
} else {
  const image = read(fs.readFileSync(log, 'latin1'));
  check(image);
  fs.writeFileSync(file, png(image));
  console.log(`${file}: board ${image.name}, ${image.w}x${image.h}`);
}
