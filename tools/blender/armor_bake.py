# Bakes a slot's procedural shaders (armor_shaders) to textures for the game:
# all the slot's meshes share one UV atlas and four maps (albedo, roughness,
# metallic, tangent-space normal). Baking needs Cycles (AO, Pointiness) and
# runs in the rest pose, so skinned pieces bake undeformed.
#
#   import armor_bake; armor_bake.bake_slot("Chest")
#
# Output: assets/armor/textures/<slot>_{albedo,rough,metal,normal}.png and a
# material "<slot>_Baked" using them (assign() swaps it onto the pieces).

import math
import os

import bpy

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
# Full-size bake output, kept out of the Godot project and git: the game gets
# the smaller copies armor_export.py puts in each .glb.
OUT_DIR = os.path.join(ROOT, "tools", "blender", "_bake")
PASSES = (("albedo", "sRGB"), ("rough", "Non-Color"), ("metal", "Non-Color"),
          ("normal", "Non-Color"))


def _meshes(slot):
    col = bpy.data.collections[slot]
    return [o for o in col.all_objects if o.type == "MESH"]


def _select(obs):
    bpy.ops.object.mode_set(mode="OBJECT") if bpy.context.object and bpy.context.object.mode != "OBJECT" else None
    for o in bpy.context.view_layer.objects:
        o.select_set(False)
    for o in obs:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def unwrap(obs, margin=0.004):
    """One atlas for all the slot's meshes: smart project, then pack."""
    for o in obs:
        if not o.data.uv_layers:
            o.data.uv_layers.new(name="UVMap")
    _select(obs)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=margin,
                             scale_to_bounds=False)
    bpy.ops.uv.pack_islands(margin=margin, rotate=True)
    bpy.ops.object.mode_set(mode="OBJECT")


def _image(slot, name, size, space):
    key = "%s_%s" % (slot, name)
    img = bpy.data.images.get(key)
    if img is None or tuple(img.size) != (size, size):
        if img is not None:
            bpy.data.images.remove(img)
        img = bpy.data.images.new(key, size, size, alpha=False, float_buffer=False)
    img.colorspace_settings.name = space
    return img


def _targets(mats, img):
    nodes = []
    for m in mats:
        nt = m.node_tree
        n = nt.nodes.get("BakeTarget") or nt.nodes.new("ShaderNodeTexImage")
        n.name = "BakeTarget"
        n.image = img
        n.location = (400, 300)
        for o in nt.nodes:
            o.select = False
        n.select = True
        nt.nodes.active = n
        nodes.append(n)
    return nodes


def _as_emission(mats, input_name):
    """Routes each material's Principled input (Base Color, Metallic) into an
    emission output, so EMIT bakes it as is; returns an undo list. (A DIFFUSE
    color bake would come out black where the metal is metallic.)"""
    undo = []
    for m in mats:
        nt = m.node_tree
        out = next(n for n in nt.nodes if n.type == "OUTPUT_MATERIAL")
        bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
        surf = out.inputs["Surface"].links[0].from_socket
        em = nt.nodes.new("ShaderNodeEmission")
        sock = bsdf.inputs[input_name]
        if sock.is_linked:
            nt.links.new(sock.links[0].from_socket, em.inputs["Color"])
        else:
            v = sock.default_value
            em.inputs["Color"].default_value = (
                tuple(v) if hasattr(v, "__len__") else (v, v, v, 1.0))
        nt.links.new(em.outputs[0], out.inputs["Surface"])
        undo.append((nt, out, surf, em))
    return undo


def bake_slot(slot, size=2048, samples=16, margin=8):
    scene = bpy.context.scene
    try:
        scene.render.engine = "CYCLES"
    except TypeError:
        pass
    scene.cycles.samples = samples
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    prev = arm.data.pose_position if arm else None
    if arm:
        arm.data.pose_position = "REST"
    assign(slot, baked=False)
    obs = _meshes(slot)
    unwrap(obs)
    mats = {s.material for o in obs for s in o.material_slots if s.material}
    os.makedirs(OUT_DIR, exist_ok=True)
    _select(obs)
    bake = scene.render.bake
    bake.margin = margin
    bake.use_clear = True
    bake.target = "IMAGE_TEXTURES"
    images = {}
    for name, space in PASSES:
        img = _image(slot, name, size, space)
        _targets(mats, img)
        if name == "rough":
            bpy.ops.object.bake(type="ROUGHNESS")
        elif name == "normal":
            bake.normal_space = "TANGENT"
            bpy.ops.object.bake(type="NORMAL")
        else:
            undo = _as_emission(mats, "Base Color" if name == "albedo" else "Metallic")
            try:
                bpy.ops.object.bake(type="EMIT")
            finally:
                for nt, out, surf, em in undo:
                    nt.links.new(surf, out.inputs["Surface"])
                    nt.nodes.remove(em)
        img.filepath_raw = os.path.join(OUT_DIR, "%s_%s.png" % (slot.lower(), name))
        img.file_format = "PNG"
        img.save()
        images[name] = img
    for m in mats:
        n = m.node_tree.nodes.get("BakeTarget")
        if n:
            m.node_tree.nodes.remove(n)
    if arm:
        arm.data.pose_position = prev
    baked_material(slot, images)
    return images


def baked_material(slot, images):
    name = slot + "_Baked"
    m = bpy.data.materials.get(name) or bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs[0], out.inputs["Surface"])

    def tex(img, x):
        n = nt.nodes.new("ShaderNodeTexImage")
        n.image = img
        n.location = (-500, x)
        return n

    nt.links.new(tex(images["albedo"], 300).outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex(images["rough"], 0).outputs["Color"], bsdf.inputs["Roughness"])
    nt.links.new(tex(images["metal"], -300).outputs["Color"], bsdf.inputs["Metallic"])
    nm = nt.nodes.new("ShaderNodeNormalMap")
    nt.links.new(tex(images["normal"], -600).outputs["Color"], nm.inputs["Color"])
    nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def assign(slot, baked=True):
    """Puts the baked material on every face of the slot's pieces (or back to
    the procedural ones, kept in the 'procedural' custom property)."""
    m = bpy.data.materials.get(slot + "_Baked")
    for o in _meshes(slot):
        # Swap each slot's material in place: face indices stay, so the
        # procedural look comes back by swapping again.
        if "procedural" not in o:
            o["procedural"] = [s.material.name if s.material else ""
                               for s in o.material_slots]
        names = list(o["procedural"])
        for i, s in enumerate(o.material_slots):
            if baked:
                s.material = m
            elif i < len(names):
                s.material = bpy.data.materials.get(names[i]) if names[i] else None
