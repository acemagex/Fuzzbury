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
| `game/` without LÖVE | 1,408 | used | **not used** | tested |
| `game/` with LÖVE | 744 | used | 652 lines of C instead | nothing yet |

The six platforms with LÖVE already run the very same program, and Steam will. What is missing for the rest:

- **The boards have a copy of their own** of how a pet moves and in what order a room is drawn (`pocket/main/main.c`). They leave out which movement it is, the droppings, the signs, the sounds and the buttons. A new movement in `content/` doesn't show up there.
- **What speaks with LÖVE still lies in `game/`:** `main`, `conf`, `paint`, `parts`, `sound` and `synth`. It moves to `love2d/`.
- **The list below isn't written in code.** What the screens ask of `paint.lua` is known only from its 15 functions, and most of those are the game's own work, such as a button's look.
- **The layout doesn't fit a board.** It needs 232 of our pixels in height and the 1.8 has 224 at double size. So everything would be drawn at single size there, with buttons 3 mm wide.
- **Species and languages are found by listing a folder,** which neither a board nor Roblox can do.
- **Letters that we haven't drawn** come from LÖVE's own font, which the others don't have.

## What a platform provides

Nothing else. The names may change while it is built; then this list changes with them.

| | |
|---|---|
| Drawing | begin a picture, with its corner and its scale; a frame of the packed art in a coat; a filled area; a line of text; a window that cuts off what is outside. Whole art pixels, colours by their name in the palette |
| Sound | play one by its name, at a pitch; start and stop the music; two volumes |
| Storage | read and write a file by name, and whether it is safe yet |
| Time and chance | seconds since 2026, and whether the clock is set; a random number from 0 up to, but not, 1, in steps that 24 bits can hold |
| Input | press, move, release; keys and typed text where there are any; the player leaves and comes back |
| The screen | its size, the part without notches, and whether it is round |
| What it **can** do | a list of yes and no: typing a name, friends, buying the supporter switch, links, closing the game, and so on |

What isn't on it, and why:

- **How wide a text is.** Our own letters have fixed widths, so the game adds them up itself, and a line breaks at the same word everywhere.
- **Letters that we haven't drawn.** One with an accent is shown without it, any other as a small box. That is only how it looks: a name that somebody typed never changes in the save. A language is offered once all its letters are drawn.
- **Signs,** such as the heart. `tools/art.js` puts them into the pack, as drawings like all others.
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
