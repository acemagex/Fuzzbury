---
title: The Android App
summary: How the engine is compiled and the app made from it, how the game behaves on a phone, and what was tried.
kind: spec
status: active
updated: 2026-12-30
covers:
  - .github/workflows/android.yml
  - tools/android/
  - tests/game/android.js
---

# The Android app

```
gh workflow run android.yml                       makes the app and plays it on Android 16
gh workflow run android.yml -f api='36, 30'       on Android 16 and 11; 36-16k is one with memory pages of 16 KB
gh workflow run android.yml -f older=<commit>     also as an update over the app of that commit, named in full
```

Everything happens on GitHub's Linux machines, and nothing is published. What the store still wants: [Platforms](platforms.md#android).

## What comes out

In the run's artifact `android-app`:

| File | What it is |
|---|---|
| `app.aab` | the bundle that Google Play takes, not signed yet |
| `app.apk` | one file for every phone, for testing: 7.3 MB |
| `store/` | what the store would send to one kind of phone out of the bundle: 4.1 MB to download |

- **Reach:** Android 5 and later, on ARM processors, which nearly every phone has.
- **Permissions:** none. The account will need the network, and a buzz needs vibration; Android grants both without asking the player.
- **Icon:** drawn in `art/pictures/icon-android.txt`. Each phone cuts its own shape out of it, so the ground goes on around the pet.
- **Licences:** `assets/licences.txt` inside the app: our list in `tools/desktop/licences.txt` and LÖVE's own.
- **A new test app doesn't install over an older one,** because each gets a key of its own that is thrown away. Remove the old one first; its save goes with it, and no backup brings it back.

## The engine

`tools/android/engine.js` compiles LÖVE 11.5 from [love-android](https://github.com/love2d/love-android/tree/11.x) at `07088eee88`: 11.5a and LÖVE's repair for phones whose turning is locked. It takes 6 to 8 minutes. The result is kept until that file changes, so whatever changes the engine is decided in there. GitHub drops it after a week in which nobody asked for it, and a branch only sees its own and `main`'s; then it is compiled again.

- **Compilers:** Android's NDK 29. They lay libraries out for memory pages of 16 KB, and build for Android 5 at the oldest.
- **Two old lines stopped them.** SDL called a function that Android has withdrawn; we call its successor, as SDL 2.32 does. libmodplug uses a word that C++ has dropped; that counts as a warning again.
- **LuaJIT** comes ready compiled with love-android. All else is compiled.
- **Memory pages:** every library of 64 bits is laid out for 16 KB, and `engine.js` stops if one isn't. The C++ library for 32 bits comes finished with 4 KB; Android has larger pages only with 64 bits.
- **Without Gradle,** which LÖVE itself uses: it would fetch hundreds of parts, and each would have to be pinned. For the libraries it only calls `ndk-build`, and so do we.

`tools/android/build.js` makes the app in seconds: our `AndroidManifest.xml`, the [rules for backups](platforms.md#backups), the game, and the Java part of SDL, of LÖVE and of ours (`java/`). Google's [bundletool](https://github.com/google/bundletool) 1.18.3 makes the bundle and cuts the other files out of it, as the store does.

## How it behaves

- **It fills the screen** (`t.window.fullscreen`). Otherwise Android's bars stay, and a black strip beside the camera. `love.window.getSafeArea` says what the camera covers, and nothing to touch lies there. When a phone is turned right over, the camera changes sides without a new window size, so the game asks once a second.
- **Back** closes a card. With no card open it calls `love.window.minimize()`: the game leaves the screen, falls silent and stays in memory. An app built for Android 16 doesn't get the button as a key any more, so `java/fuzzbury/Game.java` listens in the [new way](https://developer.android.com/about/versions/16/behavior-changes-16) and hands it to LÖVE as Escape.
- **It turns with the phone,** unless the phone's turning is locked.
- **It stays open** when the phone changes its colours, its letters or to dark mode meanwhile, because our manifest names all of that ([why](../lessons/android.md)).
- **It can stay silent until its next start** if it is opened within seconds of being installed: Android's sound service doesn't know it yet, and LÖVE asks only once. Seen once, on GitHub's slow machine.

## What was tried

`tests/game/android.js` plays it in Android's emulator, which translates the ARM code: adopting by touch, turning, leaving, starting again, backups, an update.

All of it passed on 2026-12-30, with the app that a phone gets:

| | Android 11 | Android 16 | Android 16 with pages of 16 KB |
|---|---|---|---|
| which files | `app.apk` | `app.apk` | `store/` |
| adopting, sounds, the radio, back, starting again | yes | yes | yes |
| turning, and standing still when that is locked | yes | yes | yes |
| backups, without `hand.txt` and `cloud.txt` | cloud | cloud and copying, also Google's own | cloud and copying, also Google's own |
| an update over the test app from before: same pet, same device | yes | yes | the older one can't start there |

**Minutes on GitHub:** 1 to make the app, 8 or 9 when the engine has to be compiled, and 7 to 10 for each Android.

**Not tried:** a real phone, Android 5 to 10, a processor of 32 bits, a tablet or folding phone, and Google's store itself.
