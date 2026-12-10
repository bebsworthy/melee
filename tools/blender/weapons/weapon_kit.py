"""Shared helpers for the Blender weapon generators (the longsword and the
tower shield), on the knight's armor kit: K.mat gives the same aged shaders,
K.loft / K.tube / K.rivets the same construction, so the weapons match the
armor.

Weapons are modeled in their Godot space, the space the grip transforms in
data/weapons/ expect: the sword's grip point at the origin, blade along -Z,
edges +/-X, flats +/-Y; the shield's face centre at the origin, +Z out of the
face, +Y up. Each object carries a 90-degree X rotation so it stands sensibly
in the viewport; weapon_export bakes that rotation into the mesh and exports
with +Y up, which lands the vertices back in Godot space unchanged.
"""
import math
import os
import sys

import bpy
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
for p in (PARENT, HERE):
    if p not in sys.path:
        sys.path.insert(0, p)

PALADIN = os.path.join(PARENT, "paladin")
if PALADIN not in sys.path:
    sys.path.insert(0, PALADIN)

import armor_kit as K  # noqa: E402
import armor_shaders  # noqa: E402
import paladin_kit as PK  # noqa: E402


def _wood(g):
    """Plain haft wood: grain stretched along the object's Z."""
    vec = armor_shaders._stretch(g, (6.0, 6.0, 0.7))
    grain = g.noise(40.0, 6.0, 0.75, vector=vec)
    wear = g.ramp(g.noise(7.0, 5.0, 0.6), 0.0, 1.0, 0.35, 0.75)
    col = g.mix(grain, (0.115, 0.065, 0.032), (0.048, 0.026, 0.013))
    col = g.mix(wear, col, (0.07, 0.045, 0.024))
    g.finish(col, 0.0, g.ramp(grain, 0.55, 0.78), g.bump(grain, 0.25, 0.0012))


# Weapons-only material, added beside the knight's (its own entries untouched).
K.MATERIALS.setdefault("Wood", ((0.35, 0.22, 0.12), 0.0, 0.75))
armor_shaders.BUILDERS.setdefault("Wood", _wood)


def mat(name):
    """The knight's materials by default; the paladin's (Gold, GoldEtched,
    GoldBright, gems, PLeather) for the paladin's weapons."""
    if name in PK.MATERIALS:
        return PK.mat(name)
    return K.mat(name)


def collection(name):
    col = K.collection(name)
    K.clear_collection(col)
    return col


def place(ob):
    """Stands a Godot-space weapon up in the viewport (see the module doc)."""
    ob.rotation_euler = (math.radians(90.0), 0.0, 0.0)
    return ob


def angles(seg):
    return [2.0 * math.pi * k / seg for k in range(seg)]


def circle(center, z, rx, ry=None, seg=24):
    ry = rx if ry is None else ry
    return [Vector((center[0] + math.cos(a) * rx, center[1] + math.sin(a) * ry, z))
            for a in angles(seg)]


def revolve(name, profile, col, material, seg=24, center=(0.0, 0.0), smooth=True):
    """profile: (radius, z) pairs revolved around Godot Z, capped flat."""
    rings = [circle(center, z, max(r, 2e-4), seg=seg) for r, z in profile]
    ob = K.loft(name, rings, col, mat(material), smooth=smooth)
    _cap(ob, rings[0], rings[-1])
    return place(ob)


def loft(name, rings, col, material, closed=True, caps=False, smooth=True):
    ob = K.loft(name, rings, col, mat(material), closed=closed, smooth=smooth)
    if caps:
        _cap(ob, rings[0], rings[-1])
    return place(ob)


def _cap(ob, first, last):
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.verts.ensure_lookup_table()
    n = len(first)
    try:
        bm.faces.new(bm.verts[i] for i in range(n))
        bm.faces.new(bm.verts[i] for i in range(len(bm.verts) - n, len(bm.verts)))
    except ValueError:
        pass
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(ob.data)
    bm.free()


def tube(name, pts, radius, col, material, closed=False, sides=8, radii=None):
    return place(K.tube(name, pts, radius, col, mat(material), closed=closed,
                        sides=sides, radii=radii))


def rivets(name, spots, radius, col, material):
    return place(K.rivets(name, spots, radius, col, mat(material)))
