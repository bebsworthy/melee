# Implementation plan — Souls-like movement + attack prototype

Engine: Godot 4.7.x, GDScript, Jolt ([decision](02-engine-decision.md)). Moveset and tuning defaults: [01-minimum-moveset.md](01-minimum-moveset.md).
Principle: **everything that affects feel is data, visible, and tweakable while playing.** Each phase ends in something you can pick up the controller and play.

## Architecture

### Project layout
```
project.godot
assets/
  characters/      UAL mannequin body GLB (CC0, extracted by tools/extract_mannequin.gd)
  animations/      UAL1/UAL2 GLBs → imported as AnimationLibraries (CC0)
  weapons/         Quaternius sword/shield (CC0)
  _private/        Mixamo-derived clips (git-ignored, never pushed public)
data/
  actions/         roll.tres, backstep.tres, light_1..3.tres, heavy.tres ...  (ActionData)
  tuning/          player_tuning.tres, camera_tuning.tres, feedback_tuning.tres
scenes/
  arena/arena.tscn        greybox floor, walls, pillars, ramp, stairs
  player/player.tscn
  dummy/dummy.tscn        training dummy (hurtboxes, flinch, optional scripted swing)
  debug/controller_test.tscn
scripts/
  player/   player.gd, locomotion.gd, action_runner.gd
  combat/   action_data.gd, input_buffer.gd, stamina.gd, weapon_sweep.gd, hurtbox.gd, hit_event.gd, hitstop.gd
  camera/   camera_rig.gd, lock_on.gd
  input/    stick.gd (dead zones, curves)
  debug/    overlay.gd, tuning_panel.gd, time_controls.gd, hitbox_draw.gd
tests/      gdUnit4 suites (pure logic: buffer, stamina, windows, dead zones)
tools/      run_tests.sh (headless wrapper with log grep), blender/ (import/export scripts)
```

### Player runtime
- **`CharacterBody3D` + code FSM** (not the AnimationTree state machine) owns gameplay state: `Locomotion`, `Action`, `HitReact`, `Dead`. Logic never depends on editor-graph wiring.
- **`ActionData` resource** (Souls "TAE" equivalent): one per action.
  ```
  clip, clip_rec (optional), blend_in, blend_out, speed_scale
  stamina_cost, regen_block
  root_motion_scale, warp_max_dist, warp_cone_deg
  windows: Array[Window{type, start, end}]   # seconds on the clip timeline
    types: HITBOX, IFRAMES, HYPERARMOR, ROTATION_FREE,
           CANCEL_TO_ROLL, CHAIN_TO_ATTACK, CANCEL_TO_ANY
  next_on_light, next_on_heavy (combo links)
  damage, poise_damage, hit_tier (light/heavy) → feedback lookup
  ```
  `ActionRunner` advances the clip, evaluates which windows are open at time `t`, and asks the `InputBuffer` whether a buffered input can fire. Tuning a window means moving two numbers, which can be done live in the tuning panel.
- **Animation:** an `AnimationTree` whose root BlendTree has a **Locomotion** branch (BlendSpace1D for free movement by speed, BlendSpace2D for lock-on strafe) and two **Action slots** (A/B) behind an `AnimationNodeTransition`. Each new action is loaded into the inactive slot and cross-faded in, so light 1 → light 2 → light 3 blend cleanly without a hand-built graph. An upper-body Blend2 with a spine-up filter carries the guard pose (M1).
  *Spike in Phase 1: confirm the two-slot crossfade with root motion. If it fights us, fall back to an `AnimationNodeStateMachine` with states generated from ActionData at load.*
- **Manual animation advance:** `callback_mode_process = MANUAL`; the player calls `anim_tree.advance(delta * local_time_scale)` in `_physics_process`. This gives per-actor hitstop/slow-mo for free and keeps root motion in step with physics.
- **Root motion:** `root_motion_track = Skeleton:Root`. During actions, `velocity = basis * get_root_motion_position() / delta * root_motion_scale`, plus warp toward the lock-on target during startup only. Locomotion uses code velocity (accel/decel/turn rate from tuning).
- **Hit detection:** `WeaponSweep` samples 3–4 points along the blade every physics tick while a HITBOX window is open, casting a sphere from last to current position (`PhysicsDirectSpaceState3D.cast_motion`/`intersect_shape`) against the hurtbox layer. One hit per target per swing. Hurtboxes are capsule `Area3D`s on `BoneAttachment3D`s.
- **Hit event → feedback:** one `HitEvent` fans out to hitstop (attacker + victim local time scale), victim flinch (additive) or stagger, camera shake, rumble (`Input.start_joy_vibration`), spark at the contact point, and placeholder SFX. Values come from `feedback_tuning.tres` by hit tier.
- **Camera:** `CameraRig` with yaw/pitch pivot + `SpringArm3D` (collision) + damped follow; `LockOn` picks targets in a screen-space cone, switches on stick flick, frames player + target, breaks on distance or loss of sight.
- **Collision layers:** 1 world, 2 player capsule, 3 enemy capsule, 4 hurtbox, 5 weapon query, 6 ragdoll bones.

### Debug and iteration tools (built early, used every session)
- **Overlay (F1 / View):** FSM state, current action + time, a timeline bar with the open windows coloured, stamina bar, buffer contents + age, speed, stick values after the dead zone.
- **Time controls:** 0.25× slow-mo, pause + frame step, so windows can be checked by eye.
- **Hitbox/hurtbox drawing:** blade sweep trails and capsules.
- **Tuning panel (F4 / Menu):** sliders bound to the tuning resources and the current ActionData; "Save" writes `.tres` back to disk so a good value survives the session and shows up in git diff.
- **Playtest log:** `docs/playtests/YYYY-MM-DD.md` — what felt wrong, what changed, the values.

### Testing
- gdUnit4 for pure logic: input buffer (age, last-wins, clear-on-hit), stamina (gate, negative floor, regen delay), window evaluation, dead-zone math, combo routing.
- `tools/run_tests.sh`: `godot --headless --import`, then the test run with a timeout; fail on any `SCRIPT ERROR|Parse Error|ERROR` in the log or if the test count is lower than expected (Godot often exits 0 on failure).
- Feel is tested by playing; the overlay and playtest log are the "test report".

## Phases

Each phase lists the deliverable you can play. Rough sizes assume pairing with Claude.

### Phase 0 — Setup (½ day) ✅ done 2026-12-05 (pad + rumble OK on USB and Bluetooth)
- Install Godot 4.7.x (`brew install --cask godot`), `git init`, `.gitignore` (`.godot/`, `assets/_private/`).
- Project skeleton, Input Map with all actions from the controls table, collision layer names.
- `controller_test.tscn`: prints pad name/GUID, live stick vectors, fires rumble. **Test USB and Bluetooth.**
- gdUnit4 + `tools/run_tests.sh` with one passing test.
- **Done when:** pad shows up, rumble works (or the fallback is noted), tests run headless.

### Phase 1 — Asset pipeline (1 day) ✅ done 2026-12-05 (see [04-asset-notes.md](04-asset-notes.md))
- **You download** (from quaternius.com / itch.io): UAL1 Standard, UAL2 Standard, Universal Base Characters, a medieval weapons pack. Optional paid: UAL1 Pro for 8-direction strafes.
- Blender (scripted where possible): check the rig and rest pose, export GLBs if needed.
- Godot import: BoneMap/SkeletonProfileHumanoid shared by body and anim libraries; root-motion and in-place variants; sword on `BoneAttachment3D(RightHand)`.
- Validate walk, one attack and roll: no foot sliding, root motion moves the body, sword follows the hand.
- Spike the two-slot crossfade with root motion.
- **Done when:** a viewer scene cycles every M0 clip on the character, holding a sword.

### Phase 2 — Locomotion + camera (1–2 days) ✅ done 2026-12-05, Playtest 1 passed ([log](../playtests/2026-12-05-playtest-1.md))
- Greybox arena (floor, walls, pillars, a ramp, stairs, a low ceiling corner to test camera collision).
- Stick processing, walk/run/sprint with accel/decel and turn smoothing, sprint stamina drain.
- Locomotion BlendSpace1D, foot speeds matched to clip speeds (prevent sliding).
- Free camera: SpringArm collision, damping, sensitivity curve, pitch clamp.
- Debug overlay v1 and tuning panel v1 (movement + camera values).
- **Playtest 1:** "Does running around feel heavy but responsive?"
- **As built:**
  - Main scene `scenes/arena/arena.tscn`. Logic in `scripts/player/` (`player.gd`, `locomotion.gd`), `scripts/camera/camera_rig.gd`, `scripts/combat/stamina.gd`, `scripts/input/hold_tap.gd`.
  - Feel values: `data/tuning/player_tuning.tres` and `camera_tuning.tres`. The tuning panel edits them live and "Save to data/" writes them back.
  - `LocoBlend` (sync group): every moving clip is seeked each tick to one shared step phase, offset per clip so phase 0 is the same foot event; the phase advances at the cycle time interpolated between tiers. Walk ↔ run ↔ sprint blends stay in step.
  - Sprint stop: releasing the stick at sprint speed skids (braking curve + `Sprint_Exit`, cancellable). A minimal state in `Player` until Phase 3's action runner owns it.
  - Blend space (2D: x = lean, y = speed): idle, walk, run and sprint points sit at the tuned speeds, and the banked jogs at run speed, x = ±1, blended by turn rate. At each point the step cycle is stride ÷ tuned speed, so feet match the ground. It rebuilds when a speed changes in the panel.
  - Run clip: our softened jog `custom/Jog_Fwd_Soft` (and softened lean variants), made by `tools/blender/soften_jog.py`.
  - Velocity steers straight toward the stick: accel rate when speeding up, stop rate (`stop_time`) when slowing along the heading, quick grip (`decel_time`) when changing heading; the body's facing turns separately. Reversals brake and re-accelerate in place rather than arcing.
  - Physics interpolation is on. The camera follows the interpolated body in `_process`.
  - Stairs are a visual step mesh over an invisible ramp collider.
- **Known caveats (fix later):**
  - On the stairs the feet float up to ~0.1 m mid-tread until foot IK.
  - No camera auto-recentre behind the player yet.
  - Sprint-stop skid too dramatic; sword crossguard reaches the face in the run cycle (see the playtest log).

### Phase 3 — Action framework: roll, backstep, stamina, buffer (2 days) ✅ done 2026-12-05, Playtest 2 passed ([log](../playtests/2026-12-05-playtest-2.md))
- `ActionData`, `ActionRunner`, `InputBuffer`, `Stamina` + unit tests.
- Manual AnimationTree advance; root motion → velocity; action slots A/B.
- Roll (directional, i-frames window, distance scale), backstep on neutral stick, tap-vs-hold on B for roll vs sprint.
- Overlay timeline bar, slow-mo and frame step.
- **Playtest 2:** "Does the roll feel committed but fair? Is the buffer too eager or too strict?"
- *Built (2026-12-05):* `ActionData` uses flat start/end window fields in **action time** (s since the action started, independent of clip `speed`) so the spec's real-time numbers map 1:1 and the tuning panel can edit them; `clip_start` + `speed` map action time to clip time. `ActionRunner` reads root motion from the clip's root track directly (not the blended tree), scaled so the action covers `distance`. Motion is `ROOT_MOTION` or `BRAKE` (keep entry velocity, brake: the sprint-stop skid is now `data/actions/sprint_stop.tres`). Player FSM is LOCO / ACTION; presses go through `InputBuffer` and fire in LOCO, in an open `cancel_roll` window, or when the action ends. Backstep is a placeholder (one stride of `Jog_Bwd`); no hop clip exists. Debug: overlay timeline bar, F2 slow-mo 0.25×, F3 pause / resume, "." frame step. Playtest 2 log: [2026-12-05-playtest-2.md](../playtests/2026-12-05-playtest-2.md).
  - Carried forward (animation): sword crossguard through the face (run and roll), backstep is a jog-stride placeholder (needs a hop), 180° reversals have no momentum and a 170° flick skips the sprint skid (see the playtest log).

### Phase 4 — Attacks + training dummy + hit feel (2–3 days) ✅ done 2026-12-05, Playtest 3 passed ([log](../playtests/2026-12-05-playtest-3.md))
- Light ×3 chain (combo links, chain windows, cancel-to-roll), heavy with hyperarmor window.
- Turning rules: free during early startup, then locked.
- `WeaponSweep`, hurtboxes, dummy with flinch on hit and an HP readout.
- Hit feedback: per-actor hitstop, shake, rumble, spark, placeholder SFX, all tiered and tunable.
- **Playtest 3:** "Does each hit land? Is light vs heavy clearly different? Do I regret bad swings?"
- *Built (2026-12-05):* attacks are `ActionData` like the roll, plus `clip_rec` (the UAL `_Rec` half plays after the swing), `next_light` / `next_heavy` combo links (ids), `damage`, `tier`, and HITBOX / CHAIN / HYPERARMOR windows. `ActionRules.pick` routes a buffered press: rolls in CANCEL_TO_ROLL, attacks in CHAIN (following the links), anything once the action ends. Light chain `Sword_Light_A → B → C → A`, heavy `Sword_Heavy_C` at 0.85×; hit timings come from blade tip speed (`anim_viewer -- --sweep=<clips>`). `WeaponSweep` casts rays between last and current blade points (plus along the blade) against `Hurtbox` areas (layer 4), once per target per swing; it reads the blade one tick behind the clock (the skeleton poses after physics). `HitFeedback` + `feedback_tuning.tres`: per-actor hitstop (player and dummy freeze; the buffer doesn't age), heavy-only camera shake (camera h/v offset), rumble (never from `--smoke` runs), spark, generated thud. `TrainingDummy` (`scenes/dummy/`): HP label, flinch by side, knockdown on heavy then KipUp, death then LayToIdle with HP refilled, interruptible get-ups, a procedural upper-body jolt on every hit (`HitJolt`). The hit line runs elbow → hilt → sword tip (point-blank swings reach past the target). Attack and roll root motion stop at enemy bodies. Every attack is logged to `logs/combat.log`; `arena.tscn -- --hitgrid [--turn|--close]` prints hit grids. Player collides with enemies (mask 1 + 3). Playtest 3 log: [2026-12-05-playtest-3.md](../playtests/2026-12-05-playtest-3.md).

### Phase 5 — Lock-on (1–2 days) ✅ done 2026-12-05, Playtest 4 passed ([log](../playtests/2026-12-05-playtest-4.md)); M0 complete
- Acquire / release / switch targets (add 2–3 dummies), lock-on camera framing.
- Strafe BlendSpace2D (needs strafe clips: buy UAL1 Pro or retarget Mixamo), roll relative to target, attacks snap to target at start, warp during startup.
- **Playtest 4:** "Can I circle a target and punish with a roll → attack?"
- *Built (2026-12-05):* `TargetLock` (pure, unit-tested) picks the target nearest the centre of the view within `lock_range` / `lock_max_angle`, and switches to the nearest one left / right on screen (no wrap-around). The Player handles the toggle (R3 / Q / middle mouse), switching (right-stick flick, mouse wheel or flick), and release (press, death, beyond `lock_release_range`). A lock press with nothing in range recenters the camera. The `CameraRig` frames the target from behind the player (rate-limited yaw, pitch toward the chest plus an offset) and draws a marker. Targets are nodes in group `lockable` with `can_lock()` / `lock_point()`; the arena has three dummies. Locked, `Locomotion.step(..., face)` faces the target at the lock walk / jog speeds; `StrafeBlend` mixes the UAL2 8-way walk and UAL1 8-way jog with a shared phase aligned on the left-foot landing, and a stride fitted to the feet (`foot_speed`) because the jog strafes' root tracks are off by up to ±50%. Free and strafe locomotion are cross-faded (`Blend2`); sprinting runs free. Locked attacks snap to the target, track it while rotation is free, and warp their startup root motion toward `lock_attack_spacing`. Debug: `arena.tscn -- --hitgrid --footslide [--free]` prints planted-foot slide per direction.

At the end of Phase 5 the M0 prototype is complete (~8–10 working days).

### Phase 6 — M1: defense and getting hit ✅ done 2026-12-05, Playtest 5 passed ([log](../playtests/2026-12-05-playtest-5.md)); M1 complete
- Dummy gains a scripted attack on a timer with a readable wind-up (to test i-frames and parry timing).
- Guard on an upper-body layer, block stamina damage, guard break, perfect-guard window at guard start (with spam penalty).
- Player flinch/stagger by hit tier, combo-escape rule, death → ragdoll (PhysicalBoneSimulator3D), heal.
- **Playtest 5:** "Can I read the dummy's swing and answer it with a roll, a block or a deflect?"
- *Built (2026-12-05):*
  - **Attacking dummy.** `TrainingDummy.attacks_enabled` (the right-hand dummy; F5 toggles; off in scripted runs). It draws its sword and swings every `attack_interval` while the player is within `aggro_range`, cycling `dummy_light` (`ual1/Sword_Attack_Standing` 0.8×, strike at 0.46 s) and `dummy_heavy` (`ual2/Sword_Heavy_A` 0.7×, strike at 0.53 s, hyperarmor). It turns toward the player while rotation is free. Its swings use the same `WeaponSweep` and emit `hit_landed` to `HitFeedback`. A hit interrupts the swing outside hyperarmor; a deflect staggers it (`Idle_Shield_Break`).
  - **Player hurtbox and HP.** `Hurtbox.can_be_hit()` lets swings pass through i-frames without using up the swing's one hit on that target (`dodged` signal).
  - **Hit reactions.** Unguarded light hits play `flinch` (`Hit_Chest`, pushed along the hit, roll-cancel from 0.22 s). Heavy hits play `knockdown` (`Hit_Knockback` → `KipUp`, facing the attacker, i-frames while down). Getting hit clears the buffer.
  - **Combo escape.** The `combo_escape_hits`-th hit in a row (each landing during the previous reaction) makes its reaction invulnerable.
  - **Guard.** Hold LB / RMB in locomotion. The legs keep walking at walk speed while `Sword_Block` @ 0.22 s is held on an `AnimSlots.add_layer` filtered Blend2 (spine_02 and below). Regen ×0.2. Front arc 140°. A block costs the attack's `block_stamina` (`Stamina.absorb`) plus 30% chip damage, with a recoil (the layer jumps to 0.4 s and plays back) and a push. Running out of stamina is a guard break (`guard_break` action, `Idle_Shield_Break`).
  - **Perfect guard.** `PerfectGuard` (unit-tested): 0.2 s from the press; each press within 0.5 s of the last shrinks it by 0.045 s, down to 0.067 s. A deflect takes no damage or stamina and staggers the attacker.
  - **Feedback.** `HitEvent.result` (HIT / BLOCKED / GUARD_BREAK / DEFLECTED) picks the `HitFeedback` variant: block and deflect have their own hitstop, sparks and a higher, metallic pitch.
  - **Heal.** X / R drinks a flask (`heal`, `ual2/Consume`, rooted). HP comes back at 0.75 s; interrupted before then, no flask is used. `flask_count` 4 × `flask_heal` 45.
  - **Death.** `Ragdoll` (a `PhysicalBoneSimulator3D` built in code: 15 capsules with cone joints, layer 6, colliding with the world only) goes limp from the current pose with a push along the killing blow. Respawn at the start after `respawn_time`, with HP, flasks and stamina refilled.
  - **HUD.** HP, stamina, flasks, a DEFLECT / BLOCK / GUARD BREAK / YOU DIED callout, and the dummy's attack state.
  - Values are in `player_tuning` "Defense" and "Animation" (guard pose), `feedback_tuning` "Guard", and `data/actions/{dummy_light,dummy_heavy,flinch,knockdown,guard_break,heal}.tres`.

### M2 (Phases 7–12)
Spec with rules, starting values, clips and tests: [06-m2-spec.md](06-m2-spec.md). Research: [Souls combat next features](../research/Souls%20combat%20next%20features.md).

### Phase 7 — Context attacks + shared primitives ✅ done 2026-12-05, Playtest 6 passed ([log](../playtests/2026-12-05-playtest-6.md))
- `ActionData` gains an attack-cancel window, `context_light` / `context_heavy`, `stance_damage` and enemy tracking fields. `ActionRules.pick` routes by state.
- `run_light` (R1 while the sprint is held, no grace), `roll_light` (R1 from 0.6 s into the roll), `backstep_light`, optional `run_heavy`. Every context attack chains into `light_b`.
- **Playtest 6:** "Do roll → attack and sprint → attack feel like distinct, useful openers?"
- *Built (2026-12-05):*
  - **Data.** `ActionData` gains an `ATTACK_CANCEL` window (`attack_cancel_start/end`, "→attack" row on the F1 timeline), `context_light` / `context_heavy` and `stance_damage` (set on every player attack, used from Phase 8). The enemy tracking fields wait for Phase 10.
  - **Routing.** `ActionRules.pick` (unit-tested): a press while sprinting above (run + sprint) / 2 starts `run_light` / `run_heavy`; a press in a roll's or backstep's attack window starts its context attack (a heavy is a plain `heavy_a`); a press buffered into the end of the roll still counts. `run_attack_grace` (`player_tuning`, "Context attacks") is 0, as in Elden Ring. Locked on, the sprint must head within `run_attack_lock_cone` (45°) of the target, so circling the target and attacking is a plain light; running attacks set `warp_can_stretch` off, so the lock-on warp can shorten them but not lengthen them (Playtest 6). An attack that empties stamina breaks the chain: the next press starts at `light_a`.
  - **Actions** (sweep-checked clips):
    - `run_light`: `Sword_Dash` ×1.1, hit 0.24–0.37 s, 1.4 m (Playtest 6: 2.5 m felt like a magic dash), 13 damage, 19 stamina.
    - `run_heavy`: `Sword_Heavy_A` + Rec, hit 0.39–0.56 s, hyperarmor 0.2–0.56 s, 1.6 m, 38 damage, 32 stamina.
    - `roll_light`: `Sword_Regular_B` from 0.1 s at ×1.3, in place, hit 0.08–0.18 s, 11 damage, 12 stamina. The roll's attack window is 0.6–0.7 s.
    - `backstep_light`: `Sword_Regular_A` + Rec, steps 1.2 m back in, hit 0.2–0.31 s, 11 damage, 12 stamina. The backstep's attack window is 0.3–0.45 s.
    - All four chain into `light_b`, and so does `heavy_a` now (it went to `light_a`).
    - Different clips from the light chain (`Sword_Light_*`), so a context attack into `light_b` never repeats a swing.
  - **Smoke** (`arena.tscn -- --smoke`): each context attack starts and hits the dummy. From 2.4 m out, `run_light` hits at 1.23 m and `run_heavy` at 1.58 m, `backstep_light` at 1.49 m. `roll_light` fires 0.62 s into the roll and chains into `light_b`. Letting go of sprint one tick before the press gives `light_a`. Locked on: sprinting straight in gives `run_light` with warp ≤ 1; sprinting sideways round the target gives `light_a`.

### Phase 8 — Charged heavy, guard counter, stance ✅ done 2026-12-06, Playtest 7 passed ([log](../playtests/2026-12-06-playtest-7.md))
- R2 hold: tap → `heavy_a`, hold past 0.8 s → `heavy_charged` (45 damage, ×3 stance), windup slowed while held.
- Block or deflect opens a 0.6 s guard-counter window: R2 → `guard_counter`; R1 is a normal light (Playtest 7: dropping it felt like a broken button).
- Dummy stance meter (35, regen 13/s after 3.8 s); a stance break opens `crit_open` for 2.5 s.
- **Playtest 7:** "Is the charge worth its risk? Does the guard counter make blocking feel offensive?"
- *Built (2026-12-06):*
  - **Charged heavy.** `heavy_a` has a `CHARGE` window (0.3–0.42 s, in the low coiled windup of `Sword_Heavy_C`) and `charge_to = heavy_charged`. Held through the window, the action runs at `charge_speed` 0.2× (the windup stretches; the player has hyperarmor). Still held at the window's end, `ActionRunner.swap` puts in `heavy_charged`: same clip and timing, 45 damage, 30 stance, 45 stamina (the extra 15 is spent then). Released earlier, `heavy_a` resumes from the current pose. A tap hits at 0.52 s, released at 0.45 s at 0.63 s, fully charged at 0.93 s.
  - **Guard counter.** A block or deflect opens `guard_counter_window` (0.6 s, `player_tuning` "Context attacks"). `ActionRules.pick` sends a heavy to `guard_counter` (`Sword_Heavy_B` + Rec, hit 0.36–0.46 s, 35 damage, 30 stance, 30 stamina, hyperarmor 0.1–0.46 s, next light `light_b`) and leaves a light alone (it was dropped at first; Playtest 7 found that felt like a broken button). The F1 overlay shows "guard counter OPEN".
  - **Stance.** `HitEvent.stance` carries the attack's `stance_damage` (light 5, `light_c` 6, heavy 10, charged and counter 30, context lights 5, `run_heavy` 12). The dummy's stance (35, down from 50 in Playtest 7 because it usually died first; regen 13/s after 3.8 s; none taken while down or staggered) breaks at 0: `Idle_Shield_Break` for 2.5 s with `crit_open` set, then it refills. A stance break beats hyperarmor and the heavy reactions. Heavies stagger the dummy on its feet (`heavy_stagger`: `Hit_Stomach` at 0.6× for 1 s), so stance keeps building; only attacks with `ActionData.knockdown` (the charged heavy) knock it down (Playtest 7: every heavy knocking it down made stance irrelevant). The HP label shows stance; the HUD calls out STANCE BREAK.
  - **Smoke:** tap / half / full charge timings, damage and dummy reaction (stagger, stagger, knockdown), stance taken, block → guard counter (−30 stance), block → light is `light_a`, a heavy after the window is `heavy_a`, stance break and crit opening, regen delay.

### Phase 9 — Riposte and backstab ✅ done 2026-12-06, Playtest 8 passed ([log](../playtests/2026-12-06-playtest-8.md))
- `crit_open` from deflect / guard break (1.0 s) and stance break (2.5 s). Riposte ≤ 2.0 m from the front; backstab ≤ 1.5 m within ±60° of the back.
- Aligned sync (0.15 s lerp, both invulnerable), damage anchored to the heavy: riposte ~95, backstab ~65.
- **Playtest 8:** "Do deflects and backstabs pay off enough to aim for them?"
- *Built (2026-12-06):*
  - **Check.** `CritRules.check` (pure, unit-tested) on a light press that would swing now: a riposte if the target is `crit_open`, within 2.0 m and ±50° of its front; a backstab if its back is exposed (not tracking in a swing), within 1.5 m and ±60° of its back. Both need the player facing it within ±45°, ±0.5 m of height, and a clear 0.2 m sphere cast chest to chest. The lock target is tried first, then the nearest. Values: `data/tuning/crit_tuning.tres` (F4).
  - **Openers.** A deflect opens the dummy for 1.0 s (its stagger), a stance break for 2.5 s. A normal hit on an open target deals ×1.4 (`open_bonus`) and closes the opening. Guard break waits for an enemy that guards (Phase 10).
  - **Sequence.** The player slides to the sync spot (0.95 m in front / 0.85 m behind, facing the victim) over 0.15 s; no collision between the two; both invulnerable. `riposte` / `backstab` (`ual2/Sword_Light_D` chest thrust at 0.85×, 1.7 s, root motion, damage at 0.39 s: 95 / 65, no stamina) chain into `light_a` from 1.45 s, roll from 1.5 s. The sync spot starts further out by the thrust's lunge, so the blade lands at the offset.
  - **Victim.** Riposte: doubled over (`Hit_Stomach` at 0.5×) until the stab, then knocked onto its back and `KipUp`, stance reset. Backstab: stands unaware until the blade lands, then falls onto its face (`Death02` at 0.8×) and gets up with `Crawl_Exit` at 1.3×, moved by the pelvis gap during the blend so it doesn't slide back (Playtest 8). Invulnerable until the get-up starts.
  - **F1** shows the check against the lock target (or the nearest dummy): open time, distance, front / back / facing angles against the thresholds, and the verdict.
  - **Smoke:** deflect → riposte (95, both invulnerable, gap 0.95 m, stance reset), stance break → riposte, backstab an idle dummy (65, get-up drift < 0.2 m), 61° off the back is a light, a wall between is a light, a side hit on an open dummy deals ×1.4 and closes it.

### Phase 10 — The hollow: a real enemy ✅ done 2026-12-06, Playtest 9 passed ([log](../playtests/2026-12-06-playtest-9.md))
- `scenes/enemy/hollow.tscn` with a hand-written goal-queue AI: distance bands, weighted acts with cooldowns, interrupts on heal / whiff / turtling, perception and leash, attack tokens.
- Readable telegraphs (≥ 340 ms), tracking that stops on active frames, flinch poise and stance.
- **Playtest 9:** "Is the hollow readable and fair, and does it punish greed?"
- *Built (2026-12-06):*
  - **Body.** `Hollow` (`scenes/enemy/hollow.tscn`, `scripts/enemy/hollow.gd`) extends `TrainingDummy`, which gained hooks (`_brain`, `_locomote`, `_animate`, `_track`, `_shrugs_off`, `_death_end_step`, `_make_slots`), so reactions, stance, criticals and hitstop are shared. Locomotion is the player's `Locomotion` + `LocoBlend` / `StrafeBlend` over its own `PlayerTuning` (`data/enemy/hollow_body.tres`: walk 1.5, run 4.0, strafe 1.4 m/s), with the guard as the same upper-body layer. It dies where it falls and stands at home 5 s later.
  - **Brain.** `HollowAI` (~450 lines, over the 400 target): IDLE → SUSPICIOUS → BATTLE → RETURN (STAGGERED / DEAD from the body). Battle runs a goal queue (approach, strafe, attack, backstep, guard) filled by a weighted act per distance band; the pure parts (bands, weights, pick, cooldowns, no-triple-repeat, interrupts, sight cone, leash) are `HollowRules` (unit-tested). Values and the act table: `data/enemy/hollow_ai.tres` (F4). `AttackTokens` is a static class (one melee token), not an autoload, so plain unit tests can use it. Chase follows a navmesh baked at start from the level's colliders (`arena.gd`, `NavigationAgent3D`, re-path 0.25 s); within 5 m with line of sight it steers straight.
  - **Swings** (sweep-checked, `data/actions/hollow_*.tres`): light `Sword_Regular_A` ×0.55, hit 0.41–0.54 s; combo second `Sword_Regular_B` ×0.6 from the first's chain at 0.8 s, third (30%) `Sword_Regular_C` ×0.85, hit 0.72 s; heavy overhead `Sword_Heavy_A` ×0.55, hit 0.72–0.92 s, hyperarmor 0.3–0.92 s, 22% held 0.4 s longer (a CHARGE window at 0.2×); lunge `Sword_Attack` ×0.7, 2.5 m, hit 0.57–0.7 s; backstep `Jog_Bwd`. Damage 14 / 12 / 18 / 30 / 22. Its approach is warped to stop at 1.1 m.
  - **Tracking.** `ActionData.track_until` / `track_speed`: 450°/s while rotation is free, 90–120°/s until the hit, then none.
  - **Defense.** Poise 20 (damage empties it; ×0.3 during hyperarmor; refills after 2 s unhit); stance 50; guard 40 stamina (blocked hits cost 1.5× damage, 20% chip), a guard break opens a riposte for 1.0 s. Deflects and stance breaks open it as on the dummy.
  - **Debug.** F1: two HOLLOW lines (state, band, goals, token, last weights / roll / pick, cooldowns, meters), sight cone, hearing ring and leash rings. F6 forces the next act. Decisions go to `logs/combat.log`.
  - **Smoke:** aggro at 15 m and approach, a swing within 4 s at 1.8 m, a heal at 3.5 m punished, deflect → riposte (95), a short leash sends it home. Scripted runs keep it out of the scene until then.
  - *Playtest 9 changes:*
    - **Steering.** It "vibrated" in place when following the navmesh: the agent never advanced past the path's first waypoint (under its feet, 0.6 m up in the floating navmesh). `HollowRules.steer` now heads for the first waypoint past the nearest path segment, on the ground plane. Smoke: no turn reversals following a path round the ramp.
    - **Awareness.** The cone + timer let you walk up unseen, and criticals never reached the AI (chain backstabs). Now a 0–1 meter (`HollowRules.sight_rate` / `hear_rate`, unit-tested): sharp sight 90° / 20 m (0.3–1.5 s), side vision 200° / 10 m (3× slower), footsteps (walk 2.5 m slowly, jog 6, sprint 12, rolls and attacks 10 m), touch 1.2 m; suspicious at half, fights when full, drains 0.25/s. Idle glances (30–60° every 4–8 s). Any hit, criticals included, starts the fight, and swings wait until it faces you within 30°. Smoke: undetected behind it, a backstab starts the fight and it ends up facing you; jogging up from behind is heard (3.2 m).

### Phase 11 — SFX/VFX pass ✅ done 2026-12-06, Playtest 10 passed ([log](../playtests/2026-12-06-playtest-10.md))
- Outcome-coded layered sounds (`AudioStreamRandomizer`, pooled 3D players, buses with a limiter and sidechain), ribbon weapon trail that freezes in hitstop, pooled particles (blood, sparks, deflect star and light, guard-break ring), footsteps and body falls.
- **Playtest 10:** "With sound on, can you tell hit / block / deflect apart with your eyes closed?"
- *Built (2026-12-06):*
  - **Sounds.** 15 events, 3–6 takes each: `hit_flesh`, `hit_heavy`, `hurt` (the player hit), `block`, `deflect` (+ `deflect_scrape`), `guard_break` (+ `guard_break_boom`), `swing` / `swing_heavy`, `footstep`, `roll` (+ `roll_thud`), `body_fall`, `heal`. Metal, footsteps and the roll are Kenney CC0 recordings (*Impact Sounds*: metal, soft impacts, concrete steps; *RPG Audio*: knife draws, cloth), copied in and peak-normalized by `tools/import_kenney.sh`; the flesh hits (wet thuds), guard-break boom, whooshes, body falls and heal are synthesized by `tools/make_sfx.gd` (ours, CC0). Playtest 10: the first synthesized metal (a few sine partials) sounded like a doorbell or a piano key; Kenney's punches as flesh hits sounded like a drum (back to the synthesized thuds). An event can play others with it (`SfxEvent.layers`). A private SfxLibrary (`assets/_private/sfx/sfx_private.tres`, git-ignored) replaces events by id when present: block and deflect play AI-generated clangs (Sony's Woosh model, non-commercial weights; prototype only). No vocals yet (grunts, death gasp). `data/audio/sfx_library.tres` (written by `make_sfx.gd -- --library`) maps ids to takes, volume, pitch range, bus, priority, voice limit and layers (F4). Credits: `assets/audio/CREDITS.md`.
  - **Playback.** `Sfx` (`Sfx.main`, the arena's): 20 pooled `AudioStreamPlayer3D`s through `VoicePool` (pure, unit-tested: per-event limit replaces its oldest, a full pool steals the oldest lower priority, else drops), an `AudioStreamRandomizer` per event. The player's own sounds pan less. A deflect ducks every bus but Combat by 6 dB for 0.2 s. Buses (`default_bus_layout.tres`, from `tools/setup_audio_buses.gd`): Master (Compressor → HardLimiter), Combat, Foley, Voice, UI, Music, Ambience; Combat sidechains Foley, Music and Ambience.
  - **Effects.** `Vfx` (`Vfx.main`): pooled `CPUParticles3D` bursts restarted in place, by outcome: blood droplets (×2 on heavies), block sparks, deflect sparks + a star billboard (0.5 → 1.2 m over 0.08 s) + a 3 m light pulse (0.1 s), guard break ring at the chest + dust, dust puffs (steps, rolls), body falls (dust and a ground ring), heal motes. Values: `data/tuning/vfx_tuning.tres` (F4). `HitFeedback` now plays one sound and one effect per outcome and a stronger shake on guard breaks; its old per-hit spark and placeholder sound are gone.
  - **Per character.** `ActorFx` (child "Fx" of the player, dummies and hollow): the ribbon trail (`WeaponTrail`, Catmull-Rom, blade base → tip, fading toward the base, 0.12 s light / 0.2 s heavy, frozen in hitstop, shown from 0.08 s before the hitbox to its end); the whoosh, started so it peaks 35% into the hitbox window and cut by a hit within 50 ms of that peak; footsteps where a foot's descent stops near its lowest height (running feet plant ~4 cm higher, heel up); roll and heal sounds; body falls when the pelvis drops below 0.42 m.
  - **Debug.** F1: SFX voices in use and dropped. The F4 panel lists the library, each event and the effects; embedded resources (sound events, the hollow's acts) are titled by id and saved with their file.
  - **Smoke:** each outcome (hit, heavy, player hurt, block, deflect, guard break) plays exactly one combat sound and one effect on its tick; a swing whooshes once with a trail; running steps (none standing); a roll sound; body falls happen; a 20-hit burst stays within the pool. Scripted runs silence the pool before quitting (a sound playing at quit leaks its playback).

### Phase 12 — Foot IK and head look-at ✅ done 2026-12-06, Playtest 11 passed ([log](../playtests/2026-12-06-playtest-11.md))
- Pelvis offset → `TwoBoneIK3D` legs → foot align; three `LookAtModifier3D`s (spine, neck, head) toward the lock target. Faded by action; `--footik` smoke check.
- **Playtest 11:** "Do the feet look planted on stairs and the head look alive, without popping?"
- *Built (2026-12-06):*
  - **Modifiers.** `BodyIK` (child "IK" of the player and the hollow, `BodyIK.attach`) inserts, before HandGrip / HitJolt / Ragdoll: `PelvisOffset` (custom; a world-y drop converted into the pelvis' parent space, since the UAL `root` bone is rotated) → `LegIK` (`TwoBoneIK3D`, both legs, knee poles 0.7 m out along the bend) → `FootAlign` (custom; tilts each foot to the ground normal, ≤ 32°, because `TwoBoneIK3D` ignores target rotation) → `LookSpine` / `LookNeck` / `LookHead` (`LookAtModifier3D`, relative, full-span limits 40° / 60° / 120° yaw, influences 0.35 / 0.5 / 1). The skeleton runs in `MODIFIER_CALLBACK_MODE_PROCESS_MANUAL`: `BodyIK` advances it after the actor's tick, with delta 0 in hitstop, so the modifiers freeze, slow down and pause with the animation; it keeps advancing when dead, so the ragdoll runs.
  - **Feet.** Two rays per foot (ankle and ball, from 0.5 m above down to 0.45 m below the body's feet; the higher valid hit wins, which stops a toe on a step's edge from dropping); slopes over 50° ignored; ground clamped to −0.40 / +0.35 m with a 1.5 cm dead zone. Planted (animated height < 0.13 m, slower than 0.4 m/s) feet take the full offset, swinging feet fade it by `1 − smoothstep(0.12, 0.25, h)`. The ground *height* (not the offset) is smoothed at 25/s, so walking up a step doesn't lag behind the body. The pelvis drops by the lowest foot's offset (≤ 0.35 m), at 15/s down, 10/s up. One weight scales all offsets: fades in over 0.15 s, out over 0.08 s, off airborne (after 0.15 s) and when dead; actions set it with `ActionData.foot_ik` (0 for roll, backstep, knockdown, the hollow's backstep). The hollow's goes to 0 while it reacts, is crit-locked, or steps.
  - **Stairs.** The stairs collide through a hidden ramp (for walking); the feet ignore it (group `foot_ik_skip`) and ray the visible steps on physics layer 7 "foot_ground", which no body collides with.
  - **Head.** All three look modifiers aim at one `LookPoint` marker, smoothed toward the target's `lock_point()` at 10/s. The player looks at its lock target in locomotion (not sprinting); the hollow looks at the player in battle when not swinging, reacting or crit-locked. Fades in over 0.25 s, out over 0.12 s, or when the target has been out of reach for 0.3 s.
  - **Values:** `data/tuning/ik_tuning.tres` (`IkTuning`, F4). F1: feet weight, pelvis drop, each foot's offset, planted and error, look weight and error.
  - **Smoke:** standing on the stairs and walking up them, the planted ankle stays within 3 cm (p90) of the step under it (0.0 / 0.9 cm), the pelvis drop within its cap; the feet let go during a roll; locked on the dummy, the head points within 10° of it (0.6°). `arena.tscn -- --footik [--shots=<dir>]` prints the ankle error for standing on the stairs, walking up and down, up the ramp and on flat ground (p90 0–2 cm; single-frame peaks up to ~10 cm where a foot lands on a step's edge).

### M3 (Phases 13–16)
Specced in [07-m3-spec.md](07-m3-spec.md): a public clone that runs, loadouts and stances (equip / unequip the shield with the d-pad, the stance follows), the shield in combat, and an elite knight that parries. Decisions to make first are listed at the end of the spec.

### Phase 13 — A runnable public build ✅ done 2026-12-06
- CC0 sword and shield models for every character; the RetroFleshed sword is removed. `WeaponData` (model, grip, blade or shield markers); `CharacterModel` attaches weapons from data; grip refit and hit timings rechecked; a root README.
- **Check:** the full suite passes with `--no-private` (every private asset treated as missing).
- *Built (2026-12-06):*
  - **Models.** Our own sword and shield, built in code (`tools/make_sword.gd`, `tools/make_shield.gd`, shared helpers in `tools/mesh_kit.gd`). The sword copies the RetroFleshed sword's measurements, axes and sockets, so the grip fit and every hit timing are unchanged. The shield is a 0.56 × 0.72 m heater with a forearm strap and grip on the back (not on a character yet).
  - **`WeaponData`** (`data/weapons/arming_sword.tres`, `heater_shield.tres`): id, type, hand, model, the mesh node holding the sockets, grip transform, back slot (for Phase 14). `CharacterModel.right_weapon` / `left_weapon` say what each character holds at start; `equip(w, hand)` swaps a hand (null empties it), attaching to `RightHand` / a `LeftHand` bone attachment made on first use. `model.sword` / `model.shield` are the held models.
  - **Private assets are optional.** `PrivateAssets` (`exists`, `dir_exists`) guards every read of `assets/_private/` (the sound overrides, the mocap takes); `MELEE_NO_PRIVATE=1` hides the folder. `tools/run_tests.sh --no-private` runs the suite that way.
  - **README** at the root: what it is, how to run, controls, tests, licence.
  - **Tests:** `character_model_test.gd` (the sword in the right hand with its 0.66 m blade; equip and unequip the shield on the left).

### Phase 14 — Loadouts and stances ✅ done 2026-12-06 (Playtest 12)
- `Loadout` (slots per hand), `StanceData` chosen by what each hand holds: idle, a left-arm layer over locomotion, guard clip and values, actions. Two stances: `sword_shield` (today's look plus the shield) and `sword` (a new sword-alone idle, the free arm swinging).
- D-pad left / Left arrow: shield ↔ empty; d-pad right / Right arrow: the right hand (sword only for now). An upper-body swap (0.6 s, switch at 0.3 s) while the legs walk; the shield goes on the back.
- **Playtest 12:** "Does each stance look right for what you hold, and does switching feel quick but committed?" ([guide](../playtests/2026-12-06-playtest-12.md))
- *Built (2026-12-06):*
  - **Data.** `Loadout` (`data/loadouts/player.tres`: right `[arming_sword]`, left `[heater_shield, empty]`; the player keeps a copy) and `StanceData` (`data/stances/sword_shield.tres`, `sword.tres`), picked by `StanceData.pick(right type, left type)`: `<right>_<left>`, else `<right>`, else `sword`. A stance holds the idle (optionally ping-ponged), the arm layer (clip, frozen time, bones from `clavicle_l`, weight), the guard pose (clip, bones, hold / raise / recoil times, fade) and the guard values (arc, absorb, push, regen), all moved out of `PlayerTuning`. Action ids per stance are left for the first stance that needs other attacks.
  - **Stances.** `sword_shield`: `Idle_Shield`, the left arm relaxed at the side (`ual1/Idle` frame 0 on the arm layer) over idle, locomotion and actions (Playtest 12: the arm held up at `Idle_Shield`'s frame looked like a raised guard already); the hand from `hand_l` keeps `Idle_Shield`'s fist (grip layer: the open hand went through the board); actions with `arm_tuck` (the roll) draw the arm in front at `Idle_Shield`'s frame (tuck layer: a hanging arm through the dive roll looked wrong), the guard `Shield_OneShot` held at 0.3 s on the left arm (raised from 0.12 s, recoil 0.5 s). `sword`: `Sword_Idle` ping-ponged (it isn't a loop), no arm layer, the guard `Sword_Block` as before. Guard values are today's in both; Phase 15 sets the shield's. `ActionData.arm_hold` lets an action release the arm layer (`guard_break`: 0, so the shield arm is knocked wide); the heal's drink (a left-hand clip) is hidden behind the shield.
  - **Swaps.** D-pad left / Left arrow buffers `swap_left`; out of an action it plays `stow_left` (shield → back) or `draw_left` (back → hand), `upper_body` actions run by a second `ActionRunner` (`Player.upper`) on a "swap" layer (left arm), while the body stays in locomotion at its pace (run and sprint kept), no guard; attack, heal and swap presses wait. 0.6 s, the switch at `effect_at` 0.3 s (the hand behind the shoulder). A roll, a hit or death cancels it; before the switch the shield stays. The stance then cross-fades: the idle through `IdleMix` (two idle slots in each locomotion blend space, mixed over `stance_blend` 0.2 s), the arm layer at the same rate; the guard pose and values switch at once (the guard is down). D-pad right / Right arrow: nothing to swap yet.
  - **Clips.** The reach is `Sword_Exit` / `Sword_Enter` mirrored onto the left arm by `ClipMirror` (skeleton-space deltas from rest reflected across X, so the bones' axis roll doesn't matter), built at load into a "mirror" library; played from 0.1 / 0.25 s at 1.5×.
  - **The shield on the body.** The shield's back fittings were mirrored (the left forearm across the chest runs toward −X); strapped to `lowerarm_l` (`WeaponData.bone`; in the hand the forearm went through the board), the grip at the `Idle_Shield` fist, worn on `spine_03` (`CharacterModel.wear`). `anim_viewer` gained `--equip=`, `--wear=`, `--shield-grip` and the `back` / `lfist_*` cameras.
  - **The hollow** picks its stance by the same rule: a sword alone is `sword` (idle `Sword_Idle`, guard `Sword_Block`).
  - **Debug.** F1: loadout, worn items, stance, arm weight, the swap's time. F4: both stances, `stow_left` / `draw_left`, `stance_blend`.
  - **Tests:** `loadout_test.gd` (cycling, worn items, stance pick and fallback, guard values), `clip_mirror_test.gd` (the mirrored left hand is the right hand reflected), a swap rule in `action_rules_test.gd`. Smoke: start in `sword_shield` with the shield in hand; a swap while running lasts 0.6 s, switches at 0.3 s, walks, never guards, and ends in `sword` with the shield worn (and back); a roll and a hit at 0.12 s cancel it; d-pad right does nothing.

### Phase 14b — Debug HUD: a denser overlay and an input history ✅ done 2026-12-07, Playtest 12b ([log](../playtests/2026-12-07-playtest-12b.md))
- **Why:** the F1 text reached the bottom of the window, and some presses felt eaten with no way to tell a game rejection from the pad, the OS or a miss-press.
- **Input history** (top right, F7 toggles, on by default; `InputHistory` on the player): the last 6 presses of the combat buttons, newest on the right, each a chip with the device's glyph (RB, B, LMB, Space…). Chips start from the raw input event, before the game reads it, so a press with no chip never reached the game (pad, OS, focus). Colour by outcome: grey fired (`+120ms` when it waited in the buffer, and what it became: `riposte`, `light_b`, `sprint`), yellow waiting in the buffer, red rejected with the reason: expired (what was running), replaced by a later press, cleared by a hit, refused (no stamina, no flasks, nothing to swap, no target), not read (the game never saw a press the device sent). Every press is also written to `logs/inputs.log` (scripted runs: `inputs_scripted.log`).
- **Denser overlay:** the controls help moves behind H; lines for idle systems (charge, guard counter, crit, lock) only show when active; state, speed and stamina on one line; the hollow's AI lines fold to one while it is idle.
- **Quick taps:** buttons are read as held (polled) or pressed since the last tick (`Input.is_action_just_pressed`), so a tap released between two ticks still counts (the first log caught one RB lost that way). Light and guard match their buttons without modifiers (Shift+LMB is only the heavy).
- **Playtest 12b:** play with the bar on; when a press feels eaten, read its chip. First session: of 72 expired presses, 50 were "no stamina".

### Phase 15 — The shield in combat ✅ done 2026-12-08, Playtest 13 passed ([log](../playtests/2026-12-07-playtest-13.md))
- **Guard values belong to the shield** (`GuardData`, [spec §3](07-m3-spec.md)): each shield carries its own (`WeaponData.guard`, an inline sub-resource), so two shields of one type can differ; a stance carries the guard of a hand with no shield (`StanceData.guard`; null = `GuardData`'s defaults, the sword's Phase 6 values). `GuardData.held(model, stance)` / `Player.guard_data()` pick the one in use. The pose stays on the stance (clips, `guard_arc`, `guard_regen_scale`). The heater shield absorbs all damage (`absorb` 1.0), its blocks cost 55% stamina (`stability` 0.45: cost = `block_stamina` × (1 − stability)), push 1.2 m/s; the `sword_shield` stance gives it a 160° arc. Its weight, in the hand only: stamina regen × 0.85 out of guard (`stamina_regen_scale`), roll / backstep / sprint stamina × 1.15 (`move_cost_scale`; actions opt in with `ActionData.weight_cost`). Guard regen stays × 0.2 for both.
- **Parry.** With the shield (`GuardData.parry`) the perfect guard window is × 0.75 (`window_scale`, after the spam floor) and the attacker's `parried(by)` runs instead of `deflected(by)`: the dummy and the hollow are thrown open for `parried_time` 1.5 s (a deflect: 1.0 s). The HUD calls it PARRY. The guard counter opens after both.
- **Feedback.** `HitEvent.guard` (the guard that met the hit) picks the sounds: the heater's `block_sfx` `block_shield` (Kenney `impactWood_heavy`), its `perfect_sfx` `parry` (`impactPlate_heavy`, the rim, over the wood). `HitEvent.on_shield`: the sparks start at the shield's face (`CharacterModel.shield_face()`). The hollow sets both from what it holds, so a shielded enemy works the same.
- **Shield bash** (`shield_bash`, the heater's `WeaponData.skill`: L2 / E / Shift+RMB; the left hand's item's skill first, else the right's; refused without one): `ual2/Shield_Dash` 1.0 m, hit 0.08–0.32 s (the dash: the root covers its 1.0 m from 0.05 to 0.20 s with the shield already out, then the shield pulls back from 0.45 s; `anim_viewer -- --sweep=ual2/Shield_Dash --sweep-bone=hand_l` prints the hand's speed / reach. Playtest 13: a first window at 0.48–0.68 s sat on the pull-back, so every hit landed late, on the window's first tick), locked on the warp scales the travel up to 0.22 s (`ActionData.warp_until`), the hit line a zigzag over the shield's face (`ActionData.strike_shield`, `CharacterModel.shield_line()`), 8 damage, 15 stance, 20 stamina, roll cancel from 0.8 s, the arm layer released. **An opener** (Playtest 13: on an unguarded enemy it did 8 damage and nothing visible, and locked on it stopped at sword range, so 14 of 17 missed): a hit staggers for 0.8 s whatever the poise or hyperarmor (`ActionData.stagger`, the dummy's `heavy_stagger` clip), the chain window from 0.5 s (with the roll cancel) takes a light (or heavy) that lands inside it, and locked on the warp aims at 0.8 m (`ActionData.lock_spacing`; 0 = `lock_attack_spacing` 1.1 m). `ActionData.guard_pressure` 2: a blocked bash costs the blocker double; the hollow's guard pays max(damage, stance) × 1.5 × pressure (45 of its 40: one bash breaks it).
- **Smoke** (`_smoke_shield`): with and without the shield, a block (chip, stamina, sound, sparks at the face), the perfect guard (parry / deflect, the opening), the roll's cost, the regen rate and the skill (the bash's damage, stance and stagger, a light landing inside it, a locked bash from 2 m; or refused). The combat log's miss lines skip the attacker's own capsule.
- **Playtest 13:** "Is the shield worth carrying, and is going without it a real trade (faster, riskier)?"

### Phase 16 — The knight: an elite that parries (built 2026-12-08, Playtest 14 passed: [log](../playtests/2026-12-08-playtest-14.md))
- **The knight** (`scenes/enemy/knight.tscn`, `Knight` extends `Hollow`, [spec §4](07-m3-spec.md)): the hollow's body and brain with the heater shield in its left hand (`left_weapon`), so it picks the `sword_shield` stance: the hollow now adds the stance's arm and grip layers (the shield arm at the side, the fist on the grip; released by an action's `arm_hold` and by the thrown / stance-break clip). HP 300, stance 80, poise 30, guard 70 (regains 4/s while guarding, `guard_regen_guarding`), arc 160°. Placed at (18, 0, −22), 18 m from the hollow; F6 forces the nearest enemy's act, F1 shows both enemies' AI lines.
- **Its brain** is `HollowAI` over `data/enemy/knight_ai.tres`; the new behaviours are data (`HollowAIData` "Knight" group, off for the hollow): `guard_moving` (the guard held while strafing, walking in and on an attack's walk-up), `guard_drop` 0.4 s (the guard lowered before each first swing, holding the token), `riposte` (`knight_riposte`), `roll_catch_hold` 0.25 s, `parry_hits` / `parry_gap` / `parry_chance`. Acts: `string` (`hollow_light` → `_b` → `_c`, lengths 1/2/3 at 0.3/0.45/0.25: `HollowAct.lengths`; each later hit tracks × 0.6: `track_falloff`), `heavy` (alt `knight_heavy_delay` 40%), `lunge`, `strafe`, `approach`. Heal punish and the whiff counter as the hollow; it guards 60% of your attack starts.
- **Blocks with its shield's numbers** (`Hollow._guard_absorb` / `_guard_cost_scale` hooks: the heater's absorb 1.0 and stability 0.45), and each blocked hit's stance damage comes off its stance (`Knight._block`); the hit that would break it goes through as a stance break (open to a riposte).
- **Parry** (`HollowRules.parry`, unit tested): a light (not the bash) landing while it guards and faces you is parried when it is at least the `parry_hits`-th (3) of a string whose hits land at most `parry_gap` (0.9 s) apart, `parry_chance` (60%) of the time; then the string starts over. The attacker's `parried(by)` runs and its brain gets a RIPOSTE goal.
- **Delayed swings:** `ActionData.delay_min/max`: the swing holds its CHARGE window a random 0.3–0.6 s longer (the clip slowed in the wind-up); the hollow's body now steps the window exactly (`Hollow._window_dt`: a tick crossing an edge used to skip up to 0.1 s of the hold).
- **Roll catch:** the player starting a roll or backstep during a swing's wind-up (before its hitbox) makes the swing hold up to 0.25 s more (the clip at × 0.25) while it turns at full speed to the player, and its approach may stretch × 1.6 (`roll_catch_speed`, `roll_catch_stretch`). Once per swing.
- **The player as a critical victim** ([spec §5](07-m3-spec.md)): `Player.parried(by)` / `deflected(by)` stop the swing (the break stops sweeping other hits) and play `parried` (`Idle_Shield_Break`, 1.0 s, no cancels); a parry or a guard break opens the player for `PlayerTuning.crit_open_time` 1.0 s (`is_crit_open`; a normal hit uses it up). The knight's RIPOSTE goal checks `CritRules` (its `crit` tuning: the player's thresholds) and `start_riposte`s: it slides to the spot over `sync_time`, the player's `crit_start` holds them in `riposted` (`Hit_Stomach` at × 0.5, invulnerable, collisions off), and at `effect_at` `crit_hit` deals 45 (1.5× its heavy) and starts the `knockdown` (no combo escape). A riposte that never lands lets go when `riposted` runs out (2.5 s). HUD: PARRIED / RIPOSTED in red.
- **Smoke** (`_smoke_knight`): the guard up while strafing, the guard drop before a swing, a blocked heavy costing stance and no HP, three quick lights parried on the third and riposted (45, alive, back up), a delayed overhead's hold matching its delay, a roll during a wind-up caught and turned to.
- **Playtest 14:** "Does the knight punish mashing and reward reading it, without feeling unfair?"

### Later
Jump and jump attack. Shield bash variants. Unarmed (boxing), dual swords, greatsword, polearm, war hammer: each a `WeaponData` + `StanceData` + actions on the M3 loadout model (big weapons need new animation).

### Animation improvements log
Issues seen in play, to fix in an animation pass (newest first):
- **No heal animation with the shield** (2026-12-07, Playtest 12b). `heal` plays `ual2/Consume`, which drinks with the left hand; in `sword_shield` the stance's arm and grip layers hold the left arm (relaxed at the side, the fist on the shield grip), so nothing shows. Options: a stance-specific heal (`StanceData` actions), `ClipMirror` to drink with the right hand (the sword is in it), or `heal.arm_hold` 0 plus a grip release so the shield hand drinks (the board crosses the face).

## Open decisions (yours)
1. ~~**Sword only, or sword + shield?**~~ Resolved 2026-12-06: both, switchable in game (M3, Phase 14). Changes the idle, guard and parry clips. Default: sword + shield (UAL2 has the shield clips). *Phase 6 went sword-only for now:* there is no shield model in the repo, so the guard is `Sword_Block` and the perfect guard is a sword deflect (Lies of P / Sekiro style). A shield can be added later with the shield clip set.
2. ~~**Buy UAL1 Pro (~$10) for strafes**, or retarget Mixamo?~~ Resolved 2026-12-05: bought the UAL1 + UAL2 Source editions (CC0), which include 8-way walk and jog. See [05-ual-source-catalog.md](05-ual-source-catalog.md).
3. **"Ragdoll"**: is death/hit ragdoll physics enough, or do you want an active ragdoll (physics-driven body that follows animation, à la TABS/Gang Beasts)? The plan assumes the Souls approach: animation-driven, ragdoll only on death.
