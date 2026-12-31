// Plays the web page in a hidden, muted Edge shaped like a phone, and prints what it finds.
//
//   node tools/game.js web && node tests/game/web.js [compat|release] [case ...]
//
// play    adopts, feeds and strokes with a finger while listening inside the page; then the browser is killed
//         the way a phone ends an app, and a new one has to know the pet, also 12 hours later
// music   turns the radio on and listens to two whole rounds of the tune, the second with a busy processor
// parts   the first visit without the parts that come later: the game runs, and takes them once they come
// tabs    the same home in two tabs
// close   an older tab that never had a pet is closed, and another one tapped: the pet stays
// keys    an older tab hears no keys, and closing it changes nothing
// asleep  an older tab that never heard of the newer one, as on a phone that had put it to sleep
// unmarked the same, and the newer one can't leave a mark: what it has saved tells the older one
// memory  the player leaves the page and goes back to it, and the browser shows it again out of its memory
// leaves  the player leaves while the page is busy in the storage: the next page gets in all the same
// quick   the player taps quickly while the storage is busy: the only tab there is stays on, and has every deed
// cloud   what the game would send to a cloud: only what the browser has stored, also if it is killed right then
// swift   the player leaves or closes the page right after a deed: how soon is it safe?
// readonly the browser lets the page read its marks but not write them: the only tab there is isn't locked out
// nomarks the browser keeps no marks at all: an older tab still hears of the newer one, and brings nothing old back
// clock   the clock was a day ahead for one visit: later saves arrive all the same
// full    the browser refuses to store: the player hears of it, and it is made up for
// early   the page is left before its files have arrived: that deletes nothing
// waits   a start that stands still, at the storage or in the middle of a file, says so and gets in by itself; one that is
//         only slow says nothing
// 4g      a phone on ordinary mobile data: 9 Mbit/s, 165 ms, a processor slowed down 4 times; then a second visit
// slow    a cheap phone on bad mobile data: 1.6 Mbit/s, 300 ms, slowed down 6 times; then a second visit
// sizes   turns the running page from upright to wide, to 480x320 and to a desktop's size
//
// It ends with 1 if something is not as it has to be. Pictures land in build/web-pictures/. A real phone can
// still differ: the slowing-down is Edge's own, on a desktop's processor and graphics.
'use strict';
require('../hidden.js')();
const fs = require('fs');
const path = require('path');
const http = require('http');
const zlib = require('zlib');
const { spawn } = require('child_process');

const EDGE = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe'].find((f) => fs.existsSync(f));
const args = process.argv.slice(2);
const which = ['compat', 'release'].includes(args[0]) ? args.shift() : 'compat';
const root = path.join(__dirname, '..', '..');
const site = path.join(root, 'build', which === 'compat' ? 'web' : 'web-' + which);
const pictures = path.join(root, 'build', 'web-pictures');
const temp = path.join(root, 'local', 'temp'); // ours, not the PC's
const PHONE = { width: 390, height: 844, deviceScaleFactor: 3, mobile: true };
// Where things are on that phone, in art pixels: it shows 168x362 of them, 7 times as large (game/layout.lua).
const PLACES = { feed: [24, 338], play: [64, 338], nap: [104, 338], wash: [144, 338], adopt: [144, 338], other: [24, 338], pet: [84, 215], radio: [117, 129], settings: [155, 12], done: [122, 229] };
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm', '.png': 'image/png' };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

// Like a plain web host: files packed with gzip, kept by the browser for ten minutes.
const packed = {};
let halts = ''; // this file stops in the middle for 15 seconds, once
const server = http.createServer((ask, answer) => {
  const name = ask.url.split('?')[0].slice(1) || 'index.html';
  const file = path.join(site, name);
  if (!file.startsWith(site) || !fs.existsSync(file)) { answer.writeHead(404); return answer.end(); }
  packed[name] = packed[name] || zlib.gzipSync(fs.readFileSync(file));
  answer.writeHead(200, {
    'content-type': TYPES[path.extname(name)] || 'application/octet-stream', 'content-encoding': 'gzip',
    'content-length': packed[name].length, 'cache-control': 'max-age=600',
    // The two headers that the release build can't start without.
    ...(which === 'release' ? { 'cross-origin-opener-policy': 'same-origin', 'cross-origin-embedder-policy': 'require-corp' } : {}),
  });
  if (halts !== name) return answer.end(packed[name]);
  halts = '';
  const half = packed[name].length >> 1;
  answer.write(packed[name].subarray(0, half));
  setTimeout(() => answer.end(packed[name].subarray(half)), 15000);
});

// Runs in the page before anything else. Notes when each line was printed, and listens to what goes to
// the speakers (muting happens after that). The ear sits in the browser's sound thread, so it misses nothing
// while the page is busy: for every 1/40 s it gives the loudest value and how much of it was pure silence.
const EAR = `registerProcessor('ear', class extends AudioWorkletProcessor {
  constructor() { super(); this.n = 0; this.peak = 0; this.quiet = 0; this.silent = 0; }
  process([[left]]) {
    const some = Math.round(sampleRate * 0.003); // less than 3 ms on end is no silence
    for (let i = 0; i < 128; i++) {
      const v = left ? Math.abs(left[i]) : 0;
      if (v > this.peak) this.peak = v;
      this.quiet = v < 1e-5 ? this.quiet + 1 : 0;
      if (this.quiet === some) this.silent += some; else if (this.quiet > some) this.silent++;
    }
    if (++this.n === 9) {
      this.port.postMessage([currentTime * 1000, this.peak, this.silent / sampleRate * 1000]);
      this.n = this.peak = this.silent = 0;
    }
    return true;
  }
});`;
const LISTEN = `(() => {
  const t = window.test = { lines: [], heard: [], ahead: Infinity };
  const log = console.log;
  console.log = (...a) => { t.lines.push([performance.now(), a.join(' ')]); log(...a); };
  // Pictures that reach the graphics, and those with two bytes a point among them, which Safari garbles.
  t.pictures = t.garbled = 0;
  for (const name of ['texImage2D', 'texSubImage2D']) {
    const real = WebGLRenderingContext.prototype[name];
    WebGLRenderingContext.prototype[name] = function (...a) {
      t.pictures++;
      if (a[6] === this.LUMINANCE_ALPHA) t.garbled++;
      return real.apply(this, a);
    };
  }
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (to, ...more) {
    if (to instanceof AudioDestinationNode && !t.context) {
      const context = t.context = this.context;
      context.audioWorklet.addModule(URL.createObjectURL(new Blob([${JSON.stringify(EAR)}], { type: 'text/javascript' }))).then(() => {
        const ear = new AudioWorkletNode(context, 'ear');
        ear.port.onmessage = ({ data }) => {
          t.ahead = Math.min(t.ahead, performance.now() - data[0]); // the page's clock against the sound's
          t.heard.push(data);
        };
        connect.call(this, ear);
        connect.call(ear, context.destination);
      });
    }
    return connect.call(this, to, ...more);
  };
  // The longest piece of sound that was started, and how much silence it has of its own, in ms, played round and round.
  const start = AudioBufferSourceNode.prototype.start;
  AudioBufferSourceNode.prototype.start = function (...when) {
    if (this.buffer && (!t.tune || this.buffer.length > t.tune.length)) t.tune = this.buffer;
    return start.apply(this, when);
  };
  t.rests = () => {
    const data = t.tune.getChannelData(0), some = Math.round(t.tune.sampleRate * 0.003);
    let quiet = 0, silent = 0;
    for (const count of [false, true]) for (const v of data) {
      quiet = Math.abs(v) < 1e-5 ? quiet + 1 : 0;
      if (count) silent += quiet === some ? some : quiet > some ? 1 : 0;
    }
    return silent / t.tune.sampleRate * 1000;
  };
  // What was heard since a moment of the page's clock: [when, peak, silence].
  t.since = (at) => t.heard.map(([when, ...rest]) => [when + t.ahead, ...rest]).filter((h) => h[0] > at);
})();`;

let wrong = 0;
const running = new Set();
const s = (ms) => (ms / 1000).toFixed(2) + ' s';
const say = (...a) => console.log(' ', ...a);
const must = (fine, what) => { if (!fine) wrong++; say(fine ? 'ok   ' : 'WRONG', what); };

async function browser(profile) {
  const own = path.join(profile, 'temp'); // Edge leaves things in it, and they go with the profile
  fs.mkdirSync(own, { recursive: true });
  fs.rmSync(path.join(profile, 'DevToolsActivePort'), { force: true });
  const child = spawn(EDGE, ['--headless=new', '--mute-audio', '--disable-sync', '--disable-extensions', '--no-first-run', '--no-default-browser-check',
    '--autoplay-policy=document-user-activation-required', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'], { stdio: 'ignore', windowsHide: true, env: { ...process.env, TEMP: own, TMP: own } });
  running.add(child);
  const over = new Promise((r) => child.on('exit', () => { running.delete(child); r(); }));
  let port, pages;
  for (let i = 0; i < 60 && !(pages && pages.length); i++) {
    await wait(250);
    const open = path.join(profile, 'DevToolsActivePort');
    if (!fs.existsSync(open)) continue;
    port = fs.readFileSync(open, 'utf8').split('\n')[0];
    pages = await fetch(`http://127.0.0.1:${port}/json`).then((r) => r.json()).then((l) => l.filter((t) => t.type === 'page'), () => null);
  }
  if (!pages || !pages.length) { child.kill(); throw new Error('Edge did not open'); }
  const kill = async () => { child.kill(); await over; };
  const first = await tab(pages[0]);
  first.kill = kill;
  first.another = async () => tab(await fetch(`http://127.0.0.1:${port}/json/new?about:blank`, { method: 'PUT' }).then((r) => r.json()));
  return first;
}

async function tab(page) {
  const ws = new WebSocket(page.webSocketDebuggerUrl);
  await new Promise((r) => { ws.onopen = r; });
  let id = 0;
  const waiting = {}, errors = [];
  const b = { errors, bytes: 0 };
  ws.onmessage = (m) => {
    const got = JSON.parse(m.data), p = got.params;
    if (got.id) waiting[got.id](got);
    else if (got.method === 'Runtime.exceptionThrown') errors.push(p.exceptionDetails.exception ? p.exceptionDetails.exception.description : p.exceptionDetails.text);
    else if (got.method === 'Runtime.consoleAPICalled' && ['error', 'warning'].includes(p.type)) errors.push(p.type + ': ' + p.args.map((a) => a.value || a.description).join(' '));
    else if (got.method === 'Log.entryAdded' && p.entry.level !== 'info') errors.push(`${p.entry.level}: ${p.entry.text} ${p.entry.url || ''}`);
    else if (got.method === 'Network.loadingFinished') b.bytes += p.encodedDataLength;
  };
  // Edge never answers some questions about a tab that lies behind another one, hence the deadline.
  const send = b.send = (method, params = {}) => new Promise((r, no) => {
    const late = setTimeout(() => no(new Error(method + ' got no answer')), 60000);
    waiting[++id] = (got) => { clearTimeout(late); r(got); };
    ws.send(JSON.stringify({ id, method, params }));
  });
  b.front = () => send('Page.bringToFront');
  b.run = async (js) => {
    const { result, error } = await send('Runtime.evaluate', { expression: `(async () => { ${js} })()`, awaitPromise: true, returnByValue: true });
    if (error) throw new Error(error.message);
    if (result.exceptionDetails) throw new Error(result.exceptionDetails.exception.description);
    return result.result.value;
  };
  b.shape = (size) => send('Emulation.setDeviceMetricsOverride', size);
  b.picture = async (name) => {
    fs.mkdirSync(pictures, { recursive: true });
    fs.writeFileSync(path.join(pictures, name + '.png'), Buffer.from((await send('Page.captureScreenshot')).result.data, 'base64'));
  };
  b.now = () => b.run('return performance.now()');
  b.lines = async (since = 0) => ((await b.run('return window.test ? test.lines : []')) || []).filter((l) => l[0] > since);
  b.until = async (start, seconds, since = 0) => {
    for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(50)) {
      const line = (await b.lines(since)).find((l) => l[1].startsWith(start));
      if (line) return line;
    }
    await b.picture('stuck');
    throw new Error(`no "${start}" within ${seconds} s. Errors: ${errors.join(' | ') || 'none'}. Printed: ${(await b.lines()).slice(-8).map((l) => l[1]).join(' | ')}`);
  };
  b.visit = async (seconds, query = '') => {
    b.bytes = 0;
    await send('Page.navigate', { url: `http://localhost:${server.address().port}/${query}` });
    return b.until('[ready]', seconds);
  };
  b.touch = async (x, y) => {
    const at = await b.now();
    await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    await wait(80);
    await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    return at;
  };
  b.tap = (place) => b.touch((PLACES[place][0] * 7 - 3) / 3, (PLACES[place][1] * 7 - 1) / 3);
  // Taps, and gives what was printed and heard within `ms` after it.
  b.listen = async (place, ms) => {
    const at = await b.tap(place);
    await wait(ms);
    const loud = (await b.run(`return test.since(${at})`)).filter((h) => h[1] > 0.01);
    return {
      lines: (await b.lines(at)).map((l) => l[1]), first: loud.length ? Math.round(loud[0][0] - at) : null,
      peak: loud.length ? Math.max(...loud.map((h) => h[1])) : 0,
      deed: Math.round((((await b.lines(at)).find((l) => l[1].startsWith('[deed]')) || [])[0] || NaN) - at),
    };
  };
  // The browser always warns that sound waits for the first tap. That is how it should be.
  const real = () => errors.filter((e) => !e.includes('AudioContext was not allowed to start'));
  b.no_errors = () => must(!real().length, ['no errors', ...real()].join('\n        '));
  for (const domain of ['Runtime', 'Page', 'Network', 'Log']) await send(domain + '.enable');
  await b.shape(PHONE);
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  await send('Page.addScriptToEvaluateOnNewDocument', { source: LISTEN });
  return b;
}

// What lies in the browser's storage: each file of the game with its text.
const stored = (b) => b.run(`const { name } = (await indexedDB.databases()).find((d) => d.name.endsWith('/love')); return await new Promise((r) => { const o = indexedDB.open(name); o.onsuccess = () => {
  const files = {}; o.result.transaction(['FILE_DATA']).objectStore('FILE_DATA').openCursor().onsuccess = (e) => {
    const c = e.target.result;
    if (!c) { o.result.close(); return r(files); }
    if (c.value.contents) files[c.key.split('/').pop()] = new TextDecoder().decode(c.value.contents);
    c.continue();
  }; }; })`);
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const told = async (b, start, since) => (await b.lines(since)).map((l) => l[1]).filter((l) => l.startsWith(start)).join(', ');
const close = async (b) => { b.send('Page.close').catch(() => {}); await wait(1500); };
// What a resting tab says; nothing when the game is on.
const resting = (b) => b.run('const n = document.getElementById("note"); return n.hidden ? "" : n.textContent');
// Runs in every page that this tab opens from now on, before the page itself; gives what takes it out again.
const before = async (b, source) => {
  const { result } = await b.send('Page.addScriptToEvaluateOnNewDocument', { source });
  return () => b.send('Page.removeScriptToEvaluateOnNewDocument', result);
};
// Which page is there; and another address in this tab, or a step back or forward, which gives the page that is there then.
const born = (b) => b.run('return window.born = window.born || Math.random()');
const go = async (b, js) => { await b.run(`setTimeout(() => { ${js} }, 50)`); await wait(1500); return born(b); };
// A tab of the same address without the game: it looks into the storage, and can keep it busy for some milliseconds.
const watcher = async (b) => {
  const eye = await b.another();
  await eye.send('Page.navigate', { url: `http://localhost:${server.address().port}/love.js` });
  await wait(300);
  eye.copy = async () => Math.max(...Object.values(await stored(eye)).map((text) => +(/^copy (\d+) /.exec(text) || [])[1] || 0));
  eye.busy = (ms) => eye.run(`const { name } = (await indexedDB.databases()).find((d) => d.name.endsWith('/love'));
    await new Promise((r) => { const o = indexedDB.open(name); o.onsuccess = () => {
      const one = o.result.transaction(['FILE_DATA'], 'readwrite'), store = one.objectStore('FILE_DATA'), until = performance.now() + ${ms};
      const ask = () => { if (performance.now() < until) store.count().onsuccess = ask; };
      ask(); one.oncomplete = () => o.result.close(); r();
    }; });`);
  await b.front();
  return eye;
};
// A new browser has to find the home as it was, with that many deeds once one more is done.
const comes_back = async (profile, deeds) => {
  const b = await browser(profile);
  await b.visit(30);
  await b.listen('pet', 1000);
  const [home, save] = [await told(b, '[home]'), await told(b, '[save]')];
  must(home === '[home] fine ' && save === `[save] ${deeds}`, `the next visit: ${home}, one more deed: ${save} (${deeds} is right)`);
  await b.kill();
};

// Whatever the page begins in the storage doesn't end by itself: each answer asks the next question, for ever or until the
// page is so many seconds old.
const hold = (seconds = Infinity) => `{ const { transaction } = IDBDatabase.prototype; IDBDatabase.prototype.transaction = function (...a) {
  const one = transaction.apply(this, a), store = one.objectStore('FILE_DATA');
  const ask = () => { try { store.count().onsuccess = performance.now() < ${seconds * 1000} ? ask : null; } catch (e) { /* the page has ended it */ } };
  ask();
  return one;
}; }`;
const HOLD = hold();

const REFUSES = 'Storage.prototype.setItem = function () { throw new DOMException("no room", "QuotaExceededError"); };'; // no page can leave a mark

const jobs = {
  async play(profile) {
    let b = await browser(profile);
    say('ready after', s((await b.visit(30))[0]), '-', Math.round(b.bytes / 1024), 'KB over the line');
    await b.until('[part] species/snail', 10);
    say('the other species after', s((await b.until('[part] species/cat', 10))[0]), 'and', s((await b.until('[part] species/snail', 1))[0]));
    await b.picture('1-adopt');
    await wait(500);
    must(await b.run('return !test.context || test.context.state === "suspended"'), 'no sound before the first tap');
    for (const [place, deed] of [['adopt', 'adopt'], ['pet', 'stroke'], ['feed', 'feed']]) {
      const got = await b.listen(place, 1200);
      must(got.lines.some((l) => l.startsWith('[deed] ' + deed)) && got.first !== null,
        `${place}: answered after ${got.deed} ms, heard after ${got.first} ms, peak ${got.peak.toFixed(2)}`);
      if (place === 'adopt') await b.picture('2-moved-in');
    }
    await b.picture('3-home');
    const saves = (await b.lines()).filter((l) => l[1].startsWith('[save]')).length;
    must(saves === 3, `${saves} saves for 3 deeds`);
    await b.tap('play');
    await b.until('[save] 4', 3);
    await wait(400); // into the browser's storage
    b.no_errors();
    await b.kill();

    b = await browser(profile);
    say('second visit: ready after', s((await b.visit(30))[0]));
    must((await b.lines()).some((l) => l[1].startsWith('[home] fine')), 'the browser was killed, and the home is there');
    await b.visit(30, '?later=12');
    await b.until('[home] fine', 1);
    await wait(500);
    await b.picture('4-12-hours-later');
    const got = await b.listen('feed', 800);
    must(got.lines.some((l) => l.startsWith('[deed] feed')), '12 hours later it eats again');
    b.no_errors();
    await b.kill();
  },

  async music(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.listen('adopt', 1500);
    const at = await b.tap('radio');
    const ready = await b.until('[music]', 20, at);
    const length = Number(/([\d.]+) s/.exec(ready[1])[1]);
    say(`the tune plays ${Math.round(ready[0] - at)} ms after the tap and lasts ${length} s`);
    for (const rate of [1, 4]) {
      await b.send('Emulation.setCPUThrottlingRate', { rate });
      const from = await b.now();
      await wait(length * 1000 + 4000); // a busy page hears of the last pieces late
      // One whole round, wherever it starts: the seam is in it, and every rest of the tune once.
      const heard = await b.run(`const h = test.since(${from}); return h.filter((x) => x[0] <= h[0][0] + ${length * 1000})`);
      const [silent, rests] = [heard.reduce((n, h) => n + h[2], 0), await b.run('return test.rests()')];
      const whole = heard[heard.length - 1][0] - heard[0][0];
      must(Math.abs(whole - length * 1000) < 100 && heard.length > length * 38 && Math.max(...heard.map((h) => h[1])) > 0.05 && Math.abs(silent - rests) < 30,
        `processor ${rate} times slower: ${Math.round(silent)} ms of silence in ${s(whole)} and ${heard.length} pieces, and the tune itself has ${Math.round(rests)} ms of rests`);
    }
    await b.send('Emulation.setCPUThrottlingRate', { rate: 1 });
    await b.picture('5-radio');
    await b.tap('radio');
    await wait(1200);
    const after = await b.now();
    await wait(1000);
    must((await b.run(`return test.since(${after})`)).every((h) => h[1] < 0.01), 'another tap turns it off');
    b.no_errors();
    await b.kill();
  },

  async parts(profile) {
    const b = await browser(profile);
    await b.send('Network.setBlockedURLs', { urls: ['*/parts/*'] });
    say('ready after', s((await b.visit(30))[0]));
    await b.tap('other');
    await wait(600);
    await b.picture('6-on-its-way');
    must(!(await b.lines()).some((l) => l[1].startsWith('[part]')), 'the game runs without the parts');
    await b.send('Network.setBlockedURLs', { urls: [] });
    const at = await b.now();
    must(await b.until('[part] species/cat', 40), `they came ${s((await b.until('[part] species/snail', 40))[0] - at)} after the connection was back`);
    await wait(500);
    await b.picture('7-arrived');
    const got = await b.listen('adopt', 1000);
    must(got.lines.some((l) => l.startsWith('[deed] adopt')), 'and it can be adopted');
    const errors = b.errors.filter((e) => !/AudioContext was not|a part is missing|ERR_BLOCKED_BY_CLIENT|Failed to fetch/.test(e));
    must(!errors.length, 'no other errors ' + errors.join(' | '));
    await b.kill();
  },

  async tabs(profile) {
    const one = await browser(profile);
    await one.visit(30);
    await one.listen('adopt', 800);
    await one.listen('feed', 1000);
    const two = await one.another();
    await two.front();
    await two.visit(30);
    must((await two.lines()).some((l) => l[1].startsWith('[home] fine')), 'the second tab knows the home');
    must(/another tab/.test(await resting(one)), 'the first tab says: ' + await resting(one));
    await two.listen('play', 1000);
    await one.front();
    await one.picture('8-other-tab');
    await one.touch(200, 400);
    await wait(1000);
    await one.until('[ready]', 30);
    const lines = (await one.lines()).map((l) => l[1]);
    must(lines.includes('[home] fine ') && !/another tab/.test(await resting(one)), 'after a tap the first one goes on');
    await one.listen('nap', 800);
    // Four deeds in all: adopt, feed, play, nap. The third tab counts the saves the others made.
    must((await one.lines()).some((l) => l[1] === '[save] 4'), 'nobody\'s deeds got lost: ' + (await one.lines()).map((l) => l[1]).filter((l) => l.startsWith('[save')).join(', '));
    must(/another tab/.test(await two.run('return document.getElementById("note").textContent')), 'now the second one rests');
    one.no_errors();
    two.no_errors();
    await one.kill();
  },

  async close(profile) {
    const one = await browser(profile);
    await one.visit(30); // it stays on the first screen
    const two = await one.another();
    await two.front();
    await two.visit(30);
    const three = await one.another();
    await three.front();
    await three.visit(30);
    for (const deed of ['adopt', 'feed', 'play']) await three.listen(deed, 900);
    const had = await stored(three);
    must(/name /.test(had['home-a.txt']), 'the newest tab has saved: ' + Object.keys(had).join(', '));
    await close(two);
    must(same(await stored(three), had), 'closing an older tab leaves the storage alone: ' + Object.keys(await stored(three)).join(', '));
    await one.front();
    await one.touch(200, 400);
    await wait(1500);
    await one.until('[ready]', 30);
    must((await told(one, '[home]')).endsWith('[home] fine '), 'the oldest one goes on after a tap: ' + await told(one, '[home]'));
    await one.kill();
    await comes_back(profile, 4);
  },

  async keys(profile) {
    const one = await browser(profile);
    await one.visit(30);
    await one.listen('adopt', 1000);
    const two = await one.another();
    await two.front();
    await two.visit(30);
    for (const deed of ['feed', 'play', 'nap', 'wash']) await two.listen(deed, 700);
    const had = await stored(two);
    await one.front();
    const at = await one.now();
    for (const [key, code] of [['ArrowDown', 40], ['Enter', 13], ['ArrowRight', 39], ['Enter', 13], ['ArrowRight', 39], ['Enter', 13]]) {
      for (const type of ['keyDown', 'keyUp']) await one.send('Input.dispatchKeyEvent', { type, key, code: key, windowsVirtualKeyCode: code });
      await wait(400);
    }
    must(!await told(one, '[', at), 'no key does anything in the older tab: ' + (await told(one, '[', at) || 'nothing'));
    await close(one);
    must(same(await stored(two), had), 'closing it leaves the storage alone');
    await one.kill();
    await comes_back(profile, 6);
  },

  asleep: (profile) => slept(profile, ''),
  unmarked: (profile) => slept(profile, REFUSES),

  async memory(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.listen('adopt', 900);
    const first = await born(b);
    await go(b, 'location.href = "/parts/none"');
    must(await go(b, 'history.back()') === first, 'the page comes out of the memory');
    must((await b.listen('feed', 900)).lines.includes('[save] 2'), 'and goes on');
    // If this page fell asleep with the storage in its hands, Edge would throw it out of its memory once a newer
    // one wants to save, and Safari would let the newer one wait for ever.
    await b.visit(30, '?again');
    for (const deed of ['play', 'nap']) await b.listen(deed, 900);
    const second = await born(b), had = await stored(b);
    must(await go(b, 'history.back()') === first && /another tab/.test(await resting(b)), 'an older page of the same tab says: ' + await resting(b));
    await wait(6000); // longer than it waits before it tries to save again
    must(same(await stored(b), had), 'and leaves the storage alone');
    must(await go(b, 'history.forward()') === second && same(await stored(b), had) && !await resting(b), 'the newer one is back and still has the home');
    must((await b.listen('wash', 900)).lines.includes('[save] 5'), 'and goes on');
    await go(b, 'history.back()');
    await b.touch(200, 400);
    await wait(1000);
    await b.until('[ready]', 30);
    must((await b.listen('pet', 900)).lines.includes('[save] 6'), 'after a tap the older one goes on, with everybody\'s deeds');
    // The same with a newer page that can neither leave a mark nor say anything (for that Edge would throw the older
    // one away): what it has saved tells the older one.
    const older = await born(b);
    await before(b, REFUSES + 'window.BroadcastChannel = class { postMessage() {} };');
    await b.visit(30, '?unmarked');
    for (const deed of ['pet', 'pet']) await b.listen(deed, 900); // what always counts, also with a pet that needs nothing
    const now = await stored(b);
    must(await go(b, 'history.back()') === older && /another tab/.test(await resting(b)) && same(await stored(b), now), `an older page also notices a newer one without a mark: ${await born(b) === older ? 'from the memory' : 'loaded anew'}, ${await resting(b)}`);
    const errors = b.errors.filter((e) => !/AudioContext was not|status of 404/.test(e)); // there is no page /parts/none
    must(!errors.length, 'no other errors ' + errors.join(' | '));
    await b.kill();
    await comes_back(profile, 9);
  },

  // The player leaves while the page is busy in the storage. If it kept its hands on it in its sleep, the game would
  // never start again in Safari, and Edge would throw the page out of its memory.
  async leaves(profile) {
    const b = await browser(profile);
    const copy = async () => Math.max(...Object.values(await stored(b)).map((text) => +(/^copy (\d+) /.exec(text) || [])[1] || 0));
    await b.visit(30);
    await b.listen('adopt', 900);
    const first = await born(b);
    await b.run(`const { transaction } = IDBDatabase.prototype; ${HOLD}
      addEventListener('pageshow', () => { IDBDatabase.prototype.transaction = transaction; }, { capture: true, once: true })`);
    await b.listen('feed', 900);
    await go(b, 'location.href = "/parts/none"');
    must(await go(b, 'history.back()') === first && await copy() === 2, `left in the middle of a copy, the page comes out of the memory and makes up for it: copy ${await copy()}`);
    await b.run(HOLD);
    await b.listen('play', 900);
    await b.visit(10, '?next');
    must(await told(b, '[home]') === '[home] fine ' && await copy() === 3, `left like that for the game itself, which starts: ${await told(b, '[home]')}, copy ${await copy()}`);
    must(await go(b, 'history.back()') === first, 'the older page is still in the memory');

    const free = await before(b, HOLD + "addEventListener('pageshow', (e) => { if (e.persisted) sessionStorage.setItem('back', 'from the memory'); });");
    await b.send('Page.navigate', { url: `http://localhost:${server.address().port}/?held` });
    await wait(1500);
    must(!await told(b, '[home]'), 'a page that is still reading: ' + (await told(b, '[home]') || 'no home yet'));
    await free();
    await b.visit(10, '?next');
    must(await told(b, '[home]') === '[home] fine ', 'left like that, the game starts: ' + await told(b, '[home]'));
    await go(b, 'history.back()');
    await b.until('[ready]', 10);
    must(await b.run('return sessionStorage.getItem("back")') === 'from the memory' && await told(b, '[home]') === '[home] fine ', 'the older page comes out of the memory and opens the home anew: ' + await told(b, '[home]'));
    const errors = b.errors.filter((e) => !/AudioContext was not|status of 404|in flight at once/.test(e));
    must(!errors.length, 'no other errors ' + errors.join(' | '));
    await b.kill();
    await comes_back(profile, 4);
  },

  // What the page copies can be newer than what it saw when it began: the player goes on while the storage is busy.
  async quick(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.listen('adopt', 1000);
    const eye = await watcher(b);
    // One more deed has to arrive after each of them. A tap on a resting page would wake it, so that is asked first.
    const goes_on = async (what, deeds) => {
      const says = await resting(b);
      if (!says) await b.listen('pet', 900);
      const there = await eye.copy();
      must(!says && there === deeds + 1, `${what}: ${says || 'the game is on'}, copy ${there} (${deeds + 1} is right)`);
      if (says) await b.visit(30, '?anew');
    };
    for (const [what, more] of [['radio', 0], ['pet', 4]]) {
      const had = await eye.copy();
      await eye.busy(800);
      for (let i = 0; i < 4; i++) await b.tap(what);
      await wait(1500);
      await goes_on(`4 quick taps on the ${what} while the storage is busy`, had + more);
    }
    // The same at the start: an older tab saves once more, after the page has seen the times and before it reads the files.
    const free = await before(b, `{ const { transaction } = IDBDatabase.prototype; IDBDatabase.prototype.transaction = function (names, mode) {
      if (mode === 'readwrite') {
        IDBDatabase.prototype.transaction = transaction;
        this.transaction(names, mode).objectStore('FILE_DATA').openCursor().onsuccess = ({ target: { result: at } }) => {
          if (!at) return;
          if (at.value.contents) at.update({ ...at.value, timestamp: new Date(+at.value.timestamp + 1) });
          at.continue();
        };
      }
      return transaction.apply(this, arguments);
    }; }`);
    await b.visit(30, '?again');
    await free();
    await wait(900);
    await goes_on('files that were written again while the page began to read them', await eye.copy());
    const deeds = await eye.copy();
    b.no_errors();
    await b.kill();
    await comes_back(profile, deeds + 1);
  },

  // With ?cloud the game says "[sendable] 2" as soon as it might send its two deeds, as if there were an empty cloud that
  // takes a second to answer. By then the page has long copied what it found at the start.
  async cloud(profile) {
    const deeds = (files) => Math.max(0, ...['home-a.txt', 'home-b.txt'].map((name) => [...(files[name] || '').matchAll(/^hand \S+ deeds (\d+)$/gm)].reduce((all, m) => all + Number(m[1]), 0)));
    const b = await browser(profile);
    const note = (files) => (files['cloud.txt'] || '').split('\n')[0]; // below it is a home
    await b.visit(30, '?cloud');
    await b.tap('adopt');
    await b.until('[sendable] 1', 10);
    const eye = await watcher(b);
    for (const ms of [0, 800, 1500]) {
      const had = deeds(await stored(eye)), at = await b.now();
      if (ms) await eye.busy(ms);
      await b.tap('pet');
      const saved = (await b.until('[save] ' + (had + 1), 10, at))[0], sendable = (await b.until('[sendable] ' + (had + 1), 10, at))[0];
      const files = await stored(eye);
      must(deeds(files) === had + 1 && note(files).endsWith(` ${had + 1}`) && sendable - saved > ms * 0.5,
        `the browser busy for ${ms} ms: saved, and sendable ${Math.round(sendable - saved)} ms later, when ${deeds(files)} deeds and the note "${note(files)}" are stored`);
    }
    await b.tap('radio');
    await wait(500);
    must(/^music [1-5]$/m.test((await stored(eye))['settings.txt']), 'a setting is stored without a deed: ' + ((await stored(eye))['settings.txt'] || 'nothing').trim().split('\n').join(', '));
    // Killed while the browser is still at it: what is gone was never sendable.
    const had = deeds(await stored(eye)), at = await b.now();
    await eye.busy(20000);
    await b.tap('pet');
    await b.until('[save] ' + (had + 1), 10, at);
    must(!await told(b, '[sendable]', at), `saved and not stored, so not sendable either: ${await told(b, '[sendable]', at) || 'nothing'}`);
    b.no_errors();
    await b.kill();
    const again = await browser(profile);
    await again.visit(30, '?cloud');
    const [, says] = await again.until('[sendable]', 5).catch(() => [0, 'nothing']);
    must(says === '[sendable] ' + had && !await told(again, '[wrote]'), `after the kill, without a new deed: ${says} (${had} is right), ${await told(again, '[wrote]') || 'and nothing was written'}`);
    // Killed as soon as it is sendable: it is still there.
    await again.tap('pet');
    await again.until('[sendable] ' + (had + 1), 10);
    await again.kill();
    await comes_back(profile, had + 2);
  },

  async swift(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.listen('adopt', 1000);
    const { copy } = await watcher(b);
    let deeds = 1;
    for (const pause of [0, 3, 10, 30, 100]) {
      await b.visit(30, '?' + pause);
      const page = await born(b);
      await b.run(`const { log } = console; console.log = (...a) => { log(...a); if (/^\\[save\\]/.test(a[0])) setTimeout(() => { location.href = '/parts/none'; }, ${pause}); }`);
      await b.tap('pet');
      await wait(1500);
      const there = await copy();
      say(`to another page ${pause} ms after a save: the deed is ${there > deeds ? 'there' : 'not there yet'}`);
      must(await go(b, 'history.back()') === page && await copy() === ++deeds, `and after going back it is there: copy ${await copy()}, ${deeds} is right`);
    }
    for (const pause of [0, 30, 100, 300]) {
      const last = await b.another();
      await last.front();
      await last.visit(30, '?' + pause);
      await last.tap('pet');
      await wait(pause);
      await close(last);
      const there = await copy(), what = `the tab is closed ${pause} ms after a tap: the deed is ${there > deeds ? 'there' : 'not there'}`;
      if (pause < 100) say(what); else must(there === deeds + 1, what);
      deeds = there;
    }
    await b.kill();
    await comes_back(profile, deeds + 1);
  },

  async readonly(profile) {
    const one = await browser(profile);
    await one.visit(30);
    await one.listen('adopt', 1000);
    await before(one, REFUSES);
    for (const visit of ['the first', 'the second']) {
      await one.visit(30);
      await wait(400);
      must(!await resting(one), visit + ' visit without a mark of its own: the game is on');
    }
    await one.listen('feed', 900);
    const two = await one.another();
    await before(two, REFUSES);
    await two.front();
    await two.visit(30);
    await wait(400);
    must(!await resting(two) && /another tab/.test(await resting(one)), 'a second tab has the home, and the first says: ' + await resting(one));
    await two.listen('play', 900);
    await one.kill();
    await comes_back(profile, 4);
  },

  async nomarks(profile) {
    const none = 'Object.defineProperty(window, "localStorage", { get() { throw new DOMException("denied", "SecurityError"); } });';
    const one = await browser(profile);
    await before(one, none);
    await one.visit(30);
    await one.listen('adopt', 1000);
    const two = await one.another();
    await before(two, none);
    await two.front();
    await two.visit(30);
    for (const deed of ['feed', 'play', 'nap', 'wash']) await two.listen(deed, 700);
    const had = await stored(two);
    await one.front();
    await wait(300);
    must(/another tab/.test(await resting(one)), 'the older tab says: ' + (await resting(one) || 'nothing'));
    await close(one);
    must(same(await stored(two), had), 'closing it leaves the storage alone');
    await one.kill();
    await comes_back(profile, 6);
  },

  async clock(profile) {
    const b = await browser(profile);
    const set_right = await before(b, `(() => { const D = Date, off = 86400000;
      window.Date = class extends D { constructor(...a) { a.length ? super(...a) : super(D.now() + off); } static now() { return D.now() + off; } }; })();`);
    await b.visit(30);
    await b.listen('adopt', 900);
    await b.listen('feed', 900);
    await set_right();
    await b.visit(30);
    for (const deed of ['play', 'nap', 'wash', 'pet']) await b.listen(deed, 800);
    must(await told(b, '[save]') === '[save] 3, [save] 4, [save] 5, [save] 6', 'with the right time again: ' + await told(b, '[save]'));
    b.no_errors();
    await b.kill();
    await comes_back(profile, 7);
  },

  async full(profile) {
    const b = await browser(profile);
    const trouble = () => b.run('const t = document.getElementById("trouble"); return t && !t.hidden ? t.textContent : ""');
    const gone = async (seconds) => { for (let i = 0; i < seconds * 10 && await trouble(); i++) await wait(100); return !await trouble(); };
    await b.visit(30);
    await b.run('window.put = IDBObjectStore.prototype.put; IDBObjectStore.prototype.put = () => { throw new DOMException("no room", "QuotaExceededError"); }');
    await b.listen('adopt', 1000);
    must(/isn't saved yet/.test(await trouble()), 'the browser refuses, and the player hears: ' + (await trouble() || 'nothing'));
    await b.picture('10-not-saved');
    await b.run('IDBObjectStore.prototype.put = window.put');
    must(await gone(8) && /name /.test((await stored(b))['home-a.txt'] || ''), 'there is room again: it is stored without another deed');
    // Browsers notice at the very end that there is no room, and take everything back.
    await b.run(`IDBTransaction.prototype.commit = null; let left = 0; IDBObjectStore.prototype.put = function (...a) {
      left++;
      const ask = window.put.apply(this, a);
      ask.addEventListener('success', () => { if (!--left) this.transaction.abort(); });
      return ask;
    }`);
    await b.listen('feed', 1000);
    must(/isn't saved yet/.test(await trouble()), 'the browser takes it back, and the player hears: ' + (await trouble() || 'nothing'));
    await b.run('IDBObjectStore.prototype.put = window.put');
    await b.listen('play', 800);
    must(!await trouble(), 'the next deed is stored, and the message goes');
    const errors = b.errors.filter((e) => !/AudioContext was not|not saved:/.test(e));
    must(!errors.length, 'no other errors ' + errors.join(' | '));
    await b.kill();
    await comes_back(profile, 4);
  },

  async early(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.listen('adopt', 1000);
    const had = await stored(b);
    // The browser can't read its storage when the page asks for the first time.
    const works_again = await before(b, `(() => { const open = IDBFactory.prototype.open; let asked = false;
      IDBFactory.prototype.open = function (...a) { if (asked) return open.apply(this, a); asked = true; throw new DOMException('try later', 'UnknownError'); }; })();`);
    await b.send('Page.navigate', { url: `http://localhost:${server.address().port}/?again` });
    await wait(4000);
    must(/went wrong/.test(await b.run('return document.getElementById("note").textContent')), 'the page says that something went wrong');
    await works_again();
    await b.send('Page.navigate', { url: `http://localhost:${server.address().port}/parts/none` }); // away from it, as a player goes
    await wait(1500);
    await b.visit(30);
    must(same(await stored(b), had), 'leaving it deletes nothing: ' + (Object.keys(await stored(b)).join(', ') || 'the storage is empty'));
    await b.kill();
    await comes_back(profile, 2);
  },

  async waits(profile) {
    const b = await browser(profile);
    await b.visit(30);
    for (const deed of ['adopt', 'feed']) await b.listen(deed, 1000);
    const had = await stored(b);
    // What the note says and when, and when the page changes something in the storage.
    await before(b, `window.said = []; window.changed = [];
      setInterval(() => { const n = document.getElementById('note'), now = !n || n.hidden ? '' : n.textContent;
        if (n && (!said.length || said[said.length - 1][1] !== now)) said.push([performance.now(), now]); }, 100);
      for (const how of ['put', 'delete', 'clear']) { const real = IDBObjectStore.prototype[how];
        IDBObjectStore.prototype[how] = function (...a) { changed.push(performance.now()); return real.apply(this, a); }; }`);
    const start = async (query, picture) => {
      await b.send('Page.navigate', { url: `http://localhost:${server.address().port}/${query}` });
      let slow = null, ready;
      for (const end = Date.now() + 90000; !ready && Date.now() < end; await wait(100)) {
        ready = (await b.lines()).find((l) => l[1].startsWith('[ready]'));
        slow = slow || (await b.run('return window.said || []')).find((n) => /longer than usual/.test(n[1]));
        if (slow && picture) { await b.picture(picture); picture = ''; }
      }
      if (!ready) throw new Error(query + ' never got in');
      await wait(300);
      const [home, early] = await b.run(`const home = test.lines.find((l) => l[1].startsWith('[home]')); return [home[1], changed.filter((at) => at < home[0]).length]`);
      return { slow: slow && slow[0], ready: ready[0], home, early, still: await resting(b), says: slow ? slow[1] : 'nothing' };
    };
    const stands_still = async (what, got) => {
      must(got.slow > 9000 && got.slow < got.ready, `${what}: after ${s(got.slow || 0)} it says: ${got.says}`);
      must(got.home === '[home] fine ' && !got.still && !got.early && same(await stored(b), had),
        `then it gets in by itself after ${s(got.ready)}: ${got.home}, the page says ${got.still || 'nothing more'}, ${got.early} changes in the storage before that`);
    };
    const free = await before(b, hold(15));
    await stands_still('the storage hangs', await start('?held', '11-takes-long'));
    await free();
    await b.send('Network.setCacheDisabled', { cacheDisabled: true });
    halts = 'love.wasm';
    await stands_still('the engine stops halfway', await start('?halted'));
    await b.send('Network.emulateNetworkConditions', { offline: false, latency: 300, downloadThroughput: 0.5e6 / 8, uploadThroughput: 1e6 / 8 });
    const got = await start('?slow');
    must(!got.slow && got.ready > 20000, `a slow line that goes on: ready after ${s(got.ready)}, and meanwhile it says ${got.says}`);
    b.no_errors();
    await b.kill();
    await comes_back(profile, 3);
  },

  '4g': (profile) => slowed(profile, 9, 165, 4),
  slow: (profile) => slowed(profile, 1.6, 300, 6),

  async sizes(profile) {
    const b = await browser(profile);
    await b.visit(30);
    await b.tap('nap'); // on the first screen it says "name"
    await wait(400);
    await b.picture('8-name'); // with letters of LÖVE's own font: < and _
    const [pictures, garbled] = await b.run('return [test.pictures, test.garbled]');
    must(pictures > 5 && garbled === 0, `${garbled} of ${pictures} pictures would lose letters in Safari`);
    const engine = await b.run(`return performance.getEntriesByType('resource').filter((e) => e.name.endsWith('love.wasm')).length`);
    must(engine === 1, `the engine was fetched ${engine} time(s)`);
    const icon = await b.run(`const i = new Image(), c = document.createElement('canvas').getContext('2d'); i.src = document.querySelector('link[rel=apple-touch-icon]').href;
      await i.decode(); c.drawImage(i, 0, 0); return i.width + 'x' + i.height + ', corner ' + c.getImageData(0, 0, 1, 1).data[3]`);
    must(icon === '180x180, corner 255', 'the icon for the home screen: ' + icon);
    await b.tap('done');
    await b.listen('adopt', 800);
    await b.tap('settings');
    await wait(400);
    await b.picture('8-settings');
    await b.send('Input.dispatchKeyEvent', { type: 'keyDown', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27 });
    await b.send('Input.dispatchKeyEvent', { type: 'keyUp', key: 'Escape', code: 'Escape', windowsVirtualKeyCode: 27 });
    for (const [name, width, height, deviceScaleFactor] of [['upright', 390, 844, 3], ['wide', 844, 390, 3], ['pi-screen', 480, 320, 1], ['small', 320, 568, 2], ['desktop', 1920, 1080, 1]]) {
      await b.shape({ width, height, deviceScaleFactor, mobile: name !== 'desktop' });
      await wait(700);
      await b.picture('9-' + name);
      const got = await b.run(`const c = document.getElementById('canvas'), r = c.getBoundingClientRect();
        return { page: innerWidth + 'x' + innerHeight, canvas: r.width + 'x' + r.height, pixels: c.width + 'x' + c.height, scrolls: document.documentElement.scrollHeight > innerHeight }`);
      must(got.page === got.canvas && got.pixels === `${width * deviceScaleFactor}x${height * deviceScaleFactor}` && !got.scrolls, `${name}: ${JSON.stringify(got)}`);
    }
    // Another size for the picture alone, which the window doesn't tell.
    await b.run('document.getElementById("home").style.bottom = "100px"');
    await wait(500);
    const pixels = await b.run('const c = document.getElementById("canvas"); return c.width + "x" + c.height');
    must(pixels === '1920x980', 'the picture follows its own place: ' + pixels);
    b.no_errors();
    await b.kill();
  },
};

async function slept(profile, source) {
  const one = await browser(profile);
  // The news that another tab is there gets lost in this one.
  await before(one, `addEventListener('storage', (e) => e.stopImmediatePropagation(), true); window.BroadcastChannel = class { postMessage() {} };`);
  await one.visit(30);
  await one.listen('adopt', 1000);
  const two = await one.another();
  if (source) await before(two, source);
  await two.front();
  await two.visit(30);
  for (const deed of ['feed', 'play', 'nap']) await two.listen(deed, 700);
  const had = await stored(two);
  await one.front();
  await wait(500);
  must(/another tab/.test(await resting(one)), 'the older tab notices by itself');
  await close(one);
  must(same(await stored(two), had), 'and leaves the storage alone');
  await one.kill();
  await comes_back(profile, 5);
}

async function slowed(profile, mbit, latency, rate) {
  const b = await browser(profile);
  await b.send('Emulation.setCPUThrottlingRate', { rate });
  await b.send('Network.emulateNetworkConditions', { offline: false, latency, downloadThroughput: mbit * 1e6 / 8, uploadThroughput: 1e6 / 8 });
  say(`${mbit} Mbit/s, ${latency} ms, processor ${rate} times slower: ready after`, s((await b.visit(90))[0]), '-', Math.round(b.bytes / 1024), 'KB');
  say('files:', (await b.run(`return performance.getEntriesByType('resource').map((e) => e.name.split('/').pop() + ' ' + (e.startTime / 1000).toFixed(1) + '-' + (e.responseEnd / 1000).toFixed(1) + ' s')`)).join(', '));
  say('the other species after', s((await b.until('[part] species/snail', 30))[0]));
  const got = await b.listen('adopt', 2000);
  must(got.first !== null, `adopt: answered after ${got.deed} ms, heard after ${got.first} ms`);
  await wait(1000);
  say('second visit: ready after', s((await b.visit(90))[0]));
  b.no_errors();
  await b.kill();
}

(async () => {
  if (!EDGE) throw new Error('Edge is not here');
  if (!fs.existsSync(site)) throw new Error('build it first: node tools/game.js web ' + which);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  for (const name of args.length ? args : Object.keys(jobs)) {
    if (!jobs[name]) throw new Error('no case ' + name);
    console.log(`${which}, ${name}`);
    fs.mkdirSync(temp, { recursive: true });
    const profile = fs.mkdtempSync(path.join(temp, 'edge-'));
    try { await jobs[name](profile); } catch (e) { must(false, e.message); } finally {
      running.forEach((child) => child.kill()); // only the browser started here
      await wait(1000);
      try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }); } catch (e) { say('left behind:', profile, e.code); }
    }
  }
  process.exit(wrong ? 1 : 0);
})().catch((e) => { console.error(e.message); process.exit(1); });
