---
title: Web Lessons
summary: What went wrong with love.js and the web page, and could again.
kind: reference
status: active
updated: 2026-12-29
covers:
  - tests/engine/web/
---

# Web lessons

- love.js copies saves into the browser's storage only when the page says it is closing, and phones often don't say so. Call `Module.keepFiles` after each save (`tests/engine/web/build.js` adds it), and test a save by killing the browser: a reload alone looks fine without it. (2026-12-29)
- Never send love.js a made-up `beforeunload` event to make it save: it also ends the game, which then stands still without an error. (2026-12-29)
- A page may play sound once a touch has ended. love.js listens to its start, once, so the first tap stays silent unless the page wakes the sound on `touchend` as well. (2026-12-29)
- Tap more than once in a test. The first tap can work and still have broken the game. (2026-12-29)
