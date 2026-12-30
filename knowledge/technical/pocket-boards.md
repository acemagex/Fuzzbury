---
title: Pocket Boards
summary: The game on small Waveshare touch boards (ESP32-S3), which models, what they share, and how the game gets there.
kind: spec
status: draft
updated: 2026-12-30
---

# Pocket boards

Small boards with a touch screen, a speaker and room for a battery. The author wants them supported, and easily compatible between the models people use ([Goals](../goals.md)). How is a proposal; nothing here has been tried yet.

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

- **The first five are nearly the same computer:** ESP32-S3 chip, 8 MB of extra memory, the same wires for the picture and for the small parts. They differ in the screen and a few other wires.
- **All six packages share 19 functions,** which cover starting the screen, touch, brightness, sound and storage. So a board is a small table and its package, not a version of the game.
- **The 1.8 comes in two versions** with different screen and touch chips; V2 replaced V1 on 2026-05-30. Its package asks which touch chip answers. Both have to be tested.
- **The ESP32-C6 boards** of the same sizes lack the extra memory. Not planned.
- Other makers' boards with an ESP32-S3 and 8 MB of extra memory can follow, with a table of their own.

## How the game gets there

LÖVE can't run here. A small player of our own, `pocket/`, written in C, shows what the shared parts say:

| Part | Where it comes from |
|---|---|
| a pet's needs, moods, age, saving | `core/`, the same Lua files; Espressif offers [Lua for these chips](https://components.espressif.com/components/espressif/lua) |
| species, decor | `content/` and `art/`, packed small when it is built |
| drawing, touch, sound, Wi-Fi | `pocket/`, on Waveshare's packages |

**One layout for all.** Drawn at double size, the screens are between 184 and 240 of our pixels wide. A middle square of 160x160 fits on every one, the round ones too. What matters stays inside it; around it is only more of the room.

**What it plays:** looking after the pets of the account in their homes, and one or two minigames made for a small screen. Decorating and shopping stay on the bigger devices.

## For the player

- **Installing from our web page:** plug it in, choose the model from a picture, press a button. [ESP Web Tools](https://esphome.github.io/esp-web-tools/) does this in Firefox, Chrome, Edge and Chrome on Android, not on an iPhone, and can set up the Wi-Fi too. It sees the chip but not the model, so the page has to ask.
- **Joining the account:** the board shows a short code, which the player confirms in the game on another device. Nobody types a name or a home key on a tiny screen.
- **The supporter popup** works as on the Raspberry Pi: no store is involved.

## Mind

- Rules in `core/` stay small and thrifty with memory. A pet takes about 1.1 KB on the PC; not measured on a board yet.
- **Espressif's Lua (5.5.1) always counts with 32 bits:** its [build file](https://github.com/espressif/idf-extra-components/blob/master/lua/CMakeLists.txt) sets `LUA_32BITS=1`, read on 2026-12-29. Whole numbers end at 2147483647, and broken ones are exact to about 7 digits. `core/` keeps to that, and GitHub tests it with this version built the same way, on an ordinary computer.
- AMOLED screens keep a trace of a picture that never moves, so the screen dims and goes dark when nobody plays.
- Espressif's [emulator](https://docs.espressif.com/projects/esp-idf/en/stable/esp32s3/api-guides/tools/qemu.html) can show a picture, so the first test needs no board. Touch, sound and speed need a real one.

## Open questions

- Do the rules and the pictures of one pet fit, at a steady speed? The first test answers that.
- Can one program find out by itself which of the five boards it runs on? The shared wires make it likely.
- Who has which model, and can try it?
