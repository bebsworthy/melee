# Minimum moveset and controls — sword fighter prototype

Scope: one player character (sword, optional shield) vs a training dummy, in a greybox arena.
Goal: playtest **movement and attack feel** on an Xbox controller and keyboard + mouse.
Source data and rationale: [research report](../research/Souls%20combat%20feel%20and%20engine%20choice.md) and the notes in `docs/research/notes/`.

Tiers:
- **M0** — needed for the first playtest (move, roll, attack, lock-on).
- **M1** — next iteration (defense, getting hit, healing).
- **M2** — context attacks, criticals, a real enemy, SFX/VFX and foot IK. Spec: [06-m2-spec.md](06-m2-spec.md).
- **Later** — nice to have; not planned yet.

## 1. Actions

| # | Action | Tier | Why it is in the minimum set |
|---|---|---|---|
| 1 | Idle (sword stance) | M0 | Base pose; everything blends out of it |
| 2 | Walk / run (stick magnitude) | M0 | Analog speed is part of the feel; walk under 0.8 stick (raised from 0.5 in Playtest 1) |
| 3 | Sprint (hold roll button) | M0 | Stamina drain, gap-closing, Souls button convention |
| 4 | Roll (directional, root motion, i-frames) | M0 | The core defensive commitment |
| 5 | Backstep (roll with neutral stick) | M0 | Cheap short evade; free from the same button |
| 6 | Light attack ×3 chain | M0 | Commitment, combo windows, recovery cancel-to-roll |
| 7 | Heavy attack | M0 | Slower, stronger, hyperarmor; contrasts with the light chain |
| 8 | Lock-on + strafe | M0 | Changes movement, roll direction and attack facing |
| 9 | Guard (upper-body layer) + block hit + guard break | M1 | Third defensive option; stamina damage |
| 10 | Perfect guard (deflect window at the start of guard, Lies of P / Sekiro style) | M1 | High-risk, high-reward timing on the same button; cheapest defense to build and tune |
| 11 | Get hit: flinch / stagger / death (ragdoll) | M1 | Needs a dummy that swings back |
| 12 | Heal (drink, rooted) | M1 | The classic "commit under pressure" action |
| 13 | Running attack, rolling attack, backstep attack | M2 | Context attacks from existing states |
| 14 | Charged heavy | M2 | Risk/reward on the heavy; stance damage |
| 15 | Riposte / backstab | M2 | Pays off deflects, guard breaks, stance breaks and positioning |
| 16 | Guard counter (R2 after a block or deflect) | M2 | Makes blocking offensive |
| 17 | Jump, jump attack | Later | Not core to the feel |

## 2. Animation clips

Rig: one Quaternius humanoid (Universal Base Characters body or the UAL mannequin), all clips CC0 from Universal Animation Library 1 and 2 (UAL1, UAL2).
Root motion (RM) only on actions; locomotion is in-place and moved by code.
Clip names come from third-party listings and must be checked against the downloaded files (see research gaps).

| Action | Clip (primary) | Pack / tier | Gap fallback |
|---|---|---|---|
| Idle | `Sword_Idle` or `Idle_Shield_Loop` | UAL1 / UAL2 free | `Idle_Loop` |
| Walk | `Walk_Loop` | UAL1 free | — |
| Run | `Jog_Fwd_Loop` | UAL1 free | — |
| Sprint | `Sprint_Loop` | UAL1 free | — |
| Roll | `Roll_RM` | UAL1 free | KayKit dodges (CC0) |
| Backstep | — (gap) | — | Author in Blender (~0.5 s), or play `Roll_RM` reversed/trimmed as a placeholder |
| Light 1/2/3 | `Sword_Regular_A`, `_B`, `_C` (+ `_Rec` recoveries) | UAL2 free | `Sword_Attack_RM` (UAL1) |
| Heavy | One hit cut from `Sword_Heavy_Combo`, or `Sword_Dash_RM` | UAL2 | Author an overhead (~1.2 s) |
| Strafe (8-dir) | 8-direction walk/jog | UAL1 Pro / UAL2 Source (paid, ~$10–15 each) | Mixamo Sword & Shield strafes retargeted in Blender (keep out of public repos) |
| Guard idle / guard break | `Sword_Block` / `Idle_Shield`, `Idle_Shield_Break` | UAL2 free | — |
| Block hit | — (gap) | — | Procedural additive shove, or KayKit `Block_Hit` |
| Perfect guard | — (gap) | — | Reuse guard pose + spark/hitstop; author a deflect flick in Blender later |
| Flinch | `Hit_Chest`, `Hit_Head` | UAL1 free | — |
| Stagger | `Hit_Knockback_RM` | UAL2 free | — |
| Death | `Death01` → ragdoll | UAL1 free | Ragdoll only |
| Heal | `Consume` (verify) | UAL2 free | Author upper-body drink |

M0 needs **no paid assets except strafes**. Until strafes exist, lock-on uses the forward walk/jog with the hips yawed toward the move direction (looks wrong but plays right); buying UAL1 Pro is the cheapest fix.

## 3. Controls

Souls conventions by default (Elden Ring layout). Every binding lives in the Godot Input Map and is rebindable.

| Action | Xbox controller | Keyboard + mouse |
|---|---|---|
| Move | Left stick (walk below 0.5 tilt) | WASD (Alt toggles walk) |
| Camera | Right stick | Mouse |
| Roll / backstep | B — tap (fires on release) | Space — tap |
| Sprint | B — hold (> 0.2 s) | Space — hold |
| Light attack | RB | Left mouse |
| Heavy attack | RT | Shift + left mouse (or F) |
| Guard / perfect guard (M1) | LB (timed press = perfect guard) | Right mouse |
| Weapon skill / ER-style parry (later) | LT | Shift + right mouse (or E) |
| Lock-on / release | R3 click | Middle mouse or Q |
| Switch target | Flick right stick left/right | Mouse wheel or flick mouse |
| Heal (M1) | X | R |
| Debug overlay | View (Back) | F1 |
| Slow-mo 0.25× / pause / frame step | — | F2 / F3 / . (period) |
| Tuning panel | Menu (Start) | F4 |

Stick processing: scaled radial dead zone (inner 0.15 move / 0.12 look, outer 0.95), look response curve exponent ~1.8.

## 4. Rules that apply to every action

These are what make it "Souls" rather than "action game". All values are starting points from the research; they live in data files, not code.

- **Commitment.** An action plays to the end unless a cancel window is open. Windows are data on each action:
  `startup → active (hitbox) → recovery`, plus `cancel_to_roll`, `chain_to_attack`, `rotation_free`, `iframes`, `hyperarmor`.
- **Input buffer.** One slot, last input wins, max age 0.25 s, cleared when hit. Direction is captured at press time.
- **Stamina.** Max 100, regen 45/s after a 0.4 s delay, no regen during attacks, ×0.2 while guarding.
  Any action may start with stamina > 0 (can go negative to −60% of max). Costs: roll 18, light 15, heavy 30, sprint 10/s.
- **Turning.** Free turn in the first ~50% of startup (snap to lock-on target at start), then rotation locked.
- **Roll.** I-frames 0.43 s from frame 0, recovery 0.27 s before the next roll, total ~0.7 s, distance ~3.2 m.
- **Light attack.** Startup ~0.32 s, active ~0.1 s, cancel-to-roll 0.27 s after active ends, chain window from end of active until recovery ends; total ~0.9 s.
- **Heavy attack.** Startup ~0.6 s, hyperarmor from mid-startup through active, recovery ~0.45 s.
- **Perfect guard (M1).** Window 0.2 s from guard press; spamming shrinks it (floor 0.067 s, resets after 0.5 s without pressing).
- **Hit feedback.** Hitstop light 50 ms / heavy 100 ms (per-actor, not global), cap 333 ms; camera shake on heavy only; rumble 60 ms light / 150 ms heavy; victim flinch blends in over ~67 ms.
- **Movement.** Run 4.2 m/s, walk 1.8 m/s, sprint 7.0 m/s (sprint raised from 6.0 in Playtest 1: slower plays the UAL sprint clip in slow motion; run went to 5.0 for the same reason, then back to 4.2 once the softened jog replaced the leaping one), accel ~0.2 s to full, stop ~0.3 s, turn/reversal grip ~0.1 s, free-move turn smoothing 0.07 s, lock-on strafe 0.8× run.
- **Camera.** Boom 4 m, pivot 1.6 m, vertical FOV 60°, position lag 0.05 s (0.1 felt floaty in Playtest 1), no lag on stick input, collision probe 0.25 m.
