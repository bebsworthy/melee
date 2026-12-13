## Result
Floored from behind, an enemy no longer spins round lying on the floor. The blow turns it toward you as it falls (about 0.2 s, in the air), it falls away from you, and it lands on its back facing you. Before, it fell backward *into* you and then turned 180° flat on its back. Any turn left over (you walked round it, or after a backstab's fall) waits until it is crouched, so it turns as it stands up.

## Decisions
### Turn during the fall, not a turning get-up clip
The ticket's options were turning get-up clips (spliced poses), a delayed pivot step, or a face-down knockdown. A spin while knocked off its feet reads as the hit turning it, works with every get-up clip (KipUp, LayToIdle) and needs no new animation. It also fixed the backward fall into the attacker. Undo cost: low (`fall_turn` 0). Source: my call.

### The crouch test is the pelvis height, not a time
Each get-up clip reaches a crouch at a different time; a 0.5 m pelvis height means "off the floor" for all of them, and for the backstab get-up. Undo cost: low (`wake_turn_height` 0). Source: my call.

## Left out
- When you walk round it while it's down, the turn is still a pivot of the whole body (now while crouching or standing), not a stepping turn.

## Checked
- Rendered from behind, before and after, for the paladin and the hollow (spin, fall, get-up), plus walked round and backstab cases.
- Gear smoke: `*_landed=0°`, no turn while low, standing 176–180° turned, re-floor counts unchanged (1–2 of 6). Full suite: 169/169, 6 smoke scenes.
- Playtest 2026-12-13 (4 min, 8 knockdowns across the three enemies): the get-up looks right, as the user confirmed in chat.
