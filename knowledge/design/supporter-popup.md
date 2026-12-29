---
title: Supporter Popup
summary: The only monetization, a popup that one click skips and supporting once removes, and how it is paid on each platform.
kind: spec
status: active
updated: 2026-12-29
---

# Supporter popup

- It shows once at every start, before the title screen. One click or tap skips it at once: no timer, no second question.
- It says that the game is free, and that supporting turns this off everywhere.
- A supporter account never sees it again, on any device. A Patreon member who stops stays a supporter.
- Supporting unlocks nothing else.

## Paying

| Where | The button leads to |
|---|---|
| Web page, Windows and Mac download, Raspberry Pi | Ko-fi or Patreon |
| iPhone and iPad, Android, Steam | a small one-time purchase in that store |
| Roblox | a small purchase in Robux, for Roblox only |

The app store versions never mention Ko-fi or Patreon, neither in the game nor on the store page.

**Why it is split:** a popup that money removes is a purchase in the stores' eyes. The rules, with their sources, are in [Platforms](../technical/platforms.md).

## Under 18

The popup shows a child no price and no button, only that the game is free. Supporting sits in the parent's area.

## Open questions

- How does a Ko-fi or Patreon payment reach the account without collecting an email? First idea: supporters get a code, and enter it in the game.
