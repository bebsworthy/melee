---
id: MEL-xzyt

title: A blocked hit whose chip damage kills leaves the enemy standing dead

status: done
closed: 2026-12-14T06:14:08Z
status_changed: 2026-12-14T06:14:08Z

theme:

release:

created: 2026-12-14T00:38:51Z

blocks: []

related: [MEL-dmkc]

parent:

rank:

assignee: agent:claude for Boyd
---

# Description

## Problem
Seen in the MEL-dmkc playtest (2026-12-14). A hollow at 3 HP blocked a heavy with its sword. The 3 chip damage through the guard took it to 0 HP, and it stayed standing in its guard pose: the AI went DEAD and the label read "DOWN", but no death played and it never respawned. Its stance (9 then, refilled to 50 later) had nothing to do with it.

## Cause
`Hollow._block` takes the chip damage, then plays a block (or a guard break) whatever the HP. Only `TrainingDummy.take_hit`, on a hit past the guard, played the death.

## Done when
A blocked hit that kills plays the death and the respawn.
