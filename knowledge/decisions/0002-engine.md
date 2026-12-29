---
title: 0002 Engine
summary: LÖVE is the candidate; a small test on every kind of device decides.
kind: decision
status: draft
updated: 2026-12-29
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

| Where | Passes when |
|---|---|
| Windows | it runs |
| Web page, on a phone too | it starts within about 10 seconds, plays sound after a tap, and keeps its save |
| Android | it installs and runs |
| Raspberry Pi Zero 2 W with a 480x320 screen | at least 20 pictures a second, without a desktop |

**Whatever wins,** it can't run on the [pocket boards](../technical/pocket-boards.md). They get a small player of their own, which shares the rules in `core/`.

**If the Pi fails,** that small player is its way out too. **If the web page fails,** the choice is open again, since playing in the browser is a must.
