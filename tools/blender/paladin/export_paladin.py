# The paladin set end to end: generate every piece (make_paladin), cut each
# slot to its game budget (armor_lod), bake its textures (armor_bake) and
# export one .glb per slot to assets/armor/ as paladin_<slot> (armor_export).
# The shared pipeline keys on the slot collection names, which the paladin
# shares with the knight. Takes a few minutes.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/export_paladin.py

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):   # HERE first: the paladin's make_* shadow the knight's
    if p in sys.path:
        sys.path.remove(p)
    sys.path.insert(0, p)

SLOTS = {"Helm": "paladin_helm", "Chest": "paladin_chest", "Arms": "paladin_arms",
         "Legs": "paladin_legs", "Undersuit": "paladin_undersuit"}


def build():
    import make_paladin
    importlib.reload(make_paladin)
    make_paladin.build()
    mods = [importlib.reload(importlib.import_module(n))
            for n in ("armor_lod", "armor_bake", "armor_export")]
    lod, bake, export = mods
    print("lod", lod.reduce_all())
    for slot in lod.BUDGET:
        bake.bake_slot(slot)
        bake.assign(slot, True)
    for slot, name in SLOTS.items():
        path, tris, size = export.export_slot(slot, name)
        print("export", slot, path, tris, "tris", size // 1024, "KiB")


if __name__ == "__main__":
    build()
