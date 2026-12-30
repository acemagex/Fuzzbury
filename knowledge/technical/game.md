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

- **Two files in turn,** so the newest good copy is never written over, and a third from an earlier day. What was written is read back.
- **A damaged copy** gives way to the one before, with a word to the player and a new hand. The broken text is kept in `home-broken.txt`.
- **A newer game's save** is shown a notice, and nothing is written.
- **Two windows with the same home:** the later one notices that the save has moved on, and opens it before it writes.

**For whoever builds accounts:**

- `saving.sendable(now)` gives what may be sent to the cloud, or nil: only what is on the disk, and only with a clock that is set.
- The hand (`hand.txt`) must stay on its device. Android's and Apple's own backups would carry it to a new phone, and then two devices count as one. Leave that file out of them.
- If the cloud knows more deeds of a hand than the device itself, the device is running from an older copy and needs a new hand.
- Safari deletes what a website stored after seven days without a visit, unless the page was put on the home screen ([WebKit](https://webkit.org/tracking-prevention/); not tried by us). Our page asks browsers to keep the save, but developers report that Safari deletes it all the same. So a home on the web is only safe with an account.

## Screens

The middle 160x160 of the room can always be seen whole. Upright, the news is above and the buttons below; wide, they are at the sides. Everything is enlarged by the largest whole number that fits, and a notch only ever covers a bar. A card has the size of the middle, so it fits everywhere.

A name is typed on keys of our own, since a phone's keyboard can't be opened from love.js. A real keyboard works too, and arrows, Enter and Escape are enough for everything.

## Sound

Effects and music have a volume of their own. Music is off until the player turns on the radio in the room. The tune is made in small steps while the game runs, about 2 seconds after the tap, and then plays from memory.

**On the web a looping tune is no problem:** in a hidden Edge a whole round had exactly the silence that the tune has itself, also with the processor slowed down 4 times (2026-12-30). That held for a tune in memory and for one read bit by bit. So real music, which takes about 10 MB a minute in memory, can be read bit by bit there. Not tried: a compressed file, and a real phone.

## The web page

`tools/game.js web` puts what the first picture needs into `first.love` (60 KB), and each other species into a part of its own (about 4 KB). The game prints `[want] species/cat`, the page fetches the part and lays it down, and `game/parts.lua` takes it in. Until then the pet's place is empty, and the game goes on. The page remembers what was wanted and fetches it at once at the next visit. All things and rooms are still in the first file; when they get many, `partOf` in `tools/game.js` has to split them as well.

The page also keeps saves after each deed, asks the browser not to throw them away, wakes the sound at the first tap, is silent while hidden, and leaves the home to one tab at a time.

What the iPhone's Safari needs beyond that is taken over from the engine test: letters with four bytes a point, and the engine fetched by the page's own script ([web lessons](../lessons/web.md)). The game itself hasn't run in Apple's simulator yet.

**Start times,** from opening to the first picture, in a hidden Edge 159 shaped like a phone, 2026-12-30. The PC's processor was about a third busy with other work. Measured again with the repairs for the iPhone, while it was more than half busy, the slow two took 3.4 and 11.2 s:

| Line and processor | First visit | The other species | Later visits |
|---|---|---|---|
| this PC | 0.5 s | 0.8 s | 0.3 s |
| 9 Mbit/s, 4 times slower | 2.9 s | 3.2 s | 0.6 s |
| 1.6 Mbit/s, 6 times slower | 11.0 s | 11.5 s | 1.0 s |

On the slow line the engine's file alone takes 9.3 of the 11 seconds. Our own part is 3% of the 1.7 MB. Packed with brotli instead of gzip, everything is 1.4 MB, so a web host that does that saves about a fifth of the wait.

## Tests

| Command | What it does |
|---|---|
| `node tools/test-game.js` | plays without a window or a sound, in about 3 seconds: every care, all ages, damaged saves, a full disk, 17 screen sizes, the keyboard, sounds, words. Part of `node tools/check.js` |
| `tests/game/windows.ps1` | plays the real program twice on a hidden desktop, with pictures and the sound in a file |
| `node tests/game/web.js` | plays the web page in a hidden, muted Edge, also on slow lines and with a killed browser |

The first can't tell whether a shader compiles or a picture looks right. After changing `paint.lua`, run one of the others and look at its pictures.
