# Drawings

All art is text in this folder. `node tools/art.js` turns it into pictures in `build/art/`. What it should look like is in [Art style](../knowledge/design/art-style.md).

| Place | What it holds |
|---|---|
| `palette.txt` | every colour of the game |
| `species/` | one file for each species, with all its ages and coats |
| `things/` | furniture, toys, bowls |
| `pictures/` | rooms, and the sheets we look at |
| `font.txt` | the letters |

**Look at your work enlarged:** `node tools/art.js look species/dog`. It shows every coat and age, and below them each step of every movement. A number at the end changes the scale.

## A new species

Copy a file in `species/` and draw. No code changes, whatever body it has: the script only knows the parts you name.

```
species dog
coat honey  fur=honey ear=cocoa soft=cream     # the first coat is the usual one
letters o=ink* w=snow+                         # what the letters in a grid mean

age baby 40x32                                 # the size of the drawing; the pet stands on its lower edge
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
- **After a part's name:** `outline=no`, and `shade=no` or `shade=0,3` for how far the dark edge reaches.

## Things and pictures

A thing starts with `size 60x36` instead of an age. A picture also takes these steps, in order:

| Line | What it does |
|---|---|
| `make png gif scale=6 ticks=120` | save it; without this line it is only used by others |
| `tile 0,146 240x174`, then a grid | repeat a pattern |
| `put things/lamp 46,162 flip coat=...` | place a thing: the middle of its lower edge |
| `pet dog adult 116,224 seed=2 coat=...` | place a pet; the seed decides when it moves |
| `shade oval ...`, `lit poly ...` | what is there gets one tone darker or lighter |
| `view pictures/home 0,0 28,48 184x224` | a window into another picture: where to, from where, how big |
| `text "dog" 8,5 ink- scale=2 centre` | letters |
| `swatches 5,526 13x9` | the palette |

`soft=yes` after a part's name gives it a soft outline, for what lies flat or belongs to the wall.
