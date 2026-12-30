---
title: Android Lessons
summary: What went wrong with the Android app and its emulator on GitHub, and could again.
kind: reference
status: active
updated: 2026-12-30
covers:
  - .github/workflows/android.yml
  - tools/android/
  - tests/game/android.js
---

# Android lessons

- Set `ANDROID_AVD_HOME` on GitHub's machine: `avdmanager` and `emulator` look for the device in different folders there, and the emulator ends with "Unknown AVD name". (2026-12-30)
- Watch the emulator's process while waiting for it. `adb wait-for-device` waits on for a dead one, and that cost five minutes. (2026-12-30)
- The emulator of Android 16 wants 7.4 GB free, and GitHub's machine has sometimes a little less. Neither `-partition-size` nor the device's `config.ini` made it want less, so the workflow removes the compilers it doesn't need. (2026-12-30)
- GitHub's machine has two processor cores and no graphics chip, so Android's own animations can take all of it, until its watchdog ends the whole system. Small screen and 20 pictures a second in the emulator's `config.ini`, animations off, and the app only once Android answers quickly: `sys.boot_completed` comes too early, and the processor never counts as idle there. (2026-12-30)
- Give every `adb` command a time limit, and name the slow ones: a swamped emulator otherwise just stands there. Let `adb logcat` run into a file; asking for the log took up to 10 seconds each time. (2026-12-30)
- Android opens an app's window anew when something changes that `configChanges` in the manifest doesn't name, and LÖVE's program ends itself over that: SDL 2.28.5 closes the new window instead of the old one. LÖVE's own list lacks dark mode, language, size of letters, and the colours that come from the wallpaper (`assetsPaths`); ours names all there are. It came out because a slow emulator set its colours in the middle of a test, so the test now changes the looks on purpose. (2026-12-30)
- Wait about ten seconds between installing an app and starting it. Android's sound service hears of a new app late, and refuses its sound until then ("uid not found" in the log); LÖVE asks once in every start, so the app stays silent until the next one. Of seven first starts one was hit. (2026-12-30)
- "Could not create save directory /storage/emulated/0/..." in the log is harmless: LÖVE tries its own default folder before it has read our `conf.lua`. It came at one of five starts, and the save, which lies elsewhere, was fine. (2026-12-30)
- To see an app's icon and name in the emulator, open Android's page about it (`am start -a android.settings.APPLICATION_DETAILS_SETTINGS -d package:<id>`). A swipe up on the start screen didn't open the list of apps. (2026-12-30)
- Try a test for the emulator against a stand-in for `adb` first, which answers as Android would and also misbehaves on purpose. That costs seconds instead of 6 minutes a try, and the first real run was green. Everything in an issue's `local/` goes when the issue is merged, and the first stand-in went that way: copy out what the next one needs. (2026-12-30)
- Before every tap, ask Android which window is in front (`dumpsys window displays`, the line `mCurrentFocus=`), instead of waiting a fixed time. Without `displays` it also tells what was in front at the last breakdown. Its own "System UI isn't responding" can lie over the app and take every tap; the setting `hide_error_dialogs` keeps new ones away, but an open one stays until "Wait" is pressed. And after a slow return the app can take ten seconds to be in front again. (2026-12-30)
- An emulator with memory pages of 16 KB needs the image `google_apis_ps16k`. The one called `google_apis_playstore_ps16k` is locked like a phone somebody bought: `adb` says "unauthorized", and waiting for it cost 8 minutes. (2026-12-30)
- An app whose libraries are laid out for 4 KB installs on an Android with pages of 16 KB and then doesn't start: "program alignment (4096) cannot be smaller than system page size (16384)" in the log. The test apps made before the engine was compiled here are like that, so nobody can try an update from them there. (2026-12-30)
- When newer compilers meet old sources, let `ndk-build` go on after an error (`--keep-going`): one run of 7 minutes then named both places that they refused in LÖVE and its libraries. And keep the engine right after compiling it, before anything else can fail: after each of three mistakes in making the app, the next try then took a minute instead of nine. (2026-12-30)
- Don't make an app for Android 16 without trying its back button there: it no longer arrives as a key, so LÖVE alone never hears of it. (read in Android's documentation, 2026-12-30)
