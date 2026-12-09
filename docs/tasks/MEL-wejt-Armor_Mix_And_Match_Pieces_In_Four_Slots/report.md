## 2026-12-08: knight set in Blender, exported to Godot

Took spec decision 1's fallback (Blender, via the MCP for Blender), with the "Shapes + baked textures" approach, after the `inspiration/` sheets.

- Scripts: `tools/blender/` — `make_{helm,chest,arms,legs,undersuit}.py` (lofted plates, skinned cloth: mantle, cape, split tabard, mail skirt, finger scales), `armor_shaders.py` (aged procedural materials), `armor_lod.py` (decimate per slot), `armor_bake.py` (2048 px atlas per slot, into git-ignored `tools/blender/_bake/`), `armor_export.py`, `export_knight.py` (all of it, ~3 min).
- Output: `assets/armor/knight_{helm,chest,arms,legs,undersuit}.glb`, each a skeleton + one skinned mesh `Skinned` (rigid plates weighted 1.0 to their bone, not `Rigid_<bone>` nodes), 1024 px JPEG maps, ~1.1 MB each. Triangles: helm 6k, chest 15k, arms 11k, legs 10k, undersuit 9k (~51k).
- Godot: `CharacterModel.dress(id, scene, hides_body)` / `undress(id)` (binds rebuilt by bone name); `anim_viewer -- --armor=knight`. The undersuit hides the whole body (no `BodyRegions` yet).
- Known: cape vs pauldron backs and cape / tabard vs knee plates still overlap in lunges and the block (stiff skinned cloth); dummy tint would tint armor (`_body_color` paints every MeshInstance3D); no stats or `BodyRegions` yet.

## 2026-12-08: the player wears the set

- `ArmorData` (`scripts/combat/armor_data.gd`: id, slot HEAD / CHEST / ARMS / LEGS / UNDER, scene, `hides_body`), five pieces in `data/armor/knight_*.tres`.
- `Loadout.armor`; `Player._equip_loadout` dresses each piece (`CharacterModel.dress_piece`, keyed by slot). `data/loadouts/player.tres` wears the knight set. Runs, blocks and ragdolls with it (arena `--shots`); suite passes.

## 2026-12-09: stats on the player

- `ArmorData.absorb / poise / weight`; the knight set carries the spec's plate numbers (40% absorb, poise 40, weight 38 = 63% load, medium).
- `ArmorRules` (pure: product, sums, tier) + `ArmorTuning` (`data/tuning/armor_tuning.tres`, in the F4 panel); `Poise` (pure), used by the player and, moved from its own fields, the hollow.
- Player: absorb in `_damage` after the guard (ripostes too); unguarded hits go through poise, heavies included; load tier scales stamina regen, roll / backstep / sprint cost and the roll's clock; overloaded turns a roll press into a backstep. F1 line "armor".
- Per the spec's tiers, wearing nothing is a light load: +5% regen, ×0.9 move cost.
- Checks: `armor_rules_test`, `poise_test`; `_smoke_armor` (the other smoke checks run bare at a medium load). Frame-data sheet: the armor's totals and, for each enemy swing, hits to kill and to flinch in armor.
- Open: enemies wear nothing, and enemy damage is not raised (the spec's ÷0.7 was for a player in mail), so the player lasts about 1.7× longer.
