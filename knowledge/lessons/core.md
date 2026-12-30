---
title: Core Lessons
summary: The few lessons that hold for all work here; every session loads them.
kind: reference
status: active
updated: 2026-12-30
load: always
---

# Core lessons

- A pipe hides whether a command failed: `check | tail` always looks fine. Read the exit code first. (from the modpack, 2026-11)
- A search that finds nothing proves nothing until the same search finds something you know is there. (from the Hardspace mod, 2026-12-28)
- Send `git commit` and `git push` each on their own: chained with other commands they get refused. (from the modpack, 2026-12-23)
- Start any run here that takes longer than a few seconds, tests and browser trials too, with `ws pc quiet --wait 15 && <the run>`, in Bash and in the background. It waits up to 15 minutes while another project measures, which even one busy processor core can spoil. If it ends with 75, the PC is still taken and nothing ran. For a run of more than a minute on several cores, read its line first: "keep it short" means that somebody waits for the whole PC, and may get it a moment later. Then let them go first. (2026-12-30)
