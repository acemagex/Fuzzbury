// An iPhone in Apple's simulator, for measure.js. Needs a Mac with Xcode; made for GitHub's.
//
// Touches, turning and the home button come from Hand.swift, a test for Apple's own XCUITest, which this
// file builds and starts. Everything else is Apple's `simctl`. Each thing it calls has a time limit,
// because GitHub's machines are known to hang here (actions/runner-images issues 15553 and 15609).
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');
const { execFile, spawn } = require('child_process');

const wait = (ms) => new Promise((r) => setTimeout(r, ms));
const run = (seconds, program, ...args) => new Promise((good, bad) => {
  execFile(program, args, { timeout: seconds * 1000, killSignal: 'SIGKILL', maxBuffer: 1 << 28 }, (e, out, err) => {
    if (!e) return good(out);
    bad(new Error(`${program} ${args.slice(0, 3).join(' ')}: ${e.killed ? `not done after ${seconds} s` : 'ended with ' + e.code} ${(err + out).trim().slice(-3000)}`));
  });
});
const simctl = (seconds, ...args) => run(seconds, 'xcrun', 'simctl', ...args);

// Xcode's project file is a property list in an old spelling. One bundle of tests, and no app of ours.
function writeProject(folder) {
  const id = (n) => 'F0220000000000000000' + String(n).padStart(4, '0');
  const [project, target, swift, product, group, sources, file, lists, configs] = [1, 2, 3, 4, 5, 6, 7, 8, 10].map((n) => (n < 8 ? id(n) : [id(n), id(n + 1)]));
  const settings = {
    SDKROOT: 'iphoneos', SUPPORTED_PLATFORMS: 'iphoneos iphonesimulator', IPHONEOS_DEPLOYMENT_TARGET: '18.0', TARGETED_DEVICE_FAMILY: '1',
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
module.exports = async (name, system, folder, say) => {
  const built = path.join(folder, 'built'), log = path.join(folder, 'hand.log');
  const xcode = ['-project', path.join(folder, 'Hand.xcodeproj'), '-scheme', 'Hand', '-derivedDataPath', built];
  let id, hand, orders = 0, turned = 'up';

  async function boot() {
    const devices = JSON.parse(await simctl(300, 'list', '-j', 'devices', 'available')).devices;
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
    writeProject(folder);
    await run(400, 'xcodebuild', 'build-for-testing', ...xcode, '-destination', 'generic/platform=iOS Simulator', 'CODE_SIGNING_ALLOWED=NO', 'ARCHS=arm64', 'COMPILER_INDEX_STORE_ENABLE=NO');
    say('the hand is built');
  }
  async function startHand() {
    for (const f of ['order.txt', 'answer.txt']) fs.rmSync(path.join(folder, f), { force: true });
    const out = fs.openSync(log, 'a');
    hand = spawn('xcodebuild', ['test-without-building', ...xcode, '-destination', 'platform=iOS Simulator,id=' + id, '-destination-timeout', '120', '-parallel-testing-enabled', 'NO', '-resultBundlePath', path.join(folder, `hand-${Date.now()}.xcresult`)], { stdio: ['ignore', out, out] });
    const mine = hand;
    hand.on('exit', () => { if (hand === mine) hand = null; });
    await answered(0, 300);
    say('the hand is ready');
  }
  async function answered(n, seconds) {
    for (const end = Date.now() + seconds * 1000; Date.now() < end; await wait(30)) {
      let text = '';
      try { text = fs.readFileSync(path.join(folder, 'answer.txt'), 'utf8'); } catch { /* not there yet */ }
      if (text.startsWith(n + ' ')) return text.slice(String(n).length + 1);
      if (!hand) throw new Error('the hand is gone: ' + fs.readFileSync(log, 'utf8').slice(-3000));
    }
    throw new Error(`the hand did not answer order ${n} within ${seconds} s`);
  }
  async function order(...words) {
    if (!hand) await startHand();
    const n = ++orders;
    fs.writeFileSync(path.join(folder, 'order.new'), `${n} ${words.join(' ')}`);
    fs.renameSync(path.join(folder, 'order.new'), path.join(folder, 'order.txt'));
    return answered(n, 90);
  }

  // Only the simulator's programs: their files lie inside its own copy of the iPhone's system.
  const SAFARI = 'RuntimeRoot/.*(MobileSafari.app/MobileSafari|com.apple.WebKit.(WebContent|Networking|GPU))';
  const phone = {
    name: `${name}, iOS ${system}`,
    async start() {
      await Promise.all([boot(), build()]);
      await startHand();
    },
    load: () => 'load ' + os.loadavg().map((n) => n.toFixed(0)).join('/') + ` on ${os.cpus().length} cores`,
    async open(url) {
      for (let i = 1; ; i++) {
        try { await simctl(120, 'openurl', id, url); break; } catch (e) { if (i === 3) throw e; say('opening the page again:', e.message.slice(0, 300)); await wait(3000); }
      }
    },
    front: async () => { const [w, h] = (await order('front')).split(' ').map(Number); return { w, h }; },
    tap: (x, y) => order('tap', x, y),
    twice: (x, y) => order('twice', x, y),
    stroke: (...from) => order('stroke', ...from),
    turn: async (side) => { await order('turn', side); turned = side; },
    home: () => order('home'),
    tree: () => order('tree'),
    async picture(file) {
      await simctl(60, 'io', id, 'screenshot', '--mask=black', file);
      // Turned the way the player holds the phone. Xcode 27 does that itself, 16 gives the upright phone's.
      const head = fs.readFileSync(file), wide = head.readUInt32BE(16) > head.readUInt32BE(20);
      if (turned !== 'up' && !wide) await run(60, 'sips', '--rotate', turned === 'left' ? '270' : '90', file);
    },
    // What a phone does when it needs the memory: no goodbye.
    async kill() {
      const ids = (await run(20, 'pgrep', '-f', SAFARI)).split('\n').filter(Boolean);
      for (const p of ids) try { process.kill(+p, 'SIGKILL'); } catch { /* it went with another */ }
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
      for (const end = Date.now() + 90000; !out.includes('listening') && !gone && Date.now() < end;) await wait(100);
      return async () => {
        ear.stdin.end();
        await Promise.race([over, wait(10000)]);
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
