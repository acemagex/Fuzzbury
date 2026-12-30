---
title: Architecture
summary: The parts of the game, the one rule between them, and how to use the rules in core/.
kind: spec
status: draft
updated: 2026-12-30
covers:
  - core/
  - tests/core/
  - tools/test-luas.js
  - tools/get-luas.sh
---

# Architecture

The [engine](../decisions/0002-engine.md) is a proposal until the author settles it. Of the folders below, `core/`, `content/`, `game/`, `love2d/`, `art/`, `web/` and a first `pocket/` exist.

## The one rule

**The game's rules know nothing about the screen.** Needs, moods, ages, unlocking, coins, saving and merging live in plain Lua that draws nothing, plays nothing, and is told what time it is. So the same rules can run in the game, in a test without a window, on a [pocket board](pocket-boards.md) and on Roblox. The screens and the content know no platform either: [One game, every platform](one-game.md).

| Folder | What it holds |
|---|---|
| `core/` | the rules, in the plain Lua that 5.1, 5.5, LuaJIT and Roblox's Luau all understand |
| `content/` | species, sounds and every word, later decor, outfits and minigames, as tables of data |
| `game/` | screens, how everything looks, touch and saving, for every platform: [the game program](game.md) |
| `love2d/` | the thin part below it that draws, plays and stores with LÖVE |
| `pocket/` | [the small player](pocket-boards.md#the-player) for pocket boards, in C |
| `art/`, `sound/` | the sources that images and sounds are made from; `art/` is [text](../../art/README.md), which `node tools/art.js pack` turns into what LÖVE and the boards load |
| `web/`, `cloud/`, `roblox/` | the web page, the account server, the Roblox version |

## core/

```lua
local core = require("core")
local h = core.household.new(hand)              -- or: core.save.read(text, hand)
local p = core.household.adopt(h, { species = "dog", coat = "brown", personality = "calm", name = "Bo" }, now, random)
local moment = core.pet.step(p, now, random)    -- as often as you like; an idle moment that starts now, or nil
core.household.care(h, p, "feed")               -- the coins it earned, or nil when the pet declines
core.pet.mood(p); core.pet.age(p); core.pet.level(p, "food"); p.poops
local text = core.save.write(h)
```

| File | What it holds |
|---|---|
| `numbers.lua` | every number, and nothing else has any |
| `pet.lua` | one pet: needs, mood, age, poop, idling |
| `household.lua` | a player's pets and coins; every deed of the player goes through here |
| `save.lua`, `upgrades.lua` | a household as text and back; how an older save becomes a newer one |
| `init.lua` | loads the others. Roblox needs one of its own |

**What `game/` hands in**

- `now`: whole seconds since 1 January 2026 UTC, which is Unix time minus `core.numbers.epoch`.
- `random`: gives 0 up to, but not, 1. It has to start differently on each device, like `love.math.random` and unlike LuaJIT's `math.random`: the labels of pets and devices are made with it.
- `hand`: this device's own label, made once with `core.household.new_hand(random)`. It says which device did something, and nothing about the player. It is kept beside the save, not in it, and no visitor gets to see it. Why it is fine, and why it stays: [Device label](device-label.md).

**Writing in core/:** `tests/core/run.lua` lets it reach only what every platform has. Beyond that: write numbers into a save with `plain.digits`, keep them whole and below 2^31, take every chance through `plain.between` (a pocket board rounds the product of a broken number, so the same chance could end differently there), make no table in `pet.step`, don't name anything `global`, and don't change the variable of a loop (both forbidden in Lua 5.5).

**A new rule about saves or merging** is tried against `core/` with random lives before it goes on a page. One that was only worked out on paper doubled coins in 1,458 of 2,000. See first that the trial finds a mistake you know of: lives that hardly ever got into debt showed one in only 3 of 4,000. Vary also when something happens for the first time: 20,000 lives that all began with a talk to the cloud lost nothing, 4,000 with the first talk at any time lost 230 deeds.

**Tests:** `node tools/check.js` runs them on LuaJIT. GitHub also runs them on Lua 5.1, on Luau, and on Lua 5.5 with 32-bit numbers, as on the pocket boards. There every Lua also tells the same sixty lives (`tests/core/story.lua`), and one line or save that differs turns the check red. The screens are tested alike: [One game](one-game.md#how-we-know-that-it-holds). The [pocket boards](pocket-boards.md) run them too, but only by hand after a change to `core/` alone. The emulator is over 100 times as slow and gives up after 6 minutes: a test that takes 3 s in LuaJIT with `jit.off()` was too much. A pet takes about 1.1 KB of memory in LuaJIT, a save with one pet 0.6 KB.

## Saves and accounts

- The game always plays offline. The cloud only keeps devices in step. How it does that, and how a device joins: [Accounts](accounts.md).
- **Two devices that changed the same pet** are merged by `household.merge`. Neither silently wins, and it doesn't matter who merges first, or how often.

| What | Rule |
|---|---|
| coins, deeds | counted for each device, and added up |
| needs | care given on one device is added on the other; a meal digested long ago isn't |
| coins spent twice | both things stay bought. What no coins are left to pay for is forgiven, once, on however many devices it comes to light |
| two homes that join | the coins of both, and what each of them was forgiven before. From then on they share one purse |
| age | the older one; turning young again on either device counts, once |
| poop | the cleaner floor |
| name | the later one. If neither device knew of the other's, the game gets told which name gave way, to tell the player |

- **The number of changes** (`household.changes`) goes up by one with each deed. Two different saves can have the same number: `household.knows` tells whether one holds everything the other does.
- **A device whose save went back to an older one,** while the cloud knows what it did after that, gets a new hand for all that it has done since: `household.split`. The result is the same save, to the letter, as if another device had done it (60 lives by chance).
- **How forgiven debts add up:** `household.forgiven` tries every choice, as long as no more than 16 debts hang together through homes they share. Four homes can't have more than 15. Above that a quick sum has to do, which may forgive a few coins too many and never one too few. Without that end, a save made on purpose could freeze whoever opens it.
- **A newer game opens every older save.** When the lines of a save change, add a step to `upgrades.lua` and an old save to `tests/core/saves/`.
- **A save that can't be read** is refused with a reason. `damaged`: its sum is wrong, so `game/` keeps the copy from before as well. `newer`: a newer game made it. `unknown`: its sum is right, and still it makes no sense, which is a mistake of ours. The last two must be left alone until an update.

**What `game/` has to keep to,** or a merge can lose something (`game/saving.lua` does):

1. Write to the disk first, then send to the cloud.
2. After opening an older copy of the save, make a new hand, and have it on the disk before the home. Only when deeds move to the new hand (`household.split`), the home goes first.
3. Send only from a device whose clock is set. A pocket board gets the time over Wi-Fi first.
4. After each start, look at what the cloud has before sending anything: [For whoever builds accounts](game.md#saving).
5. Keep the hand out of every backup and copy. Two devices that use the same hand at the same time lose deeds, and `household.knows` doesn't notice.

## Open questions

- Where the account server runs: [a draft](../decisions/0003-account-server.md) proposes Cloudflare and waits for the author.
- How the web page starts sooner on a slow line. What the game adds comes bit by bit already; the engine's file alone takes 9 of the 11 seconds ([measured](web-page.md#start-times)).
