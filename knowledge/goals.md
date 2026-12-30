---
title: Goals and Decisions
summary: What the author wants Fuzzbury to be, and everything they have decided. Only the author changes it.
kind: spec
status: active
updated: 2026-12-30
---

# Goals and decisions

Only the author changes a decision here. The delegator writes it down, with its date.

## The aim

"A TOTALLY FREE, content complete, pet game, with a library of species, decor, cosmetics, games, and all the expected content."

It grows out of Leia, a small pixel pet the author loved. That game stays as it is; Fuzzbury is new.

## Decided on 2026-12-29

- **Name:** Fuzzbury.
- **Pets:** several pet slots, each pet with a home of its own. Pets can meet in a shared area.
- **Pace:** everything is introduced and unlocked step by step.
- **Where it plays:** straight from a web page, Android, iPhone and iPad, Windows and Mac, Steam, Roblox, and a dead simple install for devices like Raspberry Pis. One account connects them all.
- **Pocket boards:** small touch boards like the Waveshare ESP32-S3-Touch-AMOLED-1.8 are a platform too, "easily compatible between whatever models people use that run on this type of system". See [Pocket boards](technical/pocket-boards.md).
- **Money:** only a popup at the very start. One click skips it, and it stays until the player supports the game. "That's the entire monetization I want." No ads, and nothing in the game is for sale.
- **Supporter switch:** supporting once turns the popup off for the whole account. App stores sell it through their own purchase; Ko-fi and Patreon work elsewhere. Roblox can't honour money paid elsewhere, so it sells its own for Robux. The stores' costs and cuts are fine.
- **Nothing personal is collected, from anyone.** Players have a username they choose and a friend code they can share.
- **Usernames** are typed freely, with a filter.
- **Friends:** a code adds a friend to a list, and friends can visit each other's pets. There is no public way to visit everyone.
- **Children:** the game has an age check and parental controls. The controls must be set for anyone under 18, and social features are off by default.
- **Art and sound:** Claude makes them, and the author approves. The author may replace anything.
- **Merging:** the delegator merges finished work once the checks are green, with a separate review for risky changes, and tells the author after. Anything that reaches players needs the author's yes.
- **Not yet:** the weekly reserve runs.

## Decided on 2026-12-30

- **The first art style is a placeholder.** "Not sure I love it. Use it as placeholder for now, and just solve all the technical details instead." See [Art style](design/art-style.md).
- **The repository is public.** "That was always the plan anyways, since open source is king. Means we can run tests to our whim, which is important."
- **One game for every platform.** "I'd like to make sure we're building as much as possible in the form of a platform agnostic API, so that we can modify and build features and content with reasonable expectations that everything works when translated to every platform." A refactor "at any scale" is fine for that. See [One game, every platform](technical/one-game.md).
