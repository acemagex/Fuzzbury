---
title: 0003 Account Server
summary: Accounts, the name filter and friend requests run in a small program of our own at Cloudflare; Supabase is the runner-up. Two questions of law come first.
kind: decision
status: draft
updated: 2026-12-30
---

# 0003 Account server

**Recommendation.** One small program of our own on [Cloudflare Workers](https://developers.cloudflare.com/workers/), with its database D1. Free up to a few thousand players a day, then from $5 a month. The runner-up is [Supabase](https://supabase.com/pricing).

What the program does is in [Accounts](../technical/accounts.md) and [Names and friends](../technical/names-and-friends.md). All prices and rules were read on 2026-12-30 in the providers' own pages. Nothing has been tried yet.

## Know this first

Both hold with every provider, and only someone who knows the law can answer them ([issue 9](https://github.com/acemagex/Fuzzbury/issues/9)).

1. **A PIN may not be enough for a child under 13.** The US wants a parent's consent that can be verified before a child's personal data is collected, and a PIN isn't among [the ways it lists](https://www.law.cornell.edu/cfr/text/16/312.5), such as a signed form, a card payment or a call. Whether a username, typed pet names and friends count as such data is the open question.
2. **The law may want a public name and contact details from whoever runs the game.** The US asks for [name, address, phone and email](https://www.law.cornell.edu/cfr/text/16/312.4) where children's personal data is collected, Europe for [identity and contact details](https://gdpr-info.eu/art-13-gdpr/). Anyone could read them.

## The author decides

1. **Cloudflare?** If yes, the author opens the account there; no agent may. Its [terms](https://www.cloudflare.com/terms/) change on 2027-01-15, so read them again then.
2. **Friends for children:** off for everyone under 18 until the first question above is answered? Proposed: yes. The server knows only "a parent decides", not who is under 13. Playing alone stays possible.
3. **A public name and contact details:** would that be all right? If not, the second question above has to be answered before any of this is built.
4. **May a friend request show the name of the one who asks,** before it is accepted? Proposed: yes, or nobody knows whom they accept. So far only accepted friends see a name.
5. **When does an account go that nobody uses?** Proposed: after two years. The pets on the player's own devices stay. **Supporters lose the switch with it,** and a code can't be used twice: the popup stays away on devices that still have the game, and is back on new ones. Keeping a child's data for ever is [forbidden in the US](https://www.law.cornell.edu/cfr/text/16/312.10).
6. **Are 7 days fine** (30 once we pay) until a deleted account is out of the backups too? Proposed: yes, and the privacy page says so.

## Why Cloudflare

- **Nobody gets around the filter.** Every name, code and save passes through that one program. The game doesn't know the database and has no key to it.
- **"Free" can't turn into a bill.** When a day's part is used up, it stops until midnight UTC. When the storage is full, nothing new is kept until something is deleted or we pay. The game plays on offline and catches up later.
- **It can be left again.** The program is ordinary JavaScript, what runs it is [open](https://github.com/cloudflare/workerd) (Apache 2.0), and the database [comes out as SQL](https://developers.cloudflare.com/d1/best-practices/import-export-data/).
- **The web game can live in the same place:** delivering its files is [free and unlimited](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/).

| | Cloudflare | Supabase |
|---|---|---|
| Free part | [100,000 requests](https://developers.cloudflare.com/workers/platform/pricing/) and [100,000 written rows](https://developers.cloudflare.com/d1/platform/pricing/) a day; [500 MB a database, 5 GB in all](https://developers.cloudflare.com/d1/platform/limits/) | [500 MB, 5 GB of downloads a month](https://supabase.com/pricing) |
| Free part used up | requests and rows: errors until midnight UTC; storage: [nothing new until something is deleted](https://developers.cloudflare.com/d1/platform/pricing/) | [a grace period, then everything is refused](https://supabase.com/docs/guides/platform/billing-faq) |
| Nobody plays for a week | nothing happens | [**the project is paused**](https://supabase.com/docs/guides/platform/free-project-pausing) until someone wakes it by hand |
| First paid step | $5 a month | $25 a month |
| Upper limit for the bill | [for requests, roughly; not for the database](https://developers.cloudflare.com/workers/platform/spend-management/) | [yes, on by default](https://supabase.com/docs/guides/platform/spend-cap), but not for the machine |
| Logs by itself | see below | [address, browser, country and city](https://supabase.com/docs/guides/observability/log-field-reference), 1 day (paid: 7); no switch found |
| Can stay in the EU | the database [yes, chosen once](https://developers.cloudflare.com/d1/configuration/data-location/); the program runs anywhere | [yes](https://supabase.com/docs/guides/platform/regions) |
| Leaving | easy | easy: plain Postgres, and all of it is open |

**What Cloudflare records by itself**

- [Each request](https://developers.cloudflare.com/workers/observability/logs/workers-logs/) with address, browser and headers, for 7 days. Our first version turns it off.
- [Visitors that the flood rule stops](https://developers.cloudflare.com/waf/analytics/security-events/), with their address, up to 31 days. No switch found.
- [How fast pages load](https://developers.cloudflare.com/speed/observatory/rum-beacon/), on by default for free domains, except for visitors from Europe. It says that it stores no addresses. We turn it off on the first day.

**Who can see what.** With both, the company that runs the machines could technically read what is stored, and sees the internet address of every player. The author, or whoever has the login, can read the database. So as little as possible goes into it. Cloudflare's [privacy policy](https://www.cloudflare.com/privacypolicy/) names no time after which its own records of addresses go.

## What it costs as players grow

The prices are facts, the use is a **guess**: a daily player makes 10 requests and writes 10 rows, there are 10 accounts for each daily player, and an account takes 20 KB (two saves with six pets, measured).

| Players a day | Cloudflare | Supabase |
|---|---|---|
| 2,500 (25,000 accounts) | $0 | $0 |
| 10,000 | $5 | $25 |
| 100,000 | $23 | $30 to $130 |
| 1,000,000 | $510 | $210 to $510 |

- The free 2,500 come from the 500 MB of one database. A paid one holds 10 GB, about 500,000 accounts; more need a second one.
- Supabase's ranges are guesses at [how big a machine](https://supabase.com/docs/guides/platform/compute-and-disk) it takes. At a million players a day it may be the cheaper one, so the price doesn't decide.

## What speaks against it

- **"Deleted at once" isn't quite true.** D1 keeps [every state of the last 7 days](https://developers.cloudflare.com/d1/reference/time-travel/) (paid: 30), and that can't be turned off. And when a day's part is used up, deleting has to wait until midnight UTC as well; the game says so.
- **One person can use up a day's free part:** 12 requests in 10 seconds, all day long, are enough, and the [free flood rule](https://developers.cloudflare.com/waf/rate-limiting-rules/) looks only at 10 seconds. Then nobody's devices are in step until midnight UTC. Storage wouldn't come back by itself, hence the [two limits for saves](../technical/accounts.md#saves).
- **The free part could shrink.**

**So that we can leave:** the game talks to an address of our own, such as `api.fuzzbury.com`, so [the domain](https://github.com/acemagex/Fuzzbury/issues/8) comes before the first version that goes online. All use of the database sits in one file of `cloud/`. No sign-in service, no other special service.

## Also looked at

- **Firebase:** the filter needs [the paid plan](https://firebase.google.com/docs/functions/quotas) and a payment card, the bill has [no upper limit](https://firebase.google.com/docs/projects/billing/avoid-surprise-bills), and its own kind of database is hard to leave.
- **A server of our own** costs money from the first day ([from €5.49 a month](https://www.hetzner.com/cloud/)), and we would have to keep it safe and awake.
- **PlayFab,** made for games: its [free mode ends at 1,000 players](https://developer.microsoft.com/en-us/games/products/playfab/pricing), and it is built to record what players do.

## To be checked before release

By someone who knows the law, with the two questions at the top and [the device label](../technical/device-label.md):

- **The contract with Cloudflare.** The US wants [written assurances](https://www.law.cornell.edu/cfr/text/16/312.8), Europe [a contract](https://gdpr-info.eu/art-28-gdpr/). Cloudflare has [one](https://www.cloudflare.com/cloudflare-customer-dpa/) that its terms include; they say nothing about children's data.
- The mark "a parent decides" tells us that a child may be playing. What follows from knowing it?
- The US rule is for services run ["for commercial purposes"](https://www.law.cornell.edu/cfr/text/16/312.2). Is a free game with a voluntary payment one?
- Is the game "directed to children", for which the same rule looks at animated characters too? If they are its main audience, our age check may not be enough.
- Are 7 or 30 days of backups fine for a child's deleted account?
- Cloudflare's privacy policy says its services aren't meant for people under 18. This seems to mean its own customers; no rule against games for children was found.

## Think again when

the free part ends or changes, a month costs more than $25, the checks above say no, or the first test shows that a step takes longer than the [10 milliseconds](https://developers.cloudflare.com/workers/platform/limits/) of computing the free plan allows.
