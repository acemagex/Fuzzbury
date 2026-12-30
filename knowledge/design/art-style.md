---
title: Art Style
summary: The placeholder look of Fuzzbury, with its palette, pets, ages, rooms and movement. The final one is still open.
kind: spec
status: draft
updated: 2026-12-30
covers:
  - art/
  - tools/art.js
  - tools/art-pack.js
---

# Art style

**A placeholder.** The author looked at it on 2026-12-30, "not sure I love it", and the game is built with it for now. So code may use these drawings, but nothing may depend on this look: sizes, colours and the number of pictures come from `art/`, never from code. Drawing more species or decor in this style waits for the final one.

`node tools/art.js` makes the pictures in `build/art/`: `overview.png` shows everything, `idle.gif` how it moves. How a drawing is written, and how the game gets it, is in [the drawings' own guide](../../art/README.md).

**In one sentence:** soft pastel pixel art with a clear coloured outline, round shapes and lively dark eyes.

## Pixels

- **Whole pixels, one size.** Never turn, stretch or blur a drawing. A picture is enlarged by whole numbers only.
- **Flat areas with one dark edge.** Light comes from the upper left, so the dark tone runs along the lower right. No gradients, no scattered dots.
- **The outline is the dark tone of the colour it surrounds,** never black. Between two parts of the same pet it is softer.
- **Pets and things have an outline, and the room behind them doesn't.** Walls, floor and rugs use their light tones. So a pet always stands out.

## Palette

52 colours in 13 families, in `art/palette.txt`. Each family has four tones: line, dark, base, light. Nothing is painted with any other colour.

| Family | Mostly for |
|---|---|
| ink | eyes, noses, writing, dark coats |
| cocoa, honey, cream | coats, wood, floors |
| butter, peach, rose | warm accents, skin, cheeks, curtains |
| lilac, sky, mint, leaf | walls, rugs, glass, plants |
| smoke, snow | grey and white coats, frames, china |

- **Shadow and sunlight** are the same colour one tone darker or lighter.
- **A new colour is a last resort.** It is a family of four tones, and it changes what the pocket boards have to store.

## Pets

- **Size:** an adult is 44 to 52 pixels tall, and no pet is wider than 64.
- **They face us,** or nearly, so that the face can be read on the smallest screen.
- **Eyes:** dark, taller than wide, with a white light in the upper left and a small glow below. The light is never mirrored. Cats have their own eye colour in the glow.
- **Resting faces are friendly.** Round lids and a small smile. Flat lids look cross; keep them for a pet that is.
- **Coats** only swap colours. Every species starts with three.
- **Something of its own:** a species is known by its outline alone. A dog has hanging ears, a cat pointed ones, a snail its shell and eye stalks.

**Ages differ in build, not only in size:**

| Age | Build | Face |
|---|---|---|
| baby | the head is about half of it or more; hardly any legs or shell | the biggest eyes, pink cheeks |
| adult | tall and upright, a neck, long legs or a high shell | clear eyes, alert |
| elder | low and wide, everything hangs a little | smaller eyes, white brows and muzzle; a snail has moss and a flower on its shell |

## Movement

- **Breathing** is one row of pixels that drops out and comes back: 2.4 seconds for a baby, 3 for an adult, 4 for an elder.
- **Moments** are small and rare: a blink, an ear, a tail, an eye stalk that dips. Only one at a time, with at least two seconds of rest after it. In the game the rests are longer still, see [Feel](feel.md).
- **Elders doze** with their eyes shut for some seconds.
- Two pets never breathe in step.

## Rooms

- **One drawing for all screens,** 240x320. Every screen cuts its own window out of it: an upright phone 180x320, a wide touch display 240x160, a [pocket board](../technical/pocket-boards.md) 184x224.
- **What matters stays in the middle 160x160.** Around it is only more of the room.
- **The floor is a grid of 16,** and the boards show it. Things are seen from the front and a little from above. What stands on the floor brings its own small shadow, and so does each pet.
- **Three or four colour families carry a room.** The first one is mint, cream and lilac, with rose as the accent.

## Letters

Our own, in `art/font.txt`: lower case, five pixels high without the stems. They are for signs and labels so far; longer texts in the game need capitals and other languages too.

## Open questions

- Is the snail the third species? The page about [pets and homes](pets-and-homes.md) names a frog or a snail.
- Outfits, sleeping, walking and eating aren't drawn yet.
