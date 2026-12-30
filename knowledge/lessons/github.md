---
title: GitHub Lessons
summary: What went wrong with GitHub's machines and could again, and what their minutes cost.
kind: reference
status: active
updated: 2026-12-30
covers:
  - .github/workflows/
---

# GitHub lessons

- **The free minutes of the month are shared** by every workflow, the check before each merge included. A minute on a Mac counts as ten, on Windows as two, on Linux as one, and each job is rounded up. So anything for a Mac starts by hand only, and an issue that uses one gets a limit. (2026-12-30)
- **How many are left can't be read from here:** the login may not see the bill ("404", it lacks the scope `user`). Add up the used ones instead: `gh run list --workflow <file>` gives the runs, `gh api repos/acemagex/Fuzzbury/actions/runs/<id>/jobs` each job's machine, start and end. The first two days came to about 500 counted minutes, 340 of them for the iPhone. (2026-12-30)
- **Every job red within seconds, and no log,** can mean that GitHub started none: `gh run view <id>` tells why under ANNOTATIONS. "Account payments have failed or your spending limit needs to be increased" says nothing about the code, and only the author can clear it. Then `gh run rerun <id>`. It came after about 1,300 counted minutes of this repository in one month; what the account's others used isn't known. (2026-12-30)
- **After merging, look at `main`'s own check:** `gh run list --workflow checks --branch main --limit 1`. `task.js merge` only waits for the pull request's. `main` was red after five merges, and nobody saw it until the next pull request failed. (2026-12-30)
- **Before weighing what some code makes in memory, run it once after `collectgarbage()`.** The clean-up also gives back room that Lua keeps for calls, and the first run takes it again: 0.06 KB on Lua 5.5. On Luau, whose clean-up can't be stopped, weigh many short rounds as well: there the same code was green once and red twice. (2026-12-30)
- **Two pull requests can each be free of conflicts with `main` and still collide with each other.** Before merging the first, try the pair: `git merge-tree --write-tree --name-only <one> <other>`. (2026-12-30)
- **Commit, push and starting a run are three steps, each after reading how the one before ended.** Sent together, a commit had failed, the push brought the state before it, and two dear Mac jobs started on that. Compare `headSha` in `gh run list --workflow <file> --limit 1` with `git rev-parse HEAD`; `gh run cancel <id>` still saved most of the minutes. (2026-12-30)
- **A run that vanishes without a log** has lost its machine. A test of ours ended all programs of a user inside a system it had opened, and that user had the number 1001, as GitHub's own runner. Give such a user a number of its own, and start the test with `unshare --pid`, so that it only sees what it started. It cost 18 minutes. (2026-12-30)
- A workflow that isn't on `main` yet can be started by hand only after a push has run it on its branch once: add a `push` trigger for that branch, and take it out again. (2026-12-30)
- **A program that was built on another Ubuntu may not start.** Lua 5.5 came from the cache of a newer machine and asked for a newer `GLIBC`, and a run went by without it. Name the system in the cache's key (`ubuntu-24.04`): `runner.os` only says "Linux". (2026-12-30)
- **`actions/cache` keeps nothing when a later step fails.** For something that takes minutes to build, use `actions/cache/restore` before and `actions/cache/save` right after the build. (2026-12-30)
- **`apt-get update` before each step that installs,** or it fails with "404" once the package was renewed. It had worked only because an earlier step had updated, and that one was skipped the next time. (2026-12-30)
- **Keep a long build's whole output in a file and print the errors when it fails.** `ninja | tail -3` cut the error off, the guess at the cause was wrong, and it cost a second run. `ninja -k 0` shows all errors at once. (2026-12-30)
- `gh api .../jobs/<id>/logs` refuses a log that has colours in it. Add `--allow-escape-sequences`. (2026-12-30)
