---
id: MEL-wkhx

title: Get-up turn slides on the floor

status: done
closed: 2026-12-13T21:08:16Z
status_changed: 2026-12-13T21:08:16Z

theme:

release:

created: 2026-12-12T18:15:35Z

blocks: []

related: []

parent:

rank:

assignee: agent:claude for Boyd
---

# Description

## Why
Enemies turn to face the player while getting up (`HollowAIData.wake_turn`, 480°/s from the start of the get-up, `Hollow._reacting`). It is what stops the charged heavy looping them from behind, but in the 2026-12-12 playtest it reads as the body sliding round on the floor: the get-up clip plays straight while the whole body yaws about the pelvis.

## What
Make the turn read as part of the get-up. Options: get-up clips that turn (a mirrored or spliced "get up turning" pose in `tools/make_poses.gd`, one for each side), a turn that waits for the kneel and then a pivot step on the feet, or a face-down knockdown when hit from behind with a get-up that ends facing back. Keep the timing the smoke test checks (`_smoke_getups`: floored from behind, it stands facing the player and the loop from behind re-floors no more than from the front).

## Done when
The turn doesn't look like sliding in a playtest, and `arena.tscn -- --smoke --only=gear` still passes.
