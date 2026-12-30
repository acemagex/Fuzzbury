// What GitHub's machines have cost this month, for all private repositories of the account: they share one free part.
//
//   node tools/minutes.js [2026-12-01]     since that day; without one, since the first of this month
//
// Run it before starting anything on a Mac. GitHub itself doesn't tell our login, so this adds up every job, rounded up
// to whole minutes as GitHub does. When the free part is used up, no job starts any more, and nothing can be merged.
'use strict';
const { execFile } = require('child_process');

// https://docs.github.com/en/billing/concepts/product-billing/github-actions, read on 2026-12-30. Dollars a minute.
const PRICES = { Linux: 0.006, Windows: 0.010, Mac: 0.062 };
const FREE = 12; // dollars a month. It starts anew with the account's billing cycle, which only its owner can see
const AT_ONCE = 12;

const gh = (...args) => new Promise((done, fail) => execFile('gh', args, { maxBuffer: 1 << 28 },
  (error, out, why) => (error ? fail(new Error(why || error.message)) : done(JSON.parse(out)))));
const machine = (labels) => (/mac|xcode/i.test(labels) ? 'Mac' : /windows/i.test(labels) ? 'Windows' : 'Linux');

async function runsOf(repo, since) {
  const runs = [];
  for (let page = 1; ; page++) {
    const some = (await gh('api', `repos/${repo}/actions/runs?per_page=100&page=${page}&created=>=${since}`)).workflow_runs;
    runs.push(...some.map((run) => ({ repo, id: run.id, name: `${repo.split('/')[1]}: ${run.name}` })));
    if (some.length < 100) return runs;
  }
}

async function main() {
  const since = process.argv[2] || new Date().toISOString().slice(0, 8) + '01';
  if (!/^\d{4}-\d\d-\d\d$/.test(since)) throw new Error('give the day as 2026-12-01');
  const repos = (await gh('repo', 'list', '--visibility', 'private', '--limit', '200', '--json', 'nameWithOwner')).map((r) => r.nameWithOwner);
  const runs = (await Promise.all(repos.map((repo) => runsOf(repo, since)))).flat();

  const sums = {};
  let all = 0, refused = 0, next = 0;
  await Promise.all(Array.from({ length: AT_ONCE }, async () => {
    while (next < runs.length) {
      const run = runs[next++];
      const { jobs } = await gh('api', `repos/${run.repo}/actions/runs/${run.id}/jobs?per_page=100&filter=all`);
      for (const job of jobs) {
        if (job.conclusion === 'skipped' || !job.started_at) continue;
        if (!job.runner_name) { // it never got a machine
          if (job.conclusion === 'failure') refused++;
          continue;
        }
        const kind = machine(job.labels.join(' '));
        const minutes = Math.max(1, Math.ceil((new Date(job.completed_at || Date.now()) - new Date(job.started_at)) / 60000));
        const sum = sums[`${run.name}, ${kind}`] ??= { minutes: 0, dollars: 0 };
        sum.minutes += minutes;
        sum.dollars += minutes * PRICES[kind];
        all += minutes * PRICES[kind];
      }
    }
  }));

  for (const [name, sum] of Object.entries(sums).sort((a, b) => b[1].dollars - a[1].dollars)) {
    console.log(`$${sum.dollars.toFixed(2).padStart(6)}  ${String(sum.minutes).padStart(4)} min  ${name}`);
  }
  console.log(`$${all.toFixed(2).padStart(6)}  of $${FREE} that are free, in ${runs.length} runs since ${since}`);
  const left = Math.floor((FREE - all) / PRICES.Mac);
  console.log(left > 0 ? `That leaves about ${left} minutes on a Mac, if nothing else runs.` : 'The free part is used up.');
  if (refused) console.log(`${refused} jobs failed without ever getting a machine: "gh run view <id>" says why, under ANNOTATIONS.`);
}

main().catch((error) => { console.error(error.message); process.exit(1); });
