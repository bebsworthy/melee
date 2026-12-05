# Animation asset options and pipeline for a third-person sword-fighter prototype (Quaternius UAL first)

Research date: 2026-12-05. Primary sources were preferred where reachable. Several primary pages blocked automated fetches: OpenGameArt (403), Adobe helpx Mixamo FAQ (403), extensions.blender.org (403), and the Kingston GitLab Mixamo listing (timeout). Where only secondary sources were reachable, that is noted.

---

## 1. Quaternius Universal Animation Library (UAL1), UAL2 and related packs: clips, tiers, formats, rig, root motion, license

### Takeaway
UAL1 (120+ clips, March 2025) and UAL2 (130+ clips, January 2026) are CC0, ship FBX/GLB/.blend with separate root-motion and in-place exports, and share one "universal humanoid" rig. Together they cover most of a sword-and-board moveset: Sword_Idle/Sword_Attack(_RM), a split light combo (A/B/C + recoveries), Sword_Heavy_Combo, Sword_Block, Idle_Shield(_Loop), Shield_Dash_RM, Roll/Roll_RM, Hit_Chest/Hit_Head/Hit_Knockback(_RM), Death01, plus 8-direction locomotion in the paid tier. The gaps third parties report are backstep, a dedicated strafe in the free set, parry and drink/heal (UAL2 has a "Consume" clip that may stand in for the drink).

### Cited Findings

**UAL1: pack facts**
- UAL1 is "120+ animations" on a "universal humanoid rig". It covers 8-direction locomotion, jog, sprint, push, crawling, swimming, sitting, death, combat and gun, and emotes. The page dates it March 2025 and says it is compatible with Unreal Engine, Godot and Unity, "ready for retargeting" — [Quaternius UAL page](https://quaternius.com/packs/universalanimationlibrary.html)
- Formats are FBX, GLB and .blend. There are two exported versions, "one with full root motion and one with root motion disabled." The license is CC0 — [Quaternius UAL page](https://quaternius.com/packs/universalanimationlibrary.html)
- itch.io tiers:
  - Standard (free): 45 animations, 15 MB zip.
  - Pro ($9.99+): the full 120+ set in FBX and GLB for Unity, Unreal and Godot.
  - Source ($14.99+): adds the .blend with the rig and animations.
  
  Unreal exports are GLB and need UE 5+ — [itch.io UAL1](https://quaternius.itch.io/universal-animation-library)
- UAL1 itch.io changelog:
  - v2.0 (Jan 23, 2026): "new rig naming scheme", fixed a double-root issue in Unreal, switched the Unreal export from FBX to GLB, and fixed a "sword swing elbow twist".
  - v2.1 (Feb 4, 2026): files had accidentally been exported at 24 fps and were re-exported at 30 fps. So the intended frame rate is 30 fps.
  - v3.0 (June 16, 2026): added root motion to all locomotion and movement clips, made all 8-directional steps start on the left foot, and fixed Unity scale warnings.
  
  — [itch.io UAL1](https://quaternius.itch.io/universal-animation-library)
- The itch page says the rig is compatible with "other common rigs, such as Mixamo" — [itch.io UAL1](https://quaternius.itch.io/universal-animation-library)
- The Godot Asset Store lists UAL1 Standard-1.0 as free and CC0. It was updated 10 June 2026 (14.54 MB) and lists compatibility with Godot 3.0–4.8. A negative review says the UpperChest bones bend too much in most animations, which looks bad on other characters — [Godot Asset Store: UAL](https://store.godotengine.org/asset/quaternius/universal-animation-library/)
- Patreon: Silver $10/mo gives 15 claim credits, Gold $20/mo gives 30, Diamond $50/mo gives 75. Credits redeem Source kits on Discord, described as 30% off buying individually — [Quaternius UAL page](https://quaternius.com/packs/universalanimationlibrary.html)

**UAL1 Standard (free) clip names**

These names come from third-party projects that ship or inspect the files. Two independent listings agree.
- From a Godot 4.6+ addon that ships `UAL1_Standard.glb` retargeted for Godot, together with a `Humanoid_map.tres` BoneMap (names shown without the `_Loop` suffix):
  - Idle, Walk, Walk_Formal, Jog_Fwd, Sprint, Crouch_Idle, Crouch_Fwd
  - Jump_Start, Jump, Jump_Land
  - Punch_Jab, Punch_Cross, Push
  - Sword_Idle, Sword_Attack, Sword_Attack_RM
  - Pistol_Idle, Pistol_Aim_Up/Neutral/Down, Pistol_Shoot, Pistol_Reload
  - Spell_Simple_Enter/Idle/Shoot/Exit
  - Hit_Chest, Hit_Head, Death01, Roll, Roll_RM
  - Interact, PickUp_Table, Fixing_Kneeling, Driving, Dance, Idle_Talking, Idle_Torch
  - Sitting_Enter/Idle/Talking/Exit, Swim_Idle, Swim_Fwd, A_TPose
  
  — [Codeberg: Quaternius_IK_Rigged_with_animations](https://codeberg.org/jamesonBradfield/Quaternius_IK_Rigged_with_animations)
- The same list with the `_Loop` suffixes (Idle_Loop, Walk_Loop, Jog_Fwd_Loop, Sprint_Loop, Crouch_Fwd_Loop, Jump_Loop, Push_Loop, Dance_Loop, Driving_Loop), counted as 46 clips. Measured durations: Idle_Loop 2.5 s, Walk_Loop 1.33 s, Jog_Fwd_Loop 0.93 s, Sprint_Loop 0.67 s — [ae3d issue #854](https://github.com/aether-lang-dev/ae3d/issues/854)
- One user describes Sword_Idle as a crouch with the saber lit and Sword_Attack as a lunge, so the UAL1 sword clips are a single generic stance and strike — [new-portfolio-website PR #523](https://github.com/tilakpatell/new-portfolio-website/pull/523)
- The full Pro/Source UAL1 adds walking and jogging in 8 directions, crouching, crawling, climbing, more hits and deaths, and a shop counter. `Unreal-Godot/UAL1.glb` holds all clips and `UAL1_RM.glb` is the root-motion variant — [tilakverse-assets README](https://github.com/tilakpatell/tilakverse-assets)

**UAL2: pack facts**
- UAL2 was released in January 2026 with "130+ animations" on the universal humanoid rig. It covers melee and armed combos, parkour, farming, fishing and zombie locomotion. It has "3- and 4-hit combos split into separate hits with recoveries, plus full combo animations." Formats are FBX, GLB and .blend, and the license is CC0. There are full root-motion and no-root-motion exports, tested in Godot, Unity and Unreal — [Quaternius UAL2 page](https://quaternius.com/packs/universalanimationlibrary2.html)
- itch.io:
  - Standard (free): 42 animations, 17 MB.
  - Source: $14.99+, 50 MB. Its image caption says "110+ animations", which conflicts with the "130+" claim elsewhere on the page.
  - Changelog v2.0 (16/6/2026): added root motion to locomotion and movement.
  - Changelog v2.1: renamed "Fall" to avoid a duplicate-animation warning in Godot.
  - Changelog v2.2 (28/9/2026): "Fixed Sword_Light end frames so they match recoveries" and renamed SwordLight_C_Rec to Sword_Light_C_Rec.
  
  — [itch.io UAL2](https://quaternius.itch.io/universal-animation-library-2)
- A third-party repo says the UAL2 Source has 130+ clips in `Unreal-Godot/UAL2.glb`, covering melee and sword combos, strafes, parkour, deaths, carrying, being lifted, farming, fishing and zombies, plus a female mannequin — [tilakverse-assets README](https://github.com/tilakpatell/tilakverse-assets)

**UAL2 Standard (free) clip names**

This listing comes from a third-party project that inspected `mannequin.glb`, the UAL2 Standard file, and counted 43 clips:
- A_TPose, Chest_Open, ClimbUp_1m_RM, Consume
- Farm_Harvest, Farm_PlantSeed, Farm_Watering
- Hit_Knockback, Hit_Knockback_RM
- Idle_FoldArms, Idle_Lantern, Idle_No, Idle_Rail_Call, Idle_Rail, Idle_Shield_Break, Idle_Shield, Idle_TalkingPhone
- LayToIdle
- Melee_Hook, Melee_Hook_Rec
- NinjaJump_Idle, NinjaJump_Land, NinjaJump_Start
- OverhandThrow
- Shield_Dash_RM, Shield_OneShot
- Slide_Start, Slide_Loop, Slide_Exit
- Sword_Block, Sword_Dash_RM
- Sword_Regular_A, Sword_Regular_A_Rec, Sword_Regular_B, Sword_Regular_B_Rec, Sword_Regular_C, Sword_Combo
- TreeChopping_Loop, Walk_Carry_Loop, Yes
- Zombie_Idle, Zombie_Scratch, Zombie_Walk_Fwd

— [ae3d issue #854](https://github.com/aether-lang-dev/ae3d/issues/854)

Other UAL2 names seen in third-party projects:
- `Idle_Shield_Loop`, `Sword_Heavy_Combo` and `Sword_Block`, plus Sword_Regular_A/B/C with `_Rec` variants — [Kiikurage/game-test issue #10](https://github.com/Kiikurage/game-test/issues/10); [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87)
- `Sword_Heavy_Combo` shows thigh-crossing artifacts on Quaternius bodies — search snippet from [Ryubara/gdstudio issue #1320](https://github.com/Ryubara/gdstudio/issues/1320) (not opened)
- One project notes that the one-handed sword clips, combos included, don't fit a two-handed Great Sword — search snippet, [younesdiouri/grrind-app](https://github.com/younesdiouri/grrind-app/issues/279) (404 when fetched)

Conflicts and gaps in what was reported:
- Naming conflict: the official changelog names "Sword_Light" / "Sword_Light_C_Rec", while third-party listings show "Sword_Regular_A/B/C". Either the light-combo clips were renamed in v2.2, or both Regular and Light combos exist. This could not be resolved without the file — [itch.io UAL2](https://quaternius.itch.io/universal-animation-library-2) vs [ae3d issue #854](https://github.com/aether-lang-dev/ae3d/issues/854)
- A web game built on UBC and UAL/UAL2 Standard merged 34 clips. It reports "UAL has no backstep or strafe clips" and deferred them, and its sword and shield were procedural rather than from a pack — [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87). This conflicts with the Pro/Source UAL2 description, which mentions "strafes" ([tilakverse-assets](https://github.com/tilakpatell/tilakverse-assets)). Strafes are probably only in the paid tier, and UAL1 Pro has 8-direction walk/jog.

**Rig and bone naming**
- Inspected by a third party, the UAL2 male and female mannequins each have 65 joints with UE5-Mannequin bone names. Spine and head: root, pelvis, spine_01–03, neck_01, Head. Arms: clavicle_l, upperarm_l, lowerarm_l, hand_l, plus fingers _01–_04. Legs: thigh_l, calf_l, foot_l, ball_l. Right-side bones mirror with _r. The engine's humanoid detector classifies them as "UNREAL" — [ae3d issue #854](https://github.com/aether-lang-dev/ae3d/issues/854)
- One UAL1 GLB (`ual1_rigify.glb`) was a 53-bone Rigify rig with `DEF-*` names — [ae3d issue #854](https://github.com/aether-lang-dev/ae3d/issues/854); [portfolio PR #523](https://github.com/tilakpatell/new-portfolio-website/pull/523). The UAL1 changelog's "new rig naming scheme" (v2.0, Jan 2026) suggests older UAL1 downloads used Rigify DEF- names and current ones use UE-style names. This is an inference, not confirmed by Quaternius.
- A knight built from Universal Base Characters and Modular Character Outfits has 65 bones, which matches the UAL2 mannequin joint count — [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87)

**Universal Base Characters (UBC)**
- Released August 2025 under CC0. Six base models: Superhero, Regular and Teen proportions, each male and female. Includes 20 hairstyles and averages about 13k tris. Uses a "Humanoid rig" "compatible with the Universal Animation Library". Formats are FBX and glTF, with .blend in Source. The Standard version is partly free — [Quaternius UBC page](https://quaternius.com/packs/universalbasecharacters.html)
- Each UAL pack page lists "1 model, animated, not textured": a grey mannequin is included — [Quaternius UAL2 page](https://quaternius.com/packs/universalanimationlibrary2.html)

### Inferences
- Godot users get a ready-made BoneMap. The Codeberg addon ships `Humanoid_map.tres` and a UAL1 library already retargeted for Godot's humanoid profile. That suggests Quaternius bone names auto-map or are easy to map to SkeletonProfileHumanoid.
- UE5-style names (pelvis, thigh_l, upperarm_l) are recognized by most retargeters' UE presets: UE IK Retargeter, Blender Retarget extension presets, and Godot pattern auto-mapping. Compatibility with UE Mannequin animations is therefore likely, though the bone rolls and rest pose will differ.
- 30 fps is the intended authoring rate (from the v2.1 re-export fix). Plan hit-frame data in 30 fps units.
- Minimum spend for a full Quaternius moveset: UAL1 Source ($14.99) plus UAL2 Source ($14.99), or one month of Patreon Silver or Gold credits. The free Standard sets alone already cover idle, walk, jog, sprint, roll, a 3-hit light combo, a block and a death.

### Gaps
- No complete official clip list exists for the UAL1 Pro or UAL2 Source tiers. The quaternius.com animation viewer (https://quaternius.com/animviewer.html) is canvas-only and could not be read. Strafe, turn-in-place, backstep and 8-direction names in the paid tiers are unverified.
- Prices on quaternius.com are images. itch.io prices were used instead.
- The current UAL1 rig naming (Rigify vs UE-style) and whether the rest pose is A-pose or T-pose are not stated by Quaternius. The mannequin includes an "A_TPose" clip, which hints at an A-pose reference.
- Root-motion bone: the docs don't say whether root motion is on a dedicated `root` bone or on the armature. The UE-style list includes a `root` bone, which suggests a dedicated root bone.
- Ultimate Modular Characters: no up-to-date info was retrieved. Modular Character Outfits pairs with UBC (per [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87)).

---

## 2. Other free and permissive sources of sword combat animations

### Takeaway
After Quaternius, the most useful CC0 complement is KayKit Character Animations: 1H melee, block, dodges and hit/death, CC0, name-your-price. It is built for chibi-proportioned KayKit rigs, though. Mixamo has the deepest sword-and-shield set (about two dozen clips, in-place toggle) and is royalty-free in games, but you may not redistribute the raw files, and it uses its own rig. Unreal/Fab content is usable in other engines only if it is Fab Standard License rather than "UE-Only". Kenney's animated characters are too thin (idle/jump/run). CMU mocap is free but has no sword combat.

### Cited Findings

**KayKit (Kay Lousberg)**
- KayKit Character Animations is CC0 and name-your-own-price, with a Source tier ($14.99+) that adds .blend files. Formats are FBX and GLTF. It ships Rig_Medium (regular characters) and Rig_Large.
- Categories include melee one-handed, two-handed, dual wield and blocking, plus movement (dodging, sneaking, crouching), hits and deaths.
- Counts are inconsistent on the page: 161, 150+, "100+ Rig_Medium".
- The page says the clips retarget to other humanoids "but may not look good" on them.

— [itch.io KayKit Character Animations](https://kaylousberg.itch.io/kaykit-character-animations)
- KayKit Knight (Adventurers 1.0, CC0) clips confirmed in a project: Idle, Walking_A, Walking_Backwards, Running_A, Jump_Full_Short/Long, 1H_Melee_Attack_Chop (plus three other 1H attacks), Blocking, Block, Block_Attack, Block_Hit, Hit_A, Hit_B, Death_A, Death_B, four dodges, Cheer, Interact and PickUp. The rig has 41 bones. Known flaw: the cape clips through the floor in Death_A — [html-anime PR #8](https://github.com/nrknithin/html-anime/pull/8)
- A Unity pack report lists Dodge_Forward/Left/Right/Backward on Rig_Medium — search summary of [sa-animation-showcase release](https://github.com/IAFahim/sa-animation-showcase/releases/tag/290679-kaykit-adventurers-character-pack-for-unity) (not opened)

**Mixamo**
- Adobe's official help page says characters and animations may be used "royalty free for personal, commercial, and non-profit projects including creating video games." This comes from a search snippet of [helpx Mixamo FAQ](https://helpx.adobe.com/ca/creative-cloud/faq/mixamo-faq.html); a direct fetch returned 403.
- A community FAQ (TylerG 3D, Sep 29 2022, not official) says:
  - "the only thing you can't do is distribute the raw character and animation files"
  - "Blueprints, templates, or asset packages for video game engines" are excluded
  - training ML models is not allowed
  - credit is not required
  - the free status was described as a "limited duration technology preview"
  
  — [Adobe community Mixamo FAQ](https://community.adobe.com/t5/mixamo-discussions/mixamo-faq-licensing-royalties-ownership-eula-and-tos/td-p/13234775)
- Mixamo's "Pro Sword and Shield Pack" (as copied into a student repo) contains about two dozen clips: slash, block idle, block, several attacks, crouch block, idle, kick, run, strafe, turn and walk — search summary of [Kingston GitLab folder](https://gitlab.kingston.ac.uk/K1801822/Final-Year-Project/tree/79e04dd6797cb6c1746de7a0c9487b1fca39b24e/Assets/Models%20and%20Animations/Animations/Mixamo/Pro%20Sword%20and%20Shield%20Pack) (fetch timed out). Mixamo's clip name "Sword And Shield Slash" is corroborated by a fan guide — [MIXAMO_INTEGRATION.md](https://github.com/MolochDaGod/starwaygruda-webclient/blob/main/MIXAMO_INTEGRATION.md) (search snippet)
- The "In Place" box must be ticked before download, and some moving clips lack the option — [Adobe community thread](https://community.adobe.com/t5/mixamo-discussions/animation-root-motion-inplace/td-p/13413362) (search summary)

**Unreal Engine / Fab**
- The Fab Standard License allows "use with any compatible tools", not only Unreal. Content flagged "UE-Only" (for example, Megascans under the UE plan) must stay in Unreal — [Fab EULA](https://www.fab.com/eula?lang=en) (search summary); [Algosyntax blog](https://store.algosyntax.com/blog/free-unreal-engine-assets-and-licences/)
- Legacy Quixel and Unreal Marketplace claims may still fall under the UE-only Content EULA — [Epic forum](https://forums.unrealengine.com/t/megascans-license/2081542) (user report)

**Kenney**
- Animated Characters 1 and 3 are CC0, with 4 skins and three animations: Idle, Jump (pose), Running. Not useful for melee — [itch.io Animated Characters 3](https://kenney-assets.itch.io/animated-characters-3); [OGA Animated Characters 1](https://opengameart.org/content/animated-characters-1)

**CMU mocap**
- About 2,605 BVH sequences. Secondary sources say CMU places no restrictions on use, including commercial use. The official CMU license page was not retrieved — [cgspeed announcement](https://groups.google.com/g/bvhacker/c/r906SGjjcTA); [meshula/cmu-mocap](https://github.com/meshula/cmu-mocap). Papers With Code describes it as "free for use in research projects", which conflicts — [PwC](https://paperswithcode.com/dataset/cmu-motion-capture)

**Paid third-party Mixamo-rig packs (for reference)**
- Hadukis "Medieval Animation Pack" has 138 Mixamo-ready clips. Its sword-and-shield set (24) includes ss_block_idle, ss_block_hit, ss_strafe_left/right, ss_walk_back, ss_slash, ss_overhead, ss_thrust, ss_combo, parry, shield bash and hit — [itch.io Hadukis](https://hadukis.itch.io/medieval-animation-pack) (search summary; license and price not verified)
- Game Dev Hero sells Sword and Shield packs V1–V3 (UE/FBX) — [itch.io GDH](https://gamedev-hero.itch.io/sword-and-shield-animation-v3-uefbx) (not verified)

### Inferences
- Mixamo is fine to use inside a shipped game binary but not in a public repo or asset bundle. Keep Mixamo-derived files out of open-source repos.
- KayKit's chibi proportions (41-bone rig, large head) mean retargeted strikes will need arm-arc fixes on realistic UBC bodies. Treat KayKit as a pose and timing reference or a fallback for dodges and block-hit, not a drop-in.
- Mixamo's Sword-and-Shield pack is the only free source found with a named strafe, turn, block-walk-ish set and multiple slashes. It is the best gap-filler for strafe, turn-in-place and backstep, provided raw-file redistribution is avoided.

### Gaps
- Exact current Mixamo Sword and Shield and Great Sword pack clip names could not be verified from a primary source. mixamo.com requires a login.
- I found no CC0 itch.io pack with Souls-specific actions (parry, estus drink, backstep) beyond those listed.
- Rokoko's free mocap library license was not researched (no source retrieved).
- No Godot Asset Library melee animation packs were found.

---

## 3. Retargeting pipeline (Blender and Godot) and pitfalls

### Takeaway
In Godot 4.x the lowest-friction path is to import each animation GLB as an AnimationLibrary with a BoneMap on SkeletonProfileHumanoid. Enable Rename Bones, Unique Node, Overwrite Axis, Fix Silhouette (for A-pose sources) and the Remove Tracks options, then share one library across all characters using the same profile. In Blender 5.x the free "Retarget" extension (Expy Kit + AnimAide fork) is the current tool. The main pitfalls are A-pose/T-pose rest mismatches, Mixamo's 0.01 scale, and Mixamo's hips-carried root motion.

### Cited Findings

**Godot 4.x import retargeting** (Godot docs, 4.7 version of "Retargeting 3D Skeletons")
- In the Advanced Import dialog, select the Skeleton3D and set Retarget → `bone_map` to a new BoneMap with SkeletonProfileHumanoid.
- Auto-mapping matches common English bone names. Missing, duplicate or wrong-parent mappings show as magenta or red, but the import still proceeds.

Remove Tracks options:
- Except Bone Transform: removes all tracks except bone Transform tracks.
- Unimportant Positions: removes position tracks except for root_bone and scale_base_bone (for humanoids, only Root and Hips).
- Unmapped Bones: removes Transform tracks for unmapped bones.

Bone Renamer options:
- Rename Bones: renames mapped bones.
- Unique Node: makes the Skeleton a unique node named by `skeleton_name`, so track paths work regardless of hierarchy.

Rest Fixer options:
- Apply Node Transform: useful for Blender exports made without Apply Transform.
- Normalize Position Tracks: stores `motion_scale` from the Hips height, so root motion scales between characters.
- Overwrite Axis: sets bone rests to the profile reference. The docs call it the most important option for sharing animations, but it "can produce horrible results" when the original rests matter.
- Fix Silhouette: matches the reference silhouette. Not needed for T-pose models but should be enabled for A-pose models. It has a `filter` array (for feet) and `base_height_adjustment`.

Reference pose: T-pose, facing +Z, right-handed Y-up, +Y pointing from parent to child joint.

— [Godot docs: Retargeting 3D Skeletons](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html)
- A Godot addon provides a ready `Humanoid_map.tres` and a Godot-retargeted UAL1_Standard.glb on a Quaternius Superhero body (requires Godot 4.6+ for TwoBoneIK3D) — [Codeberg addon](https://codeberg.org/jamesonBradfield/Quaternius_IK_Rigged_with_animations)

**Blender 5.x retargeting tools**
- "Retarget" on Blender Extensions is a fork of Expy Kit and AnimAide, compatible only with Blender 5+. It has presets including Mixamo and Auto-Rig Pro. Version 6.0.1 was updated Nov 30, 2026 — [Blender Extensions: Retarget](https://extensions.blender.org/add-ons/retarget/) (search summary; page 403); [MasterAllArts guide](https://masterallarts.com/learn/blender-free-plugins/bf-04-retarget-extension/)
- Bulletproof Retarget is a one-click tool for Blender 5.0+ with Mixamo, Rigify, UE5, Auto-Rig Pro and other presets — [GitHub Bulletproof-Retarget](https://github.com/MondRubberduck/Bulletproof-Retarget)
- Mixaify retargets Mixamo to Rigify in Blender 5 and requires default bone names — [GitHub mixaify-retarget](https://github.com/netherby/mixaify-retarget)
- The original Mixamo Rig add-on is discontinued. A community "Mixamo Rig 5" exists for Blender 5 — [search summary, mixanimo gumroad](https://mixanimo.gumroad.com/l/mixamorig5)
- No source confirmed Rokoko Retargeting or Auto-Rig Pro compatibility with Blender 5.x (search returned nothing).

**Code-level retarget, as a reference for what tools do**
- One project retargets UAL clips (Rigify DEF- names) onto a 24-bone skeleton in three steps:
  - rotate each target bone so it points the way its source bone points at rest
  - apply each source bone's world rotation-from-rest
  - match the hips on two axes and scale hip travel by the ratio of hip heights
  
  The result matches the UAL mannequin within 0.01. They recommend baking offline because the source GLB is 6.7 MB — [portfolio PR #523](https://github.com/tilakpatell/new-portfolio-website/pull/523)

**Pitfalls**
- Mixamo exports at 0.01 armature scale with a 100x child mesh. Fixes:
  - apply scale, or scale the Hips Z location keys by 0.01 (Graph Editor), then stash the action
  - one plugin's auto-scale broke root motion
  
  — [itch.io post](https://itch.io/post/3463127); [Babylon forum](https://forum.babylonjs.com/t/if-mixamo-transformations-and-bone-alignements-messed-up/29038) (search summaries)
- The UpperChest over-bend in UAL clips is visible on other characters — [Godot Asset Store review](https://store.godotengine.org/asset/quaternius/universal-animation-library/)
- UAL sword clips crossing thighs on custom body shapes (`Sword_Heavy_Combo`) — [gdstudio #1320](https://github.com/Ryubara/gdstudio/issues/1320) (snippet)
- Overwrite Axis can wreck externally authored rests. Godot docs point to the Realtime Retarget module as the alternative — [Godot docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html)

### Inferences
- Simplest path: keep all characters on the Quaternius rig (UBC bodies plus the UAL mannequin share it) so most clips need no retargeting. Retarget only Mixamo or KayKit gap-fillers onto the Quaternius skeleton, preferably in Blender with Retarget. Then export one GLB library and import it in Godot with the same BoneMap as the character.
- Because Godot's humanoid retargeting keeps only Root and Hips position tracks, a Quaternius `root` bone (UE-style naming) should map to Root and carry root motion cleanly.

### Gaps
- No primary source states the UAL rest pose (A or T). Check `A_TPose` against the bind pose on import.
- Blender has no built-in retargeter confirmed in 4.x or 5.x documentation (none found).

---

## 4. Root motion: extracting, converting, in-place vs RM

### Takeaway
Quaternius ships parallel RM and in-place exports (`*_RM` clips and `UAL1_RM.glb`), so no conversion is needed for its clips. Mixamo puts travel on the Hips with no root bone, so either tick "In Place" or add a root bone in Blender and transfer the Hips XZ travel to it. In Godot, set AnimationTree `root_motion_track` to the root bone's position track.

### Cited Findings
- UAL1, UAL2 and the standalone clips each come in full-root-motion and no-root-motion versions. Names with an `_RM` suffix include Roll_RM, Sword_Attack_RM, Sword_Dash_RM, Shield_Dash_RM, Hit_Knockback_RM and ClimbUp_1m_RM. `UAL1_RM.glb` is the RM library — [Quaternius UAL page](https://quaternius.com/packs/universalanimationlibrary.html); [ae3d #854](https://github.com/aether-lang-dev/ae3d/issues/854); [tilakverse-assets](https://github.com/tilakpatell/tilakverse-assets)
- Mixamo encodes travel on the Hips bone and has no root bone. The usual fix:
  1. In Blender, add a `root` bone and parent the Hips to it.
  2. Copy the Hips location keys to root.
  3. Zero the Hips XZ.
  
  — [UE forum](https://forums.unrealengine.com/t/mixamo-animations-root-issue/442472.md); [Urho3D discourse](https://discourse-urho3d.github.io/t/extracting-rootmotion-translations-from-mixamo-animations/5094) (search summaries)
- Tools for this: the older Mixamo-Root script (Godot 4 target, FBX only) reportedly fails on newer Blender. "Import Mixamo – Root Motion" is a Blender extension. AnimExport Pro extracts Hips XZ to object or root keys — [GitHub Mixamo-Root](https://github.com/RichardPerry/Mixamo-Root); [Godot forum](https://forum.godotengine.org/t/blender-addon-for-mixamo-root-motion-in-blender-4-5-godot-4-5/135760); [AnimExport Pro docs](https://superhivemarket.com/products/animexport-pro/docs)
- In Godot, `root_motion_track` must point at a POSITION_3D track, otherwise it returns zero. Tracks created inside Godot weren't picked up as root motion for one user. Use RootMotionView to debug — [Godot forum](https://forum.godotengine.org/t/root-animation-not-applying-using-root-bone/107107); [Godot forum](https://forum.godotengine.org/t/root-motion-seems-impossible-with-animation-tracks-created-in-godot/109348) (search summaries)
- Godot's Normalize Position Tracks stores `motion_scale` (relative to Hips height), so shared root motion scales per character — [Godot docs](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html)

### Inferences
- For Souls-style attacks, using the RM variants (Sword_Attack_RM, Sword_Dash_RM, Roll_RM) lets lunges and rolls carry authored travel. The in-place locomotion plus code-driven velocity is generally easier to tune for responsiveness. Use RM for actions and in-place for locomotion.
- To convert in-place to RM in Blender, key the `root` bone translation over the action and counter-animate the hips. To convert RM to in-place, delete or zero the root bone XZ keys. Both are standard Graph Editor operations; no single source documents them for the Quaternius rig.

### Gaps
- Whether the Quaternius RM is on a `root` bone or on the Armature object in the GLB is not documented by Quaternius.

---

## 5. Authoring missing animations in Blender quickly; Souls attack timing

### Takeaway
Seed new clips from existing UAL poses: copy the Idle_Shield_Loop/Sword_Idle stance, then key anticipation, contact and recovery on the upper body (spine_01 subtree) with arm IK. A real project authored 20 sword-and-shield clips this way: slashes of 0.6 s with contact at about 0.30 s. No primary Souls frame data was found.

### Cited Findings
- A worked example authored 20 sword-and-shield clips with a scripted Blender run (about 22 s for all). Method:
  - seed from `Idle_Shield_Loop` plus a sword ready pose
  - IK-solve the grip on `hand_r.weapon` and `hand_l.shield` sockets
  - spread the chest turn across `spine_01–03`
  - key only the `spine_01` subtree for upper-body layers, with no finger keys
  
  — [moritzbrantner/asset-tooling PR #447](https://github.com/moritzbrantner/asset-tooling/pull/447)
- Timings from that project:
  - Directed slashes (`Sword_Slash_{High,Mid,Low}_{L,C,R}`): 0.6 s, wind-up by 0.18 s, contact at 0.30 s, follow-through by 0.41 s.
  - Heroic: 0.8 s, contact at 0.53 s.
  - Cleave: 0.9 s, contact at 0.5 s with a 120° torso turn.
  - Overhead smash: 1.4 s, raise to 0.7 s, slam by 0.98 s.
  - Guard loops: 2.0 s.
  - Stun loop: 1.5 s.
  - Gameplay: the zone owns the windup, active and recovery windows. Playback is time-scaled so contact lands on the active frame, and the windup hold freezes near 0.18 s.
  
  — [PR #447](https://github.com/moritzbrantner/asset-tooling/pull/447)
- UAL2 already splits combos into hit and recovery clips (e.g., Sword_Regular_A + Sword_Regular_A_Rec), which maps directly onto a "hit → cancel window → recovery" state machine — [Quaternius UAL2 page](https://quaternius.com/packs/universalanimationlibrary2.html); [ae3d #854](https://github.com/aether-lang-dev/ae3d/issues/854)

### Inferences
- At 30 fps, the example slash is about 18 frames, with contact around frame 9 and recovery from frame 12. That is a reasonable Souls light-attack starting point; tune by time-scale rather than re-authoring.
- A three-pose block-out (anticipation, strike, recovery) plus a settle frame, eased via the Graph Editor, is enough for prototype-quality heavy, parry and drink clips when seeded from UAL stances.

### Gaps
- No primary or datamined Dark Souls or Elden Ring straight-sword startup/active/recovery frame data was retrieved. Wikis list motion values only — [Fextralife Long Sword](https://darksouls3.wiki.fextralife.com/Long+Sword). Treat the timings above as one project's tuning, not Souls ground truth.
- No sources were retrieved on Blender pose-to-pose helper add-ons (AnimAide is bundled into the Retarget fork per the search summary).

---

## 6. Adding a sword (hand bone attachment) and CC0 weapon meshes

### Takeaway
Use a Godot BoneAttachment3D on the right hand bone (`hand_r` in UE-style naming, or `RightHand` after Godot humanoid rename), with a child offset node to align the grip. CC0 swords and shields come from Quaternius LowPoly Medieval Weapons (22 weapons, FBX/OBJ/Blend) and the Fantasy Props MEGAKIT.

### Cited Findings
- BoneAttachment3D "attaches to a bone in a Skeleton3D" and copies (or with `override_pose`, overrides) its transform. Its properties are `bone_name`, `bone_idx`, `use_external_skeleton` and `external_skeleton`. Overriding the pose may misbehave alongside SkeletonModifier3D — [Godot class docs: BoneAttachment3D](https://docs.godotengine.org/en/stable/classes/class_boneattachment3d.html)
- Quaternius LowPoly Medieval Weapons: 22 weapons in FBX, OBJ and Blend, CC0, tagged shield and swords — [itch.io LowPoly Medieval Weapons](https://quaternius.itch.io/lowpoly-medieval-weapons) (search summary)
- Quaternius Fantasy Props MEGAKIT: 200+ medieval props including weapons, CC0 — [OGA Fantasy Props MEGAKIT](https://opengameart.org/content/fantasy-props-megakit) (search summary)
- KayKit Adventurers includes a Knight with sword and shield props (CC0) — [html-anime PR #8](https://github.com/nrknithin/html-anime/pull/8)
- A UBC-based project used procedural sword and shield meshes on hand sockets — [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87). Another authored clips against `hand_r.weapon` and `hand_l.shield` sockets — [PR #447](https://github.com/moritzbrantner/asset-tooling/pull/447)

### Inferences
- Godot's humanoid Rename Bones maps the hands to `RightHand` and `LeftHand`, so a BoneAttachment3D set to `RightHand` works across every character sharing the profile.
- For hitboxes, put an Area3D or ShapeCast3D under the same BoneAttachment3D, or under the sword mesh node.

### Gaps
- No glTF confirmation for the Quaternius weapon packs; convert FBX via Blender if needed. Kenney weapon packs were not researched.

---

## 7. Ragdoll setup for these rigs in Godot

### Takeaway
Select the Skeleton3D and choose "Create Physical Skeleton". Godot generates a PhysicalBoneSimulator3D with a PhysicalBone3D and capsule per bone. Prune finger, twist and utility bones (the Quaternius rig has 65 joints including fingers), switch pin joints to Hinge/Cone, and call `physical_bones_start_simulation()` on death.

### Cited Findings
- PhysicalBoneSimulator3D is the parent node that controls the simulation, with PhysicalBone3D children. "Create Physical Skeleton" auto-generates bones, collision shapes and pin joints.
- Remove small and utility bones. Default pin joints "crumple", so start with HingeJoint and ConeJoint, and adjust joints before shapes.
- Start the ragdoll with `physical_bones_start_simulation()`. Pass bone names for a partial ragdoll; nonexistent names fail silently.
- Set collision layers so the CharacterBody3D capsule doesn't interfere.

— [Godot docs: Ragdoll system (4.7)](https://docs.godotengine.org/en/4.7/tutorials/physics/ragdoll_system.html)
- UAL2 mannequins have 65 joints, including finger chains _01–_04 — [ae3d #854](https://github.com/aether-lang-dev/ae3d/issues/854)

### Inferences
- Keep about 11–13 physical bones: pelvis, spine_01, spine_03, head, upper and lower arms, thighs and calves. Hands and feet are optional. Partial ragdoll on the arms can sell hit-reacts.

### Gaps
- No Quaternius-specific ragdoll tutorial was found.

---

## 8. Recommended asset plan for a minimum sword-fighter prototype

### Takeaway
Base everything on one Quaternius rig: a UBC body or the UAL mannequin, plus UAL1 and UAL2. The free Standard tiers cover about 60% of the list. UAL1 Pro or Source and UAL2 Source ($9.99–$14.99 each) add 8-direction locomotion and probably strafes. Mixamo Sword and Shield (retargeted in Blender) or KayKit fills strafe, backstep and dodge gaps. Author parry, drink and stagger in Blender, seeded from UAL poses.

### Cited Findings
- Clip names and availability are from the sources in sections 1–2: [ae3d #854](https://github.com/aether-lang-dev/ae3d/issues/854); [Codeberg addon](https://codeberg.org/jamesonBradfield/Quaternius_IK_Rigged_with_animations); [Kiikurage #10](https://github.com/Kiikurage/game-test/issues/10); [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87); [html-anime PR #8](https://github.com/nrknithin/html-anime/pull/8); [itch.io UAL1](https://quaternius.itch.io/universal-animation-library); [itch.io UAL2](https://quaternius.itch.io/universal-animation-library-2)

### Inferences

Mapping, with a confidence note on each row:

| Action | Primary source (clip) | Tier | Fallback / gap-fill |
|---|---|---|---|
| Idle (combat) | UAL2 `Idle_Shield` / `Idle_Shield_Loop`; UAL1 `Sword_Idle` | Free | `Idle_Loop` |
| Walk | UAL1 `Walk_Loop` | Free | KayKit `Walking_A` |
| Run (jog) | UAL1 `Jog_Fwd_Loop` | Free | KayKit `Running_A` |
| Sprint | UAL1 `Sprint_Loop` | Free | — |
| Strafe L/R/back (lock-on) | UAL1 Pro 8-direction walk/jog; UAL2 Source "strafes" (names unverified) | Paid ($9.99–14.99) | Mixamo Sword and Shield strafe/walk (retarget); KayKit `Walking_Backwards` |
| Turn in place | Not confirmed in UAL | — | Mixamo Sword and Shield turn (retarget), or procedural root rotation |
| Roll | UAL1 `Roll` / `Roll_RM` | Free | KayKit dodges |
| Backstep | Not in UAL (per [Kiikurage PR #87](https://github.com/Kiikurage/game-test/pull/87)) | — | KayKit `Dodge_Backward` (retarget), or author in Blender (about 12–15 frames, from `Idle_Shield`) |
| Light combo x3 | UAL2 `Sword_Regular_A`/`_A_Rec`, `_B`/`_B_Rec`, `_C` (possibly renamed `Sword_Light_*` in v2.2); full chain `Sword_Combo` | Free | UAL1 `Sword_Attack(_RM)`; KayKit 1H attacks |
| Heavy | UAL2 `Sword_Heavy_Combo` (split one hit out; watch the thigh-crossing artifact) | Free/paid unclear | UAL2 `Sword_Dash_RM` as a lunge heavy; author an overhead (about 1.0–1.4 s) |
| Block idle | UAL2 `Sword_Block` / `Idle_Shield` | Free | KayKit `Blocking` |
| Block hit | Not confirmed in UAL (`Shield_OneShot` is possibly a shield bash) | — | KayKit `Block_Hit` (retarget), or author: 2-pose additive shove on spine/arms, about 8–10 frames |
| Guard break | UAL2 `Idle_Shield_Break` | Free | — |
| Parry | Not in UAL | — | Author in Blender (shield swipe out, about 6 frames active), or Mixamo/Hadukis reference |
| Shield bash | UAL2 `Shield_Dash_RM` | Free | — |
| Hit react (light) | UAL1 `Hit_Chest`, `Hit_Head` | Free | KayKit `Hit_A`/`Hit_B` |
| Stagger / knockback | UAL2 `Hit_Knockback` / `Hit_Knockback_RM` | Free | Author a longer stagger by retiming |
| Death | UAL1 `Death01` (UAL2 Source has more deaths) | Free | Ragdoll via PhysicalBoneSimulator3D; KayKit `Death_B` |
| Heal / drink | UAL2 `Consume` (probably an eat/drink gesture, unverified) | Free | Author an upper-body-only clip (raise flask, hold, lower; about 1.2–1.5 s) |
| Jump / fall | UAL1 `Jump_Start` / `Jump_Loop` / `Jump_Land` | Free | — |

Notes for the plan:
- **Budget:** $0 for the free Standards, which cover idle, walk, run, sprint, roll, light combo, block, hit, stagger, death and drink. $25–30 adds the UAL1 and UAL2 Sources for strafes, 8-direction movement, more deaths and the .blend rig for authoring.
- **Recommended pipeline:**
  1. Download the UAL1 and UAL2 GLBs (in-place set for locomotion, RM set for roll, lunge and knockback).
  2. In Godot, import each GLB as an AnimationLibrary with BoneMap/SkeletonProfileHumanoid, Unique Node, and the Remove Tracks options on.
  3. Import the UBC character with the same BoneMap.
  4. Add BoneAttachment3D(`RightHand`) for the sword and BoneAttachment3D(`LeftHand`) for the shield.
  5. Retarget the Mixamo or KayKit gap-fillers in Blender 5 with the Retarget extension onto the UAL .blend rig, then export as GLB.
- **License hygiene:** Quaternius and KayKit are CC0 and safe to commit. Keep Mixamo-derived files out of any public repo (raw-file redistribution is prohibited per the community FAQ).

### Gaps
- Exact paid-tier clip names (strafes, turns, extra deaths, heavy attacks) need confirmation by downloading the packs or opening the quaternius.com animation viewer in a browser.
- Whether `Sword_Heavy_Combo` is in the free Standard or only the Source tier is unconfirmed. It appears in a Standard-based project ([Kiikurage #10](https://github.com/Kiikurage/game-test/issues/10)) but not in the 43-clip mannequin listing ([ae3d #854](https://github.com/aether-lang-dev/ae3d/issues/854)).
