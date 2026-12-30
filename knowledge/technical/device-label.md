---
title: Device Label
summary: What the random label of a device in a save is for, who sees it, why it stays, and what to do if saves get too long.
kind: spec
status: draft
updated: 2026-12-30
---

# Device label

The `hand` in a save ([Architecture](architecture.md)): 8 random letters that say which device did something. It is needed to merge without losing or doubling anything.

## Is it fine for children's privacy?

Probably, as far as the texts say. To be checked before release:

- **US:** a lasting number is personal information if it recognises someone [across different websites or services](https://www.law.cornell.edu/cfr/text/16/312.2). Ours lives in one game. Even if it counted, it is allowed without a parent's consent to keep a service running, [if nothing else personal is collected](https://www.law.cornell.edu/cfr/text/16/312.5) and a public notice says so. **The open point is the typed name beside it,** not the label.
- **Europe and the UK:** numbers of devices [can be personal data](https://gdpr-info.eu/recitals/no-30/), so the privacy page has to name it, its purpose and its end. The UK's [children's code](https://ico.org.uk/for-organisations/uk-gdpr-guidance-and-resources/childrens-information/childrens-code-guidance-and-resources/age-appropriate-design-a-code-of-practice-for-online-services/) asks for the least that the service needs; only a summary of it could be read.

## Who sees it, and when it goes

- **Who sees it:** the player's own devices and the server. It is used for merging alone. The server doesn't note which device has which label, so nothing tells whose it was once a device has left.
- **When it goes:** with the account, not before, because coins and meals are counted under it. A device that was removed and joins again counts on under its old label, and nothing doubles (tried with `core/`).
- **It never goes into a backup or a copy:** [Platforms](platforms.md#backups).

## If saves ever get too long

All old labels, with the names given under them, move into one shared label that no device owns, and every older copy does the same. A removed device then comes back as a new one, with only what it did since it last sent. That held in 2,000 random lives, for coins and names; simply dropping old labels doubled coins and broke saves.

A label takes 0.9 KB in a save with six pets, and a page that Safari has wiped makes a new one each time.
