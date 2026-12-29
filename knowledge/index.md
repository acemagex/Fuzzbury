---
title: Fuzzbury Knowledge
summary: Where everything about the game is written down; open only the page you need.
kind: router
status: active
updated: 2026-12-29
---

# Fuzzbury knowledge

| Page | Read it when you need |
|---|---|
| [Goals](goals.md) | what the author wants and has decided; the word that counts |
| [Now](now.md) | what is going on, and what waits for the author |
| [Design](design/index.md) | how the game plays: pets, homes, unlocking, friends, the popup |
| [Technical](technical/index.md) | how it is built, and what each platform demands |
| [Decisions](decisions/index.md) | why something was chosen, and when to think again |
| [Guides](guides/index.md) | how work runs here, and how to work with the author |
| [Lessons](lessons/index.md) | what went wrong once and could again |

Tasks aren't here: they are [GitHub issues](https://github.com/acemagex/Fuzzbury/issues).

## Writing a page

- Start it with `title`, `summary` (one line), `kind` (`router`, `spec`, `decision`, `reference` or `guide`), `status` (`active`, or `draft` until the author agrees) and `updated`. Add `covers:` with the files it describes once there are some.
- Say how things are now. One subject has one page, of 10 KB at most. List the page in its folder's `index.md`.
- Say where a fact comes from and when it was read. What nobody has confirmed goes under "Open questions".
- A page that no longer holds moves to `knowledge/archive/`.
