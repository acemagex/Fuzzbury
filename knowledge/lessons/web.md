---
title: Web Lessons
summary: What went wrong with love.js and the web page, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tests/engine/web/
  - tests/game/web.js
  - tests/game/iphone/
  - tests/hidden.js
  - tests/hidden.ps1
  - web/
  - .github/workflows/iphone.yml
---

# Web lessons

- love.js copies saves into the browser's storage only when the page says it is closing, and phones often don't say so. Call `Module.keepFiles` after each save (`tests/engine/web/build.js` adds it), and test a save by killing the browser: a reload alone looks fine without it. (2026-12-29)
- While a page closes, love.js makes the browser's storage look just like the page's own files, and deletes what the page lacks. An older tab without a pet erased the pet of the newer one that way, and so did a page that was closed before its files had arrived. Our copy never deletes, and copies nothing while the page closes (`KEEPING` in `tools/game.js`). `tests/engine/web/` still has the fault. (2026-12-30)
- love.js stores a file only if its time is later than the stored one. After a visit with the clock ahead nothing was saved any more, without an error. (2026-12-30)
- A browser without room takes the whole copy back at the end ("abort"), and love.js doesn't listen for that. (2026-12-30)
- Never send love.js a made-up `beforeunload` event to make it save: it also ends the game, which then stands still without an error. (2026-12-29)
- Browsers keep a page in their memory, fast asleep, and show it again when the player goes back to it. love.js ends the game on `beforeunload`, so in Edge only a still picture came back; Safari doesn't send that event. (2026-12-30)
- A page that falls asleep in the middle of a copy keeps the browser's storage locked. In the iPhone's Safari the game then never started again, in any tab. So a page that leaves (`pagehide`) ends whatever goes on in the storage, and nothing is copied just because the page is hidden or closes. Edge doesn't show the fault: it throws the sleeping page away instead. (2026-12-30)
- A sleeping page hears nothing from a newer one, and a browser may refuse to write marks. What always tells is the storage: compare what lies there with what this page has read or written itself. (2026-12-30)
- The storage can answer late, and the player goes on meanwhile. A page that noted what it saw before the answer, and then copied what was there after it, took its own copy for a stranger's: four quick taps sent the only tab to rest. Note a thing where it is really used, and test with a storage that is kept busy (`busy` in `tests/game/web.js`). (2026-12-30)
- To try such a moment, don't aim for the right millisecond: let a transaction ask one question after the other, so that it never ends by itself (`HOLD` in `tests/game/web.js`). (2026-12-30)
- LÖVE measures its picture only when the window says `resize`. On the iPhone's home screen the last size came after that, and the picture was squeezed. Compare the canvas' pixels with its place on the page. (2026-12-30)
- A page may play sound once a touch has ended. love.js listens to its start, once, so the first tap stays silent unless the page wakes the sound on `touchend` as well. (2026-12-29)
- An Edge started with `--headless=new` leaves something behind on Windows 11: Explorer keeps a small empty window in Alt+Tab for each of its tabs, even after it was asked to close. 1,060 of them stood there after a day of tests, until Explorer started anew. So a test that starts Edge first calls `tests/hidden.js`, which starts the whole test on a desktop of its own and ends all that is left of it. (2026-12-30)
- Edge never answers a picture or a touch sent to a tab that lies behind another one, and a test then hangs without an error. Send `Page.bringToFront` first, and give every command a deadline, as in `tests/game/web.js`. (2026-12-30)
- To hear whether music stutters, compare its silences with those the piece has itself: a rest of 145 ms looked just like a dropout. (2026-12-30)
- A canvas of LÖVE's has only 4 bits a colour in a browser, and `rgba8` is refused there. For a picture whose pixels count, make the page large enough and take it from the screen (`love.graphics.captureScreenshot`). (2026-12-30)
- Leave LÖVE's modules `audio` and `sound` on in a web page. With both off, love.js stopped at its start with "null function"; which of the two it needs wasn't tried. (2026-12-30)
- Tap more than once in a test. The first tap can work and still have broken the game. (2026-12-29)
- Let a stand-in for a server answer late, not at once. One that answered in the first picture hid that the page, once it had copied its files, never said again that they were safe. (2026-12-30)

## Every page with love.js in it copies these from `tests/engine/web/page.html`

- **Letters:** hand the graphics four bytes a point instead of two (`four`). Otherwise the iPhone's Safari, at least in the simulator, forgets the older letters of a font each time a new one comes: "5 pats" became "5". Pictures of our own have four and were never hit. The cause inside Safari is unknown. (2026-12-30)
- **The engine:** fetch `love.wasm` in the page's own script and hand it over (`instantiateWasm`). As `<link rel="preload">` Safari fetched it twice after a reload, and warned about it. (2026-12-30)
- **Width:** `100%`, not `100vw`, which left a column of points empty on a turned iPhone. (2026-12-30)
- **Sound and saves,** as in the lessons above. A page may put its sound to sleep while nobody sees it: Safari lets it wake again without a new tap. (2026-12-30)
- **Turned phones:** keep buttons out of `env(safe-area-inset-…)`: up to 62 points on each side, 21 at the bottom. Upright, inside Safari, all of them are 0. (2026-12-30)

## Testing in the iPhone's simulator

- Look at the pictures, not only at the numbers. Every number was right while the letters were gone. (2026-12-30)
- Try a repair at the moment the fault shows. Nine repairs for the letters looked fine, because each was judged before a new letter came. Then rebuild the fault without LÖVE: that showed in one run which pictures it hits. (2026-12-30)
- Send single taps. Of a double tap by the test tool a busy simulator's Safari can lose the second: three of five went missing, and a letter of the suggested name stayed. (2026-12-30)
- Safari's console tells only what comes after somebody listens: listen first, then load the page. The line to it lies in another place with Xcode 27 than with 16, so `inspector.py` asks for it in three ways. (2026-12-30)
- Right after its start a simulator is so busy that a page's first line waited 14 seconds. Take times from a later visit to a new address. (2026-12-30)
- Safari keeps a page in its memory only while no request of it is open. A test that lets the page wait for orders has to stop that before it leaves (`test.leave` in `report.js`). (2026-12-30)
- Before the first run on the Mac, play the whole script in Edge (`measure.js stand-in`). Its own mistakes showed there for free; the two real faults of Safari showed only on the Mac. It plays on GitHub's `windows-latest` too, in 1.5 to 3 minutes, with `FUZZBURY_HIDDEN=1` and Edge started with `--enable-unsafe-swiftshader`; whether it needs that switch wasn't tried. (2026-12-30)
- When a part fails, the next ones can fail because of it. Take the numbers they count with from the page again, and give each part an address of its own. (2026-12-30)
- No single machine of GitHub's has the oldest and the newest iPhone system, so the workflow uses two. (2026-12-30)
- `xcodebuild` can hang right after its first lines and say nothing more. The test starts it once again after 150 seconds. (2026-12-30)
- Safari can throw a page away while it loads, and load it anew by itself. A test that keeps listening to the first load waits in vain while the game is there on the picture. Follow the newest load. (2026-12-30)
- A page that loads itself anew takes its unfinished requests along, so its last note can get lost. A test waited in vain to hear that a tap had arrived, while the tap had long woken the page. There the page that comes next is the sign. (2026-12-30)
- `Script error.` without a place comes from a script that isn't the page's own. One came at the moment the test pressed Safari's Share button. (2026-12-30)
- An app that says nothing may only be late. One was given up after 90 seconds and called dead; its first line came after 114, in the middle of the next part. Another one came after 158. Compare the times of the app's own lines with those of GitHub's log. The line with the app's number says nothing about that: `simctl launch --console` holds it back until the app has ended. (2026-12-30)
- Even a mere question to `simctl` can hang on a busy Mac: `get_app_container` gave no answer for two minutes, while the game had done everything right. Asking again changes nothing, so the test does that once, and it remembers the folder. (2026-12-30)
- A crash report of our app with `SIGTERM_TIMEOUT` is no crash: the simulator was shut down while a slow Mac was still drawing a picture. The test now prints the reason. (2026-12-30)
- A workflow that isn't on `main` yet can be started by hand on its branch once a push has run it there. (2026-12-30)
