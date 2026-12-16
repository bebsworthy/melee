# Props of the Trial of Arms arena: the portcullis, braziers, torches, banners,
# legion standards, eagles and the statues. Each is one mesh named after the
# slot it fills, at the origin, its front toward -y (Godot +Z).
#
# The statues are the game's own body and armor (the UAL mannequin, CC0, with
# the knight and paladin sets), posed by tools/pose_statues.gd, then remeshed
# into one solid and decimated: carved stone in Godot.

import importlib
import math
import os
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

if os.path.dirname(os.path.abspath(__file__)) not in sys.path:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arena_kit as K  # noqa: E402

importlib.reload(K)
from arena_kit import Build  # noqa: E402

COL = "ArenaProps"
OUT = os.path.join(K.ROOT, "assets", "arena")


def portcullis(b):
    """3.7 x 4.1 m of riveted iron; its spikes touch z = 0."""
    w, h = 1.85, 4.1
    xs = [-w + 0.1 + i * (2 * w - 0.2) / 12 for i in range(13)]
    for x in xs:
        b.shade()
        b.box(x - 0.032, x + 0.032, -0.03, 0.03, 0.22, h, "iron", 0.006, div=9)
        for a in range(4):
            c = [(-0.045, -0.04), (0.045, -0.04), (0.045, 0.04), (-0.045, 0.04)]
            p, q = c[a], c[(a + 1) % 4]
            b.poly([(x, 0, 0.0), (x + q[0], q[1], 0.24), (x + p[0], p[1], 0.24)][::-1], "iron")
    for z in (0.42, 1.02, 1.62, 2.22, 2.82, 3.42, 4.02):
        b.shade()
        b.box(-w, w, -0.055, -0.015, z - 0.05, z + 0.05, "iron", 0.008, div=9)
        b.box(-w, w, 0.015, 0.055, z - 0.05, z + 0.05, "iron", 0.008, div=9)
        for x in xs:
            b.disc(x, -0.055, z, [(0.026, 0.0), (0.02, 0.014), (0.0, 0.02)], "iron", 6)


def brazier(b):
    """A bronze tripod bowl of coals, 1.15 m to the rim."""
    for i in range(3):
        a = math.radians(90 + 120 * i)
        c, s = math.cos(a), math.sin(a)
        pts = [(0.30, 0.0), (0.22, 0.10), (0.14, 0.45), (0.17, 0.75), (0.30, 1.0)]
        for (r0, z0), (r1, z1) in zip(pts[:-1], pts[1:]):
            b.bar((c * r0, s * r0, z0), (c * r1, s * r1, z1), 0.026, "bronze", 6)
        b.lathe(c * 0.31, s * 0.31, [(0.0, 0.0), (0.05, 0.005), (0.055, 0.03), (0.03, 0.07), (0.0, 0.08)], 8, "bronze")
        b.lathe(c * 0.315, s * 0.315, [(0.0, 0.98), (0.035, 1.0), (0.04, 1.04), (0.02, 1.08), (0.0, 1.10)], 8, "bronze")
    b.lathe(0, 0, [(0.15, 0.40), (0.17, 0.42), (0.17, 0.45), (0.15, 0.47)], 16, "bronze", cap=False)
    b.lathe(0, 0, [(0.0, 0.80), (0.10, 0.81), (0.22, 0.87), (0.32, 0.98), (0.38, 1.10), (0.42, 1.12), (0.42, 1.15),
                   (0.36, 1.15), (0.33, 1.06)], 20, "bronze", cap=False)
    b.poly([(0.335 * math.cos(a), 0.335 * math.sin(a), 1.07) for a in [2 * math.pi * i / 16 for i in range(16)]], "coal")
    for i in range(22):
        r, a = 0.27 * math.sqrt(b.rnd()), b.rnd(0, 6.28)
        b.m = Matrix.Translation((r * math.cos(a), r * math.sin(a), 1.09 + 0.05 * (1 - r / 0.27))) \
            @ Matrix.Rotation(b.rnd(0, 6.28), 4, "Z") @ Matrix.Rotation(b.rnd(-0.6, 0.6), 4, "X")
        e = b.rnd(0.03, 0.065)
        b.shade()
        b.box(-e, e, -e * 0.8, e * 0.8, -e * 0.7, e * 0.7, "coal", e * 0.35)
    b.m = Matrix.Identity(4)


def torch(b):
    """A wall torch in an iron cage; the wall is at y = 0."""
    b.box(-0.05, 0.05, -0.02, 0.0, -0.20, 0.16, "iron", 0.006)
    b.bar((0, -0.01, -0.10), (0, -0.17, 0.02), 0.013, "iron", 6)
    b.bar((0, -0.01, 0.10), (0, -0.19, 0.16), 0.013, "iron", 6)
    b.bar((0, -0.13, -0.28), (0, -0.21, 0.26), 0.022, "wood", 8, 0.030, caps=True)
    top = Vector((0, -0.215, 0.28))
    b.lathe(top.x, top.y, [(0.03, 0.16), (0.055, 0.18), (0.055, 0.21), (0.035, 0.23)], 10, "iron", cap=False)
    b.lathe(top.x, top.y, [(0.035, 0.23), (0.05, 0.27), (0.048, 0.34), (0.0, 0.38)], 8, "coal", cap=False)
    for i in range(5):
        a = 2 * math.pi * i / 5
        c, s = math.cos(a), math.sin(a)
        b.bar((top.x + 0.05 * c, top.y + 0.05 * s, 0.20), (top.x + 0.085 * c, top.y + 0.085 * s, 0.38), 0.007, "iron", 4)


def banner(b):
    """1.6 x 3.0 m of cloth hung from z = 0, its picture over the whole sheet."""
    w, h, cols, rows = 1.6, 3.0, 12, 26

    def pt(c, r):
        u, t = c / cols, r / rows
        fold = 0.045 * math.sin(u * math.pi * 5 + 0.6) * (0.35 + 0.65 * t) + 0.02 * math.sin(u * 17 + t * 5) * t
        return (-w / 2 + w * u * (1 - 0.04 * t) + 0.02 * w * t, fold, -h * t)
    for r in range(rows):
        for c in range(cols):
            k = ((c, r + 1), (c + 1, r + 1), (c + 1, r), (c, r))
            b.poly([pt(*q) for q in k], "banner", [(q[0] / cols, 1 - q[1] / rows) for q in k],
                   [(q[1] / rows) for q in k])
    for c in range(6):  # loops over the rod
        x = -w / 2 + w * (c + 0.5) / 6
        b.box(x - 0.05, x + 0.05, -0.036, 0.036, -0.05, 0.036, "red", skip="zY")


def _eagle(b, z=0.0, s=1.0):
    """An imperial eagle, wings raised; its feet at z."""
    old = b.m
    b.m = old @ Matrix.Translation((0, 0, z)) @ Matrix.Scale(s, 4)
    b.lathe(0, 0, [(0.0, -0.02), (0.13, -0.02), (0.14, 0.02), (0.06, 0.05), (0.045, 0.08)], 12, "bronze")
    for i in (-1, 1):
        b.bar((0.045 * i, 0, 0.05), (0.04 * i, 0.0, 0.18), 0.016, "bronze", 6, 0.035)
    b.lathe(0, 0.0, [(0.0, 0.13), (0.055, 0.16), (0.095, 0.26), (0.10, 0.36), (0.07, 0.46), (0.048, 0.52),
                     (0.052, 0.57), (0.045, 0.61), (0.0, 0.64)], 12, "bronze")
    b.bar((0.0, -0.03, 0.575), (0.035, -0.10, 0.545), 0.022, "bronze", 6, 0.004)
    for k in range(5):  # tail
        a = math.radians(-24 + 12 * k)
        b.bar((0, 0.05, 0.2), (math.sin(a) * 0.17, 0.11, 0.02), 0.02, "bronze", 4, 0.026)
    for i in (-1, 1):
        b.bar((0.06 * i, 0.01, 0.44), (0.24 * i, 0.04, 0.60), 0.042, "bronze", 6, 0.034)
        b.bar((0.24 * i, 0.04, 0.60), (0.36 * i, 0.04, 0.80), 0.034, "bronze", 6, 0.015)
        for k in range(8):  # flight feathers
            t = k / 7
            root = Vector((i * (0.08 + 0.27 * t), 0.03, 0.42 + 0.36 * t ** 1.3))
            a = math.radians(-78 + 112 * t)
            ln = 0.26 + 0.14 * math.sin(t * 2.6)
            d = Vector((i * math.cos(a), 0.12, math.sin(a))).normalized()
            n = Vector((-d.z, 0, d.x)) * 0.032 * (1 if i > 0 else -1)
            tip, mid = root + d * ln, root + d * ln * 0.6
            off = Vector((0, 0.006 * k, 0))
            q = [root - n * 0.7 + off, mid - n + off, tip + off, mid + n + off, root + n * 0.7 + off]
            b.poly(q if i > 0 else q[::-1], "bronze")
            b.poly([p + Vector((0, 0.012, 0)) for p in (q[::-1] if i > 0 else q)], "bronze")
    b.m = old


def eagle(b):
    _eagle(b)


def standard(b):
    """An aquila on a pole, 3.2 m, with a small vexillum."""
    b.bar((0, 0, 0), (0, 0, 2.6), 0.024, "wood", 8, caps=True)
    b.lathe(0, 0, [(0.16, 0.0), (0.17, 0.04), (0.06, 0.10), (0.04, 0.2)], 12, "bronze")
    for z, r in ((1.35, 0.15), (1.68, 0.15)):
        b.disc(0, -0.02, z, [(r, 0.0), (r * 0.96, 0.03), (r * 0.7, 0.035), (r * 0.6, 0.02), (0.0, 0.07)], "bronze", 16)
    b.box(-0.36, 0.36, -0.022, 0.022, 2.42, 2.46, "bronze", 0.006)
    for r in range(6):
        for c in range(6):
            def p(u, t):
                return (-0.32 + 0.64 * u / 6, -0.035 - 0.015 * math.sin(u * 2.1 + t), 2.42 - 0.50 * t / 6)
            k = ((c, r + 1), (c + 1, r + 1), (c + 1, r), (c, r))
            b.poly([p(*q) for q in k], "red", [(q[0] * 0.1, q[1] * -0.1) for q in k], [0.1 * q[1] / 6 for q in k])
    _eagle(b, 2.62, 0.8)


# --- statues ---------------------------------------------------------------------------

# name: (pose written by tools/pose_statues.gd, height scale, triangles)
STATUES = {"statue_guard": ("guard", 1.12, 9000), "statue_death": ("death", 1.12, 9000),
           "statue_salute": ("salute", 1.12, 9000), "statue_niche": ("captain", 1.05, 6000)}


def statue(name, src, scale, tris, col):
    """One carved solid from a posed body: swelled a little (blades are thin for
    stone), remeshed into one skin, decimated; planar UVs in metres."""
    before = set(bpy.data.objects)
    bpy.ops.wm.obj_import(filepath=src, forward_axis="NEGATIVE_Z", up_axis="Y")
    parts = [o for o in bpy.data.objects if o not in before]
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts:
        o.select_set(True)
        o.data.materials.clear()
    bpy.context.view_layer.objects.active = parts[0]
    if len(parts) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    o.name = o.data.name = name
    bm = bmesh.new()
    bm.from_mesh(o.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0004)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * 0.006
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary], sides=0)
    bm.to_mesh(o.data)
    bm.free()
    for kind, args in (("REMESH", {"mode": "VOXEL", "voxel_size": 0.009}),
                       ("SMOOTH", {"factor": 0.4, "iterations": 2}),
                       ("DECIMATE", {"ratio": 1.0})):
        m = o.modifiers.new(kind, kind)
        for k, v in args.items():
            setattr(m, k, v)
        if kind == "DECIMATE":
            n = sum(len(p.vertices) - 2 for p in o.data.polygons)
            m.ratio = min(1.0, tris / max(n, 1))
        bpy.ops.object.modifier_apply(modifier=m.name)
    me = o.data
    me.transform(Matrix.Scale(scale, 4))
    low = min(v.co.z for v in me.vertices)
    me.transform(Matrix.Translation((0, 0, -low)))
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for p in me.polygons:
        ax = max(range(3), key=lambda i: abs(p.normal[i]))
        for li in p.loop_indices:
            c = me.vertices[me.loops[li].vertex_index].co
            uv.data[li].uv = (c.x, c.z) if ax == 1 else ((c.y, c.z) if ax == 0 else (c.x, c.y))
    ca = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
    ca.data.foreach_set("color", [1.0, 0.5, 0.0, 1.0] * len(me.loops))
    me.materials.append(K.material("statue"))
    me.shade_smooth()
    me.set_sharp_from_angle(angle=math.radians(50))
    for c in list(o.users_collection):
        c.objects.unlink(o)
    col.objects.link(o)
    return o


PROPS = {"gate": portcullis, "brazier": brazier, "torch": torch, "banner": banner, "eagle": eagle,
         "standard": standard}


def make(statues_dir=None):
    """Builds every prop in a row beside the arena; the statues too when the
    folder of posed bodies is given."""
    K.clear(COL)
    col = K.collection(COL)
    out = []
    for k, (name, fn) in enumerate(PROPS.items()):
        b = Build("prop_" + name, 40 + k)
        fn(b)
        out += K.to_objects(b, COL, False, 80 if name == "banner" else 40)
    if statues_dir:
        for name, (src, scale, tris) in STATUES.items():
            out.append(statue("prop_" + name, os.path.join(statues_dir, "statue_%s.obj" % src), scale, tris, col))
    print("props:", {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in out})
    return out


def finish(rays=40):
    """Bakes each prop's own occlusion and writes assets/arena/props/<name>.glb."""
    objs = [o for o in bpy.data.collections[COL].objects if o.type == "MESH"]
    for o in objs:
        o.location = (0, 0, 0)
    bpy.context.view_layer.update()
    for o in objs:
        if "banner" not in o.name:
            K.bake_ao([o], [o], rays, 0.6, 1.1)
    for o in objs:
        K.export([o], os.path.join(OUT, "props", o.name[5:] + ".glb"))
    for i, o in enumerate(objs):  # in a row, to look at
        o.location = (-16 + 3.4 * i, -34, 0)
