// A stand-in for the iPhone, for rehearsing app.js on any PC that has LÖVE: the real game, its main.lua too, which is
// told that it runs on an iPhone. It draws nothing, and nothing of Apple's is in it. app-stand-in.lua is its other half.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawn, spawnSync } = require('child_process');
const { root, build, lovec, stage } = require('../../../tools/game.js');
const { hangs } = require('./machine.js');

// How a start can go wrong (HANGS, see app.js): the system's first line comes or doesn't, and the program stays or ends.
const LINE = `console.log('Fuzzbury[1:1] a line of the system, before the game')`, STAYS = 'setInterval(() => {}, 1000)';
const TROUBLE = { silent: STAYS, stuck: `${LINE}; ${STAYS}`, gone: LINE };

const GLASS = { iPhone: { w: 402, h: 874, sharp: 3, free: '62 34 62 20' }, iPad: { w: 820, h: 1180, sharp: 2, free: '24 20 0 20' } };

module.exports = (kind, folder, follow) => {
  const { w, h, sharp, free } = GLASS[kind];
  const data = path.join(folder, 'stand-in-' + kind), orders = path.join(data, 'orders.txt'), saves = path.join(data, 'LOVE', 'fuzzbury');
  const program = path.join(build, 'game-stand-in');
  const trouble = hangs();
  let child, held = 'up';
  const order = (...words) => { fs.appendFileSync(orders, words.join(' ') + '\n'); return new Promise((r) => setTimeout(r, 60)); };
  return {
    name: 'a stand-in for an ' + kind,
    async start() {
      const packed = spawnSync(process.execPath, [path.join(root, 'tools', 'art.js'), 'pack'], { cwd: root, encoding: 'utf8' });
      if (packed.status !== 0) throw new Error(packed.stderr);
      stage(program, undefined, [
        ['main.lua', path.join(__dirname, 'app-stand-in.lua')], ['love2d/main.lua', path.join(root, 'love2d', 'main.lua')],
        ['conf.lua', path.join(root, 'tests', 'game', 'conf.lua')], ['tests/stand_ins.lua', path.join(root, 'tests', 'game', 'stand_ins.lua')],
      ]);
    },
    async install() { fs.mkdirSync(path.join(saves, 'device'), { recursive: true }); }, // as tools/iphone/main.m does
    async uninstall() { fs.rmSync(data, { recursive: true, force: true }); },
    front: async () => ({ w, h }),
    saves: async () => saves,
    launch(hear) {
      if (!fs.existsSync(orders)) fs.writeFileSync(orders, '');
      const env = { ...process.env, APPDATA: data, STAND_IN: `${w} ${h} ${sharp} ${free}`, STAND_IN_ORDERS: orders, STAND_IN_HELD: held };
      const wrong = trouble();
      child = spawn(...(wrong ? [process.execPath, ['-e', TROUBLE[wrong]]] : [lovec(), [program]]), { env, windowsHide: true, stdio: ['ignore', 'pipe', 'pipe'] });
      return follow(child, hear);
    },
    pid: async () => child.pid,
    async end() { child.kill(); },
    tap: (x, y) => order('tap', x, y),
    turn: (side) => { held = side; return order('turn', side); },
    home: () => order('away'),
    open_icon: () => order('here'),
    back: () => order('here'),
    marks: async (what) => (path.basename(what) === 'device' ? 'excluded, says the stand-in' : ''),
    log: async () => 'the stand-in keeps none',
    async picture() { /* there is nothing to see */ },
    async stop() { if (child) child.kill(); },
  };
};
