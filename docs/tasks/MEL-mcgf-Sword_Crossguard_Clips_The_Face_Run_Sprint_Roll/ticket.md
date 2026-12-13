---
id: MEL-mcgf

title: 'Sword crossguard clips the face (run, sprint, roll)'

status: done
closed: 2026-12-13T22:50:25Z
status_changed: 2026-12-13T22:50:25Z

theme:

release:

created: 2026-12-08T11:45:04Z

blocks: []

related: []

parent:

rank:

assignee: agent:claude for Boyd
---

# Description

## Problem
Since Playtest 1/2: the right-arm swing in the jog / sprint, and the dive roll, bring the sword hand to the head; the crossguard goes through the face.

## Options
- less right-arm swing in our soft jog (`tools/blender/soften_jog.py --arms`), plus a soft sprint;
- a per-clip arm / hand offset, or a reach limit (IK) while armed;
- a sword-carry pose layered over locomotion.

## Done when
No visible face clipping in run, sprint and roll (`anim_viewer --shots` checked).
