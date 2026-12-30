// Makes an Android app for testing out of a folder with a LÖVE program. Meant for GitHub's machine
// (.github/workflows/android.yml), which has Java and Android's build tools.
//
//   node tools/android/build.js build/game     into build/android/, which git ignores
//
// The engine is LÖVE's ready-made app for packing a game into. These things in it become ours: the
// program (assets/game.love), what the app tells Android about itself (AndroidManifest.xml and res/), the
// icon, drawn from art/pictures/icon-android.txt, and the signature. Its name and the folder of its save
// come from the program's conf.lua: t.window.title and t.identity.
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

const ENGINE = {
  url: 'https://github.com/love2d/love-android/releases/download/11.5a/love-11.5-android-embed-norecording.apk',
  sum: 'dcf71c1b54c5b5a09598ef1e6cf4852ced5e5e612de3d0f30cfdd39b5014e889',
};
const APKTOOL = {
  url: 'https://github.com/iBotPeaches/Apktool/releases/download/v3.0.3/apktool_3.0.3.jar',
  sum: 'dbf930b076c6b9be08d57c449cacefc3bdd6b71ebd59b3066fc0e1f5b14f9423',
};
const BUILD_TOOLS = '36.0.0';

const root = path.join(__dirname, '..', '..');
const folder = path.resolve(root, process.argv[2] || '');
if (!process.argv[2] || !fs.existsSync(path.join(folder, 'main.lua'))) throw new Error('name a folder that has a main.lua');
const out = path.join(root, 'build', 'android');
const work = fs.mkdtempSync(path.join(os.tmpdir(), 'app-'));
const sdk = path.join(process.env.ANDROID_HOME, 'build-tools', BUILD_TOOLS);

function run(program, args, more) {
  return execFileSync(program, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'], ...more });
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

async function main() {
  const [engine, apktool] = await Promise.all([fetched(ENGINE), fetched(APKTOOL)]);
  const open = path.join(work, 'open');
  run('java', ['-jar', apktool, 'decode', '--no-src', '--output', open, engine]);

  const love = path.join(open, 'assets', 'game.love');
  fs.mkdirSync(path.dirname(love), { recursive: true });
  run('zip', ['-9', '-X', '-D', '-q', '-r', love, '.'], { cwd: folder });
  console.log(run('unzip', ['-l', love]));

  const about = {
    app: 'test.' + setting('identity').toLowerCase().replace(/[^a-z0-9]+/g, '_'),
    folder: setting('identity'), // of the save, on the device
    name: setting('window.title'),
    number: process.env.GITHUB_RUN_NUMBER || '1',
    version: 'test ' + run('git', ['-C', root, 'rev-parse', '--short', 'HEAD']).trim(),
  };
  const xml = (text) => text.replace(/[&<>"]/g, (c) => `&#${c.charCodeAt(0)};`);
  const ours = fs.readdirSync(path.join(__dirname, 'res'), { recursive: true }).filter((f) => f.endsWith('.xml')).map((f) => path.join('res', f));
  for (const file of ['AndroidManifest.xml', ...ours]) {
    const filled = fs.readFileSync(path.join(__dirname, file), 'utf8').replace(/@@(\w+)@@/g, (_, key) => xml(about[key]));
    fs.mkdirSync(path.dirname(path.join(open, file)), { recursive: true });
    fs.writeFileSync(path.join(open, file), filled);
  }
  // One picture for both kinds of icon: shown whole up to Android 7, and cut to the phone's shape since Android 8.
  const icon = art.png(art.picture('pictures/icon-android.txt', { tick: 0, length: 1, still: true }), 6);
  for (const file of ['res/mipmap-xxxhdpi/icon.png', 'res/drawable-xxxhdpi/icon_whole.png']) {
    fs.mkdirSync(path.dirname(path.join(open, file)), { recursive: true });
    fs.writeFileSync(path.join(open, file), icon);
  }

  const loose = path.join(work, 'loose.apk'), aligned = path.join(work, 'aligned.apk');
  run('java', ['-jar', apktool, 'build', '--output', loose, open]);
  run(path.join(sdk, 'zipalign'), ['-p', '4', loose, aligned]);

  const key = path.join(work, 'test.keystore');
  const env = { ...process.env, KEY_WORD: crypto.randomBytes(16).toString('hex') };
  run('keytool', ['-genkeypair', '-keystore', key, '-storepass:env', 'KEY_WORD', '-alias', 'test', '-keyalg', 'RSA',
    '-keysize', '2048', '-validity', '10000', '-dname', 'CN=Fuzzbury test'], { env });
  fs.rmSync(out, { recursive: true, force: true });
  fs.mkdirSync(out, { recursive: true });
  const app = path.join(out, 'app.apk');
  run(path.join(sdk, 'apksigner'), ['sign', '--ks', key, '--ks-pass', 'env:KEY_WORD', '--v4-signing-enabled', 'false', '--out', app, aligned], { env });
  fs.rmSync(key);
  run(path.join(sdk, 'apksigner'), ['verify', app]);

  // What Android itself reads in the finished app.
  const read = run(path.join(sdk, 'aapt2'), ['dump', 'badging', app]);
  if (/^uses-permission/m.test(read)) throw new Error('the app asks for a permission');
  const pick = (what) => (read.match(what) || [, '?'])[1];
  fs.writeFileSync(path.join(out, 'app.json'), JSON.stringify({
    ...about,
    bytes: fs.statSync(app).size,
    oldest: +pick(/^(?:minSdkVersion|sdkVersion):'(\d+)'/m),
    target: +pick(/^targetSdkVersion:'(\d+)'/m),
    processors: pick(/^native-code: (.*)$/m).replace(/'/g, ''),
    icon: pick(/^application-icon-640:'(.*)'/m),
  }, null, 2) + '\n');
  console.log(fs.readFileSync(path.join(out, 'app.json'), 'utf8'));
  fs.rmSync(work, { recursive: true, force: true });
}

main().catch((e) => { console.error(e); process.exitCode = 1; });
