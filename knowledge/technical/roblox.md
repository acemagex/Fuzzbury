---
title: Roblox
summary: A plan for Fuzzbury on Roblox, with what works, what doesn't, the author's choices and the first small thing to build.
kind: spec
status: draft
updated: 2026-12-30
---

# Roblox

A proposal: nothing here is built, and nothing was tried on Roblox itself. Read on 2026-12-30 in Roblox's own pages, whose text also lies [on GitHub](https://github.com/Roblox/creator-docs). **Read a rule again before building on it.**

| Question | Answer |
|---|---|
| Our files into a game without clicking them together | yes, GitHub can do it |
| Our pixel art, with sharp pixels | yes, made from the numbers we have, without uploading a picture |
| Saving, even when two servers hold the same player | yes, our merging fits |
| Children under 16 | yes, after an identity check, a fee and a test with 100 players |
| Paying to turn the popup off | yes, as a "pass"; not as a tip jar |
| "Also on your phone", links, our usernames and friend codes | no |
| One account through a code | **no rule names it: ask Roblox first** |

## Files

- **[Rojo](https://github.com/rojo-rbx/rojo)** (free, MPL 2.0) makes a game file for Roblox out of a folder of code. Roblox [describes it](https://create.roblox.com/docs/projects/rojo/fully-managed), but doesn't look after it.
- **Without an account,** GitHub's Linux machines can make that file for every pull request, and test `core/` in Luau as they do now. That this needs no account is a conclusion, not tried.
- **With an account,** GitHub can also [publish it](https://create.roblox.com/docs/cloud/guides/usage-place-publishing), with a key that only the author can make. The first version goes up by hand.
- **Seeing the game run** takes Roblox Studio on a PC, and Studio takes an account.

## Pictures

**Proposed: out of the numbers in the code.** Our art is a small number for each pixel, and a coat says which colour a number gets. An [`EditableImage`](https://create.roblox.com/docs/reference/engine/classes/EditableImage) is filled the same way while the game runs, up to 1024x1024. Nothing waits for a review, and the setting `Pixelated` keeps the pixels sharp.

- It is off until the author switches on "Allow Mesh / Image APIs" for the game.
- A phone gives it little memory; how much isn't said. Only one picture can change in each frame. So each pet gets one sheet with all its steps, drawn once, and the screen shows a part of it.

**If that fails: uploading.** Roblox [reviews each picture](https://create.roblox.com/docs/projects/assets), mostly within a few hours. One that is up [can't be changed](https://create.roblox.com/docs/cloud/guides/usage-assets), only replaced, and every coat needs its own.

## Saving

| | Roblox [allows](https://create.roblox.com/docs/cloud-services/data-stores/error-codes-and-limits) | We need |
|---|---|---|
| length | 4,194,304 characters for each player | 600 for one pet, 256 KB at most |
| writing | 4 MB a minute for each player; the whole game 300 times a minute, and 20 more for everyone who plays | every 3 minutes, and when leaving |

**Two servers with the same player** happen: the old one is still saving while the new one opens. Roblox's example [locks the save](https://create.roblox.com/docs/cloud-services/data-stores/player-data-purchasing), and the player waits. Ours needn't: each server merges with what is there, in one step (`UpdateAsync`). But each needs a [device label](device-label.md) of its own:

- Beside the save lies a list of labels. A server takes the first free one, and gives it back with its last save. One that never came back, after a crash, counts as free after a day.
- Tried with `core/` on 300 random lives: right every time, with 4 labels at most. One label for all servers lost coins in 250 of them; a new one for each visit piles up, 372 after 400 visits. Only earning was tried, not spending.
- The save lies at Roblox under the player's number there, which our server never gets. When a player asks to be deleted, Roblox can [clear it by itself](https://create.roblox.com/docs/cloud-services/data-stores/right-to-be-forgotten).

## How it looks

**Proposed: the home flat, exactly like our game. The Commons later, as a meadow in 3D where flat pets walk along with the player's figure.**

- **The home:** all our art fits as it is. In 3D, walls and furniture would have to be made again, and [far away the pixels blur](https://create.roblox.com/docs/parts/textures-decals). Nobody else's figure stands in the room: for players under 18, Roblox [advises against](https://create.roblox.com/docs/safety) games that mostly happen in private rooms such as bedrooms.
- **The Commons:** Roblox says that games for one player [find it harder to keep an audience](https://create.roblox.com/docs/production/game-design/design-for-roblox), and that players want their figure to be seen. A meadow gives them that. But strangers meet there, with Roblox's own chat, so it comes second.

## Children

| Who may play | What it takes |
|---|---|
| 16 and over | an account two days old, an age check of its owner by face or identity card, one question. Free. |
| everyone | also: an identity card if the owner is 18 or over; a second step for signing in; [a questionnaire](https://create.roblox.com/docs/production/promotion/content-ratings); 1,000 Robux (a guess: about $10), which come back, or a subscription running for two months; and [100 players](https://create.roblox.com/docs/production/publishing/kids-and-select) within 60 days |

- **Those 100** must be 16 or over and have lately bought something, anywhere on Roblox. This is the hard part.
- **The game never learns how old a player is,** only [what is allowed](https://create.roblox.com/docs/reference/engine/classes/PolicyService) for them. Proposed: don't ask, and treat everyone as a child. No usernames, no friend codes, no friends.
- **Pet names** go through [Roblox's filter](https://create.roblox.com/docs/ui/text-filtering), again each time they are read from the save. Without it Roblox takes the game down.
- **Links:** none inside the game, not even an address as text. The game's page may show a few, to [seven services only](https://create.roblox.com/docs/production/promotion/social-media-links), and only players of 16 and over see them.

## The supporter popup

From the [Community Standards](https://about.roblox.com/community-standards):

- **A [pass](https://create.roblox.com/docs/production/monetization/passes) is the right thing:** paid once in Robux, for something inside the game. Roblox remembers who has it.
- **A tip jar isn't,** because our popup goes away. Givers must know that "they receive nothing in return for their payment" (Soliciting Donations).
- Not allowed: naming Ko-fi or Patreon, selling the switch for Roblox elsewhere, or saying that the money goes to a good cause.
- Our popup shows a child no price and no button, and here we can't tell who is one. Proposed: for everyone it only says that the game is free, and the pass lies in the settings.

## One account

The standards ("Directing Users Off-Platform") forbid links and every other effort to send players elsewhere. Naming a product outside counts as advertising. No rule was found about codes.

| Way | What speaks for or against it |
|---|---|
| Roblox shows a code, the player types it on the phone | the game would have to send them there: probably forbidden |
| **The phone shows a code, the player types it on Roblox** (proposed) | the game only has a field "I have a code", and names nothing outside |
| [Roblox's login](https://create.roblox.com/docs/cloud/auth/oauth2-registration) for other apps | meant for this too, but our server would learn the player's Roblox number, against our own rule, and players must be 13 |

- Then the phone asks: "A Roblox game wants to open your pets. Did you just type this code there?" The rest is as in [Accounts](accounts.md#a-device-joins).
- **Until Roblox has answered,** pets on Roblox live there alone. They can move into the account later.

**To ask Roblox:**

1. Our free pet game also exists outside Roblox. May a player type a code from our app into our Roblox game, so that the same pets appear? The Roblox game would show only a field "I have a code": no address, no name of an app, nothing for sale.
2. Our own server would keep the pets, without the player's Roblox name or number. Is that fine?
3. Our home is a flat picture of a room with a pet's bed, without any player's figure. Is that a "private space"?

## Only the author can do

1. Make the Roblox account and accept Roblox's terms.
2. Install Studio, and publish the first version from it.
3. Do the age check; for players under 16 the identity card, the questionnaire and the 1,000 Robux.
4. Switch on pictures from code, and make GitHub's key.
5. Send Roblox the questions.

## The author's choices

1. **How does it look?** Flat home now and a 3D meadow later (proposed), everything flat, or everything in 3D?
2. **Who may play?** First 16 and over, then everyone (proposed), or 16 and over only, without the identity card?
3. **May it start without the shared account,** until Roblox has answered (proposed)? [Goals](../goals.md) wants one account everywhere.
4. **The popup:** the pass only in the settings (proposed), or a button in the popup for everyone?
5. **When?** The first small thing now, or once the main game stands (proposed)? Roblox comes [last](platforms.md#order-of-release).

## The first small thing

**A dog in its room that breathes, blinks and can be stroked.** Flat, and only on the author's PC.

1. `roblox/` gets a project file for Rojo that names each file of `core/`, and a loader of its own instead of `init.lua`.
2. `node tools/art.js pack` writes the drawings a third time, as numbers in a Luau file.
3. GitHub makes the game file for each pull request that touches `roblox/`, and tests `core/` through the new loader.
4. The author opens it in Studio and presses Play. That takes an account, but no identity check and no money, and nobody else sees it.

It shows whether such pictures are sharp and quick enough. Steps 1 to 3 need nothing from the author.

**A trap:** `random` has to be `math.random`. `Random:NextNumber()` can give exactly 1, which `core/` doesn't allow.
