# Fuzzbury

A totally free pet game: many species, a home for every pet, a shared Commons, and one account on every device.

**How far it is:** a first game with one home and one pet, all of it with placeholder art and sound. It runs on Windows and in a browser. The versions for Raspberry Pi, Mac, Android and iPhone have only been tried on test machines so far, and nothing is released yet.

**Licence:** not chosen yet. Until one stands here, you may read everything, but not reuse it.

- What it should become: [Goals](knowledge/goals.md)
- What is going on: [Now](knowledge/now.md)
- Rules for people and agents: [AGENTS.md](AGENTS.md)

## Set up a copy

Needs Git, Node.js 20 or newer and the GitHub command line (`gh`), on Windows. The tests of the game's rules also need a Lua; [tools/test-luas.js](tools/test-luas.js) says which, and where it looks.

```powershell
git config core.hooksPath .githooks
node tools/check.js
```
