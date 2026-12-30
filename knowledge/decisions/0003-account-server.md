---
title: 0003 Account Server
summary: Accounts, the name filter and friend requests run in a small program of our own at Cloudflare; Supabase is the runner-up.
kind: decision
status: draft
updated: 2026-12-30
---

# 0003 Account server

**Recommendation.** One small program of our own on [Cloudflare Workers](https://developers.cloudflare.com/workers/), with its database D1. Free up to a few thousand players a day, then from $5 a month. The runner-up is [Supabase](https://supabase.com/pricing).

What the program does is in [Accounts](../technical/accounts.md). All prices and rules were read on 2026-12-30 in the providers' own pages. Nothing has been tried yet.

**Why**

- **Nobody gets around the filter.** Every name, code and save passes through that one program. The game doesn't know the database and has no key to it.
- **"Free" can't turn into a bill.** When a day's free part is used up, it stops until midnight UTC. The game plays on offline and catches up later.
- **It can be left again.** The program is ordinary JavaScript, what runs it is [open](https://github.com/cloudflare/workerd) (Apache 2.0), and the database [comes out as SQL](https://developers.cloudflare.com/d1/best-practices/import-export-data/).
- **The web game can live in the same place:** delivering its files is [free and unlimited](https://developers.cloudflare.com/workers/static-assets/billing-and-limitations/).

## The three compared

| | Cloudflare | Supabase | Firebase |
|---|---|---|---|
| Free part | [100,000 requests](https://developers.cloudflare.com/workers/platform/pricing/) and [100,000 written rows](https://developers.cloudflare.com/d1/platform/pricing/) a day; [500 MB a database, 5 GB in all](https://developers.cloudflare.com/d1/platform/limits/) | [500 MB, 5 GB of downloads a month](https://supabase.com/pricing) | [20,000 writes and 50,000 reads a day, 1 GB](https://firebase.google.com/pricing) |
| Runs the filter for free | yes | yes, inside the database | **no:** [server code needs the paid plan](https://firebase.google.com/docs/functions/quotas) and a payment card |
| Free part used up | errors until midnight UTC, no bill | [a grace period, then everything is refused](https://supabase.com/docs/guides/platform/billing-faq) | that product stops; on the paid plan it costs |
| Nobody plays for a week | nothing happens | [**the project is paused**](https://supabase.com/docs/guides/platform/free-project-pausing) until someone wakes it by hand | nothing found |
| First paid step | $5 a month | $25 a month | by use |
| Upper limit for the bill | [for requests, roughly; not for the database](https://developers.cloudflare.com/workers/platform/spend-management/) | [yes, on by default](https://supabase.com/docs/guides/platform/spend-cap), but not for the machine | [only warnings](https://firebase.google.com/docs/projects/billing/avoid-surprise-bills) for the database |
| Logs by itself | [address, browser and headers of each request, 7 days](https://developers.cloudflare.com/workers/observability/logs/workers-logs/); **can be turned off** | [address, browser, country and city](https://supabase.com/docs/guides/observability/log-field-reference), 1 day (paid: 7); no switch found | [addresses, for a while](https://firebase.google.com/support/privacy); its own sign-in keeps them for weeks |
| Can stay in the EU | [yes, chosen once](https://developers.cloudflare.com/d1/configuration/data-location/) | [yes](https://supabase.com/docs/guides/platform/regions) | the database yes, its sign-in no |
| Leaving | easy | easy: plain Postgres, and all of it is open | hard: its own kind of database, and [export needs the paid plan](https://firebase.google.com/docs/firestore/manage-data/export-import) |

**Who can see what.** With all three, the company that runs the machines could technically read what is stored, and sees the internet address of every player. The author, or whoever has the login, can read the database. That is why as little as possible goes into it. Cloudflare's [privacy policy](https://www.cloudflare.com/privacypolicy/) names no time after which its own records of addresses go.

## What it costs as players grow

The prices are facts, the use is a **guess**: a daily player makes 10 requests and writes 10 rows, there are 10 accounts for each daily player, and an account takes 20 KB.

| Players a day | Cloudflare | Supabase | Firebase |
|---|---|---|---|
| 2,500 (25,000 accounts) | $0 | $0 | under $1 |
| 10,000 | $5 | $25 | $4 to $7 |
| 100,000 | $23 | $30 to $130 | $60 to $130 |
| 1,000,000 | $510 | $210 to $510 | $600 to $1,300 |

- The free 2,500 come from the 500 MB one database may hold. Spread over several, Cloudflare's free part reaches about 10,000. A paid database holds 10 GB, about 500,000 accounts; more need a second one.
- The ranges are guesses at how big a machine ([Supabase](https://supabase.com/docs/guides/platform/compute-and-disk)) or how much computing time ([Firebase](https://cloud.google.com/run/pricing)) it takes. Supabase's logs may come on top.
- So the price doesn't decide. At a million players a day Supabase may even be cheaper.

## What to do so that we can leave

1. **The game talks to an address of our own,** such as `api.fuzzbury.com`, never to Cloudflare's. Then the server can move without a new version on every device. So [the domain](https://github.com/acemagex/Fuzzbury/issues/8) has to be bought before the first version that goes online.
2. All use of the database sits in one file of `cloud/`.
3. No sign-in service, no other special service of the provider.

## What speaks against it

- **"Deleted at once" isn't quite true.** D1 keeps [every state of the last 7 days](https://developers.cloudflare.com/d1/reference/time-travel/) (paid: 30), and that can't be turned off. A deleted account is gone from the game at once, and from these backups after that time.
- **Someone who floods us** can use up a day's free part. Then nobody's devices are in step until midnight UTC. No pet is lost.
- **The free part could shrink.** That is a reason for the three rules above.
- Its logs are on in every new program. Turning them off belongs in its first version.

## Also looked at

- **A server of our own** costs money from the first day ([from €5.49 a month](https://www.hetzner.com/cloud/)), and we would have to keep it safe and awake.
- **PlayFab,** made for games: its [free mode ends at 1,000 players](https://developer.microsoft.com/en-us/games/products/playfab/pricing), and it is built to record what players do.

## The author decides

1. **Cloudflare?** If yes, the author opens the account there; no agent may.
2. **May a friend request show the name of the one who asks,** before it is accepted? Proposed: yes, or nobody knows whom they accept. So far only accepted friends see a name.
3. **When does an account go that nobody uses?** Proposed: after two years. The pets on the player's own devices stay. Keeping a child's data for ever is [forbidden in the US](https://www.ecfr.gov/current/title-16/chapter-I/subchapter-C/part-312/section-312.10).
4. **Are 7 days fine** until a deleted account is out of the backups too? Proposed: yes, and the privacy page says so.

## To be checked before release

By someone who knows the law, with [what is said about the device label](../technical/accounts.md):

- Are 7 or 30 days of backups fine for a child's deleted account?
- Cloudflare's privacy policy says its services aren't meant for people under 18. This seems to mean its own customers, and its [terms](https://www.cloudflare.com/terms/) hold no rule against games for children. No such rule was found at [Supabase](https://supabase.com/terms) or in [Google Cloud's terms](https://cloud.google.com/terms) either.

## Think again when

the free part ends or changes, a month costs more than $25, the check above says no, or the first test shows that a step takes longer than the [10 milliseconds](https://developers.cloudflare.com/workers/platform/limits/) of computing the free plan allows.
