// Tries the web version in the iPhone's Safari, in Apple's simulator, and writes down what it finds.
//
//   node tests/engine/web/build.js
//   node tests/engine/web/iphone/measure.js "iPhone 16e" 18.5 [minutes]    on a Mac with Xcode
//   node tests/engine/web/iphone/measure.js stand-in                       here, in a hidden Edge
//
// GitHub's Mac runs it: .github/workflows/iphone.yml. A minute there is dear, so it stops by itself after
// `minutes` (12), one part that fails doesn't keep the others from running, and everything it saw lands
// in build/iphone/: result.txt, notes.json with all that the page reported, the logs and the pictures.
//
// The page is the one players would get, with listen.js and report.js put in front of it.
'use strict';
const fs = require('fs');
const path = require('path');
const host = require('../host.js');

const [name = 'stand-in', system, minutes = 12] = process.argv.slice(2);
const root = path.join(__dirname, '..', '..', '..', '..');
const site = path.join(root, 'build', 'web-compat');
const folder = path.join(root, 'build', 'iphone');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const began = Date.now();
const written = [];
const say = (...a) => {
  const line = `${((Date.now() - began) / 1000).toFixed(0).padStart(4)} s  ${a.join(' ')}`;
  written.push(line);
  console.log(line);
};
const s = (ms) => (ms / 1000).toFixed(2) + ' s';

// ---- The web host, and the line to the page ----

const loads = []; // each time the page was loaded: { load, at, notes }
const hungry = {}; // a page that waits for its next order
let orders = 0;
let asked = []; // the files that the browser fetched
const scripts = [path.join(__dirname, '..', 'listen.js'), path.join(__dirname, 'report.js')].map((f) => fs.readFileSync(f, 'utf8'));
const extra = {
  page: (text) => text.replace('<head>', () => '<head>' + scripts.map((js) => `<script>${js}</script>`).join('')),
  more(ask, answer) {
    const [what, load] = ask.url.split('?');
    if (what === '/report') {
      let text = '';
      ask.on('data', (d) => { text += d; });
      ask.on('end', () => {
        let one = loads.find((l) => l.load === load);
        if (!one) loads.push(one = { load, at: Date.now(), notes: [] });
        one.notes.push(...JSON.parse(text));
        answer.end();
      });
      return true;
    }
    if (what === '/orders') {
      const nothing = setTimeout(() => { delete hungry[load]; answer.end('{}'); }, 10000);
      hungry[load] = (order) => { clearTimeout(nothing); delete hungry[load]; answer.end(JSON.stringify(order)); };
      return true;
    }
    asked.push(ask.url);
    return false;
  },
};
const server = host(site, extra);
const slow = host(site, { ...extra, speed: 9 });

let page; // the load that is in front now
async function until(what, seconds, look) {
  for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(25)) {
    const found = look();
    if (found) return found;
  }
  throw new Error(`${what}: not within ${seconds} s`);
}
async function run(js, seconds = 30) {
  const id = ++orders, { load, notes } = page;
  (await until('the page asks for an order', seconds, () => hungry[load]))({ id, js });
  const [, , answer] = await until('the page answers', seconds, () => notes.find((n) => n[1] === 'answer' && n[2].id === id));
  if (answer.problem) throw new Error('in the page: ' + answer.problem);
  return answer.value;
}
const printed = (start, after = 0) => page.notes.filter((n) => n[1] === 'log' && n[0] >= after && n[2].startsWith(start));
// Waits for the page to be loaded anew, and for the game in it to be ready.
async function fresh(before, seconds) {
  page = await until('the page opens', seconds, () => loads.slice(before).reverse().find((l) => !l.notes[0][2].hidden));
  return (await until('the game is ready', seconds, () => printed('[ready]')[0]));
}

// ---- What the test does with the phone ----

let phone, screen;
const shift = {}; // where the page starts on the screen, for each way to hold the phone
let side = 'up';
const LOOK = `const c = document.getElementById('canvas'), r = c.getBoundingClientRect(), v = visualViewport, p = document.createElement('div');
  p.style.cssText = 'position:fixed;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  document.body.append(p);
  const g = getComputedStyle(p), safe = [g.paddingTop, g.paddingRight, g.paddingBottom, g.paddingLeft].map(parseFloat).join(' ');
  p.remove();
  return { page: innerWidth + 'x' + innerHeight, canvas: r.width + 'x' + r.height + ' at ' + r.x + ',' + r.y, pixels: c.width + 'x' + c.height, sharp: devicePixelRatio,
    'kept clear (top right bottom left)': safe, zoom: v.scale, moved: [scrollX, scrollY, v.offsetLeft, v.offsetTop].join(' ') }`;
const SOUND = `return test.context ? test.context.state : 'none yet'`;
// Counts the pieces of the text line at the top: letters that stand apart.
const TEXT = `const c = document.getElementById('canvas'), k = document.createElement('canvas');
  k.width = c.width; k.height = Math.floor(Math.min(c.width, c.height) / 24 * 2.5);
  const p = k.getContext('2d');
  await new Promise((r) => requestAnimationFrame(() => { p.drawImage(c, 0, 0); r(); }));
  const d = p.getImageData(0, 0, k.width, k.height).data;
  let pieces = 0, was = false;
  for (let x = 0; x < k.width; x++) {
    let ink = false;
    for (let y = 0; y < k.height && !ink; y++) ink = d[(y * k.width + x) * 4] < 130 && d[(y * k.width + x) * 4 + 3] > 200;
    if (ink && !was) pieces++;
    was = ink;
  }
  return pieces`;
const picture = async (what) => { try { await phone.picture(path.join(folder, what + '.png')); } catch (e) { say('no picture:', e.message.slice(0, 300)); } };

// Taps a place on the page and tells what the page felt. The first tap finds out where the page starts.
async function tapAt(x, y) {
  const [left, top] = shift[side] || [0, 55];
  const seen = page.notes.length;
  await phone.tap(x + left, y + top);
  const felt = await until('the page feels the tap', 15, () => page.notes.slice(seen).find((n) => n[1] === 'touch' && n[2].type === 'touchend' && n[2].real));
  shift[side] = [left + x - felt[2].x, top + y - felt[2].y];
  return felt;
}
// Taps the pet, which sits in the middle, a little below the half. The times count from the end of the touch.
async function tapPet(what) {
  const [x, y] = await run('return [innerWidth / 2, innerHeight * 0.66]');
  const [at, , felt] = await tapAt(x, y);
  await wait(1500);
  const lines = page.notes.filter((n) => n[1] === 'log' && n[0] >= at - 300 && /^\[(pat|sound|save)/.test(n[2])).map((n) => `${n[2]} (${n[0] - at} ms)`);
  const loud = (await run('return test.loud')).filter((l) => l[0] > at - 300);
  say(`${what}:`, lines.join(', ') || 'NO PAT', '| heard:', loud.length ? `from ${Math.round(loud[0][0] - at)} ms, peak ${Math.max(...loud.map((l) => l[1])).toFixed(2)}` : 'NOTHING',
    `| sound is ${await run(SOUND)} | felt at ${Math.round(felt.x)},${Math.round(felt.y)}, meant ${Math.round(x)},${Math.round(y)}`);
  return at;
}
const kept = () => +printed('[ready]')[0][2].match(/\d+/)[0];
const pats = () => { const l = printed('[pat]'); return l.length ? +l[l.length - 1][2].match(/\d+/)[0] : kept(); };
async function reload() {
  const before = loads.length;
  await run('setTimeout(() => location.reload(), 100)');
  return fresh(before, 90);
}
const url = () => `http://localhost:${server.address().port}/`;

const parts = {
  async start() {
    const before = loads.length;
    await phone.open(url());
    const ready = await fresh(before, 200);
    say('ready after', s(ready[0]), '- the page\'s first line ran after', s(page.notes[0][0]), '-', ready[2], '|', phone.load());
    say('files asked for:', asked.join(' '));
    screen = await phone.front();
    say('browser:', page.notes[0][2].browser, '| screen', screen.w + 'x' + screen.h);
    say('graphics:', await run(`const g = document.createElement('canvas').getContext('webgl'), i = g.getExtension('WEBGL_debug_renderer_info'); return i ? g.getParameter(i.UNMASKED_RENDERER_WEBGL) : g.getParameter(g.RENDERER)`));
    say('looks:', JSON.stringify(await run(LOOK)));
    await picture('1-first-visit');
  },

  // Touches made up by a script look the same to the game, but must not bring the sound to life.
  // Then a real one on the same page has to.
  async blocked() {
    say('before any tap: sound is', await run(SOUND));
    say('a new sound, asked for without a tap:', await run(`const c = new AudioContext(); await Promise.race([c.resume().catch(() => {}), new Promise((r) => setTimeout(r, 1500))]); return c.state`));
    const at = await run(`const c = document.getElementById('canvas'), t = new Touch({ identifier: 1, target: c, clientX: innerWidth / 2, clientY: innerHeight * 0.66 }), at = performance.now();
      const send = (type, on) => c.dispatchEvent(new TouchEvent(type, { bubbles: true, cancelable: true, touches: on, targetTouches: on, changedTouches: [t] }));
      send('touchstart', [t]); await new Promise((r) => setTimeout(r, 80)); send('touchend', []);
      await new Promise((r) => setTimeout(r, 1500)); return at`);
    say('a made-up tap:', page.notes.filter((n) => n[1] === 'log' && n[0] >= at).map((n) => n[2]).join(', ') || 'NO PAT', '| heard:', (await run('return test.loud')).length ? 'SOMETHING' : 'nothing', '| sound is', await run(SOUND));
    await tapPet('a real tap after it');
  },

  async taps() {
    const had = pats();
    asked = [];
    const ready = await reload();
    say('after a reload: ready after', s(ready[0]), '-', kept() === had ? 'kept' : 'LOST', `${kept()} of ${had} | sound is`, await run(SOUND), '|', phone.load(), '| files asked for:', asked.join(' '));
    await wait(1000);
    for (const n of ['first', 'second', 'third']) await tapPet(`the ${n} tap`);
    await picture('2-upright');
    say('letters in the top line:', await run(TEXT));
    const speed = await until('the speed', 60, () => printed('[frames]')[0]).catch(() => null);
    say(speed ? speed[2] : 'no word about the speed', '|', phone.load());
  },

  // A player strokes the pet, and taps it fast. Neither may push the page around or zoom it.
  async stroking() {
    const [left, top] = shift.up, x = screen.w / 2, seen = page.notes.length;
    for (const [from, to] of [[300, 500], [500, 200]]) await phone.stroke(x + left, from + top, x + left, to + top);
    await phone.twice(x + left, 300 + top);
    await wait(1000);
    const moved = page.notes.slice(seen).filter((n) => n[1] === 'moved').map((n) => JSON.stringify(n[2]));
    say('stroked down, up and tapped twice: the page', moved.length ? 'MOVED ' + [...new Set(moved)].join(' ') : 'stayed', '|', JSON.stringify(await run(LOOK)));
    await picture('3-after-stroking');
  },

  async turned() {
    for (const [to, wide] of [['left', true], ['right', true], ['up', false]]) {
      await phone.turn(to);
      side = to;
      const from = Date.now();
      for (;;) {
        if (await run('return innerWidth > innerHeight') === wide) break;
        if (Date.now() - from > 15000) throw new Error('the page did not turn');
        await wait(300);
      }
      await wait(1500);
      say(`held ${to}:`, JSON.stringify(await run(LOOK)));
      await tapPet('a tap there');
      await picture('4-held-' + to);
      say('letters in the top line:', await run(TEXT));
    }
  },

  // To the home screen and back, as after a message or a call.
  async away() {
    await phone.home();
    await wait(4000);
    await phone.front();
    await wait(1500);
    say('back from the home screen: sound is', await run(SOUND), '|', page.notes.filter((n) => n[1] === 'visible').map((n) => (n[2] ? 'shown' : 'hidden')).join(', ') || 'the page noticed nothing');
    await tapPet('a tap then');
    // The game's own page puts the sound to sleep while nobody sees it, and asks Safari to keep its saves.
    say('sound put to sleep and woken without a tap:', await run(`await test.context.suspend(); const was = test.context.state; await Promise.race([test.context.resume(), new Promise((r) => setTimeout(r, 1500))]); return was + ', then ' + test.context.state`),
      '| asked to keep the saves for good, Safari says', await run('return navigator.storage && navigator.storage.persist ? await navigator.storage.persist() : "it can\'t"'));
  },

  // What the console says from the start of the page to the second tap. That nothing of the browser's
  // own is there only counts if the complaint provoked at the end is.
  async console() {
    const enough = await phone.listen(url());
    await reload();
    for (const n of ['first', 'second']) await tapPet(`the ${n} tap`);
    await run(`document.createElement('canvas').getContext('webgl').enable(0x1234)`);
    await wait(2000);
    const lines = await enough();
    // Neither what the game prints, nor the test's own line to its host, which a reload cuts off.
    const own = lines.filter((l) => !/: \[(ready|pat|sound|save|frames|size)\b|\/(report|orders)\?/.test(l));
    say(`console: ${lines.length} lines, the start of the game is`, /\[ready\]/.test(lines.join()) ? 'among them' : 'NOT SEEN', ', the provoked complaint is', /INVALID_ENUM/.test(lines.join()) ? 'among them' : 'NOT SEEN',
      '| not printed by the game:', own.map((l) => '\n          ' + l).join('') || 'none');
  },

  async letters() {
    const found = await run(`return (${fs.readFileSync(path.join(__dirname, 'letters.js'), 'utf8').replace(/^\/\/.*\n/gm, '')})(test.real)`, 60);
    say('letters without LÖVE:', Object.entries(found).map(([how, n]) => `\n          ${how}: ${n}`).join(''));
  },

  // The first visit over a phone's ordinary line, 9 megabits a second, from an address that Safari has
  // never seen, so that nothing is kept from before.
  async slow() {
    const before = loads.length;
    asked = [];
    await phone.open(`http://localhost:${slow.address().port}/`);
    const ready = await fresh(before, 120);
    await wait(1000);
    say('first visit at 9 Mbit/s: ready after', s(ready[0]), '| files asked for:', asked.join(' '), '|', phone.load());
    say('files:', (await run(`return performance.getEntriesByType('resource').filter((e) => !/report|orders/.test(e.name)).map((e) => e.name.split('/').pop() + ' ' + (e.startTime / 1000).toFixed(1) + '-' + (e.responseEnd / 1000).toFixed(1) + ' s')`)).join(', '));
    const back = loads.length;
    await phone.open(url());
    await fresh(back, 60);
  },

  // Safari is ended about a second after a tap, without a goodbye. The tap after that is the cleanest
  // first tap: nobody has touched anything in this Safari, while a reload may keep the permission.
  async killed() {
    await tapPet('one more tap');
    const had = pats(), before = loads.length;
    say('Safari ended,', await phone.kill(), 'programs');
    await wait(3000);
    await phone.open(url());
    const ready = await fresh(before, 120);
    await phone.front();
    say('Safari again: ready after', s(ready[0]), '-', kept() === had ? 'kept' : 'LOST', `${kept()} of ${had} | sound is`, await run(SOUND));
    for (const n of ['first', 'second']) await tapPet(`the ${n} tap`);
    await picture('5-after-ending-safari');
    say('letters in the top line:', await run(TEXT));
  },
};

function finish(code) {
  const wrong = loads.flatMap((l, i) => l.notes.filter((n) => ['error', 'warn'].includes(n[1])).map((n) => `\n          load ${i + 1}, ${s(n[0])}, ${n[1]}: ${n[2]}`));
  say('errors and warnings that the page itself noticed, in all', loads.length, 'loads:', wrong.join('') || 'none');
  fs.writeFileSync(path.join(folder, 'result.txt'), written.join('\n') + '\n');
  fs.writeFileSync(path.join(folder, 'notes.json'), JSON.stringify(loads, null, 1));
  process.exit(code);
}

(async () => {
  fs.mkdirSync(folder, { recursive: true });
  for (const one of [server, slow]) await new Promise((r) => one.listen(0, r));
  // Reached in any case, also when something hangs.
  setTimeout(async () => {
    say(`STOPPED after ${minutes} minutes`);
    await Promise.race([phone && phone.stop(), wait(20000)]).catch(() => {});
    finish(1);
  }, minutes * 60000);
  phone = name === 'stand-in' ? await require('./stand-in.js')(folder) : await require('./simulator.js')(name, system, folder, say);
  let failed = 0;
  try {
    await phone.start();
    for (const [what, part] of Object.entries(parts)) {
      say(`---- ${what}`);
      try { await part(); } catch (e) {
        failed++;
        say('FAILED:', e.message);
        await picture('failed-' + what);
        await phone.tree().then((t) => fs.writeFileSync(path.join(folder, `failed-${what}.txt`), t), () => {});
        if (what === 'start') break; // nothing else can work
      }
    }
  } catch (e) { failed++; say('FAILED:', e.message); }
  await phone.stop();
  finish(failed ? 1 : 0);
})();
