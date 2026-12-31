// An iPhone in Apple's simulator, for measure.js (the web page) and app.js (the app). Needs a Mac with Xcode; made for GitHub's.
//
// Touches, turning, the home button and Safari's menus come from Hand.swift, a test for Apple's own XCUITest, which this
// file builds and starts. Everything else is Apple's `simctl`. Each thing it calls has a time limit,
// because GitHub's machines are known to hang here (actions/runner-images issues 15553 and 15609). The limits are for a
// slow evening; machine.js gives them room.
'use strict';
const fs = require('fs');
const path = require('path');
const { execFile, spawn } = require('child_process');
const { load, room, silence, fault, ask_again } = require('./machine.js');

const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const run = (seconds, program, ...args) => new Promise((good, bad) => {
  execFile(program, args, { timeout: seconds * room * 1000, killSignal: 'SIGKILL', maxBuffer: 1 << 28 }, (e, out, err) => {
    if (!e) return good(out);
    bad(fault(e.killed ? 'machine' : 'unclear', `${program} ${args.slice(0, 3).join(' ')}: ${e.killed ? `not done after ${seconds * room} s` : 'ended with ' + e.code} ${(err + out).trim().slice(-3000)}`));
  });
});
const simctl = (seconds, ...args) => run(seconds, 'xcrun', 'simctl', ...args);

// Xcode's project file is a property list in an old spelling. One bundle of tests, and no app of ours.
function writeProject(folder) {
  const id = (n) => 'F0220000000000000000' + String(n).padStart(4, '0');
  const [project, target, swift, product, group, sources, file, lists, configs] = [1, 2, 3, 4, 5, 6, 7, 8, 10].map((n) => (n < 8 ? id(n) : [id(n), id(n + 1)]));
  const settings = {
    SDKROOT: 'iphoneos', SUPPORTED_PLATFORMS: 'iphoneos iphonesimulator', IPHONEOS_DEPLOYMENT_TARGET: '18.0', TARGETED_DEVICE_FAMILY: '1,2',
    PRODUCT_NAME: '$(TARGET_NAME)', PRODUCT_BUNDLE_IDENTIFIER: 'fuzzbury.test.hand', GENERATE_INFOPLIST_FILE: 'YES', USES_XCTRUNNER: 'YES',
    SWIFT_VERSION: '5.0', SWIFT_OPTIMIZATION_LEVEL: '-Onone', CLANG_ENABLE_MODULES: 'YES', ENABLE_TESTING_SEARCH_PATHS: 'YES', DEBUG_INFORMATION_FORMAT: 'dwarf',
    LD_RUNPATH_SEARCH_PATHS: ['$(inherited)', '@executable_path/Frameworks', '@loader_path/Frameworks'],
  };
  const objects = {
    [project]: { isa: 'PBXProject', attributes: { LastUpgradeCheck: '1600' }, buildConfigurationList: lists[0], compatibilityVersion: 'Xcode 14.0', developmentRegion: 'en', hasScannedForEncodings: 0, knownRegions: ['en', 'Base'], mainGroup: group, projectDirPath: '', projectRoot: '', targets: [target] },
    [target]: { isa: 'PBXNativeTarget', buildConfigurationList: lists[1], buildPhases: [sources], buildRules: [], dependencies: [], name: 'Hand', productName: 'Hand', productReference: product, productType: 'com.apple.product-type.bundle.ui-testing' },
    [swift]: { isa: 'PBXFileReference', lastKnownFileType: 'sourcecode.swift', path: 'Hand.swift', sourceTree: '<group>' },
    [product]: { isa: 'PBXFileReference', explicitFileType: 'wrapper.cfbundle', includeInIndex: 0, path: 'Hand.xctest', sourceTree: 'BUILT_PRODUCTS_DIR' },
    [group]: { isa: 'PBXGroup', children: [swift, product], sourceTree: '<group>' },
    [sources]: { isa: 'PBXSourcesBuildPhase', buildActionMask: 2147483647, files: [file], runOnlyForDeploymentPostprocessing: 0 },
    [file]: { isa: 'PBXBuildFile', fileRef: swift },
  };
  configs.forEach((c, i) => {
    objects[c] = { isa: 'XCBuildConfiguration', name: 'Debug', buildSettings: i ? settings : {} };
    objects[lists[i]] = { isa: 'XCConfigurationList', buildConfigurations: [c], defaultConfigurationIsVisible: 0, defaultConfigurationName: 'Debug' };
  });
  const spell = (v) => (Array.isArray(v) ? `(${v.map((x) => spell(x) + ', ').join('')})`
    : typeof v === 'object' ? `{\n${Object.entries(v).map(([k, x]) => `${JSON.stringify(k)} = ${spell(x)};\n`).join('')}}` : JSON.stringify(String(v)));
  const inside = path.join(folder, 'Hand.xcodeproj');
  fs.mkdirSync(path.join(inside, 'xcshareddata', 'xcschemes'), { recursive: true });
  fs.writeFileSync(path.join(inside, 'project.pbxproj'), '// !$*UTF8*$!\n' + spell({ archiveVersion: 1, classes: {}, objectVersion: 56, objects, rootObject: project }) + '\n');
  const what = `<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="${target}" BuildableName="Hand.xctest" BlueprintName="Hand" ReferencedContainer="container:Hand.xcodeproj"/>`;
  fs.writeFileSync(path.join(inside, 'xcshareddata', 'xcschemes', 'Hand.xcscheme'), `<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.7">
  <BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries>
    <BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="NO" buildForArchiving="NO" buildForAnalyzing="NO">${what}</BuildActionEntry>
  </BuildActionEntries></BuildAction>
  <TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.PosixSpawn" shouldUseLaunchSchemeArgsEnv="YES" systemAttachmentLifetime="keepNever">
    <Testables><TestableReference skipped="NO" parallelizable="NO">${what}</TestableReference></Testables>
  </TestAction>
</Scheme>
`);
  fs.copyFileSync(path.join(__dirname, 'Hand.swift'), path.join(folder, 'Hand.swift'));
}

// name and system as Apple calls them: 'iPhone 16e', '18.5'. The log and the project go into `folder`.
module.exports = async (name, system, folder, say, hung) => {
  const built = path.join(folder, 'built'), log = path.join(folder, 'hand.log');
  const xcode = ['-project', path.join(folder, 'Hand.xcodeproj'), '-scheme', 'Hand', '-derivedDataPath', built];
  let id, hand, orders = 0, turned = 'up';
  // For what only asks and changes nothing: `simctl get_app_container` once hung for two minutes (run 52867563356).
  const ask = (seconds, program, ...args) => ask_again(hung, () => run(seconds, program, ...args));

  async function boot() {
    const devices = JSON.parse(await ask(300, 'xcrun', 'simctl', 'list', '-j', 'devices', 'available')).devices;
    const systems = Object.keys(devices).filter((k) => /\.iOS-/.test(k) && devices[k].length);
    say('iPhone systems here:', systems.map((k) => k.split('.iOS-')[1].replace(/-/g, '.')).sort().join(', '));
    const there = devices['com.apple.CoreSimulator.SimRuntime.iOS-' + system.replace(/\./g, '-')] || [];
    const one = there.find((d) => d.name === name);
    if (!one) throw new Error(`no ${name} with ${system}, only ${there.map((d) => d.name).join(', ') || 'nothing'}`);
    id = one.udid;
    await simctl(400, 'bootstatus', id, '-b');
    say(`${name}, iOS ${system}: booted`);
  }
  async function build() {
    if (fs.existsSync(path.join(built, 'Build', 'Products'))) return; // for the device before this one
    writeProject(folder);
    await run(400, 'xcodebuild', 'build-for-testing', ...xcode, '-destination', 'generic/platform=iOS Simulator', 'CODE_SIGNING_ALLOWED=NO', 'ARCHS=arm64', 'COMPILER_INDEX_STORE_ENABLE=NO');
    say('the hand is built');
  }
  async function startHand(again = 1) {
    for (const f of ['order.txt', 'answer.txt']) fs.rmSync(path.join(folder, f), { force: true });
    const out = fs.openSync(log, 'a');
    hand = spawn('xcodebuild', ['test-without-building', ...xcode, '-destination', 'platform=iOS Simulator,id=' + id, '-destination-timeout', '120', '-parallel-testing-enabled', 'NO', '-resultBundlePath', path.join(folder, `hand-${Date.now()}.xcresult`)], { stdio: ['ignore', out, out] });
    const mine = hand;
    hand.on('exit', () => { if (hand === mine) hand = null; });
    // xcodebuild sometimes hangs right after its first lines, without a word (run 52835339374). A slow Mac takes 76 seconds.
    try { await answered(0, again ? silence : 2 * silence); } catch (e) {
      if (!again) throw e;
      hung('the hand is started once again:', e.message.slice(0, 300));
      mine.kill('SIGKILL');
      return startHand(again - 1);
    }
    say('the hand is ready');
  }
  async function answered(n, seconds) {
    for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(30)) {
      let text = '';
      try { text = fs.readFileSync(path.join(folder, 'answer.txt'), 'utf8'); } catch { /* not there yet */ }
      if (text.startsWith(n + ' ')) return text.slice(String(n).length + 1);
      if (!hand) throw fault('machine', 'the hand is gone: ' + fs.readFileSync(log, 'utf8').slice(-3000));
    }
    throw fault('machine', `the hand did not answer order ${n} within ${seconds} s`);
  }
  async function order(...words) {
    if (!hand) await startHand();
    const n = ++orders;
    fs.writeFileSync(path.join(folder, 'order.new'), `${n} ${words.join(' ')}`);
    fs.renameSync(path.join(folder, 'order.new'), path.join(folder, 'order.txt'));
    return answered(n, 90 * room);
  }

  // Only the simulator's programs: their files lie inside its own copy of the iPhone's system.
  const SAFARI = 'RuntimeRoot/.*(MobileSafari.app/MobileSafari|/Web.app/Web|com.apple.WebKit.(WebContent|Networking|GPU))';
  const write = async (what, ...of) => fs.writeFileSync(path.join(folder, `menu-${what}.txt`), await order('tree', ...of));
  // Presses the first of these names that is there within so many seconds; gives what it was, or null.
  const press = async (where, seconds, ...names) => {
    const said = await order('press', where, seconds, names.join('|'));
    if (said !== 'none') say('pressed', said.replace(/^pressed /, ''));
    return said === 'none' ? null : said;
  };
  let glass; // the screen's size
  const phone = {
    name: `${name}, iOS ${system}`,
    get id() { return id; },
    simctl, ask,
    async start() {
      await Promise.all([boot(), build()]);
      await startHand();
    },
    load,
    async open(url) {
      for (let i = 1; ; i++) {
        try { await simctl(120, 'openurl', id, url); break; } catch (e) { if (i === 3) throw e; say('opening the page again:', e.message.slice(0, 300)); await wait(3000); }
      }
    },
    alone: false, // whether the page runs by itself, from the home screen
    // Safari comes to the front; "board" only means the glass itself, whatever it shows.
    front: async (what = 'front') => { const [w, h] = (await order(what)).split(' ').map(Number); return glass = { w, h }; },
    tap: (x, y) => order('tap', x, y),
    twice: (x, y) => order('twice', x, y),
    stroke: (...from) => order('stroke', ...from),
    turn: async (side) => { await order('turn', side); turned = side; },
    home: () => order('home'),
    tree: () => order('tree'),
    async picture(file) {
      await simctl(30, 'io', id, 'screenshot', '--mask=black', file); // a test goes on without it
      // Turned the way the player holds the phone. Xcode 27 does that itself, 16 gives the upright phone's.
      const head = fs.readFileSync(file), wide = head.readUInt32BE(16) > head.readUInt32BE(20);
      if ((turned === 'left' || turned === 'right') && !wide) await run(60, 'sips', '--rotate', turned === 'left' ? '270' : '90', file);
    },
    // Puts the page that Safari shows on the home screen, through Safari's own menus. They differ from
    // system to system, so it tries several names and leaves what the screen held at each step.
    async install(title, picture) {
      if (!await press('safari', 2, 'ShareButton', 'Share')) { // newer systems have it behind "•••"
        await write('1-safari');
        if (!await press('safari', 2, 'MoreMenuButton', 'MoreButton', 'More', 'Page Menu')) {
          say('no "•••" by name, so the corner where it is');
          await order('tap', glass.w - 45, glass.h - 50);
        }
        await wait(1000);
        await picture('menu-2-more');
        await write('2-more');
        if (!await press('safari', 4, 'Share', 'Share…', 'Share...', 'ShareButton')) throw new Error('no "Share"');
      }
      await wait(2000);
      await picture('menu-3-share');
      await write('3-share');
      let found;
      for (let i = 0; i < 6 && !found; i++) {
        found = await press('safari', 1, 'Add to Home Screen');
        if (!found && i === 2) await press('safari', 1, 'View More', 'Show More', 'More');
        else if (!found) await order('stroke', glass.w / 2, glass.h * 0.8, glass.w / 2, glass.h * 0.4);
        if (!found) await wait(700);
      }
      if (!found) throw new Error('no "Add to Home Screen"');
      await wait(2000);
      await picture('menu-4-add');
      await write('4-add');
      if (!await press('safari', 5, 'Add')) throw new Error('no "Add"');
      await wait(2000);
    },
    // Starts it from its picture on the home screen.
    async open_icon(title, picture) {
      await order('home');
      await wait(1500);
      let found;
      for (let i = 0; i < 4 && !found; i++) {
        if (i) { await order('stroke', glass.w * 0.9, glass.h * 0.4, glass.w * 0.1, glass.h * 0.4); await wait(1000); }
        await picture('menu-5-home-screen');
        found = await press('board', 1, title);
      }
      if (!found) { await write('5-home-screen', 'board'); throw fault('unclear', 'it is not on the home screen'); }
      phone.alone = true;
    },
    // The numbers of the programs whose line fits. pgrep fails when there is none.
    running: (line) => ask(20, 'pgrep', '-f', line).then((all) => all.split('\n').filter(Boolean).map(Number), (e) => { if (e.whose === 'machine') throw e; return []; }),
    web_log: () => simctl(90, 'spawn', id, 'log', 'show', '--last', '4m', '--style', 'compact', '--predicate',
      '(subsystem == "com.apple.WebKit" OR process == "Web" OR process == "runningboardd") AND (eventMessage CONTAINS[c] "terminat" OR eventMessage CONTAINS[c] "respons" OR eventMessage CONTAINS[c] "crash" OR eventMessage CONTAINS[c] "reload" OR eventMessage CONTAINS[c] "exit" OR eventMessage CONTAINS[c] "suspend")'),
    // What a phone does when it needs the memory: no goodbye.
    async kill() {
      const ids = await phone.running(SAFARI);
      for (const p of ids) try { process.kill(p, 'SIGKILL'); } catch { /* it went with another */ }
      return ids.length;
    },
    // Listens to the page's console from now on; what comes back ends that and gives the lines.
    async listen(url) {
      const ear = spawn('python3', [path.join(__dirname, 'inspector.py'), url, id]);
      let out = '', wrong = '';
      ear.stdout.on('data', (d) => { out += d; });
      ear.stderr.on('data', (d) => { wrong += d; });
      let gone = false;
      const over = new Promise((r) => ear.on('close', () => { gone = true; r(); }));
      for (const end = Date.now() + 90000 * room; !out.includes('listening') && !gone && Date.now() < end;) await wait(100);
      return async () => {
        ear.stdin.end();
        await Promise.race([over, wait(10000 * room)]);
        ear.kill('SIGKILL');
        const got = JSON.parse(out.split('\n').find((l) => l.startsWith('{')) || JSON.stringify({ console: [], trace: [wrong] }));
        if (wrong) say('the listener:', wrong.trim().slice(-2000));
        fs.writeFileSync(path.join(folder, 'inspector.json'), JSON.stringify(got, null, 1));
        return got.console.map((m) => `${m.level} (${m.source}): ${m.text}`);
      };
    },
    async stop() {
      if (hand) hand.kill('SIGKILL');
      await simctl(40, 'shutdown', id).catch(() => {});
    },
  };
  return phone;
};
