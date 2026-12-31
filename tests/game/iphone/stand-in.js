// A hidden, muted Edge that measure.js can use instead of the simulator, to try the test itself without
// spending minutes on GitHub's Mac. It answers the same calls as simulator.js. What it finds says
// nothing about Safari.
'use strict';
require('../../hidden.js')();
const fs = require('fs');
const path = require('path');
const { spawn } = require('child_process');
const { load, hangs } = require('./machine.js');

const EDGE = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe'].find((f) => fs.existsSync(f));
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const BAR = { up: 59, left: 20, right: 20 }; // the page starts below a bar, as in Safari

module.exports = async (folder) => {
  // Two browsers that know nothing of each other: one is Safari, the other the page on the home screen.
  const profiles = { false: path.join(folder, 'edge'), true: path.join(folder, 'edge-app') };
  let child, over, ws, id = 0, turned = 'up', said = [], address, runs;
  const waiting = {}, trouble = hangs();
  const send = (method, params = {}) => new Promise((r) => { waiting[++id] = r; ws.send(JSON.stringify({ id, method, params })); });
  const bar = () => (phone.alone ? 0 : BAR[turned]);
  const size = () => (turned === 'up' ? { w: 390, h: 844 } : { w: 844, h: 390 });
  const shape = () => send('Emulation.setDeviceMetricsOverride', { width: size().w, height: size().h - bar(), deviceScaleFactor: 3, mobile: true });
  const finger = (type, x, y) => send('Input.dispatchTouchEvent', { type, touchPoints: type === 'touchEnd' ? [] : [{ x, y: y - bar() }] });

  async function launch() {
    runs = phone.alone;
    const profile = profiles[runs];
    fs.rmSync(path.join(profile, 'DevToolsActivePort'), { force: true });
    const own = path.join(profile, 'temp');
    fs.mkdirSync(own, { recursive: true });
    child = spawn(EDGE, ['--headless=new', '--mute-audio', '--disable-sync', '--disable-extensions', '--no-first-run', '--no-default-browser-check',
      '--autoplay-policy=document-user-activation-required', '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'], { stdio: 'ignore', windowsHide: true, env: { ...process.env, TEMP: own, TMP: own } });
    over = new Promise((r) => child.on('exit', r));
    let page;
    for (let i = 0; i < 60 && !page; i++) {
      await wait(250);
      let port;
      try { port = fs.readFileSync(path.join(profile, 'DevToolsActivePort'), 'utf8').split('\n')[0]; } catch { continue; }
      page = await fetch(`http://127.0.0.1:${port}/json`).then((r) => r.json()).then((l) => l.find((t) => t.type === 'page'), () => null);
    }
    if (!page) throw new Error('Edge did not open');
    ws = new WebSocket(page.webSocketDebuggerUrl);
    await new Promise((r) => { ws.onopen = r; });
    ws.onmessage = (m) => {
      const got = JSON.parse(m.data), p = got.params;
      if (got.id) waiting[got.id](got);
      else if (got.method === 'Runtime.consoleAPICalled') said.push(`${p.type} (console-api): ${p.args.map((a) => a.value || a.description).join(' ')}`);
      else if (got.method === 'Log.entryAdded') said.push(`${p.entry.level} (${p.entry.source}): ${p.entry.text}`);
    };
    for (const domain of ['Runtime', 'Page', 'Log']) await send(domain + '.enable');
    await shape();
    await send('Emulation.setTouchEmulationEnabled', { enabled: true, maxTouchPoints: 5 });
    await send('Page.addScriptToEvaluateOnNewDocument', { source: `Object.defineProperty(navigator, 'standalone', { value: ${runs} })` });
  }
  const tap = async (x, y) => { await finger('touchStart', x, y); await wait(60); await finger('touchEnd'); };

  const kill = async () => { child.kill(); await over; ws.close(); child = null; return 1; };
  const open = async (url) => {
    if (child && runs !== phone.alone) await kill();
    if (!child) await launch();
    said = [];
    const wrong = trouble();
    if (wrong === 'silent') return void await send('Page.navigate', { url: 'about:blank' });
    let hides;
    if (wrong === 'hidden') { // as a page of an app that isn't on the screen yet
      hides = (await send('Page.addScriptToEvaluateOnNewDocument', { source: `(() => {
        let hidden = true;
        Object.defineProperty(document, 'hidden', { get: () => hidden });
        setTimeout(() => { hidden = false; document.dispatchEvent(new Event('visibilitychange')); }, 1500);
      })()` })).result.identifier;
    }
    if (wrong === 'thrown') await send('Fetch.enable', { patterns: [{ urlPattern: '*love.js' }] }); // held back, so the game can't begin
    await send('Page.navigate', { url });
    if (hides) await send('Page.removeScriptToEvaluateOnNewDocument', { identifier: hides });
    if (wrong === 'thrown') { // once its first line is out
      await wait(800);
      send('Page.crash');
      await wait(1000);
      await send('Fetch.disable');
      await send('Page.navigate', { url });
    }
  };

  const phone = {
    name: 'stand-in (Edge)',
    alone: false,
    start: launch,
    load,
    open: (url) => { address = url; return open(url); },
    install: async () => {},
    open_icon: () => { phone.alone = true; return open(address); },
    front: async () => size(),
    tap,
    twice: async (x, y) => { await tap(x, y); await wait(80); await tap(x, y); },
    stroke: async (x, y, x2, y2) => {
      await finger('touchStart', x, y);
      for (let i = 1; i <= 10; i++) { await finger('touchMove', x + (x2 - x) * i / 10, y + (y2 - y) * i / 10); await wait(16); }
      await finger('touchEnd');
    },
    turn: async (side) => { turned = side; await shape(); },
    home: async () => {},
    tree: async () => 'nothing to tell',
    web_log: async () => 'the stand-in keeps none',
    picture: async (file) => fs.writeFileSync(file, Buffer.from((await send('Page.captureScreenshot')).result.data, 'base64')),
    kill,
    listen: async () => { said = []; return async () => said; },
    stop: async () => {
      if (child) { child.kill(); await over; }
      await wait(1000);
      for (const profile of Object.values(profiles)) fs.rmSync(profile, { recursive: true, force: true, maxRetries: 5, retryDelay: 300 });
    },
  };
  return phone;
};
