// Puts the web version of the engine test together, without love.js's own packer and its npm packages.
//
//   node tests/engine/web/build.js [compat|release]     into build/web-<which>/, which git ignores
//
// compat   (the default) no threads: works on any web host
// release  sound and threads of their own; the host has to send two special headers (see measure.js)
//
// It takes love.js's ready-made engine from local/tools/love.js in the main folder. game.love is the
// Lua program as one zip file, the form that LÖVE for Android opens too.
'use strict';
const fs = require('fs');
const path = require('path');
const zlib = require('zlib');
const { execFileSync } = require('child_process');

const which = process.argv[2] || 'compat';
if (!['compat', 'release'].includes(which)) throw new Error('compat or release, not ' + which);
const program = path.dirname(__dirname);
const root = path.join(program, '..', '..');
const main = path.dirname(execFileSync('git', ['-C', root, 'rev-parse', '--path-format=absolute', '--git-common-dir'], { encoding: 'utf8' }).trim());
const engine = path.join(main, 'local', 'tools', 'love.js', 'src', which);
if (!fs.existsSync(engine)) throw new Error(`love.js isn't there: ${engine}`);
const out = path.join(root, 'build', 'web-' + which);

// The smallest zip that LÖVE reads: each file, then a list of them. Dates stay fixed, so that the
// same program always gives the same file.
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

const lua = fs.readdirSync(program).filter((f) => f.endsWith('.lua'));
fs.mkdirSync(out, { recursive: true });
fs.writeFileSync(path.join(out, 'game.love'), zip(lua.map((f) => [f, fs.readFileSync(path.join(program, f))])));
fs.copyFileSync(path.join(__dirname, 'page.html'), path.join(out, 'index.html'));
for (const f of ['love.wasm', 'love.worker.js'])
  if (fs.existsSync(path.join(engine, f))) fs.copyFileSync(path.join(engine, f), path.join(out, f));

// love.js copies the saves into the browser's storage only while the page closes, and offers no way to
// ask for it. Our copy gets one: Module.keepFiles().
const closing = 'window.addEventListener("beforeunload",function(event){FS.syncfs(false,';
const pieces = fs.readFileSync(path.join(engine, 'love.js'), 'utf8').split(closing);
if (pieces.length !== 2) throw new Error('love.js has changed where it saves: look at that place again');
fs.writeFileSync(path.join(out, 'love.js'), pieces.join('Module["keepFiles"]=function(done){FS.syncfs(false,done)};' + closing));

const KB = (n) => (n / 1024).toFixed(0).padStart(6);
const total = [0, 0, 0];
console.log(`${out}\n    KB    gzip  brotli`);
for (const f of fs.readdirSync(out)) {
  const b = fs.readFileSync(path.join(out, f));
  const sizes = [b.length, zlib.gzipSync(b).length, zlib.brotliCompressSync(b).length];
  sizes.forEach((n, i) => { total[i] += n; });
  console.log(sizes.map(KB).join('  '), '', f);
}
console.log(total.map(KB).join('  '), ' all');
