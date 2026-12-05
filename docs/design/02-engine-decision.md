# Engine decision

**Decision: Godot 4.7.x stable, GDScript, Jolt physics (default since 4.6).** Upgrade to 4.8 only after it ships stable.
**Runner-up: Unity 6.3 LTS (C#).** Not chosen: Unreal 5.8.
Full evidence: `docs/research/notes/Souls combat feel and engine choice/engine_assessment.md`.

## Why Godot

| Need | Godot 4.7 | Unity 6.3 | Unreal 5.8 |
|---|---|---|---|
| Skeletal anim, blend spaces, state machines | AnimationTree, BlendSpace1D/2D | Animator (mature) | Anim Blueprints, Motion Matching (best) |
| Retargeting | BoneMap + SkeletonProfileHumanoid on import | Humanoid/Mecanim | IK Retargeter |
| Root motion | `root_motion_track` + `get_root_motion_position()` | `OnAnimatorMove` | Montages + Motion Warping (best) |
| Ragdoll | PhysicalBoneSimulator3D (partial via `influence`) | Ragdoll wizard | Physics Asset + Physical Animation (best) |
| Xbox pad on macOS | SDL3 since 4.5 (rumble to verify on day 1) | Known driver/rumble gaps on macOS | Limited macOS testing; M5/macOS 26 startup issue reported |
| AI agent can edit everything as text | Yes: `.tscn`/`.tres`/`.gd` | Partly: YAML scenes are brittle | No: Blueprints/assets are binary |
| Headless run + unit tests | `--headless`, gdUnit4 / GUT | batchmode (slow) | Heavy |
| Cost / size | Free, MIT, ~150 MB | Free under $200K | Free under $1M, ~100 GB |

Unreal has the deepest combat tooling, but we can't edit it as text and it is the weakest on macOS. Unity is a solid second choice: C# suits an agent well, but scene editing through YAML is fragile and Xbox rumble on macOS is unreliable. Godot already has everything this prototype needs, and Claude can read, diff and test every file in it.

## Known Godot risks → mitigations

1. **Retarget/import friction** (rest pose, axis, foot sliding) → one rig family only (Quaternius); BoneMap with Overwrite Axis + Normalize Position Tracks; validate walk + attack + roll before bulk import.
2. **Root-motion jitter** → AnimationTree in manual process mode, advanced from `_physics_process`; root motion → velocity on the CharacterBody3D.
3. **Windows hidden in animation keys** → windows live in `ActionData` resources evaluated against playback time, not in Call Method tracks; unit-tested headlessly.
4. **New IK/modifier APIs (4.6+)** → foot IK and look-at are stretch goals.
5. **Jolt ragdoll quirks** → ragdoll only on death; separate collision layers for capsule vs bones; check bone names (typos fail silently).
6. **Headless false passes** (parse errors still exit 0) → test wrapper runs `--import` first, applies a timeout, greps the log for `SCRIPT ERROR|Parse Error|ERROR`, and asserts an expected test count.
7. ~~**macOS Bluetooth rumble unverified**~~ → **Verified 2026-12-05:** Xbox pad input and rumble (both motors) work over USB and Bluetooth in Godot 4.7.2 on macOS 27.
