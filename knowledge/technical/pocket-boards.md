---
title: Pocket Boards
summary: The game on small Waveshare touch boards (ESP32-S3), which models, how the player for them is built, and what the emulator showed.
kind: spec
status: draft
updated: 2026-12-30
covers:
  - pocket/
  - .github/workflows/pocket.yml
---

# Pocket boards

Small boards with a touch screen, a speaker and room for a battery. The author wants them supported, and easily compatible between the models people use ([Goals](../goals.md)).

**A pet lives in Espressif's emulator since 2026-12-30,** with the rules of `core/` and the packed art. It all fits easily. No real board has run it yet: [how to try one](../guides/try-a-pocket-board.md).

| The 1.8 board | The round 1.75 |
|---|---|
| ![A puppy in a mint room, as the 1.8 board gets it](pocket-boards-1.8.png) | ![The same room on the round screen](pocket-boards-1.75.png) |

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

- **The first five are nearly the same computer:** ESP32-S3 chip, 8 MB of extra memory, the same wires for the picture's data and for the small parts. For the screen they differ in the clock wire, the reset wire, the first commands and how far the picture is shifted. The [table](../../pocket/main/board.c) has the 1.8 and the 1.75 so far.
- **All six packages share 19 functions,** which cover starting the screen, touch, brightness, sound and storage. Touch and sound can be built on them.
- **The 1.8 comes in two versions** with different screen and touch chips; V2 replaced V1 on 2026-05-30, and the label on the back says which it is. V2's picture sits 16 columns further right. The player asks which touch chip answers. Both have to be tested.
- **The ESP32-C6 boards** of the same sizes lack the extra memory. Not planned.
- Other makers' boards with an ESP32-S3 and 8 MB of extra memory can follow, with a row of their own.

## The player

LÖVE can't run here, so `pocket/` is a small player of our own, in C, on Espressif's ESP-IDF 6.1.1.

| File in `pocket/main/` | What it does |
|---|---|
| `board.c` | the models, one row for each: size, wires, first commands. **A new model that the same screen driver fits is a new row and nothing else** |
| `rules.c`, `life.lua` | runs the very files of `core/` in Espressif's [Lua](https://components.espressif.com/components/espressif/lua) |
| `art.c` | reads and paints the [packed art](../../art/README.md#the-pack) where it lies in the storage |
| `main.c` | the room, the pet, its movements, ten pictures a second |
| `screen_amoled.c`, `screen_log.c` | where a finished picture goes: the real screen, or the log of the emulator |

- **It paints at half of the screen's size,** one byte for each pixel, in the chip's fast memory. On the way to the screen each pixel becomes 2x2, 16 rows at a time. So no picture at full size is ever held.
- At double size the screens are between 184 and 240 of our pixels wide. The room's middle square of 160x160 fits on every one, the round ones too.
- **What it plays, later:** looking after the pets of the account in their homes, and one or two minigames made for a small screen. Decorating and shopping stay on the bigger devices.

## The layout

The game's own, in `game/layout.lua`, for every screen that is too small for its usual buttons. The player for the boards doesn't use it yet ([One game](one-game.md#where-it-stands)).

- **The room fills the screen.** The pet's name, its age and mood and the coins stand above, and below are two buttons: care, with a bar for each of the four needs, and the settings. Care opens a card with four large buttons, which closes after a tap, so that one sees the pet eat.
- **A button is at least 9 mm wide,** as wide as a finger, and half as high. Four of them don't fit side by side on any board.
- **Nothing to touch or to read lies under a round corner.** The 1.8 has them too.
- **Names are only chosen,** since keys of 9 mm don't fit.

A board tells the game its size, how many of its pixels 9 mm are, and the radius of its corners (`resize` in `game/app.lua`):

| | 1.8 | 1.75 | 2.06 | 2.16 | 1.32 |
|---|---|---|---|---|---|
| 9 mm | 115 | 94 | 111 | 111 | 125 |
| radius | 64 | 233 | not known | not known | 233 |

The 9 mm are calculated from the screens' sizes. The radius of the 1.8, 4.9 mm, is measured in the picture with the sizes on [Waveshare's page](https://www.waveshare.com/esp32-s3-touch-amoled-1.8.htm). The tests take 64 for the two that aren't known.

**Another way to the needs:** the four buttons stay on the home in two rows, as when adopting. That saves a tap and covers a third of the room.

**Building and trying it:** the workflow `pocket` does both on GitHub's machine, in Espressif's own image, whenever a pull request changes `pocket/`, or by hand: `gh workflow run pocket.yml`. It takes about 7 minutes, and keeps the programs, the logs and the pictures for 14 days. Nothing is installed on the PC.

## What the emulator showed

Measured on 2026-12-30 with the 1.8 board; the emulated chip has the same 16 MB and 8 MB.

| Storage | KB |
|---|---|
| **everything together,** as it goes onto the board | 497 |
| of it: Lua | 110 |
| of it: the rules | 29 |
| of it: three species at every age, 16 things, a room, the letters | 31 |
| **left of 16 MB** | 15,887 (so far 4 MB are set aside for the program) |

A species takes about 7 KB at every age and with all its coats, a room with its 16 things 10 KB.

| Memory | KB |
|---|---|
| fast memory that is free at the start | 376 |
| Lua with the rules | 67 |
| one pet | 1.4, or 0.7 once Lua has tidied up |
| the picture and what is on its way to the screen | 63 (the round one: 82) |
| **left of the fast memory** | 250 (the round one: 231) |
| **left of the 8 MB outside** | 8,186, so nearly all |

- **All tests of `core/` pass on Espressif's Lua,** which counts with 32 bits, and it tells the [sixty lives](architecture.md#core) line for line as the game's LuaJIT does.
- **The round 1.75 is the same program** with another row of the table. The other three need a row each, and for the 2.06 Waveshare uses another screen driver as well.

**What it can't show:** how fast a board is, touch, sound, the battery, and the real screens. `screen_amoled.c` is built each time but has never run. By its wires a full picture needs at least 17 ms to reach the 1.8's screen and 22 ms on the 1.75 (calculated); ten pictures a second leave 100 ms for each.

## For the player

- **Installing from our web page:** plug it in, choose the model from a picture, press a button. [ESP Web Tools](https://esphome.github.io/esp-web-tools/) does this in Firefox, Chrome, Edge and Chrome on Android, not on an iPhone, and can set up the Wi-Fi too. It sees the chip but not the model, so the page has to ask.
- **Joining the account:** the board shows a short code, which the player confirms in the game on another device ([Accounts](accounts.md)). Nobody types a name or a home key on a tiny screen.
- **The supporter popup** works as on the Raspberry Pi: no store is involved.

## Mind

- **Espressif's Lua (5.5.1) always counts with 32 bits:** whole numbers end at 2147483647, and broken ones are exact to about 7 digits. How `core/` keeps to that: [Architecture](architecture.md#core).
- AMOLED screens keep a trace of a picture that never moves, so the screen dims and goes dark when nobody plays. Not built yet.
- The program keeps nothing when it is switched off, and has no clock: it starts at the same moment each time.
- **Licences:** ESP-IDF, the screen's driver and Waveshare's wires and commands are Apache 2.0, Lua is MIT, and ESP-IDF brings [a few parts](https://docs.espressif.com/projects/esp-idf/en/v6.1.1/esp32s3/COPYRIGHT.html) under MIT and BSD. All of them want their text to come along with the program, so the install page has to show them.
- Espressif's image fills GitHub's machine to 95%. If a newer one doesn't fit, delete something there first.

## Open questions

- **In the hand:** are the buttons large enough, and is anything cut off at the corners?
- **On a real board:** does the screen show the picture in the right place and colours, on both versions of the 1.8? Is it steady at ten pictures a second? Then come touch, sound, the battery and the Wi-Fi.
- Can one program find out by itself which of the five boards it runs on? The shared wires make it likely, and the table is already chosen while the program runs.
- Who has which model, and can try it?
