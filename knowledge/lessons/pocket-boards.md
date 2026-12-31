---
title: Pocket Board Lessons
summary: What went wrong with the player for the boards, Espressif's libraries and their emulator.
kind: reference
status: active
updated: 2026-12-30
covers:
  - pocket/
  - .github/workflows/pocket.yml
---

# Pocket board lessons

- **Read a setting's help text, and look at the free memory in the log after switching it on.** `CONFIG_LUA_USE_PSRAM` sounds as if Lua's memory lay outside. It moves only pieces of 4 KB and more, so 170 KB of the fast memory were gone, without an error. (2026-12-30)
- **What must outlive an update lies at the end of the storage.** The usual place for settings, `nvs` at 0x9000, is wiped each time: a program in one file fills its gaps with 0xFF. (2026-12-30)
- **A power cut has to be shown to hit the moment.** Twelve cuts right after a deed all came before the save began, and proved nothing. Now they are spread over the time that a save takes, and the test wants some before its end and some after. It also has to be the emulator itself that is killed: `docker kill` comes much too late. (2026-12-30)
- **A few lucky cuts prove little, so look for the worst moment.** Espressif's store (v6.1.1) forgets a text's old and new version when the power goes between two of its writes, in 5 of 1,000 cuts. A run with 48 of them was green, the next one red. Now `pocket/damage.js` puts the storage into that moment, and each text has two places. (2026-12-30)
- **Ask Espressif's store again before believing an error.** For one damaged text it answers "there is none" and erases the bytes, then `ESP_FAIL` and erases the index, then "there is none". We took the second for a broken storage, and nothing was saved until the next start. (2026-12-30)
- **"I can't read it" is not "there is none".** Whoever passes on only an empty answer makes a home that can't be read look like a first start, on every platform. (2026-12-30)
- **A new board isn't empty.** Its maker's program was there before, so a test starts with a storage full of noise. (2026-12-30)
- **Read a library's licence again with every new version.** `esp_codec_dev` allows any use up to 1.x, and from 2.0 on only with Espressif's chips. (2026-12-30)
- **Espressif's image fills GitHub's machine to 95%.** If a newer one doesn't fit, delete something there first. (2026-12-30)
