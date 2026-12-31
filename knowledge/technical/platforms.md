---
title: Platforms
summary: What each platform needs, costs and forbids, read in its own rules, and what still stands before the stores.
kind: reference
status: active
updated: 2026-12-30
covers:
  - tools/android/res/xml/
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
| Pocket boards | nothing, apart from a board to test on | a player of its own below the same game: [it exists](pocket-boards.md), untried on a real board |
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

How the app is made, behaves and was tried: [The Android app](android.md).

**What still stands between it and Google Play** (read on 2026-12-30)

| Play wants | Now |
|---|---|
| [Android 16](https://developer.android.com/google/play/requirements/target-sdk) as the one it is built for, libraries for [memory pages of 16 KB](https://developer.android.com/guide/practices/page-sizes), an [app bundle](https://developer.android.com/guide/app-bundle) | done |
| a [lasting key](https://support.google.com/googleplay/android-developer/answer/9842756) that signs what we upload. Google makes and keeps the one that phones check, and replaces ours if it gets lost | none; each test app has a throwaway one |
| a developer account: [$25, from 18 years on](https://support.google.com/googleplay/android-developer/answer/6112435), an [identity card](https://support.google.com/googleplay/android-developer/answer/10841920), and a [real phone](https://support.google.com/googleplay/android-developer/answer/14316361) with Android 10 or later | none |
| for a new personal account, a [test with 12 people](https://support.google.com/googleplay/android-developer/answer/14151465) for 14 days in a row; then Google takes up to 7 days | none |
| a [name for the app](https://support.google.com/googleplay/android-developer/answer/9859152) that can never change after the first upload | `test.fuzzbury`, a stand-in |
| a number that grows with every upload | the number of the workflow's run |
| a [privacy page](https://support.google.com/googleplay/android-developer/answer/9859455), public and linked inside the app, though it collects nothing | none |
| answers about ads, players' ages, content and data | none given |
| if children are among the players, its [rules for families](https://support.google.com/googleplay/android-developer/answer/9867159). An app that names no children but looks made for them in the store can be turned down | fits so far: no ads, no data, no parts from others that watch players |
| [pictures](https://support.google.com/googleplay/android-developer/answer/9866151): an icon of 512x512, a banner of 1024x500, 2 to 8 of the game on a phone | none; the art is a placeholder |

**What the store shows about a person:** [legal name, country and an email address](https://support.google.com/googleplay/android-developer/answer/13628312), and the full address as soon as the app earns money there, as the [popup](../design/supporter-popup.md) would.

The app hasn't run on a real phone yet. From February 2027 Play takes no update either that can't do pages of 16 KB.

**Installing without a store:** from 2027 Android wants to know [who made an app](https://developer.android.com/developer-verification), wherever it comes from; four countries began in September 2026. Up to 50 devices are free and need no identity card, more cost $25 once and need one. Apps put on by cable (`adb`) are exempt.

## iPhone and iPad

The app is built on GitHub's Mac and played in Apple's simulator. How, what was tried, and what still stands between it and the store: [its own page](iphone-app.md).

## Backups

A backup may bring the save and the home key to a new phone, never the device's label ([`hand`](architecture.md)) or its own key: then two devices would count as one ([Accounts](accounts.md#every-device-is-lost)). So these two lie in files of their own, and so does what the device has sent to the cloud (`cloud.txt`), which goes with the label.

- **Android:** the app has [rules](https://developer.android.com/identity/data/autobackup) in `tools/android/res/xml/` that name the files of the save and nothing else, once for the cloud and once for [copying from phone to phone](https://developer.android.com/about/versions/12/behavior-changes-12), where a part that is left out means everything. Android 11 and older have a file of their own. **A new file of the save has to be named there,** and so does the home key once there is one.
  - Tried in the emulator on 2026-12-30 with Android's own backup commands, on Android 11 (cloud) and 16 (cloud, and copying, also with Google's own program for it): the pet was back before the first start, with a new label, and neither the label's file nor `cloud.txt` was ever in the package.
  - Not tried: a real Google account, and two real phones.
  - Open: the newest Android 16 can also [copy to an iPhone](https://developer.android.com/identity/data/autobackup), with a part of its own in the rules. The page doesn't say what happens without one.
- **iPhone:** a backup takes whatever isn't [marked as excluded](https://developer.apple.com/documentation/foundation/urlresourcevalues/isexcludedfrombackup). A file written anew can lose its mark, so the label and `cloud.txt` lie in a marked folder, `device/`; the device's own key belongs there too. The home key goes into the key chain. [Tried](iphone-app.md#what-was-tried) in the simulator, without Apple's own backup.
  - Open: whether copying straight from one iPhone to another leaves marked files behind. If it doesn't, two phones share one label and lose deeds. **To be settled before [accounts](accounts.md) are built.**
- **Steam Cloud** takes the files that [we name](https://partner.steamgames.com/doc/features/cloud).

## Windows, Raspberry Pi and Mac

How the builds are made, and what somebody sees who gets one: [its own page](desktop.md).

- The graphics chip of the Raspberry Pi 0 to 3 family offers OpenGL ES 2.0, not 3.0. [Mesa](https://docs.mesa3d.org/drivers/vc4.html)
- The device Leia runs on is a Zero 2 W with Debian 13 and a 480x320 touch screen.
