## Result
With a shield equipped, the heal drinks from the sword hand; the shield stays at the side. Without a shield it still drinks from the left hand, as before.

## Decisions
- **The sword hand drinks with a shield** (chosen in chat, from the renders of both options). With the shield hand drinking, the hand only reached the shoulder and the board swung out beside the head (over it, with the tower shield).
- **The blade hangs down and out from the hand** (`carry_wrist (15, 90, -60)`, my call from a 1,200-angle sweep plus renders). Unbent, it stood up behind the head. In the sweep it never comes closer than 57 cm to the head or torso, 36 cm to the legs, or 89 cm to the floor.
- **The stance's own action, not a new id** (my call): `StanceData.actions` swaps in a version that keeps the id `heal`. The flask count, the heal effect, its sound and the AI's heal punish all key on that id, so none of them changed. The same mechanism can serve other stance-specific actions later.
- The heal's wrist bend eases to the new rotation and holds while it fades, so it doesn't pop when the heal starts from a run or ends.

## Checked
- Renders of the full heal (every 0.15 s) for `dummy` (sword only: left hand), `player` (heater shield) and `paladin` (tower shield, longsword).
- The suite: ALL CHECKS PASSED (170/170, 6 smoke scenes), including the new `loadout_test.test_shield_stances_drink_with_the_sword_hand`.
- `just frame-data`: no diff.

## Not covered
- No flask prop: the drink is still a raised empty hand (its own ticket if wanted).
- Playtested 2026-12-14: "ok for the animation" (told in chat). The playtest found MEL-xzyt (an enemy killed through its block stood there dead), fixed separately.
