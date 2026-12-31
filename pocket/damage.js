// Does things to the storage of an emulated board, while its power is off, that would take thousands of tries to come by
// themselves. pocket/try.js starts the board again afterwards. Each function gets the area of the saves as a Buffer.
//
//   halfway(saves)   the power went in the middle of the next save. Espressif's store (NVS) writes a text and then its index.
//                    Between the two, v6.1.1 forgets the new text and the one it was to replace, if both lie on one page:
//                    github.com/espressif/esp-idf/issues/19212. Of 1,000 power cuts, 5 hit that moment
//   flipped(saves)   one bit is wrong in the newest text of home-a.txt
//   full(saves)      no page is free any more, so the store can't be opened
//
// How the store lies there: pages of 4096 bytes, each with a head, two bits for the state of each of its 126 entries, and
// those entries of 32 bytes. A text is one entry about it and as many as it needs behind that. Its index is one more.
'use strict';
const zlib = require('zlib');

const PAGE = 4096, ENTRY = 32, ENTRIES = 126;
const ACTIVE = 0xfffffffe, FULL = 0xfffffffc, FREEING = 0xfffffff8;
const ERASED = 0, WRITTEN = 2, FREE = 3;
const TEXT = 0x42, INDEX = 0x48;

const sum = (...parts) => zlib.crc32(Buffer.concat(parts), 0xffffffff) >>> 0;
const entry = (page, n) => page.subarray(64 + n * ENTRY, 64 + (n + 1) * ENTRY);
const mark = (page, n) => page[32 + (n >> 2)] >> (n % 4 * 2) & 3;
function setMarks(page, from, count, to) {
  for (let n = from; n < from + count; n++) page[32 + (n >> 2)] = page[32 + (n >> 2)] & ~(3 << (n % 4 * 2)) | to << (n % 4 * 2);
}

function pagesOf(saves) {
  const used = [], empty = [];
  for (let at = 0; at < saves.length; at += PAGE) {
    const page = saves.subarray(at, at + PAGE);
    ([ACTIVE, FULL, FREEING].includes(page.readUInt32LE(0)) ? used : empty).push(page);
  }
  return { used, empty, next: Math.max(...used.map((page) => page.readUInt32LE(4))) + 1 };
}

// Makes an empty page one that is in use, the `number`-th since the store was new.
function begin(page, state, number, version) {
  page.fill(0xff);
  page.writeUInt32LE(state, 0);
  page.writeUInt32LE(number, 4);
  page[8] = version;
  page.writeUInt32LE(sum(page.subarray(4, 28)), 28);
}

// All texts of the home that count, the oldest first: { count, bytes, whose, pieces, index }. A text that found little room at
// the end of a page lies there in several pieces.
function homes(saves) {
  const items = [];
  for (const page of pagesOf(saves).used) {
    for (let n = 0; n < ENTRIES;) {
      const e = entry(page, n), state = mark(page, n), span = state === FREE ? 1 : e[2] || 1;
      if (state === WRITTEN) items.push({ page, n, span, e, type: e[1], piece: e[3], whose: `${e[0]} ${e.toString('latin1', 8, 24).replace(/\0.*/s, '')}` });
      n += span;
    }
  }
  const found = items.filter((item) => item.type === INDEX && / home-[ab]$/.test(item.whose)).map((index) => {
    const size = index.e.readUInt32LE(24), number = index.e[28], first = index.e[29];
    const pieces = items.filter((i) => i.type === TEXT && i.whose === index.whose && i.piece >= first && i.piece < first + number)
      .sort((a, b) => a.piece - b.piece);
    const bytes = Buffer.concat(pieces.map(({ page, n, e }) => page.subarray(64 + (n + 1) * ENTRY).subarray(0, e.readUInt16LE(24))));
    const count = Number(/^copy (\d+) /.exec(bytes.toString('latin1'))?.[1]);
    if (bytes.length !== size || !count) throw new Error(`pocket/damage.js can't make sense of ${index.whose}`);
    return { count, bytes, whose: index.whose, pieces, index };
  });
  if (found.length < 2) throw new Error('pocket/damage.js finds no home in the storage');
  return found.sort((a, b) => a.count - b.count);
}

// The next save goes over the oldest text. When the store runs out of pages, it moves what still counts to a fresh one and
// writes on there. So the oldest text lies on a fresh page here, and behind it a new one without its index. This way the size
// of a home hardly matters.
function halfway(saves) {
  const { bytes, pieces, index } = homes(saves)[0], span = 1 + Math.ceil(bytes.length / ENTRY);
  if (2 * span + 1 > ENTRIES) {
    throw new Error(`a home takes ${bytes.length} bytes now, and two of them don't fit on one page. `
      + 'Then the store\'s fault can\'t hit it like this, and halfway() in pocket/damage.js has to be thought through again');
  }
  const { used, empty, next } = pagesOf(saves), fresh = empty[0];
  for (const page of used) if (page.readUInt32LE(0) === ACTIVE) page.writeUInt32LE(FULL, 0);
  begin(fresh, ACTIVE, next, used[0][8]);

  const seal = (e) => e.writeUInt32LE(sum(e.subarray(0, 4), e.subarray(8, 32)), 4);
  const write = (n, piece) => {
    const about = entry(fresh, n);
    pieces[0].e.copy(about);
    about[2] = span;
    about[3] = piece;
    about.writeUInt16LE(bytes.length, 24);
    about.writeUInt32LE(sum(bytes), 28);
    seal(about);
    bytes.copy(fresh, 64 + (n + 1) * ENTRY);
  };
  write(0, pieces[0].piece);
  index.e.copy(entry(fresh, span));
  entry(fresh, span)[28] = 1; // it is in one piece now
  seal(entry(fresh, span));
  write(span + 1, pieces[0].piece ^ 0x80); // this bit tells the two versions of a text apart
  setMarks(fresh, 0, 2 * span + 1, WRITTEN);
  for (const item of [...pieces, index]) setMarks(item.page, item.n, item.span, ERASED);
}

function flipped(saves) {
  const { page, n } = homes(saves).filter((text) => text.whose.endsWith('home-a')).pop().pieces[0];
  entry(page, n + 2)[7] ^= 1;
}

function full(saves) {
  const { used, empty, next } = pagesOf(saves);
  empty.forEach((page, i) => begin(page, FULL, next + i, used[0][8]));
}

module.exports = { halfway, flipped, full };
