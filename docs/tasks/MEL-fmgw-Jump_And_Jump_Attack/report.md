## Result
The player jumps (C / pad A) and attacks in the air, and falls off edges.

- `jump`: a 0.8 m, 0.75 s ballistic arc. Horizontal speed is kept from the run or sprint (run jump ≈ 3.2 m, sprint jump ≈ 5.4 m), with a little air steering (`air_control`). Costs 10 stamina; with none, no jump.
- In the air, light → `jump_light` (Aerial_A, 16 dmg) and heavy → `jump_heavy` (GroundPound, 42 dmg, tier 1: staggers, no knockdown). Their clock holds the wind-up pose from `hang_at` until the strike, played at 1×, ends at touchdown; late ones speed up to 1.5×. The strike lands within ±0.1 s of touchdown from the apex or just after takeoff.
- Other presses in the air (roll, heal…) wait in the buffer and fire after landing.
- Walking off an edge: 0.1 s coyote time (a jump still works), then a fall (state AIR, `ual1/Jump` loop). Landing plays `jump_land`, or `jump_land_long` above 1.5 m, with a heavier sound and dust.
- A hit in the air jolts, then knocks down on landing.
- F1 shows an air line (height, time to land, hang rate).

## Decisions
### Hold-then-strike hang, not a slowed whole swing
The first version spread the slowdown over the strike, so an early press struck 0.2 s before landing. The clip now holds its wind-up at 0.1× until the strike at full speed would end on touchdown. Undo cost: low (`JumpMath.hang_rate`). Source: my call.

### Exact parabola
Gravity is applied half before and half after `move_and_slide`, so the apex is the tuned height (was 0.70 for 0.80). Source: my call.

### Fall height from the floor last stood on
A fall's drop is measured from that floor, not from where the coyote time ran out (was 1.82 for a 2 m ledge, now 1.93). Source: my call.

### Keyboard C, heavy staggers only, fall state included
Source: q-4jnw5ax, q-z5p6yvz, q-z269y0g (your answers).

## Left out
- Fall damage, and the enemies jumping.
- A jump-specific camera (the rig follows as it does now).
- Plunging attacks off ledges (the jump attacks work off a ledge, but no bonus).

## Checked
- `arena.tscn -- --smoke` `_smoke_jump`: apex 0.80 m, air 0.77 s, run 3.22 m, sprint 5.37 m, jump_light at the apex / early −0.07 s, jump_heavy −0.02 s, ledge fall 1.93 m, coyote jump, roll buffered through landing, no-stamina refusal, hit in the air → knockdown, IK off in the air and back after.
- Unit tests: `jump_math_test.gd`, `action_rules_test.gd`.
- Playtest (2026-12-08): feels good, no tuning asked.
