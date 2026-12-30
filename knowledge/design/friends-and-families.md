---
title: Friends and Families
summary: Accounts without personal data, usernames, friend codes, the age check and parental controls.
kind: spec
status: draft
updated: 2026-12-30
---

# Friends and families

The author decided the frame in [Goals](../goals.md): nothing personal is collected, typed usernames with a filter, friend codes, no public list, an age check, and social features off for under-18s until a parent sets up the controls. The details here are a proposal.

## An account has no person in it

It is a random number that the game makes. No email, no password, no name.

| Code | What it does | Who may see it |
|---|---|---|
| **Home key** | opens the account on another device | only the player. Whoever has it has the pets. |
| **Friend code** | sends a friend request | anyone they choose to give it to |

The two look different on the screen, so that nobody shares the wrong one. The home key can be saved as a picture, because nobody can restore a lost one.

Usually nobody needs the home key: a new device shows a short code, and one that is in the account already confirms it. How that works, and what is left when every device is lost: [Accounts](../technical/accounts.md).

## Usernames

- One word, up to 16 characters, at most 3 digits. That leaves no room for a full name, a phone number, an address or a link.
- A filter refuses bad words and anything that looks like contact details. It runs in the game and again on the server. What it refuses is never sent or stored.
- Pet names go through the same filter, since visitors see them.
- Only accepted friends ever see a name. Proposed exception: whoever gets a request sees who is asking.

## Friends

1. A player enters a friend's code. That sends a request. The game never says whether a code exists.
2. The other one accepts, and each is on the other's list.
3. From then on they can visit each other's homes and pets at any time. A visit shows how things stood when the friend last played, so nobody sees who is online.

There is no chat, no search and no public list. A friend can be removed at any time, and a new friend code makes the old one useless.

## The age check

- The first start asks for month and year of birth, for everyone alike, with no hint that an answer changes anything.
- The game keeps only the group (under 13, 13 to 17, 18 and over) and forgets the date.
- Where an app store hands over an age group by law, that one counts.

## Under 18

- Playing alone works at once. Everything social is off.
- A parent's area behind a PIN turns on friends, shows the friend list and the username, and can delete the account.

## What the law says

Read on 2026-12-29 in the US children's privacy rule, [16 CFR 312.2](https://www.law.cornell.edu/cfr/text/16/312.2) and the [FTC's questions and answers](https://www.ftc.gov/business-guidance/resources/complying-coppa-frequently-asked-questions). This isn't legal advice.

- A username counts as personal information where it works like contact information. First and last name together always count.
- Letting a child publish personal information counts as collecting it, unless reasonable steps remove practically all of it first. That is the filter's job.
- An account number and an IP address count too, but are allowed without a parent's consent where they only keep the game running, nothing else personal is collected, and a public notice says so. For the label of a device see [Accounts](../technical/accounts.md).
- A child's data may not be kept for ever: a written rule has to say when it goes ([312.10](https://www.ecfr.gov/current/title-16/chapter-I/subchapter-C/part-312/section-312.10), read on 2026-12-30).
- Collecting anything else from a child under 13 needs a parent's consent that can be verified. A PIN isn't that.
- An age question has to be neutral, and mustn't say what a young answer would lose.

## Open questions

- Where the filter and the requests run, and four choices of the author's: [0003 Account server](../decisions/0003-account-server.md).
- Someone who knows the law has to look at this before the first public release, for Europe and the UK as well.
