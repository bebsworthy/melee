# Asset notes (Phase 1)

## What's in the project

| Asset | Path | License | In git |
|---|---|---|---|
| UAL1 Source (root-motion export, 120 clips) | `assets/animations/UAL1_RM.glb` | CC0 (purchased Source edition) | yes |
| UAL2 Source (root-motion export, 134 clips) | `assets/animations/UAL2_RM.glb` | CC0 (purchased Source edition) | yes |
| Our edited clips (soft jog + lean variants), `custom/…` library | `assets/animations/UAL1_Jog*_Soft_RM.glb` | CC0 (derived from UAL1 Source) | yes |
| UAL mannequin body (mesh + skeleton only) | `assets/characters/mannequin/UAL_Mannequin.glb` | CC0 | yes |
| RetroFleshed Melee 256, arming sword | `assets/_private/weapons/mw_arming_sword.glb` | RetroFleshed, no raw redistribution | **no** (git-ignored) |

Raw zips live in `downloads/` (git-ignored, `.gdignore` so Godot skips it).
**Fresh clone:** unzip `mw_arming_sword.glb` from the Melee 256 GLB zips (`glb/sword_eu/`) into `assets/_private/weapons/`, or `character_model.tscn` won't load.

## Rig and import

- Body: the **UAL mannequin**, i.e. the body the clips were authored on. `tools/extract_mannequin.gd` pulls it out of `UAL1_Standard_RM.glb` without the animations. Rest pose and proportions match the clips exactly, so feet sit at ±1 mm on the floor and **no BoneMap/retarget is used**.
- Why not a Universal Base Characters body (tried first, Superhero male):
  - It shares the 65-bone skeleton (UE-style names: `root`, `pelvis`, `spine_01..03`, `hand_r`…), but its legs are ~7% longer and its rest joint angles are a few degrees off.
  - Played raw, the feet sank 4–5 cm. A rest-delta retarget plus hip-height scale cut the mean error to ~2 cm, but running still floated ~3 cm.
  - A different body needs that retarget and foot IK. Raw pack: `downloads/`.
- The UAL GLBs import as **AnimationLibrary** (`importer="animation_library"` in the `.import`). Character-model mixers load them as `ual1/…` and `ual2/…`.
- Godot strips the `_Loop` suffix and sets those clips to loop (`ual1/Idle`, `ual1/Jog_Fwd`, `ual2/Idle_Shield`…).
- Root motion is on the `root` bone; track `Armature/Skeleton3D:root` relative to the `Body` node. We use only the root-motion exports. Setting `root_motion_track` strips root travel from the pose; locomotion simply ignores it.
- Model forward is **+Z** (root motion travels +Z).
- The Source GLBs replaced the Standard ones on 2026-12-05: a superset, same clip names, lengths and root travel (catalog: [05-ual-source-catalog.md](05-ual-source-catalog.md)). Source clips carry 58 tracks (Standard: 57).
- Finger bones are not animated (58 tracks for 65 bones; finger tracks hold a constant pose): the hand pose is constant, so a single fixed grip transform works.
- Sword grip: the baked UAL fist is an empty ~22 mm hollow, too small for the 32 × 21 mm handle (tapering to 27 × 18 mm), so fingers went through it.
  - `HandGripModifier` (a SkeletonModifier3D under Skeleton3D) opens the finger curl: `curl_base` 0.8 (01 knuckles), `curl` 0.8 (02/03), thumb 0.9.
  - The sword transform on `RightHand/Sword` was fitted against the skinned hand mesh by `GripFit` (`scripts/debug/grip_fit.gd`). The fit maximises the smallest vertex-to-handle gap, and every finger must wrap at least 200° around the handle so the fit can't slide out of the fist.
  - Result on the mannequin hand: worst point about 5 mm short of the fit target (its fingers are chunky); invisible in close-ups. Higher `curl_base` pushes the crossguard through the index finger.
  - Refit (after changing body or weapon): `godot --headless --path . res://scenes/debug/anim_viewer.tscn -- --grip=ual2/Idle_Shield@0 --curls=0.8:0.8,1.0:0.8`. Check visually with `--shots=ual2/Idle_Shield@0 --cam=fist_top --autogrip --curl=0.8:0.8`.
  - Gotcha: modifier output only exists inside `modification_processed`, because Godot restores the animated pose afterwards. Read bones there, not after a frame.
- Blade sockets `Socket_Edge_Start/End` (0.66 m apart) feed hit sweeps.
- `--shots=clip@t` also takes `clip@40%` (fraction of the clip length).
- Blender import is disabled in project settings (no Blender path needed for headless runs).

## Measured clips (30 fps, root-motion travel over the whole clip)

| Clip | Length | Root travel | Notes vs. targets in 01-minimum-moveset |
|---|---|---|---|
| `ual1/Idle` (loop) | 2.50 s | 0 | |
| `ual2/Idle_Shield` (loop) | 2.50 s | 0 | Guard stance, left fist up. Candidate combat idle |
| `ual1/Sword_Idle` | 1.67 s | 0 | **Not a loop** |
| `ual1/Walk` (loop) | 1.33 s | 1.30 m → 0.97 m/s | Target walk 1.8 m/s → play at ~1.85× or retune |
| `ual1/Jog_Fwd` (loop) | 0.93 s | 5.00 m → 5.36 m/s | Target run 4.2 m/s → play at ~0.78× |
| `ual1/Sprint` (loop) | 0.67 s | 5.50 m → 8.25 m/s | Target sprint 6.0 m/s → play at ~0.73× |
| `ual1/Roll` | 1.47 s | 4.99 m | Target ~0.7 s / ~3.2 m → speed ~1.6–2×, root-motion scale ~0.65, cancel early |
| `ual2/Sword_Regular_A` | 0.43 s | 0.82 m | Light 1 (swing only); `_A_Rec` 0.97 s / 0.31 m |
| `ual2/Sword_Regular_B` | 0.53 s | 0.05 m | Light 2; `_B_Rec` 1.03 s / 0.37 m |
| `ual2/Sword_Regular_C` | 2.00 s | 1.56 m | Light 3 finisher (swing + recovery in one) |
| `ual2/Sword_Heavy_Combo` | 4.33 s | 5.32 m | Needs splitting for a single heavy |
| `ual2/Sword_Dash` | 1.57 s | 3.69 m | Lunge, a heavy/running-attack candidate |
| `ual1/Sword_Attack` | 1.53 s | 1.50 m | Generic lunge |
| `ual2/Hit_Knockback` | 0.83 s | 3.00 m back | Stagger |
| `ual1/Hit_Chest` / `Hit_Head` | 0.33 / 0.43 s | 0 | Flinch |
| `ual1/Death01` | 2.40 s | 0.65 m back | |

Full list: `godot --headless --path . -s res://tools/inspect_assets.gd`.

## Crossfade spike result (two-slot AnimationTree, `scripts/player/anim_slots.gd`)

- Chained A → B → C → idle and roll → roll at 60 Hz: **no root-motion pops**. Largest single-tick step is 0.069 m in the chain and 0.096 m at roll start; the threshold is 0.15 m. The two-slot design stands.
- **Gotcha:** a slot's `current_position` parameter lags one tick after a transition request (it reports the previous clip's time). The Phase 3 action runner keeps its own clock.
- Rerun: `godot --headless --path . res://scenes/debug/crossfade_spike.tscn -- --smoke`.
