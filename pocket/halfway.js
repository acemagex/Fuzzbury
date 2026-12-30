// Sets the storage of an emulated board back into the middle of its last save, as if the power had gone right there.
//
// Espressif's store (NVS) writes a text first and then its index, and only then marks the old two as erased. If the power
// goes between text and index, v6.1.1 forgets the old text and the new one: github.com/espressif/esp-idf/issues/19212.
// That moment is so short that 5 of 1,000 power cuts hit it, so waiting for luck would test nothing.
//
// The store never writes over anything on a page, so what is marked as erased is still there and can be marked back.
'use strict';
const fs = require('fs');

const SAVES = 0xfc0000, SIZE = 0x40000, PAGE = 4096; // pocket/partitions.csv
const ACTIVE = 0xfffffffe, ENTRIES = 126;
const ERASED = 0, WRITTEN = 2, FREE = 3;
const TEXT = 0x42, INDEX = 0x48;

// True when it could be done. The last save has to be a new version of a text on the same page; else save once more.
function halfway(flash) {
  const file = fs.openSync(flash, 'r+'), all = Buffer.alloc(SIZE);
  try {
    fs.readSync(file, all, 0, SIZE, SAVES);
    let page = null;
    for (let at = 0; at < SIZE; at += PAGE) if (all.readUInt32LE(at) === ACTIVE) page = all.subarray(at, at + PAGE);
    if (!page) return false;

    const mark = (n) => page[32 + (n >> 2)] >> (n % 4 * 2) & 3;
    const setMark = (n, to) => { page[32 + (n >> 2)] = page[32 + (n >> 2)] & ~(3 << (n % 4 * 2)) | to << (n % 4 * 2); };
    const entry = (n) => page.subarray(64 + n * 32, 96 + n * 32);
    const items = [];
    for (let n = 0; n < ENTRIES && mark(n) !== FREE;) {
      const e = entry(n), span = e[2] || 1;
      items.push({ n, span, type: e[1], state: mark(n), whose: `${e[0]} ${e.toString('latin1', 8, 24)}` });
      n += span;
    }

    const index = items.pop(), text = items.pop();
    if (!text || index.type !== INDEX || index.state !== WRITTEN || text.type !== TEXT || text.whose !== index.whose) return false;
    const before = items.findLastIndex((i) => i.type === TEXT && i.whose === text.whose);
    const old = items[before], itsIndex = items[before + 1];
    if (!old || old.state !== ERASED || !itsIndex || itsIndex.type !== INDEX || itsIndex.whose !== old.whose) return false;

    entry(index.n).fill(0xff);
    setMark(index.n, FREE);
    for (const { n, span } of [old, itsIndex]) for (let i = n; i < n + span; i++) setMark(i, WRITTEN);
    fs.writeSync(file, all, 0, SIZE, SAVES);
    return true;
  } finally {
    fs.closeSync(file);
  }
}

module.exports = { halfway };
