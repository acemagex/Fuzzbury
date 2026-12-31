// Plays the iPhone app in Apple's simulator, with touches from outside, and writes down what it finds.
//
//   DEVICES="iPhone iPad" PARTS="adopt turn" node tests/game/iphone/app.js 18.5 [minutes]    on a Mac with Xcode
//   node tests/game/iphone/app.js stand-in                                                   a rehearsal, here
//
// GitHub's Mac runs it, .github/workflows/iphone-app.yml, with the app of tools/iphone/build.js. A run takes
// long: rehearse first. The stand-in is the real game without a phone (app-stand-in.js), so it tries this test and what
// love2d/main.lua does on an iPhone, but nothing of Apple's.
//
// adopt     the first start: a name typed on our own keys, an adoption
// care      feeding, playing, washing, a nap, stroking, each with its save and its sound
// turn      to both sides, an iPad upside down too: nothing to touch lies under the notch or the bar at the bottom
// away      to the home screen while the radio plays, and back by the app's icon
// again     ended without a goodbye; the next start finds the pet
// sideways  the same, started while the phone is held sideways
// backup    what must not get into a backup is marked; without it, as after a new phone, the pet is there under a new hand
// full      a first start on a phone that had no room to make the folder device/: the game makes it and saves
//
// A part that fails doesn't stop the others. The game says where its buttons are ("[spots]", see game/app.lua).
// Everything lands in build/iphone/: result.txt, what the game printed, the hand's log, and the pictures. The last line
// says whether the game or the machine was at fault. The rehearsal can hang too: HANGS="silent:3 stuck:5 gone:7" is an
// app that says nothing at its third start, only the system's line at its fifth, and is gone after it at its seventh.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const { spawn } = require('child_process');
const { room, silence, fault, verdict } = require('./machine.js');

const [system = 'stand-in', most] = process.argv.slice(2);
const rehearsal = system === 'stand-in';
const minutes = Number(most) || 20;
const devices = (process.env.DEVICES || 'iPhone iPad').split(/\s+/).filter(Boolean);
const wanted = (process.env.PARTS || '').split(/\s+/).filter(Boolean);
const NAMES = { 18.5: { iPhone: 'iPhone 16e', iPad: 'iPad (A16)' }, 27.2: { iPhone: 'iPhone 17', iPad: 'iPad (A16)' } };
const NAME = 'Quap';
const APP = 'test.fuzzbury';

const root = path.join(__dirname, '..', '..', '..');
const app = path.join(root, 'build', 'iphone-app', 'Fuzzbury.app');
const folder = path.join(root, 'build', 'iphone');
const wait = (ms) => new Promise((r) => setTimeout(r, rehearsal ? Math.min(ms, 50) : ms));
const began = Date.now();
const written = [];
const say = (...a) => {
  const line = `${((Date.now() - began) / 1000).toFixed(0).padStart(4)} s  ${a.join(' ')}`;
  written.push(line);
  console.log(line);
};
const { blame, hung, last: verdict_line } = verdict(say);
function must(right, what) { if (!right) throw fault('game', what); }

// ---- The phone, and the app on it ----

// What simulator.js can't do yet, because Safari's page didn't need it.
function withApp(phone) {
  const { simctl, run } = phone;
  return Object.assign(phone, {
    install: () => simctl(180, 'install', phone.id, app),
    uninstall: () => simctl(60, 'uninstall', phone.id, APP),
    // The folder with the saves; the simulator keeps it among the Mac's own files.
    saves: async () => path.join((await simctl(60, 'get_app_container', phone.id, APP, 'data')).trim(), 'Library', 'Application Support', 'fuzzbury'),
    // Starts the app and passes on what it prints. Gives an object that has `ended` once the app is gone.
    launch(hear) {
      return follow(spawn('xcrun', ['simctl', 'launch', '--console', phone.id, APP], { stdio: ['ignore', 'pipe', 'pipe'] }), hear);
    },
    back: () => simctl(60, 'launch', phone.id, APP), // an app that runs already only comes to the front
    pid: async () => (await phone.running('Fuzzbury.app/Fuzzbury'))[0] || 0,
    async end() {
      const id = await phone.pid();
      must(id, 'the app does not run, so it cannot be ended');
      process.kill(id, 'SIGKILL');
    },
    marks: (what) => run(20, 'xattr', '-l', what),
    log: () => simctl(90, 'spawn', phone.id, 'log', 'show', '--last', '2m', '--style', 'compact', '--predicate', 'process == "Fuzzbury"'),
  });
}
function follow(child, hear) {
  const one = { ended: false, drop: () => child.kill('SIGKILL') };
  for (const stream of [child.stdout, child.stderr]) {
    let rest = '';
    stream.on('data', (d) => {
      const lines = (rest + d).split(/\r?\n/);
      rest = lines.pop();
      lines.forEach(hear);
    });
  }
  child.on('close', () => { one.ended = true; });
  return one;
}

let phone, kind, glass, side, running, heard;

async function until(what, seconds, look) {
  for (const end = Date.now() + seconds * room * 1000; ;) {
    const found = look();
    if (found) return found;
    if (running.ended) throw fault('game', `the app is gone while waiting for ${what}. Its last words:\n${heard.slice(-15).join('\n')}`);
    if (Date.now() > end) throw fault('late', `${what} never came in ${seconds * room} s. The last that was heard:\n${heard.slice(-15).join('\n') || '(nothing)'}`);
    await new Promise((r) => setTimeout(r, 40));
  }
}
const said = (what, mark, seconds = 20) => until(what, seconds, () => heard.slice(mark).map((l) => l.match(what)).find(Boolean));
const last = (what) => heard.map((l) => l.match(what)).filter(Boolean).pop();
const screen = () => (last(/^\[spots\] (\w+)/) || [])[1];
const spots = () => last(/^\[spots\] \w+ (.*)/)[1].split(' ').map((s) => s.match(/^(.+)=(-?\d+),(-?\d+)$/)).map(([, id, x, y]) => ({ id, x: +x, y: +y }));
function view() {
  const [w, h, free_w, free_h, x, y] = last(/^\[view\] (\d+)x(\d+), free (\d+)x(\d+) at (\d+),(\d+)/).slice(1).map(Number);
  return { w, h, left: x, top: y, right: w - x - free_w, bottom: h - y - free_h };
}

// Starts the app and waits for its first line, whoever prints it: the system does so before the game can. An app without
// one hasn't begun, and is started once again. After that line nothing is forgiven any more.
async function begin() {
  for (let left = 1; ; left--) {
    const seconds = left ? silence : 2 * silence, mark = heard.length;
    let given_up = false;
    const mine = running = phone.launch((line) => { if (line && !given_up) heard.push(line); });
    const lines = () => heard.slice(mark).filter((l) => l !== '' && !/^test\.fuzzbury: \d+$/.test(l)); // simctl's own, about the number
    const refused = () => lines().some((l) => /^An error was encountered processing the command/.test(l)); // simctl's own too
    for (const end = Date.now() + seconds * 1000; !mine.ended && !lines().length && Date.now() < end;) await new Promise((r) => setTimeout(r, 40));
    if (lines().length && !refused()) return mark;
    if (mine.ended && !refused()) throw fault('game', 'the app is gone without a word');
    if (refused()) await wait(1000); // for the rest of what it says
    const there = await phone.pid().catch(() => 0);
    const what = refused() ? 'the simulator refused to start the app: ' + lines().join(' ') : `no sign of life from the app in ${seconds} s, its program ${there ? 'is there' : "isn't there"}`;
    fs.writeFileSync(path.join(folder, `${kind}-silent-${mark}.txt`), await phone.log().catch((e) => e.message));
    given_up = true;
    mine.drop();
    await phone.end().catch(() => {}); // it may not have come that far
    running = null;
    if (!left) throw fault(refused() ? 'unclear' : 'machine', what + ', twice');
    hung(what + '. It is started once again');
    await wait(3000);
  }
}

// Gives how the app found its home.
async function start() {
  const at = Date.now(), mark = await begin();
  const [ready] = await said(/^\[ready\] .*/, mark, 90);
  await said(/^\[spots\]/, mark);
  say(`${ready} after ${((Date.now() - at) / 1000).toFixed(1)} s | ${last(/^\[view\] .*/)[0]}`);
  return (await said(/^\[home\] (\w+)/, mark))[1];
}

// Nothing to touch may lie where the notch, a round corner or the bar at the bottom is.
function clear() {
  const v = view(), hidden = spots().filter(({ x, y }) => x < v.left || y < v.top || x > v.w - v.right || y > v.h - v.bottom);
  must(!hidden.length, `on "${screen()}" these lie outside of what is free: ${hidden.map((s) => `${s.id} at ${s.x},${s.y}`).join(' ')} (${last(/^\[view\] .*/)[0]})`);
}
async function picture(name) {
  try { await phone.picture(path.join(folder, `${kind}-${name}.png`)); } catch (e) { say('no picture:', e.message.slice(0, 300)); }
}

// ---- Touching it ----

// The hand counts from the corner of the glass. Whether that turns along with the phone depends on what lies below, so
// the first tap after turning tries: as it is seen, or as it lies on the upright phone.
const flat = (x, y) => [x, y];
const ways = {
  up: [flat],
  left: [flat, (x, y) => [glass.w - y, x], (x, y) => [y, glass.h - x]],
  right: [flat, (x, y) => [y, glass.h - x], (x, y) => [glass.w - y, x]],
  down: [flat, (x, y) => [glass.w - x, glass.h - y]],
};
let way;
async function tap(id) {
  const spot = spots().find((s) => s.id === id);
  must(spot, `there is nothing to tap called ${id} on "${screen()}": ${spots().map((s) => s.id).join(' ')}`);
  const v = view(), sharp = Math.min(v.w, v.h) / Math.min(glass.w, glass.h), mark = heard.length;
  await phone.tap(...way[side](spot.x / sharp, spot.y / sharp).map((n) => n.toFixed(1)));
  return mark;
}
async function open(id, name) {
  await said(new RegExp(`^\\[spots\\] ${name} `), await tap(id));
  clear();
}
async function turn(to) {
  await phone.turn(to);
  side = to;
  const wide = to === 'left' || to === 'right';
  await until(`a ${wide ? 'wide' : 'high'} picture`, 20, () => { const v = view(); return wide ? v.w > v.h : v.h > v.w; });
  await wait(2500); // until the phone has done turning
  clear();
  await find_way();
}
async function find_way() {
  must(screen() === 'home', `turned on the screen "${screen()}"`);
  for (const [i, one] of ways[side].entries()) {
    way[side] = one;
    const mark = await tap('settings');
    if (!await said(/^\[spots\] settings /, mark, i + 1 < ways[side].length ? 4 : 20).catch(() => null)) continue;
    clear();
    if (i) say(`held ${side}, the hand needs its way number ${i}`);
    return open('back', 'home');
  }
  throw fault('late', `held ${side}, no tap lands`);
}

// Does something for the pet: the game has to do it and to have it on the disk. Gives how many deeds the home has seen.
async function care(what, id = what) {
  const mark = await tap(id);
  await said(new RegExp(`^\\[deed\\] ${what} \\d+`), mark, 10);
  return +(await said(/^\[save\] (\d+)/, mark, 10))[1];
}
// The pet walks about. When a card closes, the game says anew where everything is.
async function stroke() {
  await open('settings', 'settings');
  await open('back', 'home');
  return care('stroke', 'pet');
}
// Every part begins at home and upright, whatever the one before has left behind.
async function home() {
  if (!running || running.ended) await start();
  if (side !== 'up') { await phone.turn('up'); side = 'up'; await wait(3000); }
  if (!last(/^\[(here|away)\]/) || last(/^\[(here|away)\]/)[1] === 'here') { /* it is in front */ } else { await phone.back(); await wait(2000); }
  if (screen() === 'adopt') await said(/^\[save\]/, await tap('adopt'));
  else if (screen() === 'name') { await open('done', 'adopt'); return home(); } else if (screen() !== 'home') await open('back', 'home');
}

// What the newest save says: the pet, and the deeds of each device's hand.
async function saved() {
  const saves = await phone.saves(), all = fs.readdirSync(saves, { recursive: true }).map((f) => f.replace(/\\/g, '/')).sort();
  const copies = all.filter((f) => /^home-[ab]\.txt$/.test(f)).map((f) => fs.readFileSync(path.join(saves, f), 'utf8'));
  const text = copies.sort((a, b) => +a.split(' ')[1] - +b.split(' ')[1]).pop() || '';
  const pick = (what) => (text.match(what) || [])[1];
  const hand = path.join(saves, 'device', 'hand.txt');
  return {
    files: all, pet: pick(/^pet (\w+) /m), name: pick(/^pet \w+ name (.*)$/m), species: pick(/^pet \w+ species (.*)$/m),
    hand: fs.existsSync(hand) ? fs.readFileSync(hand, 'utf8') : null,
    deeds: Object.fromEntries([...text.matchAll(/^hand (\w+) deeds (\d+)$/gm)].map((m) => [m[1], +m[2]])),
  };
}

// ---- The parts ----

const parts = {
  async adopt() {
    const state = await start(), v = view();
    must(state === 'new' && screen() === 'adopt', `the first start is "${state}" on the screen "${screen()}"`);
    must(v.w / glass.w === v.h / glass.h && Number.isInteger(v.w / glass.w), `the game has ${v.w}x${v.h} pixels of a glass with ${glass.w}x${glass.h} points`);
    must(v.bottom > 0 && (v.top > 0 || kind === 'iPad'), 'nothing is kept free of the notch or the bar');
    clear();
    await wait(1500);
    await picture('1-first-start');
    await open('name', 'name');
    for (let i = 0; i < 8; i++) await tap('delete'); // the longest suggested name has 8 letters
    for (const letter of NAME.toLowerCase()) await tap('key_' + letter);
    await wait(500);
    await picture('2-name');
    await open('done', 'adopt');
    const mark = await tap('adopt');
    await said(/^\[deed\] adopt/, mark);
    await said(/^\[save\] 1$/, mark);
    await said(/^\[spots\] home /, mark);
    clear();
    const now = await saved();
    must(now.name === NAME, `saved is ${JSON.stringify(now)}`);
    return `${now.name}, a ${now.species}; free: ${JSON.stringify(v)}`;
  },

  async care() {
    await home();
    const mark = heard.length;
    for (const what of ['feed', 'play', 'wash', 'nap']) await care(what);
    await picture('3-home');
    const deeds = await stroke();
    const mine = await saved();
    must(mine.deeds[mine.hand] === deeds, `the game counts ${deeds} deeds, the save has ${JSON.stringify(mine.deeds)}`);
    await wait(1000);
    const sounds = heard.slice(mark).map((l) => l.match(/^\[(no sound|sound)\] (\w+)/)).filter(Boolean);
    must(sounds.some((m) => m[1] === 'sound'), 'nothing could be heard: ' + sounds.map((m) => m[0]).join(', '));
    return `${deeds} deeds, ${sounds.map((m) => m[0]).join(' ')}`;
  },

  async turn() {
    await home();
    const seen = [];
    for (const to of [...(kind === 'iPad' ? ['down'] : []), 'left', 'right', 'up']) {
      await turn(to);
      if (to !== 'up') await picture('4-held-' + to);
      if (to === 'left') {
        await open('settings', 'settings');
        await picture('4-held-left-card');
        await open('back', 'home');
      }
      seen.push(`${to} ${last(/^\[view\] (.*)/)[1]}`);
    }
    return seen.join(' | ');
  },

  async away() {
    await home();
    await open('settings', 'settings');
    await open('back', 'home');
    const radio = spots().find((s) => s.id.startsWith('radio_')).id;
    // A tap that went astray while the phone was turned may have switched it on already. The file comes with the first change.
    const settings = path.join(await phone.saves(), 'settings.txt');
    if (fs.existsSync(settings) && /^music [1-9]/m.test(fs.readFileSync(settings, 'utf8'))) await tap(radio);
    let mark = await tap(radio);
    await said(/^\[sound\] radio/, mark, 90); // the first time it makes its tune
    const [tune] = last(/^\[music\] .*/);
    const pid = await phone.pid();
    mark = heard.length;
    await phone.home();
    await said(/^\[away\]/, mark, 15);
    await wait(4000);
    let how = 'by its icon';
    try { await phone.open_icon('Fuzzbury', (name) => picture('5-' + name)); await said(/^\[here\]/, mark, 10); } catch (e) {
      how = 'by simctl';
      say('not by its icon:', e.message.slice(0, 300));
      await phone.back();
    }
    await said(/^\[here\]/, mark, 15);
    await wait(1500);
    await picture('5-back');
    must(await phone.pid() === pid && !heard.slice(mark).some((l) => l.startsWith('[ready]')), 'it started anew');
    await tap(radio);
    await said(/^\[sound\] radio/, await tap(radio));
    await tap(radio);
    await stroke();
    return `${tune}; back ${how}, the same program`;
  },

  async again() {
    await home();
    const before = await saved();
    await phone.end();
    await until('its end', 15, () => running.ended);
    const state = await start(), found = screen();
    await wait(1000);
    await picture('6-started-again');
    must(state === 'fine' && found === 'home', `the second start is "${state}" on the screen "${found}"`);
    const deeds = await stroke(), after = await saved();
    must(after.pet === before.pet && after.name === before.name, `another pet: ${JSON.stringify(after)}`);
    must(after.hand === before.hand && after.deeds[after.hand] === deeds && deeds === before.deeds[before.hand] + 1, `saved is ${JSON.stringify(after)}`);
    return `${after.name}, ${deeds} deeds, one hand`;
  },

  async sideways() {
    await home();
    await turn('left');
    await phone.end();
    await until('its end', 15, () => running.ended);
    const state = await start();
    await wait(2500);
    await picture('7-started-sideways');
    const v = view();
    must(state === 'fine' && v.w > v.h, `started "${state}", ${JSON.stringify(v)}`);
    clear();
    await find_way();
    await stroke();
    await turn('up');
    return JSON.stringify(v);
  },

  async backup() {
    await home();
    const before = await saved(), saves = await phone.saves();
    const alone = before.files.filter((f) => /(hand|cloud)\.txt$/.test(f));
    must(before.hand && alone.every((f) => f.startsWith('device/')), 'they lie outside of the marked folder: ' + alone.join(' '));
    const marks = (await phone.marks(path.join(saves, 'device'))).trim(), others = (await phone.marks(saves)).trim();
    must(/exclude/i.test(marks), 'the folder has no mark: ' + (marks || 'nothing'));
    must(!/exclude/i.test(others), 'the saves have the mark too: ' + others);
    // As on a new phone: the app is installed, and what a backup had is put back.
    const kept = before.files.filter((f) => f !== 'device' && !f.startsWith('device/')).map((f) => [f, fs.readFileSync(path.join(saves, f))]);
    await phone.end();
    await until('its end', 15, () => running.ended);
    await phone.uninstall();
    await phone.install();
    const there = await phone.saves();
    fs.mkdirSync(there, { recursive: true });
    for (const [f, bytes] of kept) fs.writeFileSync(path.join(there, f), bytes);
    const state = await start();
    must(state === 'fine', `the restored home is "${state}"`);
    await stroke();
    await picture('8-from-a-backup');
    const after = await saved();
    must(after.pet === before.pet && after.name === before.name, `another pet: ${JSON.stringify(after)}`);
    must(after.hand && after.hand !== before.hand, 'the hand is the old one');
    must(after.deeds[before.hand] === before.deeds[before.hand] && after.deeds[after.hand] === 1, `the deeds are counted wrongly: ${JSON.stringify(after.deeds)}`);
    return `in a backup: ${kept.map(([f]) => f).join(' ')}; not: ${alone.join(' ')} (${marks.split('\n')[0]}); ${after.name} is back under a new hand`;
  },

  async full() {
    await home();
    await phone.end();
    await until('its end', 15, () => running.ended);
    await phone.uninstall();
    await phone.install();
    // Gone before the start, and once more after it, because on a Mac the app has just made it (tools/iphone/main.m).
    const device = path.join(await phone.saves(), 'device');
    const gone = () => fs.rmSync(device, { recursive: true, force: true });
    gone();
    const first = await start();
    gone();
    must(first === 'new' && !fs.existsSync(device), `the first start is "${first}", the folder is ${fs.existsSync(device) ? 'there' : 'gone'}`);
    const mark = await tap('adopt');
    await said(/^\[save\]/, mark);
    await said(/^\[spots\] home /, mark);
    await stroke();
    const before = await saved();
    must(before.hand, 'the hand was not kept: ' + before.files.join(' '));
    await phone.end();
    await until('its end', 15, () => running.ended);
    const state = await start(), deeds = await stroke(), after = await saved();
    must(state === 'fine' && after.pet === before.pet && after.hand === before.hand, `the next start is "${state}": ${JSON.stringify(after)}`);
    const marks = (await phone.marks(device)).trim();
    must(/exclude/i.test(marks), 'the next start did not mark the folder: ' + (marks || 'nothing'));
    return `${after.name}, ${deeds} deeds, one hand (${marks.split('\n')[0]})`;
  },
};

// ---- One device after the other ----

async function play(what) {
  kind = what;
  [heard, running, side, way] = [[], null, 'up', { up: flat }];
  if (rehearsal) phone = require('./app-stand-in.js')(kind, folder, follow);
  else phone = withApp(await require('./simulator.js')(NAMES[system][kind], system, folder, say, hung));
  let played = 0;
  try {
    await phone.start();
    await phone.install();
    glass = await phone.front('board');
    say(`${phone.name}: the glass is ${glass.w}x${glass.h} points`);
    for (const [name, todo] of Object.entries(parts)) {
      if (wanted.length && !wanted.includes(name)) continue;
      if (Date.now() - began > minutes * 60000) { say(`NOT TRIED  ${kind} ${name}: ${minutes} minutes are over,`, blame({ whose: 'machine' })); continue; }
      const at = Date.now();
      try {
        const found = await todo();
        say(`ok     ${kind} ${name} (${((Date.now() - at) / 1000).toFixed(0)} s): ${found}`);
        played++;
      } catch (e) {
        say(`WRONG  ${kind} ${name} (${blame(e)}): ${e.stack}`);
        await picture('problem-' + name);
        const log = await phone.log().catch((x) => x.message);
        fs.writeFileSync(path.join(folder, `${kind}-problem-${name}.txt`), log);
        if (running) { // the next part gets an app of its own, or it would fail because of this one
          await phone.end().catch(() => {});
          running.drop();
          running = null;
          await wait(1000);
        }
        if (name === 'adopt') break; // without a pet there is nothing to try
      }
    }
  } finally {
    fs.writeFileSync(path.join(folder, `${kind}-printed.txt`), heard.join('\n') + '\n');
    await phone.stop();
  }
  return played;
}

// Why the system says that the game ended, from its report. SIGTERM_TIMEOUT is no crash: the simulator was shut down, and
// on a slow Mac the game was still busy with a picture. Whatever the system ends goes with SIGKILL; the rest are crashes.
function whyEnded(report) {
  try {
    const { captureTime, exception = {}, termination = {} } = JSON.parse(report.slice(report.indexOf('\n') + 1));
    return { crashed: Boolean(exception.signal) && exception.signal !== 'SIGKILL', why: [captureTime, exception.type, exception.signal, termination.indicator].filter(Boolean).join(', ') };
  } catch (e) { return { crashed: false, why: 'a report that reads differently: ' + e.message }; }
}

function finish() {
  const crashes = path.join(os.homedir(), 'Library', 'Logs', 'DiagnosticReports');
  for (const f of !rehearsal && fs.existsSync(crashes) ? fs.readdirSync(crashes) : []) {
    if (!/^Fuzzbury.*\.ips$/.test(f)) continue;
    fs.copyFileSync(path.join(crashes, f), path.join(folder, f));
    const { crashed, why } = whyEnded(fs.readFileSync(path.join(crashes, f), 'utf8'));
    say(crashed ? `WRONG  it crashed (${blame()}):` : 'the system ended it:', f, why);
  }
  const wrong = verdict_line();
  fs.writeFileSync(path.join(folder, 'result.txt'), written.join('\n') + '\n');
  process.exit(wrong ? 1 : 0);
}

(async () => {
  fs.rmSync(folder, { recursive: true, force: true });
  fs.mkdirSync(folder, { recursive: true });
  if (!rehearsal) must(!/UsageDescription/.test(fs.readFileSync(path.join(app, 'Info.plist'), 'utf8').replace(/<!--[^]*?-->/, '')), 'the app asks for a permission');
  // Between two parts the test looks at the clock itself. This is for a part that hangs, before GitHub cuts the job off.
  setTimeout(() => {
    say(`STOPPED in the middle of a part, after ${minutes + 8} minutes (${blame({ whose: 'late' })})`);
    finish();
  }, (minutes + 8) * 60000);
  try {
    for (const each of devices) if (!await play(each)) break; // where nothing played, the next one would only cost minutes
  } catch (e) { say(`WRONG  (${blame(e)}):`, e.stack); }
  finish();
})();
