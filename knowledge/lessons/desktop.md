---
title: Desktop Lessons
summary: What went wrong while making and trying the builds for Windows, Raspberry Pi and Mac, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tools/desktop/
  - tests/desktop/
  - tests/game/windows.ps1
---

# Desktop lessons

**Windows**

- `cmd` doesn't wait for a program without a console, such as `Fuzzbury.exe`: two runs in a row overlapped, and the second one's taps landed in the first one's window. `start "" /b /wait` waits. (2026-12-30)
- In PowerShell `$T` and `$t` are the same variable. (2026-12-30)
- `UpdateResource` refuses names such as "#1" ("The parameter is incorrect"). Pass the number itself as the pointer. (2026-12-30)
- A new file with the word "password" before a quoted text stops the commit, even if it is only a question on the screen. Name the variable differently. (2026-12-30)

**Linux and the Raspberry Pi**

- Try it on the Pi's real system: GitHub's ARM machine can open the official card image and run its desktop on a screen nobody sees (`tests/desktop/pi.sh`, 4 minutes). It showed five faults that reading the code had missed. (2026-12-30)
- A program that an installer starts in its last line dies with the terminal, if that closes at once: `setsid` comes too late. `trap '' HUP` before it helps. (2026-12-30)
- The Pi's file manager starts a desktop link without a question only if it leads to `/usr/share/` or `/usr/local/share/`. (2026-12-30)
- It reads a new file on the desktop at once. Write it elsewhere and move it there, or the icon keeps the file's name. (2026-12-30)
- The Pi's menu doesn't watch `/usr/local/share/applications` if that folder wasn't there when the desktop started. Touching `/usr/share/applications` makes it look again. (2026-12-30)
- A system from a card image has no number in `/etc/machine-id` before its first start, and older programs with a window crash without one. `systemd-machine-id-setup` makes it. (2026-12-30)
- LÖVE 11.3 from Ubuntu 22.04 crashed with our game on ARM within a second ("Segmentation fault", cause unknown), 11.4 and 11.5 run. Ask `apt-cache policy love` for the version before installing. (2026-12-30)
- Ubuntu's small container image leaves out manual pages, and LÖVE's package fails to install without its own: remove `/etc/dpkg/dpkg.cfg.d/excludes` first. (2026-12-30)
- A script that comes in through `curl … | bash` is read from where a program usually listens. A question has to read from `/dev/tty`, and everything stands in functions that the last line calls, so that half a download does nothing. (2026-12-30)

**Mac**

- The results of a Mac run hold the finished app with LÖVE inside (9 MB) next to the pictures. Fetching them all is a download to this PC, which needs the author's yes; reading the run's log isn't. (2026-12-30)
