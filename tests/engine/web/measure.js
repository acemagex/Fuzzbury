// Tries the web version in a hidden, muted Edge shaped like a phone, and prints what it finds.
//
//   node tests/engine/web/build.js && node tests/engine/web/measure.js [compat|release] [case ...]
//
// tap    loads at full speed, taps the pet, listens inside the page, then the browser is killed the way
//        a phone ends an app, and a new one has to know the count
// 4g     a phone on ordinary mobile data: 9 Mbit/s, 165 ms, a processor slowed down 4 times; then a second visit
// slow   a cheap phone on bad mobile data: 1.6 Mbit/s, 300 ms, slowed down 6 times
// sizes  turns the running page from upright to wide, to 480x320 and to a desktop's size
//
// Pictures land beside the build, in build/web-<which>-pictures/. A real phone can still differ:
// the slowing-down is Edge's own, on a desktop's processor and graphics.
'use strict';
const fs = require('fs');
const path = require('path');
const http = require('http');
const zlib = require('zlib');
const { spawn } = require('child_process');

const EDGE = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe'].find((f) => fs.existsSync(f));
const which = process.argv[2] || 'compat';
const cases = process.argv.length > 3 ? process.argv.slice(3) : ['tap', '4g', 'slow', 'sizes'];
const site = path.join(__dirname, '..', '..', '..', 'build', 'web-' + which);
const pictures = site + '-pictures';
const temp = path.join(__dirname, '..', '..', '..', 'local', 'temp'); // ours, not the PC's
const PHONE = { width: 390, height: 844, deviceScaleFactor: 3, mobile: true };
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };
const wait = (ms) => new Promise((r) => setTimeout(r, ms));

// Like a plain web host: files packed with gzip, kept by the browser for ten minutes.
const packed = {};
const server = http.createServer((ask, answer) => {
  const name = ask.url === '/' ? 'index.html' : path.basename(ask.url.split('?')[0]);
  const file = path.join(site, name);
  if (!fs.existsSync(file)) { answer.writeHead(404); return answer.end(); }
  packed[name] = packed[name] || zlib.gzipSync(fs.readFileSync(file));
  answer.writeHead(200, {
    'content-type': TYPES[path.extname(name)] || 'application/octet-stream', 'content-encoding': 'gzip',
    'content-length': packed[name].length, 'cache-control': 'max-age=600',
    // The two headers that the release build can't start without.
    ...(which === 'release' ? { 'cross-origin-opener-policy': 'same-origin', 'cross-origin-embedder-policy': 'require-corp' } : {}),
  });
  answer.end(packed[name]);
});

// Runs in the page before anything else. Notes when each line was printed, and listens to what goes to
// the speakers (muting happens after that).
const LISTEN = `(() => {
  const t = window.test = { lines: [], loud: [], states: [] };
  const log = console.log;
  console.log = (...a) => { t.lines.push([performance.now(), a.join(' ')]); log(...a); };
  const connect = AudioNode.prototype.connect;
  AudioNode.prototype.connect = function (to, ...more) {
    if (to instanceof AudioDestinationNode) {
      if (!t.ear) {
        t.context = this.context;
        t.ear = this.context.createAnalyser();
        const heard = new Float32Array(t.ear.fftSize);
        setInterval(() => {
          t.ear.getFloatTimeDomainData(heard);
          const peak = Math.max(...heard.map(Math.abs));
          if (peak > 0.01) t.loud.push([performance.now(), peak]);
        }, 20);
      }
      connect.call(this, t.ear);
    }
    return connect.call(this, to, ...more);
  };
})();`;

async function browser(profile) {
  const own = path.join(profile, 'temp'); // Edge leaves things in it, and they go with the profile
  fs.mkdirSync(own, { recursive: true });
  const child = spawn(EDGE, ['--headless=new', '--mute-audio', '--disable-sync', '--disable-extensions', '--no-first-run', '--no-default-browser-check',
    '--autoplay-policy=document-user-activation-required', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'], { stdio: 'ignore', windowsHide: true, env: { ...process.env, TEMP: own, TMP: own } });
  const over = new Promise((r) => child.on('exit', r));
  const open = path.join(profile, 'DevToolsActivePort');
  let page;
  for (let i = 0; i < 60 && !page; i++) {
    await wait(250);
    if (!fs.existsSync(open)) continue;
    const port = fs.readFileSync(open, 'utf8').split('\n')[0];
    page = await fetch(`http://127.0.0.1:${port}/json`).then((r) => r.json()).then((l) => l.find((t) => t.type === 'page'), () => null);
  }
  if (!page) { child.kill(); throw new Error('Edge did not open'); }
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
  const send = b.send = (method, params = {}) => new Promise((r) => { waiting[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  b.run = async (js) => {
    const { result } = await send('Runtime.evaluate', { expression: `(async () => { ${js} })()`, awaitPromise: true, returnByValue: true });
    return result.exceptionDetails ? 'failed: ' + result.exceptionDetails.exception.description : result.result.value;
  };
  b.shape = (size) => send('Emulation.setDeviceMetricsOverride', size);
  b.picture = async (name) => {
    fs.mkdirSync(pictures, { recursive: true });
    fs.writeFileSync(path.join(pictures, name + '.png'), Buffer.from((await send('Page.captureScreenshot')).result.data, 'base64'));
  };
  b.kill = async () => { child.kill(); await over; ws.close(); };
  b.lines = () => b.run('return test.lines');
  b.until = async (start, seconds) => {
    for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(50)) {
      const line = ((await b.lines()) || []).find((l) => l[1].startsWith(start));
      if (line) return line;
    }
    await b.picture('stuck');
    throw new Error(`no "${start}" within ${seconds} s. Errors: ${errors.join(' | ') || 'none'}`);
  };
  b.visit = async (seconds) => {
    b.bytes = 0;
    await send('Page.navigate', { url: `http://localhost:${server.address().port}/` });
    return b.until('[ready]', seconds);
  };
  // The pet sits in the middle, a little below the half.
  b.tap = async () => {
    const [x, y] = await b.run('return [innerWidth / 2, innerHeight * 0.66]');
    const at = await b.run('return performance.now()');
    await send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [{ x, y }] });
    await wait(80);
    await send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
    return at;
  };
  for (const domain of ['Runtime', 'Page', 'Network', 'Log']) await send(domain + '.enable');
  await b.shape(PHONE);
  await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
  await send('Page.addScriptToEvaluateOnNewDocument', { source: LISTEN + (process.env.TEST_INJECT || '') });
  return b;
}

const s = (ms) => (ms / 1000).toFixed(2) + ' s';
const say = (...a) => console.log(' ', ...a);

const jobs = {
  async tap(profile) {
    let b = await browser(profile);
    say('ready after', s((await b.visit(30))[0]), '-', Math.round(b.bytes / 1024), 'KB over the line');
    say('graphics', await b.run(`const g = document.createElement('canvas').getContext('webgl'), i = g.getExtension('WEBGL_debug_renderer_info'); return i && g.getParameter(i.UNMASKED_RENDERER_WEBGL)`));
    await wait(1000);
    say('sound before the first tap:', await b.run('return test.context ? test.context.state : "none yet"'));
    for (let i = 1; i <= 3; i++) {
      const at = await b.tap();
      await wait(1200);
      const lines = (await b.lines()).filter((l) => l[0] > at).map((l) => `${l[1]} (+${Math.round(l[0] - at)} ms)`);
      const loud = (await b.run('return test.loud')).filter((l) => l[0] > at);
      say(`tap ${i}:`, lines.join(', '), '| heard:', loud.length ? `from +${Math.round(loud[0][0] - at)} ms, peak ${Math.max(...loud.map((l) => l[1])).toFixed(2)}` : 'NOTHING');
    }
    say('sound afterwards:', await b.run('return test.context && test.context.state'));
    await b.picture('phone');
    await wait(9000);
    for (const l of await b.lines()) if (l[1].startsWith('[frames]')) say(l[1]);
    say('after a reload:', (await b.visit(30))[1]);
    say('errors:', b.errors.join('\n    ') || 'none');
    await b.tap();
    await wait(1000);
    await b.kill();
    b = await browser(profile);
    say('one more tap, browser killed, new browser:', (await b.visit(30))[1]);
    await b.kill();
  },
  '4g': (profile) => slowed(profile, 9, 165, 4),
  slow: (profile) => slowed(profile, 1.6, 300, 6),
  async sizes(profile) {
    const b = await browser(profile);
    await b.visit(30);
    for (const [name, width, height, deviceScaleFactor] of [['upright', 390, 844, 3], ['wide', 844, 390, 3], ['pi-screen', 480, 320, 1], ['desktop', 1920, 1080, 1]]) {
      await b.shape({ width, height, deviceScaleFactor, mobile: name !== 'desktop' });
      await wait(1500);
      const before = (await b.lines()).length;
      await b.tap();
      await wait(250);
      await b.picture(name);
      await wait(900);
      say(name.padEnd(9), JSON.stringify(await b.run(`const c = document.getElementById('canvas'), r = c.getBoundingClientRect();
        return { page: innerWidth + 'x' + innerHeight, canvas: r.width + 'x' + r.height, pixels: c.width + 'x' + c.height, scrolls: document.documentElement.scrollHeight > innerHeight }`)),
        (await b.lines()).slice(before).map((l) => l[1]).join(', '));
    }
    say('errors:', b.errors.join('\n    ') || 'none');
    await b.kill();
  },
};

async function slowed(profile, mbit, latency, rate) {
  const b = await browser(profile);
  await b.send('Emulation.setCPUThrottlingRate', { rate });
  await b.send('Network.emulateNetworkConditions', { offline: false, latency, downloadThroughput: mbit * 1e6 / 8, uploadThroughput: 1e6 / 8 });
  say(`${mbit} Mbit/s, ${latency} ms, processor ${rate} times slower: ready after`, s((await b.visit(90))[0]));
  say('files:', (await b.run(`return performance.getEntriesByType('resource').map((e) => e.name.split('/').pop() + ' ' + (e.startTime / 1000).toFixed(1) + '-' + (e.responseEnd / 1000).toFixed(1) + ' s')`)).join(', '));
  await wait(1000);
  const at = await b.tap();
  await wait(1500);
  const pat = (await b.lines()).find((l) => l[0] > at && l[1].startsWith('[pat]'));
  const loud = (await b.run('return test.loud')).find((l) => l[0] > at);
  say('tap answered after', pat ? Math.round(pat[0] - at) + ' ms' : 'NOTHING', '- heard after', loud ? Math.round(loud[0] - at) + ' ms' : 'NOTHING');
  await wait(8500);
  for (const l of await b.lines()) if (l[1].startsWith('[frames]')) say(l[1]);
  say('second visit: ready after', s((await b.visit(90))[0]));
  say('errors:', b.errors.join('\n    ') || 'none');
  await b.kill();
}

(async () => {
  if (!EDGE) throw new Error('Edge is not here');
  await new Promise((r) => server.listen(0, '127.0.0.1', r));
  for (const name of cases) {
    if (!jobs[name]) throw new Error('no case ' + name);
    console.log(`${which}, ${name}`);
    fs.mkdirSync(temp, { recursive: true });
    const profile = fs.mkdtempSync(path.join(temp, 'edge-'));
    try { await jobs[name](profile); } finally {
      await wait(1000);
      try { fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 }); } catch (e) { say('left behind:', profile, e.code); }
    }
  }
  process.exit(0);
})().catch((e) => { console.error(e.message); process.exit(1); });
