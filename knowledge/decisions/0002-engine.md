---
title: 0002 Engine
summary: LÖVE is the candidate; a small test on every kind of device decides.
kind: decision
status: draft
updated: 2026-12-30
covers:
  - tests/engine/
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
| Web page, on a phone too | it starts within about 10 seconds, plays sound after a tap, and keeps its save | **passed in Edge shaped like a phone**, 2026-12-29; no real phone yet |
| Android | it installs and runs | **passed in Android's emulator**, 11 and 16, 2026-12-30; no real phone yet |
| Raspberry Pi Zero 2 W with a 480x320 screen | at least 20 pictures a second, without a desktop | open |

**Whatever wins,** it can't run on the [pocket boards](../technical/pocket-boards.md). They get a small player of their own, which shares the rules in `core/`.

**If the Pi fails,** that small player is its way out too. **If the web page fails,** the choice is open again, since playing in the browser is a must.

## What the test showed

The program is `tests/engine/`, the same for every device. All runs were on 2026-12-29, on the author's PC (Ryzen 7 9700X, RTX 3060).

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

**love.js needs our help in two places,** and `tests/engine/web/` has both. By itself it keeps a save only while the page closes, and lost it when the browser was killed. And its sound missed the first tap.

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

- A real iPhone. Safari has rules of its own for sound, memory and storage, and none of this ran in it. It is the biggest open risk.
- A real Android phone: its graphics, its heat, its real speed, its sound in the ear. Edge slows down only a part of the work, and the emulator is no phone either.
- Long or looping music, which love.js's readme calls "dodgy" in the build without threads. Only a short chirp was tried.
- love.js was last changed in May 2024. If a browser breaks it, repairing it is up to us.

**To run it again:** `gh workflow run android.yml` for Android; `tests/engine/windows/measure.ps1` for Windows; `tests/engine/web/build.js`, then `measure.js` beside it, for the web. Those two are silent and show no window.
