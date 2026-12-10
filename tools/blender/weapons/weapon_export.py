"""Exports a weapon collection as a rigid prop GLB for Godot: one mesh named
after the weapon's node ("Sword" / "Shield") with Socket_* marker children,
baked textures as 1024px JPEGs.

The meshes are modeled in Godot space and carry a 90-degree X display
rotation (weapon_kit.place); baking that world matrix into the vertices and
exporting with +Y up lands them back in Godot space, so the grip transforms
in data/weapons/ fit unchanged.
"""
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):
    if p not in sys.path:
        sys.path.insert(0, p)

import armor_export  # noqa: E402  (_small_maps, TEX_SIZE)

ROOT = os.path.abspath(os.path.join(HERE, "..", "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "weapons")


def export(module):
    """module: make_longsword / make_tower_shield (COLLECTION, NODE, NAME,
    sockets())."""
    src = bpy.data.collections[module.COLLECTION]
    col = bpy.data.collections.new("Export_" + module.COLLECTION)
    bpy.context.scene.collection.children.link(col)
    parts = []
    for o in src.all_objects:
        if o.type != "MESH":
            continue
        c = o.copy()
        c.data = o.data.copy()
        col.objects.link(c)
        mw = o.matrix_world.copy()
        c.parent = None
        for m in list(c.modifiers):
            c.modifiers.remove(m)
        c.data.transform(mw)
        c.matrix_world.identity()
        parts.append(c)
    with bpy.context.temp_override(active_object=parts[0], selected_editable_objects=parts,
                                   selected_objects=parts, object=parts[0]):
        bpy.ops.object.join()
    ob = parts[0]
    ob.name = ob.data.name = module.NODE
    rot = Matrix.Rotation(math.radians(90.0), 4, "X")
    for sname, pos in module.sockets().items():
        e = bpy.data.objects.new(sname, None)
        e.empty_display_size = 0.02
        col.objects.link(e)
        e.parent = ob
        e.matrix_parent_inverse.identity()
        e.location = rot @ Vector(pos)
    mats = {s.material for s in ob.material_slots if s.material}
    undo = [u for m in mats for u in armor_export._small_maps(m)]
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    ob.select_set(True)
    for child in ob.children:
        child.select_set(True)
    bpy.context.view_layer.objects.active = ob
    os.makedirs(OUT_DIR, exist_ok=True)
    path = os.path.join(OUT_DIR, module.NAME + ".glb")
    try:
        bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", use_selection=True,
                                  export_animations=False, export_apply=False,
                                  export_image_format="JPEG", export_jpeg_quality=88,
                                  export_yup=True)
    finally:
        for n, big, small in undo:
            n.image = big
            bpy.data.images.remove(small)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        for child in list(ob.children):
            bpy.data.objects.remove(child)
        bpy.data.objects.remove(ob)
        bpy.data.collections.remove(col)
    return path, tris, os.path.getsize(path)
