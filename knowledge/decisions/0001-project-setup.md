---
title: 0001 Project Setup
summary: A lean version of the setup the author's other projects use, and what was left out.
kind: decision
status: active
updated: 2026-12-30
---

# 0001 Project setup

**What.** The same loop as the author's other projects: tasks are GitHub issues, each gets a branch and a folder of its own, `main` changes only through a pull request with green checks, and knowledge pages live next to the code. The format of the pages, the knowledge checker and the secret scan come from the author's project kit.

**Kept short on purpose.** The author asked for instructions that don't bloat. `tools/check.js` limits what every session loads to 7 KB and a page to 10 KB. When something doesn't fit, move detail into a page that is opened when needed; don't raise the limit.

**Left out for now:** the weekly reserve, the ideas and proposals lists, and a change log (git has it). Add one when it is missed.

**What is only about one PC,** such as taking turns on it with the author's other projects, stands in `CLAUDE.local.md`, which git ignores. `tools/check.js` turns red when a page names such a folder.

**Public since 2026-12-30.** Before that, every version of every file, all issues with their edits, and the logs of all runs were searched for secrets and personal things.

**GitHub enforces the rule for `main`:** only a pull request with a green `checks` job gets in, the author's too, and nobody can force-push or delete it. It also refuses a push that holds a known kind of key. The commit hook and `tools/task.js merge` look before that.

**Think again** when a second person joins.
