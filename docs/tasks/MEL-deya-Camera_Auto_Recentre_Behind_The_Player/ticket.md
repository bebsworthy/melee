---
id: MEL-deya

title: Camera auto-recentre behind the player

status: done
closed: 2026-12-13T20:00:44Z
status_changed: 2026-12-13T20:00:44Z

theme:

release:

created: 2026-12-08T11:44:51Z

blocks: []

related: []

parent:

rank:

assignee: agent:claude for Boyd
---

# Description

## Why
Carried over since Playtest 1: the free camera never drifts back behind the player when running, so the right stick does all the work.

## What
After a short delay without camera input, while moving, ease the yaw toward the run direction (rate and delay in `camera_tuning`).

## Done when
Running in a curve, the camera settles behind without fighting the stick; values tunable in F4.
