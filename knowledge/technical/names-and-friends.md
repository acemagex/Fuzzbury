---
title: Names and Friends
summary: How the server filters names, which word lists we may use, and how friends find each other without a list.
kind: spec
status: draft
updated: 2026-12-30
---

# Names and friends

A proposal; nothing here is built. What players see of it is in [Friends and families](../design/friends-and-families.md), what else the server keeps in [Accounts](accounts.md). Sources were read on 2026-12-30.

## Which names pass

**One form for usernames and pet names:** one word, up to 16 characters, at most 3 digits. The game keeps to it from the first start, so no pet has to be renamed when it gets an account.

The filter runs in the server program, the only way in. The game has the same one, to answer at once, but the server's counts.

- **Checked:** the username, and every pet name in a save and on a visit card. A refused one is not stored: the game asks for another, and play goes on meanwhile. A name that is in the stored save already isn't checked again there, so a longer list never locks anyone out.
- **How:** make it small letters, take off accents, turn look-alikes back (`0` to `o`), drop repeats, then compare. Only letters of languages we have a list for are allowed.
- **Usernames needn't be unique.** "This name is taken" would tell that somebody has it.
- **No outside filter service:** it would send children's words to one more company.

| List | Licence | What it is good for |
|---|---|---|
| [obscenity](https://github.com/jo3-l/obscenity) | MIT | English, sees through look-alikes, still looked after; a program, not only a list |
| [cuss](https://github.com/words/cuss) | MIT | English, Spanish, French, Italian, Portuguese, Arabic; says how surely each is meant badly. Its author advises against filters made of it, so take only the surest words |
| [LDNOOBW](https://github.com/LDNOOBW/List-of-Dirty-Naughty-Obscene-and-Otherwise-Bad-Words) | CC BY 4.0 | 28 short lists, one for each language. Shutterstock has to be named in the credits |

Proposed: the first for English, the other two for the rest. The lists also hold harmless words, so someone goes through ours before the release. **No list catches a real first name or a street.** One word of 16 characters is what limits that.

## The visit card

A visitor gets a visit card, never the save: names, species, looks, moods, the home. The game sends it, and the server passes on only values it knows. It holds no device label, no time of day and no pet number.

- **Checked as a whole,** each time it is handed out and with today's list: at most 3 digits in all its names together, and the names one after the other have to pass as well. Otherwise three pets and a username would have room for a phone number. A name that doesn't pass shows as the species.
- **It changes once a day, at midnight UTC, for everyone alike.** So nobody sees at what time a friend plays, and a changed name shows at most once a day. That makes names a very slow way to chat, not an impossible one.

## Friends

- **A friend code** is 10 of the 20 letters that [joining](accounts.md#a-device-joins) uses. With a million accounts, one guess in ten million hits somebody, and an account may enter 10 codes an hour.
- **The answer is always the same,** "sent, if the code is right", and right codes count towards the 10 as well. So nobody learns whether a code exists.
- **No list, no search, no way to ask for one:** the server program has no such function, and the database can't be reached around it.
- **A request:** the one who is asked sees the username and "Say yes only if you gave this person your code". The one who asked hears only a yes.
- **One open request from each account,** and one that was refused can't ask again until there is a new friend code. Whoever refused by mistake can ask the other way round. At most 20 requests wait; the rest are dropped.
- **Friends never get an account number,** only a number that means this one friendship. Removing a friend ends it on both sides. A new friend code leaves the friends as they are.
