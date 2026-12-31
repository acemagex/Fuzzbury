// Whether the game still looks as it did: tries LÖVE's own part (tests/game/platform.lua), plays the day of
// tests/game/day.lua with the game's real drawing, takes a picture at the end of each scene, and compares two such rows of
// pictures pixel by pixel.
//
//   node tools/art.js pack
//   node tests/game/pictures.js windows [--of <folder>] [--to <folder>]    in LÖVE, on a hidden desktop
//   node tests/game/pictures.js web [--of <folder>] [--to <folder>]        as a web page, in a hidden Edge
//   node tests/game/pictures.js compare <folder> <folder>                  ends with 1 when a picture differs
//   node tests/game/pictures.js compare <folder> <folder> --board          the second one is from an emulated pocket board
//                                                                          (pocket/try.js)
//
// --of names another checkout, such as one of main: its game and its own day. Its drawings have to be packed as well. The
// pictures land in build/day-windows/ or build/day-web/. They don't go into git. Chance, clock and fingers are fixed, and
// there is no sound. Pictures from another graphics card may differ, so take both here.
//
// A board plays only the scenes of its own screens, and shows 5, 6 and 5 bits of red, green and blue. So with --board only
// the board's pictures count, and the others are rounded to the same colours first.
'use strict';
const args = process.argv.slice(2);
const what = args.shift();
if (what === 'windows' || what === 'web') require('../hidden.js')();
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { spawn } = require('child_process');

const root = path.join(__dirname, '..', '..');
const temp = path.join(root, 'local', 'temp', 'day-' + process.pid);
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
function option(name, usual) {
  const at = args.indexOf(name);
  return path.resolve(at < 0 ? usual : args.splice(at, 2)[1]);
}

// ---- Taking them ----

// The files that make the game a photographer: [name in the program, where it lies]. Each version of the game has its own.
const photographer = (game) => [['main.lua', 'game/pictures/main.lua'], ['conf.lua', 'game/pictures/conf.lua'], ['tests/day.lua', 'game/day.lua'],
  ['tests/platform.lua', 'game/platform.lua'], ['tests/cage.lua', 'core/cage.lua']].map(([name, from]) => [name, path.join(game.root, 'tests', from)])
  .filter(([, from]) => fs.existsSync(from));

// Takes what the program prints, line by line, and writes the pictures. Gives true once it is at its end.
function album(folder) {
  fs.rmSync(folder, { recursive: true, force: true });
  fs.mkdirSync(folder, { recursive: true });
  const taken = { count: 0, wrong: '' };
  taken.line = (line) => {
    const [, name, png] = /^\[picture\] (\S+) (\S+)$/.exec(line) || [];
    if (name) {
      const file = path.join(folder, name.replace(/_/g, ' ').replace(/[^A-Za-z0-9, -]/g, '-') + '.png');
      if (fs.existsSync(file)) taken.wrong = 'two scenes are called ' + name;
      fs.writeFileSync(file, Buffer.from(png, 'base64'));
      taken.count++;
    } else if (line.startsWith('[stopped]')) taken.wrong = line;
    else if (line !== '[end]') console.log(line.slice(0, 300));
    return line === '[end]';
  };
  return taken;
}

async function windows(game, folder) {
  const program = game.stage(path.join(temp, 'program'), undefined, photographer(game));
  const taken = album(folder);
  let rest = '', ended = false;
  const child = spawn(game.lovec(), [program], { windowsHide: true, env: { ...process.env, APPDATA: path.join(temp, 'saves') } });
  const read = (d) => {
    const lines = (rest + d).split(/\r?\n/);
    rest = lines.pop();
    for (const line of lines) if (taken.line(line)) ended = true;
  };
  child.stdout.setEncoding('utf8').on('data', read);
  child.stderr.on('data', (d) => process.stderr.write(d));
  const late = setTimeout(() => { taken.wrong = 'it took more than 5 minutes'; child.kill(); }, 5 * 60000);
  await new Promise((r) => child.on('close', r));
  clearTimeout(late);
  return ended ? taken : { ...taken, wrong: taken.wrong || 'the program ended too early' };
}

async function web(game, folder) {
  const EDGE = ['C:/Program Files (x86)/Microsoft/Edge/Application/msedge.exe', 'C:/Program Files/Microsoft/Edge/Application/msedge.exe'].find((f) => fs.existsSync(f));
  if (!EDGE) throw new Error('Edge is not here');
  // The page as players get it, but with everything in its first file.
  const site = path.join(temp, 'site');
  fs.cpSync(game.web('compat'), site, { recursive: true });
  const files = new Map([...game.program(), ...photographer(game)]);
  fs.writeFileSync(path.join(site, 'first.love'), game.zip([...files].map(([name, from]) => [name, fs.readFileSync(from)])));
  const server = require('../engine/web/host.js')(site);
  await new Promise((r) => server.listen(0, '127.0.0.1', r));

  const profile = path.join(temp, 'edge');
  fs.rmSync(profile, { recursive: true, force: true });
  fs.mkdirSync(path.join(profile, 'temp'), { recursive: true });
  const child = spawn(EDGE, ['--headless=new', '--mute-audio', '--disable-sync', '--disable-extensions', '--no-first-run', '--no-default-browser-check',
    '--remote-debugging-port=0', '--user-data-dir=' + profile, 'about:blank'],
  { stdio: 'ignore', windowsHide: true, env: { ...process.env, TEMP: path.join(profile, 'temp'), TMP: path.join(profile, 'temp') } });
  const over = new Promise((r) => child.on('exit', r));
  const taken = album(folder);
  try {
    let page;
    for (let i = 0; i < 60 && !page; i++) {
      await wait(250);
      const open = path.join(profile, 'DevToolsActivePort');
      if (fs.existsSync(open)) page = await fetch(`http://127.0.0.1:${fs.readFileSync(open, 'utf8').split('\n')[0]}/json`).then((r) => r.json()).then((l) => l.find((t) => t.type === 'page'), () => null);
    }
    if (!page) throw new Error('Edge did not open');
    const ws = new WebSocket(page.webSocketDebuggerUrl);
    await new Promise((r) => { ws.onopen = r; });
    let id = 0;
    const send = (method, params = {}) => ws.send(JSON.stringify({ id: ++id, method, params }));
    const ended = new Promise((r) => {
      ws.onmessage = (m) => {
        const { method, params } = JSON.parse(m.data);
        if (method === 'Runtime.exceptionThrown') { taken.wrong = 'error on the page: ' + (params.exceptionDetails.exception || {}).description; r(); }
        if (method === 'Runtime.consoleAPICalled') for (const { value } of params.args) if (typeof value === 'string' && taken.line(value.trimEnd())) r();
      };
      setTimeout(() => { taken.wrong = 'it took more than 10 minutes'; r(); }, 10 * 60000).unref();
    });
    send('Runtime.enable');
    send('Emulation.setDeviceMetricsOverride', { width: 2600, height: 2600, deviceScaleFactor: 1, mobile: false }); // larger than each screen of the day, turned or not
    send('Page.navigate', { url: `http://localhost:${server.address().port}/` });
    await ended;
  } finally {
    child.kill();
    await over;
    server.close();
  }
  return taken;
}

// ---- Comparing them ----

// The pixels of a PNG: { w, h, data }, with four bytes each. LÖVE writes the smallest kind that fits, mostly with a
// table of the colours and few bits for each pixel.
function pixels(file) {
  const b = fs.readFileSync(file), packed = [];
  let w, h, bits, kind, table, clear = Buffer.alloc(0);
  for (let at = 8; at < b.length;) {
    const length = b.readUInt32BE(at), name = b.toString('latin1', at + 4, at + 8), body = b.subarray(at + 8, at + 8 + length);
    if (name === 'IHDR') {
      w = body.readUInt32BE(0);
      h = body.readUInt32BE(4);
      [bits, kind] = [body[8], body[9]];
      if (bits > 8 || ![2, 3, 6].includes(kind) || body[12]) throw new Error('a PNG of another kind: ' + file);
    } else if (name === 'PLTE') table = body;
    else if (name === 'tRNS') clear = body;
    else if (name === 'IDAT') packed.push(body);
    at += length + 12;
  }
  const bytes = { 2: 3, 3: 1, 6: 4 }[kind]; // for each pixel, or for several when they have few bits
  const raw = zlib.inflateSync(Buffer.concat(packed)), row = Math.ceil(w * bytes * bits / 8), lines = Buffer.alloc(row * h);
  for (let y = 0; y < h; y++) {
    const how = raw[y * (row + 1)];
    for (let x = 0; x < row; x++) {
      const at = y * row + x;
      const left = x >= bytes ? lines[at - bytes] : 0, up = y ? lines[at - row] : 0, corner = x >= bytes && y ? lines[at - row - bytes] : 0;
      let guess = 0;
      if (how === 1) guess = left;
      else if (how === 2) guess = up;
      else if (how === 3) guess = (left + up) >> 1;
      else if (how === 4) {
        const a = Math.abs(up - corner), c = Math.abs(left - corner), d = Math.abs(left + up - 2 * corner);
        guess = a <= c && a <= d ? left : c <= d ? up : corner;
      }
      lines[at] = raw[y * (row + 1) + 1 + x] + guess;
    }
  }
  const data = Buffer.alloc(w * h * 4, 255);
  for (let y = 0; y < h; y++) {
    for (let x = 0; x < w; x++) {
      const to = (y * w + x) * 4;
      if (kind === 3) {
        const place = (lines[y * row + (x * bits >> 3)] >> (8 - bits - (x * bits & 7))) & ((1 << bits) - 1);
        table.copy(data, to, place * 3, place * 3 + 3);
        if (place < clear.length) data[to + 3] = clear[place];
      } else lines.copy(data, to, y * row + x * bytes, y * row + (x + 1) * bytes);
    }
  }
  return { w, h, data };
}

// The nearest colours that a board's screen has.
function asOnBoard(image) {
  for (let i = 0; i < image.data.length; i++) {
    const steps = [31, 63, 31, 1][i % 4];
    image.data[i] = Math.round(Math.floor((image.data[i] * steps + 127) / 255) * 255 / steps);
  }
  return image;
}

// How two pictures differ, in words, or null.
function difference(one, other, board) {
  if (fs.readFileSync(one).equals(fs.readFileSync(other))) return null;
  const a = board ? asOnBoard(pixels(one)) : pixels(one), b = pixels(other);
  if (a.w !== b.w || a.h !== b.h) return `${a.w}x${a.h} and ${b.w}x${b.h}`;
  let count = 0, left = a.w, top = a.h, right = 0, bottom = 0;
  for (let i = 0; i < a.w * a.h; i++) {
    if (a.data.readUInt32LE(i * 4) === b.data.readUInt32LE(i * 4)) continue;
    const x = i % a.w, y = (i - x) / a.w;
    count++;
    left = Math.min(left, x); right = Math.max(right, x);
    top = Math.min(top, y); bottom = Math.max(bottom, y);
  }
  return count ? `${count} pixels, between ${left},${top} and ${right},${bottom}` : null;
}

function compare(one, other, board) {
  const list = (folder) => fs.readdirSync(folder).filter((f) => f.endsWith('.png'));
  const all = [...new Set([...(board ? [] : list(one)), ...list(other)])].sort();
  let wrong = 0;
  for (const name of all) {
    const files = [one, other].map((folder) => path.join(folder, name));
    const missing = files.find((f) => !fs.existsSync(f));
    const why = missing ? 'only in one of them' : difference(...files, board);
    if (why) { wrong++; console.log(`  ${name}: ${why}`); }
  }
  if (!all.length) throw new Error('there are no pictures');
  console.log(wrong ? `${wrong} of ${all.length} pictures differ` : `all ${all.length} pictures are the same, pixel by pixel`);
  return wrong ? 1 : 0;
}

(async () => {
  if (what === 'compare' && args.length === 2) return compare(...args);
  if (what === 'compare' && args.length === 3 && args[2] === '--board') return compare(args[0], args[1], true);
  if (what !== 'windows' && what !== 'web') {
    console.error('node tests/game/pictures.js windows | web | compare <folder> <folder>');
    return 2;
  }
  const game = require(path.join(option('--of', root), 'tools', 'game.js'));
  const folder = option('--to', path.join(root, 'build', 'day-' + what));
  fs.mkdirSync(temp, { recursive: true });
  const began = Date.now();
  let taken;
  try {
    taken = await (what === 'web' ? web : windows)(game, folder);
  } finally {
    try { fs.rmSync(temp, { recursive: true, force: true, maxRetries: 10, retryDelay: 300 }); } catch (e) { console.log('left behind:', temp, e.code); }
  }
  console.log(`${taken.count} pictures in ${((Date.now() - began) / 1000).toFixed(0)} s: ${folder}`);
  if (taken.wrong) console.error(taken.wrong);
  return taken.wrong ? 1 : 0;
})().then((code) => { process.exitCode = code; setTimeout(() => process.exit(code), 500).unref(); }, (e) => { console.error('pictures: ' + e.message); process.exit(1); });
