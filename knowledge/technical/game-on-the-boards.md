---
title: The Game on the Boards
summary: Whether today's game/ fits a pocket board and runs in its Lua. Memory, storage, what breaks with 32 bits, the work for one picture, and where to draw the line.
kind: reference
status: draft
updated: 2026-12-30
covers:
  - pocket/trial/
---

# The game on the boards

**Yes: the boards can run the very same `game/` and `content/`, screens included.** It fits several times over, two faults in `game/` have to be repaired first, and one picture takes about a fifth of the time that there is for it (calculated).

A trial for [issue 68](https://github.com/acemagex/Fuzzbury/issues/68), on 2026-12-30: today's files, unchanged, in Espressif's Lua on the emulated board. A pet is adopted, cared for, stroked, renamed, left alone for a day, closed and opened, grows old and young again, on the 1.8 and on the round 1.75. **No real board has run it.**

## Memory

In KB. "At rest" is what stays when Lua has tidied up; the rest is rubbish that waits.

| How the files get in | At rest | At its highest |
|---|---|---|
| as text, compiled on the board | 267 | 688 |
| compiled beforehand, read where it lies in the storage | 177 | 466 |
| **the same, and Lua tidies up at 130% instead of 250%** | **177** | **256** |

- **What the 177 are:** the trial itself 17, Lua 13, `core/` 27, `content/` 16, `game/` with the pet and its screens 60, the drawings' tables 44. A species is about 9 of those, a thing 1, a room 2.
- **All of it can lie in the slower memory outside,** where 8,189 KB are free. Then about 313 KB of the fast memory stay free beside the picture, for Wi-Fi and sound. All of it inside works too, but leaves only about 57 KB there (both calculated).
- Lua needs 5 KB of stack; the player has 12.

## Storage

The game compiled is 86 KB, or 112 KB with line numbers in error messages, which are worth it. With it the player would take about 580 KB of 16 MB (calculated: today's 497 without its texts of `core/`).

## What breaks with 32 bits

Lua 5.5 on a PC and on the board tell the same story, line for line. Against Lua 5.1 two things differ, both in `game/`:

1. **Saves get lost.** `saving.lua` writes the time with `%.0f`, which rounds to 7 digits. So the first line's check is wrong for every second copy (since July 2026; from 24 January 2027 on for three in four), and the game opens an older one. In the trial 12 coins were gone. `core/plain.lua` has the right way: `digits`.
2. **The pet's breath goes wrong and stops,** because `actor.lua` adds up its clock for ever. At ten pictures a second it is a quarter too fast after 7 days and stands still before day 28; at 60 a second it stops between day 5 and 7. It has to begin anew after some whole breaths.

**With these two repaired** (4 lines, in copies: `pocket/trial/repairs.js`) the board draws, says and keeps the same as Lua 5.1, and the breath is right after 28 days. One difference was left in the saved times, and it was the trial's own: it divided its clock. So **a platform has to give the time as a whole number**, never as the result of a `/`.

Nothing else broke. No drawing ever falls between two pixels. Beyond what the cage of `core/` allows, `game/` and `content/` need only `math.abs`, `math.ceil`, `math.sqrt`, `setmetatable`, `string.upper` and `table.remove`.

## The work for one picture

The 1.8 with today's layout, painted anew each time.

| | Steps of Lua | Calls to paint | New memory | Steps of the processor | Time, **calculated** |
|---|---|---|---|---|---|
| the home | 5,200 | 80 | 5.6 KB | 1.8 million | 16 to 17 ms |
| with droppings and a line of news | 6,100 | 92 | 7.5 KB | 1.9 million | 17 to 19 ms |
| settings over it | 8,600 | 146 | 11 KB | 2.4 million | 23 to 25 ms |
| the keyboard over it | 14,700 | 274 | 25 KB | 3.4 million | 36 to 41 ms |

- **Ten pictures a second leave 100 ms for each.** Add 2 ms to enlarge it and 0.3 for the pet's life. A picture in which Lua tidies up takes up to a third more. Sending it to the screen (17 to 22 ms) goes on beside that.
- **In the home, Lua is the smaller part:** 0.65 of the 1.8 million steps. The rest is painting pixels in C, each more than 4 times, because everything lies on top of each other.
- With Lua's memory inside, the home takes 13 ms instead of 16 to 17.
- With the storage read over four wires and the largest caches it is 12 to 14 ms. Both are settings, and nobody has tried them on our boards.

**How it is calculated:** the emulator counts the processor's steps, and a plug-in (`work.c`) follows what the chip's caches would hold. The prices come from others' [measurements on this chip](https://github.com/samoylenkodmitry/Cranpose/pull/1797): 1.4 cycles for a step, at 240 MHz. For the memory outside, reports differ from 39 to 84 MB/s, hence "16 to 17"; we only know them from a web search. If a step took twice as long, the home would need 28 ms and the keyboard 61.

## Where to draw the line

**Run the screens in Lua, and draw the line where [One game](one-game.md) draws it:** whole frames, areas, lines of text and a window go down to C, and C paints the pixels. There is no reason to keep a second copy of the screens in C.

What it asks of the design:

- **Compile the files when the program is built,** with the same Lua and 32 bits, and read them where they lie. That saves 90 KB, and more at the highest.
- **Lua's memory outside, tidied up at 130%.** Fast memory only for what paints.
- **Load a species when it is shown,** as the web page does. Thirty at once would take 270 KB: it fits, but Lua has more to look through each time it tidies up.
- **`+` and `<` have no letter of ours yet.** Their buttons, louder and delete, are empty on a board.
- **The layout is the open part, not the speed.** The trial's 1.8 had 16 rows more than the real one, and on the round one the name, the gear and parts of two buttons are cut off.
- **If a board is slower than calculated,** paint the room only when it changes and keep it outside (43 KB, the round one 54).

## What this can't show

The real speed, touch, sound, Wi-Fi beside it, and the real screens. The first thing to measure on a real board is how long one picture of the home takes.

**To run it again,** on the branch of issue 68: `gh workflow run pocket.yml --ref <branch>`, 12 minutes, and 6 more when the emulator has to be built anew.
