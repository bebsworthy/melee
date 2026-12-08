# Cuts each armor slot down to its game budget with a collapse Decimate,
# after the generators and before the bake (the bake unwraps and bakes the
# reduced meshes, so the textures fit them).
#
#   import armor_lod; armor_lod.reduce_all()

import bpy

# Triangles per slot for the game (both sides together).
BUDGET = {"Helm": 6000, "Chest": 15000, "Arms": 11000, "Legs": 10000, "Undersuit": 9000}


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


def _meshes(slot):
    return [o for o in bpy.data.collections[slot].all_objects if o.type == "MESH"]


def reduce(slot, budget=None):
    """Decimates every mesh of the slot by the same ratio, so the slot lands
    near its budget; returns (before, after)."""
    budget = budget or BUDGET[slot]
    obs = _meshes(slot)
    before = sum(tris(o) for o in obs)
    ratio = min(1.0, budget / max(before, 1))
    if ratio < 1.0:
        for o in obs:
            m = o.modifiers.new("LOD", "DECIMATE")
            m.decimate_type = "COLLAPSE"
            m.ratio = ratio
            m.use_collapse_triangulate = True
            with bpy.context.temp_override(object=o, active_object=o):
                # First in the stack: a skinned piece keeps its Armature
                # modifier, which must not be applied.
                bpy.ops.object.modifier_move_to_index(modifier="LOD", index=0)
                bpy.ops.object.modifier_apply(modifier="LOD")
    return before, sum(tris(o) for o in obs)


def reduce_all():
    return {slot: reduce(slot) for slot in BUDGET}
