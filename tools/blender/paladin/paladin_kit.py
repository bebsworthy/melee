# Shared helpers for the paladin generators: armor_kit plus the paladin's own
# materials (warm gold, gold mail, cream and red embroidered cloth, cabochon
# gems) and detail helpers (gem settings). The knight's armor_kit is imported,
# not changed.

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):   # HERE first: the paladin's modules shadow the knight's
    if p in sys.path:
        sys.path.remove(p)
    sys.path.insert(0, p)
import armor_kit as K  # noqa: E402

importlib.reload(K)
import paladin_shaders as PS  # noqa: E402

importlib.reload(PS)

# name: (albedo, metallic, roughness) - the flat fallback and viewport colour.
MATERIALS = {
    "Gold": ((0.650, 0.370, 0.085), 0.95, 0.40),
    "GoldEtched": ((0.580, 0.330, 0.075), 0.95, 0.44),
    "GoldBright": ((0.800, 0.540, 0.180), 0.95, 0.30),
    "GoldMail": ((0.330, 0.215, 0.070), 0.85, 0.55),
    "Cream": ((0.500, 0.430, 0.310), 0.0, 0.9),
    "RedCloth": ((0.240, 0.032, 0.026), 0.0, 0.9),
    "PLeather": ((0.085, 0.042, 0.019), 0.0, 0.7),
    "Padding": ((0.052, 0.038, 0.026), 0.0, 0.9),
    "GemRed": ((0.380, 0.012, 0.022), 0.0, 0.1),
    "GemBlue": ((0.015, 0.050, 0.400), 0.0, 0.1),
    "GemTeal": ((0.012, 0.300, 0.240), 0.0, 0.1),
    "GemAmber": ((0.650, 0.280, 0.025), 0.0, 0.1),
    "PVoid": ((0.02, 0.02, 0.02), 0.0, 1.0),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    col, metal, rough = MATERIALS[name]
    m.use_nodes = True
    if not PS.build(m, name):
        m.node_tree.nodes.clear()
        out = m.node_tree.nodes.new("ShaderNodeOutputMaterial")
        bsdf = m.node_tree.nodes.new("ShaderNodeBsdfPrincipled")
        m.node_tree.links.new(bsdf.outputs[0], out.inputs["Surface"])
        bsdf.inputs["Base Color"].default_value = (*col, 1.0)
        bsdf.inputs["Metallic"].default_value = metal
        bsdf.inputs["Roughness"].default_value = rough
    m.diffuse_color = (*col, 1.0)
    m.metallic = metal
    m.roughness = rough
    return m


# --- details ---------------------------------------------------------------

def gem(name, c, n, r, col, color="GemRed", h=0.55, bezel=True, ry=None, up=None):
    """A cabochon at point c facing n: a half-sunk ellipsoid dome of radius r
    in a gold bezel ring. ry makes it oval (a teardrop stands on `up`).
    Returns the objects."""
    n = Vector(n).normalized()
    if up is None:
        u = n.orthogonal().normalized()
    else:
        u = Vector(up).cross(n).normalized()
    v = n.cross(u)
    ry = ry or r
    rm = min(r, ry)
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=14, v_segments=9, radius=1.0)
    for vert in bm.verts:
        x, y, z = vert.co
        vert.co = c + u * (x * r) + v * (y * ry) + n * (z * rm * h + rm * 0.12)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(mat(color))
    K.shade(ob, 80.0)
    out = [ob]
    if bezel:
        ring = [c + (u * math.cos(a) * r + v * math.sin(a) * ry) * 1.1 + n * rm * 0.08
                for a in (2 * math.pi * i / 16 for i in range(16))]
        out.append(K.tube(name + "Bezel", ring, rm * 0.24, col, mat("Gold"), closed=True,
                          sides=6))
    return out


def gem_row(name, profile, spots, r, col, colors=("GemRed", "GemBlue", "GemTeal"), off=0.0):
    """Gems along a profile at (h, phi) spots, cycling colours."""
    out = []
    for i, (h, phi) in enumerate(spots):
        c = profile.point(h, phi, off)
        n = profile.point(h, phi, off + 0.01) - c
        out += gem("%s%d" % (name, i), c, n, r, col, colors[i % len(colors)])
    return out


def disc(name, c, n, r, depth, col, material, verts=20):
    """A flat round boss facing n (brooches, sun discs)."""
    n = Vector(n).normalized()
    rot = n.to_track_quat("Z", "Y").to_euler()
    return K.cylinder(name, c + n * depth * 0.4, r, depth, col, rotation=rot, verts=verts,
                      material=material)


def ribbon(name, pts, widths, dirs, col, material, thickness=0.003):
    """A tapering band through pts: at each point the band spans
    +-widths[i]/2 along dirs[i] (loft of 2-point rings, solidified)."""
    rings = [[p - d.normalized() * (w / 2), p + d.normalized() * (w / 2)]
             for p, w, d in zip(pts, widths, dirs)]
    ob = K.loft(name, rings, col, material, closed=False)
    K.solidify(ob, thickness, offset=0.0)
    K.apply_all(ob)
    return ob


def skin(arm):
    """K.skin with the paladin's pauldron blend band: the lion head (out to
    x ~ 0.23) stays on the clavicle, only the outer bell follows the arm."""
    saved = K.SKINNED["Pauldron_l"]
    K.SKINNED["Pauldron_l"] = (0, "clavicle_l", "upperarm_l", 0.24, 0.32)
    try:
        return K.skin(arm)
    finally:
        K.SKINNED["Pauldron_l"] = saved
