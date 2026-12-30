// Plays the game as an Android app in the emulator, with taps from outside.
//
//   node tests/game/android.js [store]      after tools/android/build.js, with one emulator running
//
// It installs app.apk, or with "store" the files that Google's store would send to this emulator.
//
// adopt     the first start: a name typed on our own keys, an adoption, food and play, each with its sound
// turn      all the way around; what the camera covers stays free, and taps still land; locked, it stays upright
// back      the back button closes a card, then leaves the game without ending it; the radio falls silent
// again     Android ends the app; the next start finds the pet
// cloud     Android's backup, the app removed and installed again: the pet is back, the device's label is a new one
// transfer  the same with the rules for copying from phone to phone (Android 12 and later)
// google    the same once more with Google's own copying, in its test mode; only told, since it may be missing
// update    this app over older.apk, an earlier test app: the pet is there, and it is still the same device
//
// A part that fails doesn't stop the others, so that one run tells everything. The game says where its buttons
// are ("[spots]", see game/app.lua). Pictures, what was packed, the device's log and result.json go into
// build/android/ beside the app.
'use strict';
const fs = require('fs');
const path = require('path');
const { execFileSync, spawn } = require('child_process');

const out = path.join(__dirname, '..', '..', 'build', 'android');
const app = JSON.parse(fs.readFileSync(path.join(out, 'app.json'), 'utf8'));
const FILES = process.argv[2] === 'store' ? fs.readdirSync(path.join(out, 'store')).map((f) => path.join(out, 'store', f)) : [path.join(out, 'app.apk')];
const OLDER = path.join(out, 'older.apk');
const SAVES = `/data/data/${app.app}/files/save/${app.folder}`;
const OWN = ['hand.txt', 'cloud.txt']; // belong to this device alone, so they are never in a backup
const NAME = 'Mops';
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
const result = { app, device: {}, parts: {}, problems: [] };
const LOG = path.join(out, 'device.log');
let su = 'su 0 '; // only the test looks into the app's folder: an app itself can't do that
let START; // the app's window, as Android calls it
let listener;

function must(right, what) {
  if (!right) throw new Error(what);
}

function picture(name) {
  fs.writeFileSync(path.join(out, name + '.png'), adbBytes('exec-out', 'screencap -p'));
}

function part(name, todo) {
  const began = Date.now();
  try {
    const found = result.parts[name] = todo();
    const how = /^could not be tried/.test(found) ? 'NOT TRIED' : 'ok    ';
    console.log(`${how} ${name} (${((Date.now() - began) / 1000).toFixed(0)} s)`, JSON.stringify(found));
    return true;
  } catch (e) {
    result.problems.push(`${name}: ${e.message}`);
    console.log(`WRONG  ${name}: ${e.stack}`);
    try { picture('problem-' + name); } catch (_) { /* the device doesn't answer any more */ }
    return false;
  }
}

// ---- What the program says ----

// Android's log runs into a file from the start: asking the device for it takes seconds each time.
function listen() {
  adb('logcat', '-c');
  listener = spawn('adb', ['logcat'], { stdio: ['ignore', fs.openSync(LOG, 'w'), 'ignore'] });
}
const heard = () => fs.readFileSync(LOG, 'utf8').split('\n').slice(0, -1); // the last line may be half there

// Everything the program has printed since `mark`; print() lands in Android's log.
const printed = (mark = 0) => heard().filter((l) => l.includes('[LOVE]')).slice(mark);
const now = () => printed().length;

function waitFor(what, mark, fits = () => true) {
  const until = Date.now() + PATIENCE * 1000;
  for (;;) {
    for (const line of printed(mark)) {
      const found = line.match(what);
      if (found && fits(found)) return found;
    }
    if (Date.now() > until) throw new Error(`${what} never came. Since then the program printed:\n${printed(mark).join('\n') || '(nothing)'}`);
    sleep(0.3);
  }
}

function last(what) {
  const found = printed().map((l) => l.match(what)).filter(Boolean).pop();
  must(found, `the program never printed ${what}`);
  return found;
}
const screen = () => last(/\[spots\] (\w+)/)[1];
function where(id) {
  const spots = last(/\[spots\] .*/)[0];
  const found = spots.match(new RegExp(` ${id}=(-?\\d+),(-?\\d+)`));
  must(found, `there is nothing to tap called ${id}: ${spots}`);
  return found[1] + ' ' + found[2];
}
function view() {
  const [, w, h, free_w, free_h, x, y] = last(/\[view\] (\d+)x(\d+), free (\d+)x(\d+) at (\d+),(\d+)/).map(Number);
  return { w, h, left: x, top: y, right: w - x - free_w, bottom: h - y - free_h };
}

// ---- What the test does ----

const inFront = () => shell('dumpsys window displays | grep mCurrentFocus= || true');

// A tap goes to whatever is in front, so ask before each one. After a slow return the program comes late. And a
// slow Android complains about its own programs ("System UI isn't responding"): that window lies over every app,
// and stays until somebody presses "Wait".
function waitForFront() {
  const until = Date.now() + PATIENCE * 1000;
  const page = '/data/local/tmp/window.xml';
  for (;;) {
    // "displays", because without it Android also tells what was in front when something last broke down.
    const front = inFront();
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

function install(files, ...how) {
  adb(files.length > 1 ? 'install-multiple' : 'install', ...how, ...files);
  START = shell(`cmd package resolve-activity --brief ${app.app}`).split('\n').pop().trim();
  must(START.startsWith(app.app + '/'), 'Android finds nothing to start in the app: ' + START);
}

// Starts the app anew, and gives how it found its home.
function start() {
  const mark = now();
  shell(`am start -W -n ${START}`);
  waitFor(/\[ready\]/, mark);
  waitFor(/\[spots\]/, mark);
  waitForFront();
  return waitFor(/\[home\] (\w+)/, mark)[1];
}

// Taps one spot after the other, all of them on the screen that is open.
function tap(...ids) {
  waitForFront();
  const mark = now();
  shell(ids.map((id) => 'input tap ' + where(id)).join('; '));
  return mark;
}
function open(id, name) {
  waitFor(new RegExp(`\\[spots\\] ${name} `), tap(id));
}
function back(name) {
  const mark = now();
  shell('input keyevent BACK');
  waitFor(new RegExp(`\\[spots\\] ${name} `), mark);
}
// Does something for the pet, and waits until that is on the disk. Gives how many deeds the home has seen.
function care(what) {
  const mark = tap(what);
  waitFor(new RegExp(`\\[deed\\] ${what} \\d+`), mark);
  return +waitFor(/\[save\] (\d+)/, mark)[1];
}
// The pet walks about. When a card closes, the game says anew where everything is.
function stroke() {
  open('settings', 'settings');
  back('home');
  const mark = tap('pet');
  waitFor(/\[deed\] stroke/, mark);
  return +waitFor(/\[save\] (\d+)/, mark)[1];
}
// Every part begins at home, whatever the one before has left behind.
function home() {
  if (!inFront().includes(app.app)) shell(`am start -W -n ${START}`);
  waitForFront();
  if (screen() === 'adopt') waitFor(/\[save\]/, tap('adopt')); // a restore that failed left no pet
  else if (screen() !== 'home') back('home');
}

const files = () => shell(`${su}ls ${SAVES} 2> /dev/null || true`).split('\n').filter(Boolean).sort();
const read = (name) => shell(`${su}cat ${SAVES}/${name}`);

// What the newest save says: the pet, and the deeds of each device's label.
function saved() {
  const copies = files().filter((f) => /^home-[ab]\.txt$/.test(f)).map(read);
  const text = copies.sort((a, b) => +a.split(' ')[1] - +b.split(' ')[1]).pop() || '';
  const pick = (what) => (text.match(what) || [])[1];
  return {
    pet: pick(/^pet (\w+) /m), name: pick(/^pet \w+ name (.*)$/m), species: pick(/^pet \w+ species (.*)$/m),
    deeds: Object.fromEntries([...text.matchAll(/^hand (\w+) deeds (\d+)$/gm)].map((m) => [m[1], +m[2]])),
  };
}

// What Android's sound service says about the app's players: "started", "paused" ...
function players() {
  const uid = shell(`pm list packages -U ${app.app}`).match(/uid:(\d+)/)[1];
  return [...shell('dumpsys audio').matchAll(new RegExp(`u/pid:${uid}/\\d+ state:(\\w+)`, 'g'))].map((m) => m[1]);
}

// ---- Backups ----

const LOCAL = 'com.android.localtransport/.LocalTransport'; // keeps a backup on the device itself, for tests
const GOOGLE = 'com.google.android.gms/.backup.BackupTransportService';
const COPYING = 'com.google.android.gms/.backup.migrate.service.D2dTransport';

function pack() {
  shell('input keyevent HOME'); // not ended: Android backs up no app that was stopped by force
  sleep(2);
  const said = shell(`bmgr backupnow ${app.app} 2>&1`);
  fs.writeFileSync(path.join(out, 'backups.txt'), shell('dumpsys backup')); // to look into when something is odd
  must(said.includes(`Package ${app.app} with result: Success`), 'the backup did not work: ' + said);
}

// The names of the save's files in the backup that lies on the device.
function packed(name) {
  const places = '/data/user_de/0/com.android.localtransport /data/user/0/com.android.localtransport /data/cache /cache';
  const file = shell(`${su}find ${places} -path '*_full/${app.app}' 2> /dev/null || true`).split('\n')[0];
  must(file, 'the backup is nowhere to be found on the device');
  const tar = path.join(out, name + '.tar');
  fs.writeFileSync(tar, adbBytes('exec-out', `${su}cat ${file}`));
  return execFileSync('tar', ['-tf', tar]).toString().split('\n').filter((n) => n && !n.endsWith('/_manifest')).sort();
}

// Removes the app with all it has, installs it again, and waits until Android has put the backup back.
function anew(token) {
  adb('uninstall', app.app);
  install(FILES);
  for (let i = 0; i < 20 && !files().length; i++) sleep(1);
  sleep(3); // until the last file is there
  if (files().length) return 'by itself, right after installing';
  must(token, 'Android put nothing back');
  const said = shell(`bmgr restore ${token} ${app.app} 2>&1`);
  must(files().length, 'nothing came back: ' + said);
  return 'after "bmgr restore"';
}

// After a restore: the same pet, nothing of the old label, and the next deed counts under a new one.
function returned(before, name) {
  const [came, old] = [files(), before.hand];
  must(!came.some((f) => OWN.includes(f)), 'something of the old device came along: ' + came);
  const state = start();
  must(state === 'fine', `the restored home is "${state}"`);
  sleep(2);
  picture(name);
  const deeds = stroke();
  const [after, hand] = [saved(), read('hand.txt')];
  must(after.pet === before.pet && after.name === before.name, `another pet: ${JSON.stringify(after)}`);
  must(hand !== old && /^[a-z0-9]+$/.test(hand), 'the label is the old one');
  must(after.deeds[old] === before.deeds[old] && after.deeds[hand] === 1, `the deeds are counted wrongly: ${JSON.stringify(after.deeds)}`);
  return { came, state, pet: after.name, labels: Object.keys(after.deeds).length, deeds };
}

function roundTrip(name, parameters) {
  home();
  const before = { ...saved(), hand: read('hand.txt') };
  shell('bmgr enable true');
  const chosen = shell(`bmgr transport ${LOCAL} 2>&1`);
  must(chosen.includes('Selected transport'), chosen);
  shell(`settings put secure backup_local_transport_parameters '${parameters}'`);
  pack();
  const inside = packed('backup-' + name);
  const right = files().filter((f) => !OWN.includes(f)).map((f) => `apps/${app.app}/f/save/${app.folder}/${f}`);
  must(OWN.every((f) => files().includes(f)) && JSON.stringify(inside) === JSON.stringify(right), `packed was: ${inside.join(', ')}\nand not: ${right.join(', ')}`);
  return { packed: inside, back: anew(1), ...returned(before, '7-back-' + name) };
}

// As https://developer.android.com/identity/data/testingbackup does it.
function googlesCopying() {
  home();
  const before = { ...saved(), hand: read('hand.txt') };
  let how;
  try {
    shell('settings put secure backup_enable_d2d_test_mode 1');
    shell(`bmgr transport ${COPYING}`);
    shell(`bmgr init ${COPYING}`);
    const chosen = shell('bmgr list transports');
    must(chosen.includes('* ' + COPYING), 'it is not there: ' + chosen);
    pack();
    shell(`bmgr transport ${GOOGLE}`);
    how = anew();
  } catch (e) { return 'could not be tried: ' + e.message; }
  return { back: how, ...returned(before, '7-back-google') };
}

// ---- The parts ----

function adopt() {
  install(FILES);
  const permissions = shell(`dumpsys package ${app.app}`).match(/android\.permission\.\w+/g) || [];
  must(permissions.length === 0, 'Android gave the app a permission: ' + permissions);
  // Android's sound service hears of a new app a few seconds late. An app that starts before that is refused
  // its sound, and LÖVE asks only once in every start.
  sleep(10);

  const state = start();
  must(state === 'new' && screen() === 'adopt', `the first start is "${state}" on the screen "${screen()}"`);
  const seen = view(), size = result.device.screen.split('x').map(Number);
  must(seen.w === size[0] && seen.h === size[1], `the game has ${seen.w}x${seen.h} of the screen's ${size.join('x')}`);
  sleep(2);
  picture('1-first-start');
  open('name', 'name');
  tap(...Array(12).fill('delete'), ...[...NAME.toLowerCase()].map((letter) => 'key_' + letter));
  sleep(1);
  picture('2-name');
  open('done', 'adopt');
  const mark = tap('adopt');
  waitFor(/\[deed\] adopt/, mark);
  waitFor(/\[save\] 1/, mark);
  waitFor(/\[spots\] home /, mark);
  care('feed');
  const deeds = care('play');
  picture('3-home');
  const home = saved();
  must(home.name === NAME && deeds === 3, `saved is ${JSON.stringify(home)}`);
  sleep(2);
  // On a machine this slow a sound can be over before the game looks whether it plays, so one is enough.
  const sounds = printed().map((l) => l.match(/\[(no sound|sound)\] (\w+)/)).filter(Boolean).map((m) => (m[1] === 'sound' ? '' : 'not ') + m[2]);
  must(sounds.some((s) => !s.startsWith('not ')), 'nothing could be heard: ' + sounds);
  return { permissions, view: seen, pet: home.name, species: home.species, deeds, sounds: sounds.join(', '), refused: heard().filter((l) => l.includes('Failed to open playback device')).length };
}

function turn() {
  home();
  const seen = [];
  for (const name of ['upright', 'on its side', 'upside down', 'on its other side', 'upright again']) {
    if (seen.length) adb('emu', 'rotate');
    sleep(seen.length ? 5 : 0);
    seen.push({ name, ...view() });
    if (!name.startsWith('on its')) continue;
    must(view().w > view().h, name + ' the game is not wide');
    picture('4-' + name.replace(/ /g, '-'));
    open('settings', 'settings');
    back('home');
  }
  const [upright, side, , other, end] = seen;
  must(end.h > end.w && end.top === upright.top, 'it did not come back upright: ' + JSON.stringify(end));
  must(side.left === upright.top || side.right === upright.top, 'the camera is not left free: ' + JSON.stringify(seen));
  must(side.left === other.right && side.right === other.left, 'the camera changed sides, and the game did not notice: ' + JSON.stringify(seen));

  // The phone's own lock: laid on its side, the game stays as it is, and turns once the lock is off.
  shell('settings put system accelerometer_rotation 0');
  adb('emu', 'rotate');
  sleep(5);
  const locked = view();
  shell('settings put system accelerometer_rotation 1');
  sleep(5);
  const free = view();
  for (let i = 0; i < 3; i++) adb('emu', 'rotate');
  sleep(5);
  must(locked.h > locked.w, 'it turned although the phone is locked');
  must(free.w > free.h, 'it did not turn when the lock went off, so nothing was tried');
  return { seen, locked: `${locked.w}x${locked.h}` };
}

// While the game is away, the phone gets another look: dark mode, larger letters, another colour. Android then
// opens the window of every app anew that doesn't say it can do without, and LÖVE's program ends itself over that.
const COLOUR = '{"android.theme.customization.color_source":"preset","android.theme.customization.system_palette":"FFB3261E"}';
function newLook(since) {
  shell('cmd uimode night yes');
  shell('settings put system font_scale 1.15');
  if (result.device.api < 31) return; // the phone's colours came with Android 12
  shell(`settings put secure theme_customization_overlay_packages '${COLOUR}'`);
  const told = () => heard().slice(since).some((l) => l.includes(`ApplicationInfo updating for ${app.app}`));
  for (let i = 0; i < PATIENCE && !told(); i++) sleep(1);
  must(told(), 'Android did not change its colour, so nothing was tried');
}

function leave() {
  home();
  const mark = now();
  open('settings', 'settings');
  back('home');
  const radio = tap('radio_\\d+'); // it has a number
  const [, tune] = waitFor(/\[music\] (.*)/, radio);
  waitFor(/\[sound\] radio/, radio);
  sleep(1);
  const playing = players();
  must(playing.includes('started'), 'Android knows of no sound while the radio plays: ' + playing);
  const pid = shell(`pidof ${app.app}`);
  shell('input keyevent BACK');
  for (let i = 0; i < 15 && inFront().includes(app.app); i++) sleep(1);
  must(!inFront().includes(app.app), 'the back button did not leave the game');
  const since = heard().length;
  const rebuilt = () => heard().slice(since).some((l) => / SDL +: onDestroy\(\)/.test(l));
  newLook(since);
  sleep(4);
  picture('5-left');
  const left = players();
  must(!left.includes('started'), 'the radio plays on while the game is gone: ' + left);
  must(shell(`pidof ${app.app} || true`) === pid, 'leaving ended the game');
  shell(`am start -W -n ${START}`);
  waitForFront();
  sleep(2);
  const again = players();
  must(!rebuilt() && !printed(mark).some((l) => l.includes('[ready]')), 'it started anew');
  must(again.includes('started'), 'the radio did not come back: ' + again);
  shell('settings put system font_scale 1.0'); // and once in front of the player's eyes
  sleep(3);
  tap('radio_\\d+');
  must(!rebuilt(), 'it started anew when the letters changed');
  return { tune, playing, left, again };
}

function endAndStart() {
  home();
  const before = saved();
  shell(`am force-stop ${app.app}`);
  must(!shell(`pidof ${app.app} || true`), 'it did not end');
  sleep(1);
  const state = start();
  sleep(2);
  picture('6-started-again');
  must(state === 'fine' && screen() === 'home', `the second start is "${state}" on the screen "${screen()}"`);
  const deeds = care('nap');
  const after = saved();
  must(after.pet === before.pet && after.name === NAME && deeds === 4, `saved is ${JSON.stringify(after)}`);
  return { state, pet: after.name, deeds, labels: Object.keys(after.deeds).length };
}

// An earlier test app, signed with the same key, has a pet; then this one comes as an update.
function update() {
  if (app.older_page < result.device.page) return 'could not be tried: the older app was not made for the memory pages of this Android';
  adb('uninstall', app.app);
  shell('bmgr enable false'); // else Android puts the last backup back
  install([OLDER]);
  const was = START;
  sleep(10);
  must(start() === 'new', 'the older app found a home already');
  waitFor(/\[save\] 1/, tap('adopt'));
  care('feed');
  const before = { ...saved(), hand: read('hand.txt') };
  install(FILES, '-r'); // for that Android ends the app
  sleep(10);
  const state = start();
  sleep(2);
  picture('9-updated');
  must(state === 'fine', `after the update the home is "${state}"`);
  care('play');
  const after = { ...saved(), hand: read('hand.txt') };
  must(after.pet === before.pet && after.name === before.name, `another pet: ${JSON.stringify(after)}`);
  must(after.hand === before.hand && after.deeds[after.hand] === 3, `it counts as another device: ${JSON.stringify(after)}`);
  return { was, is: START, state, pet: after.name, deeds: after.deeds[after.hand] };
}

// Android's own page about the app shows the icon as this Android cuts it, and the name. Only to look at.
function icon() {
  shell(`am start -W -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:${app.app}`);
  for (let i = 0; i < 15 && !inFront().includes('com.android.settings'); i++) sleep(1);
  must(inFront().includes('com.android.settings'), 'the page did not open: ' + inFront());
  sleep(4);
  picture('8-icon');
}

function main() {
  const property = (name) => shell(`getprop ${name}`);
  result.device = {
    android: property('ro.build.version.release'),
    api: +property('ro.build.version.sdk'),
    processors: property('ro.product.cpu.abilist'),
    page: +shell('getconf PAGE_SIZE 2> /dev/null || echo 0'),
    screen: shell('wm size').replace(/^.*: /, ''),
  };
  console.log(result.device);
  if (!shell('su 0 id 2>&1 || true').includes('uid=0')) {
    adb('root');
    adb('wait-for-device');
    su = '';
  }
  shell('settings put global hide_error_dialogs 1'); // no new complaints; one that is open already stays
  shell('settings put secure immersive_mode_confirmations confirmed'); // its hint for the first full screen takes the first tap
  shell('settings put system accelerometer_rotation 1');
  shell('setprop log.tag.BackupXmlParserLogging VERBOSE'); // which rules Android reads, into its log
  listen();

  if (!part('adopt', adopt)) return;
  part('turn', turn);
  part('back', leave);
  part('again', endAndStart);
  part('cloud', () => roundTrip('cloud', 'is_encrypted=true'));
  if (result.device.api >= 31) {
    part('transfer', () => roundTrip('transfer', 'is_device_transfer=true'));
    part('google', googlesCopying);
  }
  part('icon', icon);
  if (fs.existsSync(OLDER)) part('update', update);
}

try { main(); } catch (e) { result.problems.push(e.stack); }
try {
  if (listener) listener.kill();
  const ours = new RegExp(`Process: ${app.app.replace('.', '\\.')}\\b|>>> ${app.app.replace('.', '\\.')} <<<|\\[LOVE\\].*(Error|failed)`);
  result.errors = heard().filter((l) => ours.test(l));
  if (result.errors.length) result.problems.push('errors in the log:\n' + result.errors.join('\n'));
} catch (e) { result.problems.push(e.message); }
result.passed = !result.problems.length;
fs.writeFileSync(path.join(out, 'result.json'), JSON.stringify(result, null, 2) + '\n');
console.log(result.passed ? 'passed' : 'FAILED\n' + result.problems.join('\n\n'));
process.exitCode = result.passed ? 0 : 1;
