---
title: The iPhone App
summary: How the app for iPhone and iPad is made on GitHub's Mac, what was tried in Apple's simulator, and what still stands between it and the store.
kind: spec
status: active
updated: 2026-12-30
covers:
  - .github/workflows/iphone-app.yml
  - tools/iphone/
  - tests/game/iphone/app.js
  - tests/game/iphone/app-stand-in.js
  - tests/game/iphone/app-stand-in.lua
---

# The iPhone app

`gh workflow run iphone-app.yml -f phones=both` makes the [game](game.md) into an app for iPhone and iPad and plays it in Apple's simulator. Everything happens on GitHub's machines; the app and its pictures are in the run's artifacts. Without an Apple account, a signature or an upload: for those the author's yes is missing.

## How it is made

A Mac's minute counts as ten of GitHub's free ones, so a Mac does only what no other machine can.

| Step | Where | When |
|---|---|---|
| `tools/iphone/engine.sh` compiles [LÖVE 11.5](https://github.com/love2d/love) with its [libraries for Apple](https://github.com/love2d/love-apple-dependencies), both fetched by the number of a commit | Mac, 41 s | when a line in it changes. GitHub keeps the result until nobody has used it for a week |
| `program.sh` links it with `main.m` and packs the pictures | Mac, seconds | when one of them changes, even in a comment; GitHub keeps the program for 90 days. So put right with the next real change to `main.m`: the disk it speaks of is in `love2d/platform.lua` now |
| `build.js app` puts in the game, `Info.plist`, `PrivacyInfo.xcprivacy` and the licences | Linux | each time |
| `tests/game/iphone/app.js` plays it | Mac | each time |

- **Size:** 6.2 MB unpacked. The game itself is 0.07 MB of it.
- **Reach:** iOS 15 and later, which runs on every device that has iOS 13.
- **Permissions:** none. LÖVE could record sound, and its controller part could look for one over Bluetooth, but only if a game asks for it. Ours doesn't.
- **Licences** of LÖVE and all its libraries lie in the app as `licences.txt`. None of them asks for more than being named.
- **Icon:** `tools/icon.js` cuts it out of Android's drawing.

## What the game does for the iPhone

- **It fills the screen,** and nothing to touch lies under the notch or the bar at the bottom. LÖVE 11.5 gives that area in points there instead of pixels, so `love2d/main.lua` converts it.
- **It doesn't hide the bar at the bottom,** as LÖVE would: then players would have to swipe twice to leave.
- **It falls silent when the player leaves.** LÖVE 11.5 doesn't say so on an iPhone; the game notices that LÖVE has stopped drawing.
- **`hand.txt` and `cloud.txt` lie in a folder of their own,** `device/`. `main.m` makes and marks it before the game starts, and no backup takes it along ([Backups](platforms.md#backups)). If it couldn't, as on a full phone, the game makes the folder when it saves; the mark then comes with the next start.

## What was tried

On 2026-12-30, on GitHub's oldest and newest system: iPhone 16e and iPad (A16) with iOS 18.5, iPhone 17 and iPad (A16) with iOS 27.2. Apple's own test tool touched the glass, which the app takes for a finger. All four did everything right:

- a name typed on our keys, adopting, feeding, playing, washing, a nap, stroking, each with its save and its sound
- turned to both sides, the iPad upside down too, and started while held sideways
- to the home screen while the radio plays, and back by the app's icon: the radio rests meanwhile, and the same program goes on
- ended without a goodbye: the next start finds the pet and every deed
- the folder `device/` has Apple's mark and the saves don't. The app installed anew and only the saves put back, as on a new phone: the pet is there, under a new hand. Apple's own backup wasn't tried

Only in the rehearsal on a PC so far: a first start without the folder `device/` (part `full` of the test).

| | iOS 18.5 | iOS 27.2 |
|---|---|---|
| From the start to the first picture | 1.5 to 2.4 s | 5.1 to 7.1 s |
| Free minutes for iPhone and iPad together | 60 | 130 |

The newest system's times come from its simulator, which is just as slow with the web page.

**Seen in the pictures:** an iPad's round corner takes a few pixels of the settings button, because the system calls that corner free. On iOS 27.2 the bar at the bottom doesn't show, though its place is kept free; why wasn't looked into. The taps' own sound lasts 0.05 s and is mostly over before the game looks whether it plays, so it prints `[no sound] tap`.

A simulator is no iPhone. It can't show speed, heat, the mute switch, a phone call in the middle, or memory running short.

**Before a run on the Mac,** play the same script here: `node tests/game/iphone/app.js stand-in`. It is the real game in a window that nobody sees, told that it is on an iPhone.

## What still stands between this and the store

Read on 2026-12-30.

- **The author's yes** to [Apple's membership](https://developer.apple.com/support/compare-memberships/), $99 a year. Then a lasting name for the app instead of `test.fuzzbury`, and a signature.
- **The program for real iPhones** compiles and links, unsigned (`-f real=true`). Nobody has packed it into an app or started it.
- **A real iPhone,** for all that a simulator can't show.
- **Copying straight from one iPhone to another:** whether marked files stay behind is [unknown](platforms.md#backups).
- **Apple's newest tools.** Uploads [need](https://developer.apple.com/news/upcoming-requirements/) the tools of iOS 26 at least, and we use those (Xcode 26.3). An app built with the tools of iOS 27 [doesn't start](https://developer.apple.com/documentation/technotes/tn3187-migrating-to-the-uikit-scene-based-life-cycle) unless it opens its window in a new way, and SDL 2, which LÖVE 11.5 stands on, can't. SDL 3 [can](https://github.com/libsdl-org/SDL/pull/14366), and LÖVE 12, not released yet, uses it. Once Apple asks for the iOS 27 tools, perhaps in spring as in other years, we need LÖVE 12 or a repair of our own.
- **Apple's check of an upload** may want a text about the microphone and Bluetooth, because the code for them is in there, used or not. Then compile LÖVE without them.
- **Answers for the store:** age rating, privacy, pictures, and what [some states](platforms.md#what-they-say-about-accounts-and-children) ask about age.
- **Real music,** once it is read bit by bit ("stream"): after a phone call LÖVE 11.5 [can hang](https://github.com/love2d/love/issues/2269) there. The repair is in that report. Our sounds are whole in memory and not hit.
- **An iPad with several apps on its screen** wasn't tried.
