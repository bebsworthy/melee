"""Builds and exports both weapons: generate -> armor_lod -> armor_bake ->
weapon_export, writing assets/weapons/longsword.glb and tower_shield.glb.
Run inside Blender (the MCP session, or blender --background --python).
Full-size bakes go in the git-ignored tools/blender/_bake/.
"""
import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):
    if p not in sys.path:
        sys.path.insert(0, p)

import weapon_kit
import make_longsword
import make_tower_shield
import weapon_export
import armor_lod
import armor_bake

for m in (weapon_kit, make_longsword, make_tower_shield, weapon_export,
          armor_lod, armor_bake):
    importlib.reload(m)

BUDGET = {"Longsword": 4000, "TowerShield": 3500}


def run():
    out = {}
    for mod in (make_longsword, make_tower_shield):
        mod.build()
        armor_lod.reduce(mod.COLLECTION, BUDGET[mod.COLLECTION])
        armor_bake.bake_slot(mod.COLLECTION)
        armor_bake.assign(mod.COLLECTION)
        out[mod.NAME] = weapon_export.export(mod)
        mod.build()  # restore the full-res procedural version in the file
    for name, (path, tris, size) in out.items():
        print("%s: %s (%d tris, %d KiB)" % (name, path, tris, size // 1024))
    return out


if __name__ == "__main__":
    run()
