---
id: MEL-emhh

title: 'Trial of Arms: arena ladder, Favor, stats and loot'

status: backlog
closed:
status_changed: 2026-12-13T20:30:17Z

theme:

release:

created: 2026-12-13T20:30:17Z

blocks: []

related: []

parent:

rank: 655360
---

# Description

## Why
The combat core is done (moveset, three enemies with real AI, gear, armor), but there is no game: no goal, no end, no progress. The arena respawns you at the start forever.

## What
Spec: `docs/design/10-trial-spec.md`. A ladder of six rounds in a generated Roman colosseum, ending with the paladin as a boss. Defeated enemies give **Favor**. Between rounds the player rests: spends Favor on **Grit** (HP), **Wind** (stamina and equip capacity) and **Might** (weapon damage × the weapon's scaling), picks one of up to three spoils, and changes gear in the armory. The player starts as a gladiator (sword, no armor). Death ends the run, and there is no save. Four phases:
- A: the colosseum and the trial scene
- B: the ladder, Favor and the flow (title, pause, results, boss bar)
- C: the stats
- D: loot and the armory

## Done when
The spec's decisions (§12) are agreed, the four phases are built with their playtests, a full run can be won and lost, and `arena.tscn` and its smoke run are unchanged.
