// Puts the game for LÖVE together from love2d/, game/, core/, content/ and the packed drawings, and starts it.
//
//   node tools/game.js build [--art <folder>]   the program as a folder, build/game/
//   node tools/game.js run [options]            build it, and open its window; options: see love2d/main.lua
//   node tools/game.js web [compat|release]     the web page, build/web/ (or build/web-release/)
//
// LÖVE 11.5 and love.js lie in local/tools/ of the main folder. The web page gets one file with all that the
// first picture needs, first.love, and the rest in parts that the game asks for while it runs (love2d/parts.lua).
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { spawn, spawnSync, execFileSync } = require('child_process');

const root = path.dirname(__dirname);
const build = path.join(root, 'build');

// A task's folder has no local/ of its own; it is in the main folder.
function mainFolder() {
  const git = execFileSync('git', ['-C', root, 'rev-parse', '--path-format=absolute', '--git-common-dir'], { encoding: 'utf8' });
  return path.dirname(git.trim());
}
const tool = (...parts) => path.join(mainFolder(), 'local', 'tools', ...parts);
const lovec = () => process.env.FUZZBURY_LOVE || tool('love-11.5', 'love-11.5-win64', 'lovec.exe');

function filesIn(folder, below = '') {
  return fs.readdirSync(path.join(folder, below), { withFileTypes: true }).sort((a, b) => (a.name < b.name ? -1 : 1)).flatMap((f) => {
    const name = below ? below + '/' + f.name : f.name;
    return f.isDirectory() ? filesIn(folder, name) : [name];
  });
}

// Which species there are, in the order in which the first start offers them, and which languages. The game gets them as
// content/list.lua, since not every platform can look into a folder.
function list() {
  const names = (folder) => fs.readdirSync(path.join(root, 'content', folder)).sort().map((f) => {
    if (!/^[a-z0-9_]+\.lua$/.test(f)) throw new Error(`content/${folder}/${f}: such a name doesn't work everywhere`);
    return f.slice(0, -4);
  });
  const order = (species) => {
    const found = /\border = (\d+)/.exec(fs.readFileSync(path.join(root, 'content', 'species', species + '.lua'), 'utf8'));
    if (!found) throw new Error(`content/species/${species}.lua has no "order"`);
    return Number(found[1]);
  };
  return { species: names('species').sort((a, b) => order(a) - order(b)), languages: names('words') };
}

function listFile() {
  const file = path.join(build, 'list.lua'), all = list();
  const lines = Object.keys(all).map((key) => `  ${key} = { ${all[key].map((name) => `"${name}"`).join(', ')} },\n`);
  fs.mkdirSync(build, { recursive: true });
  fs.writeFileSync(file, `-- Made by tools/game.js from the names of the files in content/.\nreturn {\n${lines.join('')}}\n`);
  return file;
}

// Every file of the program: [name in it, where it lies]. main.lua and conf.lua go to the top, as LÖVE wants.
function program(art) {
  art = art || path.join(build, 'pack', 'love');
  if (!fs.existsSync(path.join(art, 'pack.lua'))) throw new Error(`the packed drawings aren't there: ${art}. Run: node tools/art.js pack`);
  const top = ['main.lua', 'conf.lua'];
  return [
    ...filesIn(path.join(root, 'love2d')).map((f) => [top.includes(f) ? f : 'love2d/' + f, path.join(root, 'love2d', f)]),
    ...filesIn(path.join(root, 'game')).map((f) => ['game/' + f, path.join(root, 'game', f)]),
    ...filesIn(path.join(root, 'core')).map((f) => ['core/' + f, path.join(root, 'core', f)]),
    ...filesIn(path.join(root, 'content')).map((f) => ['content/' + f, path.join(root, 'content', f)]),
    ['content/list.lua', listFile()],
    ...filesIn(art).map((f) => ['art/' + f, path.join(art, f)]),
  ];
}

// The program as a folder. `instead` replaces or adds files, for the tests.
function stage(folder, art, instead = []) {
  fs.rmSync(folder, { recursive: true, force: true });
  for (const [name, from] of [...program(art), ...instead]) {
    const to = path.join(folder, name);
    fs.mkdirSync(path.dirname(to), { recursive: true });
    fs.copyFileSync(from, to);
  }
  return folder;
}

// The smallest zip that LÖVE reads: each file, then a list of them. Dates stay fixed, so that the same
// program always gives the same file.
function zip(files) {
  const parts = [], list = [];
  let at = 0;
  for (const [name, bytes] of files) {
    const packed = zlib.deflateRawSync(bytes, { level: 9 });
    const about = Buffer.alloc(26);
    about.writeUInt16LE(20, 0); // needs zip 2.0
    about.writeUInt16LE(8, 4); // deflated
    about.writeUInt16LE(0x21, 8); // 1 January 1980
    about.writeUInt32LE(zlib.crc32(bytes), 10);
    about.writeUInt32LE(packed.length, 14);
    about.writeUInt32LE(bytes.length, 18);
    about.writeUInt16LE(Buffer.byteLength(name), 22);
    const place = Buffer.alloc(14);
    place.writeUInt32LE(at, 10);
    list.push(Buffer.from('PK\x01\x02\x14\x00', 'latin1'), about, place, Buffer.from(name));
    const file = [Buffer.from('PK\x03\x04', 'latin1'), about, Buffer.from(name), packed];
    parts.push(...file);
    at += file.reduce((n, b) => n + b.length, 0);
  }
  const listed = Buffer.concat(list);
  const end = Buffer.alloc(22);
  end.write('PK\x05\x06', 'latin1');
  end.writeUInt16LE(files.length, 8);
  end.writeUInt16LE(files.length, 10);
  end.writeUInt32LE(listed.length, 12);
  end.writeUInt32LE(at, 16);
  return Buffer.concat([...parts, listed, end]);
}

// ---- The web page ----

// Which part a file belongs to; null is the first one. Each species comes by itself, except for the one that
// the first start shows.
function partOf(name, firstSpecies) {
  const species = /^art\/species\/([a-z0-9_]+)[-.]/.exec(name);
  return species && species[1] !== firstSpecies ? 'species/' + species[1] : null;
}

// What the page says itself, in every language: "save_failed" and the words that begin with "web_".
function pageWords() {
  const folder = path.join(root, 'content', 'words'), words = {};
  for (const f of fs.readdirSync(folder)) {
    const found = [...fs.readFileSync(path.join(folder, f), 'utf8').matchAll(/^\s*(web_\w+|save_failed) = ("(?:[^"\\]|\\["\\n])*"),?\s*(?:--.*)?$/gm)];
    words[f.slice(0, -4)] = Object.fromEntries(found.map(([, key, text]) => [key, JSON.parse(text)]));
  }
  if (['web_tab', 'web_failed', 'web_slow', 'save_failed'].some((key) => !words.en[key])) throw new Error('content/words/en.lua lacks what the web page says');
  return words;
}

// love.js copies the saves into the browser's storage only while the page closes, and makes the storage look
// just like the page's own files. Several ways lead from there to an empty storage. So our copy of it
const KEEPING = [
  // copies whenever the page asks (Module.keepFiles), and on a new connection after a failure: phones cut old ones;
  // and nothing while the page closes: an older page has nothing to add, and a page that falls asleep over it keeps
  // the storage locked for all others
  ['window.addEventListener("beforeunload",function(event){FS.syncfs(false,',
    'Module["keepFiles"]=function(done){FS.syncfs(false,function(problem){if(problem)IDBFS.dbs={};done(problem)})};'
    + 'void("beforeunload",function(event){FS.syncfs(false,'],
  // lets the browser finish by itself what was handed over, also when the page falls asleep right after it
  ['IDBFS.removeRemoteEntry(store,path,done)}})}};var FS=',
    'IDBFS.removeRemoteEntry(store,path,done)}});if(dst.type==="remote"&&transaction.commit)transaction.commit()}};var FS='],
  // hears it when the page has cut off its reading
  ['transaction.onerror=function(e){callback(this.error);', 'transaction.onerror=function(e){callback(this.error||"cut off");'],
  // copies nothing once something lies in the storage that this page has neither read nor handed over itself. The
  // times are noted when a file is really read or handed over: while the storage lets the page wait, both this page
  // and an older one can write again
  ['IDBFS.getRemoteSet(mount,function(err,remote){if(err)return callback(err);',
    'IDBFS.getRemoteSet(mount,function(err,remote){if(err)return callback(err);'
    + 'var known=IDBFS.known=IDBFS.known||{},there=remote.entries,p;'
    + 'if(!populate)for(p in there)if(!known[p+" "+ +there[p].timestamp])return callback("a newer tab has saved");'
    + 'for(p in there)known[p+" "+ +there[p].timestamp]=true;'],
  ['storeLocalEntry:function(path,entry,callback){try{', 'storeLocalEntry:function(path,entry,callback){try{IDBFS.known[path+" "+ +entry.timestamp]=true;'],
  // copies every file whose time differs, not only a later one: a clock that was once ahead stopped all later saves
  ['if(!e2||e["timestamp"]>e2["timestamp"])', 'if(!e2||+e["timestamp"]!==+e2["timestamp"])'],
  // never deletes anything in the storage: the game never deletes a file
  ['if(!e2){remove.push(key);total++}', 'if(!e2&&dst.type==="local"){remove.push(key);total++}'],
  // hears it when the browser refuses a file, or takes everything back because there is no room
  ['var req=store.put(entry,path);',
    'try{IDBFS.known[path+" "+ +entry.timestamp]=true;var req=store.put(entry,path)}catch(e){return callback(e)}'],
  ['transaction.oncomplete=function(e){if(!errored){callback(null)}};create',
    'transaction.onabort=function(e){done(this.error||"the browser took it back")};transaction.oncomplete=function(e){if(!errored){callback(null)}};create'],
  // doesn't end the game while the page closes: browsers keep a page in memory and show it again when the player
  // goes back to it, and then only a still picture was left
  ['function _emscripten_set_beforeunload_callback_on_thread(userData,callbackfunc,targetThread){',
    'function _emscripten_set_beforeunload_callback_on_thread(userData,callbackfunc,targetThread){return-1;'],
  // tells the page when the saves can't be read at the start, instead of waiting for ever
  ['FS.syncfs(true,function(err){if(err){Module["printErr"](err)}', 'FS.syncfs(true,function(err){if(err){Module["onAbort"](err)}'],
];

function web(which, art) {
  const engine = tool('love.js', 'src', which);
  if (!fs.existsSync(engine)) throw new Error(`love.js isn't there: ${engine}`);
  const out = path.join(build, which === 'compat' ? 'web' : 'web-' + which);
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(path.join(out, 'parts', 'species'), { recursive: true });

  const parts = {}, first = list().species[0];
  for (const [name, from] of program(art)) {
    const part = partOf(name, first) || '';
    (parts[part] = parts[part] || []).push([name, fs.readFileSync(from)]);
  }
  for (const [part, files] of Object.entries(parts)) fs.writeFileSync(path.join(out, part ? `parts/${part}.zip` : 'first.love'), zip(files));

  const page = fs.readFileSync(path.join(root, 'web', 'page.html'), 'utf8').split('{/* words */}');
  if (page.length !== 2) throw new Error('web/page.html has no single place for its words');
  fs.writeFileSync(path.join(out, 'index.html'), page.join(JSON.stringify(pageWords())));
  for (const f of ['love.wasm', 'love.worker.js']) if (fs.existsSync(path.join(engine, f))) fs.copyFileSync(path.join(engine, f), path.join(out, f));

  fs.writeFileSync(path.join(out, 'icon.png'), require('./icon.js').iphone());

  let love = fs.readFileSync(path.join(engine, 'love.js'), 'utf8');
  for (const [was, is] of KEEPING) {
    const pieces = love.split(was);
    if (pieces.length !== 2) throw new Error('love.js has changed how it saves: look again at ' + was);
    love = pieces.join(is);
  }
  fs.writeFileSync(path.join(out, 'love.js'), love);

  const KB = (n) => (n / 1024).toFixed(1).padStart(8);
  const total = [0, 0, 0];
  console.log(`${path.relative(root, out)}\n      KB      gzip    brotli`);
  for (const f of filesIn(out)) {
    const b = fs.readFileSync(path.join(out, f));
    const sizes = [b.length, zlib.gzipSync(b).length, zlib.brotliCompressSync(b).length];
    sizes.forEach((n, i) => { total[i] += n; });
    console.log(sizes.map(KB).join('  '), '', f);
  }
  console.log(total.map(KB).join('  '), ' all');
  return out;
}

module.exports = { root, build, lovec, filesIn, program, stage, zip, web };

if (require.main === module) {
  try {
    const [what, ...rest] = process.argv.slice(2);
    const at = rest.indexOf('--art');
    const art = at < 0 ? undefined : path.resolve(rest.splice(at, 2)[1]);
    if (what === 'build') console.log(path.relative(root, stage(path.join(build, 'game'), art)));
    else if (what === 'run') {
      const folder = stage(path.join(build, 'game'), art);
      const r = spawnSync(lovec(), [folder, ...rest], { stdio: 'inherit' });
      if (r.error) throw r.error;
      process.exitCode = r.status;
    } else if (what === 'web' && ['compat', 'release'].includes(rest[0] || 'compat')) web(rest[0] || 'compat', art);
    else {
      console.error('node tools/game.js build | run [options] | web [compat|release]');
      process.exitCode = 2;
    }
  } catch (e) {
    console.error('game: ' + e.message);
    process.exitCode = 1;
  }
}
