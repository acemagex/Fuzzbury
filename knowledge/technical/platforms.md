---
title: Platforms
summary: What each platform needs, costs and forbids, read in its own rules; how the Android app is made.
kind: reference
status: active
updated: 2026-12-30
covers:
  - .github/workflows/android.yml
  - tools/android/
---

# Platforms

Read in the platforms' own pages on 2026-12-29, unless it says otherwise. They change often: **read a rule again before building on it.**

## Order of release

1. Web page, Windows and Mac download, Raspberry Pi: no store decides there.
2. [Pocket boards](pocket-boards.md): installed from our own web page, once the main game stands
3. Android
4. iPhone and iPad
5. Steam
6. Roblox

## What each one takes

| Platform | Costs | Before the first release |
|---|---|---|
| Web page | a domain | nothing |
| [Windows, Raspberry Pi, Mac](desktop.md) | nothing; opening without a warning costs extra on Windows and Mac | nothing |
| Pocket boards | nothing, apart from a board to test on | its own version, sharing the rules and the art |
| Android | $25 once | a new personal account needs a test with 12 people for 14 days |
| [iPhone and iPad](iphone-app.md) | $99 a year | building needs a Mac; an app must be more than a repackaged website |
| Steam | $100 for each game | 21 days between paying and releasing |
| [Roblox](roblox.md) | nothing for players of 16 and over; for everyone 1,000 Robux, which come back | its own version; for everyone also an identity card and a test with 100 players |

## What they say about paying

- **Google Play:** an "ad-free version" is on its list of things that need Google's billing. A tip may go outside only if all of it reaches the creator and it brings nothing digital. [Payments](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en), [its questions and answers](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)
- **Apple:** outside the US an app may not lead to other ways of paying. In the US it may, yet a link to Ko-fi was [rejected in October 2026](https://github.com/kolaCZek/TripperDashPlusPlus/pull/185). Something bought elsewhere may work in the app if the app sells it too (3.1.3(b)). Small developers pay 15%. [Guidelines](https://developer.apple.com/app-store/review/guidelines/), [the 15%](https://developer.apple.com/app-store/small-business-program/)
- **Steam:** purchases in a game go through the Steam Wallet, and games may not live on advertising. Nothing was found about a plain donation link. [Purchases](https://partner.steamgames.com/doc/features/microtransactions), [onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding)
- **Roblox:** a "pass", paid once in Robux, fits our popup; a tip jar doesn't. [Roblox](roblox.md#the-supporter-popup)
- **Patreon** keeps 10%, plus the cost of the payment. [Pricing](https://www.patreon.com/pricing). Ko-fi's page couldn't be read.

## What they say about accounts and children

- **Apple:** an app with accounts must let people delete theirs inside the app. An app in the Kids category may not link out or sell anything, except behind a gate for parents.
- **Age groups from the store:** Texas has required this since June 2026, and other states follow in 2027. Apple and Google each have an interface for it. This comes from articles, not from the laws themselves.
- **Roblox:** no links, nothing that sends players elsewhere, and the game never learns an age. Whether an account may be linked by a code has to be asked. [Roblox](roblox.md#children)

## Android

`gh workflow run android.yml` makes the [game](game.md) into an app for testing and plays it in Android's emulator (`tests/game/android.js`): adopting by touch, turning, leaving, starting again, backups. Everything happens on GitHub's machine; the app and its pictures are in the run's artifact. Each Android takes about 6 of GitHub's free minutes, and `-f api=36` tries only that one.

- **What it takes:** LÖVE's [ready-made app for packing a game into](https://github.com/love2d/love-android/releases/tag/11.5a) (11.5a), [Apktool](https://github.com/iBotPeaches/Apktool) 3.0.3 to open and close it, Java 17, and Android's build tools 36.0.0. Nothing gets compiled. `tools/android/build.js` puts in the game, our icon, our `AndroidManifest.xml`, the rules for backups and a signature.
- **Icon:** drawn in `art/pictures/icon-android.txt`. Each phone cuts its own shape out of it, so the ground goes on around the pet.
- **Size:** 7.7 MB to download. The game itself is 0.07 MB of it.
- **Reach:** LÖVE says Android 4.1 and later, on ARM processors, which nearly every phone has. Tried on Android 11 and 16; the emulators of older ones can't run the very same app. Not tried: a real phone.
- **Permissions:** none. LÖVE's own manifest asks for the network, Bluetooth, vibration and the microphone. The account will need the network, and a buzz needs vibration; Android grants both without asking the player.
- **A new test app doesn't install over an older one,** because each gets a key of its own that is thrown away. Remove the old one first; its save goes with it, and no backup brings it back.

**What the game does for Android**

- **It fills the screen** (`t.window.fullscreen`). Otherwise Android's bars stay, and a black strip beside the camera. `love.window.getSafeArea` says what the camera covers, and nothing to touch lies there. When a phone is turned right over, the camera changes sides without a new window size, so the game asks once a second.
- **Back** reaches it as Escape. With no card open it calls `love.window.minimize()`: the game leaves the screen, falls silent and stays in memory.
- **It stays open** when the phone changes its colours, its letters or to dark mode meanwhile, because our manifest names all of that ([why](../lessons/android.md)).
- **It turns even on a phone whose turning is locked.** LÖVE repaired that [after 11.5a](https://github.com/love2d/love-android/commit/3d1503f9173364d3a1e7baa9a77fa06c66454fbe).
- **It can stay silent until its next start** if it is opened within seconds of being installed: Android's sound service doesn't know it yet, and LÖVE asks only once. Seen once, on GitHub's slow machine.

**What Google Play asks for, and this app can't do yet** (read on 2026-12-30)

| Play wants | This app |
|---|---|
| built for [Android 16](https://developer.android.com/google/play/requirements/target-sdk) (API 36), since August 2026 | built for Android 14 (API 34) |
| libraries laid out for [memory pages of 16 KB](https://developer.android.com/guide/practices/page-sizes) | 4 KB, measured in all of LÖVE's libraries |
| an [app bundle](https://developer.android.com/guide/app-bundle), not an APK | an APK |
| a lasting key of ours | a throwaway one |
| the back button [in a new way](https://developer.android.com/about/versions/16/behavior-changes-16), once the app is built for Android 16 | comes as a key. `android:enableOnBackInvokedCallback="false"` keeps that for a while |

The second can't be added to finished libraries. So for the store the engine has to be compiled from [love-android](https://github.com/love2d/love-android), with newer Android tools than it names. For testing that brings nothing.

**Installing without a store:** from 2027 Android wants to know [who made an app](https://developer.android.com/developer-verification), wherever it comes from; four countries began in September 2026. Up to 50 devices are free and need no identity card, more cost $25 once and need one. Apps put on by cable (`adb`) are exempt.

## iPhone and iPad

The app is built on GitHub's Mac and played in Apple's simulator. How, what was tried, and what still stands between it and the store: [its own page](iphone-app.md).

## Backups

A backup may bring the save and the home key to a new phone, never the device's label ([`hand`](architecture.md)) or its own key: then two devices would count as one ([Accounts](accounts.md#every-device-is-lost)). So these two lie in files of their own, and so does what the device has sent to the cloud (`cloud.txt`), which goes with the label.

- **Android:** the app has [rules](https://developer.android.com/identity/data/autobackup) in `tools/android/res/xml/` that name the files of the save and nothing else, once for the cloud and once for [copying from phone to phone](https://developer.android.com/about/versions/12/behavior-changes-12), where a part that is left out means everything. Android 11 and older have a file of their own. **A new file of the save has to be named there,** and so does the home key once there is one.
  - Tried in the emulator on 2026-12-30 with Android's own backup commands, on Android 11 (cloud) and 16 (cloud, and copying, also with Google's own program for it): the pet was back before the first start, with a new label, and the label's file was never in the package.
  - Not tried: a real Google account, and two real phones.
  - Open: the newest Android 16 can also [copy to an iPhone](https://developer.android.com/identity/data/autobackup), with a part of its own in the rules. The page doesn't say what happens without one.
- **iPhone:** a backup takes whatever isn't [marked as excluded](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup). A file written anew can lose its mark, so the label and `cloud.txt` lie in a marked folder, `device/`; the device's own key belongs there too. The home key goes into the key chain. [Tried](iphone-app.md#what-was-tried) in the simulator, without Apple's own backup, and without copying from one iPhone to another.
- **Steam Cloud** takes the files that [we name](https://partner.steamgames.com/doc/features/cloud).

## Windows, Raspberry Pi and Mac

How the builds are made, and what somebody sees who gets one: [its own page](desktop.md).

- The graphics chip of the Raspberry Pi 0 to 3 family offers OpenGL ES 2.0, not 3.0. [Mesa](https://docs.mesa3d.org/drivers/vc4.html)
- The device Leia runs on is a Zero 2 W with Debian 13 and a 480x320 touch screen.
