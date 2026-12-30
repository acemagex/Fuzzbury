// Drives the game without a window or a sound: adopts, cares, jumps ahead in time, damages saves, restarts.
// tools/check.js runs it too.
//
//   node tools/test-game.js [--art <folder>]
//
// It needs LÖVE 11.5 (see tools/test-luas.js for where it lies) and packs the drawings first.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');
const { root, build, lovec, stage } = require('./game.js');

// Prints what happened and gives the problems.
function testGame(art) {
  if (!fs.existsSync(lovec())) {
    console.log('game/: NOT TESTED, LÖVE 11.5 is not at ' + lovec());
    return { problems: process.env.GITHUB_ACTIONS === 'true' ? ['the test of the game did not run'] : [], missing: ['the test of game/'] };
  }
  if (!art) {
    const packed = spawnSync(process.execPath, [path.join(root, 'tools', 'art.js'), 'pack'], { cwd: root, encoding: 'utf8' });
    if (packed.status !== 0) return { problems: ['the drawings can\'t be packed: ' + (packed.stderr || '').trim()], missing: [] };
  }
  const tests = path.join(root, 'tests', 'game');
  const folder = stage(path.join(build, 'game-test'), art, [
    ['main.lua', path.join(tests, 'main.lua')], ['conf.lua', path.join(tests, 'conf.lua')],
    ['tests/tests.lua', path.join(tests, 'tests.lua')], ['tests/stand_ins.lua', path.join(tests, 'stand_ins.lua')],
    ['tests/platform.lua', path.join(tests, 'platform.lua')], ['tests/sounds.lua', path.join(root, 'tools', 'sounds.lua')],
  ]);
  // LÖVE keeps saves in %APPDATA%. The test's own go into a folder of ours that is removed afterwards.
  const temp = path.join(root, 'local', 'temp');
  fs.mkdirSync(temp, { recursive: true });
  const saves = fs.mkdtempSync(path.join(temp, 'game-'));
  const began = Date.now();
  let r;
  try {
    r = spawnSync(lovec(), [folder], { encoding: 'utf8', windowsHide: true, timeout: 2 * 60 * 1000, env: { ...process.env, APPDATA: saves } });
  } finally {
    fs.rmSync(saves, { recursive: true, force: true, maxRetries: 5, retryDelay: 200 });
  }
  const said = ((r.stdout || '') + (r.stderr || '')).trim();
  console.log(`game/ in ${((Date.now() - began) / 1000).toFixed(1)} s: ${said}`);
  // The exit code alone could come from a program that never got to the tests.
  const count = /^(\d+) passed, (\d+) failed/m.exec(said);
  const problems = [];
  if (r.error) problems.push('the test of game/: ' + r.error.message);
  else if (!count || Number(count[1]) + Number(count[2]) === 0) problems.push('the test of game/ did not run to the end');
  else if (r.status !== 0 || count[2] !== '0') problems.push(`game/: ${count[2]} test(s) failed`);
  return { problems, missing: [] };
}

module.exports = { testGame };

if (require.main === module) {
  const at = process.argv.indexOf('--art');
  const { problems } = testGame(at < 0 ? undefined : path.resolve(process.argv[at + 1]));
  for (const p of problems) console.error('  - ' + p);
  process.exitCode = problems.length ? 1 : 0;
}
