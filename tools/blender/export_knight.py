# The knight set end to end: generate every piece, cut each slot to its game
# budget (armor_lod), bake its textures (armor_bake) and export one .glb per
# slot to assets/armor/ (armor_export). Takes about 3 minutes.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/export_knight.py

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)


def build():
    import make_knight
    importlib.reload(make_knight)
    make_knight.build()
    mods = [importlib.reload(importlib.import_module(n))
            for n in ("armor_lod", "armor_bake", "armor_export")]
    lod, bake, export = mods
    print("lod", lod.reduce_all())
    for slot in lod.BUDGET:
        bake.bake_slot(slot)
        bake.assign(slot, True)
    for slot, (path, tris, size) in export.export_all().items():
        print("export", slot, path, tris, "tris", size // 1024, "KiB")


if __name__ == "__main__":
    build()
