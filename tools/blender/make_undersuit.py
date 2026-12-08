# The knight's undersuit: the body's own mesh pushed out along its normals,
# keeping the body's skin weights (spec 4, skinned shells). Mail over the
# torso, neck and arms, dark leather over the hips and legs, gloves and boots.
# The head is left out (the helm hides it).
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_undersuit.py

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import armor_kit as K  # noqa: E402

importlib.reload(K)
import bmesh  # noqa: E402
import bpy  # noqa: E402

# Region of a vertex's dominant bone: (material, offset along the normal).
MAIL = ("Mail", 0.006)
LEGS = ("Gambeson", 0.005)
GLOVE = ("Leather", 0.002)
BOOT = ("Leather", 0.0015)
SKIP = None


def region(bone):
    if bone == "Head":
        return SKIP
    if bone.startswith(("hand_", "index", "middle", "pinky", "ring", "thumb")):
        return GLOVE
    if bone.startswith(("foot_", "ball_")):
        return BOOT
    if bone.startswith(("thigh_", "calf_")) or bone in ("pelvis", "root"):
        return LEGS
    return MAIL


def build():
    arm = K.ensure_mannequin()
    body = bpy.data.objects["Mannequin"]
    col = K.collection("Undersuit")
    K.clear_collection(col)
    mats = {name: K.mat(name) for name in ("Mail", "Gambeson", "Leather")}

    ob = body.copy()
    ob.data = body.data.copy()
    ob.name = ob.data.name = "Undersuit"
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    col.objects.link(ob)
    for m in list(ob.modifiers):
        if m.type != "ARMATURE":
            ob.modifiers.remove(m)

    names = {g.index: g.name for g in ob.vertex_groups}
    me = ob.data
    dom = {}
    for v in me.vertices:
        g = max(v.groups, key=lambda g: g.weight) if v.groups else None
        dom[v.index] = region(names[g.group]) if g else MAIL

    bm = bmesh.new()
    bm.from_mesh(me)
    bm.verts.ensure_lookup_table()
    bm.normal_update()
    for v in bm.verts:
        r = dom[v.index]
        if r is not None:
            v.co += v.normal * r[1]
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if dom[v.index] is None], context="VERTS")
    me.materials.clear()
    order = list(mats)
    for name in order:
        me.materials.append(mats[name])
    deform = bm.verts.layers.deform.verify()
    for f in bm.faces:
        votes = {}
        for v in f.verts:
            dv = v[deform]
            if dv:
                g = max(dv.items(), key=lambda kv: kv[1])[0]
                r = region(names[g]) or MAIL
                votes[r[0]] = votes.get(r[0], 0) + 1
        f.material_index = order.index(max(votes, key=votes.get)) if votes else 0
    bm.to_mesh(me)
    bm.free()
    print("Undersuit tris", K.tris(ob), "skinned to", ob.parent.name if ob.parent else None)
    return ob


if __name__ == "__main__":
    build()
