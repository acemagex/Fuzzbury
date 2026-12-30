---
title: LÖVE Lessons
summary: What went wrong with LÖVE 11.5 itself, on the iPhone too, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tests/art/love/
  - tools/iphone/
  - tests/game/iphone/app.js
---

# LÖVE lessons

- In a shader, `number` is LÖVE's own word for `float`. A variable of that name fails with "syntax error, unexpected FLOAT". (2026-12-30)
- A program that fails shows LÖVE's blue screen and waits for somebody to close it, so a script that started it hangs. Give a test program a `love.errorhandler` that prints and ends, as in `tests/art/love/main.lua`, and start it with a time limit. (2026-12-30)
- `love.filesystem.write` makes no folder: a file in one that is missing is refused. Call `love.filesystem.createDirectory` before each write, also when something else was to make the folder; that can fail, as on a full phone. (2026-12-30)

## On the iPhone

- `love.window.getSafeArea` answers in points there, even with `usedpiscale = false`, while everything else counts in pixels. Multiply it by `love.window.getNativeDPIScale()`. (2026-12-30)
- No event tells that the player leaves or comes back. `love.graphics.isActive()` does: LÖVE stops drawing meanwhile. (2026-12-30)
- Real music, read bit by bit ("stream"), can hang the app after a phone call ([LÖVE's issue 2269](https://github.com/love2d/love/issues/2269), read, not seen here). The repair stands there; it has to be in before the first streamed tune. (2026-12-30)
- Linking LÖVE by hand: the missing names in the linker's message tell which of Apple's frameworks is left out. SDL's controller part needs CoreBluetooth, and LÖVE's own project for Xcode doesn't name it. (2026-12-30)
- A tap by the test tool on a turned phone can land elsewhere than meant, and press something there. Learn after each turn which way fits, and read the state afterwards instead of assuming it. A settings file is there only after the first change. (2026-12-30)
- Rehearse with a stand-in that answers as LÖVE does on an iPhone (`app.js stand-in`). It found three mistakes for nothing; on the Mac only two were left, one missing framework and one file expected too early. (2026-12-30)
