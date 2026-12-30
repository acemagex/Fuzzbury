---
title: Architecture
summary: The parts of the game and the one rule between them. A proposal until the engine test is done.
kind: spec
status: draft
updated: 2026-12-29
---

# Architecture

A proposal. The [engine](../decisions/0002-engine.md) isn't settled, and none of these folders exist yet.

## The one rule

**The game's rules know nothing about the screen.** Needs, moods, ages, unlocking, coins, saving and merging live in plain Lua that draws nothing, plays nothing, and is told what time it is. So the same rules can run in the game, in a test without a window, on a [pocket board](pocket-boards.md) and on Roblox.

| Folder | What it holds |
|---|---|
| `core/` | the rules, in the plain Lua that 5.1, 5.5, LuaJIT and Roblox's Luau all understand |
| `content/` | species, decor, outfits and minigames, as tables of data |
| `game/` | screens, drawing, sound, touch and saving to disk, in LÖVE |
| `pocket/` | the small player for pocket boards, in C |
| `art/`, `sound/` | the sources that images and sounds are made from |
| `web/`, `cloud/`, `roblox/` | the web page, the account server, the Roblox version |

## Saves and accounts

- The game always plays offline. The cloud only keeps devices in step.
- A save has a number that goes up by one with each change. Two devices that changed the same pet are merged by rule; neither silently wins. Leia works this way, on a Firebase Realtime Database.
- A newer game opens every older save.

## Open questions

- Where the server part runs: the name filter, friend requests and supporter codes. It has to cost nothing at first.
- How the web version starts fast on a phone. The engine alone takes about 3 seconds on ordinary mobile data ([measured](../decisions/0002-engine.md)), so what the game adds has to arrive bit by bit.
