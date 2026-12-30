---
title: The Game Program
summary: How game/, content/ and web/ work: starting it, saving, screens, sound, new species and languages, the web page and its start times, and the tests.
kind: spec
status: active
updated: 2026-12-30
covers:
  - game/
  - content/
  - web/
  - tests/game/
  - tools/game.js
  - tools/test-game.js
  - .github/workflows/iphone.yml
---

# The game program

One home, one pet, and all rules of `core/`. The pictures, icons, sounds, the tune and the English words are stand-ins.

```
node tools/art.js pack       the drawings, once and after each change to art/
node tools/game.js run       start it in a window; add --later 12 to be 12 hours ahead, more in game/main.lua
node tools/game.js web       the web page, into build/web/
```

It needs LÖVE 11.5 and love.js in `local/tools/` of the main folder.

## How it is built

**`game/main.lua` is the only file that hands out real things:** the clock, the disk, chance, the speakers. `game/app.lua` gets them handed in and never calls LÖVE, so a test hands in its own and runs everything without a window.

| File | What it does |
|---|---|
| `app.lua` | the home, its pet, the screen in front; every deed of the player goes through it |
| `saving.lua`, `settings.lua` | the home and the settings on the disk |
| `layout.lua` | where everything goes on a screen of any size |
| `screens/` | each gives its spots to touch and draws itself: adopt, home, name, settings, notice |
| `touch.lua` | finger, mouse and keys, which all end at a spot |
| `actor.lua` | what the pet can be seen doing; `core/` says when, `content/moments.lua` how |
| `pack.lua`, `paint.lua` | the packed drawings, and drawing them |
| `synth.lua`, `sound.lua` | sounds and the tune, made from lines of data |
| `words.lua`, `parts.lua` | the language; the parts of the web page that come later |

It draws ten pictures a second, and as many as the screen can show only while something glides or a finger is down. That saves a phone's battery.

## Adding things without code

| New | What to add |
|---|---|
| species | its drawing in `art/species/`, `content/species/<name>.lua` (order, how it walks, its voice), and its word in `content/words/en.lua` |
| language | a copy of `content/words/en.lua` named after it, such as `de.lua`. The button for it shows up in the settings by itself. A missing word is shown in English, and letters we haven't drawn come from LÖVE's own font |
| sound, sign, movement | a line in `content/sounds.lua`, `signs.lua` or `moments.lua` |

No word stands anywhere but in `content/words/`; a test looks for strays. The web page's own two sentences are there as well (`web_…`), and `tools/game.js` hands them over.

## Saving

Each deed is on the disk before the next picture.

- **Two files in turn,** so the newest good copy is never written over, and a third that is renewed once a day. What was written is read back.
- **A damaged copy** gives way to the one before, with a word to the player and a new hand, which is on the disk before the home is saved again. If no copy is left, or the broken ones hold a pet that the opened one lacks, they are kept in `home-broken.txt` before anything is written over them. No later loss takes that place: it goes to `home-broken-2.txt`.
- **A save that isn't ours to change** gets a notice, and nothing is written. That is a newer game's, or one that isn't damaged and still can't be read: a mistake of ours, which an update can put right. So that there is never such a one, a home is only written if `core.save.read` can read it.
- **A failed write** is told to the player, and the next deed brings everything.
- **Two windows with the same home:** the later one notices that the save has moved on, and opens it before it writes.

A finished program (`.exe`) keeps its saves in another folder than a `.love` file: `%APPDATA%/fuzzbury` and `%APPDATA%/LOVE/fuzzbury`. So players only ever get one of the two.

**For whoever builds accounts:**

- `saving.sendable(now)` gives what may be sent to the cloud, or nil: only what is on the disk, only with a clock that is set, and nothing once a newer game has taken over. **Open:** on the web it says so before the browser has stored the deed.
- The hand (`hand.txt`) must never get into a [backup](platforms.md#backups).
- **Open:** a device that goes back to an older copy, such as a folder that was copied back, goes on under its old hand and can then lose deeds in a merge. Counting deeds doesn't show it: 4 here and 4 in the cloud can be different ones.
- A home on the web is only safe with an account, because of [Safari](accounts.md#every-device-is-lost). Our page asks browsers to keep the save, but developers report that Safari deletes it all the same.

## Screens

The middle 160x160 of the room can always be seen whole. Upright, the news is above and the buttons below; wide, they are at the sides. Everything is enlarged by the largest whole number that fits, and a notch only ever covers a bar. A card has the size of the middle, so it fits everywhere.

A name is typed on keys of our own, since a phone's keyboard can't be opened from love.js. A real keyboard works too, and arrows, Enter and Escape are enough for everything. A name is one word of at most 12 letters, 3 of them digits ([why](names-and-friends.md#which-names-pass)); the letters are A to Z, also with accents, and those on the language's own keys.

## Sound

Effects and music have a volume of their own. Music is off until the player turns on the radio in the room. The tune is made in small steps while the game runs, about 2 seconds after the tap, and then plays from memory.

**On the web a looping tune is no problem:** in a hidden Edge a whole round had exactly the silence that the tune has itself, also with the processor slowed down 4 times (2026-12-30). That held for a tune in memory and for one read bit by bit. So real music, which takes about 10 MB a minute in memory, can be read bit by bit there. Not tried: a compressed file, and a real phone.

## The web page

`tools/game.js web` puts what the first picture needs into `first.love` (60 KB), and each other species into a part of its own (about 4 KB). The game prints `[want] species/cat`, the page fetches the part and lays it down, and `game/parts.lua` takes it in. Until then the pet's place is empty, and the game goes on. The page remembers what was wanted and fetches it at once at the next visit. All things and rooms are still in the first file; when they get many, `partOf` in `tools/game.js` has to split them as well.

The page also wakes the sound at the first tap and is silent while hidden.

**Saves on the web:** love.js has the files in memory. The page has them copied into the browser's storage each time the game says that it has written something (`[save]`, `[settings]`, `[home]`), and asks the browser not to throw them away. Nothing is copied while a page closes: a deed is there even if the player leaves at the moment it is saved. If the browser refuses, a message stays until a later try succeeds, every 5 seconds or with the next deed. The newest tab has the home. An older one rests: it says so, hears no keys and copies nothing, not even while it closes. It knows by a mark in `localStorage`. A tab that can't write its mark tells the others through a `BroadcastChannel`, and takes the mark it found at its start for an old one. If neither reaches the older tab, the storage tells it: a page copies nothing once something lies there that it has neither read nor written itself. What love.js did wrong by itself, and what our copy does instead, stands with `KEEPING` in `tools/game.js`.

**Going back to the page:** browsers keep a page in their memory, asleep, and show it again as it was. The game then goes on, or rests if a newer page has the home. Before a page falls asleep it ends whatever it is doing in the storage, or nobody else could get in.

**Start times,** from opening to the first picture, in a hidden Edge 159 shaped like a phone, 2026-12-30. The PC was busy with other work; when that took more than half of its processor, the slow two needed 3.4 and 11.2 s:

| Line and processor | First visit | The other species | Later visits |
|---|---|---|---|
| this PC | 0.5 s | 0.8 s | 0.3 s |
| 9 Mbit/s, 4 times slower | 2.9 s | 3.2 s | 0.6 s |
| 1.6 Mbit/s, 6 times slower | 11.0 s | 11.5 s | 1.0 s |

On the slow line the engine's file alone takes 9.3 of the 11 seconds. Our own part is 3% of the 1.7 MB. Packed with brotli instead of gzip, everything is 1.4 MB, so a web host that does that saves about a fifth of the wait.

## The iPhone

The web page was played in Apple's simulator on 2026-12-30, with Apple's own test tool, which Safari takes for a finger. GitHub's oldest and newest system both did everything right: a name typed on our keys, adopting, caring, turning the phone, and a pet that is still there after Safari was ended without a goodbye.

| | iPhone 16e, iOS 18.5 | iPhone 17, iOS 27.2 |
|---|---|---|
| First start, right after the phone's own | 2.1 and 2.4 s | 6.0 and 5.2 s |
| First visit at 9 Mbit/s | 2.7 s | 2.8 s |
| After Safari was ended | 1.0 and 1.4 s | 0.6 and 0.7 s |
| From the home screen, the first time and later | 1.4 and 0.7 s | 2.1 and 1.2 s |
| The page on the home screen, in points | 390x797 of 390x844 | 402x812 of 402x874 |

A deed was heard at most 0.2 seconds after the finger left.

**Going back:** Safari keeps the page in its memory. The game goes on, with its sound, or rests if a newer page has the home.

**On the home screen** (Share, Add to Home Screen) the page is an app of its own, without Safari's bars. It starts below the clock and the notch, which get its colour.

- **It has its own saves.** It starts without a pet, even if one lives in Safari; not even a cookie came along. The other way round it's the same. So a guest's pet can only move there with a [home key](accounts.md).
- **Its saves are safer.** Asked to keep them for good it says yes, and Safari says no. Apple also [spares it](https://webkit.org/tracking-prevention/) from deleting them after seven days without a visit.
- **Its icon** is only the letter F, until we have one.

**What only Safari showed,** repaired in `web/page.html`: a sleeping page kept the storage locked, so that the game never started again; on the home screen the picture was squeezed, because the page got its last size late; and turned upright again, that page was scrolled by the height of the clock.

A simulator is no iPhone: [what it can't show](../decisions/0002-engine.md).

## Tests

| Command | What it does |
|---|---|
| `node tools/test-game.js` | plays without a window or a sound, in about 3 seconds: every care, all ages, damaged saves, a full disk, 17 screen sizes, the keyboard, sounds, words. Part of `node tools/check.js` |
| `tests/game/windows.ps1` | plays the real program twice on a hidden desktop, with pictures and the sound in a file |
| `node tests/game/web.js` | plays the web page in a hidden, muted Edge, also on slow lines, with a killed browser, older tabs, going back, a wrong clock and a full storage |
| `gh workflow run iphone.yml -f phones=both` | plays the web page in the iPhone's Safari and from its home screen, in Apple's simulator on GitHub's Mac. It costs free minutes, so try a change with `node tests/game/iphone/measure.js stand-in` first: the same play in Edge |

The first can't tell whether a shader compiles or a picture looks right. After changing `paint.lua`, run one of the others and look at its pictures.
