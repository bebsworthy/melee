## 2026-12-08: knight set in Blender, exported to Godot

Took spec decision 1's fallback (Blender, via the MCP for Blender), with the "Shapes + baked textures" approach, after the `inspiration/` sheets.

- Scripts: `tools/blender/` — `make_{helm,chest,arms,legs,undersuit}.py` (lofted plates, skinned cloth: mantle, cape, split tabard, mail skirt, finger scales), `armor_shaders.py` (aged procedural materials), `armor_lod.py` (decimate per slot), `armor_bake.py` (2048 px atlas per slot, into git-ignored `tools/blender/_bake/`), `armor_export.py`, `export_knight.py` (all of it, ~3 min).
- Output: `assets/armor/knight_{helm,chest,arms,legs,undersuit}.glb`, each a skeleton + one skinned mesh `Skinned` (rigid plates weighted 1.0 to their bone, not `Rigid_<bone>` nodes), 1024 px JPEG maps, ~1.1 MB each. Triangles: helm 6k, chest 15k, arms 11k, legs 10k, undersuit 9k (~51k).
- Godot: `CharacterModel.dress(id, scene, hides_body)` / `undress(id)` (binds rebuilt by bone name); `anim_viewer -- --armor=knight`. The undersuit hides the whole body (no `BodyRegions` yet).
- Known: cape vs pauldron backs and cape / tabard vs knee plates still overlap in lunges and the block (stiff skinned cloth); dummy tint would tint armor (`_body_color` paints every MeshInstance3D); no stats or `BodyRegions` yet.

## 2026-12-08: the player wears the set

- `ArmorData` (`scripts/combat/armor_data.gd`: id, slot HEAD / CHEST / ARMS / LEGS / UNDER, scene, `hides_body`), five pieces in `data/armor/knight_*.tres`.
- `Loadout.armor`; `Player._equip_loadout` dresses each piece (`CharacterModel.dress_piece`, keyed by slot). `data/loadouts/player.tres` wears the knight set. Runs, blocks and ragdolls with it (arena `--shots`); suite passes.
