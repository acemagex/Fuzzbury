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
- GitHub's machine has two processor cores and no graphics chip, so Android's own animations can take all of it, until its watchdog ends the whole system. Small screen and 20 pictures a second in the emulator's `config.ini`, animations off, and the app only once Android answers quickly: `sys.boot_completed` comes too early, and the processor never counts as idle there. (2026-12-30)
- Give every `adb` command a time limit, and name the slow ones: a swamped emulator otherwise just stands there. Let `adb logcat` run into a file; asking for the log took up to 10 seconds each time. (2026-12-30)
- Android ends and restarts an app when something changes that `configChanges` in the manifest doesn't name. LÖVE's own list lacks dark mode and language; ours has them. (2026-12-30)
- Wait about ten seconds between installing an app and starting it. Android's sound service hears of a new app late, and refuses its sound until then ("uid not found" in the log); LÖVE asks once in every start, so the app stays silent until the next one. Of seven first starts one was hit. (2026-12-30)
- Before every tap, ask Android which window is in front (`dumpsys window displays`, the line `mCurrentFocus=`), instead of waiting a fixed time. Without `displays` it also tells what was in front at the last breakdown. Its own "System UI isn't responding" can lie over the app and take every tap; the setting `hide_error_dialogs` keeps new ones away, but an open one stays until "Wait" is pressed. And after a slow return the app can take ten seconds to be in front again. (2026-12-30)
