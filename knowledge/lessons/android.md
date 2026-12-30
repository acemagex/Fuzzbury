---
title: Android Lessons
summary: What went wrong with the Android app and its emulator on GitHub, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - .github/workflows/android.yml
  - tools/android/
  - tests/engine/android/
---

# Android lessons

- Set `ANDROID_AVD_HOME` on GitHub's machine: `avdmanager` and `emulator` look for the device in different folders there, and the emulator ends with "Unknown AVD name". (2026-12-30)
- Watch the emulator's process while waiting for it. `adb wait-for-device` waits on for a dead one, and that cost five minutes. (2026-12-30)
- The emulator of Android 16 wants 7.4 GB free, and GitHub's machine has sometimes a little less. Neither `-partition-size` nor the device's `config.ini` made it want less, so the workflow removes the compilers it doesn't need. (2026-12-30)
- Give the emulator a small screen in its `config.ini`, before it starts, and every `adb` command a time limit. Two processor cores that draw 1080x2400 themselves need minutes for a tap. (2026-12-30)
- `sys.boot_completed` doesn't mean that Android has time for an app. After a first start, wait until the processor is partly idle; an app installed too early made Android's watchdog end the whole system. (2026-12-30)
- Android ends and restarts an app when something changes that `configChanges` in the manifest doesn't name. LÖVE's own list lacks dark mode and language; ours has them. (2026-12-30)
