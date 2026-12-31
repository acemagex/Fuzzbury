// Tries what pocket/build.sh made, on emulated boards. For GitHub's machine: .github/workflows/pocket.yml starts it.
//
//   node pocket/try.js 1.8 1.75        both at the same time; needs FUZZBURY_LUA55, and Espressif's emulator as QEMU
//
// 1. pocket/tests.lua: the small test for a platform's part, all sounds, and the day of tests/game/day.lua. Its lines have to
//    be the ones that a PC tells. The pictures of its scenes go into build/pocket/day/.
// 2. The finished player, by finger alone: somebody adopts a pet and cares for it, the power goes in the middle of saving,
//    the storage is damaged, a newer program is installed, and each time the pet has to be there again.
//
// Everything that a board says is in build/pocket/<board>-*.log.
'use strict';
const crypto = require('crypto');
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const { build } = require('../tools/game.js');
const { testLuas } = require('../tools/test-luas.js');
const { album } = require('./picture.js');
const damage = require('./damage.js');

const OUT = path.join(build, 'pocket');
const FLASH = 16 * 1024 * 1024;
const SAVES = 0xfc0000; // pocket/partitions.csv; they go up to the end
const CUTS = 24;
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const BROKEN = /^(LUA STOPPED|board\.c has no|DISK .*can't be read|abort\(\)|assert failed|Guru Meditation|Rebooting)/;

// Writes a program into the storage from address 0 on, as one does with a real board. Nothing behind its end changes. A
// new board isn't empty: its maker's program was there before, so the storage is full of noise.
function install(program, flash) {
  if (!fs.existsSync(flash)) fs.writeFileSync(flash, crypto.randomBytes(FLASH));
  const file = fs.openSync(flash, 'r+');
  fs.writeSync(file, fs.readFileSync(path.join(OUT, program)), 0, undefined, 0);
  fs.closeSync(file);
}

// An emulated board that is switched on. `log` gets all that it says.
function switchOn(flash, log) {
  const lines = [], waiting = [];
  const child = spawn(process.env.QEMU, ['-M', 'esp32s3', '-m', '8M', '-global', 'driver=ssi_psram,property=is_octal,value=true',
    '-global', 'driver=timer.esp32s3.timg,property=wdt_disable,value=true',
    '-drive', `file=${flash},if=mtd,format=raw`, '-display', 'none', '-monitor', 'none', '-serial', 'stdio']);
  const board = { off: false };
  const over = new Promise((r) => {
    child.on('close', () => { board.off = true; r(); });
    child.on('error', (e) => { console.error(e.message); board.off = true; r(); });
  });
  let rest = '';
  const look = () => {
    for (let i = waiting.length - 1; i >= 0; i--) {
      const at = lines.findIndex((line, n) => n >= waiting[i].from && waiting[i].wanted.test(line));
      if (at >= 0) waiting.splice(i, 1)[0].found(at);
    }
  };
  child.stdout.setEncoding('latin1').on('data', (data) => {
    fs.appendFileSync(log, data);
    const all = (rest + data).split(/\r?\n/);
    rest = all.pop();
    lines.push(...all);
    look();
  });
  child.stderr.setEncoding('latin1').on('data', (data) => fs.appendFileSync(log, data));
  board.heard = 0; // so many lines have been listened to
  board.say = (text) => child.stdin.write(text + '\n');
  // Listens on until a line fits, and gives it. An error of the player's own ends it at once.
  board.hear = async (wanted, seconds) => {
    let late;
    const from = board.heard;
    const at = await Promise.race([
      new Promise((found) => { waiting.push({ from, wanted: new RegExp(`${wanted.source}|${BROKEN.source}`), found }); look(); }),
      over.then(() => { throw new Error(`the board went off before it said ${wanted}`); }),
      new Promise((_, no) => { late = setTimeout(() => no(new Error(`the board didn't say ${wanted} within ${seconds} s`)), seconds * 1000); }),
    ]).finally(() => clearTimeout(late));
    board.heard = at + 1;
    if (!wanted.test(lines[at])) throw new Error(`the player stopped: ${lines.slice(at, at + 12).join('\n    ')}`);
    return lines[at];
  };
  board.lines = lines;
  board.cutPower = async () => {
    child.kill('SIGKILL'); // at once, in the middle of whatever it does
    await over;
  };
  return board;
}

// The pictures in a log. A board that stopped in the middle of one has something more important to say.
function photos(log, folder, round) {
  try {
    return `${album(log, path.join(OUT, folder), round)} pictures`;
  } catch (e) {
    return e.message;
  }
}

// ---- 1. The tests on the board ----

async function tests(name, wanted, say) {
  const flash = path.join(OUT, `${name}-tests.flash`), log = path.join(OUT, `${name}-tests.log`);
  fs.rmSync(flash, { force: true });
  fs.rmSync(log, { force: true });
  install(`${name}-tests.bin`, flash);
  const board = switchOn(flash, log);
  try {
    await board.hear(/^TESTS over$/, 25 * 60);
  } finally {
    await board.cutPower();
    fs.rmSync(flash);
    const text = fs.readFileSync(log, 'latin1');
    for (const line of text.split(/\r?\n/)) if (/^(PASSED|MEMORY|\s+RED)/.test(line)) say(line);
    say(photos(text, 'day'));
  }
  const told = board.lines.filter((l) => l.startsWith('story: ')).map((l) => l.slice(7));
  const at = wanted.findIndex((line, i) => line !== told[i]);
  if (at >= 0 || told.length > wanted.length) throw new Error(`it goes another way than on a PC:\n    ${wanted[at] || '(no more)'}\n    ${told[at] || told[wanted.length] || '(no more)'}`);
  if (!told.length) throw new Error('nobody told of the day');
  say(`the same ${told.length} lines as on a PC`);
}

// ---- 2. The player, by finger ----

async function player(name, say) {
  const flash = path.join(OUT, `${name}-player.flash`), log = path.join(OUT, `${name}-player.log`);
  fs.rmSync(flash, { force: true });
  fs.rmSync(log, { force: true });
  install(`${name}-emulator.bin`, flash);
  let board, spots = {};

  const start = async (home) => {
    board = switchOn(flash, log);
    const line = await board.hear(/^\[home\] /, 60);
    if (!line.startsWith(`[home] ${home}`)) throw new Error(`the home is "${line}" and not "${home}"`);
    await look();
    await board.hear(/^\[ready\] /, 60);
  };
  // Where a finger finds what is on the screen now.
  const look = async () => {
    const [, screen, list] = /^\[spots\] (\S+) (.*)$/.exec(await board.hear(/^\[spots\] /, 60));
    spots = Object.fromEntries(list.split(' ').map((spot) => spot.split('=')));
    return screen;
  };
  const down = (id) => {
    if (!spots[id]) throw new Error(`there is no ${id} on the screen, only ${Object.keys(spots).join(', ')}`);
    board.say(`down ${spots[id].replace(',', ' ')}`);
  };
  const tap = async (id) => {
    down(id);
    await wait(150);
    board.say('up');
  };
  const picture = async (what) => {
    await wait(1500);
    board.say(`picture player ${name}, ${what}`);
    await board.hear(/^PICTURE END$/, 60);
  };

  try {
    await start('new');
    await tap('adopt');
    await board.hear(/^\[deed\] adopt 0$/, 20);
    await board.hear(/^\[save\] 1$/, 20);
    if (await look() !== 'home') throw new Error('an adopted pet has to be at home');
    await picture('adopted');
    await tap('care');
    if (await look() !== 'care') throw new Error('the button "care" has to open the card');
    await picture('what it needs');
    await tap('feed');
    say(await board.hear(/^\[deed\] /, 20));
    await board.hear(/^\[save\] 2$/, 20);
    await look();

    // The power goes at the worst moment: each deed is said right before it is saved. The cuts are spread from there to a
    // little after the save. Afterwards the home has this deed or lacks it, and lacks no other.
    let saving = 0; // milliseconds that it took the last time
    const deed = async () => {
      await tap('pet');
      await board.hear(/^\[deed\] /, 20);
      const from = Date.now();
      const count = Number(/^\[save\] (\d+)$/.exec(await board.hear(/^\[save\] /, 20))[1]);
      saving = Date.now() - from;
      return count;
    };
    const cuts = { early: 0, late: 0 };
    for (let i = 0; i < CUTS; i++) {
      await board.cutPower();
      await start('fine');
      const count = await deed();
      await tap('pet');
      await board.hear(/^\[deed\] /, 20);
      await wait((saving * 1.5 + 20) * i / CUTS);
      await board.cutPower();
      await start('fine');
      const then = await deed();
      if (then !== count + 1 && then !== count + 2) throw new Error(`after a power cut the home has ${then - 1} deeds, and had ${count}`);
      cuts[then === count + 1 ? 'early' : 'late']++;
    }
    say(`the power went ${CUTS} times while a deed was being saved, which takes ${saving} ms here: ${cuts.early} times the home didn't have it afterwards, ${cuts.late} times it did. None was damaged`);
    if (!cuts.early || !cuts.late) throw new Error('no cut came in the middle of saving');

    // What luck wouldn't bring: damage.js does it to the storage while the power is off, each time from this same home.
    const had = await deed();
    await wait(200);
    await board.cutPower();
    const whole = fs.readFileSync(flash), wrong = [];
    const trial = async (what, harm, then) => {
      const all = Buffer.from(whole);
      try {
        harm(all.subarray(SAVES));
        fs.writeFileSync(flash, all);
        await then(all.subarray(SAVES));
        say(`${what}: fine`);
      } catch (e) {
        wrong.push(`${what}: ${e.message}`);
      }
      if (!board.off) await board.cutPower();
    };
    await trial('the power went between a text and its index', damage.halfway, async () => {
      await start('fine');
      const then = await deed();
      if (then !== had + 1) throw new Error(`${had} deeds became ${then - 1}`);
    });
    await trial('one text of the home is damaged', damage.flipped, async () => {
      await start('fine');
      const first = await deed(), second = await deed();
      if (first < had || second !== first + 1) throw new Error(`${had} deeds, and after two more ${second}`);
      await board.cutPower();
      await start('fine');
      if (await deed() !== second + 1) throw new Error('what was done afterwards is gone');
    });
    await trial('the storage can\'t be opened', damage.full, async (saves) => {
      await start('unread');
      await picture('a home that cannot be read');
      await board.cutPower();
      if (!fs.readFileSync(flash).subarray(SAVES).equals(saves)) throw new Error('something was written');
    });
    fs.writeFileSync(flash, whole);
    if (wrong.length) throw new Error(wrong.join('\n    '));

    await start('fine');
    const before = await deed();
    await wait(200);
    await board.cutPower();
    install(`${name}-emulator.bin`, flash);
    await start('fine');
    const after = await deed();
    if (after !== before + 1) throw new Error(`a newer program found an older home: ${before} deeds, then ${after}`);
    say(`the program was installed once more, and the home still has all its ${before} deeds`);
    await picture('after an update');
    if (!board.lines.includes('SPEAKER plays')) throw new Error('nothing came out of the speaker');
  } finally {
    if (board && !board.off) await board.cutPower();
    fs.rmSync(flash);
    say(photos(fs.readFileSync(log, 'latin1'), 'player', name === '1.75'));
  }
}

(async () => {
  const names = process.argv.slice(2);
  if (!names.length || !process.env.QEMU) throw new Error('node pocket/try.js <board> ..., with QEMU');
  const { problems, stories } = testLuas(['lua55']);
  if (problems.length) throw new Error(problems.join('\n'));
  let failed = 0;
  await Promise.all(names.map(async (name) => {
    // The lives of tests/core/story.lua, which only the first board plays, and the day on a screen of its size.
    const lives = name === '1.8' ? stories[0] : [];
    const day = stories[1].filter((l) => l.startsWith({ '1.8': 'board, ', '1.75': 'round, ' }[name]));
    for (const [what, run] of [
      ['tests', (say) => tests(name, [...lives, ...day], say)],
      ['player', (say) => player(name, say)],
    ]) {
      const said = [], began = Date.now();
      let wrong = '';
      await run((line) => said.push(line)).catch((e) => { wrong = e.message; failed++; });
      console.log(`===== ${name}, ${what}, ${((Date.now() - began) / 1000).toFixed(0)} s: ${wrong ? 'FAILED: ' + wrong : 'fine'}\n${said.join('\n')}`);
    }
  }));
  process.exitCode = failed ? 1 : 0;
})().catch((e) => { console.error('try: ' + e.message); process.exitCode = 1; });
