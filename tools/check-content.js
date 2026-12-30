// What a new drawing or a new letter may not do, as far as only the tools can see it. tools/check.js runs this too.
//
//   node tools/check-content.js
//
// 1. Art that is too much for a pocket board
// 2. A letter with an accent that game/letters.lua doesn't know
//
// Whether every word, sound and sign is there, and whether each text fits its place, is checked in every Lua:
// tests/game/content.lua.
'use strict';
const fs = require('fs');
const path = require('path');

const root = path.dirname(__dirname);
const KB = 1024;

// A board has 16 MB of storage, of which 4 MB are set aside for the player with all that is in it, and it paints each
// picture anew, without a graphics chip. Today's largest drawings take less than a third of these bytes. The limits are
// guesses until a real board has run the game: if one is in the way of good art, measure and raise it.
const LIMITS = {
  // `bytes`: in the storage. `table`: the text of what the game knows about its frames, which takes about 3.5 times as
  // much memory while it is shown. `size`: pixels in width or height; the part of a room that every screen shows has 160.
  species: { bytes: 32 * KB, table: 8 * KB, size: 160 },
  things: { bytes: 8 * KB, table: 4 * KB, size: 240 },
  signs: { bytes: 1 * KB, table: 1 * KB, size: 32 },
  rooms: { bytes: 16 * KB, table: 8 * KB, size: 480 },
};
const ALL_TOGETHER = 2048 * KB;

// `made` is what pack() in tools/art-pack.js gives.
function tooMuch(made) {
  const problems = [];
  let all = 0;
  for (const [name, bytes] of made.files) if (name.startsWith('pocket/')) all += bytes.length;
  if (!all) return ['tools/check-content.js finds no drawings for the boards'];
  if (all > ALL_TOGETHER) problems.push(`art/ needs ${Math.ceil(all / KB)} KB on a pocket board; the limit is ${ALL_TOGETHER / KB}`);
  for (const [folder, limit] of Object.entries(LIMITS)) {
    for (const it of made.all[folder]) {
      const over = (what, is, most, unit) => { if (is > most) problems.push(`art/${folder}/${it.name}.txt is too much for a pocket board: ${what} ${is} ${unit}; the limit is ${most}`); };
      over('it takes', Math.ceil(made.files.get(`pocket/${folder}/${it.name}.bin`).length / KB), limit.bytes / KB, 'KB');
      over('the table of its frames takes', Math.ceil(made.files.get(`love/${folder}/${it.name}.lua`).length / KB), limit.table / KB, 'KB');
      for (const age of it.ages) over('it is', Math.max(age.w, age.h), limit.size, 'pixels wide or high');
    }
  }
  return problems;
}

// Every letter with an accent that a name may have (game/screens/name.lua) has to stand in game/letters.lua, behind the
// plain one and beside its capital. Unicode knows them all; a stroke isn't an accent there.
const FIRST = 0xc0, LAST = 0x23f;
const STROKES = { ø: 'o', ł: 'l', đ: 'd', ħ: 'h', ŧ: 't', ı: 'i' };
function unknownAccents(text) {
  const problems = [], known = new Map();
  for (const [, row] of text.matchAll(/^\s+(?:\.\. )?"([a-z][^"\\]*)"$/gm)) {
    for (const [, plain, marked] of row.matchAll(/([a-z])([^a-z]+)/g)) {
      const letters = [...marked];
      for (let i = 0; i < letters.length; i += 2) {
        const [small, capital] = [letters[i], letters[i + 1]];
        if (small !== capital && (!capital || capital.toLowerCase() !== small)) problems.push(`game/letters.lua: "${small}" and "${capital}" are no pair of a small letter and its capital`);
        known.set(small, plain).set(capital, plain);
      }
    }
  }
  if (known.size < 100) return ['tools/check-content.js no longer finds the accents in game/letters.lua'];
  for (let code = FIRST; code <= LAST; code++) {
    const letter = String.fromCodePoint(code), small = letter.toLowerCase();
    const plain = (STROKES[small] || small.normalize('NFD')[0]).toLowerCase();
    if (/^[a-z]$/.test(plain) && known.get(letter) !== plain) problems.push(`game/letters.lua doesn't know that "${letter}" is a "${plain}" with an accent`);
  }
  return problems;
}

// Gives the problems.
function checkContent(made) {
  const problems = [...tooMuch(made), ...unknownAccents(fs.readFileSync(path.join(root, 'game', 'letters.lua'), 'utf8'))];
  console.log(`art/ is small enough for a pocket board, and every accent is known: ${problems.length} problem(s)`);
  return problems;
}

module.exports = { checkContent };

if (require.main === module) {
  const made = require('./art-pack.js').pack();
  const problems = made.problems.length ? made.problems : checkContent(made);
  for (const p of problems) console.error('  - ' + p);
  process.exitCode = problems.length ? 1 : 0;
}
