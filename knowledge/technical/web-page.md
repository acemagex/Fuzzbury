---
title: The Web Page
summary: How the game runs as a web page: loading in parts, saves, tabs, start times, and how it does in the iPhone's Safari and on its home screen.
kind: spec
status: active
updated: 2026-12-30
covers:
  - web/
  - tools/game.js
  - tests/game/web.js
  - tests/game/iphone/
  - .github/workflows/iphone.yml
---

# The web page

`tools/game.js web` puts what the first picture needs into `first.love` (65 KB), and each other species into a part of its own (about 4 KB). The game prints `[want] species/cat`, the page fetches the part and lays it down, and `love2d/parts.lua` takes it in. Until then the pet's place is empty, and the game goes on. The page remembers what was wanted and fetches it at once at the next visit. All things and rooms are still in the first file; when they get many, `partOf` in `tools/game.js` has to split them as well.

The page also wakes the sound at the first tap and is silent while hidden.

## A start that stands still

A phone can let a page wait, for a file or for its storage. After ten seconds in which nothing went on, the page says that it takes longer than usual, that nothing is changed meanwhile, and that closing Fuzzbury and opening it again may help. It does nothing else. The message goes once the game gets in, and nothing is written before the home has been read.

A slow line isn't a standstill: each piece of the engine that arrives counts as progress, as does each step of love.js, of the storage and of the game. Only the script `love.js` (under 100 KB on the line) counts as a whole. Seconds in which the page sleeps or lies in the background don't count.

**Not explained yet:** on 2026-12-30, in Apple's simulator on a busy Mac, a second start from the home screen didn't get to the game. As far as its log goes, it was still waiting for its files and hadn't come to the storage. About 17 seconds after its first line the browser loaded the page anew by itself, and the game was there 1.5 seconds later, with the pet. Whether that was the machine is open. The test now logs each step of a start and does this one three times.

Two runs later that evening had nothing wrong in those starts. But in both the very first one in Safari waited for its files, 22 and 13 seconds, with 450 programs in line for the Mac's 3 cores. The page said so after ten, and got in by itself. So such a Mac can hold up the files alone; that the browser loads the page anew hasn't come again.

## Saves

love.js has the files in memory. The page has them copied into the browser's storage each time the game says that it has written something (`[wrote] 7`, its seventh write), and asks the browser not to throw them away. Nothing is copied while a page closes: a deed is there even if the player leaves at the moment it is saved.

- **Once the browser has them,** the page leaves the number in the file `/kept`. So the game knows what is safe, and only that may go to a [cloud](game.md#saving).
- **If the browser refuses,** a message stays until a later try succeeds, every 5 seconds or with the next deed.
- **The newest tab has the home.** An older one rests: it says so, hears no keys and copies nothing, not even while it closes. It knows by a mark in `localStorage`. A tab that can't write its mark tells the others through a `BroadcastChannel`, and takes the mark it found at its start for an old one. If neither reaches the older tab, the storage tells it: a page copies nothing once something lies there that it has neither read nor written itself. What it has read and written it notes at that very moment, because the storage can let it wait while the player goes on.
- **Going back to the page:** browsers keep a page in their memory, asleep, and show it again as it was. The game then goes on, or rests if a newer page has the home. Before a page falls asleep it ends whatever it is doing in the storage, or nobody else could get in.

What love.js did wrong by itself, and what our copy does instead, stands with `KEEPING` in `tools/game.js`.

## Start times

From opening to the first picture, in a hidden Edge 159 shaped like a phone, 2026-12-30. The PC was busy with other work; when that took more than half of its processor, the slow two needed 3.4 and 11.2 s:

| Line and processor | First visit | The other species | Later visits |
|---|---|---|---|
| this PC | 0.5 s | 0.8 s | 0.3 s |
| 9 Mbit/s, 4 times slower | 2.9 s | 3.2 s | 0.6 s |
| 1.6 Mbit/s, 6 times slower | 11.0 s | 11.5 s | 1.0 s |

On the slow line the engine's file alone takes 9.3 of the 11 seconds. Our own part is 3% of the 1.7 MB. Packed with brotli instead of gzip, everything is 1.4 MB, so a web host that does that saves about a fifth of the wait.

## The iPhone

The web page was played in Apple's simulator on 2026-12-30, with Apple's own test tool, which Safari takes for a finger. GitHub's oldest and newest system both did everything right: a name typed on our keys, adopting, caring, turning the phone, and a pet that is still there after Safari was ended without a goodbye.

| | iPhone 16e, iOS 18.5 | iPhone 17, iOS 27.2 |
|---|---|---|
| First start, right after the phone's own | 2.1 and 2.4 s | 5.2 to 6.0 s |
| First visit at 9 Mbit/s | 2.7 s | 2.8 s |
| After Safari was ended | 1.0 and 1.4 s | 0.6 and 0.7 s |
| From the home screen, the first time | 1.4 s | 2.1 and 2.4 s |
| From the home screen, later | 0.7 s | 1.2 and 1.6 s |
| The page on the home screen, in points | 390x797 of 390x844 | 402x812 of 402x874 |

These times are from a quieter hour. With 450 programs in line for its cores, the newest system took 25 and 37 seconds for a first start, and 2 to 3 from the home screen later.

A deed was heard at most 0.3 seconds after the finger left.

**Going back:** Safari keeps the page in its memory. The game goes on, with its sound, or rests if a newer page has the home.

**On the home screen** (Share, Add to Home Screen) the page is an app of its own, without Safari's bars. It starts below the clock and the notch, which get its colour.

- **It has its own saves.** It starts without a pet, even if one lives in Safari; not even a cookie came along. The other way round it's the same. So a guest's pet can only move there with a [home key](accounts.md).
- **Its saves are safer.** Asked to keep them for good it says yes, and Safari says no. Apple also [spares it](https://webkit.org/tracking-prevention/) from deleting them after seven days without a visit.
- **Its icon** is ours: `tools/icon.js` cuts it out of Android's drawing.

**What only Safari showed,** repaired in `web/page.html`: a sleeping page kept the storage locked, and the game didn't start again; on the home screen the picture was squeezed, because the page got its last size late; and turned upright again, that page was scrolled by the height of the clock.

A simulator is no iPhone: [what it can't show](../decisions/0002-engine.md). And its Mac can hang: [what the test does then](iphone-app.md#when-githubs-mac-hangs).
