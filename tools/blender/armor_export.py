# Exports each armor slot to a .glb for Godot: the mannequin's skeleton and
# one skinned mesh named "Skinned". Rigid plates are weighted wholly to the
# bone they ride, so the whole slot is one mesh, one material and one draw.
# The baked maps go in as JPEG at TEX_SIZE.
#
# Run after make_knight, armor_lod and armor_bake (the slots carry their
# "<Slot>_Baked" material):
#   import armor_export; armor_export.export_all()

import os

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "armor")
SLOTS = {"Helm": "knight_helm", "Chest": "knight_chest", "Arms": "knight_arms",
         "Legs": "knight_legs", "Undersuit": "knight_undersuit"}
TEX_SIZE = 1024


def _armature():
    return next(o for o in bpy.data.objects if o.type == "ARMATURE")


def _meshes(slot):
    return [o for o in bpy.data.collections[slot].all_objects if o.type == "MESH"]


def _flatten(o, col):
    """A copy of o in bind-pose model space, skinned: a bone-parented plate
    gets its bone at weight 1."""
    c = o.copy()
    c.data = o.data.copy()
    col.objects.link(c)
    bone = o.parent_bone if o.parent_type == "BONE" else None
    mw = o.matrix_world.copy()
    c.parent = None
    for m in list(c.modifiers):
        c.modifiers.remove(m)
    c.data.transform(mw)
    c.matrix_world.identity()
    if bone:
        c.vertex_groups.clear()
        g = c.vertex_groups.new(name=bone)
        g.add(list(range(len(c.data.vertices))), 1.0, "REPLACE")
    return c


def _small_maps(mat):
    """Swaps the material's images for TEX_SIZE copies; returns the undo."""
    undo = []
    for n in mat.node_tree.nodes:
        if n.type == "TEX_IMAGE" and n.image and n.image.size[0] > TEX_SIZE:
            small = n.image.copy()
            small.scale(TEX_SIZE, TEX_SIZE)
            undo.append((n, n.image, small))
            n.image = small
    return undo


def export_slot(slot, name=None):
    name = name or SLOTS[slot]
    arm = _armature()
    prev = arm.data.pose_position
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    col = bpy.data.collections.new("Export_" + slot)
    bpy.context.scene.collection.children.link(col)
    parts = [_flatten(o, col) for o in _meshes(slot)]
    with bpy.context.temp_override(active_object=parts[0], selected_editable_objects=parts,
                                   selected_objects=parts, object=parts[0]):
        bpy.ops.object.join()
    ob = parts[0]
    ob.name = ob.data.name = "Skinned"
    ob.parent = arm
    ob.matrix_parent_inverse = arm.matrix_world.inverted()
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mats = {s.material for s in ob.material_slots if s.material}
    undo = [u for m in mats for u in _small_maps(m)]
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    arm.select_set(True)
    bpy.context.view_layer.objects.active = arm
    path = os.path.join(OUT_DIR, name + ".glb")
    try:
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_animations=False, export_skins=True, export_apply=False,
                                  export_image_format="JPEG", export_jpeg_quality=88,
                                  export_yup=True)
    finally:
        for n, big, small in undo:
            n.image = big
            bpy.data.images.remove(small)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        bpy.data.objects.remove(ob)
        bpy.data.collections.remove(col)
        arm.data.pose_position = prev
    return path, tris, os.path.getsize(path)


def export_all():
    return {slot: export_slot(slot) for slot in SLOTS}
