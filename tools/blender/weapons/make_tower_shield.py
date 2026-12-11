"""The tower shield, the paladin's: a full gold board (the paladin set's
aged gold), an engraved face panel, a bright gold rolled rim, border band,
keel and rivets, a domed boss with a teal gem; leather forearm strap and
hand grip on the back.

Godot shield space (as data/weapons/ expects): the face centre at the origin,
+Z out of the face, +Y up, the wearer's forearm along X on the back, hand
toward -X. The back fittings sit where the heater shield's do (grip at
x -0.12, strap at x 0.12, the same distances off the back), so both are
fitted the same way (anim_viewer --shield-grip). Flat board: a curved one came back into the
hanging arm (Playtest 12).
"""
import math

import bpy
from mathutils import Vector

import weapon_kit as W
import armor_kit as K

NAME = "tower_shield"
NODE = "Shield"
COLLECTION = "TowerShield"

HALF_W = 0.27
TOP = 0.54
BOTTOM = -0.52
CORNER = 0.07
THICK = 0.015
GRIP_X = -0.12
GRIP_Y = 0.02  # where the fist closes
ARM_X = 0.12
# Room for plate arms, as on the heater (tools/make_shield.gd has the why).
GRIP_OFF = 0.116
ARM_OFF = 0.12
STRAP_SLACK = 0.043
PAD_THICK = 0.028


def outline(scale=1.0, n_corner=7):
    """A rounded rectangle (x, y), counter-clockwise seen from the face
    (+Z), starting at the top right corner's end."""
    cx, cty, cby = HALF_W - CORNER, TOP - CORNER, BOTTOM + CORNER
    pts = []
    corners = [(-cx, cty, math.pi * 0.5), (-cx, cby, math.pi),
               (cx, cby, math.pi * 1.5), (cx, cty, 0.0)]
    for ccx, ccy, a0 in corners:
        for i in range(n_corner + 1):
            a = a0 + math.pi * 0.5 * i / n_corner
            pts.append(Vector((ccx + math.cos(a) * CORNER,
                               ccy + math.sin(a) * CORNER, 0.0)) * scale)
    return pts


def _plate(col, name, scale, z0, z1, material):
    """The outline at `scale`, as a solid slab from z0 (back) to z1 (face)."""
    import bmesh
    pts = outline(scale)
    bm = bmesh.new()
    back = [bm.verts.new((p.x, p.y, z0)) for p in pts]
    front = [bm.verts.new((p.x, p.y, z1)) for p in pts]
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((back[i], back[j], front[j], front[i]))
    bm.faces.new(tuple(reversed(back)))
    bm.faces.new(tuple(front))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(W.mat(material))
    K.shade(ob, 40.0)
    return W.place(ob)



def _band(col, name, s_out, s_in, z, material):
    """A flat border band on the face between two outline scales."""
    import bmesh
    po, pi = outline(s_out), outline(s_in)
    bm = bmesh.new()
    vo = [bm.verts.new((p.x, p.y, z)) for p in po]
    vi = [bm.verts.new((p.x, p.y, z)) for p in pi]
    n = len(po)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((vi[i], vi[j], vo[j], vo[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    for f in bm.faces:
        if f.normal.z < 0:
            f.normal_flip()
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(W.mat(material))
    return W.place(ob)


def _keel(col):
    """The vertical ridge down the face's centre line."""
    rings = []
    y0, y1 = BOTTOM + 0.10, TOP - 0.10
    for i in range(13):
        u = i / 12.0
        y = y0 + (y1 - y0) * u
        w = 0.030 * (1.0 - 0.25 * abs(2.0 * u - 1.0))
        h = 0.020 * (1.0 - 0.35 * abs(2.0 * u - 1.0) ** 2) * (1.0 - abs(2.0 * u - 1.0) ** 6)
        z = 0.0085
        rings.append([Vector((-w, y, z)), Vector((-w * 0.38, y, z + h * 0.82)),
                      Vector((0.0, y, z + h)), Vector((w * 0.38, y, z + h * 0.82)),
                      Vector((w, y, z))])
    W.loft("Keel", rings, col, "GoldBright", closed=False)


def _boss(col):
    """The domed boss over the keel, with a gilt collar ring."""
    cy = 0.07
    prof = [(0.085, 0.006), (0.082, 0.016), (0.068, 0.034), (0.042, 0.048),
            (0.014, 0.055), (0.004, 0.056)]
    rings = [W.circle((0.0, cy), z, r, seg=28) for r, z in prof]
    W.loft("Boss", rings, col, "Gold", caps=True)
    ring = [Vector((math.cos(a) * 0.088, cy + math.sin(a) * 0.088, 0.009))
            for a in W.angles(36)]
    W.tube("Boss_ring", ring, 0.004, col, "GoldBright", closed=True, sides=8)
    import paladin_kit as PK
    for ob in PK.gem("BossGem", Vector((0.0, cy, 0.0545)), Vector((0.0, 0.0, 1.0)),
                     0.016, col, "GemTeal"):
        W.place(ob)


def _rim(col):
    pts = [Vector((p.x, p.y, 0.0075)) for p in outline(0.995)]
    W.tube("Rim", pts, 0.0065, col, "Gilt", closed=True, sides=8)


def _rivets(col):
    spots = []
    pts = outline(0.945)
    step, walked = 0.105, 0.05
    for i in range(len(pts)):
        a, b = pts[i], pts[(i + 1) % len(pts)]
        seg = (b - a).length
        while walked <= seg:
            p = a.lerp(b, walked / seg)
            spots.append((Vector((p.x, p.y, 0.004)), Vector((0, 0, 1))))
            walked += step
        walked -= seg
    W.rivets("Rivets", spots, 0.007, col, "GoldBright")


def _back(col):
    zb = -THICK
    # Forearm strap: a leather loop along Y at ARM_X.
    pts = []
    for i in range(19):
        th = math.pi * i / 18.0
        pts.append(Vector((ARM_X, 0.075 * math.cos(th),
                           zb - (ARM_OFF + STRAP_SLACK) * math.sin(th) ** 0.6)))
    W.tube("Strap", pts, 0.012, col, "PLeather", sides=4)
    # The pad the forearm leans on.
    rings = []
    for k in range(5):
        a = math.pi * 0.5 * k / 4.0
        inset = 0.02 * (1.0 - math.cos(a))
        ring = []
        for t in W.angles(20):
            c, s = math.cos(t), math.sin(t)
            ring.append(Vector((ARM_X + math.copysign(abs(c) ** 0.45, c) * (0.05 - inset),
                                math.copysign(abs(s) ** 0.45, s) * (0.06 - inset),
                                zb + 0.001 - PAD_THICK * math.sin(a))))
        rings.append(ring)
    W.loft("Pad", rings, col, "PLeather", caps=True)
    # Hand grip: a leather bar along Y at GRIP_X on two posts.
    zc = zb - GRIP_OFF
    W.tube("GripBar", [Vector((GRIP_X, GRIP_Y + y, zc)) for y in (-0.062, -0.02, 0.02, 0.062)],
           0.0135, col, "PLeather", sides=8)
    for y in (-0.062, 0.062):
        W.tube("Post_%s" % ("l" if y < 0 else "r"),
               [Vector((GRIP_X, GRIP_Y + y, zc)), Vector((GRIP_X, GRIP_Y + y * 1.08, zb + 0.002))],
               0.011, col, "PLeather", sides=4)


def sockets():
    zb = -THICK
    return {
        "Socket_Grip": (GRIP_X, GRIP_Y, zb - GRIP_OFF),
        "Socket_Arm": (ARM_X, 0.0, zb - ARM_OFF),
        "Socket_Face": (0.0, 0.0, 0.0),
        "Socket_Back": (0.0, 0.0, zb),
    }


def build():
    col = W.collection(COLLECTION)
    _plate(col, "Board", 1.0, -THICK, 0.0, "Gold")
    _plate(col, "Face", 0.86, -0.002, 0.0075, "Gold")
    _band(col, "Etch", 0.915, 0.845, 0.0085, "GoldEtched")
    _keel(col)
    _boss(col)
    _rim(col)
    _rivets(col)
    _back(col)
    return col
