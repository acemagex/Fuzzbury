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
| Pocket boards | nothing, apart from a board to test on | its own version, sharing the rules and the art |
| Android | $25 once | a new personal account needs a test with 12 people for 14 days |
| iPhone and iPad | $99 a year | building needs a Mac; an app must be more than a repackaged website |
| Steam | $100 for each game | 21 days between paying and releasing |
| Roblox | not looked up | its own version, made in its own editor |

## What they say about paying

- **Google Play:** an "ad-free version" is on its list of things that need Google's billing. A tip may go outside only if all of it reaches the creator and it brings nothing digital. [Payments](https://support.google.com/googleplay/android-developer/answer/9858738?hl=en), [its questions and answers](https://support.google.com/googleplay/android-developer/answer/10281818?hl=en)
- **Apple:** outside the US an app may not lead to other ways of paying. In the US it may, yet a link to Ko-fi was [rejected in October 2026](https://github.com/kolaCZek/TripperDashPlusPlus/pull/185). Something bought elsewhere may work in the app if the app sells it too (3.1.3(b)). Small developers pay 15%. [Guidelines](https://developer.apple.com/app-store/review/guidelines/), [the 15%](https://developer.apple.com/app-store/small-business-program/)
- **Steam:** purchases in a game go through the Steam Wallet, and games may not live on advertising. Nothing was found about a plain donation link. [Purchases](https://partner.steamgames.com/doc/features/microtransactions), [onboarding](https://partner.steamgames.com/doc/gettingstarted/onboarding)
- **Roblox:** no selling of in-game extras outside Roblox. A tip jar in Robux is fine if givers get nothing for it. Pointing to products elsewhere counts as advertising. [Standards](https://about.roblox.com/community-standards)
- **Patreon** keeps 10%, plus the cost of the payment. [Pricing](https://www.patreon.com/pricing). Ko-fi's page couldn't be read.

## What they say about accounts and children

- **Apple:** an app with accounts must let people delete theirs inside the app. An app in the Kids category may not link out or sell anything, except behind a gate for parents.
- **Age groups from the store:** Texas has required this since June 2026, and other states follow in 2027. Apple and Google each have an interface for it. This comes from articles, not from the laws themselves.
- **Roblox** (read again on 2026-12-30): its servers can talk to ours, and no rule names linking an account by a code. But a game there may not show addresses of web pages, nor send players off Roblox in any other way. So "open Fuzzbury on your phone and type this code" may be too much: **ask Roblox before building it.** Its terms of use refuse to be read by a program. [Standards](https://about.roblox.com/community-standards), "Directing Users Off-Platform"

## Android

`gh workflow run android.yml -f folder=tests/engine` makes an app for testing out of a folder that holds a whole LÖVE program, and tries it in Android's emulator if the folder brings an `android/try.js`. Everything happens on GitHub's machine; the app is in the run's artifact.

- **What it takes:** LÖVE's [ready-made app for packing a game into](https://github.com/love2d/love-android/releases/tag/11.5a) (11.5a), [Apktool](https://github.com/iBotPeaches/Apktool) 3.0.3 to open and close it, Java 17, and Android's build tools 36.0.0. Nothing gets compiled. `tools/android/build.js` puts in the program, our `AndroidManifest.xml` and a signature.
- **Size:** 7.7 MB to download, nearly all of it the engine. The game's own files come on top.
- **Reach:** LÖVE says Android 4.1 and later, on ARM processors, which nearly every phone has. Tried on Android 11 and 16.
- **Permissions:** none. LÖVE's own manifest asks for the network, Bluetooth, vibration and the microphone. The account will need the network, and a buzz needs vibration; Android grants both without asking the player.
- **A new test app doesn't install over an older one,** because each gets a key of its own that is thrown away. Remove the old one first; its save goes with it.

**What the game has to know** (what `fullscreen` and a locked turning do is read in LÖVE's code, not tried)

- Without `t.window.fullscreen = true`, Android keeps its bars on the screen, and a black strip beside the camera. With it, `love.window.getSafeArea` says what the camera covers.
- It turns even on a phone whose turning is locked. LÖVE repaired that [after 11.5a](https://github.com/love2d/love-android/commit/3d1503f9173364d3a1e7baa9a77fa06c66454fbe).
- An app opened within seconds of being installed can stay silent until its next start, because Android's sound service didn't know it yet and LÖVE asks only once. Seen once, on GitHub's slow machine.
- The test app has Android's own backup off, because of the device's label: see [Backups](#backups).

**What Google Play asks for, and this app can't do yet** (read on 2026-12-30)

| Play wants | This app |
|---|---|
| built for [Android 16](https://developer.android.com/google/play/requirements/target-sdk) (API 36), since August 2026 | built for Android 14 (API 34) |
| libraries laid out for [memory pages of 16 KB](https://developer.android.com/guide/practices/page-sizes) | 4 KB, measured in all of LÖVE's libraries |
| an [app bundle](https://developer.android.com/guide/app-bundle), not an APK | an APK |
| a lasting key of ours | a throwaway one |
| our own icon | LÖVE's |

The second can't be added to finished libraries. So for the store the engine has to be compiled from [love-android](https://github.com/love2d/love-android), with newer Android tools than it names. For testing that brings nothing.

**Installing without a store:** from 2027 Android wants to know [who made an app](https://developer.android.com/developer-verification), wherever it comes from; four countries began in September 2026. Up to 50 devices are free and need no identity card, more cost $25 once and need one. Apps put on by cable (`adb`) are exempt.

## Backups

A backup may bring the home key to a new phone, never the device's label ([`hand`](architecture.md)) or its own key: then two devices would count as one ([Accounts](accounts.md#every-device-is-lost)). Read on 2026-12-30, not tried.

- **Android:** `allowBackup="false"`, as in the test app, isn't enough. On phones of some makers it stops the cloud, but not [copying from phone to phone](https://developer.android.com/about/versions/12/behavior-changes-12). The real app needs [rules](https://developer.android.com/identity/data/autobackup) that name the home key's file alone, once for the cloud and once for copying: a part that is left out means everything. Android 11 and older want a second file of rules.
- **iPhone:** a backup takes an app's data, apart from files [marked as excluded](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup). Writing a file anew can take the mark away, so it is set each time. The home key lies in the key chain instead. Not looked up: copying straight from one iPhone to another.
- **Steam Cloud** takes the files that [we name](https://partner.steamgames.com/doc/features/cloud).

## Raspberry Pi

- The graphics chip of the Raspberry Pi 0 to 3 family offers OpenGL ES 2.0, not 3.0. [Mesa](https://docs.mesa3d.org/drivers/vc4.html)
- The device Leia runs on is a Zero 2 W with Debian 13 and a 480x320 touch screen.
