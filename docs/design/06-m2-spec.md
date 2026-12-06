# M2 spec: context attacks, criticals, a real enemy, SFX/VFX, foot IK

Scope: everything on the plan's former "Later" list except jumping. Phases 7–12 of [03-implementation-plan.md](03-implementation-plan.md) build it in this order.
Sources: [research report](../research/Souls%20combat%20next%20features.md) and its [notes](../research/notes/Souls%20combat%20next%20features/). Section numbers below refer to the report's six topics.

Every value here is a **starting value**. It goes in `data/` (an `ActionData`, a tuning resource or a new resource) and is tuned live in F4. Each phase ends with a playtest log in `docs/playtests/`.

## 0. Ground rules

- **Port ratios, not seconds.** Our light hits at 0.15 s; Elden Ring's at 0.43 s. Copying Elden Ring's seconds would make every new attack feel slow. Keep its *ordering and deltas*:
  - A rolling attack is faster and weaker than light 1.
  - A running attack is a little slower and stronger.
  - A backstep attack is the slowest of the three.
- **Damage is anchored to the heavy.** Our heavy does 2.9× a light (35 vs 12); Elden Ring's does 1.25×. If crit multipliers were applied to the light, a backstab (28) would do less than a heavy (35).
  - So: riposte = 2.76 × heavy_a's damage ≈ 95; backstab = 1.84 × heavy_a's damage ≈ 65.
  - These ratios come from Elden Ring's 345 / 230 / 125 motion values (report §3).
- **Context attacks open the chain at light 2.** Running, rolling and backstep attacks, the guard counter and both heavies all send the next light to `light_b`. Stamina reaching 0 resets the chain to `light_a` (report §1).
- **One data model for both sides.** The enemy's attacks are `ActionData` run by `ActionRunner`, exactly like the player's and the dummy's.

### Shared primitives (built first, in Phase 7)

| Primitive | Where | What it does |
|---|---|---|
| `ActionData.attack_cancel_start/end` | new window `CANCEL_TO_ATTACK` | A light press in this window starts the action's `context_light` instead of waiting for the end |
| `ActionData.context_light`, `context_heavy` | new fields | The attack a press in this action turns into (e.g. roll → `roll_light`) |
| `ActionData.stance_damage` | new field | Stance (poise) damage dealt; see §3 |
| `ActionData.track_until`, `track_speed` | new fields | Enemy tracking: fast before `track_until`, none after (deg/s) |
| `ActionRules.pick` | extended | Routes by state: sprint → `run_light`; roll / backstep → context; guard-counter window → R2 only (see §1, §2) |
| `crit_open` | `TrainingDummy`, `Hollow` | One flag plus a timer, set by a deflect, a guard break or a stance break; read by the critical check |

## 1. Running, rolling and backstep attacks (Phase 7)

**Rules**
- **Running light:**
  - Trigger: R1 while sprinting at sprint speed. There is no minimum sprint time; hold-to-sprint already tells a sprint from a roll tap.
  - No grace (decided, as in Elden Ring): R1 must land while the sprint is held. `run_attack_grace` stays in the data at 0 so it can be tuned.
  - In the sprint-stop skid, R1 is a normal `light_a`.
  - Locked on, the sprint must head within 45° of the target (`run_attack_lock_cone`); a sprint round the target gives a normal light. The lock-on warp may shorten a running attack but never stretch it (Playtest 6: both felt cheesy).
- **Rolling light:** R1 pressed from the roll's `attack_cancel_start` (0.6 s) to its end. Earlier presses are buffered and fire at 0.6 s; that start is lifted straight from Elden Ring's medium roll (0.667 s of 0.7 s).
- **Backstep light:** R1 pressed from the backstep's attack cancel (0.3 s) to its end.
- **R2:** R2 out of a roll or backstep is a plain heavy; there is no rolling heavy.
- **Running heavy:** R2 while sprinting gives `run_heavy`. It's optional and can come last.
- **Chain:** after any context attack, R1 goes to `light_b`.

**Values** (new `data/actions/*.tres`)

| Action | Clip (sweep-checked) | Hit at | Roll cancel | Total | Damage | Stamina | Notes |
|---|---|---|---|---|---|---|---|
| `run_light` | `ual2/Sword_Dash` at ×1.1 (blade peak 0.30–0.37 s clip) | ~0.28 s | ~0.85 s | ~1.1 s | 13 (×1.05) | 19 | Root motion scaled to 1.4 m (2.5 m felt like a magic dash in Playtest 6). Lock-on warp applies |
| `roll_light` | `ual2/Sword_Regular_B` + `_Rec` from 0.10 at ×1.3 (peak 0.27 s; in place) | ~0.08 s | ~0.57 s | ~0.75 s | 11 (×0.9) | 12 | Never slower than `light_a` |
| `backstep_light` | `ual2/Sword_Regular_A` + `_Rec` at ×1.0 (peak 0.25 s; steps 1.2 m) | ~0.2 s | ~0.67 s | ~1.0 s | 11 (×0.9) | 12 | Closes the gap the backstep opened |
| `run_heavy` (optional) | `ual2/Sword_Heavy_A` + `_Rec` at ×1.0 | ~0.5 s | ~1.2 s | ~1.5 s | 38 | 32 | Hyperarmor like `heavy_a` |

Built with these clips: the `Sword_Regular_*` swings differ from the light chain's `Sword_Light_*`, so a context attack into `light_b` never repeats a swing. Pick the final clip starts and speeds with `anim_viewer -- --sweep=`. Measure travel with the action-smoke distance check.

**Tests**
- Unit (`ActionRules`):
  - Sprinting gives `run_light`.
  - R1 one tick after the sprint ends gives `light_a` (grace 0).
  - The skid gives `light_a`.
  - R1 inside the roll's attack window gives `roll_light`; before the window it is buffered.
  - R1 after a context attack gives `light_b`.
  - R2 from a roll gives `heavy_a`.
- Smoke: sprint, then light: `run_light` fires and hits the dummy. Roll toward the dummy, then light: `roll_light` hits. Backstep, then light: `backstep_light`.

**Playtest 6:** "Do roll → attack and sprint → attack feel like distinct, useful openers?"

## 2. Charged heavy and guard counter (Phase 8)

**Charged heavy** (as built: no separate `heavy_charge` action; `heavy_a` itself has a `CHARGE` window, 0.3–0.42 s at 0.2×, and swaps to `heavy_charged` at its end; a full charge hits at 0.93 s)
- R2 starts `heavy_charge`, a short windup: the start of `Sword_Heavy_C`. What happens next depends on when R2 is released:
  - before `charge_branch` (0.28 s): plays `heavy_a` unchanged, so a tapped heavy loses nothing.
  - between `charge_branch` and `charge_full` (0.8 s): resumes into `heavy_a`'s swing from the current pose.
  - after `charge_full`: commits to `heavy_charged`.
- While held, the windup plays at `charge_slow` (0.35×), so the raise visibly stretches. UAL has no charge loop, so this is faked; a small additive tremble is optional.
- Hyperarmor covers the whole charge. This is a decision (Elden Ring's straight swords have none) and lives in the `.tres`.

| Action | Hit at | Damage | Stance | Stamina | Source |
|---|---|---|---|---|---|
| `heavy_a` (uncharged) | 0.51 s | 35 | 10 | 30 | existing |
| `heavy_charged` | ~1.0–1.1 s from the press | 45 (×1.28) | 30 (×3) | 45 (×1.5) | ER ratios (report §2) |

**Guard counter**
- A BLOCKED or DEFLECTED result opens `gc_window` on the player: 0.6 s (tune 0.5–0.8). This value is unsourced in Elden Ring; the report gives only a forum estimate of about 1 s.
  - **Ruling:** a deflect opens it too, as Elden Ring's just-guard branch does.
- Inside the window, R2 plays `guard_counter`. R1 presses are normal lights (dropping them, as first built, felt like a broken button in Playtest 7).
- `guard_counter`: `ual2/Sword_Heavy_B` + `_Rec` at ×1.0, hit at ~0.40–0.45 s.
  - Damage 35 (= `heavy_a`), stance 30 (= charged), stamina 30 (= `heavy_a`).
  - Next R1 goes to `light_b`.

**Stance on the dummy** (needed here so charged heavies and counters mean something):
- `TrainingDummy.stance_max` 50 (built: 35 after Playtest 7; at 50 the 200-HP dummy usually died before its stance broke).
- Regen 13/s after a delay of stance_max ÷ 13 (3.8 s).
- At 0: stance break. It plays `Idle_Shield_Break` for `stance_break_time` (2.5 s) and sets `crit_open`.
- Elden Ring range for normal enemies: 15–65 (report §4).
- Stance damage per attack: light 5, heavy 10, charged heavy 30, guard counter 30, running light 5, rolling light 5.
- Heavies stagger a standing enemy instead of knocking it down; only the charged heavy (`ActionData.knockdown`) knocks down (Playtest 7). Knocked-down enemies take no stance damage, so a knockdown on every heavy made stance irrelevant.

**Tests**
- Unit: a `ChargeRule` / `ActionRules` helper gives tap → `heavy_a`, release mid-window → `heavy_a` resumed, hold → `heavy_charged`. Guard-counter routing drops R1.
- Smoke:
  - A tap heavy still hits at 0.51 s.
  - A held heavy deals 45 at ~1.05 s.
  - Block the dummy's light, then R2: a guard counter lands and the stance drops by 30.
  - Five heavies break the dummy's stance.

**Playtest 7:** "Is the charge worth its risk? Does the guard counter make blocking feel offensive?"

## 3. Riposte and backstab (Phase 9)

**Openers** set `crit_open` on the victim for a duration:
- deflect: 1.0 s (the existing stagger)
- guard break: 1.0 s (dummies and the enemy)
- stance break: 2.5 s

While open, normal hits deal +40% damage (Dark Souls 1's parry bonus).

**Checks** (`data/tuning/crit_tuning.tres`):

| Rule | Riposte | Backstab |
|---|---|---|
| Needs | `crit_open` | Victim not in an attack's tracking phase (its back is honestly exposed); `crit_open` not needed |
| Range (centre to centre) | ≤ 2.0 m | ≤ 1.5 m |
| Angle | Player within ±50° of the victim's front; player facing the victim within ±45° | Player within ±60° of the victim's back (DS1 measured); player facing the victim within ±45° |
| Height band | ±0.5 m | ±0.5 m |
| Line of sight | Sphere cast (r 0.2 m) clear between chests | same |
| Damage | ~95 (2.76 × heavy_a) | ~65 (1.84 × heavy_a) |

**Trigger and sequence**
- R1 when a check passes plays the critical instead of a light. The victim's facing is checked live every tick; the DS1 quirk of checking it from the start of the animation is not copied.
- Sequence:
  1. Both actors enter a `crit_lock`. Character collision between them goes off, and both are invulnerable.
  2. The attacker is lerped to `victim × sync_offset` (position and yaw) over 0.15 s.
  3. The attacker's `riposte` / `backstab` action and the victim's `crit_victim` reaction start on the same tick.
  4. Damage applies at the stab's hit time.
  5. The victim stays invulnerable until its get-up starts.
  6. A riposte resets the victim's stance.
- Clips:
  - Attacker: `ual1/Sword_Attack_Standing` (in-place stab, blade peak 0.40 s) for both, with a hold and slower recovery for weight. Backstab could later use `ual1/Sword_Attack`.
  - Victim: `Hit_Knockback` → `KipUp` (existing). For a backstab, the victim plays a forward fall: `Death02`'s fall, held, then `KipUp`.
  - *Built:* `Death02` ends face down, so the backstab victim gets up with `ual1/Crawl_Exit` (prone → standing) instead of `KipUp`. The riposte victim holds `Hit_Stomach` at 0.5× until the stab lands, then `Hit_Knockback` → `KipUp`. Playtest 8: both attacker clips are now the `ual2/Sword_Light_D` chest thrust (the downward stab read as a normal slash); the backstab victim stands until the hit, and its get-up is aligned on the pelvis.

**Readability**
- No in-game prompt (decided, as in the Souls games): the victim's stagger and posture are the only cues.
- Debug only: the F1 line shows `crit_open` time left, distance and angle against the thresholds.

**Tests**
- Unit: the geometry check (range, angles, height) with pure vectors.
- Smoke:
  - Deflect, then R1: riposte, ~95 damage, both invulnerable during it.
  - From behind an idle dummy, R1: backstab ~65.
  - At 61° off its back, R1: a normal light.
  - A pillar between the two: no critical.

**Playtest 8:** "Do deflects and backstabs pay off enough to aim for them?"

## 4. The enemy: a hollow soldier (Phase 10)

One sword enemy, `scenes/enemy/hollow.tscn`, built the FromSoftware way: distance bands, weighted random acts with cooldowns, a short goal queue, and interrupts on the player's state (report §4).

**Body and animation**
- The UAL mannequin with a sword, in a darker material.
- Reuses `Locomotion`, `LocoBlend` and `StrafeBlend`: velocity drives walk, run and strafe; attacks and reactions use root motion through `ActionRunner`.
- Reactions as on the dummy (flinch, knockdown, death), with stance and `crit_open`.
- Hurtbox and lockable like the dummy.

**Structure** (`scripts/enemy/hollow_ai.gd`, hand-written, target under 400 lines):
- Top level: `Idle → Suspicious → Battle → ReturnHome`, plus `Staggered` and `Dead`.
- Battle runs a goal queue: `Approach`, `Strafe(dur)`, `Attack(id)`, `Backstep`, `Guard(dur)`, `TurnTo`. Each goal has a lifetime.
- One `AttackTokens` autoload with 1 melee token, so a second enemy is a data change.
- Chase uses `NavigationAgent3D`, re-pathing every 0.25 s. Inside 5 m with line of sight, it steers in player-relative polar coordinates: hold the distance band, circle, back off.

**Perception and leash** (`data/enemy/hollow_ai.tres`, estimates):
- Sight 18 m in a 110° cone (battle: 30 m, 180°).
- Hearing 8 m for sprint, roll and attack sounds. Aggro on hit.
- Leash: go home beyond 25 m while fighting, always beyond 40 m, re-engage within 6 m.
- On the way home it watches a player within 10 m for 3 s.

**Act table** (weights by distance band; cooldowns; estimates to tune):

| Act | Close < 2 m | Mid 2–4.5 m | Far 4.5–12 m | Cooldown | Windup → hit / recovery |
|---|---|---|---|---|---|
| Light slash (`hollow_light`) | 40 | 10 | 0 | 0 s | 0.45–0.55 s / 0.6–0.9 s |
| 2-hit light (30% third hit) | 30 | 0 | 0 | 4 s | same per hit |
| Heavy overhead (hyperarmor; 20–25% delayed by +0.4 s) | 15 | 25 | 0 | 6 s | 0.7–0.9 s / 1.0–1.3 s |
| Lunge thrust (closes 2.5 m) | 0 | 35 | 15 | 5 s | 0.6 s / 1.0–1.3 s |
| Strafe / guard-walk | 15 | 30 | 0 | — | 1–2.5 s at 1.2–1.6 m/s, holding 3–4 m |
| Approach | 0 | 0 | 85 | — | walk 1.5 m/s within 12 m, run 4 m/s beyond |

- Never the same act three times in a row.
- After each attack: an `AdjustSpace` step (a short backstep or strafe).
- Pacing target: one attack every 2–3 s on average.

**Readability rules** (from the DS3 anatomy analysis):
- Windup plus swing ≥ 340 ms.
- Hitbox live 2–4 frames' worth: 0.07–0.13 s.
- End pose ≥ 170 ms.
- The recovery is the punish window and the main difficulty dial.
- Tracking:
  - 360–540°/s before the swing's signal.
  - 90–120°/s during the signal.
  - 0 from the first active frame through recovery. This is what makes rolls work and exposes backs.

**Interrupts** (estimates):
- Heal punish: the player starts `heal` within 5 m → 60% chance to clear goals and attack.
- Whiff punish: the player's attack ends within 2.5 m without hitting → 40% counter.
- Turtle breaker: the player has guarded > 1 s → heavy weight ×2.
- On a deflect or guard break of its own: `Staggered` (`crit_open`).

**Defense:**
- Flinch poise 20, which refills when the flinch ends. Incoming poise damage ×0.3 during the heavy's hyperarmor.
- Stance 50 (as the dummy).
- Guard 25% when the player starts an attack within 3 m (decided). No parries; parries are for an elite variant later.

**Debug:**
- An F1 AI line: state, goal queue with lifetimes, last weights and roll, cooldowns, stance, distance band.
- Leash and sight cone drawn as gizmos.
- F6 forces the next act.
- Every decision is logged to `logs/combat.log`.

**Tests**
- Unit: band weights to act (seeded RNG), cooldown zeroing, no-triple-repeat, interrupt rules.
- Smoke `arena.tscn -- --smoke` adds a hollow section:
  - It aggroes at 15 m and approaches.
  - It attacks within 4 s at close range.
  - A heal within 5 m is punished (seeded).
  - It returns home beyond 40 m.
  - A deflect opens a riposte.

**Playtest 9:** "Is the hollow readable and fair, and does it punish greed?"

*Built:* as specced, with these choices: poise damage is the hit's damage (a player light, 12, doesn't flinch it alone; two do); the AttackTokens "autoload" is a static class; the hollow extends `TrainingDummy` (shared reactions, criticals, stance); its punish and counter use the light up close and the lunge from further out. See the plan's Phase 10 notes for clips and timings.

## 5. SFX/VFX pass (Phase 11)

Code by **outcome**, fire on the hit-detection tick, and never flash the body (report §5).

**Sounds**
- Build: three or four layers that start together:
  - a transient
  - a material body: metal ring or wet thud
  - an optional falling sub
  - a tail of 300 ms or less
- Variation: `AudioStreamRandomizer` with 4–8 takes and `random_pitch` 1.1 (±10%); deflects ±3% only.
- Players: pooled `AudioStreamPlayer3D` nodes with polyphony 3–4. Lower `panning_strength` for the player's own sounds.
- Library: `data/audio/sfx_library.tres` maps event ids to randomizers. Every value is tunable in F4.

| Event | Sound | VFX |
|---|---|---|
| Flesh hit | existing crack and thump plus a wet-thud body | 10–25 dark-red droplets along the hit, 0.3–0.5 s with gravity; ×2 on heavies |
| Block | dull metal thud, short ring | 6–12 small orange-white sparks, 0.15–0.25 s |
| Deflect | the brightest sound in the game, a clean ring of 400–800 ms; −6 dB duck on the other buses for 0.2 s | 20–40 gold-white sparks, a star billboard growing 0.5 → 1.2 m over 0.08 s, an `OmniLight3D` pulse (3 m, ≤ 0.1 s) |
| Guard break | clang + low boom + rattle | a ring at the chest, dust, a larger shake |
| Swing | whoosh peaking at the blade's fastest frame; skipped if a hit lands within 50 ms | ribbon trail |
| Footstep, roll, body fall | 6–10 takes each, fired from foot-contact detection | small dust puffs; a ground ring on body falls |
| Heal, death, enemy grunts | drink, gasp, grunts (self-recorded or CC0) | heal: a soft rising glow (no flash) |

**Weapon trail.** A hand-built ribbon:
- A `top_level` `MeshInstance3D` with an `ImmediateMesh` triangle strip, sampled from the blade's grip and tip sockets into a ring buffer, with Catmull-Rom subdivision.
- Lifetime 0.10–0.15 s (light) or 0.15–0.25 s (heavy); alpha fades 0.6 → 0.
- It stops ageing during hitstop, so it freezes on contact.
- It shows only during an action's swing window.

**Particles.** Pooled pre-built `CPUParticles3D` scenes with `restart()`, replacing the per-hit `new()` in `HitFeedback`.

**Mixing**
- Bus layout: `Master` (Compressor, then HardLimiter) with `Combat`, `Foley`, `Voice`, `UI`, `Music` and `Ambience` buses.
- `Combat` sidechains `Foley`, `Ambience` and `Music`.
- Voice limits: 2–3 voices per sound id, a 16–24 voice pool.
- Priority: deflect > guard break > player hurt > hit > block > vocal > swing > foley.

**Assets**
- Kenney Impact Sounds and RPG Audio (CC0) and Freesound filtered to CC0 go in `assets/audio/`, with a `CREDITS.md` listing sources.
- Sonniss GDC bundles go only in `assets/_private/`: their licence forbids redistributing the sounds.
- jfxr output is ours.

**Tests**
- Smoke: every combat event plays one sound and one effect, and nothing plays twice.
- The voice pool never exceeds its cap in a 20-hit burst.

**Playtest 10:** "With sound on, can you tell hit / block / deflect apart with your eyes closed?"

*Built 2026-12-06 (see the plan's Phase 11 notes). Differences: the flesh hits, whooshes, body falls, heal and guard-break boom are synthesized (`tools/make_sfx.gd`), the metal, footsteps and roll are Kenney recordings; no vocals yet (the Kenney fighter voice pack is an announcer); each pooled player has one voice (the pool does the polyphony); the whoosh peak is taken as 35% into the hitbox window rather than measured.*

## 6. Foot IK and head look-at (Phase 12)

Godot 4.7.2 nodes, verified on our mannequin (report §6).

**Modifier order** under `Skeleton3D`:
1. `PelvisOffset` (custom)
2. `LegIK` (`TwoBoneIK3D`, 2 settings)
3. `FootAlign` (custom)
4. `LookSpine` (`LookAtModifier3D`)
5. `LookNeck` (`LookAtModifier3D`)
6. `LookHead` (`LookAtModifier3D`)
7. `HandGrip`
8. `HitJolt`
9. `Ragdoll` (last)

**Feet** (each physics tick, after `anim_tree.advance`; the bone poses read there are the pure animated pose):
- Ray down from 0.5 m above each animated foot, against the world only. Reject slopes steeper than 50°.
- Ground delta clamped to −0.40 / +0.35 m.
- The pelvis drops by the larger downward delta, capped at 0.35 m. It is spring-smoothed at 10–15/s, faster going down than up.
  - The UAL `root` bone is rotated, so "down" must be converted into the pelvis' parent space.
- Foot target = animated foot + smoothed ground delta − pelvis drop, with a 1–2 cm dead zone.
- Knee poles sit 0.5–1.0 m in front of the calves and turn with the body, never with the camera.
- `FootAlign` tilts the post-IK foot to the ground normal, clamped to 30–35°. This step is needed because `TwoBoneIK3D` ignores target rotation (issue #112964).
- Planted foot: animated height < 0.13 m and speed < 0.4 m/s. Swing feet fade by `1 − smoothstep(0.12, 0.25, h)`.
- One weight drives it all:
  - Fades in over 0.15 s in locomotion and strafing.
  - Fades out over 0.08 s for roll, backstep, airborne and ragdoll.
  - Optional per-action `foot_ik` in `ActionData`.
  - Fade by scaling the offsets, not by `influence`: 0.5 influence moved the foot only 28% of the way.

**Head**
- Three `LookAtModifier3D`s, each with:
  - `relative = true`
  - `forward_axis` +Z
  - `primary_rotation_axis` Y
  - `origin_from` = the parent bone
  - `duration` 0.3 s
- Limits, given as **full spans** (4.7 halves them):
  - spine_03: 40° yaw, influence 0.35
  - neck_01: 60°, 0.5
  - Head: 120°, 1.0
  - Pitch: 70° on the Head.
- All three aim at one `LookTarget` marker, smoothed toward `lock_target.lock_point()` at 10/s.
- Fades in over 0.25 s when locked on in locomotion. Fades out over 0.12 s for attacks, rolls, reactions and ragdoll, or when the target has been outside the limits for 0.3 s.
- Use `get_interpolation_remaining() > 0`, not `is_interpolating()` (inverted in 4.7, #121421).
- The enemy uses the same look-at on the player.

*Built 2026-12-06 (see the plan's Phase 12 notes). Differences: the skeleton runs in manual callback mode and `BodyIK` advances it after the actor's tick (hitstop, slow-mo and pause apply); each foot rays its ankle and its ball and takes the higher hit; the smoothed value is the ground height, not the delta (the delta lagged a step behind on stairs); the stairs' visible steps collide on a feet-only layer (7, "foot_ground") under the walking ramp; `LegIK`'s influence is `min(weight × 3, 1)` with the offsets scaled by the weight; the look target is held 0.3 s out of reach before the look fades.*

**Timing.** Switch the skeleton to `modifier_callback_mode_process = MANUAL` and call `skeleton.advance(delta)` after the tree. Then modifier springs respect hitstop, F2 slow-mo and F3 pause. Check that the ragdoll still simulates.

**Tests**
- `arena.tscn -- --footik`: walk the stairs and the ramp, and log foot-to-ground error from inside `skeleton_updated`. It should be under 3 cm on planted feet.
- `--smoke` adds:
  - Planted feet within 3 cm on a step.
  - Pelvis drop ≤ 0.35 m.
  - The head yaw tracks the lock target within 10° when it's inside the limits.
  - IK weight is 0 during a roll.

**Playtest 11:** "Do the feet look planted on stairs and the head look alive, without popping?"

## Decisions (2026-12-05)

1. **Running-attack grace: 0**, as in Elden Ring. The sprint must be held when R1 lands.
2. **Critical prompt: none**, as in the Souls games. The F1 overlay keeps the debug readout.
3. **Damage scale: keep** the heavy at 2.9× the light for now, with crits anchored to it. Revisit after Playtest 8.
4. **Enemy guard: keep** the hollow's 25% guard when you start an attack within 3 m.
