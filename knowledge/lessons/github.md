---
title: GitHub Lessons
summary: What went wrong with GitHub's machines and could again, and what their minutes cost.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tools/minutes.js
  - .github/workflows/
---

# GitHub lessons

- **The free part of the month is shared** by every workflow of every private repository of the account, the check before each merge included: $12, at $0.006 a minute on Linux, $0.010 on Windows and $0.062 on a Mac, each job rounded up. When it is used up no job starts, and nothing can be merged. So anything for a Mac starts by hand only, and an issue that uses one gets a limit. (2026-12-30)
- **Before each run on a Mac, `node tools/minutes.js`** adds up what the month has cost; GitHub itself doesn't tell our login. It had been added up once, and not again before the next runs. So on 2026-12-30 everything stopped: about 120 minutes on Macs had taken $7.30 of the $12, in one day. (2026-12-30)
- **After merging, look at `main`'s own check:** `gh run list --workflow checks --branch main --limit 1`. `task.js merge` only waits for the pull request's. `main` was red after five merges, and nobody saw it until the next pull request failed. (2026-12-30)
- **Before weighing what some code makes in memory, run it once after `collectgarbage()`.** The clean-up also gives back room that Lua keeps for calls, and the first run takes it again: 0.06 KB on Lua 5.5. On Luau, whose clean-up can't be stopped, weigh many short rounds as well: there the same code was green once and red twice. (2026-12-30)
- **Two pull requests can each be free of conflicts with `main` and still collide with each other.** Before merging the first, try the pair: `git merge-tree --write-tree --name-only <one> <other>`. (2026-12-30)
- **Commit, push and starting a run are three steps, each after reading how the one before ended.** Sent together, a commit had failed, the push brought the state before it, and two dear Mac jobs started on that. Compare `headSha` in `gh run list --workflow <file> --limit 1` with `git rev-parse HEAD`; `gh run cancel <id>` still saved most of the minutes. (2026-12-30)
- **A run that vanishes without a log** has lost its machine. A test of ours ended all programs of a user inside a system it had opened, and that user had the number 1001, as GitHub's own runner. Give such a user a number of its own, and start the test with `unshare --pid`, so that it only sees what it started. It cost 18 minutes. (2026-12-30)
- A workflow that isn't on `main` yet can be started by hand only after a push has run it on its branch once: add a `push` trigger for that branch, and take it out again. (2026-12-30)
- `gh api .../jobs/<id>/logs` refuses a log that has colours in it. Add `--allow-escape-sequences`. (2026-12-30)
