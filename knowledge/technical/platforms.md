---
title: Platforms
summary: What each platform needs, costs and forbids, read in its own rules on 2026-12-29.
kind: reference
status: active
updated: 2026-12-30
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

## Raspberry Pi

- The graphics chip of the Raspberry Pi 0 to 3 family offers OpenGL ES 2.0, not 3.0. [Mesa](https://docs.mesa3d.org/drivers/vc4.html)
- The device Leia runs on is a Zero 2 W with Debian 13 and a 480x320 touch screen.
