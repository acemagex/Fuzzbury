---
title: How We Work
summary: From an issue to merged work, what a good issue holds, and what the delegator does.
kind: guide
status: active
updated: 2026-12-29
covers:
  - tools/task.js
  - tools/check.js
---

# How we work

## One issue, start to finish

1. `node tools/task.js new <issue#>` claims it, and makes `.tasks/<issue#>` on a branch of its own.
2. Work and commit there, in small commits. The first commit's title becomes the pull request's title, and the commit texts its description.
3. Fix the pages your change makes wrong, `knowledge/now.md` too if the focus changed.
4. `node tools/task.js pr <issue#>` checks, pushes and opens the pull request.
5. Tell the delegator: what is done, what was tested and how, what isn't, and every problem you met.

Work you find along the way becomes a new issue. It doesn't slip into this one.

**Temporary files** go into `local/temp/` of the folder you work in, never into the PC's shared Temp. Git ignores it, and in a task's folder it goes with the folder. Give each run its own subfolder with a short name, and remove it afterwards. A repository inside `local/temp/` still lies inside ours: a test that must be outside of any sets `GIT_CEILING_DIRECTORIES`, as `tools/test-secret-scan.ps1` does.

**Before heavy work** (an export, an Android build, a speed test, anything that keeps the PC busy) run `node D:/Programming/Workshop/tools/ws.js pc`, and book a turn if it says so. The author's other projects use the same PC.

## A good issue

What should be true when it is done, how to tell, which pages to read, and what to leave alone. `agent-ready` means that nothing in it needs the author first.

| Label | Meaning |
|---|---|
| `agent-ready` | free to take |
| `in-progress` | taken; `tools/task.js` sets and removes it |
| `needs-author` | waits for a choice, an account or a device of the author's |

Milestones are the build order: Engine test, Core game, Content, Online, Release.

## The delegator

The session the author runs the project from.

- Turns the author's words into decisions in [Goals](../goals.md) and into issues.
- Hands issues to nested sessions, side by side where they don't touch the same files. Each gets the issue number, and the pages to read.
- Brings their questions to the author, and answers back.
- Merges with `node tools/task.js merge <issue#>`, and tells the author what is new.
- Looks after Fuzzbury's row on the author's overview page (`D:/Programming/Workshop/overview/README.md`), and answers what the other projects ask (`ws inbox`).
- Asks for a separate review first when a change touches accounts, saves, children, payments or anything that could lose a pet.
