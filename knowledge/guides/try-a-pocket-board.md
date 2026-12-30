---
title: Try a Pocket Board
summary: Steps for whoever puts the test program on a real Waveshare board, and what we want to hear from them.
kind: guide
status: draft
updated: 2026-12-30
---

# Try a pocket board

For someone with a **Waveshare ESP32-S3-Touch-AMOLED-1.8** and a computer. Nothing gets installed on the computer, and no account is needed. Nobody has tried these steps on a real board yet.

**The file** is `1.8-amoled.bin`, the same for both versions of the board. The delegator fetches it from the newest green run of the [pocket workflow](https://github.com/acemagex/Fuzzbury/actions/workflows/pocket.yml) (it stays there for 14 days), and the author passes it on. For the round 1.75 it is `1.75-amoled.bin`.

It replaces what is on the board. Waveshare's own program can be put back in the same way: [their file for each version](https://github.com/waveshareteam/ESP32-S3-Touch-AMOLED-1.8/tree/main/firmware).

## Steps

1. Plug the board into the computer, with a USB-C cable that also carries data.
2. Open <https://espressif.github.io/esptool-js/> in Chrome or Edge. It is made by Espressif, who make the chip.
3. Press **Connect** and pick the board from the list. If it isn't there: unplug it, hold its **BOOT** button, plug it in, let go, and try again.
4. Set **Flash Address** to `0x0`, choose the file, and press **Program**. Wait until it has finished.
5. Unplug the board and plug it in again. If it stays dark, press its **PWR** button.

## What should happen

A puppy stands in a room with a mint wall. It breathes, and moves a little now and then. Touching it does nothing, and there is no sound: that comes later.

## What we want to know

1. A photo of the screen, or "it stays dark".
2. Does the label on the back say V1 or V2?
3. Does the picture reach all four edges, or is it shifted? Are the colours like in [this picture](../technical/pocket-boards.md)?
4. Does it move smoothly, or does it flicker or tear?
5. The text of the board: open the same page again, and press **Start** under **Console**. Every ten seconds or so there is a line that begins with `LIFE`. Copy everything, most of all when the screen stays dark.
