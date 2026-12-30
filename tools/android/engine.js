// Compiles LÖVE 11.5 for Android from its sources. Meant for GitHub's machine (.github/workflows/android.yml),
// which has Android's compilers.
//
//   node tools/android/engine.js     into build/android-engine/, which git ignores
//
// What comes out: lib/ with the finished libraries for each kind of processor, java/ with LÖVE's and SDL's
// Java part as it is, licences.txt, and about.json. tools/android/build.js makes the app from that.
//
// This takes minutes, so the workflow keeps the result for as long as THIS FILE stays the same. Whatever
// changes the engine therefore has to be decided in here: the versions, the options, and any repair to LÖVE.
//
// LÖVE itself builds this with Gradle, which fetches hundreds of parts. For the libraries Gradle only calls
// ndk-build, and so do we.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFileSync } = require('child_process');

// The last state of LÖVE's line 11: 11.5a and after it the repair for phones whose turning is locked. SDL
// 2.28.5, OpenAL and the other libraries lie in there too, LuaJIT ready compiled.
const ANDROID = { url: 'https://github.com/love2d/love-android', commit: '07088eee88e6e212b05d22f2725fbd5be5feb8f6' };
const LOVE = { url: 'https://github.com/love2d/love', commit: '21c1fce988e63b5ccf8fd537e02bfbbbf2ce6703' }; // named by the one above
const NDK = '29.0.14206865'; // Android's compilers. From 28 on they lay libraries out for memory pages of 16 KB
const OLDEST = 21; // Android 5, the oldest that these compilers still build for
const PROCESSORS = ['arm64-v8a', 'armeabi-v7a'];
const PAGE = 16 * 1024;
// What today's compilers refuse in the old sources, and what else has to be repaired in them.
const REPAIRS = [
  // Android has withdrawn the one, because it can miss a wake-up. SDL 2.32 uses the other.
  { file: 'jni/SDL2/src/sensor/android/SDL_androidsensor.c', from: 'ALooper_pollAll(0,', to: 'ALooper_pollOnce(0,' },
];

const root = path.join(__dirname, '..', '..');
const out = path.join(root, 'build', 'android-engine');
const sdk = process.env.ANDROID_HOME;
const ndk = path.join(sdk, 'ndk', NDK);
const llvm = (name) => path.join(ndk, 'toolchains', 'llvm', 'prebuilt', 'linux-x86_64', 'bin', 'llvm-' + name);

function run(program, args, more) {
  return execFileSync(program, args, { encoding: 'utf8', stdio: ['ignore', 'pipe', 'inherit'], maxBuffer: 1 << 28, ...more });
}

// The number of a commit is a checksum over everything in it.
function source(what, folder) {
  fs.mkdirSync(folder, { recursive: true });
  const git = (...args) => run('git', ['-C', folder, ...args]);
  git('init', '-q');
  git('fetch', '-q', '--depth', '1', what.url, what.commit);
  git('checkout', '-q', what.commit);
}

// How a library is laid out: the page size it is made for, and the other libraries it needs.
function layout(file) {
  const read = run(llvm('readelf'), ['-lWd', file]);
  const loads = [...read.matchAll(/^\s*LOAD\s.*\s0x([0-9a-f]+)$/gm)].map((m) => parseInt(m[1], 16));
  if (!loads.length) throw new Error('unreadable: ' + file);
  return { page: Math.min(...loads), needs: [...read.matchAll(/\(NEEDED\).*\[(.*)\]/g)].map((m) => m[1]) };
}

function main() {
  const work = fs.mkdtempSync(path.join(process.env.RUNNER_TEMP || os.tmpdir(), 'engine-'));
  source(ANDROID, work);
  const code = path.join(work, 'love', 'src');
  const named = run('git', ['-C', work, 'rev-parse', 'HEAD:love/src/jni/love']).trim();
  if (named !== LOVE.commit) throw new Error(`love-android names another LÖVE: ${named}`);
  source(LOVE, path.join(code, 'jni', 'love'));
  for (const { file, from, to } of REPAIRS) {
    const parts = fs.readFileSync(path.join(code, file), 'utf8').split(from);
    if (parts.length !== 2) throw new Error(`${file} has ${parts.length - 1} times: ${from}`);
    fs.writeFileSync(path.join(code, file), parts.join(to));
  }

  if (!fs.existsSync(ndk)) run(path.join(sdk, 'cmdline-tools', 'latest', 'bin', 'sdkmanager'), ['--install', 'ndk;' + NDK]);
  const libs = path.join(work, 'libs');
  execFileSync(path.join(ndk, 'ndk-build'), [
    '-j' + os.cpus().length,
    '--keep-going', // so that one run tells every error
    'NDK_PROJECT_PATH=' + code,
    'NDK_OUT=' + path.join(work, 'obj'),
    'NDK_LIBS_OUT=' + libs,
    'NDK_DEBUG=0',
    'APP_ABI=' + PROCESSORS.join(' '),
    'APP_PLATFORM=android-' + OLDEST,
    // LÖVE's own options (love/src/jni/Application.mk). Added: a word that libmodplug uses and C++ has dropped
    // since is no error, and the page size holds for 32 bits too.
    'APP_CPPFLAGS=-frtti -Wno-register',
    `APP_LDFLAGS=-llog -landroid -lz -fuse-ld=lld -Wl,-z,max-page-size=${PAGE}`,
  ], { stdio: 'inherit' });

  fs.rmSync(out, { recursive: true, force: true });
  const libraries = {};
  for (const processor of PROCESSORS) {
    const from = path.join(libs, processor), to = path.join(out, 'lib', processor);
    const names = fs.readdirSync(from).filter((f) => f.endsWith('.so') && f !== 'libSDL2.so'); // SDL is inside liblove.so
    fs.mkdirSync(to, { recursive: true });
    libraries[processor] = {};
    for (const name of names) {
      const file = path.join(to, name);
      run(llvm('strip'), ['--strip-unneeded', '-o', file, path.join(from, name)]); // the C++ library brings 8 MB for debugging
      const found = layout(file);
      libraries[processor][name] = { bytes: fs.statSync(file).size, ...found };
      if (found.needs.includes('libSDL2.so')) throw new Error(`${processor}/${name} needs libSDL2.so`);
      // Android has pages of 16 KB only on processors of 64 bits.
      if (found.page < PAGE && processor.includes('64')) throw new Error(`${processor}/${name} is laid out for pages of ${found.page} bytes`);
    }
  }
  const java = path.join(out, 'java');
  fs.cpSync(path.join(code, 'jni', 'SDL2', 'android-project', 'app', 'src', 'main', 'java'), java, { recursive: true });
  fs.cpSync(path.join(code, 'main', 'java'), java, { recursive: true });
  fs.copyFileSync(path.join(code, 'jni', 'love', 'license.txt'), path.join(out, 'licences.txt'));

  const about = { love: LOVE.commit, love_android: ANDROID.commit, ndk: NDK, oldest: OLDEST, page: PAGE, libraries };
  fs.writeFileSync(path.join(out, 'about.json'), JSON.stringify(about, null, 2) + '\n');
  console.log(fs.readFileSync(path.join(out, 'about.json'), 'utf8'));
  fs.rmSync(work, { recursive: true, force: true });
}

module.exports = { layout };
if (require.main === module) main();
