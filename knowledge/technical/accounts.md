---
title: Accounts
summary: What the account server keeps, how a device joins, the parent's lock, and what helps when every device is lost.
kind: spec
status: draft
updated: 2026-12-30
---

# Accounts

A proposal; nothing here is built. Where it runs is in [0003 Account server](../decisions/0003-account-server.md), how names are filtered and friends find each other in [Names and friends](names-and-friends.md), what the label of a device is in [Device label](device-label.md), what players see of it all in [Friends and families](../design/friends-and-families.md). Sources were read on 2026-12-30.

## What the server keeps

| What | Goes when |
|---|---|
| account: a random number, a scrambled copy of the home key, supporter or not, friends on or off | the account is deleted, or unused for two years |
| the parent's lock: one mark, "a parent decides"; the scrambled PIN; how many wrong tries | with the account; the tries after an hour |
| each device: a scrambled copy of its own key, its kind from a fixed list ("phone", "board"), the day it joined and the day it was last here, whether it knows the home key | it is removed, or away for a year. **The last device stays as long as the account** |
| the save, and the one before it | with the account |
| username, friend code, visit card, friends, open and refused requests | friends are turned off, or with the account |
| codes for joining; how many codes an account has entered | after 10 minutes; after an hour |
| supporter codes, scrambled, and whether each is used, but not by whom | never |

- **Nothing else:** no age, no birthday, no address, no model of a device, no log of who did what. The only limit by internet address is [Cloudflare's own rule](https://developers.cloudflare.com/waf/rate-limiting-rules/) against floods. What Cloudflare itself records is in [0003](../decisions/0003-account-server.md).
- **Friends off means nothing to find.** For a player under 18 the server gets no username, friend code or visit card until a parent has turned friends on.
- **An account reaches the server only when it has a use:** a second device, a home key, a supporter code or friends.
- "Scrambled" means a hash: the server can check a key, but nobody can read it there. A PIN is so short that all of them could be tried, so it is mixed with a secret that isn't in the database.

## Saves

The server doesn't read a save, apart from the pet names in it. A device sends its save with the number of the version it was merged with. If another device was faster, the server hands out that one instead; the game merges the two and tries again. So no device ever writes over what it hasn't seen.

- A device reads its own save back before it sends it, so that a broken one never gets out.
- **After each start a device asks for the newest save before it sends its own.** Only then does it notice that it has forgotten something the server knows, as when its folder came back from a backup. It goes on under a new [label](device-label.md), and nothing is lost. This is built and tried with a stand-in for the server: [For whoever builds accounts](game.md#saving).
- **A save may have 256 KB.** That is room for six pets and over 250 [device labels](device-label.md) (measured).
- **The whole storage may grow only by a set amount a day,** 50 MB at first. Beyond that, longer saves and new accounts wait until midnight UTC. Otherwise one person could fill the free 500 MB in a day.

## A device joins

After the standard for devices without a keyboard, [RFC 8628](https://www.rfc-editor.org/rfc/rfc8628):

1. The **new** device shows a code of 8 letters, like `WDJB-MJHT`. Only 20 letters are used, without vowels, so no words appear. It also holds **a long secret that it never shows, and only that one fetches the key.** Whoever sees the 8 letters can't fetch it with them.
2. On a device that is in the account already, the player types the code, or scans it as a picture.
3. That device asks: "This lets a **small board** open your pets. Do you see this code on it right now?" With a parent's lock it wants the PIN as well.
4. If the new device has pets already, it asks too: "Your pets will move in with **Bo and Momo**. This can't be undone." No means that nothing is joined.
5. The new device gets a key of its own, and every other device says that it has joined.

- A code works once, for 10 minutes, and after 5 wrong tries the player has to wait.
- **The first 7 days:** without the home key, a new device can't remove others, replace the home key, turn friends on or delete the account. A board never can. The home key isn't handed over when a device joins.
- **Removing a device:** the list of all devices is on each of them. If the one that goes knows the home key, that key is replaced. The pets that are on it stay there.
- **The tricks this guards against:** a stranger sends a child a code and says it brings coins; or types in a child's code, to pull the child's pets into another account.

## The parent's lock

- **The strictest answer counts.** Once any device of the account says under 18, the account gets the mark. Another device where somebody answers "adult" doesn't take it away; only the PIN does. When two accounts become one, the mark stays.
- **The server asks for the PIN,** not the game: for turning friends on, deleting the account, and letting a device in. After 5 wrong tries, on whichever device, it waits an hour. Offline the parent's area stays shut.
- Until a PIN is set, friends stay off. **Nothing proves that a parent set it:** see the questions of law in [0003](../decisions/0003-account-server.md).

## Every device is lost

| The player has | What happens |
|---|---|
| the home key (30 letters, or its picture) | everything is back |
| a new phone with the same Google or Apple account | the phone's own backup can bring back the save and the home key; we never see it. [Android](platforms.md#backups) does it by itself, tried in its emulator; [Apple](https://support.apple.com/guide/security/secure-keychain-syncing-sec0a319b35f/web) carries the key if we mark it for that, not tried. |
| the game on Steam | [Steam Cloud](https://partner.steamgames.com/doc/features/cloud) can carry the home key. Not tried. |
| none of these | **the pets are gone.** Nobody can tell the owner from a thief, so nobody can help. |

- **The save and the home key may go into a phone's backup; the device's label, its note of what it has sent and its own key never.** Two devices with one label lose deeds without a word: 130 and 150 coins became 150 instead of 180. A restored game makes a new label, and then it was 180 (both tried with `core/`). How each phone is told: [Platforms](platforms.md#backups).
- **A player who has no home key gets the pets back that way too.** Friends and the supporter switch lie on the server, so they need the home key.
- The game says this plainly, and offers the home key when a pet has been around for a day, not at the first start.
- **It matters most on the web page:** Safari deletes what a page has stored after [seven days of use without a visit](https://webkit.org/tracking-prevention/), unless the page was put on the home screen. There it is an app with [saves of its own](web-page.md#the-iphone): the pet from Safari doesn't come along, so moving there needs the home key too.
- A home key that got out can be replaced; the old one stops working.

## What boards and Roblox can't do

| | Pocket board | Roblox |
|---|---|---|
| Join | shows the code | the other way round: a phone shows the code and the player types it there, if Roblox allows it. [Roblox](roblox.md#one-account) |
| Type names, enter friend codes, parent's area | no, on another device | no |
| Visit friends | yes | not at first |
| Names | as they are | pet names have to pass [Roblox's own filter](https://create.roblox.com/docs/ui/text-filtering) as well, and may come out changed; usernames never show there |
| Its key | anyone who has the board can read it out, so a lost one gets removed | stays with Roblox, for each player; we never get the Roblox name or number |
| Mind | needs the right time before it can connect, and has to say which program it is: Cloudflare's [browser check](https://developers.cloudflare.com/waf/tools/browser-integrity-check/) is on by default and stops those that don't | only Roblox's machines talk to our server, at most [500 times a minute](https://create.roblox.com/docs/cloud-services/http-service) for each running game. So limits go by key, not by address |

## Open questions

- **LÖVE 11.5 can't open a secure connection by itself.** [lua-https](https://github.com/love2d/lua-https) can, but only LÖVE 12 has it built in; for 11.5 it has to be made for each platform. On the web page the browser does it.
- How does a parent who forgot the PIN get back in, without a child getting in the same way?
- When two accounts become one, what comes along from the one that goes? Proposed: the supporter switch yes, friends no.
