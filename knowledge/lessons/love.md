---
title: LÖVE Lessons
summary: What went wrong with LÖVE 11.5 itself, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tests/art/love/
---

# LÖVE lessons

- In a shader, `number` is LÖVE's own word for `float`. A variable of that name fails with "syntax error, unexpected FLOAT". (2026-12-30)
- A program that fails shows LÖVE's blue screen and waits for somebody to close it, so a script that started it hangs. Give a test program a `love.errorhandler` that prints and ends, as in `tests/art/love/main.lua`, and start it with a time limit. (2026-12-30)
- Two runs of `tests/game/windows.ps1` at the same moment spoil each other: both use a hidden desktop called `FuzzburyTest` and find the game by its title, so one game got every tap twice and the other none. It looks as if the game lost taps. Until each run has a desktop of its own, see that no other session tests. (2026-12-30)
