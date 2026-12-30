// Makes the sounds and the radio's tune as files, for the platforms that can't make them at their start as LÖVE does: a
// pocket board, Roblox. They come from the same lines in content/, by the same love2d/synth.lua, and never go into git.
//
//   node tools/sounds.js [folder]   into build/sounds/: coin.wav, voice-dog.wav, ... and music.wav
//
// The names are those that the game plays (`sound` in game/platform.lua). Each file is mono with 16 bits, the tune at 16,000
// samples a second and all others at 22,050. The tune's end goes on at its beginning. It needs one of the Luas that
// tools/test-luas.js knows, no matter which.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { root, build, program } = require('./game.js');
const { bundle, LUAS } = require('./test-luas.js');

const CODE = `
local loaded = {}
local function load_file(name)
  local path = string.gsub(name, "%.", "/") .. ".lua"
  if loaded[path] == nil then loaded[path] = assert((loadstring or load)(FUZZBURY_FILES[path], "@" .. path))() end
  return loaded[path]
end
load_file("tools.sounds").all(load_file, function(name, sound)
  print("[sound] " .. name .. " " .. string.format("%d %d", sound.rate, #sound.samples))
  local row = {}
  for i, sample in ipairs(sound.samples) do
    row[#row + 1] = string.format("%04x", sample % 65536)
    if #row == 1000 or i == #sound.samples then
      print(table.concat(row))
      row = {}
    end
  end
end)
print("[end]")
`;

function wav(rate, samples) {
  const head = Buffer.alloc(44);
  head.write('RIFF', 0);
  head.writeUInt32LE(36 + samples.length, 4);
  head.write('WAVEfmt ', 8);
  head.writeUInt32LE(16, 16);
  head.writeUInt16LE(1, 20); // plain numbers
  head.writeUInt16LE(1, 22); // one channel
  head.writeUInt32LE(rate, 24);
  head.writeUInt32LE(rate * 2, 28);
  head.writeUInt16LE(2, 32);
  head.writeUInt16LE(16, 34);
  head.write('data', 36);
  head.writeUInt32LE(samples.length, 40);
  return Buffer.concat([head, samples]);
}

// Gives a Map of names and files.
function makeSounds() {
  const lua = LUAS.find((l) => l.program() && fs.existsSync(l.program()));
  if (!lua) throw new Error('there is no Lua here: see tools/test-luas.js');
  const folder = path.join(root, 'local', 'temp', 'sounds-' + process.pid), file = path.join(folder, 'all.lua');
  fs.mkdirSync(folder, { recursive: true });
  let r;
  try {
    const files = program().filter(([name]) => name.startsWith('content/') || name === 'love2d/synth.lua');
    bundle(file, [...files, ['tools/sounds.lua', path.join(__dirname, 'sounds.lua')]], CODE);
    r = spawnSync(lua.program(), [...(lua.args || []), file], { cwd: root, encoding: 'utf8', windowsHide: true, timeout: 2 * 60 * 1000, maxBuffer: 1 << 28 });
  } finally {
    fs.rmSync(folder, { recursive: true, force: true });
  }
  if (r.error) throw r.error;
  const lines = (r.stdout || '').split(/\r?\n/).filter(Boolean), told = [];
  if (r.status !== 0 || lines.pop() !== '[end]') throw new Error(`the sounds could not be made on ${lua.name}: ${((r.stdout || '') + (r.stderr || '')).trim().slice(-600)}`);
  for (const line of lines) {
    const [, name, rate, count] = /^\[sound\] (\S+) (\d+) (\d+)$/.exec(line) || [];
    if (name) told.push({ name, rate: Number(rate), count: Number(count), rows: [] });
    else told[told.length - 1].rows.push(line);
  }
  return new Map(told.map(({ name, rate, count, rows }) => {
    const samples = Buffer.from(rows.join(''), 'hex').swap16(); // in the file the lowest byte comes first
    if (!count || samples.length !== count * 2) throw new Error(`${name} has ${samples.length / 2} samples instead of ${count}`);
    return [name, wav(rate, samples)];
  }));
}

module.exports = { makeSounds };

if (require.main === module) {
  try {
    const out = path.resolve(process.argv[2] || path.join(build, 'sounds')), made = makeSounds();
    if (!process.argv[2]) fs.rmSync(out, { recursive: true, force: true }); // so that nothing stays from a sound that is gone
    fs.mkdirSync(out, { recursive: true });
    let all = 0;
    for (const [name, bytes] of made) {
      fs.writeFileSync(path.join(out, name + '.wav'), bytes);
      console.log(`${(bytes.length / 1024).toFixed(1).padStart(8)} KB  ${name}.wav`);
      all += bytes.length;
    }
    console.log(`${(all / 1024).toFixed(1).padStart(8)} KB  all ${made.size}, in ${path.relative(process.cwd(), out)}`);
  } catch (e) {
    console.error('sounds: ' + e.message);
    process.exitCode = 1;
  }
}
