# Drawings

All art is text in this folder. `node tools/art.js` turns it into pictures in `build/art/`, to look at, and `node tools/art.js pack` into [the pack](#the-pack) in `build/pack/`, which the game loads. What it should look like is in [Art style](../knowledge/design/art-style.md).

| Place | What it holds |
|---|---|
| `palette.txt` | every colour of the game |
| `species/` | one file for each species, with all its ages and coats |
| `things/` | furniture, toys, bowls, rugs: whatever a player can place |
| `signs/` | what floats above a pet, a coin, the sign on a button |
| `rooms/` | the rooms, and how we furnish them |
| `pictures/` | the sheets we look at |
| `font.txt` | the letters, small ones only so far. `□` stands for every one that isn't drawn ([how a text is shown](../game/letters.lua)) |

**Look at your work enlarged:** `node tools/art.js look species/dog`. It shows every coat and age, and below them each step of every movement. A number at the end changes the scale. `node tools/check.js` names the file and line of a drawing that doesn't build or uses a colour outside of the palette.

## A new species

Copy a file in `species/` and draw. No code changes, whatever body it has: the script only knows the parts you name.

```
species dog
coat honey  fur=honey ear=cocoa soft=cream     # the first coat is the usual one
letters o=ink* w=snow+                         # what the letters in a grid mean

age baby 40x32                                 # the size, with an even width; the pet stands on the middle of its lower edge
shade oval 20,31 16,3                          # its shadow, which never moves: the ground gets one tone darker
part ear-left                                  # parts are painted in this order, each over the last
  curve ear 10,3 6,3 1.5,8 1,14 3.5,18 7,16
part ear-left/perk                             # another drawing of the same part, for a movement
  curve ear 10,3 5,2 0,5 -2,11 0,15 4,14
part ear-right flip ear-left                   # the same, mirrored
group head head ear-left ear-right             # parts that move together

breath 24                                      # one breath, in tenths of a second
  12-23 squash 24                              # row 24 drops out, so all above it sinks by one
moment listen 9 weight=2                       # something it does now and then; a higher weight is more often
  0-8 ear-left=perk                            # show that drawing
  2-6 head 0,1                                 # move a part or group by whole pixels
```

Every species has the ages `baby`, `adult` and `elder`, and each age a moment `blink`: the game shuts a pet's eyes with it.

## Paint

`fur` is the plain colour. The script darkens it along the lower right edge. `fur+` is light, `fur-` dark and `fur*` the line colour; these stay as written. The word is a coat's own name for a colour, or a family from the palette.

## Shapes

Numbers are `x,y` from the upper left corner, and halves are fine. A shape gets its outline by itself.

| Line | Shape |
|---|---|
| `oval fur 20,13 12,10 n=2.3` | middle, then half the width and height; a higher `n` is squarer |
| `box fur 5,8 20,6 r=2` | corner, size, roundness |
| `curve fur 10,3 6,3 1,8 ...` | a smooth closed form through these points |
| `poly fur 7,12 9,0 18,6` | the same with corners |
| `rope fur 27,28 32,26 35,22 w=4,3` | a band along these points, from one width to the next |

Fine work goes on top, pixel by pixel, without an outline: `dot fur* 3,4 5,4`, `line fur* 3,4 8,4`, and `stamp 11,10` followed by a grid:

```
  stamp 11,10
  | .oo.
  | owwo
  | .oo.
```

- **`both`** before any of these draws it on the left and on the right.
- **`on`** before a shape paints only where the part already is, for spots and bellies. **`cut`** takes away.
- **After a part's name:** `outline=no`, `soft=yes` for a paler outline (what lies flat or belongs to the wall), and `shade=no` or `shade=0,3` for how far the dark edge reaches.

## Things, rooms and pictures

**A thing** starts with `size 60x36` instead of an age. `shade oval 30,35 34,4` is its shadow, and `lit poly ...` makes the ground lighter. `place wall` hangs it on the wall and `place flat` lays it on the floor, under everything else; without the line it stands on the floor. It can breathe and have moments like a pet. **A sign** is written the same way.

**Rooms and pictures** are painted step by step, with parts and these lines:

| Line | What it does |
|---|---|
| `tile 0,146 240x174`, then a grid | repeat a pattern |
| `put things/lamp 46,162 flip coat=...` | place a thing: the middle of its lower edge |
| `pet dog adult 116,224 seed=2 coat=...` | place a pet; the seed decides when it moves |
| `view rooms/mint 0,0 28,48 184x224` | a window into another picture: where to, from where, how big |
| `text "dog" 8,5 ink- scale=2 centre` | letters |
| `swatches 5,526 13x9` | the palette |
| `make png gif scale=6 ticks=120` | save it; without this line it is only used by others |

A room also says `floor 146`, where the wall ends, and `middle 40,80 160x160`, the part that every screen shows. It may have coats. What is `put` in it is how we furnish it; the rest is the empty room.

# The pack

`node tools/art.js pack` writes the same drawings twice: `build/pack/love/` for LÖVE and `build/pack/pocket/` for the boards. The same sources give the same files. Its **form** is 1; when a reader has to change, the number goes up.

**A reader knows this form and nothing else:** no size, no name, no number of frames or colours. Then new drawings, or a whole new style, need no new code. `tools/test-art.js` reads both forms back and compares every look with the drawings.

| KB | dog | cat | snail | 16 things | 9 signs | a room | everything |
|---|---|---|---|---|---|---|---|
| `love/` | 5.2 | 5.1 | 4.5 | 9.8 | 3.1 | 1.9 | 33 |
| `pocket/` | 6.9 | 6.7 | 5.7 | 8.5 | 1.4 | 1.5 | 32 |

## What both hold

- **One file for each species, thing, sign and room,** so that each can be loaded alone.
- **Frames:** finished looks, cut to what is painted. Each knows where the pet stands in it: the middle of its lower edge, on the ground. A room's corner is its upper left one. Mirrored means mirrored around that point.
- **A pixel is a small number of the drawing's own.** 0 is empty. A **coat** says for each number which colour of the palette it is, so another coat is another list, not another picture. The first coat is the usual one.
- **Colours 1 and 2 aren't paint.** 1 (shade) makes what lies beneath one tone darker, 2 (lit) lighter. LÖVE and the boards mix them in, as the see-through colours that the palette has for the two. It also gives each colour's darker and lighter neighbour, for a program that can't mix.
- **Breath and moments** are lists of steps. Time counts in ticks, ten a second. The breath goes on all the time, also during a moment, so each step of a moment has one frame for each step of the breath.
- **The shadow** is a frame of its own, painted before the pet or thing. It never moves, also when the game lets the pet hop.

**What the game decides:** when a moment comes (`weight` says how often, compared with the others), and what stands in front. That is flat things first, then the wall, then what stands on the floor, from back to front. A room's own list of things is already in a good order.

**Names of moments** belong to the species. Only `blink` is always there; hold its first step to keep the eyes shut. `core/` names idle moments that no species has drawn yet, all but `doze`.

## For LÖVE

`pack.lua` lists the names of everything, the palette and the letters. `species/dog.lua` describes a drawing, and its pictures lie beside it, one for each age.

```lua
{
  name = "dog",
  coats = { { name = "honey", 1, 3, 6, 54 }, ... },          -- the colours of the numbers 1, 2, 3 ...
  ages = {
    baby = {                                                 -- a thing or a room has one age, "one"
      picture = "species/dog-baby.png", w = 40, h = 32,
      shadow = 9,                                            -- its frame, or nil
      breath = { length = 24, { 12, 1 }, { 12, 2 } },        -- { ticks, frame }
      moments = { { name = "blink", weight = 3, length = 2, { 2, 3, 4 } } },  -- { ticks, a frame for each step of the breath }
      frames = { { 0, 0, 40, 32, 20, 31 }, ... },            -- x, y, w, h in the picture; then where it stands in the frame
    },
  },
}
```

- A thing has `place`. A room has `floor`, `middle` and `things`, a list of `{ name, x, y, coat, flip }`.
- `colours` in `pack.lua`: red, green, blue and how solid, 0 to 255; then the numbers one tone darker and lighter. `families.rose` is the number of rose's line colour, and dark, base and light follow it.
- **The pictures are grey, and the grey is the pixel's number.** A small shader looks the colour up. Set the filter to `nearest`, or the numbers get mixed.
- `letters.png` suits `love.graphics.newImageFont`. `letters.wide` in `pack.lua` says how wide each letter is, in the order of `letters.letters`; then comes the `gap`.

[`tests/art/love/reader.lua`](../tests/art/love/reader.lua) does all of this in 80 lines and may be copied. `lovec tests/art/love build/pack/love --show <png>` draws the furnished room with it.

## For the pocket boards

Tables that can be read where they lie in the storage. Numbers have their lowest byte first, every place counts from the start of the file, and each number lies at a multiple of its size. Texts end with a zero.

```c
struct art_file {            // species/dog.bin, things/lamp.bin, signs/heart.bin, rooms/mint.bin
  char     mark[4];          // "FZA1"
  uint8_t  bits, values;     // how many low bits of a byte are the pixel's number; how many numbers, with 0
  uint8_t  coats, ages;
  uint32_t coats_at, ages_at, things_at;
  uint16_t things;
  uint8_t  place, zero;      // 0 floor, 1 wall, 2 flat
  uint16_t floor, middle[4]; // of a room: where the wall ends; x, y, w, h
  uint16_t zero2;
};                           // 36 bytes
struct art_coat   { char name[16]; uint32_t colours_at; };             // a colour of the palette for each number, one byte each
struct art_thing  { char name[16]; int16_t x, y; uint8_t coat, flip; uint16_t zero; };
struct art_age {
  char     name[16];         // "baby"; "one" for a thing or a room
  uint16_t w, h;
  uint16_t frames, shadow;   // how many; the number of the shadow's frame, or 65535
  uint16_t breath_length;    // in ticks
  uint16_t breaths, moments, zero;
  uint32_t frames_at, breath_at, moments_at, rows_at;
};                           // 48 bytes
struct art_frame  { int16_t x, y; uint16_t w, h; uint32_t list_at; };  // x, y: its upper left corner, seen from where it stands
struct art_breath { uint16_t ticks, frame; };
struct art_moment { char name[16]; uint16_t weight, length, steps, zero; uint32_t steps_at; };
// A step of a moment: uint16_t ticks, then a uint16_t frame for each step of the breath.
```

**A row of a frame:** `list_at` is a list of `h` numbers (`uint16_t`), and row `y` starts at `rows_at + list[y]`. Each of its bytes is a run of equal pixels: the low `bits` are the number, the rest is the length less one. The row is over after `w` pixels. Frames share equal rows, so a blink or a breath costs little more than its list.

- **`colours.bin`:** `"FZC1"`, `uint16_t` how many, `uint8_t` ticks in a second, `uint8_t` families. Then six bytes for each colour from 0 on: red, green, blue, how solid, darker, lighter. Then the families' names, 16 bytes each; the first one's line colour is 3, the next one's 7.
- **`letters.bin`:** `"FZL1"`, `uint8_t` height, base, gap, zero, `uint16_t` how many, zero. Then for each letter `uint32_t` its Unicode number, `uint16_t` width, zero, `uint32_t` place. There lie its rows, one bit for each pixel, the left one highest, each row in whole bytes.
