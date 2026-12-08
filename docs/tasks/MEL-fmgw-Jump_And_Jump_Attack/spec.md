# Jump and jump attacks: spec

Every value is a starting value: it goes in `data/` (`PlayerTuning` "Jump" group, `data/actions/jump_*.tres`) and is tuned live in F4.

## 1. Rules (Elden Ring as the model)

- **Jump** (pad A, keyboard C: see question): from locomotion (standing, walking, running, sprinting) and when a buffered press fires at the end of an action. Not from guard, heal, swaps or reactions. Costs `jump_stamina` 10; refused at 0 stamina (input bar: REFUSED "no stamina").
- **Arc:** fixed height and air time on flat ground: `jump_height` 0.8 m, `jump_air_time` 0.75 s. Gravity and launch speed come from them during the jump (g = 8h/T² ≈ 11.4 m/s², v0 = 4h/T ≈ 4.3 m/s), so the two numbers tune it directly. Walking off an edge uses the normal `gravity` (20).
- **Horizontal:** the entry ground velocity is kept (standing jump in place, running jump ~3 m, sprint jump ~4.5 m: about twice as far as a run jump, as in Elden Ring). Air control is small: `air_control` 2 m/s² toward the stick, never above the entry speed or `run_speed` (whichever is higher). The facing is fixed in the air except for jump attacks locked on (below).
- **No i-frames.** A jump is not an evade: our enemies have no low sweeps, so Elden Ring's "jump frames" don't apply yet.
- **Not in the air:** roll, guard, heal, swap, sprint. Presses for them are buffered as usual and fire after the landing if still fresh.
- **Landing:** `jump_land`: 0.35 s recovery (`Jump_Land` from its compression), CANCEL_TO_MOVE from 0.15 s, CANCEL_TO_ROLL from 0.1 s, attacks from 0.15 s (as `light_a` / `heavy_a`). Longer falls (> 1.5 m) use a longer land (0.6 s); no fall damage.
- **Falling off an edge:** leaving the floor for more than `coyote_time` 0.1 s without a jump starts the same airborne state (fall loop, then land). A jump press within the coyote time still jumps.
- **Hit in the air:** any hit while airborne drops the player into the `knockdown` on landing (the hit's damage applies at once); blocks are impossible in the air.

## 2. Jump attacks

- A light or heavy press while airborne, from 0.1 s after takeoff until 0.15 m above the ground, starts `jump_light` / `jump_heavy`. One attack per jump.
- **The strike meets the ground.** The attack plays its wind-up, then holds at `hang_at` (the clip slowed to 0.1×, like the CHARGE window) until the predicted time to land (a ground ray + the current vertical speed) equals the time left to its hit, so the hitbox opens just before touchdown whatever the height. Pressed late, the hold is skipped and the swing speeds up (up to 1.5×) to land in time.
- **On landing** the attack plays its landing part (recovery) from the ground.

| | `jump_light` | `jump_heavy` |
|---|---|---|
| Clip | `ual2/Sword_Aerial_A` → `_Rec` (in air, 0.40 + 0.43 s) | `ual2/Sword_GroundPound` from its fall (root drops 2.2 m by 0.33 s; we drive height ourselves) |
| Damage | 16 | 42 |
| Stance | 15 | 30 (= charged heavy) |
| Stamina | 18 | 32 |
| Tier / reaction | light (flinch) | heavy (stagger; see question on knockdown) |
| Hyperarmor | none | from the hang to the end of the hit |
| Recovery after landing | 0.45 s, roll from 0.3 s | 0.75 s, roll from 0.55 s |
| Chains into | nothing (next press is `light_a`) | nothing |

- **Locked on:** a jump attack turns toward the target at 360°/s until the hit and steers toward it at up to `jump_attack_steer` 2 m/s² (aim assist, no warp).
- **Enemies:** a jump or jump attack is a loud action (heard 10 m, like rolls and attacks) and counts as an attack start for the hollow's / knight's guard chance. A blocked jump heavy costs the blocker as a heavy; it can break the knight's guard on stance.
- Critical checks (riposte / backstab) don't run from the air.

## 3. Animation

- Clip candidates (measured, root tracks in place unless noted):
  - Takeoff: UAL1 `Jump_Start` 1.33 s (crouch lowest at 0.37 s) or UAL2 `NinjaJump_Start` 0.97 s (lowest at 0.20 s). Played from just after the crouch so the feet leave the ground within 0.1 s of the press (Souls jumps are instant).
  - Air: UAL1 `Jump` (2.5 s loop) or UAL2 `NinjaJump_Idle` (2.0 s).
  - Land: UAL1 `Jump_Land` / UAL2 `NinjaJump_Land` (1.27 s, deepest at 0.23 s).
  - Attacks: `Sword_Aerial_A` (+Rec), `_B`, `Sword_GroundPound`.
- The set is chosen by rendering both with `anim_viewer --shots` (the sword and shield held; check the shield arm and grip layers stay right in the air).
- Takeoff → air → land are action clips (the A/B slots); the stance layers (arm, grip, tuck) stay on.
- Foot IK: `foot_ik` 0 on takeoff and air (it already fades out after 0.15 s airborne), back on during the land.
- Head look-at: off in the air.

## 4. Code

- `Player`: a new `State.AIR` (vertical velocity, air control, coyote time, landing detection), jump press routing, airborne hit → knockdown on landing.
- `ActionRules.pick`: a jump press in LOCO; light / heavy in AIR → jump attacks; everything else buffered.
- `ActionData`: `hang_at` (action time of the hold), `hang_speed` 0.1, `air` (the action runs airborne: no root motion, the player's air motion applies).
- `PlayerTuning` "Jump": `jump_height`, `jump_air_time`, `air_control`, `jump_stamina`, `coyote_time`, `jump_attack_steer`, `long_fall_height`.
- Input map: `jump` (pad A, keyboard C) in `tools/setup_input_map.gd`; `InputHistory` glyphs.
- F1: AIR state, height above ground, vertical speed, predicted time to land, the hang.
- Sound and effects: takeoff (cloth + step), landing (`footstep` ×2 + dust), jump heavy impact (`hit_heavy` + a dust ring like a body fall).

## 5. Smoke (`arena.tscn -- --smoke`, `_smoke_jump`)

- Standing jump: apex 0.8 m ± 5%, air time 0.75 s ± 5%, lands where it started (< 0.1 m).
- Running and sprint jumps: distances within 10% of entry speed × air time; facing unchanged.
- A jump without stamina is refused; roll / guard / heal pressed in the air fire after the landing (buffer still fresh) or expire.
- `jump_light` pressed at the apex and right after takeoff both hit the dummy within 0.1 s of touchdown; damage 16, stance 15.
- `jump_heavy` hits for 42 / 30 stance and staggers the dummy.
- Walking off the top of the stairs' side (or a test ledge): fall loop, land; a jump in the coyote time still jumps.
- Hit in the air by the attacking dummy: knockdown on landing.
- Foot IK weight 0 in the air, back to 1 after landing.

## 6. Out of scope

Fall damage, ledge grabs and climbing, double jump, enemies that jump, plunging attacks from ledges (later: a ticket of its own), jump guard counters.
