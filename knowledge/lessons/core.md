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
- Put this in front of any run here that takes longer than a few seconds, tests and browser trials too, in the same Bash line and in the background: `while node D:/Programming/Workshop/tools/ws.js pc | grep -q "whole by pid"; do sleep 15; done;`. It waits while another project measures, which even one busy processor core can spoil. (2026-12-30)
