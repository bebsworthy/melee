# UAL Source edition: clip catalog

The user bought the **Source** editions of Universal Animation Library 1 and 2 (2026-12-05).
This file lists every clip, grouped by use, and maps them to the roadmap phases.

## What's in the zips

| Zip (in `downloads/`, git-ignored) | Contents |
|---|---|
| `Universal Animation Library[Source].zip` | `UAL1.blend`; `Unreal-Godot/UAL1.glb` + `UAL1_RM.glb` (21 MB each); Unity FBX; `root_motion_toggle.py` (Blender add-on that mutes/unmutes the `root` channel group) |
| `Universal Animation Library 2[Source].zip` | `UAL2.blend`; `Unreal-Godot/UAL2.glb` + `UAL2_RM.glb`; Unity FBX; `Female Mannequin/` (`Mannequin_F.blend` / `.glb`, mesh only, same rig) |

Facts:
- **License: CC0** (same `License.txt` as Standard). The GLBs and any clip we derive from the `.blend` can be committed.
- **UAL1 Source has 120 clips (Standard: 43). UAL2 Source has 134 (Standard: 43).**
- The Source GLBs are a **drop-in superset** of the Standard ones:
  - Every Standard clip is present, with identical name, length, root travel and track count.
  - Same `Mannequin` mesh, same 65-bone rig.
  - Swapping `assets/animations/UAL*_Standard_RM.glb` for `UAL*_RM.glb` keeps every `ual1/…` / `ual2/…` reference valid. The cost is ~42 MB in git instead of ~16 MB.
- Root motion works as in Standard:
  - `root` translation carries the travel.
  - `root` **rotation** carries the yaw of the turn-in-place clips (the base rotation is −90° about X, Blender Z-up).
- **There is no second jog.** `Jog_Fwd_Loop` is the only forward jog; the `LeanL/LeanR` variants share its stride.

## Why the current jog looks like leaping (measured)

Pelvis height range over one loop (the bounce), and step length:

| Clip | Bounce | Step | Note |
|---|---|---|---|
| `Walk_Loop` / `Walk_Fwd_Loop` | 5.3 cm | 0.65 m | |
| **`Jog_Fwd_Loop`** | **24.5 cm** | **2.5 m** | Bounces ~2× more than the sprint; a real jog is ~6–10 cm / ~1.3 m |
| `Jog_Left_Loop` / `Jog_Bwd_Loop` | 16.6 / 17.5 cm | 1.5 m | |
| `Sprint_Loop` / `Sprint_Shield_Loop` | 13.8 cm | 2.75 / 2.5 m | |

The leap is authored into the clip: the hips bounce a lot and each step is long. Playback speed can't fix it.
With the `.blend` we can make our own jog: damp the pelvis bounce ~50%, shorten the leg swing, and export it as a new clip (still CC0).

## Catalog

Speeds are root travel ÷ clip length. Clips not in the Standard edition are in **bold**. `+Rec` means a separate recovery clip follows the swing.

### Locomotion (free move and lock-on)
| Clips | Length | Travel / speed | Use |
|---|---|---|---|
| UAL1 `Walk_Loop`, `Walk_Formal_Loop` | 1.33 s | 1.30 m, 0.98 m/s | Current walk |
| UAL2 **`Walk_Fwd_Loop`** | 1.33 s | 1.35 m, 1.01 m/s | Same motion as `Walk_Loop`; the forward member of the walk 8-way set |
| UAL2 **8-way walk**: `Walk_Fwd_L/R_Loop`, `Walk_L/R_Loop`, `Walk_Bwd_Loop`, `Walk_Bwd_L/R_Loop` | 1.33 s | diag-fwd 1.06, left 0.68, right 0.60, back 1.05, diag-back 1.38 m/s | **Lock-on strafe, walk ring** |
| UAL1 `Jog_Fwd_Loop` | 0.93 s | 5.0 m, 5.36 m/s | Current run |
| UAL1 **`Jog_Fwd_LeanL/LeanR_Loop`** | 0.93 s | 5.36 m/s | Banked jog: blend by turn rate while running |
| UAL1 **8-way jog**: `Jog_Fwd_L/R_Loop`, `Jog_Left/Right_Loop`, `Jog_Bwd_Loop`, `Jog_Bwd_L/R_Loop` | 0.93 s | diag-fwd 6.06, side 3.22, back 3.22, diag-back 4.55 m/s | **Lock-on strafe, jog ring.** Speeds are uneven, so each clip needs its own playback rate |
| UAL1 `Sprint_Loop` | 0.67 s | 5.5 m, 8.25 m/s | Current sprint |
| UAL2 **`Sprint_Shield_Loop`** | 0.67 s | 5.0 m, 7.50 m/s | Shield-up sprint; 0.93× at our 7 m/s, so less slow-mo |
| UAL1 **`Sprint_Enter`** / **`Sprint_Exit`** | 0.87 / 1.67 s | 2.0 / 1.0 m | Sprint start burst / skid to stop |
| UAL1 **`Turn90_L/R`** | 2.00 s | root yaw ±90° | Turn in place |
| UAL2 **`Turn180_L/R`** | 1.67 s | root yaw 180° | Pivot / about-face from standing |
| UAL1 `Crouch_*` 8-way, **`Crawl_*`**, `Swim_*` | | | Not planned |

### Evades
| Clips | Length | Travel | Use |
|---|---|---|---|
| UAL1 `Roll` | 1.47 s | 4.99 m | Current roll |
| UAL1 **`Dodge_Left/Right`** | 1.30 s | 2.0 m sideways | Side step: lock-on dodge, or a backstep stand-in |
| UAL2 `Slide_Start/Loop/Exit` | 0.83 / 2.0 / 0.5 s | 4.0 / 9.0 / 2.0 m | Not planned |

Backstep is **still a gap**: there is no backward hop.

### Sword
| Clips | Length (swing + Rec) | Travel | Use |
|---|---|---|---|
| UAL1 `Sword_Idle` | 1.67 s | | Not a loop |
| UAL1 **`Sword_Enter`** / **`Sword_Exit`** | 1.30 s each | 0 | Draw / sheathe |
| UAL2 `Sword_Regular_A/B/C` (+Rec), `Sword_Regular_Combo` | A 0.43+0.97, B 0.53+1.03, C 2.00 | 0.82 / 0 / 1.56 m | Current light chain candidate |
| UAL2 **`Sword_Light_A/B/C`** (+Rec), **`Sword_Light_D`**, **`Sword_Light_Combo`** | A 0.37+0.50, B 0.43+0.57, C 0.87+0.70, D 1.67 | 0.31 / 0.36 / 1.42 / 1.65 m | **Better light chain**: A ≈ 0.87 s total, close to the spec's ~0.9 s light |
| UAL2 **`Sword_Heavy_A/B/C`** (+Rec), **`Sword_Heavy_D`**, `Sword_Heavy_Combo` | A 0.73+1.00, B 0.50+0.77, C 0.70+0.57, D 2.33 | 1.39 / 0.75 / 1.71 / 1.41 m | **Standalone heavies**; no need to cut `Sword_Heavy_Combo` |
| UAL1 `Sword_Attack`, **`Sword_Attack_Standing`** | 1.53 s | 1.5 m / 0 | Generic lunge, plus an in-place version |
| UAL2 `Sword_Dash` | 1.57 s | 3.69 m | Running-attack candidate |
| UAL2 `Sword_Block` | 1.23 s | | Guard |
| UAL2 **`Sword_Aerial_A`** (+Rec), **`_B`**, **`_Combo_Loop`**, **`_Idle_Loop`** | 0.40–1.07 s | 0 | Jump attacks (later) |
| UAL2 **`Sword_GroundPound`** | 1.17 s | drops 2 m | Plunging attack (later) |
| UAL2 **`Sword_UpperCut`** | 0.70 s | rises 2 m | Launcher (later) |

### Shield
UAL2 `Idle_Shield_Loop` (current idle), `Idle_Shield_Break`, `Shield_Dash` (1.0 m), `Shield_OneShot`, **`Sprint_Shield_Loop`**.

### Getting hit, knockdown, death
| Clips | Length | Use |
|---|---|---|
| UAL1 `Hit_Chest`, `Hit_Head`, **`Hit_Shoulder_L/R`**, **`Hit_Stomach`** | 0.33–0.67 s | Flinches by hit direction or height |
| UAL2 `Hit_Knockback` | 0.83 s, 3 m back | Stagger |
| UAL2 **`LiftAir`**, **`LiftAir_Idle_Loop`**, **`LiftAir_Hit_L/R`**, **`LiftAir_Fall`**, **`LiftAir_Fall_Air_Loop`**, **`LiftAir_Fall_Impact`** | | Launched / juggled reactions |
| UAL2 **`IdleToLay`**, `LayToIdle`, **`KipUp`** | 3.0 / 1.53 / 1.17 s | Knockdown and get-up |
| UAL1 `Death01` (falls back), **`Death02`** (falls forward) | 2.4 s | Death by hit direction, then ragdoll |

### Recovery and stamina
UAL1 **`Drink`** (3.0 s) and UAL2 `Consume` (1.33 s) are heal candidates. UAL2 **`Bandage_Loop`**. UAL1 **`Idle_Tired_Loop`** is an idle for low stamina.

### Unarmed
UAL1 `Punch_Jab/Cross`, **`Kick`**, **`PunchKick_Enter/Exit`**. UAL2 `Melee_Hook` (+Rec), **`Melee_Knee`** (+Rec), **`Melee_Uppercut`**, **`Melee_Combo`**.

### Traversal (not planned)
- Jumps: `Jump_Start/Loop/Land`, `NinjaJump_*`, **`DoubleJump`**, **`NinjaJump_Double`**.
- Climbing over: `ClimbUp_1m`, **`ClimbUp_2m`**, **`StepUp`** (0.5 m), **`SafetyVault`**.
- Ladders and ledges: **`Climb_*`** ladder set, **`ClimbLedge`**, **`GetOffWall_2m`**.
- Acrobatics: **`WallRun_*`**, **`JogToFlip`**, **`BackFlip`**.

### Other weapons and magic (not planned)
`Pistol_*`, **`Bow_*`**, `Spell_Simple_*`, **`Spell_Double_*`**, `OverhandThrow`.

### Enemies and NPCs
- **`Zombie_*`**: walk 8-way, run 8-way (0.73 s, 2–4 m/s), `Zombie_Bite`, `Zombie_Scratch`, `Zombie_Spawn`, `Zombie_Idle_Loop`. This is a full enemy locomotion set for a training enemy that walks.
- Ambient idles (`Idle_*`, `Sitting_*`, `Counter_*`, `GroundSit_*`), jobs (`Farm_*`, `Fish_*`, `Mining_Loop`, `TreeChopping_Loop`), emotes (`Dance_Loop`, `Celebration`, `Crying`, `Surprise`, `Yes`, `Idle_No_Loop`, rock-paper-scissors), and misc (`Push_*`, `Interact`, `Chest_Open`, `PickUp_*`, `Driving_Loop`, `MonsterTransformation`, `A_TPose`).

## What to use, by phase

**Phase 2 polish (locomotion now)**
- ✅ Switch to the Source `_RM` GLBs (drop-in, same names). Done 2026-12-05.
- Replace the leaping jog with our own edit of `Jog_Fwd_Loop` from `UAL1.blend` (less bounce, shorter stride). This is the real fix for the "leaping" feel.
- ✅ Banked running: blend `Jog_Fwd_LeanL/LeanR_Loop` by turn rate. Done 2026-12-05 (2D blend space, `lean_turn_rate` / `lean_smoothing` in the tuning panel).
- Deferred to Phase 3 (they are one-shot clips that need the action runner): sprint start and stop: `Sprint_Enter` (burst) and the first part of `Sprint_Exit` (skid). Optionally `Sprint_Shield_Loop` as the sprint (7.5 m/s, close to our 7.0).
- Deferred to Phase 3: `Turn180_L/R` and `Turn90_L/R` for about-faces from standing (1.67–2.0 s, root rotation; too slow for free movement without cancel windows).

**Phase 3 (roll, backstep, stamina)**
- `Dodge_Left/Right` as a side step.
- Backstep is still missing: author it, or derive it from the `Roll` start.
- `Idle_Tired_Loop` at low stamina.

**Phase 4 (attacks + dummy)**
- Light chain: `Sword_Light_A → B → C` (+Rec). The timing matches the spec better than `Sword_Regular_*`.
- Heavy: `Sword_Heavy_A` or `_C` (+Rec).
- Dummy reactions: `Hit_Chest/Head/Shoulder_L/R/Stomach` by hit direction, `Hit_Knockback`, `Death01/02`.

**Phase 5 (lock-on)**
- Strafing: walk 8-way (UAL2) and jog 8-way (UAL1) in a BlendSpace2D.
- This **resolves plan open question 2**: no UAL1 Pro purchase and no Mixamo retarget needed.
- Normalize each clip's speed. The jog diagonals (6.06 m/s) are much faster than the jog sides (3.22 m/s).

**M1 (Phase 6) and later**
- M1:
  - Heal: `Drink` or `Consume`.
  - Knockdown and get-up: `IdleToLay`, `KipUp`.
  - Launched reactions: `LiftAir_*`.
  - Guard: `Sword_Block` and the shield set.
- Later:
  - Draw/sheathe: `Sword_Enter/Exit`.
  - Running attack: `Sword_Dash`.
  - Jump attacks: `Sword_Aerial_*`.
  - Plunge: `Sword_GroundPound`.
  - Enemy locomotion: the `Zombie_*` set.

## Re-measuring

The numbers above come from parsing the GLBs in Python: root `translation`/`rotation` tracks for travel and turn, and pelvis height for bounce.
Once the Source GLBs are imported, `godot --headless --path . -s res://tools/inspect_assets.gd` lists the clips in Godot. Godot strips the `_Loop` suffix and marks those clips as looping.
