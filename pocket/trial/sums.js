// Puts what the program counted (emulator.log) beside what the plug-in counted (sums.txt, from work.c), and
// calculates how long a real board would take.
//
//   node pocket/trial/sums.js <emulator.log> <sums.txt>
//
// The prices, in cycles of a processor at 240 MHz:
//   a step          1.4  measured on an ESP32-S3 by others: LVGL, 163,000 steps in 1.05 ms, less 27,000 cycles of
//                        waiting for code (github.com/samoylenkodmitry/Cranpose, pull request 1797)
//   from outside    91   for 32 bytes, or
//                   200  because what people measured on an ESP32-S3 with such a memory differs: 84 MB/s at most, 40 MB/s,
//                        38.7 MB/s when copying. All three are posts on esp32.com that only a web search told us: the
//                        forum asks for a bot check, so nobody here has read them. Hence a time from ... to ...
//   from storage    456  for 32 bytes at 80 MHz over two wires (DIO, what ESP-IDF sets up by itself): 8 + 12 + 4 + 128 clocks
//                   252  over four wires (QIO): 8 + 6 + 6 + 64 clocks
// So this is a calculation, and no measurement.
'use strict';
const fs = require('fs');

const STEP = 1.4, OUTSIDE = [91, 200], TWO_WIRES = 456, FOUR_WIRES = 252, MHZ = 240;
const WAYS = [
  // which caches, and the price of a line of code and of a line of data from the storage; "o" is one from outside
  { name: 'as ESP-IDF sets it up', chip: 'usual', code: () => TWO_WIRES, constants: () => TWO_WIRES, outside: (o) => o },
  { name: 'storage over four wires, largest caches', chip: 'largest', code: () => FOUR_WIRES, constants: () => FOUR_WIRES * 2, outside: (o) => o * 2 },
  { name: 'code copied into the memory outside, largest caches', chip: 'largest', code: (o) => o, constants: (o) => o * 2, outside: (o) => o * 2 },
];

const [log, sums] = process.argv.slice(2).map((f) => fs.readFileSync(f, 'latin1').split(/\r?\n/));
const counted = sums.filter((l) => l.startsWith('SUM ')).map((line) => {
  const words = line.split(' '), out = { usual: {}, largest: {} };
  let into = out;
  for (let i = 2; i < words.length; i++) {
    if (out[words[i]] && i > 2 && typeof out[words[i]] === 'object') { into = out[words[i]]; continue; }
    into[words[i]] = Number(words[++i]);
  }
  return out;
});

let at = 0;
for (const line of log.filter((l) => l.startsWith('WORK '))) {
  const alone = line.startsWith('WORK enlarging');
  const which = line.includes('| update |') ? 0 : 1;
  const sum = counted[at + which];
  console.log(line);
  if (!sum || !sum.times) { console.log('   (nothing counted from outside)'); continue; }
  const each = (n) => Math.round(n / sum.times);
  console.log(`   ${each(sum.steps)} steps of the processor, at most ${sum.most}; ${each(sum.data)} reads and writes`);
  for (const way of WAYS) {
    const m = sum[way.chip];
    const [from, to] = OUTSIDE.map((o) => sum.steps * STEP + m.code * way.code(o) + m.constants * way.constants(o) + (m.outside + m.written) * way.outside(o))
      .map((cycles) => (cycles / sum.times / MHZ / 1000).toFixed(2));
    console.log(`   ${way.name}: missed ${each(m.code)} code, ${each(m.constants)} constants, ${each(m.outside)} outside, ${each(m.written)} written back; CALCULATED ${from} to ${to} ms`);
  }
  if (alone || which === 1) at += 2;
}
