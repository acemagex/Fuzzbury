---
title: Web Lessons
summary: What went wrong with love.js and the web page, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tests/engine/web/
  - tests/game/web.js
  - web/
  - .github/workflows/iphone.yml
---

# Web lessons

- love.js copies saves into the browser's storage only when the page says it is closing, and phones often don't say so. Call `Module.keepFiles` after each save (`tests/engine/web/build.js` adds it), and test a save by killing the browser: a reload alone looks fine without it. (2026-12-29)
- While a page closes, love.js makes the browser's storage look just like the page's own files, and deletes what the page lacks. An older tab without a pet erased the pet of the newer one that way, and so did a page that was closed before its files had arrived. Our copy never deletes and asks the page first (`KEEPING` in `tools/game.js`). `tests/engine/web/` still has the fault. (2026-12-30)
- love.js stores a file only if its time is later than the stored one. After a visit with the clock ahead nothing was saved any more, without an error. (2026-12-30)
- A browser without room takes the whole copy back at the end ("abort"), and love.js doesn't listen for that. (2026-12-30)
- Never send love.js a made-up `beforeunload` event to make it save: it also ends the game, which then stands still without an error. (2026-12-29)
- A page may play sound once a touch has ended. love.js listens to its start, once, so the first tap stays silent unless the page wakes the sound on `touchend` as well. (2026-12-29)
- Edge never answers a picture or a touch sent to a tab that lies behind another one, and a test then hangs without an error. Send `Page.bringToFront` first, and give every command a deadline, as in `tests/game/web.js`. (2026-12-30)
- To hear whether music stutters, compare its silences with those the piece has itself: a rest of 145 ms looked just like a dropout. (2026-12-30)
- Tap more than once in a test. The first tap can work and still have broken the game. (2026-12-29)

## Every page with love.js in it copies these from `tests/engine/web/page.html`

- **Letters:** hand the graphics four bytes a point instead of two (`four`). Otherwise the iPhone's Safari, at least in the simulator, forgets the older letters of a font each time a new one comes: "5 pats" became "5". Pictures of our own have four and were never hit. The cause inside Safari is unknown. (2026-12-30)
- **The engine:** fetch `love.wasm` in the page's own script and hand it over (`instantiateWasm`). As `<link rel="preload">` Safari fetched it twice after a reload, and warned about it. (2026-12-30)
- **Width:** `100%`, not `100vw`, which left a column of points empty on a turned iPhone. (2026-12-30)
- **Sound and saves,** as in the lessons above. A page may put its sound to sleep while nobody sees it: Safari lets it wake again without a new tap. (2026-12-30)
- **Turned phones:** keep buttons out of `env(safe-area-inset-…)`: up to 62 points on each side, 21 at the bottom. Upright, inside Safari, all of them are 0. (2026-12-30)

## Testing in the iPhone's simulator

- Look at the pictures, not only at the numbers. Every number was right while the letters were gone. (2026-12-30)
- Try a repair at the moment the fault shows. Nine repairs for the letters looked fine, because each was judged before a new letter came. Then rebuild the fault without LÖVE: that showed in one run which pictures it hits. (2026-12-30)
- Safari's console tells only what comes after somebody listens: listen first, then load the page. The line to it lies in another place with Xcode 27 than with 16, so `inspector.py` asks for it in three ways. (2026-12-30)
- Right after its start a simulator is so busy that a page's first line waited 14 seconds. Take times from a later visit to a new address. (2026-12-30)
- No single machine of GitHub's has the oldest and the newest iPhone system, so the workflow uses two. (2026-12-30)
- A workflow that isn't on `main` yet can be started by hand on its branch once a push has run it there. (2026-12-30)
