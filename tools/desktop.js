// Makes what a player on a PC, a Raspberry Pi or a Mac gets, into build/desktop/. Publishes nothing.
//
//   node tools/desktop.js [windows] [linux] [mac] [--address <where install.sh will lie>]
//
//   windows/Fuzzbury/       a folder with Fuzzbury.exe, and the same as Fuzzbury-windows.zip
//   linux/install.sh        one file with the game in it, for the line that somebody pastes on a Raspberry Pi
//   mac/Fuzzbury.app        and the same as Fuzzbury-mac.zip; only on a Mac, whose tools have to sign it
//
// Without a name it makes all that this computer can. The engine for Windows lies in local/tools/ (tools/game.js),
// the one for the Mac is fetched on GitHub's machine: FUZZBURY_LOVE_MAC names its zip.
// How each of them behaves on a real computer: knowledge/technical/desktop.md.
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const { root, build, lovec, program, zip, filesIn } = require('./game.js');
const icon = require('./icon.js');

const here = path.join(__dirname, 'desktop');
const out = path.join(build, 'desktop');
const ADDRESS = 'https://fuzzbury.example/pi'; // until there is a real one: github.com/acemagex/Fuzzbury/issues/8
const LOVE_MAC = '6795bb3a1656af6a2fdfe741e150787b481886d3a280327a261a3fdded586913'; // love-11.5-macos.zip

const run = (name, args, more) => execFileSync(name, args, { encoding: 'utf8', ...more });
const mine = (name) => fs.readFileSync(path.join(here, name), 'utf8').replace(/\r\n/g, '\n');
const size = (file) => `${path.relative(root, file)}  ${(fs.statSync(file).size / 1e6).toFixed(2)} MB`;

function fill(text, values) {
  return text.replace(/@@(\w+)@@/g, (_, key) => {
    if (values[key] === undefined) throw new Error('nothing to put in for ' + key);
    return values[key];
  });
}

function version() {
  const git = (...args) => run('git', ['-C', root, ...args]).trim();
  return `test ${git('rev-parse', '--short', 'HEAD')}${git('status', '--porcelain') ? ' and changes' : ''}`;
}

// The game as one file, as LÖVE takes it.
function love(more = []) {
  return zip([...program().map(([name, from]) => [name, fs.readFileSync(from)]), ...more]);
}

function empty(folder) {
  fs.rmSync(folder, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  fs.mkdirSync(folder, { recursive: true });
  return folder;
}

function windows() {
  const engine = path.dirname(lovec()), folder = empty(path.join(out, 'windows')), to = path.join(folder, 'Fuzzbury');
  if (!fs.existsSync(path.join(engine, 'love.exe'))) throw new Error('LÖVE for Windows is not at ' + engine);
  fs.mkdirSync(to);
  for (const f of fs.readdirSync(engine)) if (f.endsWith('.dll')) fs.copyFileSync(path.join(engine, f), path.join(to, f));
  fs.writeFileSync(path.join(to, 'licences.txt'), mine('licences.txt') + fs.readFileSync(path.join(engine, 'license.txt'), 'utf8'));

  const exe = path.join(to, 'Fuzzbury.exe'), ico = path.join(folder, 'icon.ico');
  fs.copyFileSync(path.join(engine, 'love.exe'), exe);
  fs.writeFileSync(ico, icon.ico());
  run('powershell', ['-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', path.join(here, 'windows.ps1'),
    '-Exe', exe, '-Icon', ico, '-Name', 'Fuzzbury', '-Version', version()], { stdio: 'inherit', windowsHide: true });
  fs.rmSync(ico);
  fs.appendFileSync(exe, love()); // LÖVE looks for a game behind its own end

  const packed = path.join(folder, 'Fuzzbury-windows.zip');
  fs.writeFileSync(packed, zip(filesIn(to).map((f) => ['Fuzzbury/' + f, fs.readFileSync(path.join(to, f))])));
  return [exe, packed];
}

function linux(address) {
  const folder = empty(path.join(out, 'linux')), file = path.join(folder, 'install.sh');
  const files = {
    fuzzbury: Buffer.from(mine('fuzzbury.sh')),
    'fuzzbury.desktop': Buffer.from(mine('fuzzbury.desktop')),
    'fuzzbury.love': love([['icon.png', icon.png(64)]]), // for the window; love2d/conf.lua takes it if it is there
    'icon.png': icon.png(256),
  };
  // Every line of the letters is short, since some programs that pass a text on cut long ones.
  const packed = Object.entries(files).map(([name, bytes]) => `  unpack ${name} << 'END'\n${bytes.toString('base64').replace(/(.{76})(?=.)/g, '$1\n')}\nEND`);
  fs.writeFileSync(file, fill(mine('install.sh'), { version: version(), address, files: packed.join('\n') }), { mode: 0o755 });
  return [file];
}

function mac() {
  if (process.platform !== 'darwin') throw new Error('the app for the Mac can only be made on a Mac: gh workflow run desktop.yml -f what=mac');
  const engine = process.env.FUZZBURY_LOVE_MAC;
  const sum = engine && crypto.createHash('sha256').update(fs.readFileSync(engine)).digest('hex');
  if (sum !== LOVE_MAC) throw new Error(`FUZZBURY_LOVE_MAC has to name love-11.5-macos.zip, the one we know: ${engine}, ${sum}`);
  const folder = empty(path.join(out, 'mac')), app = path.join(folder, 'Fuzzbury.app'), inside = path.join(app, 'Contents');
  run('ditto', ['-x', '-k', engine, folder]);
  fs.renameSync(path.join(folder, 'love.app'), app);
  fs.renameSync(path.join(inside, 'MacOS', 'love'), path.join(inside, 'MacOS', 'Fuzzbury'));

  const oldest = run('plutil', ['-extract', 'LSMinimumSystemVersion', 'raw', path.join(inside, 'Info.plist')]).trim();
  fs.writeFileSync(path.join(inside, 'Info.plist'), fill(mine('Info.plist'), { oldest, version: version() }));
  const things = path.join(inside, 'Resources');
  for (const f of fs.readdirSync(things)) if (/\.(icns|car|love)$/.test(f)) fs.rmSync(path.join(things, f)); // LÖVE's icons
  fs.writeFileSync(path.join(things, 'Fuzzbury.icns'), icon.icns());
  fs.writeFileSync(path.join(things, 'fuzzbury.love'), love());
  // The Mac's zip has no licences inside. LÖVE's list is the same for all systems.
  if (!process.env.FUZZBURY_LOVE_LICENCES) throw new Error('FUZZBURY_LOVE_LICENCES has to name the license.txt of LÖVE');
  fs.writeFileSync(path.join(things, 'licences.txt'), mine('licences.txt') + fs.readFileSync(process.env.FUZZBURY_LOVE_LICENCES, 'utf8'));

  // A changed app has to be signed anew, or a Mac with Apple's own processor refuses it. "-" is a signature without
  // a name: enough to run, not enough to be trusted.
  run('codesign', ['--force', '--deep', '--sign', '-', app], { stdio: 'inherit' });
  run('codesign', ['--verify', '--deep', '--strict', app], { stdio: 'inherit' });
  const packed = path.join(folder, 'Fuzzbury-mac.zip');
  run('ditto', ['-c', '-k', '--keepParent', app, packed]); // keeps the links inside the app
  return [packed];
}

if (require.main === module) {
  const args = process.argv.slice(2), at = args.indexOf('--address');
  const address = at < 0 ? ADDRESS : args.splice(at, 2)[1];
  const makers = { windows, linux: () => linux(address), mac };
  const asked = args.length ? args : { win32: ['windows', 'linux'], darwin: ['linux', 'mac'] }[process.platform] || ['linux'];
  try {
    const unknown = asked.filter((a) => !makers[a]);
    if (unknown.length || !address) throw new Error('node tools/desktop.js [windows] [linux] [mac] [--address <address>]');
    run(process.execPath, [path.join(__dirname, 'art.js'), 'pack'], { cwd: root });
    for (const name of asked) for (const file of makers[name]()) console.log(size(file));
  } catch (e) {
    console.error('desktop: ' + e.message);
    process.exitCode = 1;
  }
}
