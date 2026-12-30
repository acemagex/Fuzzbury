---
title: Pocket Boards
summary: The game on small Waveshare touch boards (ESP32-S3). Which models, how the player is built and tried, where homes are kept, how much room and time there is.
kind: spec
status: draft
updated: 2026-12-30
covers:
  - pocket/
  - .github/workflows/pocket.yml
---

# Pocket boards

Small boards with a touch screen, a speaker and room for a battery. The author wants them supported, easily compatible between the models people use ([Goals](../goals.md)).

**The whole game runs in Espressif's emulator since 2026-12-30:** the same `game/`, `content/` and `core/` as everywhere ([One game](one-game.md)). No real board has run it yet: [how to try one](../guides/try-a-pocket-board.md).

| The 1.8 board | The round 1.75 |
|---|---|
| ![A puppy at home on the 1.8](pocket-boards-1.8.png) | ![The same home on the round screen](pocket-boards-1.75.png) |

## The models

Compared in Waveshare's own [support packages](https://github.com/waveshareteam/Waveshare-ESP32-components) (Apache 2.0) and documents on 2026-12-29.

| ESP32-S3-Touch-AMOLED- | Screen | Storage | Plan |
|---|---|---|---|
| **1.8** | 368x448 | 16 MB | first |
| 1.75 | 466x466, round | 16 MB | together with it |
| 1.75C | 466x466, round | 32 MB | together with it |
| 2.06 | 410x502 | 32 MB | together with it |
| 2.16 | 480x480 | 16 MB | together with it |
| 1.32 | 466x466 | 8 MB | later: other wiring, little storage |

- **The first five are nearly the same computer:** ESP32-S3 chip, 8 MB of extra memory, the same wires for the picture's data, the small parts and the sound. They differ in a few wires, the touch chip, the screen's first commands and how far its picture is shifted. The [table](../../pocket/main/board.c) has the 1.8 and the 1.75 so far; the others need a row each, and the 2.06 another screen driver.
- **The 1.8 comes in two versions** with different screen and touch chips; V2 replaced V1 on 2026-05-30, and the label on the back says which it is. V2's picture sits 16 columns further right. The player asks which touch chip answers.
- Not planned: the ESP32-C6 boards of the same sizes, which lack the extra memory. Other makers' boards with an ESP32-S3 and 8 MB of it can follow.

## The player

LÖVE can't run here, so `pocket/` is a small player of our own, in C, on Espressif's ESP-IDF 6.1.1 with their [Lua](https://components.espressif.com/components/espressif/lua). **It hands the game what [the list](one-game.md#what-a-platform-provides) asks for, and decides nothing about pets or rooms.**

| File in `pocket/` | What it does |
|---|---|
| `files.js` | puts the game into one file: compiled Lua, [drawings](../../art/README.md#for-the-pocket-boards), sounds. The board reads it where it lies |
| `main/platform.c` | the board's part of the list |
| `main/draw.c`, `sound.c`, `disk.c` | painting, up to 12 sounds at once, and the homes |
| `main/main.c` | starts everything, and tells the game of the finger and the time |
| `main/board.c` | the models. **A new one is a new row,** and nothing else if the screen driver fits |
| `main/screen.c`, `touch.c`, `speaker.c` | the real parts, on Espressif's and Waveshare's drivers |
| `main/emulator.c` | takes the place of those three in the emulator |
| `tests.lua`, `try.js` | the tests |

- **It paints in art pixels,** one byte each, in the chip's fast memory. On the way to the screen each becomes 2x2, 32 rows at a time.
- **Ten pictures a second,** and as many as it can while something moves.
- **What it plays, later:** the pets of the account in their homes, and one or two minigames for a small screen. Decorating and shopping stay on bigger devices.

## The layout

The game's own, in `game/layout.lua`, for every screen that is too small for its usual buttons.

- **The room fills the screen.** The pet's name, its age and mood and the coins stand above, and below are two buttons: care, with a bar for each of the four needs, and the settings. Care opens a card with four large buttons, which closes after a tap.
- **A button is at least 9 mm wide,** as wide as a finger, and half as high. Four of them don't fit side by side on any board.
- **Nothing to touch or to read lies under a round corner.** The 1.8 has them too.
- **Names are only chosen,** since keys of 9 mm don't fit.

A board tells the game its size, how many of its pixels 9 mm are, and the radius of its corners (`resize` in `game/app.lua`):

| | 1.8 | 1.75 | 2.06 | 2.16 | 1.32 |
|---|---|---|---|---|---|
| 9 mm | 115 | 94 | 111 | 111 | 125 |
| radius | 64 | 233 | not known | not known | 233 |

The 9 mm are calculated from the screens' sizes. The radius of the 1.8, 4.9 mm, is measured in the picture with the sizes on [Waveshare's page](https://www.waveshare.com/esp32-s3-touch-amoled-1.8.htm).

**Another way to the needs:** all four buttons on the home, in two rows. That saves a tap, but covers a third of the room.

## Where homes are kept

- **At the very end of the storage,** 256 KB called `saves` in `pocket/partitions.csv`. A program is installed from address 0 on, so an update never reaches them. **This area must never move, shrink or get another name.**
- **Nobody can have an older home:** the player before this one kept nothing when it was switched off.
- **The power may go at any time.** Every text lies there twice, and a new one goes over the older. Espressif's store alone [can lose one](https://github.com/espressif/esp-idf/issues/19212). What can't be read is never written over.
- **Another program can wipe them:** Waveshare's own, or a button that erases the whole board.
- **Life stands still while the board is off,** since nobody sets its clock yet. That comes with the Wi-Fi.

## How it is tried

The workflow `pocket` builds the player and tries it on both emulated boards, on GitHub, whenever a pull request changes `pocket/`, or by hand: `gh workflow run pocket.yml --ref <branch>`. It takes about 8 minutes.

- **[The small test](one-game.md#how-we-know-that-it-holds) of a platform's part** passes, and the tests of `core/`.
- **All 21 sounds** reach the speaker sample for sample as `tools/sounds.js` made them.
- **The day of `tests/game/day.lua`** tells the same lines as on a PC, on both screens.
- **By finger alone:** a pet is adopted and fed, the power goes 24 times while its home is saved, and once at the worst moment (`pocket/halfway.js`), the program is installed again, and the pet is there each time.
- **Its 98 pictures are LÖVE's, pixel by pixel,** in the colours that a board has (5, 6 and 5 bits). By hand: `node tests/game/pictures.js compare build/day-windows <the run's day/> --board`.

## What the emulator showed

Measured on 2026-12-30.

| Storage | KB |
|---|---|
| **the program with everything in it** | 1,866 of 4,096 that are set aside for it |
| of it: sounds | 1,182, of which the tune is about 800 |
| of it: the game, compiled | 122 |
| of it: three species, 16 things, a room, signs, letters | 32 |
| free beside it, of 16 MB | about 12,000 |

| Memory | 1.8 | 1.75 |
|---|---|---|
| fast memory that is free at the start | 371 | 371 |
| the picture and what is on its way to the screen | 64 | 83 |
| **fast memory left with the whole game** | 296 | 276 |
| Lua with the whole game, outside | 172, up to 240 before it tidies up | the same |
| **left of the 8 MB outside** | about 7,900 | about 7,900 |

The drivers of the real parts take a little more. Lua needs 5 KB of stack; the player has 12.

| Work for one picture, **calculated** | 1.8 | 1.75 |
|---|---|---|
| the home | 17 to 18 ms | 18 to 20 ms |
| being fed, or with droppings and news | 17 to 19 ms | 19 to 21 ms |
| settings, or the card with the needs | 9 to 10 ms | 10 to 12 ms |
| choosing a name | 6 to 7 ms | 7 to 8 ms |
| sending it to the screen comes on top | 17 ms | 22 ms |

So about 28 pictures a second are possible on the 1.8 and 24 on the 1.75. One in which Lua tidies up takes up to 40% more.

**How it is calculated:** an emulator counts the processor's steps and what the chip's caches would miss (`pocket/trial/look.sh` in commit `79674c4`). Others measured [1.4 cycles](https://github.com/samoylenkodmitry/Cranpose/pull/1797) for a step; the 39 to 84 MB/s from the memory outside are only from a web search. If a step took twice as long, the home would need 29 ms.

**If a real board is slower:** paint the room only when it changes, read the storage over four wires, or keep Lua's memory inside.

**What it can't show:** the real speed, touch, sound, the battery, the Wi-Fi and the real screens. `screen.c`, `touch.c` and `speaker.c` are built each time but have never run.

## For the player

- **Installing from our web page:** plug it in, choose the model from a picture, press a button. [ESP Web Tools](https://esphome.github.io/esp-web-tools/) does this in Firefox, Chrome, Edge and Chrome on Android, not on an iPhone, and can set up the Wi-Fi too.
- **Joining the account:** the board shows a short code, which the player confirms in the game on another device ([Accounts](accounts.md)).

## Mind

- [What went wrong once](../lessons/pocket-boards.md).
- **Espressif's Lua (5.5.1) always counts with 32 bits:** whole numbers end at 2147483647, and broken ones are exact to about 7 digits ([rule 6](one-game.md#rules-for-everything-new)).
- AMOLED screens keep a trace of a picture that never moves, so the screen has to dim and go dark when nobody plays. Not built yet.
- **Licences:** ESP-IDF, the drivers and Waveshare's wires and commands are Apache 2.0, Lua is MIT, and ESP-IDF brings [a few parts](https://docs.espressif.com/projects/esp-idf/en/v6.1.1/esp32s3/COPYRIGHT.html) under MIT and BSD. All of them want their text to come along with the program, so the install page has to show them.

## Open questions

- **On a real board:** are the picture's place and colours right, on both versions of the 1.8? Does a finger land where it should, is a button too small or cut off? How loud is it, and does it crackle while a home is saved? (Writing the storage stops both cores for a moment.) How long does one picture of the home take? Then come the battery and the Wi-Fi.
- Can one program find out by itself which of the five boards it runs on? The shared wires make it likely.
- Who has which model, and can try it?
