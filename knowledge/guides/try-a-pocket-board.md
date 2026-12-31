---
title: Try a Pocket Board
summary: Steps for whoever puts the game on a real Waveshare board, and what we want to hear from them.
kind: guide
status: draft
updated: 2026-12-30
---

# Try a pocket board

For someone with a **Waveshare ESP32-S3-Touch-AMOLED-1.8** and a computer. Nothing gets installed on the computer, and no account is needed. Nobody has tried these steps on a real board yet.

**The file** is `1.8.bin`, the same for both versions of the board. The delegator fetches it from the newest green run of the [pocket workflow](https://github.com/acemagex/Fuzzbury/actions/workflows/pocket.yml) (it stays there for 14 days), and the author passes it on. For the round 1.75 it is `1.75.bin`.

It replaces what is on the board. Waveshare's own program can be put back in the same way: [their file for each version](https://github.com/waveshareteam/ESP32-S3-Touch-AMOLED-1.8/tree/main/firmware). That may wipe the pet.

## Steps

1. Plug the board into the computer, with a USB-C cable that also carries data.
2. Open <https://espressif.github.io/esptool-js/> in Chrome or Edge. It is made by Espressif, who make the chip.
3. Press **Connect** and pick the board from the list. If it isn't there: unplug it, hold its **BOOT** button, plug it in, let go, and try again.
4. Set **Flash Address** to `0x0`, choose the file, **leave "Erase all" off**, and press **Program**. Wait until it has finished.
5. Unplug the board and plug it in again. If it stays dark, press its **PWR** button.

**A newer file** goes onto the board with the same steps, and the pet stays. Only **Erase Flash** and the checkbox **Erase all** take it away.

## What should happen

A puppy in a room, and four buttons below it: another animal, another coat, a name, and adopting. Once it is adopted, it lives there: **care** opens a card to feed it, play, let it nap and wash it, and a finger can stroke it. It makes sounds, and the radio plays when one taps it. The gear opens the settings.

Unplug it whenever you like: the pet is there again afterwards. While the board is off, no time passes for it.

## What we want to know

1. A photo of the screen, or "it stays dark".
2. Does the label on the back say V1 or V2?
3. Does the picture reach all four edges, or is it shifted? Is anything cut off at the corners? Are the colours like in [this picture](../technical/pocket-boards.md)?
4. Does a tap land where the finger is? Are the buttons large enough?
5. Do you hear anything? Is it too loud, too quiet, or does it crackle, most of all right after feeding or stroking?
6. Does the pet walk smoothly, or does it flicker or tear?
7. Is the pet still there after you have unplugged the board?
8. The text of the board: open the same page again, press **Start** under **Console**, and then the board's **RST** button if it has one. Copy everything, most of all when the screen stays dark.
