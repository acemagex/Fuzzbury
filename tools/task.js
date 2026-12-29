// One issue, one branch, one folder.
//
//   node tools/task.js new <issue#>     claim the issue and make .tasks/<issue#> on its own branch
//   node tools/task.js pr <issue#>      check, push and open the pull request
//   node tools/task.js merge <issue#>   wait for GitHub's checks, merge, update main, remove the folder
//   node tools/task.js status           folders, pull requests and issues at a glance
//
// It never forces anything: git refuses to remove a folder with unsaved work or a branch that isn't merged.
'use strict';
const fs = require('fs');
const path = require('path');
const { spawnSync } = require('child_process');

const CLAIMED = 'in-progress';
const CHECK = 'checks'; // the job's name in .github/workflows/checks.yml

function run(program, args, cwd, show) {
  const r = spawnSync(program, args, { cwd, encoding: 'utf8', stdio: show ? 'inherit' : 'pipe' });
  if (r.error) throw new Error(`${program} did not start: ${r.error.message}`);
  return { ok: r.status === 0, out: (r.stdout || '').trim(), err: ((r.stderr || '') + (r.stdout || '')).trim() };
}
function must(program, args, cwd) {
  const r = run(program, args, cwd);
  if (!r.ok) throw new Error(`${program} ${args.slice(0, 3).join(' ')} failed:\n${r.err}`);
  return r.out;
}

function folders() {
  const list = [];
  for (const line of must('git', ['worktree', 'list', '--porcelain'], __dirname).split('\n')) {
    if (line.startsWith('worktree ')) list.push({ dir: line.slice(9).trim(), branch: '' });
    else if (line.startsWith('branch ')) list[list.length - 1].branch = line.trim().slice('branch refs/heads/'.length);
  }
  return list;
}
const home = () => folders()[0].dir; // git lists the main folder first
const folderOf = (n) => folders().find((w) => w.branch.startsWith(`task/${n}-`));
function needFolder(n) {
  const w = folderOf(n);
  if (!w) throw new Error(`issue ${n} has no folder here: node tools/task.js new ${n}`);
  return w;
}

function start(n) {
  const main = home();
  const have = folderOf(n);
  if (have) return console.log(`Issue ${n} already has its folder: ${have.dir} (${have.branch})`);
  const issue = JSON.parse(must('gh', ['issue', 'view', n, '--json', 'title,state,labels,body,url'], main));
  if (issue.state !== 'OPEN') throw new Error(`issue ${n} is closed`);
  if (issue.labels.some((l) => l.name === CLAIMED)) throw new Error(`issue ${n} is claimed already (label ${CLAIMED}): ask the delegator`);
  const slug = issue.title.toLowerCase().replace(/[^a-z0-9]+/g, '-').replace(/^-|-$/g, '').slice(0, 40).replace(/-$/, '') || 'work';
  const dir = path.join(main, '.tasks', n);
  if (fs.existsSync(dir)) throw new Error(`${dir} exists, but git doesn't know it: look at it first`);
  must('git', ['fetch', '--quiet', 'origin', 'main'], main);
  must('git', ['worktree', 'add', '--no-track', '-b', `task/${n}-${slug}`, dir, 'origin/main'], main);
  must('gh', ['issue', 'edit', n, '--add-label', CLAIMED], main);
  console.log(`Issue ${n}: ${issue.title}\n  ${issue.url}\n  folder: ${dir}\n  branch: task/${n}-${slug}\nWork there with absolute paths. When it is done: node tools/task.js pr ${n}\n\n${issue.body}`);
}

function open(n) {
  const w = needFolder(n);
  const dirty = must('git', ['status', '--porcelain'], w.dir);
  if (dirty) throw new Error(`not committed yet in ${w.dir}:\n${dirty}`);
  if (must('git', ['rev-list', '--count', 'origin/main..HEAD'], w.dir) === '0') throw new Error('there are no commits to open a pull request with');
  if (!run(process.execPath, [path.join(w.dir, 'tools', 'check.js')], w.dir, true).ok) throw new Error('the check failed, so no pull request was opened');
  must('git', ['push', '-u', 'origin', w.branch], w.dir);
  const there = JSON.parse(must('gh', ['pr', 'list', '--head', w.branch, '--state', 'open', '--json', 'url'], w.dir));
  if (there.length) return console.log(`Pushed. The pull request is open already: ${there[0].url}`);
  const title = must('git', ['log', '--reverse', '--format=%s', 'origin/main..HEAD'], w.dir).split('\n')[0];
  const story = must('git', ['log', '--reverse', '--format=%b', 'origin/main..HEAD'], w.dir).replace(/^Co-Authored-By:.*$/gim, '').trim();
  const body = `Closes #${n}\n\n${story}\n\n\`node tools/check.js\` passed.\n\n🤖 Generated with [Claude Code](https://claude.com/claude-code)`;
  console.log(must('gh', ['pr', 'create', '--title', title, '--body', body, '--base', 'main'], w.dir));
}

// Green means: this exact commit has the check, and it succeeded. No check at all is not green
// (GitHub starts none for a pull request that conflicts with main).
function waitForGreen(branch, commit, main) {
  const until = Date.now() + 8 * 60 * 1000;
  for (;;) {
    const pr = JSON.parse(must('gh', ['pr', 'view', branch, '--json', 'state,headRefOid,mergeable,statusCheckRollup,url'], main));
    if (pr.state === 'MERGED') return pr;
    if (pr.state !== 'OPEN') throw new Error(`the pull request is ${pr.state.toLowerCase()}: ${pr.url}`);
    if (pr.headRefOid !== commit) throw new Error('GitHub has another commit than this folder: push, or pull, first');
    if (pr.mergeable === 'CONFLICTING') throw new Error('it conflicts with main: merge origin/main into the branch and solve it there');
    const c = (pr.statusCheckRollup || []).find((x) => x.name === CHECK);
    if (c && c.status === 'COMPLETED') {
      if (c.conclusion !== 'SUCCESS') throw new Error(`GitHub's check says ${c.conclusion}: ${c.detailsUrl}`);
      return pr;
    }
    if (Date.now() > until) throw new Error(`GitHub's check hasn't finished after 8 minutes: ${pr.url}`);
    spawnSync(process.execPath, ['-e', 'setTimeout(() => {}, 10000)']);
  }
}

function merge(n) {
  const main = home();
  const w = needFolder(n);
  if (must('git', ['status', '--porcelain'], w.dir)) throw new Error(`${w.dir} has changes that aren't committed`);
  if (must('git', ['symbolic-ref', '--short', 'HEAD'], main) !== 'main') throw new Error(`${main} isn't on main`);
  const commit = must('git', ['rev-parse', 'HEAD'], w.dir);
  console.log("Waiting for GitHub's check...");
  const pr = waitForGreen(w.branch, commit, main);
  if (pr.state !== 'MERGED') must('gh', ['pr', 'merge', w.branch, '--merge', '--match-head-commit', commit], main);
  must('git', ['pull', '--ff-only', '--quiet', 'origin', 'main'], main);
  must('git', ['worktree', 'remove', w.dir], main);
  must('git', ['branch', '-d', w.branch], main);
  run('git', ['fetch', '--quiet', '--prune', 'origin'], main);
  const issue = JSON.parse(must('gh', ['issue', 'view', n, '--json', 'state'], main));
  run('gh', ['issue', 'edit', n, '--remove-label', CLAIMED], main);
  console.log(`Merged: ${pr.url}\nIssue ${n} is ${issue.state.toLowerCase()}. main is up to date, and the folder is gone.`);
}

function status() {
  const main = home();
  console.log('Folders:');
  const own = folders().slice(1);
  for (const w of own) console.log(`  ${w.branch || '(no branch)'}  ${w.dir}${run('git', ['status', '--porcelain'], w.dir).out ? '  (unsaved changes)' : ''}`);
  if (!own.length) console.log('  none');
  const list = (title, args) => {
    const rows = JSON.parse(must('gh', args, main));
    console.log(title + (rows.length ? '' : '\n  none'));
    for (const r of rows) console.log(`  #${r.number}  ${r.title}${r.labels && r.labels.length ? '  [' + r.labels.map((l) => l.name).join(', ') + ']' : ''}`);
  };
  list('Open pull requests:', ['pr', 'list', '--json', 'number,title']);
  list('Open issues:', ['issue', 'list', '--limit', '50', '--json', 'number,title,labels']);
}

try {
  const [what, n] = process.argv.slice(2);
  const jobs = { new: start, pr: open, merge };
  if (what === 'status') status();
  else if (jobs[what] && /^\d+$/.test(n || '')) jobs[what](n);
  else { console.error('node tools/task.js new|pr|merge <issue#>, or: node tools/task.js status'); process.exitCode = 2; }
} catch (e) {
  console.error('task: ' + e.message);
  process.exitCode = 1;
}
