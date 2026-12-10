# The whole paladin set: every piece's generator, then each piece parented to
# its bone (armor_kit's rig / skin tables; the piece names match the knight's).
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/make_paladin.py

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):   # HERE first: the paladin's make_* shadow the knight's
    if p in sys.path:
        sys.path.remove(p)
    sys.path.insert(0, p)
import armor_kit as K  # noqa: E402
import paladin_kit as PK  # noqa: E402

PIECES = ("make_undersuit", "make_helm", "make_chest", "make_arms", "make_legs")


def build():
    for name in PIECES:
        mod = importlib.import_module(name)
        importlib.reload(mod)
        mod.build()
    importlib.reload(K)
    importlib.reload(PK)
    arm = K.ensure_mannequin()
    for piece, bone in K.rig(arm):
        print("rig", piece, "->", bone)
    # The paladin's own blend band: the lion head stays on the clavicle.
    for piece, a, b in PK.skin(arm):
        print("skin", piece, "->", a, "/", b)


if __name__ == "__main__":
    build()
