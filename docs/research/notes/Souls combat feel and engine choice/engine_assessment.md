# Engine assessment for a solo, AI-assisted, third-person Souls-like melee prototype (macOS, Xbox pad + keyboard), as of December 2026

Scope note: research run on 2026-12-05. Sources were fetched or searched this session unless they are marked **[doc not re-fetched]**. Those are long-standing official doc pages cited for well-known baseline features. The writer should treat them as reliable but unverified for December 2026 wording. Beta, experimental and dev-snapshot items are flagged inline.

## 1. Current version status (Dec 2026) and animation-relevant additions

### Takeaway
Current stable versions are Godot 4.7.x (4.8 is at beta 5 / RC stage), Unity 6.3 LTS and 6.5 Supported (6.7 LTS is "coming soon"), and Unreal Engine 5.8 (the last planned UE5 major release). Godot added the most animation features relevant to this prototype over 2025–2026: the SkeletonModifier3D family, real IK in 4.6, and Jolt as the default physics engine in 4.6.

### Cited Findings
**Godot**
- Godot 4.6 made Jolt non-experimental and the default physics engine for *new* 3D projects. Existing projects are not migrated, and the notes warn that results will differ. 4.6 also brought back IK through `IKModifier3D` and its solvers `TwoBoneIK3D`, `SplineIK3D`, `FABRIK3D`, `CCDIK3D` and `JacobianIK3D`, plus twist and angular-velocity constraints. Animation constraints can now target Node3Ds, for example to make an arm reach a weapon. The page says documentation is "still in progress". — [Godot 4.6 release page](https://godotengine.org/releases/4.6/)
- 4.6 shipped in late January 2026. — [Digital Production, 2026-01-28](https://digitalproduction.com/2026/01/28/godot-4-6-arrives-with-major-cg-friendly-updates/); [CG Channel, 2026-01-27](https://www.cgchannel.com/?p=173665)
- SkeletonModifier3D history according to the official IK article (16 Dec 2025):
  - 4.4 added `LookAtModifier3D` and `RetargetModifier3D`. `RetargetModifier3D` preserves imported bone rests.
  - 4.5 added `SpringBoneSimulator3D` and `BoneConstraint3D`, with the subclasses `AimModifier3D`, `ConvertTransformModifier3D` and `CopyTransformModifier3D`.
  - 4.6 added `IKModifier3D`, `TwoBoneIK3D`, `ChainIK3D`, `SplineIK3D`, `IterateIK3D`, `FABRIK3D`, `CCDIK3D`, `JacobianIK3D`, `BoneTwistDisperser3D` and `LimitAngularVelocityModifier3D`. That makes 19 new modifiers between 4.4 and 4.6.
  - `TwoBoneIK3D` is always deterministic. Deterministic IK can produce large angular velocities, and the article suggests `LimitAngularVelocityModifier3D` to damp them. Tutorials "will take more time". — [Godot blog: Inverse kinematics returns to Godot 4.6](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
  - **Conflict:** the same article and a secondary summary say the `SkeletonModifier3D` *base class* arrived in 4.4. My recollection is that it, and `PhysicalBoneSimulator3D`, arrived in 4.3. I did not verify the 4.3 date this session. — [desdelinux summary](https://blog.desdelinux.net/en/Godot-4.6-release-Jolt-Physics-IK-modern-theme/)
- Godot 4.7 ("Lights, Camera, Action!") went stable around 18–19 June 2026. Its animation changes are minor: collapsible track groups, `Tween.tween_await()`, and transformable Controls. — [Godot 4.7 release page](https://godotengine.org/releases/4.7/); [GameFromScratch](https://gamefromscratch.com/godot-4-7-released/); [Digital Production](https://digitalproduction.com/2026/06/23/godot-4-7-turns-up-hdr/)
- 4.7 input changes: an "Ignore Joypad on Unfocused Application" setting (off by default), device IDs for keyboard and mouse, and gyro/accelerometer reading. — [Godot 4.7 release page](https://godotengine.org/releases/4.7/)
- Latest 4.7 patch is 4.7.2 (18 Aug 2026), per Wikipedia (a secondary source). — [Wikipedia](https://en.wikipedia.org/wiki/Godot_(game_engine))
- **Beta:** Godot 4.8 beta 5 was published 24 Nov 2026 and is "our last (probably) development snapshot". All release blockers are resolved, and the next linked post is "Release candidate: Godot 4.8 RC 1". The .NET build of 4.8 requires .NET 10 or newer. No animation or physics headlines were recapped in beta 5. — [Godot 4.8 beta 5](https://godotengine.org/article/dev-snapshot-godot-4-8-beta-5/)
- 4.8 dev 4 added Trail3D, which is relevant to sword trails. — [search summary of 4.8 dev snapshots](https://godotengine.org/article/dev-snapshot-godot-4-8-dev-4/)

**Unity**
- Unity 6.3 LTS became available on 4 Dec 2025. It is the first LTS since 6.0 and is supported until December 2027. — [Unity blog](https://unity.com/blog/unity-6-3-lts-is-now-available)
- Unity 6.5 is a "Supported" release. Unity 6.7 LTS is "coming soon" with "CoreCLR foundations". — [Unity 6.5 announcement](https://discussions.unity.com/t/unity-6-5-is-now-available/1723176); [Unity releases](https://unity.com/releases/unity-6-releases)

**Unreal**
- UE 5.7 (Nov 2025) added Motion Matching integration with Choosers (**Experimental**), a refactored Animation Mode, and a Footplacement Control Rig node in the Game Animation Sample. — [UE 5.7 release notes](https://dev.epicgames.com/documentation/unreal-engine/unreal-engine-5-7-release-notes); [GASP 5.7 update](https://www.unrealengine.com/en-US/tech-blog/explore-the-updates-to-the-game-animation-sample-project-in-ue-5-7)
- UE 5.8 was released in June 2026; the forum post is dated 17 June and the news page 23 June. It is "the last planned release of Unreal Engine 5" as Epic moves to UE6. It ships an integrated MCP plugin that connects LLMs to the editor. MegaLights became Production Ready. — [UE 5.8 news](https://www.unrealengine.com/news/unreal-engine-5-8-is-now-available); [forum](https://forums.unrealengine.com/t/unreal-engine-5-8-released/2729274); [PC Gamer](https://www.pcgamer.com/au/software/unreal-engine-5-8-launches-with-improved-terrain-and-vegetation-tools-a-lumen-lite-option-for-faster-global-illumination-and-for-the-times-we-now-live-in-an-open-standard-plugin-for-llm-systems/)
- A 5.8.1 hotfix exists. — [forum](https://forums.unrealengine.com/t/5-8-1-hotfix-released/2738864)
- Mover (the new movement component) is still **Experimental** in 5.8. An Epic forum post says "We intended to hit beta for 5.8 but weren't quite ready for prime time." — [forum: Mover roadmap](https://forums.unrealengine.com/t/any-roadmap-updates-on-mover/2833898); [forum: Mover and root motion in 5.7](https://forums.unrealengine.com/t/mover-and-root-motion-in-5-7/2681951)

### Inferences
- For a prototype started in December 2026, Godot 4.7.2 is the safe stable target. 4.8 RC/stable is likely within weeks, and moving a small project up should be low-risk.
- The IK classes are new (4.6) and lightly documented, so expect to read the class reference or the source.

### Gaps
- When I fetched the UE 5.8 release-notes URL, the page title read "Unreal Engine 5.9 Release Notes" with the body truncated. A 5.9 preview may exist, which would conflict with "5.8 is the last UE5 release". This is unverified, so treat UE 5.8 as current.
- No dedicated Unity 6.4 or 6.5 release dates were found. I found no evidence of a new Unity animation system shipping in Unity 6.x; Mecanim/Animator remains the shipping system as far as I found.

## 2. Skeletal animation: import, retargeting, state machines, layering, events

### Takeaway
All three engines cover the full feature set. Unreal has the richest tooling (IK Retargeter, Montages with sections and notifies, Motion Matching), but it is GUI and binary-asset heavy. Unity's Humanoid/Mecanim is the most mature at "drop in Mixamo-style clips and retarget". Godot's import-time BoneMap + SkeletonProfileHumanoid works but has documented pitfalls around rests and silhouettes. For hitbox and cancel windows, each engine has a first-class mechanism: Godot Call Method tracks, Unity Animation Events, and UE Anim Notifies / Notify States.

### Cited Findings
**Godot (4.7 docs)**
- Retargeting setup:
  - Retargeting happens at import. In the advanced import dialog you set a `BoneMap` with `SkeletonProfileHumanoid`, which auto-maps bones by English name patterns.
  - Options: Remove Tracks (Unimportant Positions, Unmapped Bones), Bone Renamer and "Unique Node" for a stable skeleton path. Rest Fixer offers Apply Node Transform, Normalize Position Tracks (scales root motion by Hips height to reduce foot sliding), Overwrite Axis and Fix Silhouette.
  - Overwrite Axis is "the most important option" for sharing animations across models, but it "can produce horrible results" if the original rests matter. Fix Silhouette is for A-pose models but has limits with bone roll and large silhouette differences. — [Godot docs: Retargeting 3D skeletons (4.7)](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- `RetargetModifier3D` (4.4+) retargets at runtime while keeping the original rests. — [Godot IK blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- State machines and blending: AnimationTree with `AnimationNodeStateMachine`, `AnimationNodeBlendSpace2D`, BlendTree nodes (OneShot, Blend2 with per-bone filters for upper/lower-body masks), and Transition. — [Godot docs: Using AnimationTree](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) **[doc not re-fetched]**
- Animation events: Call Method tracks fire per `callback_mode_method`.
  - Deferred (the default) batches calls until after animation processing, which avoids bugs from deleting nodes mid-playback.
  - Immediate fires as soon as the playhead reaches the key.
  - `callback_mode_process` can be Physics, Idle or Manual (`advance()`). Physics suits CharacterBody3D. — [Godot docs: AnimationMixer (4.7)](https://docs.godotengine.org/en/stable/classes/class_animationmixer.html)
- Real-world note: the Godot 4.7 Souls-Like-Controller toggles hitboxes from AnimationTree state rather than Call Method tracks, and its author says method tracks "would be cleaner". — [Prashanna135/Souls-Like-Controller](https://github.com/Prashanna135/Souls-Like-Controller)

**Unity**
- Humanoid Avatar retargeting with Mecanim. — [Unity Manual: Retargeting](https://docs.unity3d.com/Manual/Retargeting.html) **[doc not re-fetched]**
- Animator Controller state machines and blend trees; Avatar Masks on layers for upper/lower body. — [Unity Manual: Avatar Mask](https://docs.unity3d.com/Manual/class-AvatarMask.html) **[doc not re-fetched]**
- Animation Events call MonoBehaviour methods at clip times. — [Unity Manual: Animation Events](https://docs.unity3d.com/Manual/script-AnimationWindowEvent.html) **[doc not re-fetched]**
- Commercial kits such as Game Creator 2 "Melee 2" (requires Unity 6) provide per-attack phases and "canceling frames". — [Asset Store: Melee 2](https://assetstore-fallback.unity.com/packages/tools/game-toolkits/melee-2-game-creator-2-by-catsoft-works-253446)

**Unreal**
- Retargeting uses IK Rig + IK Retargeter. — [UE docs: IK Rig retargeting](https://dev.epicgames.com/documentation/en-us/unreal-engine/ik-rig-animation-retargeting-in-unreal-engine) **[doc not re-fetched]**
- Animation Blueprints (state machines, Layered Blend per Bone, Slots) and Montages with Anim Notify / Notify State for hit and cancel windows. — [UE docs: Animation Notifies](https://dev.epicgames.com/documentation/en-us/unreal-engine/animation-notifies-in-unreal-engine) **[doc not re-fetched]**
- Motion Matching needs the experimental Motion Trajectory and Pose Search plugins. — [Epic tutorial](https://dev.epicgames.com/community/learning/tutorials/DWjL/motion-matching-locomotion-system-in-unreal-engine)
- 5.7 added Chooser–Motion Matching integration (Experimental). — [UE 5.7 notes](https://dev.epicgames.com/documentation/unreal-engine/unreal-engine-5-7-release-notes)

### Inferences
- Souls-like combat is montage-driven: discrete attacks with startup, active and recovery phases, and cancel windows. That maps cleanly to:
  - Godot: AnimationTree StateMachine + OneShot, plus Call Method tracks or custom tracks that toggle a hitbox and set a `can_cancel` flag.
  - Unity: Animator + Animation Events, or StateMachineBehaviour with normalizedTime windows.
  - Unreal: Montage + NotifyStates.
- Motion Matching is overkill for a prototype.
- In Godot, a timing-data approach is the most AI-friendly. Define hit and cancel windows as frame ranges in a `.tres` or GDScript dictionary keyed by animation name, and poll `AnimationNodeStateMachinePlayback` / the current animation position. Keep method tracks as an alternative. This keeps the timing data in diffable text instead of inside imported animation keys.

### Gaps
- No source compared Godot's import-time retargeting quality with Unity Humanoid on the same Mixamo rig.

## 3. Root motion

### Takeaway
All three engines support root motion. UE has the most polished combat stack: root-motion Montages plus Motion Warping for snapping attacks to targets. Godot needs a few lines of glue code (read the delta, rotate it, feed the CharacterBody3D velocity), and that code is well within AI-agent reach.

### Cited Findings
- Godot APIs:
  - `AnimationMixer.root_motion_track` points at a bone track and visually cancels that motion.
  - `get_root_motion_position()` and `get_root_motion_rotation()` return per-frame deltas "for use elsewhere, such as computing velocity".
  - `get_root_motion_position_accumulator()` has discrete-jump pitfalls on loops.
  - `root_motion_local` extracts translation before blending. — [Godot docs: AnimationMixer (4.7)](https://docs.godotengine.org/en/stable/classes/class_animationmixer.html)
- The Godot import option Normalize Position Tracks scales root motion by body height to reduce foot slipping across differently sized models. — [Godot retargeting docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- The Godot 4.7 Souls-Like-Controller expects a humanoid rig with a Root bone for root motion. — [GitHub](https://github.com/Prashanna135/Souls-Like-Controller)
- Unity uses `Animator.applyRootMotion` and `MonoBehaviour.OnAnimatorMove` to redirect deltas into a CharacterController. — [Unity Scripting API: OnAnimatorMove](https://docs.unity3d.com/ScriptReference/MonoBehaviour.OnAnimatorMove.html) **[doc not re-fetched]**
- UE Motion Warping adjusts root motion so attacks and vaults hit targets. — [UE docs: Motion Warping](https://dev.epicgames.com/documentation/en-us/unreal-engine/motion-warping-in-unreal-engine) **[doc not re-fetched]**
- UE's new Mover component, which would change how root motion is handled, is still experimental in 5.7 and 5.8. — [forum](https://forums.unrealengine.com/t/mover-and-root-motion-in-5-7/2681951); [forum](https://forums.unrealengine.com/t/any-roadmap-updates-on-mover/2833898)

### Inferences
- In Godot, the standard pattern is:
  1. Set AnimationTree `callback_mode_process = Physics`.
  2. In `_physics_process`, compute `velocity = (global_basis * tree.get_root_motion_position()) / delta`, or quaternion-rotate the delta, then call `move_and_slide()`.
  3. Rotate the character body by `get_root_motion_rotation()`.
  4. Blend toward input-driven velocity for locomotion and use pure root motion for attacks and rolls.
- Godot has no built-in motion warping. Approximate it by lerping facing toward the lock-on target during a startup window, or by scaling the root-motion delta. A few dozen lines of GDScript.
- In UE, stick with CharacterMovementComponent; Mover is experimental.

### Gaps
- I found no sourced benchmark or issue list on Godot root-motion jitter with AnimationTree blending in 4.7. Anecdotally this is a common forum topic, but it was not verified this session.

## 4. Ragdoll and physical animation (hit reactions and death)

### Takeaway
Death ragdolls are easy in all three engines. Godot supports partial ragdolls (named-bone subsets plus an `influence` blend), but "active ragdoll" hit reactions under Jolt are DIY and anecdotally finicky. UE's Physics Asset + Physical Animation Component is the most turnkey for powered or blended hit reactions. For a Souls-like prototype, authored stagger animations plus a death ragdoll are enough; physical hit reactions are polish.

### Cited Findings
- Godot partial ragdolls:
  - `PhysicalBoneSimulator3D.influence` sets how strongly simulation overrides animation (default 1.0).
  - `physical_bones_start_simulation(["l-arm", ...])` limits simulation to named *bones*, not PhysicalBone3D node names. A typo fails silently with no warning.
  - Set collision layers so the character capsule doesn't collide with its own inactive ragdoll bones. — [Godot docs: Ragdoll system (4.7)](https://docs.godotengine.org/en/4.7/tutorials/physics/ragdoll_system.html); [latest](https://docs.godotengine.org/en/latest/tutorials/physics/ragdoll_system.html)
- A Godot 4.4.1 + Jolt user building active ragdolls for hit reactions reported that a version worked for one animation but misbehaved after impacts knocked the feet off course. They also said Jolt treated their bodies as heavier than expected. This is anecdotal and older. — [Godot forum](https://forum.godotengine.org/t/active-ragdolls-in-godot-jolt-is-it-even-possible/117047)
- Jolt is the default for new 3D projects since 4.6. — [Godot 4.6](https://godotengine.org/releases/4.6/)
- `SpringBoneSimulator3D` (4.5) is available for secondary motion such as capes and hair. — [Godot IK blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- Unity's Ragdoll Wizard builds a ragdoll from a humanoid; ArticulationBody exists for robotics-style chains. — [Unity Manual: Ragdoll Wizard](https://docs.unity3d.com/Manual/wizard-RagdollWizard.html) **[doc not re-fetched]**
- UE Physics Asset + Physical Animation Component drives bodies toward animated poses (powered ragdoll). — [UE docs: Physics Asset Editor](https://dev.epicgames.com/documentation/en-us/unreal-engine/physics-asset-editor-in-unreal-engine) **[doc not re-fetched]**

### Inferences
- For Godot, ragdoll on death with `influence` tweened from 0 to 1 over about 0.2 s is straightforward. Short arm or torso "flinch" partial ragdolls are feasible.
- A full active ragdoll (PD-controlled bones tracking animation) in Godot needs custom code, so keep it out of the prototype.

### Gaps
- I found no official documentation on how Jolt handles PhysicalBone3D joint limits or influence blending.

## 5. Hit detection, foot IK and look-at

### Takeaway
Use swept shape queries per physics tick, not plain overlap volumes, so fast sword swings at 60 Hz don't tunnel. All three engines support this. Godot added production IK in 4.6 (`TwoBoneIK3D` for legs, `LookAtModifier3D` / `AimModifier3D` for head), so foot IK and look-at are now native in all three.

### Cited Findings
- Godot sweep and overlap options:
  - `ShapeCast3D` and `PhysicsDirectSpaceState3D.cast_motion` / `intersect_shape` support swept checks. — [Godot docs: ShapeCast3D](https://docs.godotengine.org/en/stable/classes/class_shapecast3d.html) **[doc not re-fetched]**
  - `Area3D` gives overlap signals but can miss thin, fast blades between frames. **[inference; not sourced]**
- Godot IK and look-at:
  - `LookAtModifier3D` (4.4) handles head and eye tracking of the lock-on target.
  - `TwoBoneIK3D` (4.6) is deterministic two-bone IK, suitable for legs and feet.
  - `LimitAngularVelocityModifier3D` smooths IK pops. — [Godot IK blog](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/)
- UE 5.7 added a Footplacement Control Rig node as a step toward the Unreal Animation Framework. — [GASP 5.7](https://www.unrealengine.com/en-US/tech-blog/explore-the-updates-to-the-game-animation-sample-project-in-ue-5-7)
- Unity uses Animator IK (`OnAnimatorIK`, humanoid only) or the Animation Rigging package. **[not re-fetched this session; baseline knowledge]**

### Inferences
- Recommended Godot hitbox implementation:
  1. Attach a `BoneAttachment3D` to the hand bone and a sword node with 2–3 sample points along the blade.
  2. Each physics tick during the active window, run `intersect_shape` (a capsule spanning last-frame to this-frame blade positions) or ray segments between previous and current sample points.
  3. Keep a per-swing `already_hit` set so each target takes damage once.
  4. Use dedicated hurtbox collision layers.
- This gives deterministic, testable code that an AI agent can unit-test headlessly.
- Foot IK: raycast down from each foot and feed targets to `TwoBoneIK3D` with a pelvis offset. This is newly possible natively, but documentation is thin.

### Gaps
- No Godot 4.6/4.7 tutorial for foot IK with `TwoBoneIK3D` was found; the official docs say tutorials are pending.

## 6. Gamepad on macOS (Xbox via BT/USB), input maps, dead zones, rumble, Steam Input

### Takeaway
Godot is the strongest fit on macOS. Since 4.5 it uses SDL3 for controllers on Windows, macOS and Linux, and has per-action dead zones in the Input Map and `Input.start_joy_vibration`. Unity's Input System has documented macOS gaps: wired Xbox needs a third-party driver, and Xbox rumble on macOS is reported broken. I found no evidence on UE macOS gamepad rumble.

### Cited Findings
- "Since Godot 4.5, the engine relies on SDL 3 for controller support on Windows, macOS, and Linux." Vibration is via `Input.start_joy_vibration` / `stop_joy_vibration`. — [Godot docs: Controllers, gamepads and joysticks (4.5)](https://docs.godotengine.org/en/4.5/tutorials/inputs/controllers_gamepads_joysticks.html); [stable](https://docs.godotengine.org/en/stable/tutorials/inputs/controllers_gamepads_joysticks.html)
- A Godot 4.4.1 user reported vibration working "out of the box" on Windows, macOS and Linux with a wired DualSense. Older 4.2 threads reported macOS vibration issues, but those predate SDL3. — [Godot forum](https://forum.godotengine.org/t/dualshock-4-isnt-vibrating/109622); [older thread](https://forum.godotengine.org/t/vibration-doesnt-work-for-dualsense-controller/62697)
- Godot 4.6 added controller LED colour control and "groundwork" for haptics and motion sensors. 4.7 added gyro/accelerometer reading and the unfocused-joypad setting. — [4.6](https://godotengine.org/releases/4.6/); [4.7](https://godotengine.org/releases/4.7/)
- Unity Input System on macOS:
  - XInput controllers "currently require the installation of the Xbox Controller Driver for macOS" for wired USB (`XboxGamepadMacOS`).
  - The docs list rumble support only for PS4, Xbox and Switch pads "when connected to their respective consoles".
  - Forum and issue-tracker reports show Xbox controllers over Bluetooth on macOS not rumbling via `SetMotorSpeeds`, while macOS's own "Identify" test does rumble.
  - A staff reply attributes some Mac input failures to macOS Input Monitoring privacy with pads that also report as keyboards, such as the Elite. — [Unity Input System: Supported devices](https://docs.unity3d.com/Packages/com.unity.inputsystem@1.8/manual/SupportedDevices.html); [Gamepad (1.19)](https://docs.unity.cn/Packages/com.unity.inputsystem%401.19/manual/Gamepad.html); [Unity forum](https://forum.unity.com/threads/rumble-doesnt-work-for-xbox-controller-on-macos.1392775/); [Unity issue tracker](https://issuetracker.unity3d.com/issues/gamepad-dot-setmotorspeeds-does-not-produce-vibrations-on-the-controller); [Xbox controller not working on macOS](https://discussions.unity.com/t/xbox-controller-not-working-on-macos/932929)

### Inferences
- In Godot, define actions in `project.godot` (plain text `[input]` section) with both keyboard and joypad events and per-action `deadzone`. Read the stick with `Input.get_vector("move_left","move_right","move_forward","move_back")` for a radial dead zone.
- An Xbox Series pad over Bluetooth on a modern macOS should be picked up through SDL3's mapping database. Verify rumble early on the actual hardware: a 10-minute smoke test.
- Steam Input: if the game is launched through Steam, Steam Input may remap the Xbox pad to a virtual controller. For local prototype playtesting outside Steam this is irrelevant.

### Gaps
- No source verified Xbox-over-Bluetooth rumble on macOS in Godot 4.5+ specifically. This is the main hardware risk to test on day one.
- No sources were found for UE 5.8 Enhanced Input gamepad rumble on macOS, or for Steam Input interplay in any engine on macOS.

## 7. Camera: spring arm collision and lock-on

### Takeaway
Every engine has a spring-arm primitive: Godot `SpringArm3D`, UE `USpringArmComponent`, Unity Cinemachine 3 ThirdPersonFollow/Deoccluder. Lock-on is custom gameplay code everywhere, and open-source Godot references exist.

### Cited Findings
- Godot `SpringArm3D` shape-casts from its origin and shortens to avoid collisions; you exclude the player via collision mask or `add_excluded_object`. — [Godot docs: SpringArm3D](https://docs.godotengine.org/en/stable/classes/class_springarm3d.html) **[doc not re-fetched]**
- The Godot 4.7 Souls-Like-Controller implements lock-on: nearest enemy, cycle on repeat press, and a screen-space reticle that hides behind walls. — [GitHub](https://github.com/Prashanna135/Souls-Like-Controller)
- salandered's Godot template has a "multi-node camera system with smooth target locking and custom-written collision detection". — [salandered/Godot-Souls-like-Game-Template](https://github.com/salandered/Godot-Souls-like-Game-Template)
- UE: georgehuan1994's Blueprint melee system has a Targeting Component for lock-on (UE 5.1). Tulip4attoo's project has lock and switch target in C++ plus Blueprints. — [Unreal-Melee-Combat-System](https://github.com/georgehuan1994/Unreal-Melee-Combat-System); [Soul-like-Game-UE5](https://github.com/Tulip4attoo/Soul-like-Game-UE5)
- Unity: Ability & Combat Toolkit includes "Dark Souls style" lock-on and was upgraded to Unity 6 in Feb 2025. — [Asset Store reviews](https://assetstore.unity.com/packages/tools/game-toolkits/ability-combat-toolkit-155168/reviews)

### Inferences
- Godot lock-on recipe:
  1. Yaw a pivot Node3D toward the midpoint between player and target, with a slerp and clamped pitch.
  2. Keep `SpringArm3D` for collision.
  3. Switch the player to strafe locomotion with BlendSpace2D in local target space.
  4. Pick targets by screen-space angle from centre plus distance, and break the lock beyond a maximum distance or when line of sight fails for N seconds.

## 8. Workflow fit for AI-assisted text editing (formats, scripting, headless/CLI, tests, size, licensing)

### Takeaway
Godot is clearly the most text- and agent-friendly:
- Scenes, resources and project settings are human-readable text (`.tscn`, `.tres`, `project.godot`).
- GDScript is concise and needs no compile step.
- One binary does `--headless` runs and imports.
- GUT and gdUnit4 give CLI tests.

Unity is second: YAML scenes are text but verbose, rely on fileID/GUID references, and are poor to hand-edit; C# is excellent for agents; batchmode exists but is slow to start. Unreal is worst for text-only agents: Blueprints and all assets are binary `.uasset`, and C++ builds are heavy. UE 5.8's built-in MCP plugin partially offsets this.

### Cited Findings
- Godot headless pitfalls for AI agents (measured on 4.7.2, cross-checked on 4.4–4.6):
  - Many failures still exit 0, including `--import` with a syntax error, scenes whose script fails to parse (they run as a bare node), un-awaited async test checks, and unknown CLI flags.
  - A fresh clone run before `--import` gives false "Could not find type" errors.
  - GUT 9.7.1 printed "All tests passed!" on 4.5/4.6 while scripts failed to load. gdUnit4 6.2.2 needs 4.5+, and both frameworks' CLIs hang on unsupported versions.
  - Recommended mitigations: always `--import` first; grep logs for `SCRIPT ERROR` / `ERROR` / `Parse Error`; require expected output lines; count completed checks; enforce timeouts. — [Godot forum: things that exit 0 in headless](https://forum.godotengine.org/t/things-that-exit-0-in-godot-4-headless-even-though-they-failed-measured-reproducible/145990)
- gdUnit4 has a CLI runner, generates HTML and JUnit reports, and has an official GitHub Action. — [gdUnit4 CLI docs](https://mikeschulze.github.io/gdUnit4/advanced_testing/cmd); [gdUnit4 CI FAQ](https://mikeschulze.github.io/gdUnit4/faq/ci); [gdUnit4-action](https://github.com/MikeSchulze/gdUnit4-action)
- Godot 4's standard binary includes `--headless`; forgetting it makes CI try to open a window. — [CI/CD for Godot guide](https://helpmetest.com/blog/godot-ci-cd-testing/)
- The Godot 4.8 .NET build needs .NET 10+. — [4.8 beta 5](https://godotengine.org/article/dev-snapshot-godot-4-8-beta-5/)
- Godot 4.6 added in-editor game time scaling for tuning feel. — [4.6](https://godotengine.org/releases/4.6/)
- Third-party Godot MCP servers with tools like `godot_run_tests` exist. — [glama: godot-forge](https://glama.ai/mcp/servers/gregario/godot-forge/tools/godot_run_tests)
- UE 5.8 includes an official MCP plugin "connecting LLMs directly to Unreal Engine, enabling automated asset creation, testing, optimization, and project interaction". — [UE 5.8 news](https://www.unrealengine.com/news/unreal-engine-5-8-is-now-available)
- Third-party UE animation MCP servers exist: unreal-animation-mcp, now deprecated for Monolith, which targets 5.7. — [GitHub](https://github.com/tumourlove/DEPRECATED-unreal-animation-mcp)
- UE on macOS:
  - Editor is a universal binary with native Apple Silicon support since 5.2.
  - No hardware ray tracing on macOS; Lumen falls back to software. TSR has Apple Silicon cost issues. Epic calls macOS support a work in progress with "notable limitations".
  - A May 2026 forum thread reports 5.6/5.7 failing to start on M5 Macs with macOS 26. — [Epic: UE 5.2 Apple Silicon](https://www.unrealengine.com/tech-blog/unreal-engine-5-2-brings-native-support-for-apple-silicon-and-other-developments-for-macos); [Epic: macOS parity progress report](https://www.unrealengine.com/tech-blog/bringing-unreal-engine-on-macos-up-to-feature-parity-with-windowsprogress-report); [forum: UE fails on M5](https://forums.unrealengine.com/t/unreal-engine-5-6-5-7-fails-to-start-on-apple-m5-macos-26/2720365.md)
- Unity licensing: the Runtime Fee was cancelled in Sept 2024. Unity 6 runtime is royalty-free. Unity Personal is allowed under $200K revenue or funding in the last 12 months. The splash screen is optional on Personal in Unity 6. — [Unity: canceling the Runtime Fee](https://unity.com/blog/unity-is-canceling-the-runtime-fee); [Unity pricing updates](https://unity.com/pricing-updates); [Unity Editor terms](https://activation.unity3d.com/legal/terms-of-service/software)
- Godot is MIT-licensed. — [Wikipedia](https://en.wikipedia.org/wiki/Godot_(game_engine))
- Unreal charges a 5% royalty above $1M gross per product. — [Unreal license](https://www.unrealengine.com/en-US/license) **[doc not re-fetched]**
- Unity text serialization (Force Text) and `-batchmode -runTests` CLI. — [Unity Manual: command-line arguments](https://docs.unity3d.com/Manual/EditorCommandLineArguments.html) **[doc not re-fetched]**

### Inferences
- An agent can author a whole Godot player scene, AnimationTree state machine resource, input map and tests as text, then validate with `godot --headless --import` followed by a gdUnit4/GUT run. Log-scanning guards are needed because of the exit-0 problems.
- AnimationTree graphs in `.tscn` are editable as text but verbose. A common hybrid: keep the tree minimal in the editor and drive combat state from GDScript.
- GDScript vs C# in Godot:
  - GDScript has zero build step, the tightest editor integration, and the most examples and templates.
  - C# gives stronger typing for agents but requires the .NET build of Godot. C# does not run on Godot's web export. For this prototype, prefer GDScript with static typing.
- Unity: C# is the best-known language for LLMs, but scene and prefab YAML editing by an agent is brittle (fileID/GUID cross-references), and editor/batchmode startup is slow.
- UE: the GUI/Blueprint-centric workflow with binary assets largely defeats text diffs. The official MCP plugin helps, but it routes through a running editor. On macOS the editor is heavier and has more platform caveats.

### Gaps
- I found no measured comparisons of editor download size or cold iteration time across engines for December 2026 versions.

## 9. Existing open-source and commercial Souls-like templates

### Takeaway
Godot has several free GitHub Souls-like bases, one confirmed on 4.7. Unreal has older Blueprint examples plus paid Fab templates. Unity has the largest paid ecosystem (Invector, Game Creator 2 Melee 2, ABC) but few maintained free ones.

### Cited Findings
**Godot**
- **Prashanna135/Souls-Like-Controller**
  - Built and tested on Godot 4.7. Also listed on the Godot Asset Library.
  - Features: AnimationTree state machine, 3-hit combo branching via AnimationTree conditions, directional roll and backstep, lock-on with target cycling, stagger and knockdown, weapon draw/sheathe, ladders, doors, enemy AI. Input Map actions; root motion expects a Root bone.
  - Bring your own model and animations.
  - Small: 5 commits and 8 stars. Licence: informal "do whatever you want" in the README; the Asset Library page says MIT. — [GitHub](https://github.com/Prashanna135/Souls-Like-Controller); [Asset Library](https://godotengine.org/asset-library/asset/5485)
- **catprisbrey/Cats-Godot4-Modular-Souls-like-Template**: a modular template with a targeting/strafe mode. Godot 4.2-era per DeepWiki. The same author's older "Third-Person-Controller--SoulsLIke-Godot4" is labelled "Early/outdated". — [DeepWiki](https://deepwiki.com/catprisbrey/Cats-Godot4-Modular-Souls-like-Template); [outdated repo](https://github.com/catprisbrey/Third-Person-Controller--SoulsLIke-Godot4)
- **salandered/Godot-Souls-like-Game-Template**: a Godot 4 + Blender demo with a target-locking camera. — [GitHub](https://github.com/salandered/Godot-Souls-like-Game-Template)
- Other Godot projects: dmsznv-dot/souls (early prototype; lock-on planned) and BlueBrainOrg/SoulsLikeDemo. — [GitHub](https://github.com/dmsznv-dot/souls); [GitHub](https://github.com/BlueBrainOrg/SoulsLikeDemo)

**Unreal**
- georgehuan1994 Unreal-Melee-Combat-System (Blueprint, UE 5.1, targeting component). — [GitHub](https://github.com/georgehuan1994/Unreal-Melee-Combat-System)
- Tulip4attoo Soul-like-Game-UE5. — [GitHub](https://github.com/Tulip4attoo/Soul-like-Game-UE5)
- Fab "Souls-Like RPG Template" and "Souls-Like System Template" (price not confirmed). — [Fab listing](https://www.fab.com/listings/7f781a6f-c54e-4699-85c4-44e9c2c56969); [Fab listing](https://fab.com/listings/2fe1e0ee-2519-40b6-831d-564e57381c81)
- C++ Lock On System plugin (free itch demo). — [itch](https://kiirsh.itch.io/souls-inspired-template-demo)
- Epic's Game Animation Sample Project (free; motion-matching locomotion, updated for 5.7). — [Epic](https://www.unrealengine.com/en-US/tech-blog/explore-the-updates-to-the-game-animation-sample-project-in-ue-5-7)

**Unity**
- Invector Third Person Controller – Melee Combat Template ($69.99). Its latest version 2.6.6 was released 6 Jul 2026, and the store lists 6000.0.x compatibility. — [Asset Store](https://assetstore.unity.com/packages/tools/game-toolkits/third-person-controller-melee-combat-template-44227)
- SoulsLike Combat Core (Unity 6+, $24.99). — [Asset Store](https://assetstore.unity.com/packages/tools/game-toolkits/soulslike-combat-core-modular-combat-framework-6-351742)
- Game Creator 2 Melee 2 (Unity 6; attack phases and cancel frames). — [Asset Store](https://assetstore-fallback.unity.com/packages/tools/game-toolkits/melee-2-game-creator-2-by-catsoft-works-253446)
- Ability & Combat Toolkit. — [Asset Store](https://assetstore.unity.com/packages/tools/game-toolkits/ability-combat-toolkit-155168/reviews)

### Inferences
- For Godot, Prashanna135's controller is the best current reference for state-machine layout and lock-on, even though it is tiny and lightly maintained. Read it as reference code rather than adopting it wholesale.
- Animations: Mixamo or a paid "souls-like animation" pack (FBX), retargeted through `SkeletonProfileHumanoid`.

### Gaps
- Commit recency and maintenance status of the catprisbrey and salandered repos were not checked.
- No YouTube channel review was done this session.

## 10. Other engines (Bevy, Stride, Flax, O3DE)

### Takeaway
None is a credible better choice for this prototype. I did no dedicated research on them this session.

### Cited Findings
- None. Deliberately skipped to save budget.

### Inferences
- From background knowledge only, unsourced:
  - Bevy is code-first and text-friendly but has no editor, no mature animation state-machine or retargeting tooling, and churns its APIs.
  - Stride and Flax are small-community C# engines with weaker macOS editor support.
  - O3DE has negligible macOS editor support.
- Treat these as unverified.

### Gaps
- No sources were gathered on these engines' Dec 2026 status.

## 11. Recommendation for this prototype

### Takeaway
**Pick: Godot 4.7.2 (stable), GDScript, Jolt physics; upgrade to 4.8 once it is stable.**
**Runner-up: Unity 6.3 LTS (C#).**
Unreal 5.8 has the best out-of-the-box animation and combat tooling, but it is the worst fit for a text-editing AI agent on macOS.

### Cited Findings (supporting the pick)
- Godot's text formats, single-binary `--headless` runs and gdUnit4/GUT CLI suit an agent workflow, with known exit-code pitfalls. — [Godot forum: exit 0 pitfalls](https://forum.godotengine.org/t/things-that-exit-0-in-godot-4-headless-even-though-they-failed-measured-reproducible/145990); [gdUnit4 CLI](https://mikeschulze.github.io/gdUnit4/advanced_testing/cmd)
- Godot has all needed animation primitives natively as of 4.6/4.7: root motion API, AnimationTree, Call Method tracks, retargeting, PhysicalBoneSimulator3D partial ragdoll, LookAt and IK modifiers, and Jolt by default. — [AnimationMixer](https://docs.godotengine.org/en/stable/classes/class_animationmixer.html); [IK article](https://godotengine.org/article/inverse-kinematics-returns-to-godot-4-6/); [Ragdoll docs](https://docs.godotengine.org/en/4.7/tutorials/physics/ragdoll_system.html); [4.6 release](https://godotengine.org/releases/4.6/)
- Godot uses SDL3 controller support on macOS since 4.5, while Unity has documented macOS Xbox rumble and driver gaps. — [Godot controllers doc](https://docs.godotengine.org/en/4.5/tutorials/inputs/controllers_gamepads_joysticks.html); [Unity forum](https://forum.unity.com/threads/rumble-doesnt-work-for-xbox-controller-on-macos.1392775/)
- A Godot 4.7 Souls-like reference controller with lock-on exists. — [GitHub](https://github.com/Prashanna135/Souls-Like-Controller)
- UE on macOS has documented limitations and a recent Apple M5 / macOS 26 startup issue. Mover is still experimental. — [Epic macOS report](https://www.unrealengine.com/tech-blog/bringing-unreal-engine-on-macos-up-to-feature-parity-with-windowsprogress-report); [forum M5](https://forums.unrealengine.com/t/unreal-engine-5-6-5-7-fails-to-start-on-apple-m5-macos-26/2720365.md); [Mover](https://forums.unrealengine.com/t/any-roadmap-updates-on-mover/2833898)

### Inferences: why the runner-up is Unity
- C# is very agent-friendly.
- Animator, Animation Events, Humanoid retargeting and Cinemachine are mature, and there is a deep paid kit ecosystem.
- But YAML scene and prefab editing is brittle for agents, editor startup and batchmode are slow, and macOS Xbox rumble is known-problematic.
- Choose it if the developer already knows Unity, or wants to buy a kit such as Invector.

### Inferences: risks of the Godot pick and mitigations
1. **Retargeting and import friction** (rest and silhouette mismatches, foot sliding).
   - Use one consistent humanoid source: a Mixamo or paid pack in T-pose.
   - Set the `SkeletonProfileHumanoid` BoneMap with Overwrite Axis and Normalize Position Tracks on a shared AnimationLibrary.
   - Validate with one walk, one attack and one roll before bulk importing.
2. **Root-motion glue and jitter.**
   - Process the AnimationTree in Physics mode.
   - Convert `get_root_motion_position()` to velocity in `_physics_process`.
   - Use pure root motion only for attacks and rolls, and input-driven velocity for locomotion.
3. **Hit and cancel windows hidden in animation keys.**
   - Store frame windows in typed GDScript or `.tres` data and evaluate them against animation position.
   - Write sweep-based hitbox code with a per-swing hit set.
   - Unit-test the window logic headlessly.
4. **New, under-documented IK and modifier APIs (4.6+).**
   - Treat foot IK and look-at as stretch goals.
   - Use `LookAtModifier3D` for lock-on head tracking first, then `TwoBoneIK3D` for feet.
   - Read the class reference and the IK blog post.
5. **Jolt ragdoll and active-ragdoll quirks.**
   - Limit the prototype to a death ragdoll plus authored stagger animations.
   - Set collision layers so the capsule and ragdoll bones don't interact.
   - Double-check bone names (typos fail silently).
6. **Headless CI false passes.**
   - Wrap every run: `--import` first, `--headless`, a timeout, a log grep for `SCRIPT ERROR|Parse Error|ERROR`, and an expected-check count.
   - Pin GUT/gdUnit4 versions compatible with 4.7.
7. **macOS Xbox rumble unverified.**
   - On day 1, run a 20-line test scene that prints joypad name and GUID, reads `get_vector`, and calls `start_joy_vibration`, over both USB and Bluetooth.
   - If rumble fails over Bluetooth, playtest wired and note it as a non-blocker.
8. **4.8 transition.**
   - Start on 4.7.2.
   - If switching to C#, note that 4.8 requires .NET 10.
   - Upgrade only after 4.8 stable, using version control.

### Gaps
- No hands-on benchmark compares "time-to-first-satisfying-swing" across engines. The recommendation weighs workflow fit and macOS support over raw tooling depth by design.
