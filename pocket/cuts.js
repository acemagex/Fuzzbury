// ONLY FOR A WHILE, never on main: several hundred power cuts while the emulated board saves a home, in two ways.
//
//   node pocket/cuts.js <cuts for each board>
//
//   kill   the emulator is killed at once. What it was still writing into the storage's file may be lost, in any order
//   stop   the board's processor stops first, and the emulator finishes the writes that the board had ordered until then
//
// For each cut after which the home isn't "fine", the last 256 KB of the storage from right after the cut are kept.
'use strict';
const fs = require('fs');
const net = require('net');
const os = require('os');
const path = require('path');
const { install, switchOn, OUT } = require('./try.js');

const SAVES = 0xfc0000;
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

async function row(how, n, cuts) {
  const name = `${how}-${n}`, flash = path.join(OUT, `cuts-${name}.flash`), log = path.join(OUT, `cuts-${name}.log`);
  fs.rmSync(flash, { force: true });
  fs.rmSync(log, { force: true });
  install('1.8-emulator.bin', flash);
  const socket = path.join(os.tmpdir(), `monitor-${process.pid}-${name}`);
  let board, monitor, heard = '', spots = {}, saving = 40;

  const start = async () => {
    fs.rmSync(socket, { force: true });
    board = switchOn(flash, log, ['-monitor', `unix:${socket},server=on,wait=off`]);
    const home = (await board.hear(/^\[home\] /, 60)).slice(7).trim();
    const [, , list] = /^\[spots\] (\S+) (.*)$/.exec(await board.hear(/^\[spots\] /, 60));
    spots = Object.fromEntries(list.split(' ').map((spot) => spot.split('=')));
    await board.hear(/^\[ready\] /, 60);
    heard = '';
    monitor = net.connect(socket);
    monitor.setEncoding('latin1').on('data', (d) => { heard += d; }).on('error', () => {});
    while (!heard.includes('(qemu)')) await wait(1);
    return home;
  };
  const cut = async () => {
    if (how === 'stop') {
      heard = '';
      monitor.write('stop\n');
      while (!heard.includes('(qemu)')) await wait(0);
    }
    await board.cutPower();
    monitor.destroy();
  };
  const tap = async (id) => {
    board.say(`down ${spots[id].replace(',', ' ')}`);
    await wait(60);
    board.say('up');
    await board.hear(/^\[deed\] /, 20);
  };
  const saved = async () => Number(/^\[save\] (\d+)$/.exec(await board.hear(/^\[save\] /, 20))[1]);

  const sum = { how, cuts: 0, missing: 0, there: 0, bad: [] };
  try {
    await start();
    await tap('adopt');
    await saved();
    await board.hear(/^\[spots\] home /, 20);
    await wait(300);
    await cut();
    let home = await start(), before = 0;
    if (home !== 'fine') throw new Error('it begins with ' + home);
    for (let i = 0; i < cuts; i++) {
      await tap('pet');
      const from = Date.now();
      before = await saved();
      saving = Date.now() - from;
      await tap('pet');
      await wait(saving * (0.4 + 0.7 * (i % 25) / 25));
      await cut();
      const all = fs.openSync(flash, 'r'), storage = Buffer.alloc(0x40000);
      fs.readSync(all, storage, 0, storage.length, SAVES);
      fs.closeSync(all);
      home = await start();
      sum.cuts++;
      if (home !== 'fine') {
        sum.bad.push(`cut ${i}: ${home}`);
        fs.mkdirSync(path.join(OUT, 'cuts'), { recursive: true });
        fs.writeFileSync(path.join(OUT, 'cuts', `${name}-${i}-${home.split(' ')[0]}.bin`), storage);
      }
      await tap('pet');
      const then = await saved();
      if (then === before + 1) sum.missing++;
      else if (then === before + 2) sum.there++;
      else sum.bad.push(`cut ${i}: ${before} deeds before, ${then} then, home ${home}`);
      await wait(150);
    }
  } catch (e) {
    sum.bad.push(e.message);
  } finally {
    if (board && !board.off) await board.cutPower();
    fs.rmSync(flash, { force: true });
  }
  return sum;
}

(async () => {
  const cuts = Number(process.argv[2]);
  const all = await Promise.all(['kill', 'stop'].flatMap((how) => [1, 2].map((n) => row(how, n, cuts))));
  for (const sum of all) console.log(`${sum.how}: ${sum.cuts} cuts, ${sum.missing} times the deed was missing, ${sum.there} times it was there, not fine ${sum.bad.length} times\n  ${sum.bad.join('\n  ')}`);
})().catch((e) => { console.error(e); process.exitCode = 1; });
