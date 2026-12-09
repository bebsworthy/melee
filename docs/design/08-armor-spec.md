# Armor spec: mix-and-match armor for the player and enemies

Scope: armor in four slots that any character can wear in any combination, built in code like the sword and shield, first as looks, then with stats (absorption, poise, equip load). This is a draft: the phase numbers and their place in the plan are decision 2 below.

Every value is a **starting value**: it goes in `data/` and is tuned live in F4.

## 0. Ground rules

- **One skeleton, four slots:** head, chest, arms, legs (Elden Ring's split). Every piece fits the UAL mannequin in its bind pose and moves with the same 65-bone skeleton. There is no retarget, and no per-combination authoring.
- **Data, not code.** A piece is an `ArmorData` resource plus a generator recipe. Adding a piece adds data.
- **One rule set for both sides.** The player, the dummies, the hollow and the knight wear armor from their `Loadout` through the same `CharacterModel` code, and take damage through the same absorption and poise rules.
- **Redistributable, committed.** Built by our own scripts (`make_sword.gd` / `make_shield.gd` style), or from a source whose licence allows redistribution, recorded in `04-asset-notes.md`; the `.glb` files are committed in `assets/armor/`. Nothing goes in `assets/_private/`.
- **Looks first, stats second.** The pieces must look right on every clip before they change a number.

## 1. The body today (measured 2026-12-07)

- One `MeshInstance3D` (`Mannequin`) under `Skeleton3D`, skinned, 4 weights per vertex, with two surfaces:
  - `M_Main`: 3,389 vertices, 5,732 triangles (the shell);
  - `M_Joints`: 5,157 vertices, 8,012 triangles (the joint pieces and the fingers).
- The bind pose is a T-pose: 1.83 m tall, 1.94 m across the arms.
- The dummy and the hollow tint it (`_body_color()`).
- There is nothing to hide by: the body is one mesh, so §2 splits it.

## 2. Hiding the body: regions

A piece hides the body it covers, so skin doesn't show through armor and hidden triangles aren't drawn.

- **Regions** (both sides together): `HEAD`, `NECK`, `CHEST`, `BELLY`, `HIPS`, `UPPER_ARMS`, `FOREARMS`, `HANDS`, `THIGHS`, `SHINS`, `FEET`.
- **Bone → region table** in `data/armor/body_regions.tres`. For example, `spine_02` / `spine_03` / the clavicles map to `CHEST`, `spine_01` to `BELLY`, `pelvis` to `HIPS`, and the fingers and thumbs to `HANDS`.
- **`BodyRegions.split(mesh)`** runs at load and is cached statically, like `ClipMirror`:
  - Each triangle goes to the region of its vertices' dominant bone; on a tie, the region of the first vertex.
  - The output is one `MeshInstance3D` per region under the same `Skeleton3D` and skin, with both surfaces kept.
  - Border vertices are duplicated with the same position, normal and weights, so there is no seam.
  - About 11 regions × 2 surfaces = 22 draws per character, which is fine for three characters. Merging comes later, if it shows in a profile.
- **What a piece hides is explicit** (`ArmorData.hides`), not derived from its slot. An open-faced helm hides `NECK`, not `HEAD`.
- *Not chosen:* a shader mask (a region id per vertex, hidden regions discarded). It is one draw call, but it replaces the body's materials and the dummy tint path. Revisit if draw calls matter.

## 3. Hiding armor parts: part tags

Mix-and-match without per-pair authoring is FromSoft's "invisible flags".

- A piece's model may name some meshes `Part_<tag>`.
- `ArmorData.hides_parts` lists the tags it hides on the *other* equipped pieces.
- On each equip, a part is visible unless another equipped piece hides its tag.

| Tag | On | Hidden by |
|---|---|---|
| `collar` | chest pieces (the hauberk's neck, the jerkin's collar) | helms with a gorget or a coif |
| `cuffs` | chest pieces (sleeve ends) | gauntlets and vambraces that reach the elbow |
| `skirt` | chest pieces (the hauberk's skirt, the tabard's lower panels) | leg pieces with tassets |
| `boot_top` | leg pieces (boot cuffs) | long greaves |

## 4. Building armor: two kinds of piece

### Rigid plates (first)

A plate rides one bone, as a weapon does: a `BoneAttachment3D` with a transform in that bone's space.

| Piece | Plates (bone) |
|---|---|
| Helm | skull (`Head`), optional visor and gorget (`neck_01`) |
| Breastplate | front and back (`spine_03`), fauld (`spine_01`) |
| Arms | pauldron (`upperarm_*` or `clavicle_*`), vambrace (`lowerarm_*`), back-of-hand plate (`hand_*`, no fingers) |
| Legs | cuisse (`thigh_*`), poleyn (`calf_*`, at the knee), greave (`calf_*`), sabaton top (`foot_*`) |

- **Fitted from the body, not measured by hand.** For each plate, the generator:
  1. takes the bind-pose body vertices dominated by that bone;
  2. puts them in bone space and finds the largest radius per angle sector at each station along the bone;
  3. lofts the plate (`MeshKit` rings) at that radius plus a clearance from the recipe (starting value 1.5 cm).

  The plates follow the mannequin's shape without hand-measured numbers, and a body change means regenerating.
- **Joints.** Plates overlap the next segment by 2–4 cm. At the elbow and knee the body (or a skinned undersuit) shows through the gap, as in real plate.
- **Hands.** Nothing covers the fingers, so the sword grip fit (`HandGripModifier`, `GripFit`) stays valid. Gloves need a refit and come later.
- **Feet.** Nothing goes under the sole: foot IK and the ±1 mm foot contact stay as they are.

### Skinned shells (second)

These are pieces that cross a joint: a mail hauberk, a leather jerkin, a cloth tabard, trousers, a hood.

- **Made from the body itself:**
  1. Take the body's own vertices in the regions the piece covers.
  2. Push each along its smoothed normal by the offset (starting values: mail 1.2 cm, leather 0.8 cm, cloth 1.5 cm).
  3. Cut at the recipe's hem lines: planes in bone space, e.g. the sleeve 6 cm past the elbow, the hem at mid-thigh.
  4. Solidify: an inner wall and a rim at the cuts.
- **Exact weights.** Every vertex keeps the weights of the body vertex it came from, so there is no weight transfer and the shell moves exactly like the skin under it.
- **Added geometry** has no source vertex: the tabard's panels hanging below the body, a skirt. The front and back panels take `pelvis` 50% plus each thigh 25%, the classic trick so they don't tear between the legs. Spring bones for cloth are "Later".
- **Risk: concave spots.** At the armpit and the crotch, normals pushed outward cross each other. To handle that, the shell is smoothed (Laplacian, a few passes, cut lines pinned) and hems stay clear of the armpit. Check with the clash test (§7).
- **Export:** a `.glb` holding the mannequin skeleton and the skinned mesh (`GLTFDocument` from a scene with `Skeleton3D` + `MeshInstance3D` + `Skin`). On equip, the mesh moves under the character's `Skeleton3D`, and the skin binds by bone name.

### Model layout and materials

- **One `.glb` per piece.** Top-level children named `Rigid_<bone>` (rigid plates, already in that bone's space) or `Skinned` (a skinned mesh). `Part_<tag>` meshes may sit under either.
- **Materials** are untextured PBR like the weapons: `Steel`, `DarkSteel`, `Mail` (darker, rougher metal), `Leather`, `Cloth`. `ArmorData.tint` recolors the `Cloth` and `Leather` surfaces, so the same pieces read differently on enemies.

## 5. Data

**`ArmorData`** (`data/armor/*.tres`):

| Field | Meaning |
|---|---|
| `id` | |
| `slot` | `HEAD`, `CHEST`, `ARMS`, `LEGS` |
| `scene` | the `.glb` |
| `hides` | body regions it hides (flags) |
| `hides_parts` | part tags it hides on other pieces |
| `tint` | cloth / leather color |
| `absorb` | physical damage stopped, 0–1 (§6) |
| `poise` | added to the wearer's poise (§6) |
| `weight` | added to the equip load (§6) |

**Other changes:**

- **`Loadout.armor`**: four entries, one per slot (null = none). Armor isn't cycled in game; a menu is "Later". Presets live in `data/loadouts/`.
- **`CharacterModel.dress(a: ArmorData)`** / **`undress(slot)`**. Each call works out the hidden regions and parts again. `CharacterModel.armor` is what is worn, by slot.
- **Debug:**
  - F8 cycles the player's preset: none / leather / mail / plate / mixed.
  - F1 shows the worn pieces and the totals.
  - `anim_viewer -- --armor=id,id,...` renders them with `--shots=`.

## 6. Stats (after the looks)

> Done for the player (2026-12-09): `ArmorRules`, `Poise`, `ArmorTuning`; it wears the plate set (the knight set), not mail. Still open: enemies' armor, and the HP / swing damage rebalance below.

Elden Ring's model, cut down to one damage type, since all damage is physical today.

- **Absorption** multiplies, so pieces stack with diminishing returns:
  - total = 1 − Π(1 − `absorb`ᵢ);
  - damage taken = damage × (1 − total), applied in `_damage` after the guard;
  - the player and the hollow share it (`ArmorRules`, pure).
- **Poise.** The hollow already has flinch poise (`poise_max` 20, drained by damage, refilled after `poise_regen_delay` 2 s, ×`hyperarmor_poise_scale` 0.3 during hyperarmor):
  - That moves into a shared `Poise` class (pure, unit-tested).
  - The player gets one: today every unguarded hit flinches it.
  - Poise = the actor's base + Σ armor `poise`. Player base: 0, so no armor flinches as now. Hollow base: 12.
- **Equip load** = Σ armor `weight` / `equip_load_max` (starting value 60).
  - Tiers: light < 30%, medium < 70%, heavy < 100%, overloaded ≥ 100%.
  - Each tier sets a stamina regen scale and a move cost scale. These multiply with the stance's in-hand scales from Phase 15: the shield counts only in the hand, armor always counts because it is worn.

| Tier | Regen scale | Move cost scale | Roll |
|---|---|---|---|
| Light | 1.05 | 0.9 | as now |
| Medium | 1.0 | 1.0 | as now |
| Heavy | 0.9 | 1.15 | speed × 0.85, i-frames as now |
| Overloaded | 0.8 | 1.3 | no roll: backstep only |

### Starting sets

| Set | Worn by | Pieces | Absorb (head / chest / arms / legs) | Total absorb | Poise | Weight (load) |
|---|---|---|---|---|---|---|
| None | the dummy | | 0 | 0% | 0 | 0 |
| Leather | the hollow | cap, jerkin (skinned), bracers, boots | 0.04 / 0.10 / 0.04 / 0.06 | 22% | 8 | 8 (13%, light) |
| Mail | the player (default) | coif (skinned), hauberk (skinned) + tabard, vambraces, chausses + greaves | 0.06 / 0.15 / 0.05 / 0.08 | 30% | 16 | 22 (37%, medium) |
| Plate | the knight | helm, breastplate + pauldrons, vambraces, cuisses + greaves | 0.09 / 0.20 / 0.07 / 0.12 | 40% | 40 | 38 (63%, medium) |

- **The hollow keeps its time-to-kill.** Its poise stays 20 (base 12 + leather 8). Its HP goes from 200 to 155, so 22% absorption leaves fights as long as now.
- **The player in mail takes 30% less damage.** The hollow's swing damage rises by the same factor (÷ 0.7), so the player's survival is as now and taking the armor off is a real risk.

## 7. Checks and tests

- **Unit** (gdUnit4):
  - `ArmorRules`: the absorption product, the poise sum and the load tiers.
  - `BodyRegions`: every triangle is in exactly one region, every region is non-empty, and the vertex count matches the source plus the border duplicates.
  - Part hiding.
  - `Poise`, moved from the hollow with its tests.
- **Clash:** `anim_viewer -- --armor=... --armor-clash`, like `--shield-clash`:
  - For each rigid plate, the deepest visible body vertex inside the plate's lofted cross-section, over a clip list: idle, jog, sprint, roll, the light and heavy strings, the guard, the guard break, the death.
  - For shells, the smallest distance between a shell vertex and its source vertex, which only the cut lines and smoothing can break.
  - Target: 0 mm in idle and guard; at most 5 mm anywhere else, as the shield allows.
- **Refits to rerun:**
  - `--shield-clash` with vambraces on: the forearm gets thicker against the board's 6.5 cm clearance.
  - The sword grip check (`--cam=fist_top`) with hand plates on.
  - `arena -- --footik` with sabatons on.
  - The death ragdoll: the plates ride `BoneAttachment3D`s, which follow the physical bones.
- **Visual:** `--shots=` of each set on the extreme clips, front and back (`--cam=back`).
- **Smoke:** `arena --smoke` with every character armored; a new `_smoke_armor` checks damage taken, a poise flinch and a load tier on the roll's stamina cost.
- **Performance:** frame time with three armored characters against today's, measured once in the arena and noted in the plan.

## 8. Phases (proposed)

1. **Armor A: regions and rigid plates.**
   - `BodyRegions`, `ArmorData`, `CharacterModel.dress`.
   - `make_armor.gd`'s plate fitter, then the plate set.
   - F8 presets and `--armor-clash`.
   - Playtest: "Does the plate set look right through every move?"
2. **Armor B: skinned shells.** The shell generator (offset, cut, solidify, smooth); the hauberk, coif, jerkin, tabard; part tags; the leather and mail sets. Playtest: "Do mixed sets look intentional?"
3. **Armor C: stats.**
   - `ArmorRules`, shared `Poise` on the player, equip load tiers.
   - The hollow's HP and swing damage rebalanced as in §6.
   - Playtest: "Is heavier armor a real trade?"

## Later (not here)

Gloves (a grip refit), cloth physics or spring bones (tabard, cape), damage types (slash, strike, thrust) and per-type absorption, an equipment menu, helmet hair and faces (the mannequin has neither), body types.

## Decisions to make

1. **Generate in Godot code or in Blender?**
   - Godot code (recommended): `make_armor.gd` on `MeshKit`, the same toolchain as the sword and shield, no new build dependency. The shells copy the body's own vertices, so they need no weight transfer from Blender.
   - Blender (the MCP is available; scripts in `tools/blender/`): Solidify, Shrinkwrap and Data Transfer weights for free, but Blender becomes needed to regenerate. A fallback if the code shells look poor.
2. **Before or after the knight (Phase 16)?** Recommended: Armor A and B before it, so the knight is built as a plate knight; Armor C after it, so the knight's balance is tuned once with armor.
3. **The player's default:** mail (recommended: a mid-weight start), or no armor until it is chosen in a menu.
4. **Load tiers:** change only regen, move cost and roll speed (recommended: UAL has one roll clip), or add a slower "heavy" roll from another clip now.
