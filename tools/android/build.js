// Makes the Android app out of a folder with a LÖVE program. Meant for GitHub's machine
// (.github/workflows/android.yml), which has Java and Android's build tools.
//
//   node tools/android/build.js build/game [older.apk]     into build/android/, which git ignores
//
// app.aab     the bundle, as Google Play wants it. Nobody has signed it: that takes a lasting key
// app.apk     one file for every phone, for testing
// store/      what Google Play would send to one kind of phone out of the bundle: small, in several files
// older.apk   an earlier test app, signed with the same key, to try an update with
// app.json    what Android itself reads in the finished app
//
// The engine comes compiled from tools/android/engine.js. Added here: the program (assets/game.love), what the
// app tells Android about itself (AndroidManifest.xml and res/), our window (java/), and the icon, drawn from
// art/pictures/icon-android.txt. Its name and the folder of its save come from the program's conf.lua:
// t.window.title and t.identity. app.apk and store/ are cut out of the bundle, as Google's store does it.
//
// The key is made here and thrown away. So a new test app doesn't install over an older one: that one
// has to go first. Its save goes with it, and Android gives a backup back only to an app with the same key.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const crypto = require('crypto');
const { execFileSync } = require('child_process');
const art = require('../art.js');
const { zip, filesIn } = require('../game.js');
const { layout } = require('./engine.js');

const BUNDLETOOL = {
  url: 'https://github.com/google/bundletool/releases/download/1.18.3/bundletool-all-1.18.3.jar',
  sum: 'a099cfa1543f55593bc2ed16a70a7c67fe54b1747bb7301f37fdfd6d91028e29',
};
const BUILD_TOOLS = '36.0.0';
const TARGET = 36; // the Android it is built for: Google Play takes nothing older since August 2026
// The phone that store/ is for: GitHub's emulator, which translates the code of ARM processors.
const PHONE = { sdkVersion: 36, supportedAbis: ['x86_64', 'arm64-v8a'], supportedLocales: ['en-US'], screenDensity: 210 };

const root = path.join(__dirname, '..', '..');
const [folder, older] = process.argv.slice(2).map((name) => path.resolve(root, name));
if (!folder || !fs.existsSync(path.join(folder, 'main.lua'))) throw new Error('name a folder that has a main.lua');
const engine = path.join(root, 'build', 'android-engine');
if (!fs.existsSync(path.join(engine, 'about.json'))) throw new Error('there is no engine yet: node tools/android/engine.js');
const about_engine = JSON.parse(fs.readFileSync(path.join(engine, 'about.json'), 'utf8'));
const out = path.join(root, 'build', 'android');
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'app-'));
const tool = (name) => path.join(process.env.ANDROID_HOME, 'build-tools', BUILD_TOOLS, name);
const platform = path.join(process.env.ANDROID_HOME, 'platforms', 'android-' + TARGET, 'android.jar');

function run(program, args, more) {
  return execFileSync(program, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'], maxBuffer: 1 << 28, ...more });
}

async function fetched(what) {
  const answer = await fetch(what.url);
  if (!answer.ok) throw new Error(`${what.url}: ${answer.status}`);
  const bytes = Buffer.from(await answer.arrayBuffer());
  const sum = crypto.createHash('sha256').update(bytes).digest('hex');
  if (sum !== what.sum) throw new Error(`not the file we know: ${sum}  ${what.url}`);
  const file = path.join(work, path.basename(what.url));
  fs.writeFileSync(file, bytes);
  return file;
}

function setting(name) {
  const found = fs.readFileSync(path.join(folder, 'conf.lua'), 'utf8').match(new RegExp(`^\\s*t\\.${name}\\s*=\\s*"([^"]+)"`, 'm'));
  if (!found) throw new Error(`conf.lua has no t.${name} = "..."`);
  return found[1];
}

function write(file, what) {
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, what);
}

// Our manifest and resources, filled in, and the icon. Gives the folder with both.
function resources(about) {
  const to = path.join(work, 'ours');
  const xml = (text) => text.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);
  for (const file of ['AndroidManifest.xml', ...filesIn(path.join(__dirname, 'res')).map((f) => 'res/' + f)]) {
    write(path.join(to, file), fs.readFileSync(path.join(__dirname, file), 'utf8').replace(/@@(\w+)@@/g, (_, key) => xml(about[key])));
  }
  // One picture for both kinds of icon: shown whole up to Android 7, and cut to the phone's shape since Android 8.
  const icon = art.png(art.picture('pictures/icon-android.txt', { tick: 0, length: 1, still: true }), 6);
  for (const file of ['mipmap-xxxhdpi/icon.png', 'drawable-xxxhdpi/icon_whole.png']) write(path.join(to, 'res', file), icon);
  return to;
}

// The app's one part, laid out as a bundle wants it.
function base(ours) {
  const packed = path.join(work, 'resources.zip'), linked = path.join(work, 'linked'), made = path.join(work, 'made');
  run(tool('aapt2'), ['compile', '--dir', path.join(ours, 'res'), '-o', packed]);
  fs.mkdirSync(linked);
  run(tool('aapt2'), ['link', '--proto-format', '--output-to-dir', '-o', linked, '-I', platform, '--manifest', path.join(ours, 'AndroidManifest.xml'),
    '--java', made, '--extra-packages', 'org.love2d.android', '--min-sdk-version', String(about_engine.oldest), '--target-sdk-version', String(TARGET), packed]);

  const classes = path.join(work, 'classes'), jar = path.join(work, 'classes.jar');
  const java = [path.join(engine, 'java'), path.join(__dirname, 'java'), made].flatMap((from) => filesIn(from).filter((f) => f.endsWith('.java')).map((f) => path.join(from, f)));
  run('javac', ['-source', '8', '-target', '8', '-Xlint:-options', '-nowarn', '-encoding', 'UTF-8', '-bootclasspath', platform + ':' + tool('core-lambda-stubs.jar'), '-d', classes, ...java]);
  run('jar', ['cf', jar, '-C', classes, '.']);
  const to = path.join(work, 'base');
  fs.mkdirSync(path.join(to, 'dex'), { recursive: true });
  run(tool('d8'), ['--release', '--min-api', String(about_engine.oldest), '--lib', platform, '--output', path.join(to, 'dex'), jar]);

  fs.mkdirSync(path.join(to, 'manifest'));
  fs.renameSync(path.join(linked, 'AndroidManifest.xml'), path.join(to, 'manifest', 'AndroidManifest.xml'));
  fs.renameSync(path.join(linked, 'resources.pb'), path.join(to, 'resources.pb'));
  fs.renameSync(path.join(linked, 'res'), path.join(to, 'res'));
  fs.cpSync(path.join(engine, 'lib'), path.join(to, 'lib'), { recursive: true });
  write(path.join(to, 'assets', 'game.love'), zip(filesIn(folder).map((name) => [name, fs.readFileSync(path.join(folder, name))])));
  write(path.join(to, 'assets', 'licences.txt'), fs.readFileSync(path.join(root, 'tools', 'desktop', 'licences.txt'), 'utf8') + fs.readFileSync(path.join(engine, 'licences.txt'), 'utf8'));
  const module = path.join(work, 'base.zip');
  run('zip', ['-X', '-D', '-q', '-r', module, '.'], { cwd: to });
  return module;
}

async function main() {
  const jar = await fetched(BUNDLETOOL);
  const bundletool = (what, ...args) => run('java', ['-jar', jar, what, ...args]);
  const about = {
    app: 'test.' + setting('identity').toLowerCase().replace(/[^a-z0-9]+/g, '_'),
    folder: setting('identity'), // of the save, on the device
    name: setting('window.title'),
    number: process.env.GITHUB_RUN_NUMBER || '1',
    version: 'test ' + run('git', ['-C', root, 'rev-parse', '--short', 'HEAD']).trim(),
  };
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(out, { recursive: true });

  const bundle = path.join(out, 'app.aab'), config = path.join(work, 'bundle.json');
  // Android 6 and later run the libraries out of the app's own file, so they have to begin on a page there too.
  write(config, JSON.stringify({ optimizations: { uncompressNativeLibraries: { enabled: true, alignment: 'PAGE_ALIGNMENT_16K' } } }));
  bundletool('build-bundle', '--modules=' + base(resources(about)), '--config=' + config, '--output=' + bundle);
  bundletool('validate', '--bundle=' + bundle);

  const key = path.join(work, 'test.keystore'), word = path.join(work, 'word');
  write(word, crypto.randomBytes(16).toString('hex'));
  run('keytool', ['-genkeypair', '-keystore', key, '-storepass:file', word, '-alias', 'test', '-keyalg', 'RSA',
    '-keysize', '2048', '-validity', '10000', '-dname', 'CN=Fuzzbury test']);
  const cut = (name, ...how) => {
    const apks = path.join(work, name + '.apks');
    bundletool('build-apks', '--bundle=' + bundle, '--output=' + apks, '--aapt2=' + tool('aapt2'), '--ks=' + key, '--ks-pass=file:' + word, '--ks-key-alias=test', '--key-pass=file:' + word, ...how);
    run('unzip', ['-q', apks, '-d', path.join(work, name)]);
    return apks;
  };

  const app = path.join(out, 'app.apk'), store = path.join(out, 'store'), phone = path.join(work, 'phone.json');
  cut('whole', '--mode=universal');
  fs.copyFileSync(path.join(work, 'whole', 'universal.apk'), app);
  write(phone, JSON.stringify(PHONE));
  const parts = cut('parts', '--device-spec=' + phone);
  fs.cpSync(path.join(work, 'parts', 'splits'), store, { recursive: true });
  if (older) run(tool('apksigner'), ['sign', '--ks', key, '--ks-pass', 'file:' + word, '--v4-signing-enabled', 'false', '--out', path.join(out, 'older.apk'), older]);
  if (older) {
    // The memory pages it was made for: where they are larger, it can't start, and no update can be tried.
    run('unzip', ['-q', older, 'lib/arm64-v8a/*', '-d', path.join(work, 'older')]);
    const from = path.join(work, 'older', 'lib', 'arm64-v8a');
    about.older_page = Math.min(...fs.readdirSync(from).map((f) => layout(path.join(from, f)).page));
  }
  fs.rmSync(key);
  fs.rmSync(word);

  // Where the libraries lie in what is sent: packed, or open and on the edge of a page.
  const lies = (file) => run(tool('zipalign'), ['-c', '-v', '-P', '16', '4', file]).split('\n').filter((l) => /\blib\/.*\.so\b/.test(l)).map((l) => l.trim());
  const files = [app, ...fs.readdirSync(store).map((f) => path.join(store, f))];
  for (const file of files) {
    run(tool('apksigner'), ['verify', '--min-sdk-version', String(file === app ? about_engine.oldest : PHONE.sdkVersion), file]);
    console.log(path.relative(out, file), fs.statSync(file).size, 'bytes', lies(file));
  }

  // What Android itself reads in the finished app.
  const read = run(tool('aapt2'), ['dump', 'badging', app]);
  if (/^uses-permission/m.test(read)) throw new Error('the app asks for a permission');
  const pick = (what) => (read.match(what) || [, '?'])[1];
  write(path.join(out, 'app.json'), JSON.stringify({
    ...about,
    bytes: fs.statSync(app).size,
    bundle: fs.statSync(bundle).size,
    download: bundletool('get-size', 'total', '--apks=' + parts).trim().split('\n').pop(), // from the store: least, most
    oldest: +pick(/^(?:minSdkVersion|sdkVersion):'(\d+)'/m),
    target: +pick(/^targetSdkVersion:'(\d+)'/m),
    processors: pick(/^native-code: (.*)$/m).replace(/'/g, ''),
    icon: pick(/^application-icon-640:'(.*)'/m),
    engine: about_engine,
  }, null, 2) + '\n');
  console.log(fs.readFileSync(path.join(out, 'app.json'), 'utf8'));
  fs.rmSync(work, { recursive: true, force: true });
}

main().catch((e) => { console.error(e); process.exitCode = 1; });
