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
- **Two pull requests can each be free of conflicts with `main` and still collide with each other.** Before merging the first, try the pair: `git merge-tree --write-tree --name-only <one> <other>`. (2026-12-30)
- **A run that vanishes without a log** has lost its machine. A test of ours ended all programs of a user inside a system it had opened, and that user had the number 1001, as GitHub's own runner. Give such a user a number of its own, and start the test with `unshare --pid`, so that it only sees what it started. It cost 18 minutes. (2026-12-30)
- A workflow that isn't on `main` yet can be started by hand only after a push has run it on its branch once: add a `push` trigger for that branch, and take it out again. (2026-12-30)
