# Foot IK (ground adaptation) and head look-at in Godot 4.6/4.7

Scope: the Godot 4.6/4.7 APIs and a working approach for (a) feet planted on stairs and slopes with a pelvis offset, and (b) the head (and optionally spine_03/neck) looking at a lock-on target, on this project's UAL (Unreal-style) skeleton.

How this was checked: besides web sources, the installed engine (`godot --version` = `4.7.2.stable.official.ed1daf0bf`, the same commit as the `4.7.2-stable` tag) was used in three ways:
- "**Local doctool**": `godot --headless --doctool` dumped the 4.7.2 class reference XML. This gives the exact property, method and enum lists, but no description text.
- "**Local probe**": headless GDScript tests ran against `res://assets/characters/mannequin/UAL_Mannequin.glb`. They read bone rest axes, built real `TwoBoneIK3D` and `LookAtModifier3D` nodes, and measured the results. Nothing was written to the project; the scripts are throwaway.
- **Engine source** was read at the `4.7-stable` tag.

The Godot "latest" online docs describe the 4.8-dev branch. Where they differ from 4.7.2 this is flagged.

---

## 1. Which IK and constraint nodes exist in 4.6/4.7, their properties, and how to configure them from code

### Takeaway
Godot 4.6 brought back IK as a family of `SkeletonModifier3D` nodes: `IKModifier3D` → `TwoBoneIK3D`, `ChainIK3D` → (`SplineIK3D`, `IterateIK3D` → `FABRIK3D` / `CCDIK3D` / `JacobianIK3D`). They join `LookAtModifier3D` (4.4), `BoneConstraint3D` → `AimModifier3D` / `CopyTransformModifier3D` / `ConvertTransformModifier3D` (4.5), `ModifierBoneTarget3D` (4.5), and `BoneTwistDisperser3D` / `LimitAngularVelocityModifier3D` (4.6). All of them are present in 4.7.2. Every IK and constraint node has `active` and `influence` and holds an indexed list of "settings" (`setting_count`; each setting is one chain). Targets and poles are **NodePaths to Node3Ds only**: there is no "target position" property. `TwoBoneIK3D` **ignores target rotation by design**, so foot orientation needs a separate step.

### Cited Findings

**Class inventory and history**
- The history is: SkeletonModifier3D, LookAtModifier3D and RetargetModifier3D in 4.4; SpringBoneSimulator3D and BoneConstraint3D (AimModifier3D, ConvertTransformModifier3D, CopyTransformModifier3D) in 4.5; then the IKModifier3D family (TwoBoneIK3D, ChainIK3D, SplineIK3D, IterateIK3D, FABRIK3D, CCDIK3D, JacobianIK3D) plus BoneTwistDisperser3D and LimitAngularVelocityModifier3D in 4.6. IK was removed in 4.0 because "the old skeleton API design had issues and needed reworking." — [Godot blog: Inverse kinematics returns to Godot 4.6](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- All of these XMLs are in the 4.7.2 class reference: AimModifier3D, BoneConstraint3D, BoneTwistDisperser3D, CCDIK3D, ChainIK3D, ConvertTransformModifier3D, CopyTransformModifier3D, FABRIK3D, IKModifier3D, IterateIK3D, JacobianIK3D, LimitAngularVelocityModifier3D, LookAtModifier3D, ModifierBoneTarget3D, RetargetModifier3D, SplineIK3D, TwoBoneIK3D, JointLimitation3D, JointLimitationCone3D. The old `SkeletonIK3D` is also still there (legacy, not a SkeletonModifier3D chain solver). — Local doctool (4.7.2)
- `BoneSpaceAdjuster3D` (PR merged 2026-08-24) and `LookAtModifier3D.use_rest_for_limitation` / `IterateIK3D.use_rest_for_limitation` (PR #121394, milestone **4.8**) are **not in 4.7.2**, although the "latest" docs list them. — [PR #121394](https://github.com/godotengine/godot/pull/121394), [PR #120609](https://github.com/godotengine/godot/pull/120609); absence confirmed by local doctool and the `4.7-stable` `look_at_modifier_3d.cpp` (no `use_rest_for_limitation`)
- The author's guidance on picking a solver: TwoBoneIK3D and SplineIK3D are deterministic. In IterateIK3D, "deterministic" mode does not carry state between frames, so with few iterations "the end bone may never reach its goal". Deterministic IK "cannot avoid causing rotation with large angular velocities", and LimitAngularVelocityModifier3D is suggested to smooth that. — [Godot blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- The author on IterateIK solvers: FABRIK gives "good result when there are no limitations", CCDIK "good result for mechanical movements", Jacobian "good result for biological movements". A magnet/pole for iterative chains was deliberately left out as unstable. For controllable bend direction, use TwoBoneIK/SplineIK. — [PR #110120](https://github.com/godotengine/godot/pull/110120)

**Common base: `SkeletonModifier3D` (4.7.2)**
- Properties: `active: bool = true` and `influence: float = 1.0`. Virtuals: `_process_modification()`, `_process_modification_with_delta(delta)`, `_skeleton_changed(old, new)`, `_validate_bone_names()`. Method: `get_skeleton()`. Signal: `modification_processed`. Shared enums: `BoneAxis` (PLUS_X=0 … MINUS_Z=5), `BoneDirection` (… FROM_PARENT=6), `SecondaryDirection` (NONE=0, PLUS_X=1 … MINUS_Z=6, CUSTOM=7), `RotationAxis` (X, Y, Z, ALL, CUSTOM). — Local doctool (4.7.2)
- `influence`: "This value is used by Skeleton3D to blend, so the SkeletonModifier3D should always apply only 100% of the result". A custom `_process_modification_with_delta()` "must not apply influence to bone poses" because Skeleton3D applies it. — [SkeletonModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_skeletonmodifier3d.html)
- In the 4.7 source, when `influence < 1.0` Skeleton3D runs the modifier and then sets each touched bone to `modifier_pose_cache.interpolate_with(pose_cache, influence)`. That is a per-bone local-pose blend between the pre-modifier pose and the modified pose. — [skeleton_3d.cpp @4.7-stable `_process_modifiers`](https://github.com/godotengine/godot/blob/4.7-stable/scene/3d/skeleton_3d.cpp)
- Native subclasses (TwoBoneIK3D etc.) do **not** call a GDScript override of `_process_modification_with_delta`, so you can't subclass TwoBoneIK3D to hook pre/post steps. Use separate modifier nodes or the `modification_processed` signal instead. — [Issue #115886](https://github.com/godotengine/godot/issues/115886)

**`IKModifier3D`** (base of all IK solvers)
- `mutable_bone_axes: bool = true`, plus `clear_settings()`, `get_setting_count()`, `set_setting_count(n)`, `reset()`. — Local doctool (4.7.2); option added in [PR #111815](https://github.com/godotengine/godot/pull/111815) ("Allow Spring / IK to set mutable bone axes")

**`TwoBoneIK3D`** (use this for legs)
- Description: "Rotation based intersection of two circles inverse kinematics solver." It "requires a pole target" and "provides deterministic results by constructing a plane from each joint and pole target". If there are extra bones between the set bones, "their rotations are ignored", and the root-middle and middle-end lines are treated as virtual bones. Constraints: the middle bone must be a child of the root, and the end bone a child of the middle. — [TwoBoneIK3D docs](https://docs.godotengine.org/en/latest/classes/class_twoboneik3d.html)
- Per-setting API, all with `index`: `set_root_bone_name / set_middle_bone_name / set_end_bone_name` (int variants too), `set_target_node(i, NodePath)`, `set_pole_node(i, NodePath)`, `set_pole_direction(i, SecondaryDirection)`, `set_pole_direction_vector(i, Vector3)`, `set_use_virtual_end(i, bool)`, `set_extend_end_bone(i, bool)`, `set_end_bone_direction(i, BoneDirection)`, `set_end_bone_length(i, float)`. Property `setting_count`. — Local doctool (4.7.2)
- The scene-file / `set()` property paths with `setting_count = 1` are `settings/0/target_node`, `settings/0/pole_node`, `settings/0/root_bone_name`, `settings/0/middle_bone_name`, `settings/0/end_bone_name`, `settings/0/pole_direction`, `settings/0/pole_direction_vector`, `settings/0/use_virtual_end`, `settings/0/extend_end_bone`, `settings/0/end_bone/direction`, `settings/0/end_bone/length` (plus the int `*_bone` twins). — Local probe (`get_property_list()` on 4.7.2)
- On pole direction: "The pole is on the middle bone and will direct to the pole target… The pole direction and the forward vector shouldn't be colinear". A zero-length `pole_direction_vector` is "synonymous with SECONDARY_DIRECTION_NONE". — [TwoBoneIK3D docs](https://docs.godotengine.org/en/latest/classes/class_twoboneik3d.html)
- **The end bone ignores target rotation.** The core developer (TokageItLab) answered: "We have decided that this is the role of Constraint3D." — [Issue #112964](https://github.com/godotengine/godot/issues/112964). The matching 4.6 feature: BoneConstraint3D can reference a Node3D, and "Copy/ConvertTransformModifier3D… is useful for matching the tip bone of IK chain with IK target". — [PR #110336](https://github.com/godotengine/godot/pull/110336)
- **Verified on this skeleton** (4.7.2): one setting with thigh_l / calf_l / foot_l, a target Node3D 0.25 m above the rest foot, and a pole Node3D 1 m in front of the knee. The foot reached the target exactly, (0.089, 0.354, −0.036) vs target (0.089, 0.354, −0.036), and the knee moved forward from z = −0.001 to z = +0.28, toward the pole. The default `pole_direction` read back as 0 (NONE), and the bend still followed the pole node. With `influence = 0.5` the foot went to y = 0.174 (partial; the blend is rotational, so not a linear halfway point). — Local probe

**`ChainIK3D` / `IterateIK3D` / `FABRIK3D` / `CCDIK3D` / `JacobianIK3D` / `SplineIK3D`**
- ChainIK3D per-setting: root bone, end bone, `extend_end_bone`, end-bone direction/length, joint enumeration (`get_joint_count`, `get_joint_bone_name`). IterateIK3D adds `max_iterations = 4`, `min_distance = 0.001`, `angular_delta_limit = 0.0349 rad (2°)`, `deterministic = false`, a per-setting `target_node`, and per-joint `set_joint_rotation_axis`, `set_joint_limitation(JointLimitation3D)` (e.g. `JointLimitationCone3D.angle`, default π/2), `..._right_axis`, and `..._rotation_offset`. FABRIK3D, CCDIK3D and JacobianIK3D add nothing new. SplineIK3D uses `set_path_3d(i, NodePath)` and tilt options. — Local doctool (4.7.2)
- None of these are needed for feet or head. They are listed only for completeness.

**`LookAtModifier3D`** (4.4+; single bone)
- Properties (4.7.2 defaults): `bone_name`/`bone`, `target_node: NodePath`, `forward_axis = 4` (BONE_AXIS_PLUS_Z), `primary_rotation_axis = 1` (Vector3.AXIS_Y), `use_secondary_rotation = true`, `relative = false`, `origin_from = ORIGIN_FROM_SELF` (enum SELF=0, SPECIFIC_BONE=1, EXTERNAL_NODE=2), `origin_bone_name`, `origin_external_node`, `origin_offset = Vector3.ZERO`, `origin_safe_margin = 0.1`, `duration = 0.0`, `transition_type = 0`, `ease_type = 0`, `use_angle_limitation = false`, `symmetry_limitation = true`, `primary_limit_angle = 2π`, `secondary_limit_angle = 2π`, `primary/secondary_damp_threshold = 1.0`, plus positive/negative variants for the asymmetric case. Methods: `is_target_within_limitation()`, `is_interpolating()`, `get_interpolation_remaining()`. — Local doctool + local probe (4.7.2)
- From the docs: if you use several, "the modifier on the parent bone must be placed above the one on the child bone". `relative=false` applies rotation from the **rest** pose, "replacing the current pose", while `relative=true` applies on top of the current (animated) pose. `duration` is time-based interpolation that runs "when the target node changes or when an axis flips due to angle limitation". `origin_safe_margin`: if the target passes closer than this, interpolation is used to avoid angular-velocity spikes. Damp thresholds use B-spline damping (1.0 = none, 0.0 = always). ORIGIN_FROM_SPECIFIC_BONE: "choosing only the parent bone is recommended". `is_target_within_limitation()` should be read in response to `modification_processed`. Overshooting transitions (TRANS_BACK / ELASTIC / SPRING) can exceed limits. — [LookAtModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_lookatmodifier3d.html)
- **The symmetric limit angle is the full span, not the half-angle.** In 4.7-stable the code does `limit_angle = primary_limit_angle * 0.5f` (and the same for secondary). — [look_at_modifier_3d.cpp @4.7-stable, lines ~737/770](https://github.com/godotengine/godot/blob/4.7-stable/scene/3d/look_at_modifier_3d.cpp). Measured on the UAL Head with `primary_limit_angle = 70°` and damp 1.0: targets at 20°, 45°, 60°, 90° and 150° gave head yaw 20.0°, 35.0°, 35.0°, 35.0° and 35.0°. With `secondary_limit_angle = 40°`, a pitch target of 60° up gave 18.1° and 60° down gave −21.9° (about ±20° around the rest tilt). Damp 0.8 softened 45° to 31.5° and 90° to 34.0°; damp 0.5 gave 45° → 27.5°. — Local probe (4.7.2)
- **`is_interpolating()` returns the inverse in 4.7.** The source is `return Math::is_zero_approx(remaining);`, so it returns true when *not* interpolating. The probe saw `is_interpolating() == true` with `duration = 0`. It is fixed for 4.8. — [Issue #121421 (milestone 4.8)](https://github.com/godotengine/godot/issues/121421); [source @4.7-stable](https://github.com/godotengine/godot/blob/4.7-stable/scene/3d/look_at_modifier_3d.cpp); local probe
- Fixed in 4.7: with `relative=true`, time-based interpolation was skipped at the limit "flip" point in 4.6.stable. — [Issue #115584 (milestone 4.7)](https://github.com/godotengine/godot/issues/115584)

**`BoneConstraint3D` → `AimModifier3D`, `CopyTransformModifier3D`, `ConvertTransformModifier3D`**
- Per-setting: `apply_bone_name`, `reference_type` (REFERENCE_TYPE_BONE=0 / REFERENCE_TYPE_NODE=1), `reference_bone_name` or `reference_node: NodePath`, `amount` (per-setting weight). AimModifier3D adds `forward_axis`, `primary_rotation_axis`, `use_euler`, `use_secondary_rotation`, `relative`. CopyTransformModifier3D adds `copy_flags` (POSITION=1, ROTATION=2, SCALE=4), `axis_flags`, `invert_flags`, `additive`, `relative`. — Local doctool (4.7.2)
- AimModifier3D "works as a lightweight LookAtModifier allowing settings to be applied to multiple bones, but no advance options (limitation, timebased interpolation, origin setting)". — [PR #110336](https://github.com/godotengine/godot/pull/110336)

**`ModifierBoneTarget3D`** (4.5)
- Properties: `bone_name` / `bone`. — Local doctool
- It works like BoneAttachment3D, but it is a modifier, so it samples the bone **at its position in the modifier list**: "As long as the target is placed before the IK, the target position is updated before the IK." It does not track later modifiers, so its transform may differ from the final skeleton result. — [PR #106846](https://github.com/godotengine/godot/pull/106846)

**`BoneTwistDisperser3D`, `LimitAngularVelocityModifier3D`** (4.6)
- BoneTwistDisperser3D spreads an IK target's twist across ancestor bones (`setting_count` chains). — [PR #113284](https://github.com/godotengine/godot/pull/113284)
- LimitAngularVelocityModifier3D: `max_angular_velocity = 2π rad/s`, chains via `set_root_bone_name / set_end_bone_name`, `exclude`, `reset()`. — Local doctool. The author suggests putting it after deterministic or spline IK to smooth abrupt changes. — [PR #110120 discussion](https://github.com/godotengine/godot/pull/110120)

### Inferences
- For legs use **one `TwoBoneIK3D` with `setting_count = 2`** (L and R). For foot orientation use either a custom `SkeletonModifier3D` after it, or `CopyTransformModifier3D` (rotation from a Node3D). `FABRIK3D`/`CCDIK3D` buy nothing for a 2-bone leg and lose determinism and pole control.
- Targets must be Node3Ds. Create four `Marker3D`s (foot targets L/R, knee poles L/R) under the CharacterBody (not under the Skeleton) and move them every physics tick.
- Keep `mutable_bone_axes = true` (the default) unless a bone flips. This is a guess: it was the source of 4.6-dev error spam ([#113047](https://github.com/godotengine/godot/issues/113047), closed), and I found no guidance on when to turn it off.

### Gaps
- I couldn't confirm what `mutable_bone_axes` does in practice. There is no description text in the doctool output and it isn't explained on the fetched pages.
- I couldn't confirm the exact semantics of `CopyTransformModifier3D.relative` / `additive` with a NODE reference, i.e. whether the rotation is copied in model space or bone-local space. PR #110336 says "transfer transforms in ModelSpace", but I didn't test it. A "global option" for bone references (PR #120610) merged 2026-08 and is probably 4.8 only (milestone not checked).
- `ConvertTransformModifier3D` was not explored (not needed).

---

## 2. SkeletonModifier3D ordering and data flow; manual AnimationTree; reading poses

### Takeaway
Modifiers run **in child order under the Skeleton3D, once per skeleton update, after the AnimationMixer has written the pose**. The modified pose exists only between modifier processing and the `skeleton_updated` signal. Afterwards Skeleton3D **restores the unmodified (animated) pose**. Read IK results only in `skeleton_updated` or `modification_processed`. Read the *animated* foot positions (the IK input) in `_physics_process` right after `anim_tree.advance()`. With the AnimationTree advanced from `_physics_process`, either leave `modifier_callback_mode_process = IDLE` (the default, which the project currently uses) or switch to `MANUAL` and call `skeleton.advance(delta)` right after `anim_tree.advance(delta)`.

### Cited Findings
- SkeletonModifier3D: "If there is an AnimationMixer, a modification always performs after playback process of the AnimationMixer." — [SkeletonModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_skeletonmodifier3d.html)
- `Skeleton3D.modifier_callback_mode_process` (4.7.2 default **1 = IDLE**): PHYSICS (0) processes during physics frames, IDLE (1) during process frames, and MANUAL (2): "Do not process modification. Use advance() to process the modification manually." `advance(delta)`: "Manually advance the child SkeletonModifier3Ds… The delta is temporarily accumulated in the Skeleton3D, and the deferred process uses the accumulated value". — [Skeleton3D docs](https://docs.godotengine.org/en/latest/classes/class_skeleton3d.html); default value from local doctool / probe
- `skeleton_updated`: "Emitted when the final pose has been calculated… This means that all SkeletonModifier3D processing is complete." `pose_updated` does not fire during the update, so it doesn't see modifier changes. `get_bone_pose()` / `get_bone_global_pose()`: "the final pose can get overridden by modifiers in the deferred process". — [Skeleton3D docs](https://docs.godotengine.org/en/latest/classes/class_skeleton3d.html)
- `modification_processed`: "If you want to get the modified bone pose by the modifier, you must use Skeleton3D.get_bone_pose() or Skeleton3D.get_bone_global_pose() at the moment this signal is fired." — [SkeletonModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_skeletonmodifier3d.html)
- Source (4.7-stable): the update saves `bones_backup` ("Store unmodified bone poses"), calls `_process_modifiers()` (iterating `modifiers` in order and calling `force_update_all_dirty_bones()` after each), emits `skeleton_updated`, uploads skin transforms, then "Restore unmodified bone poses". `_process_modifiers()` passes the accumulated `update_delta` and resets it to 0 afterwards. — [skeleton_3d.cpp @4.7-stable](https://github.com/godotengine/godot/blob/4.7-stable/scene/3d/skeleton_3d.cpp)
- Measured: reading the Head pose outside the signal returned yaw 0.0° (the animated pose), while reading inside `skeleton_updated` returned the LookAt result (e.g. 35°). — Local probe (4.7.2)
- The editor's Skeleton3D gizmos show the pre-modifier pose. This is intentional. — [Issue #117350](https://github.com/godotengine/godot/issues/117350)
- ModifierBoneTarget3D samples the pose at its slot in the chain, which is how you feed one modifier's output into a later modifier's target. — [PR #106846](https://github.com/godotengine/godot/pull/106846)
- Deterministic IK can produce large angular velocities. Add LimitAngularVelocityModifier3D after it. — [Godot blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- Third-party guide's suggested stack: AnimationTree FK → two-bone IK L → two-bone IK R → look-at (head/neck) → spring/jiggle. Run foot raycasts in `_physics_process`. — [StraySpark blog (unofficial; it admits class names "shifted across late betas")](https://www.strayspark.studio/blog/godot-46-inverse-kinematics-procedural-animation)
- A Godot project reports that probes written and read in the same `_process` call return the previous physics tick's result, so the plant lags at speed. The fix was to move the probing into the physics step. — search-result summary of [decentraland/godot-explorer PR #3056](https://github.com/decentraland/godot-explorer/pull/3056) (not fetched in full)

### Inferences
- **Recommended child order under `Skeleton3D`** for this project. The existing modifiers are HandGrip (fingers), HitJolt (spine_01..Head spring, on the dummy) and the ragdoll PhysicalBoneSimulator3D (last).
  1. `PelvisOffset` (custom SkeletonModifier3D): lowers the pelvis.
  2. `LegIK` (`TwoBoneIK3D`, 2 settings).
  3. `FootAlign` (custom SkeletonModifier3D, or `CopyTransformModifier3D`): tilts foot_l/foot_r to the ground normal.
  4. `LookSpine` (`LookAtModifier3D` on spine_03), `LookNeck` (neck_01), `LookHead` (Head): parent before child, as the docs require.
  5. `HandGrip`: independent bones; anywhere after the mixer is fine.
  6. `HitJolt`, if the player gets one: after the look-at so the jolt is added on top of the looking head.
  7. `PhysicalBoneSimulator3D` (ragdoll): last, so ragdoll overrides everything when active.
- Timing. The AnimationTree is advanced in `_physics_process`; the modifiers run in the deferred skeleton update (IDLE). This order works:
  1. In `_physics_process`: call `anim_tree.advance(delta)`.
  2. Read the animated foot transforms with `skeleton.get_bone_global_pose(foot)`. Outside the signal this is the **pure animated pose**, which is exactly the IK input you want.
  3. Raycast and update the target / pelvis-offset nodes.
  4. The skeleton processes the modifiers in the next deferred update.

  Since poses are restored after each update, IK never accumulates. Even if idle frames outnumber physics ticks, re-running the modifiers on the same animated pose gives the same result.
- Choose `MANUAL` (and call `skeleton.advance(delta)` right after `anim_tree.advance(delta)`) if you want modifier deltas (LookAt `duration`, LimitAngularVelocity, HitJolt springs, custom smoothing) to be physics-locked and pause/slow-mo-consistent with the F2/F3/"." debug controls. Caveats:
  - MANUAL also stops the PhysicalBoneSimulator3D unless you advance it.
  - Calling `advance()` twice per tick accumulates the deltas.
- Do any smoothing of targets in `_physics_process` (script-owned state), not inside the modifier. Modifiers may be called with `delta = 0.0` at init ([SkeletonModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_skeletonmodifier3d.html)).

### Gaps
- I didn't test whether `modifier_callback_mode_process = PHYSICS` runs the modifiers in the same physics frame as an AnimationTree advanced in `_physics_process`, i.e. whether the deferred update lands before render. It is likely but unverified.
- I didn't test how PhysicalBoneSimulator3D behaves under MANUAL mode.

---

## 3. Foot IK recipe (stairs/slopes, pelvis offset, foot alignment, smoothing, gating)

### Takeaway
Raycast down from above each **animated** foot. Set each foot target to hit point + (animated ankle height above the animated ground plane). Lower the pelvis by the larger downward correction, clamped to about 0.3–0.45 m. Solve both legs with TwoBoneIK3D using knee poles in front of the knees. Then rotate each foot by the delta between the ground normal and up. Smooth the pelvis offset and the foot offsets with critically damped springs or exponential lerp. Fade the whole thing with `influence` (one scalar), using planted detection from the animated foot height and velocity (no foot-plant curves are available). Turn it off for rolls, backsteps, airborne, ragdoll and (optionally) attacks.

### Cited Findings
- Common pattern: a raycast per foot with the IK target pinned to the hit point and the foot rotated to the surface normal; raycasts and IK in `_physics_process`; a pole target in front of the knee. The pelvis is the usual fix when one foot is lower ("pelvis drops to let the lower foot reach"). A dead zone of about 1–2 cm on the target stops micro-oscillation on flat ground. — search-result synthesis of [StraySpark blog](https://www.strayspark.studio/blog/godot-46-inverse-kinematics-procedural-animation), [degoldschmidt/rpg-test PR #2 "Add foot IK for slopes and stairs"](https://github.com/degoldschmidt/rpg-test/pull/2), [Moonjump forum thread on IK foot placement](https://moonjump.com/forum/animating/ik-foot-placement-on-uneven-terrain-what-s-your-actual-production-approach-c5d53d) (the dead-zone and pelvis claims come from search snippets; pages not fetched in full)
- StraySpark example values (unofficial): ray from `target + UP * ray_length` to `target + DOWN * ray_length` with `ray_length = 1.0`; `query.collide_with_areas = false`; `target.global_position = hit.position + Vector3.UP * foot_offset` with `foot_offset = 0.08` ("ankle height above ground"); foot basis built from the hit normal; "Smooth the target position over a couple of frames." It gives no pelvis offset or max step. — [StraySpark blog](https://www.strayspark.studio/blog/godot-46-inverse-kinematics-procedural-animation)
- Unreal's production Foot Placement node offers these pelvis settings: a **Max Offset** that "caps how far the pelvis can move vertically from the input pose" (past it, feet may not reach the plant plane); interpolation via spring state (stiffness/damping); **Horizontal rebalancing** of the pelvis; and a max horizontal adjustment, past which the feet first roll, then slide. Speed thresholds blend the effect by speed. — [UE API: FFootPlacementPelvisSettings](https://dev.epicgames.com/documentation/unreal-engine/API/Plugins/AnimationWarpingRuntime/FFootPlacementPelvisSettings) (search-result summary; the defaults page returned 403 / 404, so **no UE default numbers confirmed**)
- TwoBoneIK3D ignores target rotation, so foot orientation must be a constraint or custom step after the IK. — [Issue #112964](https://github.com/godotengine/godot/issues/112964), [PR #110336](https://github.com/godotengine/godot/pull/110336)
- **UAL skeleton facts** (model space; the character faces **+Z** in model space, toes at +Z). The 0.104 m figure is the rest ankle height above the sole (rest pose).
  - pelvis at y = 0.917
  - thigh_l (0.089, 0.932, 0.001), calf_l (0.089, 0.532, −0.001), so thigh is 0.40 m
  - foot_l (0.089, 0.104, −0.036), so calf is 0.43 m
  - ball_l (0.089, 0.015, 0.113)
  - Bones are Y-along-bone. The leg bones' local −Z points forward: calf_l local Z = (0, 0.08, −1).
  - Head local Z = (0, −0.03, 1), i.e. forward.
  - **`root` bone is rotated**: its local Y = model −Z and local Z = model +Y. So a "down" pelvis offset must be converted into the pelvis' parent space, not written as `Vector3(0, −d, 0)`.

  — Local probe (4.7.2, `get_bone_global_rest`)
- A knee pole placed at calf + (0, 0, +1) m (model space, forward) bends the knee forward correctly with the default pole direction. — Local probe
- One 4.7.2 user saw TwoBoneIK3D bend an arm oddly unless a custom pole direction was set, and then the arm twitched when the camera moved. No resolution was posted. — [Godot forum: "Two Bone IK3D bending in a weird way"](https://forum.godotengine.org/t/two-bone-ik3d-bending-in-a-weird-way/143334). Target and pole must be different nodes, or "nothing will happen". — [Godot forum #132879](https://forum.godotengine.org/t/i-want-to-know-why-the-joints-dont-work-with-twoboneik3d/132879)
- A 4.6 user reported a TwoBoneIK3D arm swinging backwards when the spine bends (suspected skeleton-space solve). Unanswered. — [Godot forum #134703](https://forum.godotengine.org/t/twoboneik3d-on-avatar-swings-arm-backwards-when-spine-bends-but-target-is-reaching-for-the-ground/134703) (search snippet only)
- Open leak in 4.7.2: freeing a TwoBoneIK3D leaks about 184 B per instance. It is irrelevant for one persistent player, but matters if enemies with IK are spawned and freed repeatedly. — [Issue #125673](https://github.com/godotengine/godot/issues/125673)

### Inferences (implementation-ready recipe; parameter values are starting points, not sourced from a production game)

**Nodes** (under the CharacterBody3D or the CharacterModel, *not* under the Skeleton): `FootTargetL/R` and `KneePoleL/R` (Marker3D). Under the Skeleton3D, in this order: `PelvisOffset` (custom), `LegIK` (TwoBoneIK3D, 2 settings), `FootAlign` (custom).

```gdscript
# LegIK setup (or author it in the .tscn with settings/0/..., settings/1/...)
leg_ik.setting_count = 2
for i in 2:
    var s := ["l", "r"][i]
    leg_ik.set_root_bone_name(i, "thigh_" + s)
    leg_ik.set_middle_bone_name(i, "calf_" + s)
    leg_ik.set_end_bone_name(i, "foot_" + s)
    leg_ik.set_target_node(i, leg_ik.get_path_to(foot_targets[i]))
    leg_ik.set_pole_node(i, leg_ik.get_path_to(knee_poles[i]))
```

**Per physics tick** (after `anim_tree.advance(delta)`, so the skeleton holds the pure animated pose):
1. For each foot, `anim_foot = skel.global_transform * skel.get_bone_global_pose(foot)` and `anim_ball = …ball`. Animated ankle height above the character's ground plane: `h = anim_foot.origin.y - body.global_position.y` (about 0.10 m when planted, larger mid-swing). This keeps the swing arc: only the ground *difference* is corrected.
2. Ray from `anim_foot.origin + UP * 0.5` to `anim_foot.origin - UP * (0.5 + max_drop)`. Exclude the player body, use the environment collision mask only, `collide_with_areas = false`. Optionally do a second ray under `ball_*` for toe placement on stair edges.
3. `ground_delta = hit.position.y - body.global_position.y`, clamped to `[-max_drop, +max_raise]` (e.g. −0.40 / +0.35 m; human step about 0.18 m). Ignore hits whose normal has `normal.y < cos(50°)` (walls / riser faces).
4. Pelvis offset = `min(0, min(delta_l, delta_r))`, so the pelvis only ever lowers. Clamp to about −0.35 m, then spring-smooth (critically damped, about 10–15 Hz natural frequency, or `lerp` with rate 10–15/s). Smooth faster going down than up so the character doesn't float on step-downs.
5. Foot target = `anim_foot.origin + UP * (ground_delta_smoothed - pelvis_offset_smoothed)`, i.e. world position. With a dead zone of about 1–2 cm on `ground_delta` to avoid jitter.
6. Knee poles = calf position + body forward × 0.5–1.0 m (+ a little outward). Rotate them with the body, not the camera, to avoid the "twitch with camera" symptom above.
7. The foot rotation target is `Quaternion(Vector3.UP, smoothed_normal)` (shortest arc), clamped to about 30–35° tilt, slerped at about 10–15/s.

**PelvisOffset modifier** (custom, before LegIK):
```gdscript
func _process_modification_with_delta(_d: float) -> void:
    var sk := get_skeleton()
    var parent := sk.get_bone_parent(pelvis)  # 'root' (rotated -90° X in this rig)
    var down_model := Vector3(0, offset, 0) / sk.global_transform.basis.get_scale()  # world->model scale if any
    var local := sk.get_bone_global_pose(parent).basis.inverse() * down_model
    sk.set_bone_pose_position(pelvis, sk.get_bone_pose_position(pelvis) + local)
```
(Write the full result. Don't multiply by influence: Skeleton3D does that.)

**FootAlign modifier** (custom, after LegIK). Read the post-IK `foot` global pose and pre-multiply its basis by the model-space tilt quaternion (ground normal vs up, converted into model space). Write it back via `set_bone_pose_rotation(foot, parent_global.basis.inverse() * new_global_basis)`. The tilt is additive, so the animated heel/toe roll is kept.

Alternative: a `CopyTransformModifier3D` setting with `reference_type = NODE` → FootTarget, copy rotation only. But that *replaces* the animated foot rotation, and the target basis would have to include the animated roll. Untested.

**Gating / fading:** drive one `ik_weight` (0..1) and set `leg_ik.influence = foot_align.influence = pelvis.influence = ik_weight`. Alternatively, scale `pelvis_offset` and `ground_delta` by the weight, which is cleaner since influence blends local rotations.
- Weight → 1 (about 0.15 s): grounded and in idle / walk / run / sprint / strafe / lock-on locomotion.
- Weight → 0 (about 0.08–0.1 s): roll, backstep, jump / fall, ragdoll, hitstun knockdown.
- For attacks, either keep it at about 0.5–1 (souls attacks are mostly planted lunges) or fade it out during clips with big foot travel.

Data-driven per-action: add a `foot_ik` flag/weight to `ActionData` in `data/actions/` (fits the project rule that feel values live in `data/`).

**Planted detection** (no foot-plant curves in the UAL clips; Godot has no built-in "curve" track for this, though you could add a float Value/Method track or bake one):
- A foot is "planted" when `h < 0.12–0.14 m` and its horizontal speed in model space is below about 0.3–0.5 m/s.
- Only planted feet get the full ground_delta. Swinging feet get ground_delta blended by `1 - smoothstep(0.12, 0.25, h)`, so feet don't get pulled into stair risers mid-stride.
- Feet use the max of their own correction and the pelvis drop.

**Limits:** max pelvis drop about 0.35–0.4 m (around 40% of the 0.83 m leg length 0.40 + 0.43). Max foot raise about 0.35 m. The ray starts 0.5 m above the foot. Beyond the limit, clamp, and accept that the foot hovers or penetrates. These are heuristics; UE exposes the same "Max Offset" concept but I could not retrieve its default.

**Verification hook** (fits project conventions): add an `arena.tscn -- --footik` scripted run up and down a stair block and a 20–30° ramp. Log foot-to-ground error per frame (read in `skeleton_updated`) and add it to `SMOKE_SCENES` checks.

### Gaps
- I found no official Godot foot-IK demo or tutorial for the 4.6 IK nodes. The 4.6 article says tutorials "will need more time", and its two demo zips (adjusted-ik, magnet-ik) are not about feet.
- I found no authoritative production numbers (UE Foot Placement defaults, GDC talks) for spring stiffness, max offsets or trace lengths. The values above are engineering heuristics.
- I didn't test the CopyTransformModifier3D foot-alignment route on 4.7.2.

---

## 4. Head look-at recipe (lock-on target; splitting across spine_03 / neck_01 / Head)

### Takeaway
Use `LookAtModifier3D` on Head with:
- `forward_axis = BONE_AXIS_PLUS_Z` (the default; verified as the face direction on the UAL Head)
- `primary_rotation_axis = AXIS_Y` (yaw)
- `relative = true` (keep the animated head motion)
- `use_angle_limitation = true`, `symmetry_limitation = true`
- **remember the limits are full spans**: ±70° yaw needs `primary_limit_angle = deg_to_rad(140)`, ±35° pitch needs `secondary_limit_angle = deg_to_rad(70)`
- damp thresholds about 0.7–0.8
- `origin_from = ORIGIN_FROM_SPECIFIC_BONE` with `neck_01` (parent), or an external eye-height node
- `duration` about 0.2–0.4 s

Split the turn by adding LookAt modifiers on spine_03 and neck_01 first (parent before child), each with smaller limits and/or partial `influence`. Toggle by setting `target_node` and fading `influence`, not `active`.

### Cited Findings
- LookAtModifier3D is intended for "moving a character's head toward the player". Parent-bone modifiers must come before child-bone modifiers. `relative=true` rotates relative to the current pose; `false` relative to rest, replacing the pose. `origin_offset` is useful "for keeping several bones, such as eyes, facing the same direction". — [LookAtModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_lookatmodifier3d.html)
- Defaults (4.7.2): `forward_axis = 4` (+Z), `primary_rotation_axis = 1` (Y), `use_secondary_rotation = true`, `relative = false`, `use_angle_limitation = false`, `symmetry_limitation = true`, limits 2π, damp thresholds 1.0, `origin_safe_margin = 0.1`, `duration = 0`. — Local probe
- Measured on the UAL Head (origin neck_01, symmetric limits 70°/40°): yaw clamps at **35°** and pitch at about **±20°**, i.e. half the set value. Below the limit, tracking was exact (20° → 20.0°). — Local probe; [source `* 0.5f`](https://github.com/godotengine/godot/blob/4.7-stable/scene/3d/look_at_modifier_3d.cpp)
- `duration` interpolation runs when `target_node` changes or on a limit flip. In 4.6.stable it was skipped with `relative=true` at the flip; fixed in 4.7. — [LookAtModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_lookatmodifier3d.html), [Issue #115584](https://github.com/godotengine/godot/issues/115584)
- `is_target_within_limitation()` is "useful for clearing `target_node` when the target is out of range". Read it on `modification_processed`. — [LookAtModifier3D docs](https://docs.godotengine.org/en/latest/classes/class_lookatmodifier3d.html)
- `is_interpolating()` is inverted in 4.7 (true = not interpolating). Use `get_interpolation_remaining() > 0.0` instead. — [Issue #121421](https://github.com/godotengine/godot/issues/121421)
- Older 4.4-era bugs have since been closed: error spam with `origin_from = SpecificBone` ([#99510](https://github.com/godotengine/godot/issues/99510)) and wrong rest-space translation when the parent bone is rotated ([#104216](https://github.com/godotengine/godot/issues/104216)).
- Third-party starting values: `max_yaw_deg = 70`, `turn_speed = 6` (lerping a head-target node toward the clamped point). No pitch limit was given. — [StraySpark blog](https://www.strayspark.studio/blog/godot-46-inverse-kinematics-procedural-animation)
- AimModifier3D is the lightweight multi-bone alternative, but without limits, time interpolation or origin options. — [PR #110336](https://github.com/godotengine/godot/pull/110336)
- The project's HitJolt already spreads a procedural bend over spine_01 0.2 / spine_02 0.3 / spine_03 0.3 / neck_01 0.1 / Head 0.15. — `scripts/dummy/hit_jolt.gd` (local)

### Inferences (implementation-ready)
- **Node setup** (Skeleton3D children, after the leg IK and before HitJolt / ragdoll):
  - `LookSpine` on spine_03: `primary_limit_angle = 40°` (±20°), `secondary_limit_angle = 20°` (±10°), `influence ≈ 0.3–0.4`.
  - `LookNeck` on neck_01: `primary 60°` (±30°), `secondary 40°` (±20°), `influence ≈ 0.5`.
  - `LookHead` on Head: `primary 100–140°` (±50–70° *total including parents* is enough), `secondary 60–70°` (±30–35°), `influence 1.0`, damp 0.75.

  All with `relative = true`, `forward_axis = +Z`, `primary_rotation_axis = Y`, `origin_from = SPECIFIC_BONE` (each bone's parent: spine_02 / spine_03 / neck_01) or `SELF`. Because each child re-aims from its already-rotated parent, the head "finishes" whatever the spine and neck didn't, and the total stays bounded by the head limit relative to its parent. Partial `influence` on the parents gives the classic graded spread. The verified result is single-bone only; the three-bone split is untested.
- **Target node**: one `LookTarget` Marker3D that the lock-on code places at `target.lock_point()` (the project's `lockable` API). Smooth its position in `_physics_process` (exponential lerp, about 8–12/s) so target switches don't snap. The modifier's own `duration` (0.25 s, `TRANS_SINE`/`EASE_IN_OUT`) also blends when `target_node` changes.
- **Enable/disable**: keep the modifiers active and fade a script-owned weight. Set `influence = w` on all three, with w → 1 over about 0.25 s when locked on and in locomotion/idle, and w → 0 over about 0.1–0.15 s during rolls, backsteps, attacks (the attack animation owns the head), stagger, ragdoll, or when `is_target_within_limitation()` is false for more than about 0.3 s (target behind). Toggling `active` snaps the pose. Clearing `target_node` triggers the time interpolation.
- **Pitfalls**: limits are full spans (×0.5). Don't put the look-at after HitJolt (the jolt would be overwritten if `relative=false`). With `relative=false` the head ignores animation (stiff head during runs). Don't use a child bone as `origin_bone` (the docs warn of a mismatch). For eyes, the UAL mannequin has no eye bones: its 65 bones are root, pelvis, spine_01..03, neck_01, Head, arms/fingers, and thigh/calf/foot/ball/ball_leaf per side (local probe). Skip eyes.

### Gaps
- I didn't measure the multi-bone (spine_03 / neck_01 / Head) chained LookAt behaviour, or its interaction with `relative=true` and partial influence.
- I found no official Godot demo of LookAtModifier3D head tracking with limits. Values are heuristics plus the measured symmetric-limit behaviour.

---

## 5. Examples, demos, release notes, known bugs

### Takeaway
The official material is the 4.6 blog post, the class reference, and the PR descriptions by TokageItLab (with demo zips on IK target matching and twist). There is no official foot-IK or head-look demo. Known 4.7.2 issues that matter here:
- LookAt `is_interpolating()` is inverted.
- `use_rest_for_limitation` is 4.8-only.
- TwoBoneIK3D leaks on free.
- Editor gizmos show the pre-modifier pose (by design).
- Native IK subclasses can't be hooked via GDScript virtuals.

### Cited Findings
- Release article with class tree, determinism notes, and demo zips `adjusted-ik-3d-demo.zip` (BoneConstraint3D adjustments) and `magnet-ik-3d-demo.zip` (2-pass deterministic FABRIK magnet). — [Godot blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- Design PRs: [#110120 IKModifier3D](https://github.com/godotengine/godot/pull/110120) (4.6), [#110336 BoneConstraint3D Node3D reference](https://github.com/godotengine/godot/pull/110336) (4.6, demo `ik_test_match_target.zip`), [#106846 ModifierBoneTarget3D](https://github.com/godotengine/godot/pull/106846) (4.5), [#113284 BoneTwistDisperser3D](https://github.com/godotengine/godot/pull/113284) (4.6), [#111815 mutable bone axes](https://github.com/godotengine/godot/pull/111815).
- Bugs and issues:
  - [#121421](https://github.com/godotengine/godot/issues/121421): `is_interpolating` inverted, fixed in 4.8.
  - [#115584](https://github.com/godotengine/godot/issues/115584): LookAt relative + interpolation, fixed in 4.7.
  - [#125673](https://github.com/godotengine/godot/issues/125673): TwoBoneIK3D/SpringBone memory leak on free, open, reproduced on 4.7.2.
  - [#115886](https://github.com/godotengine/godot/issues/115886): native IK subclass virtuals not called.
  - [#117350](https://github.com/godotengine/godot/issues/117350): gizmos show the pre-modifier pose, intentional.
  - [#112964](https://github.com/godotengine/godot/issues/112964): end bone ignores target rotation, by design.
  - [#113047](https://github.com/godotengine/godot/issues/113047): `mutable_bone_axis` error spam in 4.6.dev, closed.
  - [#117724](https://github.com/godotengine/godot/issues/117724): SplineIK crash with a 1-point curve, closed.
  - [#119664](https://github.com/godotengine/godot/issues/119664): JointLimitation3D gizmo mismatch, closed via #121394 (4.8).
- Community: forum threads on TwoBoneIK3D setup issues ([#132879](https://forum.godotengine.org/t/i-want-to-know-why-the-joints-dont-work-with-twoboneik3d/132879), [#143334](https://forum.godotengine.org/t/two-bone-ik3d-bending-in-a-weird-way/143334), [#134703](https://forum.godotengine.org/t/twoboneik3d-on-avatar-swings-arm-backwards-when-spine-bends-but-target-is-reaching-for-the-ground/134703)). There is a pre-4.6 thread on doing foot IK in 4.4 without these nodes: [Godot forum: How to implement foot/leg IK in Godot 4.4](https://forum.godotengine.org/t/how-to-implement-foot-leg-ik-in-godot-4-4/112274) (not fetched).

### Inferences
- Stay on 4.7.2 (per CLAUDE.md). Work around `is_interpolating()` and avoid `use_rest_for_limitation`. When upgrading to 4.8, re-check the LookAt limit semantics, since `use_rest_for_limitation` changes the limit reference space.

### Gaps
- I didn't search YouTube tutorials (the forum mentions an unnamed TwoBoneIK3D setup tutorial).
- I didn't download or inspect the demo zips from the PRs and the blog.
