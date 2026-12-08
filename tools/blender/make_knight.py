# The whole knight set: runs every piece's generator, then parents each piece
# to its bone.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_knight.py

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import armor_kit as K  # noqa: E402

PIECES = ("make_undersuit", "make_helm", "make_chest", "make_arms", "make_legs")


def build():
    for name in PIECES:
        mod = importlib.import_module(name)
        importlib.reload(mod)
        mod.build()
    importlib.reload(K)
    arm = K.ensure_mannequin()
    for piece, bone in K.rig(arm):
        print("rig", piece, "->", bone)
    for piece, a, b in K.skin(arm):
        print("skin", piece, "->", a, "/", b)


if __name__ == "__main__":
    build()
