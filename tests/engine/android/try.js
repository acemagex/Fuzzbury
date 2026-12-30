// Tries the engine test as an Android app: installs it, starts it, taps the pet, turns the device, leaves
// and comes back, ends it and starts it again. Each step has to show in what the program prints, and
// leaves a picture.
//
//   node tests/engine/android/try.js      after tools/android/build.js, with one emulator running
//
// Pictures, the device's log and result.json go into build/android/ beside the app.
'use strict';
const fs = require('fs');
const path = require('path');
const { execFileSync, spawn } = require('child_process');

const out = path.join(__dirname, '..', '..', '..', 'build', 'android');
const app = JSON.parse(fs.readFileSync(path.join(out, 'app.json'), 'utf8'));
const START = `${app.app}/org.love2d.android.GameActivity`;
// Seconds. The emulator translates the app's ARM code, draws without a graphics chip, and is busy with
// itself for a while after its first start.
const PATIENCE = 60; // until the program says something
const LIMIT = 120; // for one command; installing takes the longest

// Every command has its time limit, and a slow one is named: a swamped emulator otherwise just stands there.
function adbBytes(...args) {
  const began = Date.now();
  try {
    return execFileSync('adb', args, { maxBuffer: 1 << 28, timeout: LIMIT * 1000 });
  } finally {
    const took = (Date.now() - began) / 1000;
    if (took > 5) console.log(`  (${took.toFixed(0)} s: adb ${args.join(' ').slice(0, 80)})`);
  }
}
const adb = (...args) => adbBytes(...args).toString().trim();
const shell = (line) => adb('shell', line);
const sleep = (seconds) => Atomics.wait(new Int32Array(new SharedArrayBuffer(4)), 0, 0, seconds * 1000);
const result = { app, device: {}, steps: {} };
const LOG = path.join(out, 'device.log');
let listener;

function step(name, facts) {
  result.steps[name] = facts;
  console.log(name, JSON.stringify(facts));
}

function picture(name, before = '') {
  fs.writeFileSync(path.join(out, name + '.png'), adbBytes('exec-out', before + 'screencap -p'));
}

// Android's log runs into a file from the start: asking the device for it takes seconds each time.
function listen() {
  adb('logcat', '-c');
  listener = spawn('adb', ['logcat'], { stdio: ['ignore', fs.openSync(LOG, 'w'), 'ignore'] });
}
const heard = () => fs.readFileSync(LOG, 'utf8').split('\n').slice(0, -1); // the last line may be half there

// Everything the program has printed since `mark`; print() lands in Android's log.
const printed = (mark = 0) => heard().filter((l) => l.includes('[LOVE]')).slice(mark);

function waitFor(what, mark, fits = () => true) {
  const until = Date.now() + PATIENCE * 1000;
  for (;;) {
    for (const line of printed(mark)) {
      const found = line.match(what);
      if (found && fits(found)) return found;
    }
    if (Date.now() > until) throw new Error(`${what} never came. The program printed:\n${printed().join('\n') || '(nothing)'}`);
    sleep(0.3);
  }
}

// A tap goes to whatever is in front, so ask before each one. After a slow return the program comes late. And a
// slow Android complains about its own programs ("System UI isn't responding"): that window lies over every app,
// and stays until somebody presses "Wait".
function waitForFront() {
  const until = Date.now() + PATIENCE * 1000;
  const page = '/data/local/tmp/window.xml';
  for (;;) {
    // "displays", because without it Android also tells what was in front when something last broke down.
    const front = shell('dumpsys window displays | grep mCurrentFocus= || true');
    if (front.includes(app.app)) return;
    if (Date.now() > until) throw new Error('the program is not in front, but ' + front);
    if (front.includes('Application Not Responding')) {
      const seen = shell(`rm -f ${page}; uiautomator dump ${page} 2>&1; cat ${page} || true`);
      const wait = seen.match(/resource-id="android:id\/aerr_wait"[^>]*bounds="\[(\d+),(\d+)\]\[(\d+),(\d+)\]"/);
      console.log(`  (Android's own complaint covers the screen; ${wait ? 'pressing Wait' : 'its button is not to be seen yet'})`);
      if (wait) shell(`input tap ${(+wait[1] + +wait[3]) >> 1} ${(+wait[2] + +wait[4]) >> 1}`);
    }
    sleep(1);
  }
}

function start() {
  const mark = printed().length;
  shell(`am start -W -n ${START}`);
  const [, kept, w, h] = waitFor(/\[ready\] (\d+) pats kept, (\d+)x(\d+)/, mark);
  waitForFront();
  return { kept: +kept, w: +w, h: +h };
}

// Taps the pet's middle, reckoned as in main.lua's layout(). The program's window lies between Android's
// bars, which differ; taking them for equally thick is near enough for the pet. A picture has to come in
// the same breath, because the hop lasts half a second.
function tap({ w, h }, name) {
  waitForFront();
  const mark = printed().length;
  const scale = Math.max(1, Math.floor(Math.min(w, h) / 80));
  const ground = Math.floor(Math.ceil(h / scale) * 0.72);
  const [short, long] = result.device.screen.split('x').map(Number).sort((a, b) => a - b);
  const [wide, high] = w > h ? [long, short] : [short, long];
  const touch = `input tap ${Math.floor(wide / 2)} ${Math.floor((high - h) / 2 + (ground - 6.5) * scale)}`;
  if (name) picture(name, touch + '; ');
  else shell(touch);
  const [, pats, by] = waitFor(/\[pat\] (\d+) by (\w+)/, mark);
  waitFor(/\[save\] (\d+)/, mark);
  return { pats: +pats, by };
}

function must(right, what) {
  if (!right) throw new Error(what);
}

function main() {
  const property = (name) => shell(`getprop ${name}`);
  result.device = {
    android: property('ro.build.version.release'),
    api: +property('ro.build.version.sdk'),
    processors: property('ro.product.cpu.abilist'),
    screen: shell('wm size').replace(/^.*: /, ''),
  };
  console.log(result.device);
  shell('settings put global hide_error_dialogs 1'); // no new complaints; one that is open already stays
  shell('settings put system accelerometer_rotation 1');
  listen();

  adb('install', path.join(out, 'app.apk'));
  const permissions = shell(`dumpsys package ${app.app}`).match(/android\.permission\.\w+/g) || [];
  step('installed', { permissions });
  must(permissions.length === 0, 'Android gave the app a permission');
  // Android's sound service hears of a new app a few seconds late. An app that starts before that is refused
  // its sound, and LÖVE asks only once in every start.
  sleep(10);

  const upright = start();
  sleep(3);
  picture('1-started');
  step('started', upright);
  must(upright.kept === 0 && upright.h > upright.w, 'the first start is not upright with 0 pats');

  const first = tap(upright, '2-tapped');
  step('tapped', first);
  must(first.pats === 1 && first.by === 'touch', 'the first tap did not count once');
  sleep(1);
  must(tap(upright).pats === 2, 'the second tap did not count once');

  const beforeTurn = printed().length;
  adb('emu', 'rotate');
  const wide = (size) => +size[1] > +size[2]; // Android's bars coming or going change the size too
  const [, w, h] = waitFor(/\[size\] (\d+)x(\d+)/, beforeTurn, wide).map(Number);
  sleep(3);
  picture('3-turned');
  step('turned', { w, h, ...tap({ w, h }) });
  must(result.steps.turned.pats === 3, 'the tap after turning did not count');

  const beforeLeaving = printed().length;
  shell('input keyevent HOME');
  shell('cmd uimode night yes'); // the evening's dark mode must not start the game anew
  sleep(5);
  picture('4-left');
  shell(`am start -W -n ${START}`);
  sleep(3);
  const back = tap({ w, h });
  const anew = printed(beforeLeaving).some((l) => l.includes('[ready]'));
  step('left and came back', { ...back, startedAnew: anew });
  must(back.pats === 4 && !anew, 'it did not come back as it was');

  shell(`am force-stop ${app.app}`);
  must(!shell(`pidof ${app.app} || true`), 'it did not end');
  sleep(1);
  const again = start();
  sleep(3);
  picture('5-started-again');
  step('started again', { ...again, ...tap(again) });
  must(again.kept === 4, 'the pats were lost');
  must(result.steps['started again'].pats === 5, 'the tap after the second start did not count');

  // On a machine this slow the chirp can be over before the program looks whether it plays, and then it
  // says nothing. So once is enough.
  const count = (what) => heard().filter((l) => l.includes(what)).length;
  step('sound', { taps: count('[pat]'), heard: count('[sound] it plays'), refused: count('Failed to open playback device') });
  must(result.steps.sound.heard > 0, 'no tap made a sound');
  step('pictures', { frames: printed().filter((l) => l.includes('[frames]')).map((l) => l.replace(/^.*\[frames\] /, '')) });
}

let problem = null;
try { main(); } catch (e) { problem = e; }
try {
  if (listener) listener.kill();
  result.errors = heard().filter((l) => /FATAL EXCEPTION|Fatal signal|\[LOVE\].*(Error|failed)/.test(l));
  if (!problem && result.errors.length) problem = new Error('errors in the log:\n' + result.errors.join('\n'));
  if (problem) picture('problem');
} catch (e) { problem = problem || e; }
result.passed = !problem;
fs.writeFileSync(path.join(out, 'result.json'), JSON.stringify(result, null, 2) + '\n');
console.log(problem ? 'FAILED' : 'passed');
if (problem) { console.error(problem); process.exitCode = 1; }
