---
title: One Game, Every Platform
summary: What every platform shares, the short list a platform has to provide, and the rules that let a new feature or species work everywhere.
kind: spec
status: draft
updated: 2026-12-30
covers:
  - core/
  - content/
  - game/
  - love2d/
  - tools/check-platforms.js
---

# One game, every platform

**The aim:** a new feature, species or minigame is written once and works everywhere ([Goals](../goals.md)). So the game is one program that knows no platform, and each platform is a thin part below it that draws, plays sounds and stores files.

```
content/     species, words, sounds, movements, rooms: tables of data
core/        the rules
game/        screens, minigames, touch, what the pet shows, saving
-----------  the list below: all that the game may ask of a platform
love2d/      web page, Android, iPhone, Windows, Mac, Raspberry Pi, Steam
pocket/      the boards, in C
roblox/      Roblox, in Luau
```

## Where it stands

Measured on 2026-12-30.

| | Lines | LÖVE | Boards | Roblox (Luau) |
|---|---|---|---|---|
| `core/` | 930 | used | used | tested |
| `content/` | 269 | used | **not used** | tested |
| `game/` | 1,657 | used | **not used** | tested |
| each platform's own part | | 638, `love2d/` | 652 lines of C, for the pet alone | nothing yet |

The six platforms with LÖVE run the very same program, and Steam will. What is missing for the rest:

- **The boards have a copy of their own** of how a pet moves and in what order a room is drawn (`pocket/main/main.c`). They leave out which movement it is, the droppings, the signs, the sounds and the buttons. A new movement in `content/` doesn't show up there.
- **The layout doesn't fit a board.** It needs 232 of our pixels in height and the 1.8 has 224 at double size. So everything would be drawn at single size there, with buttons 3 mm wide.
- **Letters that we haven't drawn** come from LÖVE's own font, which the others don't have. The width of a text comes from the platform for the same reason.
- **Signs** are made into pictures by the platform, and **sounds** by LÖVE. For the others both have to be files.

## What a platform provides

**The list is `game/platform.lua`,** with a line on each function: getting a file, time, chance and a log, three for the disk, two for sound, eight for drawing, and `can`, a yes or no for what isn't possible everywhere. The game reaches nothing else. A part that lacks one of them, or gives a time that isn't whole, is refused at the start.

**A new platform** makes such a table and hands it over: `local app = require("game.app")(platform)`. Then it tells the game what happens, as listed in `game/app.lua` under "What the platform tells the game": the screen's size, that time has passed, fingers, keys, that the player is back. LÖVE's part is `love2d/platform.lua`.

- **A file may come later.** `load` gives nil while it is on its way, and the game goes on without it. With `soon` the game says what the player may want to see next. The web page fetches it then, and a board does nothing: there a species is only loaded when it is shown.
- **Species and languages** stand in `content/list.lua`, which `tools/game.js` makes from the names of the files. No platform has to look into a folder.
- **Where nobody can type** (`can.type`), a name can only be chosen from ours.

What isn't on it or leaves it, and why:

- **How wide a text is,** once all letters are ours. They have fixed widths, so the game adds them up itself, and a line breaks at the same word everywhere.
- **Letters that we haven't drawn.** One with an accent is shown without it, any other as a small box. That is only how it looks: a name that somebody typed never changes in the save. A language is offered once all its letters are drawn.
- **Signs,** such as the heart, once `tools/art.js` puts them into the pack, as drawings like all others.
- **How a sound is made.** LÖVE makes all of them at its start from `content/sounds.lua`. For the others the same lines become files when the game is put together: the tune alone would be megabytes as a table on a board.

## Rules for everything new

1. **A rule goes into `core/`, what one sees into `game/`, a fact into `content/`.** A species, a piece of decor, an outfit or a word is data alone.
2. **The game never asks which platform it is on.** It asks whether the platform can do a thing. A button for something that isn't possible is not shown.
3. **A feature that can't be everywhere says so in its own data:** what it needs, such as typing or a screen of a certain size. So one table shows what is missing where, and nobody finds out by accident.
4. **The list above grows only** when all three kinds of platform can do the new thing, or when it comes with a yes or no.
5. **A minigame runs in steps of a fixed length,** apart from the drawing. On a slow board it looks less smooth and plays the same.
6. **Numbers stay small enough for a board:** broken ones are exact to 7 digits there. So let a clock that counts seconds start anew, take a chance with `core.plain.between`, and write a number with `core.plain.digits`: `%.0f` rounds the time there, and `tostring` can make 2 into "2.0".

## How we know that it holds

- `game/` and `content/` run in the same cage as `core/` (`tests/core/cage.lua`): whoever reaches for LÖVE, a file or the time gets an error.
- **No line of them names a platform** (`tools/check-platforms.js`), not even one that no test reaches. Comments may.
- **One day, played on every Lua,** for each pull request (`tests/game/day.lua`): adopt, care, play, leave, come back, damaged saves, on six kinds of screen. Every picture, sound and save becomes part of a line for its scene, and one line that differs turns the check red. `node tools/test-luas.js "phone, adopted"` shows all that is in one.
- **The same day in pictures,** by hand before and after a change to how the game draws: `node tests/game/pictures.js` takes 288 on Windows or on the web page, and finds each pixel that differs from an earlier version.

Still to come:

- **Each platform's own part** passes the same small test of the list above.
- **Content is checked as data:** a species without a word, a sound or a drawing, a text that doesn't fit a small screen, or art that is too much for a board turns the check red.

## What stays different

- **Roblox** has its own popup, name filter and saves, and shows no friend codes or links ([Roblox](roblox.md)).
- **Boards** have no typing, and only minigames made for a small screen ([Pocket boards](pocket-boards.md)).
- **The account server** is JavaScript. A rule that it shares with the game, such as which names pass, has one list of examples that both are tested with.
- What no test here can show: how fast it is on a real board, and how it feels in the hand.
