// What every platform shares may not know any of them (knowledge/technical/one-game.md). This finds LÖVE, another way to
// the outside or a platform's name in core/, game/ and content/. tools/check.js runs it too.
//
//   node tools/check-platforms.js
//
// The tests run the same files in a cage (tests/core/cage.lua), but only what they reach. This reads every line.
// Comments may name a platform: they say why something is as it is.
'use strict';
const fs = require('fs');
const path = require('path');

const root = path.dirname(__dirname);

// Ways to the outside, as names in the code. As words in a text they are harmless: a pet may love somebody.
const OUTSIDE = new Set(['love', 'jit', 'ffi', 'os', 'io', 'require', 'dofile', 'loadfile', 'package', 'debug', 'game', 'script', 'workspace']);
// Whoever asks for one of these should ask what can be done there instead: `can` in game/platform.lua.
const PLATFORMS = new Set(['love2d', 'lovejs', 'android', 'ios', 'iphone', 'ipad', 'windows', 'macos', 'linux', 'raspberry', 'steam', 'steamdeck',
  'web', 'browser', 'roblox', 'luau', 'esp', 'esp32', 'waveshare']);

const COMMENT_OR_TEXT = /--\[(=*)\[[\s\S]*?\]\1\]|--[^\n]*|"(?:[^"\\\n]|\\[\s\S])*"|'(?:[^'\\\n]|\\[\s\S])*'|\[(=*)\[[\s\S]*?\]\2\]/g;
const blank = (text) => text.replace(/[^\n]/g, ' ');

// Gives [{ line, name }]. With `texts` the names of platforms count inside of texts too.
function platformsIn(lua, texts) {
  const code = lua.replace(COMMENT_OR_TEXT, blank);
  let quoted = '', at = 0;
  for (const found of lua.matchAll(COMMENT_OR_TEXT)) {
    quoted += blank(lua.slice(at, found.index)) + (found[0].startsWith('--') ? blank(found[0]) : found[0]);
    at = found.index + found[0].length;
  }
  const names = [];
  const look = (where, wrong) => where.split('\n').forEach((line, i) => {
    for (const word of line.matchAll(/[A-Za-z_][A-Za-z_0-9]*/g)) {
      if (wrong(word[0], line.slice(0, word.index), line.slice(word.index + word[0].length))) names.push({ line: i + 1, name: word[0] });
    }
  });
  // on_android, isAndroid and ANDROID are all one.
  const platform = (word) => word.replace(/([a-z])([A-Z])/g, '$1_$2').toLowerCase().split('_').some((part) => PLATFORMS.has(part));
  // pet.love and { love = 1 } are the game's own.
  look(code, (word, before, after) => platform(word) || (OUTSIDE.has(word) && !/(^|[^.])[.:]\s*$/.test(before) && !/^\s*=(?!=)/.test(after)));
  if (texts) look(quoted, platform);
  return names;
}

function luaIn(folder) {
  return fs.readdirSync(path.join(root, folder), { recursive: true }).map((f) => `${folder}/${f.replace(/\\/g, '/')}`).filter((f) => f.endsWith('.lua'));
}

// Gives the problems.
function checkPlatforms() {
  const problems = [];
  const read = (file) => fs.readFileSync(path.join(root, file), 'utf8');
  // The words that the web page says itself are translated with all others, so there its name is allowed.
  const files = ['core', 'game', 'content'].flatMap(luaIn).filter((f) => !f.startsWith('content/words/'));
  for (const file of files) {
    for (const { line, name } of platformsIn(read(file), !file.startsWith('content/'))) {
      if (name === 'require' && file === 'core/init.lua') continue; // every platform lets core/ put itself together
      problems.push(`${file}:${line} says "${name}". What all platforms share may not know any of them: see game/platform.lua`);
    }
  }
  // A search that finds nothing proves nothing until it finds what is there.
  if (platformsIn(read('love2d/platform.lua'), true).length < 10) problems.push('tools/check-platforms.js no longer finds LÖVE where it is: love2d/platform.lua');
  console.log(`core/, game/ and content/ know no platform: ${files.length} files, ${problems.length} problem(s)`);
  return problems;
}

module.exports = { checkPlatforms, platformsIn };

if (require.main === module) {
  const problems = checkPlatforms();
  for (const p of problems) console.error('  - ' + p);
  process.exitCode = problems.length ? 1 : 0;
}
