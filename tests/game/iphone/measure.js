// Plays the game's web page in the iPhone's Safari, in Apple's simulator, and writes down what it finds.
//
//   node tools/art.js pack && node tools/game.js web
//   node tests/game/iphone/measure.js "iPhone 16e" 18.5 [minutes] [part ...]    on a Mac with Xcode
//   node tests/game/iphone/measure.js stand-in [minutes] [part ...]             here, in a hidden Edge
//
// GitHub's Mac runs it: .github/workflows/iphone.yml. So that a run never hangs, it stops by itself after
// `minutes` (14), one part that fails doesn't keep the others from running, and everything it saw lands
// in build/iphone/: result.txt, notes.json with all that the page reported, the logs and the pictures. The last
// line says whether the game or the machine was at fault.
//
// The rehearsal can hang too: HANGS="silent:2 thrown:3 hidden:4" is a page that never says a word when it is opened the
// second time from outside, one that the browser throws away and loads anew, and one that is hidden while it loads.
//
// The page is the one players would get, with listen.js and report.js put in front of it. The parts build on
// each other; without `start` there is no pet.
'use strict';
const fs = require('fs');
const path = require('path');
const host = require('../../engine/web/host.js');
const { room, silence, fault, verdict, reports } = require('./machine.js');

const args = process.argv.slice(2);
const name = args.shift() || 'stand-in', stand_in = name === 'stand-in';
const system = stand_in ? '' : args.shift();
const minutes = Number(args[0]) ? Number(args.shift()) : 14;
const root = path.join(__dirname, '..', '..', '..');
const site = path.join(root, 'build', 'web');
const folder = path.join(root, 'build', 'iphone');
const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const began = Date.now();
const written = [];
const say = (...a) => {
  const line = `${((Date.now() - began) / 1000).toFixed(0).padStart(4)} s  ${a.join(' ')}`;
  written.push(line);
  console.log(line);
};
const { blame, hung, last } = verdict(say);
const must = (fine, ...what) => { say(fine ? 'ok   ' : 'WRONG', ...what, ...(fine ? [] : [`(${blame()})`])); return fine; };
const failed = (e) => say('WRONG', 'FAILED:', e.message, `(${blame(e)})`);
const s = (ms) => (ms / 1000).toFixed(2) + ' s';

// ---- The web host, and the line to the page ----

const loads = []; // each time a page was loaded: { load, at, notes }
const hungry = {}; // a page that waits for its next order
let orders = 0;
let asked = []; // the files that the browser fetched
const fetched = []; // the same, each with its time
const scripts = [path.join(root, 'tests', 'engine', 'web', 'listen.js'), path.join(__dirname, 'report.js')]
  .map((f) => `<script>${fs.readFileSync(f, 'utf8')}</script>`).join('');
const extra = {
  page: (text) => text.replace('<head>', () => '<head>' + scripts),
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
    if (what === '/elsewhere') { // a page of somebody else's
      answer.writeHead(200, { 'content-type': 'text/html' });
      answer.end(`<!doctype html><head>${scripts}<title>Elsewhere</title></head><body>Somewhere else`);
      return true;
    }
    asked.push(ask.url);
    fetched.push({ at: Date.now(), url: ask.url });
    return false;
  },
};
const server = host(site, extra);
const slow = host(site, { ...extra, speed: 9 });

let page; // the load that is in front now
async function until(what, seconds, look) {
  for (const end = Date.now() + seconds * room * 1000; Date.now() < end; await wait(25)) {
    const found = look();
    if (found) return found;
  }
  throw fault('late', `${what}: not within ${seconds * room} s`);
}
async function run(js, seconds = 30) {
  const id = ++orders, { load, notes } = page;
  (await until('the page asks for an order', seconds, () => hungry[load]))({ id, js });
  const [, , answer] = await until('the page answers', seconds, () => notes.find((n) => n[1] === 'answer' && n[2].id === id));
  if (answer.problem) throw new Error('in the page: ' + answer.problem);
  return answer.value;
}
const printed = (start, after = -1) => page.notes.filter((n) => n[1] === 'log' && n[0] > after && n[2].startsWith(start));
const about = (one) => one.notes[0][2];
const life = (one, what) => one.notes.some((n) => n[1] === 'life' && n[2].startsWith(what));
// The newest page since then that the player can see. One may be loaded while it is still hidden.
const front = (before) => loads.slice(before).reverse().find((l) => !about(l).hidden || life(l, 'shown'));
// Has a page opened from outside and waits for its first line, which is this test's own. A page without one hasn't begun,
// so the browser hangs: it is ended, and the page opened once again. Gives how many loads there were before it.
async function begin(open_it) {
  for (let left = 1; ; left--) {
    const before = loads.length, asked_before = asked.length, seconds = left ? silence : 2 * silence;
    await open_it();
    for (const end = Date.now() + seconds * 1000; loads.length === before && Date.now() < end;) await wait(25);
    if (loads.length > before) return before;
    const what = `no sign of life from the page in ${seconds} s, the browser ${asked.length > asked_before ? 'has fetched ' + asked.slice(asked_before).join(' ') : "hasn't asked for it"}`;
    if (!left) throw fault('machine', what + ', twice');
    await picture('silent-' + before);
    hung(what + '. The browser is ended,', await phone.kill(), 'programs, and the page opened once again');
    await wait(3000);
  }
}
// How far each page since then has come, by its own clock, and what the host was asked for meanwhile.
const steps = (one) => one.notes.filter((n) => n[1] === 'step').map((n) => n[2]);
const took_long = (one) => steps(one).some((what) => /longer than usual/.test(what));
const has_home = (one) => one.notes.some((n) => n[1] === 'log' && n[2].startsWith('[home]'));
const at_storage = (one) => !has_home(one) && steps(one).some((what) => what.startsWith('storage'));
function story(before) {
  const from = loads[before] ? loads[before].at - 3000 : 0;
  return loads.slice(before).map((l) => `\n          load ${loads.indexOf(l) + 1}, first heard ${((l.at - from) / 1000).toFixed(1)} s: `
    + l.notes.filter((n) => ['open', 'step', 'life', 'log', 'error'].includes(n[1])).slice(0, 40).map((n) => `${n[0]} ${n[1] === 'open' ? 'first line' : n[2]}`).join(' | ')).join('')
    + '\n          the host was asked for: ' + (fetched.filter((f) => f.at >= from).map((f) => `${((f.at - from) / 1000).toFixed(1)} s ${f.url}`).join(', ') || 'nothing');
}
// What the system itself says about its browser in the last minutes, for whoever reads it later.
const system_log = async (what) => { try { fs.writeFileSync(path.join(folder, `log-${what}.txt`), await phone.web_log()); } catch (e) { say('no log of the system:', e.message.slice(0, 300)); } };
// Waits for a page to be loaded anew, and for the game in it to be ready.
async function fresh(before, seconds) {
  page = await until('the page opens', seconds, () => front(before));
  return ready(before, seconds);
}
// The browser can throw a page away and load it anew by itself, so the newest one counts. That is the machine's doing only
// if the page hadn't come to the storage yet: a start that stands there may mean a player who doesn't get to the pet.
// A page in another tab says that it is hidden; one that was thrown away says nothing.
async function ready(before, seconds) {
  let found;
  try {
    found = await until('the game is ready', seconds, () => { page = front(before) || page; return printed('[ready]')[0]; });
  } catch (e) {
    say('how far it came:', story(before));
    await system_log('not-ready-' + before);
    throw at_storage(page) ? fault('game', e.message + ', it stood at the storage') : e;
  }
  for (const one of loads.slice(before, loads.indexOf(page))) {
    if (about(one).hidden || life(one, 'hidden') || life(one, 'pagehide')) continue;
    if (at_storage(one) || one.notes.some((n) => n[1] === 'log')) must(false, 'the browser threw the page away', at_storage(one) ? 'while it stood at the storage:' : 'after the game in it had begun:', story(before));
    else hung('the browser threw a page away before it had come to the storage, and loaded it anew by itself:', story(before));
    await system_log('thrown-away-' + before);
  }
  return found;
}
// Leaves the page by a script, for another address or a step back or forward, and tells how the next one came.
async function go(js) {
  const before = loads.length, had = loads.map((l) => l.notes.length);
  await run(`test.leave(() => { ${js} })`);
  let from_memory;
  page = await until('another page is there', 40, () => {
    from_memory = loads.slice(0, before).find((l, i) => l.notes.slice(had[i]).some((n) => n[2] === 'pageshow from memory'));
    return from_memory || loads[before];
  });
  if (!from_memory && !about(page).address.endsWith('/elsewhere')) await ready(before, 60);
  await wait(500);
  return from_memory ? 'from memory' : 'loaded anew';
}

// ---- Where things are: game/layout.lua and the spots of game/screens/, for a page without a notch in it ----

const between = (low, value, high) => Math.max(low, Math.min(high, value));
const middle = (from, length, size) => from + Math.floor((length - size) / 2);
function places(width, height) {
  const SIDE = 40, TOP = 24, BOTTOM = 48, BUTTON = 36, STAGE = 160, ROOM = { w: 240, h: 320, x: 40, y: 80 };
  const upright = Math.floor(Math.min(width / STAGE, height / (TOP + STAGE + BOTTOM)));
  const sideways = Math.floor(Math.min(width / (SIDE + STAGE + SIDE), height / STAGE));
  const wide = sideways > upright || (sideways === upright && width > height);
  const scale = Math.max(1, wide ? sideways : upright);
  const w = Math.ceil(width / scale), h = Math.ceil(height / scale);
  const window = wide ? { w: Math.min(ROOM.w, w - 2 * SIDE), h: Math.min(ROOM.h, h) } : { w: Math.min(ROOM.w, w), h: Math.min(ROOM.h, h - TOP - BOTTOM) };
  window.x = middle(0, w, window.w);
  window.y = wide ? middle(0, h, window.h) : TOP + Math.floor((h - TOP - BOTTOM - window.h) / 3);
  const room = (x, y) => [ // from the room to the screen
    window.x + x - between(0, ROOM.x - Math.floor((window.w - STAGE) / 2), ROOM.w - window.w),
    window.y + y - between(0, ROOM.y - Math.floor((window.h - STAGE) / 2), ROOM.h - window.h)];
  const stage = (x, y) => room(ROOM.x + x, ROOM.y + y);
  const tools = wide ? { x: window.x + window.w, y: 0, w: w - window.x - window.w, h } : { x: 0, y: window.y + window.h, w, h: h - window.y - window.h };
  const along = wide ? tools.h : Math.min(tools.w, 220);
  const gap = between(1, Math.floor((along - 4 * BUTTON) / 5), 10), start = Math.floor((along - 4 * BUTTON - 3 * gap) / 2);
  const button = (i) => {
    const at = start + i * (BUTTON + gap) + BUTTON / 2;
    return wide ? [middle(tools.x, tools.w, BUTTON) + BUTTON / 2, tools.y + at] : [middle(tools.x, tools.w, along) + at, middle(tools.y, tools.h, BUTTON) + BUTTON / 2];
  };
  const all = { pet: room(120, 206), nothing: stage(80, 30), delete: stage(134, 111), done: stage(118, 140) };
  [['feed', 'other'], ['play', 'coat'], ['nap', 'name'], ['wash', 'adopt']].forEach((names, i) => { for (const n of names) all[n] = button(i); });
  ['qwertyuiop', 'asdfghjkl', 'zxcvbnm'].forEach((row, r) => [...row].forEach((letter, i) => { // the card for a name
    const key = Math.min(15, Math.floor(150 / row.length));
    all['key ' + letter] = stage(Math.floor((160 - key * row.length) / 2) + (i + 0.5) * key, 51 + r * 20);
  }));
  for (const n in all) all[n] = [middle(0, width, w * scale) + all[n][0] * scale, middle(0, height, h * scale) + all[n][1] * scale];
  return all; // in the pixels of the picture
}

// ---- What the test does with the phone ----

let phone, screen;
const shift = {}; // where the page starts on the screen, for each way to hold the phone, in Safari and by itself
let side = 'up';
const held = () => `${phone.alone ? 'app' : 'safari'} ${side}`;
const LOOK = `const c = document.getElementById('canvas'), r = c.getBoundingClientRect(), v = visualViewport, p = document.createElement('div');
  p.style.cssText = 'position:fixed;visibility:hidden;padding:env(safe-area-inset-top) env(safe-area-inset-right) env(safe-area-inset-bottom) env(safe-area-inset-left)';
  document.body.append(p);
  const g = getComputedStyle(p), clear = [g.paddingTop, g.paddingRight, g.paddingBottom, g.paddingLeft].map(parseFloat);
  p.remove();
  return { page: [innerWidth, innerHeight], screen: [window.screen.width, window.screen.height], canvas: [r.x, r.y, r.width, r.height], pixels: [c.width, c.height], sharp: devicePixelRatio, 'kept clear (top right bottom left)': clear, zoom: v.scale, scrolled: [scrollX, scrollY, v.offsetLeft, v.offsetTop] }`;
const SOUND = `return test.context ? test.context.state : 'none yet'`;
const NOTE = `const n = document.getElementById('note'), t = document.getElementById('trouble'); return (n.hidden ? '' : n.textContent) + (t.hidden ? '' : ' TROUBLE: ' + t.textContent)`;
// What lies in the browser's storage: each file of the game with its text, or why there is no answer.
const STORED = `return await Promise.race([new Promise((r) => setTimeout(() => r({ problem: 'the storage gives no answer' }), ${8000 * room})), (async () => {
  const one = (await indexedDB.databases()).find((d) => d.name.endsWith('/love'));
  if (!one) return {};
  return await new Promise((r) => { const o = indexedDB.open(one.name); o.onerror = () => r({ problem: String(o.error) }); o.onsuccess = () => {
    const files = {}; o.result.transaction(['FILE_DATA']).objectStore('FILE_DATA').openCursor().onsuccess = (e) => {
      const c = e.target.result;
      if (!c) { o.result.close(); return r(files); }
      if (c.value.contents) files[c.key.split('/').pop()] = new TextDecoder().decode(c.value.contents);
      c.continue();
    }; }; });
})()])`;
// How the page lies on the screen. The picture needs as many pixels as its place has, else it is squeezed.
async function looks(what) {
  const all = await run(LOOK), { canvas, pixels, sharp, scrolled } = all;
  say(what, JSON.stringify(all));
  must([0, 1].every((i) => Math.abs(pixels[i] - canvas[i + 2] * sharp) < 2), `the picture fits its place: ${pixels.join('x')}`);
  must(!scrolled.some(Boolean), 'nothing is scrolled');
  return all;
}
const picture = async (what) => { try { await phone.picture(path.join(folder, what + '.png')); } catch (e) { say('no picture:', e.message.slice(0, 300)); } };
const stored = () => run(STORED);
// Which deed is the newest one in the storage: the first line of a save counts them.
const newest = (files) => Math.max(0, ...Object.values(files).map((t) => +(/^copy (\d+) /.exec(t) || [])[1] || 0));
const same = (a, b) => JSON.stringify(a) === JSON.stringify(b);

// Taps a point of the page and tells what the page felt. A page that `goes` at the tap, to load anew or elsewhere, can be
// gone before it has told: on a slow Mac its last note got lost. Then the page that comes next says that the tap arrived.
async function tap_point(x, y, how = 'tap', goes = false) {
  const where = held(), [left, top] = shift[where];
  const seen = page.notes.length, before = loads.length;
  await phone[how](x + left, y + top);
  const felt = await until('the page feels the tap', 15, () => page.notes.slice(seen).find((n) => n[1] === 'touch' && n[2].type === 'touchend' && n[2].real)
    || (goes && loads.length > before && 'gone'));
  if (felt !== 'gone') shift[where] = [left + x - felt[2].x, top + y - felt[2].y];
  return felt;
}
async function tap(place, how, goes) {
  const { canvas: [x, y], pixels, sharp, page: [wide, high], screen: all } = await run(LOOK), at = places(...pixels)[place];
  if (!shift[held()]) { // A guess where Safari puts the page: sideways it reaches down to the edge. A tap on the empty wall tells.
    shift[held()] = [0, phone.alone ? 0 : wide > high ? Math.min(...all) - high : 55];
    if (place !== 'nothing') await tap('nothing');
  }
  return tap_point(x + at[0] / sharp, y + at[1] / sharp, how, goes);
}
// Taps a page that rests because its home is open in another tab.
async function wake() {
  const before = loads.length;
  await tap('nothing', 'tap', true);
  await fresh(before, 60);
}
// A deed of the player: it has to be done, heard, and in the browser's storage. `home` counts them.
async function deed(place, home) {
  // The sound before has to be over.
  await run('for (let i = 0; i < 40 && test.loud.length && performance.now() - test.loud[test.loud.length - 1][0] < 300; i++) await new Promise((r) => setTimeout(r, 50))');
  const [at] = await tap(place), [down] = page.notes.filter((n) => n[1] === 'touch' && n[2].type === 'touchstart').pop(), what = { pet: 'stroke' }[place] || place;
  home.deeds++;
  const line = () => printed('[deed] ' + what, down)[0];
  await until('the deed', 3, line).catch(() => null);
  let there = 0;
  for (let i = 0; i < 6 * room && there < home.deeds; i++) { await wait(400); there = newest(await stored()); }
  const loud = (await run('return test.loud')).filter((l) => l[0] > down);
  const saves = printed('[save]', down).map((n) => n[2]).join(', ');
  must(line() && loud.length && saves === '[save] ' + home.deeds && there === home.deeds,
    `${place}: ${line() ? `done ${line()[0] - at} ms after the finger left` : 'NOT DONE'}, ${loud.length ? `heard from ${Math.round(loud[0][0] - at)} ms` : 'NOT HEARD'}, ${saves || 'no save'}, in the storage: ${there} (${home.deeds} is right)`,
    [await run(NOTE)].filter(Boolean).map((n) => '| the page says: ' + n).join(''));
}
const url = (more = '') => `http://localhost:${server.address().port}/${more}`;
async function open(address, seconds = 120) {
  const ready = await fresh(await begin(() => phone.open(address)), seconds);
  await phone.front();
  return ready;
}
const known = () => printed('[home]').map((n) => n[2].trim()).join();

const home = { deeds: 0 }; // the one in Safari
const app = { deeds: 0 }; // the one of the page on the home screen

const parts = {
  // The first start of a new player: a name typed on our own keys, adopting, feeding.
  async start() {
    const ready = await open(url(), 200);
    say('ready after', s(ready[0]), "- the page's first line ran after", s(page.notes[0][0]), '-', ready[2], '|', phone.load());
    say('files asked for:', asked.join(' '));
    screen = await phone.front();
    say('browser:', about(page).browser, '| screen', screen.w + 'x' + screen.h);
    await looks('looks:');
    must(known() === '[home] new', known());
    await until('the other species', 20, () => printed('[part]').length >= 2);
    say('before any tap: sound is', await run(SOUND), '| Safari says to "keep the saves for good":', await run('return navigator.storage && navigator.storage.persisted ? await navigator.storage.persisted() : "it can\'t"'));
    await picture('1-first-start');
    await tap('name');
    await wait(500);
    await tap('nothing', 'twice'); // must not zoom the page. For a letter it won't do: Safari sometimes loses the second tap
    for (let i = 0; i < 8; i++) await tap('delete'); // the longest suggested name has 8 letters
    for (const letter of 'quap') await tap('key ' + letter);
    await wait(300);
    await picture('2-name');
    await tap('done');
    await deed('adopt', home);
    await picture('3-moved-in');
    must(/Quap/.test(Object.values(await stored()).join()), 'the save has the name that was typed');
    await deed('feed', home);
    await picture('4-fed');
  },

  // Safari is ended about a second after a deed, without a goodbye.
  async killed() {
    const had = await stored();
    say('Safari ended,', await phone.kill(), 'programs');
    await wait(3000);
    const ready = await open(url());
    must(known() === '[home] fine' && same(await stored(), had), `Safari again: ready after ${s(ready[0])}, ${known()}, sound is ${await run(SOUND)}`);
    await deed('play', home);
    await picture('5-after-ending-safari');
  },

  // To the home screen and back, as after a message or a call.
  async away() {
    await phone.home();
    await wait(4000);
    await phone.front();
    await wait(1500);
    say('back from the home screen: sound is', await run(SOUND), '|', page.notes.filter((n) => n[1] === 'life').map((n) => n[2]).join(', '));
    await deed('nap', home);
  },

  // A page that Safari keeps in its memory and shows again, old as it is, when the player goes back to it.
  async memory() {
    await open(url('?later=12&old'));
    const old = page;
    await deed('feed', home);
    say('to another page:', await go('location.href = "/elsewhere"'));
    const back = await go('history.back()');
    say('back to the game:', back, '| what it noticed:', old.notes.filter((n) => n[1] === 'life').map((n) => n[2]).join(', '));
    say('forward to the other page, which has nothing on it:', await go('history.forward()'), '| and back again:', await go('history.back()'));
    say('sound is', await run(SOUND));
    must(!await run(NOTE), 'the game goes on', await run(NOTE));
    await deed('play', home);
    await picture('6-back-from-memory');

    say('the game once more in this tab:', await go('location.href = "/?later=12&new"'));
    must(known() === '[home] fine', known());
    await deed('nap', home);
    const had = await stored();
    const older = await go('history.back()'), rests = /another tab/.test(await run(NOTE));
    must(older === 'loaded anew' ? page !== old && known() === '[home] fine' : page === old && rests, `back to the older one: ${older}, it says: ${await run(NOTE) || 'nothing'}`);
    await picture('7-older-page');
    await wait(6000); // longer than it waits before it tries to save again
    must(same(await stored(), had), 'and it leaves the storage alone');
    say('forward to the newer one:', await go('history.forward()'), '| it says:', await run(NOTE) || 'nothing');
    must(same(await stored(), had), 'the storage is still the same');
    if (!await run(NOTE)) await deed('wash', home);
    const again = await go('history.back()');
    say('back to the older one:', again, '| it says:', await run(NOTE) || 'nothing');
    if (await run(NOTE)) await wake();
    must(known() === '[home] fine' && !await run(NOTE), 'after a tap it goes on:', known());
    await deed('pet', home);
  },

  // The player leaves while the page is busy in the storage: something in there that never ends, and copies that
  // have just begun. Whatever falls asleep, the next page has to get in, and nothing old may come after it.
  async leaves() {
    await open(url('?later=12&leaves'));
    for (const after of ['never ends', 0, 4, 15]) {
      const before = loads.length;
      await run(`const { keepFiles } = Module;
        Module.keepFiles = (done) => test.leave(() => {
          ${after === 'never ends' ? 'test.hold();' : ''}
          keepFiles(done);
          setTimeout(() => { location.href = '/?later=12&after=${after}'; }, ${Number(after) || 0});
        })`);
      await tap('pet', 'tap', true); // that always counts, also with a pet that needs nothing
      const [at] = await fresh(before, 40), there = newest(await stored());
      must(known() === '[home] fine' && there >= home.deeds, `left ${after === 'never ends' ? 'with a copy that never ends' : `${after} ms after a copy began`}: the next page is ready after ${s(at)}, ${known()}, the deed is ${there > home.deeds ? 'there' : 'LOST'}`);
      const had = await stored(), back = await go('history.back()'), says = await run(NOTE);
      must(same(await stored(), had) && (back === 'loaded anew' ? known() === '[home] fine' : /another tab/.test(says)), `back to the one before: ${back}, it says: ${says || 'nothing'}, and leaves the storage alone`);
      if (says) await wake();
      home.deeds = there;
    }
    // The storage hangs at the start and then lets go: the page says that it takes long, and gets in by itself.
    await open(url('?later=12&held=15'));
    must(known() === '[home] fine' && newest(await stored()) === home.deeds && !await run(NOTE), 'a storage that hangs for 15 seconds: ready after', s(printed('[ready]')[0][0]) + ',', known());
    must(took_long(page), 'and meanwhile', steps(page).filter((what) => what.startsWith('it says')).pop());
    const before = await begin(() => phone.open(url('?held')));
    page = await until('the page opens', 40, () => front(before));
    await wait(2000);
    say('a page that reads for ever:', known() || 'no home yet', '|', await run(NOTE));
    must(at_storage(page), 'and it says where it stands:', steps(page).pop());
    say('another one in its tab:', await go('location.href = "/?later=12&next"'), known());
    must(known() === '[home] fine', 'gets in');
    await deed('pet', home);
  },

  // What the console says from the start of the page to the second deed. That nothing of the browser's
  // own is there only counts if the complaint provoked at the end is.
  async console() {
    const address = url('?later=24');
    await open(address);
    const enough = await phone.listen(address), before = loads.length;
    await run('setTimeout(() => location.reload(), 100)');
    await fresh(before, 60);
    await deed('feed', home);
    await deed('play', home);
    await run(`document.createElement('canvas').getContext('webgl').enable(0x1234)`);
    await wait(2000);
    const lines = await enough();
    // Neither what the game prints, nor the test's own line to its host, which a reload cuts off.
    const own = lines.filter((l) => !/^(?!error|warning)[^:]*: \[[a-z ]+\]|\/(report|orders)\?/.test(l));
    say(`console: ${lines.length} lines, the start of the game is`, /\[ready\]/.test(lines.join()) ? 'among them' : 'NOT SEEN', ', the provoked complaint is', /INVALID_ENUM/.test(lines.join()) ? 'among them' : 'NOT SEEN',
      '| not printed by the game:', own.map((l) => '\n          ' + l).join('') || 'none');
  },

  async turned() {
    await open(url('?later=36'));
    for (const [to, wide, what] of [['left', true, 'feed'], ['right', true, 'play'], ['up', false, 'nap']]) {
      await turn(to, wide);
      await looks(`held ${to}:`);
      await deed(what, home);
      await picture('8-held-' + to);
    }
  },

  // The first visit over a phone's ordinary line, 9 megabits a second, from an address that Safari has
  // never seen, so that nothing is kept from before.
  async slow() {
    asked = [];
    const ready = await open(`http://localhost:${slow.address().port}/`);
    await until('the other species', 20, () => printed('[part]').length >= 2);
    say('first visit at 9 Mbit/s: ready after', s(ready[0]), '| the last part after', s(printed('[part]')[1][0]), '| files asked for:', asked.join(' '), '|', phone.load());
    say('files:', (await run(`return performance.getEntriesByType('resource').filter((e) => !/report|orders/.test(e.name)).map((e) => e.name.split('/').pop() + ' ' + (e.startTime / 1000).toFixed(1) + '-' + (e.responseEnd / 1000).toFixed(1) + ' s')`)).join(', '));
  },

  async letters() {
    const found = await run(`return (${fs.readFileSync(path.join(__dirname, 'letters.js'), 'utf8').replace(/^\/\/.*\n/gm, '')})(test.real)`, 60);
    say('letters without LÖVE:', Object.entries(found).map(([how, n]) => `\n          ${how}: ${n}`).join(''));
  },

  // The page on the home screen, as an app of its own.
  async homescreen() {
    await open(url());
    const had = await stored();
    must(known() === '[home] fine' && newest(had) === home.deeds, `Safari's home before it: deed ${newest(had)}`);
    await run(`document.cookie = 'carried=over; max-age=86400'`); // saves don't come along; does a cookie?
    await phone.install('Fuzzbury', picture);
    const start = async (what) => {
      const ready = await begin(() => phone.open_icon('Fuzzbury', picture)).then((before) => fresh(before, 60)).catch((e) => { phone.alone = false; throw e; });
      say(`${what}: ready after ${s(ready[0])}, ${known()}, ${about(page).address}, sound is ${await run(SOUND)}`);
      return must(about(page).alone, 'it is an app of its own');
    };
    if (!await start('its first start')) phone.alone = false;
    const { page: [wide, high], screen: all } = await looks('looks:');
    must(wide === all[0] && high > all[1] - 70, `the page is ${wide}x${high} on a screen of ${all.join('x')}`);
    say('what it finds in its storage:', Object.keys(await stored()).join(', ') || 'nothing', '| the marks:', await run('return JSON.stringify({ ...localStorage })'), '| the cookie from Safari:', await run('return document.cookie') || 'not there',
      '| asked to keep the saves for good, it says', await run('return await navigator.storage.persist()'));
    await picture('9-app-first-start');
    const own = known() === '[home] new';
    if (own) await deed('adopt', app); else Object.assign(app, home);
    await deed(own ? 'feed' : 'wash', app);
    await picture('10-app');
    await turn('left', true);
    await looks('held left:');
    await picture('11-app-held-left');
    await turn('up', false);
    await looks('and upright again:');
    await picture('11-app-upright-again');

    // The system ends an app whenever it needs the room, so this is every player's day.
    const kept = await stored();
    for (const which of ['second', 'third', 'fourth']) {
      say('ended,', await phone.kill(), 'programs');
      await wait(3000);
      await start(`its ${which} start`);
      must(known() === '[home] fine' && same(await stored(), kept), 'the pet is there:', known());
    }
    await deed('play', app);
    await picture('12-app-after-ending');

    phone.alone = false;
    await open(url());
    must(known() === '[home] fine' && (own ? same(await stored(), had) : true), `Safari's own home ${own ? 'is untouched' : 'is the same one'}: deed ${newest(await stored())}, the app's: ${app.deeds}`);
  },
};

async function turn(to, wide) {
  await phone.turn(to);
  side = to;
  for (const end = Date.now() + 15000 * room; await run('return innerWidth > innerHeight') !== wide; await wait(300)) if (Date.now() > end) throw fault('late', 'the page did not turn');
  await wait(1500);
}

function finish() {
  const told = loads.flatMap((l, i) => l.notes.filter((n) => ['error', 'warn'].includes(n[1])).map((n) => `\n          load ${i + 1}, ${s(n[0])}, ${n[1]}: ${n[2]}`));
  say('errors and warnings that the page itself noticed, in all', loads.length, 'loads:', told.join('') || 'none');
  say('starts that said that they take longer than usual:', loads.map((l, i) => took_long(l) && i + 1).filter(Boolean).join(', ') || 'none');
  const moved = loads.flatMap((l) => l.notes.filter((n) => n[1] === 'moved' && (n[2].zoom !== 1 || n[2].scroll.some(Boolean))).map((n) => JSON.stringify(n[2])));
  say('scrolled or zoomed by a finger:', [...new Set(moved)].join(' ') || 'never');
  for (const { file, why } of reports(folder, /WebKit|^Web|Safari/)) say('the system ended a program of the browser:', file, why);
  const wrong = last();
  fs.writeFileSync(path.join(folder, 'result.txt'), written.join('\n') + '\n');
  fs.writeFileSync(path.join(folder, 'notes.json'), JSON.stringify(loads, null, 1));
  process.exit(wrong ? 1 : 0);
}

(async () => {
  if (!fs.existsSync(site)) throw new Error('build it first: node tools/game.js web');
  fs.mkdirSync(folder, { recursive: true });
  for (const one of [server, slow]) await new Promise((r) => one.listen(0, r));
  // Reached in any case, also when something hangs.
  setTimeout(async () => {
    say(`STOPPED after ${minutes} minutes (${blame({ whose: 'late' })})`);
    await Promise.race([phone && phone.stop(), wait(20000)]).catch(() => {});
    finish();
  }, minutes * 60000);
  phone = stand_in ? await require('./stand-in.js')(folder) : await require('./simulator.js')(name, system, folder, say, hung);
  try {
    await phone.start();
    const all = args.length ? args : Object.keys(parts);
    for (const [i, what] of all.entries()) {
      say(`---- ${what}`);
      try { await parts[what](); } catch (e) {
        failed(e);
        await picture('failed-' + what);
        await system_log('failed-' + what);
        await phone.tree().then((t) => fs.writeFileSync(path.join(folder, `failed-${what}.txt`), t), () => {});
        const left = all.slice(i + 1).join(' ');
        if (!left) break;
        if (what === 'start') { say('not played, as they need the pet:', left); break; }
        if (side !== 'up') await phone.turn(side = 'up').catch(() => {});
        // What was counted wrong here, or a page that is gone, must not make the next parts look wrong.
        let there = phone.alone ? null : await stored().then(newest, () => null);
        phone.alone = false;
        if (there === null) {
          try {
            say('the page gives no answer. Safari ended,', await phone.kill(), 'programs, and the page opened anew for the next part');
            await wait(3000);
            await open(url());
            there = newest(await stored());
          } catch (again) { failed(again); say('not played, as no page opens any more:', left); break; }
        }
        home.deeds = there || home.deeds;
      }
    }
  } catch (e) { failed(e); }
  await phone.stop();
  finish();
})().catch((e) => { console.error(e.message); process.exit(1); });
