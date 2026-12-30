---
title: Windows, Raspberry Pi and Mac
summary: How the builds for computers are made, what somebody sees who gets one, what was tried, and what only a real device can show.
kind: spec
status: active
updated: 2026-12-30
covers:
  - tools/desktop.js
  - tools/desktop/
  - tools/icon.js
  - tests/desktop/
  - .github/workflows/desktop.yml
---

# Windows, Raspberry Pi and Mac

```
node tools/desktop.js                     what this PC can make: Windows and the Raspberry Pi, into build/desktop/
gh workflow run desktop.yml -f what=pi    makes and tries the one for the Raspberry Pi; pi-before and mac as well
```

Nothing is published. Everything is a test version until the author says otherwise.

## What a player gets

| | What it is | Size | To start it |
|---|---|---|---|
| Windows | a zip with the folder `Fuzzbury`, `Fuzzbury.exe` inside | 4.6 MB | unpack, double click |
| Raspberry Pi | one line to paste; `install.sh`, with the game inside | 0.1 MB, and about 5 MB for the engine | it opens by itself |
| Mac | a zip with `Fuzzbury.app` | 9.0 MB | unpack, double click, [and Apple's warning](#mac) |

Our icon is drawn in `art/pictures/icon.txt`; `tools/icon.js` makes every size and file of it. All licences of LÖVE and its libraries are in `licences.txt`, in the folder or inside the app. On a Raspberry Pi the system brings LÖVE, and each library's licence with it (`/usr/share/doc/`).

## Where the pets live

One folder on each system, the same for every version. Removing or replacing the program never touches it.

| System | Folder |
|---|---|
| Windows | `%APPDATA%\fuzzbury` |
| Raspberry Pi, Linux | `~/.local/share/fuzzbury`, or `$XDG_DATA_HOME/fuzzbury` |
| Mac | `~/Library/Application Support/fuzzbury` |

That only holds for these finished programs. The game started from its folder or as a `.love` file keeps its pets elsewhere ([Saving](game.md#saving)).

## Windows

`Fuzzbury.exe` is LÖVE's own program with our game behind it, our icon and our name. Nothing gets installed. It needs its folder, because the engine's libraries lie beside it.

**What a friend sees who downloads it:** "Windows protected your PC". *More info*, then *Run anyway* starts it. That comes with every program nobody has vouched for, and again with [each new version](https://learn.microsoft.com/en-us/windows/apps/package-and-deploy/smartscreen-reputation). Only the Microsoft Store takes it away for good. A signature (from $9.99 a month) shows our name in the warning and lets trust carry over to the next version.

**Tried** on Windows 11, 2026-12-30, hidden and muted, from a folder with a space and an "ö" in its name: ready after 0.4 to 0.9 seconds, adopts, feeds, saves after each deed, and at the second start the pet is there and goes on where it was. Not tried: a PC other than this one, and the download itself with its warning.

## Raspberry Pi

One line, pasted into the terminal (the black symbol at the top of the desktop). The address is a stand-in until there is a [real one](https://github.com/acemagex/Fuzzbury/issues/8); from a USB stick it is `bash install.sh`.

```
curl -fsSL https://fuzzbury.example/pi | bash
```

1. It asks for the computer's password, if that Pi wants one for installing.
2. It fetches LÖVE from the Pi's own software source and puts Fuzzbury into the menu (Games) and on the desktop.
3. It asks whether Fuzzbury should start whenever the computer starts. Enter alone means no.
4. The game opens.

The same line again fetches a newer version, or takes everything away after the word `remove`. The pets stay, and so does LÖVE (`sudo apt remove love`). `fuzzbury autostart off` changes the answer to step 3.

**Why it is built this way**

- The game lies in `/usr/local`, not in the player's folder: at a double click on an icon that leads into the player's own folder, the Pi's file manager asks "This text file seems to be an executable script. What do you want to do with it?"
- `tools/desktop/install.sh` is the line's text, with the game packed into it as letters, so one address is enough. `tools/desktop/fuzzbury.sh` starts the game, and knows `icon`, `autostart` and `remove`.
- A window larger than the screen gets the whole screen (`love2d/main.lua`): on 800x480 and 480x320 everything can be reached.

**Tried** on GitHub's ARM machine, in the very systems people write onto their card (Raspberry Pi OS, 64 bit, of 2026-12-24, and the one before it, Debian 12), with their own desktop on a screen nobody sees. `tests/desktop/newcomer.py` pastes the line, answers, adopts and feeds, pulls the plug, finds the pet after the next start, uses the icon and the menu, plays on small screens, removes everything and comes back. `tests/desktop/older.sh` does it without a desktop and with nobody to answer.

It needs LÖVE 11.4 or 11.5, which both systems have. With 11.3 (Ubuntu 22.04) the game crashed right after its start, cause unknown; there the line says so and installs nothing.

**Only a real Pi can show:** how fast it is on its graphics chip, sound from its sockets, a touch screen, the start after switching on, and how it goes on a Zero 2 W. Also untried: the 32-bit system, other desktops than the Pi's, and the "Lite" system without a desktop, where `fuzzbury` should start it on the Pi's own screen.

## Mac

`Fuzzbury.app` is LÖVE's own app with our game, name and icon inside. It can only be put together on a Mac, because a changed app has to be signed anew there. The workflow does that; a run takes under a minute and counts 10 of the free ones.

**Tried** on GitHub's Mac (macOS 15.8, Apple's own processor), 2026-12-30: it starts, adopts and feeds with real clicks, saves, and the second start finds the pet. The Mac's own check says "rejected" to it, as expected without a signature. Not tried: an older Mac with an Intel processor, though the app holds both kinds, a sharp ("Retina") screen, and the warning itself.

**What a friend sees without Apple's signature:** the Mac refuses to open it, because Apple hasn't checked it. After that first try, *System Settings*, *Privacy & Security*, *Open Anyway*, and from then on it opens like any other ([Apple's page](https://support.apple.com/en-us/102445)). LÖVE's own app has no approval from Apple either.

**What it takes to open without a warning**

- Apple's developer programme, [$99 a year](https://developer.apple.com/support/compare-memberships/); the iPhone version needs it as well. Its certificate shows the name it was bought under.
- A "Developer ID Application" signature with a timestamp and the "hardened runtime", on the app and every library in it. LÖVE's Lua writes its own machine code, so the app has to ask for `allow-jit` and `allow-unsigned-executable-memory`, as [LÖVE's own list](https://github.com/love2d/love/blob/11.5/platform/xcode/love.entitlements) does.
- Apple's check of every version by a program (`notarytool`), whose answer is attached to the app ([Apple's list](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution)).
