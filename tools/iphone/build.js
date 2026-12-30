// Puts the iPhone and iPad app together, for Apple's simulator. Made for GitHub's machines
// (.github/workflows/iphone-app.yml); signs and publishes nothing.
//
//   node tools/iphone/build.js pictures             the icon, and the colour before the first picture, for program.sh
//   node tools/iphone/build.js name                 what the finished program is called where GitHub keeps it
//   node tools/iphone/build.js app <its folder>     build/iphone-app/Fuzzbury.app, out of that program and the game
//
// Only a Mac can make the program: engine.sh compiles LÖVE, program.sh links it. All else is a folder with files in it,
// which any computer can fill. The program's name holds a checksum of all that goes into it.
'use strict';
const fs = require('fs');
const path = require('path');
const crypto = require('crypto');
const art = require('../art.js');
const { iphoneApp } = require('../icon.js');
const { root, build, program, zip, filesIn } = require('../game.js');

const mine = (name) => fs.readFileSync(path.join(__dirname, name), 'utf8').replace(/\r\n/g, '\n');
const pictures = path.join(build, 'iphone-app', 'Pictures.xcassets');

function empty(folder) {
  fs.rmSync(folder, { recursive: true, force: true });
  fs.mkdirSync(folder, { recursive: true });
  return folder;
}

// The way Xcode keeps an app's pictures.
function catalogue() {
  const info = { author: 'xcode', version: 1 };
  const [red, green, blue] = art.rgb[art.color(art.families.indexOf('cream'), art.BASE)].map((n) => (n / 255).toFixed(4)); // the game's own ground, see look.begin in game/look.lua
  return {
    'Contents.json': JSON.stringify({ info }),
    'AppIcon.appiconset/Contents.json': JSON.stringify({ images: [{ filename: 'icon.png', idiom: 'universal', platform: 'ios', size: '1024x1024' }], info }),
    'AppIcon.appiconset/icon.png': iphoneApp(),
    'Ground.colorset/Contents.json': JSON.stringify({ colors: [{ idiom: 'universal', color: { 'color-space': 'srgb', components: { red, green, blue, alpha: '1.0' } } }], info }),
  };
}

function name() {
  const sum = crypto.createHash('sha256');
  for (const f of ['engine.sh', 'program.sh', 'main.m']) sum.update(mine(f));
  for (const [f, what] of Object.entries(catalogue())) sum.update(f).update(what);
  return 'iphone-program-' + sum.digest('hex').slice(0, 12);
}

function app(from) {
  // The folder of the saves is written down twice: in conf.lua and in main.m.
  const saves = /^\s*t\.identity = "([^"]+)"/m.exec(fs.readFileSync(path.join(root, 'love2d', 'conf.lua'), 'utf8'))[1];
  if (!mine('main.m').includes(`@"${saves}/device"`)) throw new Error(`main.m marks another folder than that of conf.lua, ${saves}`);

  const to = empty(path.join(build, 'iphone-app', 'Fuzzbury.app'));
  fs.copyFileSync(path.join(from, 'Fuzzbury'), path.join(to, 'Fuzzbury'));
  fs.chmodSync(path.join(to, 'Fuzzbury'), 0o755); // GitHub's store forgets that it is a program
  for (const f of fs.readdirSync(path.join(from, 'icons'))) fs.copyFileSync(path.join(from, 'icons', f), path.join(to, f));
  fs.writeFileSync(path.join(to, 'game.love'), zip(program().map(([f, where]) => [f, fs.readFileSync(where)])));
  for (const f of ['Info.plist', 'PrivacyInfo.xcprivacy']) fs.writeFileSync(path.join(to, f), mine(f));
  const ours = fs.readFileSync(path.join(root, 'tools', 'desktop', 'licences.txt'), 'utf8').replace(/\r\n/g, '\n');
  fs.writeFileSync(path.join(to, 'licences.txt'), ours + fs.readFileSync(path.join(from, 'license.txt'), 'utf8'));
  for (const f of filesIn(to)) console.log(`${(fs.statSync(path.join(to, f)).size / 1024).toFixed(1).padStart(8)} KB  ${f}`);
}

module.exports = { catalogue, name };

if (require.main === module) {
  const [what, folder] = process.argv.slice(2);
  if (what === 'name') console.log(name());
  else if (what === 'pictures') {
    empty(pictures);
    for (const [f, bytes] of Object.entries(catalogue())) {
      fs.mkdirSync(path.dirname(path.join(pictures, f)), { recursive: true });
      fs.writeFileSync(path.join(pictures, f), bytes);
    }
    console.log(path.relative(root, pictures));
  } else if (what === 'app' && folder) app(path.resolve(folder));
  else {
    console.error('node tools/iphone/build.js pictures | name | app <folder of program.sh>');
    process.exitCode = 2;
  }
}
