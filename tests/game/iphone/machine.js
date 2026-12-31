// GitHub's Macs can be so busy that a program doesn't get its turn for minutes, or never (issue 87). What measure.js and
// app.js do about that: how long they wait, when they start something once again, and whose fault a problem was.
'use strict';
const fs = require('fs');
const os = require('os');
const path = require('path');

const on_mac = process.platform === 'darwin';
const load = () => (on_mac ? 'load ' + os.loadavg().map((n) => n.toFixed(0)).join('/') + ` on ${os.cpus().length} cores` : 'no load measured');
const swamped = () => on_mac && os.loadavg()[0] > 10 * os.cpus().length;

// The limits in the tests fit the slowest evening so far. With this they fit a Mac that is twice as slow.
const room = on_mac ? 2 : 1;
// So many seconds without any sign of life, and an app or a page is started once again; then it gets twice as long.
// On a slow Mac the first sign takes 14 seconds, a first page 51. Twice it came only after 114 and 158. The latter app was
// started once again meanwhile, and was there after 14.
const silence = on_mac ? 150 : 5;

// An error that knows whose fault it is: 'machine', 'game', 'late' for what came too late or never, 'unclear'.
const fault = (whose, text) => Object.assign(new Error(text), { whose });

// Asks once again when the machine gave no answer. Only for questions: they change nothing, so nothing is forgiven by it.
async function ask_again(hung, question) {
  try { return await question(); } catch (e) {
    if (e.whose !== 'machine') throw e;
    hung('asked once again:', e.message.slice(0, 300));
    return question();
  }
}

function verdict(say) {
  const count = { game: 0, machine: 0, unclear: 0 };
  let hung = 0;
  return {
    // Counts a problem and gives whose fault it was. An error without a mark is the game's, or the test's own.
    blame(e) {
      let whose = (e && e.whose) || 'game';
      if (whose === 'late') whose = swamped() ? 'unclear' : 'game';
      count[whose]++;
      return { game: 'the game\'s fault', machine: 'the machine\'s fault', unclear: 'whose fault can\'t be told' }[whose] + ', ' + load();
    },
    // The machine hung, but the test could go on.
    hung(...what) { hung++; say('THE MACHINE HUNG:', ...what, '|', load()); },
    // The last line. GitHub also shows it above the log.
    last() {
      const { game, machine, unclear } = count, all = game + machine + unclear;
      const parts = [game && `${game} the game's (or this test's)`, machine && `${machine} the machine's`, unclear && `${unclear} that can't be told`].filter(Boolean);
      const line = (all ? `${all} WRONG: ${parts.join(', ')}` : 'all is right') + (all && !game && !unclear ? '. The game did nothing wrong in what was played' : '')
        + (hung ? `. The machine hung ${hung === 1 ? 'once' : hung + ' times'}, and the test went on` : '');
      say(line);
      if (process.env.GITHUB_ACTIONS) console.log(`::${game ? 'error' : all || hung ? 'warning' : 'notice'}::${line}`);
      return all;
    },
  };
}

// Why the system says that a program ended, from its report. SIGTERM_TIMEOUT is no crash: the simulator was shut down, and
// on a slow Mac the game was still busy with a picture. Whatever the system ends goes with SIGKILL; the rest are crashes.
function why_ended(report) {
  try {
    const { captureTime, exception = {}, termination = {} } = JSON.parse(report.slice(report.indexOf('\n') + 1));
    return { crashed: Boolean(exception.signal) && exception.signal !== 'SIGKILL', why: [captureTime, exception.type, exception.signal, termination.indicator].filter(Boolean).join(', ') };
  } catch (e) { return { crashed: false, why: 'a report that reads differently: ' + e.message }; }
}
// The reports about programs with such a name. They are copied into `folder`.
function reports(folder, which) {
  const from = path.join(os.homedir(), 'Library', 'Logs', 'DiagnosticReports');
  if (!on_mac || !fs.existsSync(from)) return [];
  return fs.readdirSync(from).filter((f) => f.endsWith('.ips') && which.test(f)).map((file) => {
    fs.copyFileSync(path.join(from, file), path.join(folder, file));
    return { file, ...why_ended(fs.readFileSync(path.join(from, file), 'utf8')) };
  });
}

// For the stand-ins, so that a rehearsal can hang too: HANGS="silent:2 stuck:5" is trouble with the second and the fifth
// start. Each stand-in says which kinds it knows.
function hangs() {
  const all = Object.fromEntries((process.env.HANGS || '').split(/\s+/).filter(Boolean).map((one) => one.split(':').reverse()));
  let n = 0;
  return () => all[++n];
}

module.exports = { load, room, silence, fault, ask_again, verdict, reports, hangs };
