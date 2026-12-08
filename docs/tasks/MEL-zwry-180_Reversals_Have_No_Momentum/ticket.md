---
id: MEL-zwry

title: '180° reversals have no momentum'

status: backlog
closed:
status_changed: 2026-12-08T11:45:04Z

theme:

release:

created: 2026-12-08T11:45:04Z

blocks: []

related: []

parent:

rank: 589824
---

# Description

## Problem
Playtest 2: jogging, the body spins round while velocity brakes through zero in 0.1 s. Sprinting, a straight 180 (keyboard) passes through neutral and skids, but a 170° pad flick skips the skid.

## Expected
A reversal action (plant, shift weight, push off) triggered by the angle between stick and velocity (> 135° at jog speed or above), so 170° and 180° behave the same. Clip candidates: the start of `Sprint_Exit` into `Turn180_L/R` (needs `clip_start` / speed and a cancel-to-move window), or a custom pivot. A BRAKE action with a facing flip partway.

## Done when
Reversals at jog and sprint have a visible plant and push-off, same for pad and keyboard.
