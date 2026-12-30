---
title: Pets and Homes
summary: Proposal for pets, their care, their own homes and the shared Commons.
kind: spec
status: draft
updated: 2026-12-29
covers:
  - core/numbers.lua
---

# Pets and homes

A proposal. [Goals](../goals.md) holds what is decided.

## A pet

- Has a species, a coat, a name, a personality and an age: baby, adult, elder.
- Has four needs: food, fun, rest and being clean. They sink slowly and stop above empty. A neglected pet is grumpy or sleepy, never sick or gone.
- Personality changes which idle moments it shows and what it likes, so two dogs don't feel the same.

### How it lives

`core/` plays it like this. Every number is a proposal and stands in `core/numbers.lua`.

| What | How |
|---|---|
| Needs | from full to nearly empty in about 26 hours (fun), 31 (food), 41 (rest) and 61 (clean). They stop at 15%. |
| Mood | happy when every need is above 60%. Below 35% the lowest one shows: hungry, bored, sleepy or grubby. Three low ones make it grumpy. |
| Care | feeding, playing, a nap, washing, and stroking, which is always welcome. A pet that has enough declines the others. |
| Growing up | a baby for 3 days, an adult until day 28, then an elder. After 3 more days it can turn young again, and keeps its name and everything else. |
| Staying away | a pet grows only for a day after each visit, then it waits. Nobody comes back to an elder and finds its youth missed. |
| Poop | every 5 to 14 hours, never more than 3 at once. It does no harm. |
| Idling | pauses of 20 to 90 seconds, every fourth one 2 to 6 minutes. A calm pet rests longer, a lively one shorter. Never the same moment twice in a row. |
| Coins | 1 to 3 for care that was needed, 1 for cleaning up a poop. Two visits a day bring about 12. |

## A species

One table of data and one set of drawings, with no code of its own: sizes, sounds, favourite things, idle moments. A new species is then content, not programming.

First three, to prove that they can differ: a dog, a cat and one that is neither furry nor four-legged, such as a frog or a snail.

## A home

- Every pet slot has its own home: one room at first, more later.
- Decor stands on a grid. A pet uses what stands there: it sleeps in the bed and sits by the window.
- A home shows who lives there, so visiting one is worth it.

## The Commons

- The shared green in the middle of the town. The player's own pets meet there and play together.
- A visiting friend's pet appears here too, see [Friends and families](friends-and-families.md).
- Pairs of pets have small shared moments, more of them the longer they know each other.

## Open questions

- How many pet slots at the start, and at most?
- Can a pet move out, or is every pet for good?
