---
id: MEL-efyg

title: Backstep needs a real hop animation

status: backlog
closed:
status_changed: 2026-12-08T11:45:04Z

theme:

release:

created: 2026-12-08T11:45:04Z

blocks: []

related: []

parent:

rank: 524288
---

# Description

## Problem
Playtest 2: the backstep is one stride of `ual1/Jog_Bwd`; it reads as a jog, not an evade.

## Expected
A short hop back (~0.45 s, ~1.5 m), weight low, guard up, landing ready to act. No UAL clip fits; author it in Blender (key it on the UAL rig, or edit `Dodge_Left/Right` or the start of `Roll`) into the `custom` library and point `data/actions/backstep.tres` at it.

## Done when
The backstep looks like an evade and its timings (i-frames, attack window) still hold.
