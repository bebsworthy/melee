# Shared helpers for the armor generators (Blender 5.x, bpy).
#
# Pieces are modelled on the UAL mannequin in its bind pose, in world space
# (Blender Z-up, the character faces -Y). A shell is a loft of superellipse
# rings around a vertical axis; trims and lames reuse the same profile with an
# outward offset, so everything that sits on a piece follows its shape.
#
# Run a generator in a live Blender with
#   exec(open("/abs/path/tools/blender/make_helm.py").read())
# or headless with
#   Blender -b --python tools/blender/make_helm.py

import math
import os

import importlib
import sys

import bmesh
import bpy
from mathutils import Vector

if os.path.dirname(os.path.abspath(__file__)) not in sys.path:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import armor_shaders  # noqa: E402

importlib.reload(armor_shaders)
AGED = True  # procedural aged shaders (else flat colours)

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", ".."))
MANNEQUIN = os.path.join(ROOT, "assets", "characters", "mannequin", "UAL_Mannequin.glb")
ARMOR_COLLECTION = "Armor"


# --- scene -----------------------------------------------------------------

def ensure_mannequin():
    """Imports the mannequin once; returns its armature."""
    arm = next((o for o in bpy.data.objects if o.type == "ARMATURE"), None)
    if arm is None:
        bpy.ops.import_scene.gltf(filepath=MANNEQUIN)
        arm = next(o for o in bpy.data.objects if o.type == "ARMATURE")
    for o in bpy.data.objects:
        if o.type == "MESH" and o.parent is None and o.name.startswith("Icosphere"):
            o.hide_set(True)
            o.hide_render = True
    return arm


def collection(name):
    root = bpy.data.collections.get(ARMOR_COLLECTION)
    if root is None:
        root = bpy.data.collections.new(ARMOR_COLLECTION)
        bpy.context.scene.collection.children.link(root)
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        root.children.link(col)
    return col


def clear_collection(col):
    for o in list(col.objects):
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)


# --- materials -------------------------------------------------------------

# name: (albedo, metallic, roughness): the flat fallback and the viewport
# colour. The look comes from armor_shaders (procedural, baked for the game).
MATERIALS = {
    "Steel": ((0.42, 0.41, 0.40), 0.9, 0.42),
    "DarkSteel": ((0.30, 0.30, 0.31), 0.85, 0.5),
    "Gilt": ((0.66, 0.48, 0.22), 0.9, 0.42),
    "Etched": ((0.42, 0.38, 0.30), 0.9, 0.42),
    "Mail": ((0.22, 0.22, 0.23), 0.75, 0.62),
    "Gambeson": ((0.13, 0.10, 0.08), 0.0, 0.9),
    "Leather": ((0.085, 0.045, 0.022), 0.0, 0.7),
    "Cloth": ((0.15, 0.028, 0.022), 0.0, 0.9),
    "Tabard": ((0.075, 0.07, 0.032), 0.0, 0.9),
    "Plume": ((0.30, 0.27, 0.20), 0.0, 0.85),
    "Void": ((0.02, 0.02, 0.02), 0.0, 1.0),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    col, metal, rough = MATERIALS[name]
    m.use_nodes = True
    if not (AGED and armor_shaders.build(m, name)):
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


# --- profiles --------------------------------------------------------------

def _catmull(p0, p1, p2, p3, t):
    t2, t3 = t * t, t * t * t
    return 0.5 * ((2 * p1) + (-p0 + p2) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t2
                  + (-p0 + 3 * p1 - 3 * p2 + p3) * t3)


class Profile:
    """A shell's cross-section along its axis.

    stations: rows of (h, a, f, b, y0, nf, nb), sorted by h:
      h   height (world z for a vertical shell),
      a   half width (x),
      f   depth to the front (-y) from y0, b depth to the back,
      y0  the section's centre in y,
      nf / nb  superellipse exponents of the front / back halves
               (2 = ellipse, < 2 pointed, > 2 boxy).
    Values between stations follow a Catmull-Rom spline.
    """

    def __init__(self, stations, x0=0.0, origin=None, axis=(0, 0, 1), side=(1, 0, 0),
                 front=(0, -1, 0)):
        """The default frame is vertical (h = world z, x0 shifts it sideways).
        For a limb, give origin (h = 0), axis (h grows along it), side (the
        direction of a) and front (the direction of f)."""
        self.st = sorted(stations, key=lambda r: r[0])
        self.x0 = x0
        self.origin = Vector(origin) if origin is not None else Vector((x0, 0, 0))
        self.axis, self.side, self.front = Vector(axis), Vector(side), Vector(front)

    def at(self, h):
        st = self.st
        if h <= st[0][0]:
            return st[0][1:]
        if h >= st[-1][0]:
            return st[-1][1:]
        i = max(k for k in range(len(st) - 1) if st[k][0] <= h)
        h0, h1 = st[i][0], st[i + 1][0]
        t = (h - h0) / (h1 - h0)
        r0 = st[max(i - 1, 0)]
        r3 = st[min(i + 2, len(st) - 1)]
        return tuple(_catmull(r0[k], st[i][k], st[i + 1][k], r3[k], t) for k in range(1, 7))

    def point(self, h, phi, offset=0.0):
        """Surface point at height h, angle phi (0 = front, -y; +pi/2 = +x)."""
        a, f, b, y0, nf, nb = self.at(h)
        s, c = math.sin(phi), math.cos(phi)
        front = c >= 0.0
        n = nf if front else nb
        d = f if front else b
        x = (a + offset) * math.copysign(abs(s) ** (2.0 / n), s)
        y = y0 - (d + offset) * math.copysign(abs(c) ** (2.0 / n), c)
        return self.origin + self.axis * h + self.side * x - self.front * y

    def heights(self, h0, h1, count):
        return [h0 + (h1 - h0) * i / (count - 1) for i in range(count)]


def loft(name, rings, col, material, cap_top=None, cap_bottom=None, closed=True,
         smooth=True):
    """Quads between consecutive rings of equal length. cap_* is an apex
    Vector (a fan) or None (open)."""
    bm = bmesh.new()
    vrings = [[bm.verts.new(p) for p in r] for r in rings]
    n = len(rings[0])
    span = n if closed else n - 1
    for r0, r1 in zip(vrings, vrings[1:]):
        for i in range(span):
            j = (i + 1) % n
            bm.faces.new((r0[i], r0[j], r1[j], r1[i]))
    for apex, ring, flip in ((cap_top, vrings[-1], False), (cap_bottom, vrings[0], True)):
        if apex is None:
            continue
        av = bm.verts.new(apex)
        for i in range(span):
            j = (i + 1) % n
            f = (ring[i], ring[j], av) if not flip else (ring[j], ring[i], av)
            bm.faces.new(f)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(material)
    if smooth:
        shade(ob)
    return ob


def shade(ob, angle=50.0):
    me = ob.data
    for p in me.polygons:
        p.use_smooth = True
    try:
        me.set_sharp_from_angle(angle=math.radians(angle))
    except (AttributeError, TypeError):
        pass


def ring(profile, h, seg, offset=0.0, phi0=0.0, phi1=None):
    """seg points around (closed) or from phi0 to phi1 inclusive (open)."""
    if phi1 is None:
        return [profile.point(h, 2 * math.pi * i / seg, offset) for i in range(seg)]
    return [profile.point(h, phi0 + (phi1 - phi0) * i / (seg - 1), offset) for i in range(seg)]


def sheet(name, profile, lo, hi, col, material, offset=0.0, seg=48, rows=8, phi0=0.0,
          phi1=None, thickness=0.003, inner=None):
    """A plate on a profile whose lower / upper edge heights may vary with
    phi (lo / hi: a number or a function of phi). inner: the material of its
    inner face (else the outer one)."""
    closed = phi1 is None
    if closed:
        phis = [2 * math.pi * i / seg for i in range(seg)]
    else:
        phis = [phi0 + (phi1 - phi0) * i / (seg - 1) for i in range(seg)]
    f_lo = lo if callable(lo) else (lambda _p, v=lo: v)
    f_hi = hi if callable(hi) else (lambda _p, v=hi: v)
    rings = []
    for r in range(rows):
        t = r / (rows - 1)
        rings.append([profile.point(f_lo(p) + (f_hi(p) - f_lo(p)) * t, p, offset) for p in phis])
    ob = loft(name, rings, col, material, closed=closed)
    face_out(ob, profile)
    if inner is not None:
        ob.data.materials.append(inner)
    sol = solidify(ob, thickness)
    if inner is not None:
        sol.material_offset = 1
        sol.material_offset_rim = 0
    apply_all(ob)
    return ob


def face_out(ob, profile):
    """Flips the mesh if its normals point at the profile's axis."""
    me = ob.data
    score = 0.0
    for p in me.polygons:
        c = p.center
        h = (c - profile.origin).dot(profile.axis)
        out = c - (profile.origin + profile.axis * h)
        score += p.normal.dot(out) * p.area
    if score < 0.0:
        me.flip_normals()


def edge(name, profile, h, col, material, radius=0.0035, offset=0.001, seg=48, phi0=0.0,
         phi1=None, keep=None):
    """A rolled rim along a height (a number or a function of phi). keep:
    a predicate on points; the rim is cut into runs where it holds."""
    closed = phi1 is None
    if closed:
        phis = [2 * math.pi * i / seg for i in range(seg)]
    else:
        phis = [phi0 + (phi1 - phi0) * i / (seg - 1) for i in range(seg)]
    fh = h if callable(h) else (lambda _p, v=h: v)
    pts = [profile.point(fh(p), p, offset) for p in phis]
    if keep is None:
        return [tube(name, pts, radius, col, material, closed=closed, sides=6)]
    runs, cur = [], []
    for p in pts + (pts[:1] if closed else []):
        if keep(p):
            cur.append(p)
        elif cur:
            runs.append(cur)
            cur = []
    if cur:
        if closed and runs and keep(pts[0]):
            runs[0] = cur + runs[0][1:]
        else:
            runs.append(cur)
    return [tube(name, r, radius, col, material, sides=6) for r in runs if len(r) > 1]


def mirror_x(ob, name):
    """A copy mirrored across x = 0 (the other side's piece)."""
    me = ob.data.copy()
    me.name = name
    for v in me.vertices:
        v.co.x = -v.co.x
    me.flip_normals()
    cp = bpy.data.objects.new(name, me)
    for c in ob.users_collection:
        c.objects.link(cp)
    return cp


def band(name, profile, h0, h1, col, material, offset, seg=64, rows=3, phi0=0.0,
         phi1=None, thickness=0.002):
    """A strip lying on a profile between two heights (closed or an arc)."""
    rings = [ring(profile, h, seg, offset, phi0, phi1) for h in profile.heights(h0, h1, rows)]
    ob = loft(name, rings, col, material, closed=phi1 is None)
    solidify(ob, thickness, offset=1.0)
    return ob


# --- modifiers -------------------------------------------------------------

def solidify(ob, thickness, offset=-1.0, rim=True):
    m = ob.modifiers.new("Solidify", "SOLIDIFY")
    m.thickness = thickness
    m.offset = offset
    m.use_rim = rim
    m.use_even_offset = True
    return m


def bevel(ob, width, segments=2, angle=40.0):
    m = ob.modifiers.new("Bevel", "BEVEL")
    m.width = width
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    m.harden_normals = False
    return m


def apply_all(ob):
    with bpy.context.temp_override(object=ob, active_object=ob, selected_objects=[ob]):
        for m in list(ob.modifiers):
            bpy.ops.object.modifier_apply(modifier=m.name)


def cut(ob, cutters):
    """Boolean-subtracts the cutters (deleted afterwards)."""
    for c in cutters:
        m = ob.modifiers.new("Cut_" + c.name, "BOOLEAN")
        m.operation = "DIFFERENCE"
        m.solver = "EXACT"
        m.object = c
        c.hide_set(True)
        c.hide_render = True
    apply_all(ob)
    for c in cutters:
        me = c.data
        bpy.data.objects.remove(c, do_unlink=True)
        bpy.data.meshes.remove(me)


def box(name, center, size, col):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=center)
    ob = bpy.context.active_object
    ob.name = name
    ob.scale = size
    _move_to(ob, col)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    return ob


def cylinder(name, center, radius, depth, col, rotation=(0, 0, 0), verts=12, material=None):
    bpy.ops.mesh.primitive_cylinder_add(vertices=verts, radius=radius, depth=depth,
                                        location=center, rotation=rotation)
    ob = bpy.context.active_object
    ob.name = name
    _move_to(ob, col)
    if material is not None:
        ob.data.materials.append(material)
    return ob


def tube(name, pts, radius, col, material, closed=False, sides=4, smooth=True, radii=None):
    """A rod along a polyline (ridges, rolled rims). radii: a scale per point
    (a taper)."""
    cu = bpy.data.curves.new(name, "CURVE")
    cu.dimensions = "3D"
    sp = cu.splines.new("POLY")
    sp.points.add(len(pts) - 1)
    for i, (p, v) in enumerate(zip(sp.points, pts)):
        p.co = (v.x, v.y, v.z, 1.0)
        if radii is not None:
            p.radius = radii[i]
    sp.use_cyclic_u = closed
    cu.bevel_depth = radius
    cu.bevel_resolution = max(0, sides // 2 - 2)
    cu.use_fill_caps = True
    tmp = bpy.data.objects.new(name + "_curve", cu)
    col.objects.link(tmp)
    dg = bpy.context.evaluated_depsgraph_get()
    me = bpy.data.meshes.new_from_object(tmp.evaluated_get(dg))
    bpy.data.objects.remove(tmp, do_unlink=True)
    bpy.data.curves.remove(cu)
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.clear()
    me.materials.append(material)
    if smooth:
        shade(ob)
    return ob


def fin(name, base, normals, heights, thickness, col, material):
    """A raised ridge (a comb, a keel): a strip standing out of a surface
    from each base point along its normal by its height, then thickened and
    rounded."""
    rings = [[b, b + n * h] for b, n, h in zip(base, normals, heights)]
    ob = loft(name, rings, col, material, closed=False)
    solidify(ob, thickness, offset=0.0)
    bevel(ob, thickness * 0.45, segments=2, angle=50.0)
    apply_all(ob)
    return ob


def rivets(name, spots, radius, col, material, sides=6):
    """Low domes: spots are (point, outward normal) pairs."""
    bm = bmesh.new()
    for p, n in spots:
        n = n.normalized()
        u = n.orthogonal().normalized()
        v = n.cross(u)
        ring = [bm.verts.new(p - n * 0.0005 + (u * math.cos(a) + v * math.sin(a)) * radius)
                for a in (2 * math.pi * i / sides for i in range(sides))]
        mid = [bm.verts.new(p + n * radius * 0.45 + (u * math.cos(a) + v * math.sin(a)) * radius * 0.6)
               for a in (2 * math.pi * i / sides for i in range(sides))]
        apex = bm.verts.new(p + n * radius * 0.65)
        for i in range(sides):
            j = (i + 1) % sides
            bm.faces.new((ring[i], ring[j], mid[j], mid[i]))
            bm.faces.new((mid[i], mid[j], apex))
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    col.objects.link(ob)
    me.materials.append(material)
    shade(ob, 80.0)
    return ob


def _move_to(ob, col):
    for c in list(ob.users_collection):
        c.objects.unlink(ob)
    col.objects.link(ob)


def join(name, obs):
    """Joins meshes into one object (materials kept per face)."""
    for o in obs:
        apply_all(o)
    base = obs[0]
    with bpy.context.temp_override(active_object=base, selected_editable_objects=obs,
                                   selected_objects=obs, object=base):
        bpy.ops.object.join()
    base.name = name
    base.data.name = name
    return base


def tris(ob):
    return sum(len(p.vertices) - 2 for p in ob.data.polygons)


# --- rigging ---------------------------------------------------------------

# Piece -> the bone it rides (the left side; *_r pieces ride the *_r bone).
BONES = {
    "Helm": "Head", "Gorget": "neck_01",
    "Breastplate": "spine_03", "Brooch": "spine_03", "Plackart": "spine_02", "Faulds": "pelvis", "Tasset_l": "thigh_l",
    "Pauldron_l": "clavicle_l", "Rerebrace_l": "upperarm_l", "Couter_l": "lowerarm_l",
    "Vambrace_l": "lowerarm_l", "Gauntlet_l": "hand_l",
    "Cuisse_l": "thigh_l", "Poleyn_l": "calf_l", "Greave_l": "calf_l", "Sabaton_l": "foot_l",
    "Toe_l": "ball_l",
}


def bone_of(name):
    if name in BONES:
        return BONES[name]
    if name.endswith("_r") and name[:-2] + "_l" in BONES:
        return BONES[name[:-2] + "_l"][:-2] + "_r"
    return None


def rig(arm):
    """Parents every armor piece to its bone, keeping it where it is in the
    rest pose."""
    prev = arm.data.pose_position
    arm.data.pose_position = "REST"
    bpy.context.view_layer.update()
    done = []
    root = bpy.data.collections.get(ARMOR_COLLECTION)
    for col in (root.children if root else []):
        for ob in col.objects:
            bone = bone_of(ob.name)
            if bone is None:
                continue
            mw = ob.matrix_world.copy()
            ob.parent = arm
            ob.parent_type = "BONE"
            ob.parent_bone = bone
            ob.matrix_parent_inverse.identity()
            bpy.context.view_layer.update()
            ob.matrix_world = mw
            done.append((ob.name, bone))
    arm.data.pose_position = prev
    bpy.context.view_layer.update()
    return done


# Pieces that bend over a joint: skinned to two bones, blended along a world
# axis (the left side; *_r mirrors x). name: (axis, bone_a, bone_b, t0, t1):
# bone_a below t0, bone_b above t1, smoothstep between.
SKINNED = {
    "Pauldron_l": (0, "clavicle_l", "upperarm_l", 0.165, 0.275),
}


def _smooth(t):
    t = min(1.0, max(0.0, t))
    return t * t * (3.0 - 2.0 * t)


def skin(arm):
    """Skins the SKINNED pieces (replacing their bone parent)."""
    done = []
    for ob in bpy.data.objects:
        key = ob.name if ob.name in SKINNED else (ob.name[:-2] + "_l" if ob.name.endswith("_r") else None)
        if key not in SKINNED or ob.type != "MESH":
            continue
        axis, a, b, t0, t1 = SKINNED[key]
        sign = 1.0
        if ob.name.endswith("_r") and key != ob.name:
            a, b, sign = a[:-2] + "_r", b[:-2] + "_r", -1.0
        arm.data.pose_position = "REST"
        bpy.context.view_layer.update()
        mw = ob.matrix_world.copy()
        ob.parent = arm
        ob.parent_type = "OBJECT"
        ob.matrix_parent_inverse.identity()
        bpy.context.view_layer.update()
        ob.matrix_world = mw
        ob.vertex_groups.clear()
        ga, gb = ob.vertex_groups.new(name=a), ob.vertex_groups.new(name=b)
        for v in ob.data.vertices:
            co = mw @ v.co
            w = _smooth((sign * co[axis] - t0) / (t1 - t0))
            if w < 1.0:
                ga.add([v.index], 1.0 - w, "REPLACE")
            if w > 0.0:
                gb.add([v.index], w, "REPLACE")
        mod = ob.modifiers.get("Armature") or ob.modifiers.new("Armature", "ARMATURE")
        mod.object = arm
        mod.use_vertex_groups = True
        done.append((ob.name, a, b))
    arm.data.pose_position = "POSE"
    bpy.context.view_layer.update()
    return done


def skin_weights(ob, arm, fn):
    """Skins ob to the armature with weights fn(world co) -> {bone: w}."""
    mw = ob.matrix_world.copy()
    ob.parent = arm
    ob.parent_type = "OBJECT"
    ob.matrix_parent_inverse = arm.matrix_world.inverted()
    ob.matrix_world = mw
    ob.vertex_groups.clear()
    groups = {}
    for v in ob.data.vertices:
        ws = fn(mw @ v.co)
        total = sum(ws.values()) or 1.0
        for bone, w in ws.items():
            if w <= 0.0:
                continue
            g = groups.get(bone) or ob.vertex_groups.new(name=bone)
            groups[bone] = g
            g.add([v.index], w / total, "REPLACE")
    mod = ob.modifiers.get("Armature") or ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    mod.use_vertex_groups = True


def along(z, stops):
    """Weights blending linearly between bones at heights: stops is a list of
    (z, bone), top first."""
    if z >= stops[0][0]:
        return {stops[0][1]: 1.0}
    for (z0, b0), (z1, b1) in zip(stops, stops[1:]):
        if z >= z1:
            t = (z0 - z) / (z0 - z1)
            return {b0: 1.0 - t, b1: t}
    return {stops[-1][1]: 1.0}


def skirt_weights(top, bottom, amount=0.5):
    """The classic skirt trick: pelvis at the top, then the thigh on that side
    taking `amount` of it (both thighs in the middle)."""
    def fn(co):
        d = _smooth((top - co.z) / (top - bottom))
        side = max(-1.0, min(1.0, co.x / 0.08))
        tl = amount * d * (0.5 + 0.5 * side)
        tr = amount * d * (0.5 - 0.5 * side)
        return {"pelvis": 1.0 - tl - tr, "thigh_l": tl, "thigh_r": tr}
    return fn


def tatter(amp, seed=0.0, base=0.0):
    """A torn hem: a deterministic jagged offset as a function of phi."""
    def fn(phi):
        p = phi + seed
        j = (math.sin(p * 23.0) + 0.6 * math.sin(p * 57.0 + 1.3) + 0.8 * math.sin(p * 11.0 + 2.0)
             + 0.5 * math.sin(p * 97.0 + 0.4))
        return base + amp * (0.5 + j / 5.8)
    return fn


def ripple(ob, profile, amp, folds, seed=0.0):
    """Vertical folds for cloth: pushes each vertex along the profile's radial
    direction by amp(h) * a sum of sines around phi."""
    o, ax, side, front = profile.origin, profile.axis, profile.side, profile.front
    for v in ob.data.vertices:
        h = (v.co - o).dot(ax)
        c = o + ax * h
        r = v.co - c
        x, y = r.dot(side), -r.dot(front)
        phi = math.atan2(x, -y)
        k = (math.sin(phi * folds + seed) + 0.45 * math.sin(phi * folds * 2.3 + seed * 1.7)) / 1.45
        n = r.normalized() if r.length > 1e-6 else r
        v.co += n * (amp(h) * k)
