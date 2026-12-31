// Makes PNGs of the pictures that the player printed into the emulator's log (main/emulator.c).
//
//   node pocket/picture.js <log> <folder> [round]     one PNG for each, called like the scene
//
// With `round`, what a round screen can't show comes out dark. A picture with a missing or too short row is an error.
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');

// Every picture in a log: { name, w, h, rows }, each row a list of pixels with 5, 6 and 5 bits.
function pictures(log) {
  const found = [], lines = log.split(/\r?\n/);
  for (let at = 0; at < lines.length; at++) {
    const [, w, h, name] = /^PICTURE (\d+) (\d+) (.+)$/.exec(lines[at]) || [];
    if (!name) continue;
    const image = { name, w: Number(w), h: Number(h), rows: [] };
    for (let y = 0; y < image.h; y++) {
      const line = lines[++at] || '';
      if (line === '=') { image.rows.push(image.rows[y - 1]); continue; }
      const row = line.split(' ').flatMap((run) => {
        const [count, colour] = run.split(':').map((n) => parseInt(n, 16));
        return Array(count || 0).fill(colour);
      });
      if (row.length !== image.w || row.some(Number.isNaN)) throw new Error(`row ${y} of the picture "${name}" is broken: ${line.slice(0, 60)}`);
      image.rows.push(row);
    }
    if (lines[++at] !== 'PICTURE END') throw new Error(`the picture "${name}" has no end`);
    found.push(image);
  }
  return found;
}

function png({ w, h, rows }, round) {
  const raw = Buffer.alloc((w * 3 + 1) * h);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      if (round && Math.hypot(x + 0.5 - w / 2, y + 0.5 - h / 2) > w / 2) continue;
      const c = rows[y][x];
      raw.set([(c >> 11) * 255 / 31, (c >> 5 & 63) * 255 / 63, (c & 31) * 255 / 31].map(Math.round), y * (w * 3 + 1) + 1 + x * 3);
    }
  }
  const chunk = (type, data) => {
    const body = Buffer.concat([Buffer.from(type), data]), out = Buffer.alloc(body.length + 8);
    out.writeUInt32BE(data.length, 0);
    body.copy(out, 4);
    out.writeUInt32BE(zlib.crc32(body), body.length + 4);
    return out;
  };
  const head = Buffer.alloc(13);
  head.writeUInt32BE(w, 0);
  head.writeUInt32BE(h, 4);
  head[8] = 8;
  head[9] = 2;
  return Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', head), chunk('IDAT', zlib.deflateSync(raw, { level: 9 })), chunk('IEND', Buffer.alloc(0))]);
}

// Writes all pictures of a log into a folder, and gives how many. Their files are called as in tests/game/pictures.js.
function album(log, folder, round) {
  fs.mkdirSync(folder, { recursive: true });
  const all = pictures(log);
  for (const image of all) fs.writeFileSync(path.join(folder, image.name.replace(/[^A-Za-z0-9, -]/g, '-') + '.png'), png(image, round));
  return all.length;
}

module.exports = { album };

if (require.main === module) {
  const [log, folder, round] = process.argv.slice(2);
  if (!log || !folder) {
    console.error('node pocket/picture.js <log> <folder> [round]');
    process.exitCode = 2;
  } else console.log(`${album(fs.readFileSync(log, 'latin1'), folder, round === 'round')} pictures in ${folder}`);
}
