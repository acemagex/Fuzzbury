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
  - tools/check-content.js
  - tools/sounds.js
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
| `content/` | 183 | used | **not used** | tested |
| `game/` | 1,908 | used | **not used** | tested |
| each platform's own part | | 589, `love2d/` | 652 lines of C, for the pet alone | nothing yet |

The six platforms with LÖVE run the very same program, and Steam will. What is missing for the rest:

- **The boards have a copy of their own** of how a pet moves and in what order a room is drawn (`pocket/main/main.c`). They leave out which movement it is, the droppings, the signs, the sounds and the buttons. A new movement in `content/` doesn't show up there.

## What a platform provides

**The list is `game/platform.lua`,** with a line on each function: getting a file, time, chance and a log, three for the disk, two for sound, six for drawing, and `can`, a yes or no for what isn't possible everywhere. The game reaches nothing else. A part that lacks one of them, or gives a time that isn't whole, is refused at the start.

**A new platform** makes such a table and hands it over: `local app = require("game.app")(platform)`. Then it tells the game what happens, as listed in `game/app.lua` under "What the platform tells the game": the screen's size, and for a small one how large a finger is on it and how round its corners are, that time has passed, fingers, keys, that the player is back. LÖVE's part is `love2d/platform.lua`.

- **A file may come later.** `load` gives nil while it is on its way, and the game goes on without it. With `soon` the game says what the player may want to see next. The web page fetches it then, and a board does nothing: there a species is only loaded when it is shown.
- **Species and languages** stand in `content/list.lua`, which `tools/game.js` makes from the names of the files. No platform has to look into a folder.
- **Where nobody can type** (`can.type`), a name can only be chosen from ours.
- **Sounds are played by name.** How they are made is the platform's business. LÖVE makes all of them at its start from `content/sounds.lua`. For the others `node tools/sounds.js` turns the same lines into files, `build/sounds/coin.wav` and so on: 1.2 MB, of which the tune is 0.8. They never go into git.

What isn't on it, and why:

- **How wide a text is.** All letters are ours and have fixed widths, so the game adds them up itself (`game/letters.lua`), and a line breaks at the same word everywhere.
- **Letters that we haven't drawn.** One with an accent is shown without it, any other, such as `ß` or `æ`, as a small box. That is only how it looks: a name that somebody typed never changes in the save. A language comes in once all its letters are drawn.
- **Signs,** such as the heart. They are drawings like all others, in `art/signs/`.

## Rules for everything new

1. **A rule goes into `core/`, what one sees into `game/`, a fact into `content/`.** A species, a piece of decor, an outfit or a word is data alone.
2. **The game never asks which platform it is on.** It asks whether the platform can do a thing. A button for something that isn't possible is not shown.
3. **A feature that can't be everywhere says so in its own data:** what it needs, such as typing or a screen of a certain size. So one table shows what is missing where, and nobody finds out by accident.
4. **The list above grows only** when all three kinds of platform can do the new thing, or when it comes with a yes or no.
5. **A minigame runs in steps of a fixed length,** apart from the drawing. On a slow board it looks less smooth and plays the same.
6. **Numbers stay small enough for a board:** broken ones are exact to 7 digits there. So let a clock that counts seconds start anew, take a chance with `core.plain.between`, and write a number with `core.plain.digits`: `%.0f` rounds the time there, and `tostring` can make 2 into "2.0".
7. **A new screen works on a small one too** ([the layout of the boards](pocket-boards.md#the-layout)): where `app.view.small` is true, it takes its rows for buttons from `app.view.rows`. The size of the screen decides that, not the platform.

## How we know that it holds

- `game/` and `content/` run in the same cage as `core/` (`tests/core/cage.lua`): whoever reaches for LÖVE, a file or the time gets an error.
- **No line of them names a platform** (`tools/check-platforms.js`), not even one that no test reaches. Comments may.
- **One day, played on every Lua,** for each pull request (`tests/game/day.lua`): adopt, care, play, leave, come back, damaged saves, on six kinds of screen, two of them pocket boards. Every picture, sound and save becomes part of a line for its scene, and one line that differs turns the check red. `node tools/test-luas.js "phone, adopted"` shows all that is in one.
- **The same day in pictures,** by hand before and after a change to how the game draws: `node tests/game/pictures.js` takes 290 on Windows or on the web page, and finds each pixel that differs from an earlier version.
- **Each platform's own part passes one small test** of the list above, `tests/game/platform.lua`: files, time, chance, a disk that changes no byte, every sound, and that each area, drawing and letter lies where it should in its own colours, pixel by pixel. LÖVE's does. Without a window it is part of `node tools/check.js`; with real pictures `pictures.js` runs it first.
- **Content is checked as data,** on every Lua (`tests/game/content.lua`): a species, movement or language that lacks a word, a sound, a sign, a drawing or a letter turns the check red. So does a text that sticks out of its button, bar or card, or lies on another one. The longest words and the widest name are tried on the narrowest screen of each kind, and every picture of the day is looked at the same way. On a small screen nothing to read or to touch may lie under a round corner, and no button may be narrower than a finger.
- **Art stays small enough for a board** (`tools/check-content.js`). The limits stand there and are guesses until a real board has run the game.

## What stays different

- **Roblox** has its own popup, name filter and saves, and shows no friend codes or links ([Roblox](roblox.md)).
- **Boards** have no typing, and only minigames made for a small screen ([Pocket boards](pocket-boards.md)).
- **The account server** is JavaScript. A rule that it shares with the game, such as which names pass, has one list of examples that both are tested with.
- What no test here can show: how fast it is on a real board, and how it feels in the hand.
