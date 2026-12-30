---
title: 0002 Engine
summary: LÖVE is the candidate; a small test on every kind of device decides.
kind: decision
status: draft
updated: 2026-12-30
covers:
  - tests/engine/
  - .github/workflows/iphone.yml
---

# 0002 Engine

**Candidate.** [LÖVE](https://github.com/love2d/love), a free 2D engine whose games are written in Lua. Balatro was made with it.

**Why it leads**

- It runs on Windows, Mac, Linux, Android and iPhone. A separate project, [love.js](https://github.com/Davidobot/love.js), puts version 11.5 on a web page.
- Roblox's language is [based on Lua 5.1](https://luau.org/compatibility), so rules written in plain Lua can move there.
- It is small: the Windows version is a 4.5 MB download.

**Why not the others**

- **Godot 4** needs [OpenGL ES 3.0](https://docs.godotengine.org/en/stable/about/system_requirements.html); the small Raspberry Pis have 2.0.
- **Leia's own Python code** runs everywhere the test needs, but making store apps of it for phones is a project of its own.

**What the test has to show:** one pet in one room, with sound and touch, at a steady speed.

| Where | Passes when | Result |
|---|---|---|
| Windows | it runs | **passed**, 2026-12-29 |
| Web page, on a phone too | it starts within about 10 seconds, plays sound after a tap, and keeps its save | **passed in Edge shaped like a phone**, 2026-12-29, **and in the iPhone's Safari in Apple's simulator**, 2026-12-30; no real phone yet |
| Android | it installs and runs | **passed in Android's emulator**, 11 and 16, 2026-12-30; no real phone yet |
| Raspberry Pi Zero 2 W with a 480x320 screen | at least 20 pictures a second, without a desktop | open |

**Whatever wins,** it can't run on the [pocket boards](../technical/pocket-boards.md). They get a small player of their own, which shares the rules in `core/`.

**If the Pi fails,** that small player is its way out too. **If the web page fails,** the choice is open again, since playing in the browser is a must.

## What the test showed

The program is `tests/engine/`, the same for every device. The runs for Windows and Edge were on 2026-12-29, on the author's PC (Ryzen 7 9700X, RTX 3060). Edge ran again on 2026-12-30, with the repairs that the iPhone needed: everything passed, and the start took as long as before.

**How busy the PC was:** in the first round nobody noted it. In the second, beside other projects' work, the processor was at 31 to 46 % on average and 82 % at most. Every start time came out the same within 0.1 seconds. The screen sizes and the build with threads had only the first round.

**Windows, LÖVE 11.5.** Ready in 0.4 seconds, 60 pictures a second. The count of pats was still there after a restart. The chirp was found in a recording of LÖVE's sound, and it also ran on the real sound device with the volume at zero. One picture came late in the first round (78 ms, cause unknown), none in the second. The window was on a hidden desktop, so nobody has seen or heard it on a real screen yet.

**Web page, love.js at `c4f04e1850`, the build without threads,** in a hidden and muted Edge 159 at 390x844:

| Connection and processor | Ready after | Second visit |
|---|---|---|
| the PC's own | 0.4 s | not measured |
| 9 Mbit/s, 4 times slower | 2.8 s | 0.3 s |
| 1.6 Mbit/s, 6 times slower | 10.5 s, of which 9.5 s are the download | 0.5 s |

- **Size:** 4.9 MB, of which the engine is nearly all. Packed for the way it is 1.7 MB with gzip, 1.3 MB with brotli. The web host has to pack `.wasm` files, or the start takes about three times as long. The game's own pictures and music come on top.
- **Speed:** 60 pictures a second, slowed down too; at most 3 of 480 came late, and the slowest took 65 ms. But the graphics were the PC's own.
- **Sound:** starts with the first tap, 0.2 seconds after it; later taps in 0.05 to 0.1.
- **Save:** survives a reload, and a browser that is killed a second after the tap.
- **Screens:** fills upright, wide, 480x320 and 1920x1080, turns while it runs, and uses every pixel of a sharp screen. A tap counts once.
- **Errors in the console:** none. Three warnings say that sound has to wait for the first tap, which is expected.

**The iPhone's Safari, in Apple's simulator** on GitHub's Mac, 2026-12-30: the same page, touched by Apple's own test tool, which Safari takes for a finger. These are the oldest and the newest system that GitHub offers.

| | iPhone 16e, iOS 18.5 | iPhone 17, iOS 27.2 |
|---|---|---|
| Very first visit, right after the phone's start | 1.9 to 3.1 s | 6.1 s twice, 27 s once |
| First visit at 9 Mbit/s | 2.1 to 2.3 s | 2.4 to 2.5 s |
| After a reload | 0.4 to 0.5 s | 0.5 to 0.6 s |
| After Safari was ended | 0.6 to 0.9 s | 0.7 to 1.2 s |
| Pictures a second | 58 to 60 | 58 to 60 |
| Page upright, in points | 390x663 | 402x714 |
| Page turned | 844x340 | 874x338 |
| To keep clear when turned: each side, bottom | 47, 21 | 62, 20 |

- **Sound:** starts with the first tap, at most 0.07 seconds after the finger leaves, or 0.14 in a freshly started Safari. Later taps are heard while the finger is still down. Without a real tap it stays blocked: neither a sound that asks by itself nor a tap made up by a script was let through. It goes on after a visit to the home screen.
- **Save:** still there after a reload, and after all of Safari's programs were killed a second after a tap, in every run.
- **Looks:** the room fills the page both ways round and runs on behind the notch, which hid nothing of ours. Upright there is nothing to keep clear, because Safari's own bars are there. Stroking and tapping twice neither move nor zoom the page.
- **Console:** nothing but what the game prints. An error made on purpose was seen there.
- **Three faults were found, and the page has the repairs:** older letters vanished whenever a new one was needed, the engine was fetched twice after a reload, and the wide page lost a column of points at the edge. How to avoid them is in the [web lessons](../lessons/web.md).

**A simulator is no iPhone.** It is Apple's system and Safari on a Mac's processor and graphics, and that Mac was overloaded, so its times say that the page works, not how fast a phone is. It has no memory limit like a phone's, no heat and no mute switch.

**love.js needs our help in three places,** and `tests/engine/web/` has them all. By itself it keeps a save only while the page closes, and lost it when the browser was killed. Its sound missed the first tap. And its letters vanished in the simulator.

**The build with threads** worked as well and wasn't faster here. It would mix sound beside the game, so that a busy moment can't make music stutter, and allow `love.thread`. It needs two special headers from the web host. Stay with the one without.

**Android, LÖVE 11.5a,** on 2026-12-30 in Google's emulator on GitHub's machine, with Android 11 and 16. The app is the very file a phone gets: the emulator translates its ARM code.

- **It installs and starts,** and Android gives it no permission.
- **A tap** counts once and is saved; the chirp plays.
- **It turns** while it runs, and a tap still finds the pet.
- **It comes back as it was** after the home button and a change to dark mode.
- **The pats are still there** after Android ended it and it was started again.
- **Speed:** nothing learned. The emulator draws without a graphics chip, and we hold it at 20 pictures a second.

How the app is made, and what Google Play still wants: [Platforms](../technical/platforms.md).

**What this can't show**

- A real iPhone ([issue 21](https://github.com/acemagex/Fuzzbury/issues/21)): its speed and heat, whether it ends the page when memory runs short, the mute switch, and whether the letters vanish there too without our help.
- Saves that last. Safari [deletes what a page has stored](https://webkit.org/tracking-prevention/) after seven days of using Safari without touching that page, and in the simulator it said no when asked to keep it for good. Pages on the Home Screen are spared. So a guest's home needs an account, or the Home Screen, to be safe on an iPhone.
- A real Android phone: its graphics, its heat, its real speed, its sound in the ear. Edge slows down only a part of the work, and the emulator is no phone either.
- Long or looping music, which love.js's readme calls "dodgy" in the build without threads. Only a short chirp was tried.
- love.js was last changed in May 2024. If a browser breaks it, repairing it is up to us.

**To run it again:** `tests/engine/windows/measure.ps1` for Windows; `tests/engine/web/build.js`, then `measure.js` beside it, for the web. Both are silent and show no window. On Android the real game has taken this test's place ([Platforms](../technical/platforms.md#android)). For the iPhone: `gh workflow run iphone.yml -f phones=both`; the run's files hold the results and the pictures for five days. It costs about 90 of GitHub's free minutes.

**An app for the iPhone** wasn't built. From [LÖVE's own pages](https://github.com/love2d/love) it needs a Mac with Xcode (GitHub's would do), LÖVE's source with its ready-made libraries for Apple, and our game packed into the app. Bringing it to players needs [Apple's paid membership](https://developer.apple.com/support/compare-memberships/); without one, an app runs only on own devices, for seven days at a time.
