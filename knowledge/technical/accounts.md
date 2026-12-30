---
title: Accounts
summary: What the account server keeps, how a device joins, how names are filtered, and how friends find each other without a list.
kind: spec
status: draft
updated: 2026-12-30
---

# Accounts

A proposal; nothing here is built. Where it runs is in [0003 Account server](../decisions/0003-account-server.md), what players see of it in [Friends and families](../design/friends-and-families.md). Sources were read on 2026-12-30.

## What the server keeps

| What | Goes when |
|---|---|
| account: a random number, a scrambled copy of the home key, supporter or not, friends on or off | the account is deleted, or unused for two years |
| each device: a scrambled copy of its own key, its kind from a fixed list ("phone", "board"), its label, the day it was last here | it is removed, or away for a year |
| the save, and the one before it | with the account |
| username, friend code, visit card, friends, open requests | friends are turned off, or with the account |
| codes for joining; how many codes an account has entered | after 10 minutes; after an hour |
| supporter codes, scrambled, and whether each is used, but not by whom | never |

- **Nothing else:** no age, no birthday, no address, no model of a device, no log of who did what. The only limit by internet address is [Cloudflare's own rule](https://developers.cloudflare.com/waf/rate-limiting-rules/) against floods; one is free.
- **Friends off means nothing to find.** For a player under 18 the server gets no username, friend code or visit card until a parent has turned friends on.
- **An account reaches the server only when it has a use:** a second device, a home key, a supporter code or friends.
- "Scrambled" means a hash: the server can check a key, but nobody can read it there.

## Saves

The server doesn't read a save, apart from the pet names in it. A device sends its save with the number of the version it was merged with. If another device was faster, the server hands out that one instead; the game merges the two and tries again. So no device ever writes over what it hasn't seen.

## A device joins

After the standard for devices without a keyboard, [RFC 8628](https://www.rfc-editor.org/rfc/rfc8628):

1. The **new** device shows a code of 8 letters, like `WDJB-MJHT`. Only 20 letters are used, without vowels, so no words appear.
2. On a device that is in the account already, the player types the code, or scans it as a picture.
3. That device asks: "This lets a **small board** open your pets. Do you see this code on it right now?"
4. The new device gets a key of its own. If it had pets already, both households are merged.

- A code works once, for 10 minutes, and after 5 wrong tries the player has to wait.
- **The trick to guard against:** a stranger sends a child a code and says it brings coins. Hence the question in step 3, a parent's PIN where one is set, and a list of all devices, where each can be removed.

## Every device is lost

| The player has | What happens |
|---|---|
| the home key (30 letters, or its picture) | everything is back |
| a new phone with the same Google or Apple account | the phone's own backup can bring the key back; we never see it. [Android](https://developer.android.com/identity/data/autobackup) does it by itself, [Apple](https://support.apple.com/guide/security/secure-keychain-syncing-sec0a319b35f/web) if we mark the key for it. Not tried. |
| the game on Steam | [Steam Cloud](https://partner.steamgames.com/doc/features/cloud) can carry it. Not tried. |
| none of these | **the pets are gone.** Nobody can tell the owner from a thief, so nobody can help. |

- The game says this plainly, and offers the home key when a pet has been around for a day, not at the first start.
- **It matters most on the web page:** Safari deletes what a page has stored after [seven days of use without a visit](https://webkit.org/tracking-prevention/), unless the page was put on the home screen.
- A home key that got out can be replaced; the old one stops working.

## Names

The filter runs in the server program, the only way in. The game has the same one, to answer at once, but the server's counts.

- **Checked:** the username, and every pet name in a save and on a visit card. A refused one is not stored: the game asks for another, and play goes on meanwhile. A name that is in the stored save already isn't checked again there, so a longer list never locks anyone out.
- **Visit cards are checked each time,** with today's list. A name that no longer passes shows as the species.
- **How:** make it small letters, take off accents, turn look-alikes back (`0` to `o`), drop repeats, then compare. Only letters of languages we have a list for are allowed.
- **No outside filter service:** it would send children's words to one more company.

| List | Licence | What it is good for |
|---|---|---|
| [obscenity](https://github.com/jo3-l/obscenity) | MIT | English, sees through look-alikes, still looked after; a program, not only a list |
| [cuss](https://github.com/words/cuss) | MIT | English, Spanish, French, Italian, Portuguese, Arabic; says how surely each is meant badly. Its author advises against filters made of it, so take only the surest words |
| [LDNOOBW](https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words) | CC BY 4.0 | 28 short lists, one for each language. Shutterstock has to be named in the credits |

Proposed: the first for English, the other two for the rest. The lists also hold harmless words, so someone goes through ours before the release. **No list catches a real first name or a street.** One word of 16 letters is what limits that.

## Friends

- **A friend code** is 10 of the same 20 letters. With a million accounts, one guess in ten million hits somebody, and an account may enter 10 codes an hour.
- **The answer is always the same,** "sent, if the code is right", and right codes count towards the 10 as well. So nobody learns whether a code exists.
- **No list, no search, no way to ask for one:** the server program has no such function, and the database can't be reached around it.
- The one who is asked sees the username and says yes or no. The one who asked hears only a yes. At most 20 requests wait; the rest are dropped.
- **Friends never get an account number,** only a number that means this one friendship. Removing a friend ends it on both sides. A new friend code leaves the friends as they are.
- **A visitor gets a visit card, never the save:** names, species, looks, moods, the home. The game sends it, and the server passes on only values it knows. It holds no device label, no time of day and no pet number.

## The device label

The `hand` in a save ([Architecture](architecture.md)) is needed to merge without losing or doubling anything.

**Is it fine for children's privacy?** Probably, as far as the texts say. To be checked before release:

- **US:** a lasting number is personal information if it recognises someone [across different websites or services](https://www.ecfr.gov/current/title-16/chapter-I/subchapter-C/part-312/section-312.2). Ours lives in one game. Even if it counted, it is allowed without a parent's consent to keep a service running, [if nothing else personal is collected](https://www.ecfr.gov/current/title-16/chapter-I/subchapter-C/part-312/section-312.5) and a public notice says so. **The open point is the typed name beside it,** not the label.
- **Europe and the UK:** numbers of devices [can be personal data](https://gdpr-info.eu/recitals/no-30/), so the privacy page has to name it, its purpose and its end. The UK's [children's code](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/) asks for the least that the service needs; only a summary of it could be read.

**Who sees it:** the player's own devices and the server. It is used for merging alone: not for counting players, not for limits, not in a log.

**When it can go:** with the account at once, otherwise when its device has left. It can't simply be cut out, since coins and meals are counted under it. `core/` has to learn to add an old label's counts to another one, on top of the newest cloud save, and to raise a number in the save that says so. It counts once the server has taken it. A copy with a lower number then drops every label that the cloud no longer has, apart from its own: a device knows other labels only from the cloud. Worked out on paper only; it needs an issue of its own.

## What boards and Roblox can't do

| | Pocket board | Roblox |
|---|---|---|
| Join | shows the code | shows the code, if Roblox allows it: [Platforms](platforms.md) |
| Type names, enter friend codes, parent's area | no, on another device | no |
| Visit friends | yes | not at first |
| Names | as they are | have to pass [Roblox's own filter](https://create.roblox.com/docs/ui/text-filtering) as well, and may come out changed |
| Its key | anyone who has the board can read it out, so a lost one gets removed | stays with Roblox, for each player; we never get the Roblox name or number |
| Mind | needs the right time before it can connect | only Roblox's machines talk to our server, at most [500 times a minute](https://create.roblox.com/docs/cloud-services/http-service) for each running game. So limits go by key, not by address |

## Open questions

- **LÖVE 11.5 can't open a secure connection by itself.** [lua-https](https://github.com/love2d/lua-https) can, but only LÖVE 12 has it built in; for 11.5 it has to be made for each platform. On the web page the browser does it.
- How does a second device learn that a parent's PIN is set, and who counts the wrong tries?
