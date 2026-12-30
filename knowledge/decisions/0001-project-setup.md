---
title: 0001 Project Setup
summary: A lean version of the setup the author's other projects use, and what was left out.
kind: decision
status: active
updated: 2026-12-29
---

# 0001 Project setup

**What.** The same loop as the author's other projects: tasks are GitHub issues, each gets a branch and a folder of its own, `main` changes only through a pull request with green checks, and knowledge pages live next to the code. The format of the pages, the knowledge checker and the secret scan come from the author's project kit.

**Kept short on purpose.** The author asked for instructions that don't bloat. `tools/check.js` limits what every session loads to 7 KB and a page to 10 KB. When something doesn't fit, move detail into a page that is opened when needed; don't raise the limit.

**Left out for now:** the weekly reserve, the ideas and proposals lists, and a change log (git has it). Add one when it is missed.

**Shared with the author's other projects:** their wishes, general lessons, command checks and turns on the PC live in the Workshop (`D:/Programming/Workshop`). Fuzzbury keeps no copies, except the few lessons in [Core](../lessons/core.md) that no check catches.

**GitHub can't enforce the rule for `main`** in a private repository on a free plan. The commit hook and `tools/task.js merge`, which waits for a green check of the exact commit, do it instead.

**Think again** when a second person joins, or the repository goes public: then turn on GitHub's own branch protection, and read every page for what shouldn't be public.
