---
id: MEL-dmkc

title: No heal animation when holding the shield

status: done
closed: 2026-12-14T06:14:09Z
status_changed: 2026-12-14T06:14:09Z

theme:

release:

created: 2026-12-08T11:45:04Z

blocks: []

related: [MEL-xzyt]

parent:

rank:

assignee: agent:claude for Boyd
---

# Description

## Problem
Seen in Playtest 12b (2026-12-07). `heal` plays `ual2/Consume`, which drinks with the left hand; in the `sword_shield` stance the arm and grip layers hold the left arm (relaxed at the side, fist on the shield grip), so the drink doesn't show.

## Expected
A visible drink with the shield equipped.

## Options
- a stance-specific heal (`StanceData` actions);
- `ClipMirror` to drink with the right hand (the sword is in it);
- `heal.arm_hold` 0 plus a grip release so the shield hand drinks (the board crosses the face).

## Done when
Healing with the shield shows a drink that reads clearly.
