---
title: The Game Program
summary: How game/ and content/ work: starting it, saving, screens, sound, new species and languages, and the tests.
kind: spec
status: active
updated: 2026-12-30
covers:
  - game/
  - content/
  - love2d/
  - tests/game/
  - tools/game.js
  - tools/test-game.js
---

# The game program

One home, one pet, and all rules of `core/`. Pictures, sounds, the tune and the English words are stand-ins.

```
node tools/art.js pack       the drawings, once and after each change to art/
node tools/game.js run       start it in a window; add --later 12 to be 12 hours ahead, more in love2d/main.lua
node tools/game.js web       the web page, into build/web/
node tools/desktop.js        what a player on a PC, a Raspberry Pi or a Mac gets: desktop.md
```

It needs LÖVE 11.5 and love.js in `local/tools/` of the main folder. A Raspberry Pi brings its own LÖVE, 11.4 or 11.5, so use nothing that is new in 11.5.

## How it is built

**All that the game may ask of the outside stands in `game/platform.lua`:** files, clock, chance, disk, sound, drawing. `love2d/` makes it out of LÖVE ([One game](one-game.md)), and a test hands in its own.

| File | What it does |
|---|---|
| `app.lua` | the home, its pet, the screen in front; every deed of the player goes through it |
| `saving.lua`, `settings.lua` | the home and the settings on the disk |
| `layout.lua` | where everything goes on a screen of any size |
| `screens/` | each gives its spots to touch and draws itself: adopt, home, care, name, settings, notice |
| `touch.lua` | finger, mouse and keys, which all end at a spot |
| `actor.lua` | what the pet can be seen doing; `core/` says when, `content/moments.lua` how |
| `pack.lua`, `look.lua`, `letters.lua` | the packed drawings; how everything looks; what our letters can show |
| `words.lua` | the language |
| in `love2d/` | `main`, `platform`, `draw`, `sound`; `synth` makes the sounds, `parts` gets what the web page has left out |

It draws ten pictures a second, and as many as the screen can show only while something glides or a finger is down. That saves a phone's battery.

## Adding things without code

| New | What to add |
|---|---|
| species | its drawing in `art/species/`, `content/species/<name>.lua` (order, how it walks, its voice), and its word in `content/words/en.lua` |
| language | a copy of `content/words/en.lua` named after it, such as `de.lua`. Its button shows up in the settings by itself. A missing word is shown in English. Its letters have to be in `art/font.txt` |
| sound, movement, sign | a line in `content/sounds.lua` or `moments.lua`, a drawing in `art/signs/` |

The check tells what is missing. No word stands anywhere but in `content/words/`. The web page's own two sentences are there as well (`web_…`), and `tools/game.js` hands them over.

## Saving

Each deed is on the disk before the next picture.

- **Two files in turn,** so the newest good copy is never written over, and a third that is renewed once a day. Each is read back.
- **A damaged copy** gives way to the one before, with a word to the player and a new hand, which is on the disk before the home is saved again. If no copy is left, or the broken ones hold a pet that the opened one lacks, they are kept in `home-broken.txt` before anything goes over them. The next loss goes to `home-broken-2.txt`.
- **A copy that can't be read just now** may be whole the next time. The game goes on only if one of the two newest gives a home with a pet. Else it shows a notice and writes nothing.
- **A save that isn't ours to change** gets a notice too. That is a newer game's, or one that makes no sense though nothing is damaged: a mistake of ours, which an update can put right. So a home is only written if `core.save.read` can read it.
- **A failed write** is told to the player; the next deed brings everything.
- **Two windows with the same home:** the later one notices that the save has moved on, and opens it before it writes.

**Where:** a finished program keeps them in `%APPDATA%/fuzzbury` on Windows, and in [its folder on each other system](desktop.md#where-the-pets-live). A `.love` file has another folder, `%APPDATA%/LOVE/fuzzbury`. So players only ever get finished programs.

**For whoever builds accounts:** the device's side is ready in `game/saving.lua`, and nothing calls it yet. It needs a cloud that keeps the last save and gives it a number, no more; the tests have a stand-in like that.

1. Each time the home was opened, ask the cloud for its newest save and hand it to `saving.arrived(home, text, number, now)`, or nil and 0 when it has none.
2. `saving.sendable(now)` gives what may be sent, and the number of the cloud's save that is in it. It gives nil while something has to come first: the question in step 1, a clock that is set, or on the web page the browser, which stores a deed later than the game says "saved". Then ask again a moment later.
3. If the cloud still has that number, it stores the save under the next one: `saving.stored(number)`. If not, it answers with its newest save, which goes to `arrived`. Only one save at a time may be under way.

- **When a whole folder comes back from a backup,** the device has forgotten deeds that the cloud knows. Counting them all doesn't show it: 4 here and 4 in the cloud can be different ones. So a device notes in `cloud.txt` how many deeds of its own hand may have gone out, and the home as it was when the cloud last had them all, or at the first start if it never did. The game writes this with the first deed, long before there is a cloud. If step 1 brings more deeds than that number, all that was done since then goes on under a new hand (`household.split`). The same happens when one of the two copies breaks before the cloud is asked.
- **When only a part comes back:** without `hand.txt` the device has a new hand anyway. If `cloud.txt` is missing or damaged, or doesn't fit the save because only one of the two came back, the device starts from the home it has: that costs at most a new hand, unless the whole folder came back before that.
- **What can count twice:** nobody can tell when a folder came back. So whatever the device did between the cloud's last answer and the backup counts twice, if it has reached the cloud as well. For a device that has never talked to a cloud, that is all since its first start. The same goes for a copy that breaks after an answer that never came. Only a mark of each start in the save itself could tell more.
- **What can still get lost:** if `cloud.txt` breaks after a folder has come back and before the cloud is asked, the deeds in between. Also if it is missing there and can't be written. The home is saved all the same.
- **A folder copied to a second PC** makes two devices with [one hand](architecture.md). Used by turns they lose nothing, also offline, unless a save that one of them sent never arrives. Deeds can count twice as above. At the same time they lose some.
- `hand.txt` and `cloud.txt` must never get into a [backup](platforms.md#backups). Any other new file of the save has to be named in Android's rules for one.
- A home on the web is only safe with an account, because of [Safari](accounts.md#every-device-is-lost). Our page asks browsers to keep the save, but developers report that Safari deletes it all the same.

## Screens

The middle 160x160 of the room can always be seen whole. Upright, the news is above and the buttons below; wide, they are at the sides. Everything is enlarged by the largest whole number that fits, and a notch only ever covers a bar. A card has the size of the middle, so it fits everywhere.

**Back** (Escape, or Android's button) closes the card in front.

A name is typed on keys of our own, since a phone's keyboard can't be opened from love.js. A real keyboard works too, and arrows, Enter and Escape are enough for everything. A name is one word of at most 12 letters, 3 of them digits ([why](names-and-friends.md#which-names-pass)); the letters are A to Z, also with accents, and those on the language's own keys.

## Sound

Effects and music have a volume of their own. Music is off until the player turns on the radio in the room. The tune is made in small steps while the game runs, about 2 seconds after the tap, and then plays from memory.

**On the web a tune loops without a gap,** from memory and read bit by bit, also with the processor slowed down 4 times (hidden Edge, 2026-12-30). So real music, about 10 MB a minute in memory, can be read bit by bit. Not tried: a compressed file, and a real phone.

## The web page

How it loads, keeps its saves and does on the iPhone: [The web page](web-page.md).

## Tests

| Command | What it does |
|---|---|
| `node tools/test-game.js` | plays without a window or a sound, in 4 seconds: every care, all ages, damaged saves, a full disk, 17 screen sizes. Part of `node tools/check.js` |
| `node tools/test-luas.js` | plays one fixed day in every Lua: [One game](one-game.md#how-we-know-that-it-holds) |
| `node tests/game/pictures.js` | the same day in pictures, and what differs from an earlier version |
| `tests/game/windows.ps1` | plays the real program twice on a hidden desktop, with pictures and the sound in a file; with `-Program <Fuzzbury.exe>` the finished one |
| `node tests/game/web.js` | plays the web page in a hidden, muted Edge, also on slow lines, with a killed browser, older tabs, going back, a wrong clock and a full storage. With `?cloud` in its address the page says what it could send to a cloud |
| `gh workflow run android.yml` | plays the [Android app](android.md) in the emulator, on GitHub's machine |
| `gh workflow run iphone.yml -f phones=both` | plays the web page in the iPhone's Safari and from its home screen, in Apple's simulator on GitHub's Mac. Try a change with `node tests/game/iphone/measure.js stand-in` first: the same play in Edge |
| `gh workflow run iphone-app.yml` | plays the [iPhone app](iphone-app.md) |

**A test from outside finds the buttons by itself:** the game prints `[spots] home feed=75,1129 ...`, in the screen's own pixels, whenever a screen opens or changes its size.

The first two can't tell whether a picture looks right: after a change to that, run `pictures.js` before and after.
