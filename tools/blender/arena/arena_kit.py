# Geometry kit for the colosseum (Blender 5.x).
#
# Parts are modelled as if seen from the middle of the arena: x to the right,
# y away from the viewer (outward), z up; the front faces -y. A placement then
# takes them to the world: Ring bends them along an offset of the arena's
# ellipse, Rigid sets them down flat at an angle. UVs are in metres (planar,
# by the face's main axis), so every tiling texture keeps its scale.
#
# Vertex colour "Color": R = occlusion (baked by `bake_ao`), G = a random tone
# per stone, B = 1 on cloth that may move (its weight).

import bisect
import math
import os
import random

import bmesh
import bpy
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
TEX = os.path.join(ROOT, "assets", "arena", "textures")
A, B = 18.0, 13.0  # the sand's half axes (m), x = east-west
SECTORS = 8


# --- placements ----------------------------------------------------------------

def ellipse(t):
    """Point and outward normal of the sand's edge at the angle t."""
    c, s = math.cos(t), math.sin(t)
    n = Vector((c / A, s / B, 0.0)).normalized()
    return Vector((A * c, B * s, 0.0)), n


class Ring:
    """Bends x along the ellipse offset outward by `d` (arc length, counter
    clockwise from east seen from above); y stays the distance to the sand."""
    STEPS = 4096

    def __init__(self, d):
        self.d = d
        self.t = [2 * math.pi * i / self.STEPS for i in range(self.STEPS + 1)]
        self.s = [0.0]
        last = None
        for t in self.t:
            p, n = ellipse(t)
            p = p + n * d
            if last is not None:
                self.s.append(self.s[-1] + (p - last).length)
            last = p
        self.length = self.s[-1]
        self.origin = 0.0  # arc length under x = 0

    def angle(self, s):
        s = s % self.length
        i = min(bisect.bisect_right(self.s, s) - 1, self.STEPS - 1)
        f = (s - self.s[i]) / (self.s[i + 1] - self.s[i])
        return self.t[i] + f * (self.t[i + 1] - self.t[i])

    def at(self, s):
        r = Ring.__new__(Ring)
        r.__dict__.update(self.__dict__)
        r.origin = s
        return r

    def __call__(self, v):
        p, n = ellipse(self.angle(self.origin - v[0]))
        return Vector((p.x + n.x * v[1], p.y + n.y * v[1], v[2]))

    def u(self, x):
        return x - self.origin


class Rigid:
    """Flat, at the ellipse's point of angle t (its tangent is x)."""

    def __init__(self, t):
        self.p, self.n = ellipse(t)
        self.r = Vector((self.n.y, -self.n.x, 0.0))

    def __call__(self, v):
        return self.p + self.r * v[0] + self.n * v[1] + Vector((0, 0, v[2]))

    def u(self, x):
        return x


# --- builder ---------------------------------------------------------------------

class Build:
    def __init__(self, name, seed=1):
        self.name = name
        self.faces = []  # (world points, uvs, material, tone, sway)
        self.place = lambda v: Vector(v)
        self.u0 = lambda x: x
        self.m = Matrix.Identity(4)
        self.tone = 0.5
        self.rng = random.Random(seed)
        self.slots = []  # (kind, world matrix)

    def on(self, placement):
        self.place = placement
        self.u0 = placement.u
        return self

    def rnd(self, a=0.0, b=1.0):
        return self.rng.uniform(a, b)

    def shade(self):
        self.tone = self.rng.random()

    def slot(self, kind, x, y, z, yaw=0.0, scale=1.0):
        """Marks where the scene puts a prop (its front faces the arena)."""
        o = self.place(self.m @ Vector((x, y, z)))
        ex = (self.place(self.m @ Vector((x + 0.01, y, z))) - o).normalized()
        ez = Vector((0, 0, 1))
        ey = ez.cross(ex)
        m = Matrix((ex, ey, ez)).transposed().to_4x4() @ Matrix.Rotation(yaw, 4, "Z") @ Matrix.Scale(scale, 4)
        m.translation = o
        self.slots.append((kind, m))

    def poly(self, pts, mat, uv=None, sway=None):
        """A face, counter clockwise from outside, in part space."""
        pts = [self.m @ Vector(p) for p in pts]
        if uv is None:
            n = Vector((0, 0, 0))
            for i in range(len(pts)):  # Newell
                a, b = pts[i], pts[(i + 1) % len(pts)]
                n += Vector(((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y)))
            ax = max(range(3), key=lambda i: abs(n[i]) * (1.02 if i == 1 else 1.0))
            if ax == 1:
                uv = [(self.u0(p.x), p.z) for p in pts]
            elif ax == 0:
                uv = [(p.y + self.tone * 7.0, p.z) for p in pts]
            else:
                uv = [(self.u0(p.x), p.y + self.tone * 3.0) for p in pts]
        self.faces.append(([self.place(p) for p in pts], uv, mat, self.tone, sway))

    # - solids -

    def prism(self, prof, x0, x1, mat, div=0.9, caps=True, closed=True):
        """Extrudes a (y, z) outline, counter clockwise (y right, z up), along x."""
        n = max(1, math.ceil((x1 - x0) / div))
        xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
        k = len(prof)
        for i in range(k if closed else k - 1):
            p, q = prof[i], prof[(i + 1) % k]
            for a, b in zip(xs[:-1], xs[1:]):
                self.poly([(a, *p), (a, *q), (b, *q), (b, *p)], mat)
        if caps and closed:
            self.poly([(x1, *p) for p in prof], mat)
            self.poly([(x0, *p) for p in reversed(prof)], mat)

    def moulding(self, line, x0, x1, mat, back, div=0.9, caps=True):
        """A horizontal moulding from its front line [(y, z) bottom to top],
        closed at the depth `back`."""
        prof = [(back, line[0][1])] if line[0][0] < back else []
        prof += [] if not prof else []
        prof = list(reversed(line)) + [(back, line[0][1]), (back, line[-1][1])]
        self.prism(prof, x0, x1, mat, div, caps)

    def box(self, x0, x1, y0, y1, z0, z1, mat, bevel=0.0, div=0.9, skip=""):
        """skip: faces left out, of "x X y Y z Z" (capital = the far side)."""
        if bevel <= 0.0:
            n = max(1, math.ceil((x1 - x0) / div))
            xs = [x0 + (x1 - x0) * i / n for i in range(n + 1)]
            for a, b in zip(xs[:-1], xs[1:]):
                if "y" not in skip:
                    self.poly([(a, y0, z0), (b, y0, z0), (b, y0, z1), (a, y0, z1)], mat)
                if "Y" not in skip:
                    self.poly([(b, y1, z0), (a, y1, z0), (a, y1, z1), (b, y1, z1)], mat)
                if "Z" not in skip:
                    self.poly([(a, y0, z1), (b, y0, z1), (b, y1, z1), (a, y1, z1)], mat)
                if "z" not in skip:
                    self.poly([(a, y1, z0), (b, y1, z0), (b, y0, z0), (a, y0, z0)], mat)
            if "x" not in skip:
                self.poly([(x0, y1, z0), (x0, y0, z0), (x0, y0, z1), (x0, y1, z1)], mat)
            if "X" not in skip:
                self.poly([(x1, y0, z0), (x1, y1, z0), (x1, y1, z1), (x1, y0, z1)], mat)
            return
        e = bevel
        ins = [(y0 + e, z0 + e), (y1 - e, z0 + e), (y1 - e, z1 - e), (y0 + e, z1 - e)]
        out = [(y0 + e, z0), (y1 - e, z0), (y1, z0 + e), (y1, z1 - e),
               (y1 - e, z1), (y0 + e, z1), (y0, z1 - e), (y0, z0 + e)]
        self.prism(out, x0 + e, x1 - e, mat, div, caps=False)
        for x, xi, flip in ((x0, x0 + e, True), (x1, x1 - e, False)):
            def f(pts):
                self.poly(list(reversed(pts)) if flip else pts, mat)
            f([(x, *p) for p in ins])
            for i in range(4):
                a, b = out[2 * i], out[2 * i + 1]
                p, q = ins[i], ins[(i + 1) % 4]
                f([(xi, *a), (xi, *b), (x, *q), (x, *p)])
                c = out[(2 * i + 2) % 8]
                f([(xi, *b), (xi, *c), (x, *q)])

    def lathe(self, cx, cy, prof, seg, mat, a0=0.0, a1=2 * math.pi, flute=0.0, cap=True):
        """Turns [(r, z) bottom to top] round the vertical through (cx, cy).
        flute: every other segment edge pulled in by this share."""
        full = abs(a1 - a0 - 2 * math.pi) < 1e-6
        rm = max(r for r, _z in prof)
        ang = [a0 + (a1 - a0) * i / seg for i in range(seg + 1)]

        def pt(i, r, z):
            k = 1.0 - (flute if i % 2 else 0.0)
            a = ang[0] if full and i == seg else ang[i]
            return (cx + math.cos(a) * r * k, cy + math.sin(a) * r * k, z)
        u = self.tone * 5.0
        for (r0, z0), (r1, z1) in zip(prof[:-1], prof[1:]):
            vs = (z0, z1) if abs(z1 - z0) > abs(r1 - r0) * 0.5 else (z0, z0 + abs(r1 - r0))
            for i in range(seg):
                ps = [pt(i, r0, z0), pt(i + 1, r0, z0), pt(i + 1, r1, z1), pt(i, r1, z1)]
                uv = [(u + ang[i] * rm, vs[0]), (u + ang[i + 1] * rm, vs[0]),
                      (u + ang[i + 1] * rm, vs[1]), (u + ang[i] * rm, vs[1])]
                if r0 < 1e-5:
                    del ps[1], uv[1]
                elif r1 < 1e-5:
                    del ps[3], uv[3]
                self.poly(ps, mat, uv)
        if cap and full and prof[-1][0] > 1e-5:
            self.poly([pt(i, *prof[-1]) for i in range(seg)], mat)

    def bar(self, p, q, r, mat, seg=4, r1=None, caps=False):
        """A rod from p to q (a square one with seg 4)."""
        p, q = Vector(p), Vector(q)
        d = (q - p).normalized()
        a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        b = d.cross(a)
        r1 = r if r1 is None else r1
        ring = []
        for c, rr in ((p, r), (q, r1)):
            ring.append([c + (a * math.cos(t) + b * math.sin(t)) * rr
                         for t in [math.pi / seg + 2 * math.pi * i / seg for i in range(seg)]])
        ln = (q - p).length
        for i in range(seg):
            j = (i + 1) % seg
            u0, u1 = i * r * 1.6, (i + 1) * r * 1.6
            self.poly([ring[0][i], ring[0][j], ring[1][j], ring[1][i]], mat,
                      [(u0, 0), (u1, 0), (u1, ln), (u0, ln)])
        if caps:
            self.poly(list(reversed(ring[0])), mat)
            self.poly(ring[1], mat)

    # - arches -

    def arch_wall(self, x0, x1, z0, z1, cx, hw, zs, y0, y1, mat, soffit=None, seg=14,
                  back=True, z_open=None):
        """A wall with a round-headed opening: centre cx, half width hw, spring
        line zs; the opening starts at z_open (default: the wall's foot)."""
        zo = z0 if z_open is None else z_open
        soffit = soffit or mat
        arc = [(cx + hw * math.cos(math.pi * i / seg), zs + hw * math.sin(math.pi * i / seg))
               for i in range(seg + 1)]  # right to left
        for y, flip in ((y0, False), (y1, True)):
            if flip and not back:
                continue
            quads = []
            for a, b in ((x0, cx - hw), (cx + hw, x1)):
                if b - a < 1e-4:
                    continue
                n = max(1, math.ceil((b - a) / 0.9))
                for i in range(n):
                    p, q = a + (b - a) * i / n, a + (b - a) * (i + 1) / n
                    quads += [[(p, z0), (q, z0), (q, zs), (p, zs)], [(p, zs), (q, zs), (q, z1), (p, z1)]]
            for p, q in zip(arc[:-1], arc[1:]):
                quads.append([q, p, (p[0], z1), (q[0], z1)])
            if zo > z0:
                for i in range(2):
                    p, q = cx - hw + i * hw, cx - hw + (i + 1) * hw
                    quads.append([(p, z0), (q, z0), (q, zo), (p, zo)])
            for qd in quads:
                pts = [(x, y, z) for x, z in qd]
                self.poly(list(reversed(pts)) if flip else pts, mat)
        l, r = cx - hw, cx + hw
        self.poly([(l, y0, zo), (l, y1, zo), (l, y1, zs), (l, y0, zs)], soffit)
        self.poly([(r, y1, zo), (r, y0, zo), (r, y0, zs), (r, y1, zs)], soffit)
        if zo > z0:
            self.poly([(l, y0, zo), (r, y0, zo), (r, y1, zo), (l, y1, zo)], soffit)
        step = math.pi * hw / seg
        for i, (p, q) in enumerate(zip(arc[:-1], arc[1:])):
            self.poly([(p[0], y0, p[1]), (q[0], y0, q[1]), (q[0], y1, q[1]), (p[0], y1, p[1])], soffit,
                      [(y0, i * step), (y0, (i + 1) * step), (y1, (i + 1) * step), (y1, i * step)])

    def arc_moulding(self, cx, zs, r, prof, mat, seg=16, a0=0.0, a1=math.pi):
        """Sweeps an open line [(dr, y)], inner edge to outer, round an arch."""
        ang = [a0 + (a1 - a0) * i / seg for i in range(seg + 1)]

        def pt(a, p):
            return (cx + (r + p[0]) * math.cos(a), p[1], zs + (r + p[0]) * math.sin(a))
        for p, q in zip(prof[:-1], prof[1:]):
            w = math.hypot(q[0] - p[0], q[1] - p[1])
            for a, b in zip(ang[:-1], ang[1:]):
                self.poly([pt(a, p), pt(a, q), pt(b, q), pt(b, p)], mat,
                          [(a * r, p[0]), (a * r, p[0] + w), (b * r, p[0] + w), (b * r, p[0])])

    def voussoirs(self, cx, zs, r0, r1, y0, y1, mat, n=11, key=0.12, gap=0.012):
        """Separate wedge stones round an arch, the keystone taller."""
        for i in range(n):
            self.shade()
            a, b = math.pi * i / n + gap / r1, math.pi * (i + 1) / n - gap / r1
            mid = i == n // 2
            ro = r1 + (key if mid else self.rnd(-0.01, 0.01))
            yy = y0 - (0.07 if mid else self.rnd(0.0, 0.012))
            e = 0.018
            ring = [(r0, a), (r0, b), (ro, b), (ro, a)]
            ins = [(r0 + e, a + e / r0), (r0 + e, b - e / r0), (ro - e, b - e / ro), (ro - e, a + e / ro)]

            def pt(p, y):
                return (cx + p[0] * math.cos(p[1]), y, zs + p[0] * math.sin(p[1]))
            self.poly([pt(p, yy) for p in reversed(ins)], mat)
            for k in range(4):
                p, q, pi, qi = ring[k], ring[(k + 1) % 4], ins[k], ins[(k + 1) % 4]
                self.poly([pt(p, yy + e), pt(pi, yy), pt(qi, yy), pt(q, yy + e)], mat)
                self.poly([pt(p, y1), pt(p, yy + e), pt(q, yy + e), pt(q, y1)], mat)

    # - orders -

    def column(self, x, y, z0, z1, r, mat, rich=True, seg=20, pedestal=0.0, half=False):
        """Base, fluted shaft with entasis, capital. rich = leaves (Corinthian)."""
        a0, a1 = (math.pi, 2 * math.pi) if half else (0.0, 2 * math.pi)
        if pedestal > 0.0:
            w = r * 1.75
            self.box(x - w, x + w, y - w, y + w, z0, z0 + pedestal * 0.16, mat, 0.02)
            self.box(x - w * 0.86, x + w * 0.86, y - w * 0.86, y + w * 0.86, z0 + pedestal * 0.16,
                     z0 + pedestal * 0.86, mat, 0.01)
            self.box(x - w, x + w, y - w, y + w, z0 + pedestal * 0.86, z0 + pedestal, mat, 0.02)
            z0 += pedestal
        w = r * 1.42
        self.box(x - w, x + w, y - w, y + w, z0, z0 + r * 0.35, mat, 0.01)
        b = z0 + r * 0.35
        tor = [(1.38, 0.0), (1.42, 0.10), (1.38, 0.22), (1.22, 0.26), (1.16, 0.36), (1.24, 0.44),
               (1.26, 0.52), (1.20, 0.60), (1.04, 0.64), (1.0, 0.74)]
        self.lathe(x, y, [(r * p, b + r * q) for p, q in tor], seg, mat, a0, a1)
        cap = r * (2.3 if rich else 1.0)
        s0, s1 = b + r * 0.74, z1 - cap
        shaft = []
        for i in range(7):
            t = i / 6
            shaft.append((r * (1.0 - 0.15 * t ** 1.8), s0 + (s1 - s0) * t))
        self.lathe(x, y, shaft, seg * (2 if rich else 1), mat, a0, a1, flute=0.07 if rich else 0.0)
        rt = r * 0.85
        if not rich:
            p = [(rt, s1), (rt * 1.12, s1 + 0.04 * r), (rt * 1.12, s1 + 0.14 * r), (rt, s1 + 0.18 * r),
                 (rt, s1 + 0.42 * r), (rt * 1.35, s1 + 0.70 * r)]
            self.lathe(x, y, p, seg, mat, a0, a1)
            w = rt * 1.45
            self.box(x - w, x + w, y - w, y + w, s1 + 0.70 * r, z1, mat, 0.008)
            return
        p = [(rt, s1), (rt * 1.14, s1 + 0.06 * r), (rt * 1.0, s1 + 0.14 * r), (rt * 0.98, s1 + 1.0 * r),
             (rt * 1.15, s1 + 1.6 * r), (rt * 1.45, s1 + 1.95 * r)]
        self.lathe(x, y, p, seg, mat, a0, a1)
        for row, (zb, h, n, off, lw) in enumerate(((0.12, 0.85, 8, 0.0, 0.40), (0.12, 1.45, 8, 0.5, 0.40))):
            for i in range(n):
                a = 2 * math.pi * (i + off) / n
                if half and math.sin(a) > 0.3:
                    continue
                c, s = math.cos(a), math.sin(a)
                line = [(1.04, 0.0, 0.8), (1.10, 0.45, 1.0), (1.22, 0.8, 0.9), (1.48, 0.97, 0.55), (1.58, 0.86, 0.12)]
                pts = []
                for q, hh, ww in line:
                    rr, z, hw = rt * q, s1 + (zb + h * hh) * r, lw * r * ww
                    pts.append(((x + c * rr + s * hw, y + s * rr - c * hw, z),
                                (x + c * rr * 1.05, y + s * rr * 1.05, z),
                                (x + c * rr - s * hw, y + s * rr + c * hw, z)))
                for a_, b_ in zip(pts[:-1], pts[1:]):
                    for k in (0, 1):
                        self.poly([a_[k], a_[k + 1], b_[k + 1], b_[k]], mat)
        for i in range(4):  # the corner volutes
            a = math.pi / 4 + i * math.pi / 2
            if half and math.sin(a) > 0.0:
                continue
            c, s = math.cos(a), math.sin(a)
            q = rt * 1.72
            self.bar((x + c * q - s * 0.1 * r, y + s * q + c * 0.1 * r, s1 + 1.78 * r),
                     (x + c * q + s * 0.1 * r, y + s * q - c * 0.1 * r, s1 + 1.78 * r), 0.2 * r, mat, 8, caps=True)
        w = rt * 1.5
        self.box(x - w, x + w, y - w, y + w, s1 + 1.98 * r, z1, mat, 0.01)

    def dentils(self, x0, x1, y0, y1, z0, z1, mat, w=0.11, gap=0.09):
        n = max(1, round((x1 - x0) / (w + gap)))
        st = (x1 - x0) / n
        for i in range(n):
            c = x0 + (i + 0.5) * st
            self.box(c - w / 2, c + w / 2, y0, y1, z0, z1, mat, skip="YZ")

    def disc(self, x, y, z, prof, mat, seg=20):
        """Turns [(r, depth)] outer edge to centre round an axis toward the viewer
        (a shield on a wall): depth = how far it stands out of the wall."""
        for (r0, d0), (r1, d1) in zip(prof[:-1], prof[1:]):
            for i in range(seg):
                a, b = 2 * math.pi * i / seg, 2 * math.pi * (i + 1) / seg
                p = [(x + r0 * math.cos(a), y - d0, z + r0 * math.sin(a)),
                     (x + r0 * math.cos(b), y - d0, z + r0 * math.sin(b)),
                     (x + r1 * math.cos(b), y - d1, z + r1 * math.sin(b)),
                     (x + r1 * math.cos(a), y - d1, z + r1 * math.sin(a))]
                if r1 < 1e-5:
                    p.pop()
                self.poly(p, mat)

    # - lettering -

    GLYPHS = {
        "A": (0.80, [[(0, 0), (0.40, 1), (0.80, 0)], [(0.16, 0.36), (0.64, 0.36)]]),
        "B": (0.58, [[(0, 0), (0, 1), (0.34, 1), (0.48, 0.90), (0.48, 0.64), (0.34, 0.54), (0, 0.54)],
                     [(0.34, 0.54), (0.56, 0.42), (0.56, 0.12), (0.38, 0), (0, 0)]]),
        "E": (0.50, [[(0.50, 0), (0, 0), (0, 1), (0.48, 1)], [(0, 0.52), (0.40, 0.52)]]),
        "F": (0.48, [[(0, 0), (0, 1), (0.48, 1)], [(0, 0.52), (0.40, 0.52)]]),
        "H": (0.72, [[(0, 0), (0, 1)], [(0.72, 0), (0.72, 1)], [(0, 0.52), (0.72, 0.52)]]),
        "I": (0.0, [[(0, 0), (0, 1)]]),
        "L": (0.48, [[(0, 1), (0, 0), (0.48, 0)]]),
        "M": (0.92, [[(0, 0), (0.12, 1), (0.46, 0.08), (0.80, 1), (0.92, 0)]]),
        "N": (0.76, [[(0, 0), (0, 1), (0.76, 0), (0.76, 1)]]),
        "O": (0.86, [[(0.43 + 0.43 * math.cos(math.pi * i / 8), 0.5 + 0.5 * math.sin(math.pi * i / 8))
                      for i in range(17)]]),
        "P": (0.54, [[(0, 0), (0, 1), (0.36, 1), (0.54, 0.86), (0.54, 0.62), (0.36, 0.48), (0, 0.48)]]),
        "R": (0.62, [[(0, 0), (0, 1), (0.36, 1), (0.54, 0.86), (0.54, 0.64), (0.36, 0.52), (0, 0.52)],
                     [(0.28, 0.52), (0.66, 0)]]),
        "S": (0.50, [[(0.48, 0.84), (0.36, 0.98), (0.14, 0.98), (0.02, 0.84), (0.04, 0.66), (0.44, 0.38),
                      (0.50, 0.18), (0.36, 0.02), (0.12, 0.02), (0.0, 0.16)]]),
        "T": (0.70, [[(0, 1), (0.70, 1)], [(0.35, 1), (0.35, 0)]]),
        "V": (0.78, [[(0, 1), (0.39, 0), (0.78, 1)]]),
    }

    def text(self, word, cx, y, z, h, mat, depth=0.03, stroke=0.12, track=0.30):
        """Raised Roman capitals, centred on cx, their feet at z."""
        adv = [(0.45 if c == " " else self.GLYPHS[c][0] + track) for c in word]
        x = cx - (sum(adv) - track) * h / 2
        t = stroke * h / 2
        for c, w in zip(word, adv):
            for line in (self.GLYPHS[c][1] if c != " " else []):
                for p, q in zip(line[:-1], line[1:]):
                    d = Vector((q[0] - p[0], q[1] - p[1])).normalized() * t
                    n = Vector((-d.y, d.x)) * (0.75 if abs(d.x) > abs(d.y) else 1.0)
                    a = Vector((x + p[0] * h, z + p[1] * h)) - d * 0.8
                    b = Vector((x + q[0] * h, z + q[1] * h)) + d * 0.8
                    c4 = [a - n, b - n, b + n, a + n]
                    self.poly([(v.x, y - depth, v.y) for v in c4], mat)
                    for i in range(4):
                        u, v = c4[i], c4[(i + 1) % 4]
                        self.poly([(u.x, y, u.y), (v.x, y, v.y), (v.x, y - depth, v.y), (u.x, y - depth, u.y)], mat)
            x += w * h


# --- meshes ----------------------------------------------------------------------

def collection(name):
    col = bpy.data.collections.get(name)
    if col is None:
        col = bpy.data.collections.new(name)
        bpy.context.scene.collection.children.link(col)
    return col


def clear(name):
    col = bpy.data.collections.get(name)
    if col is None:
        return
    for o in list(col.objects):
        me = o.data if o.type == "MESH" else None
        bpy.data.objects.remove(o, do_unlink=True)
        if me is not None and me.users == 0:
            bpy.data.meshes.remove(me)


def material(name):
    """A preview material (Godot has its own, matched by name)."""
    m = bpy.data.materials.get("arena_" + name)
    if m is not None:
        return m
    m = bpy.data.materials.new("arena_" + name)
    m.use_nodes = True
    nt = m.node_tree
    bsdf = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    metres = {"ashlar": 4, "plaster": 4, "sand": 4, "stone": 2, "marble": 2, "brick": 2, "wood": 2,
              "iron": 1, "bronze": 1, "cloth": 0.5}
    if name in metres or name == "frieze":
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        s = metres.get(name, 1)
        mp.inputs["Scale"].default_value = (1 / 1.6, 1 / 0.4, 1) if name == "frieze" else (1 / s, 1 / s, 1)
        nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])
        for suffix, sock in (("albedo", "Base Color"), ("normal", "Normal")):
            t = nt.nodes.new("ShaderNodeTexImage")
            t.image = bpy.data.images.load(os.path.join(TEX, "%s_%s.jpg" % (name, suffix)), check_existing=True)
            nt.links.new(mp.outputs["Vector"], t.inputs["Vector"])
            if suffix == "normal":
                t.image.colorspace_settings.name = "Non-Color"
                nm = nt.nodes.new("ShaderNodeNormalMap")
                nt.links.new(t.outputs["Color"], nm.inputs["Color"])
                nt.links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
            else:
                nt.links.new(t.outputs["Color"], bsdf.inputs[sock])
        bsdf.inputs["Roughness"].default_value = 0.5 if name in ("iron", "bronze", "marble") else 0.85
        bsdf.inputs["Metallic"].default_value = 0.9 if name in ("iron", "bronze") else 0.0
    else:
        col = {"purple": (0.09, 0.015, 0.11, 1), "red": (0.25, 0.015, 0.02, 1), "ochre": (0.55, 0.30, 0.08, 1),
               "dark": (0.004, 0.003, 0.003, 1), "coal": (0.02, 0.01, 0.008, 1)}.get(name, (0.5, 0.5, 0.5, 1))
        bsdf.inputs["Base Color"].default_value = col
        bsdf.inputs["Roughness"].default_value = 0.9
    return m


def to_objects(build, col_name, split=True, smooth=38.0):
    """One mesh object per sector of the ring (culling), or a single one."""
    col = collection(col_name)
    groups = {}
    for f in build.faces:
        k = 0
        if split:
            c = sum(f[0], Vector()) / len(f[0])
            k = int((math.atan2(c.y / B, c.x / A) / (2 * math.pi) + 1.0 + 0.5 / SECTORS) * SECTORS) % SECTORS
        groups.setdefault(k, []).append(f)
    out = []
    for k, faces in sorted(groups.items()):
        name = "%s_%d" % (build.name, k) if split else build.name
        verts, index, idx, uvs, tones, sway, mats, mi = [], {}, [], [], [], [], [], []
        for pts, uv, mat, tone, sw in faces:
            row = []
            for p in pts:
                key = (round(p.x, 4), round(p.y, 4), round(p.z, 4))
                if key not in index:
                    index[key] = len(verts)
                    verts.append(key)
                row.append(index[key])
            keep = [i for i in range(len(row)) if row[i] != row[i - 1]]
            if len(keep) < 3 or len({row[i] for i in keep}) < 3:
                continue
            idx.append([row[i] for i in keep])
            uvs += [uv[i] for i in keep]
            tones += [tone] * len(keep)
            sway += [(sw[i] if sw else 0.0) for i in keep]
            if mat not in mats:
                mats.append(mat)
            mi.append(mats.index(mat))
        me = bpy.data.meshes.new(name)
        me.from_pydata(verts, [], idx)
        layer = me.uv_layers.new(name="UVMap")
        layer.data.foreach_set("uv", [c for uv in uvs for c in uv])
        ca = me.color_attributes.new("Color", "BYTE_COLOR", "CORNER")
        ca.data.foreach_set("color", [c for t, s in zip(tones, sway) for c in (1.0, t, s, 1.0)])
        for mat in mats:
            me.materials.append(material(mat))
        me.polygons.foreach_set("material_index", mi)
        me.update()
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        bm.to_mesh(me)
        bm.free()
        before = len(me.polygons)
        if me.validate():
            print("%s: dropped %d bad faces" % (name, before - len(me.polygons)))
        me.shade_smooth()
        me.set_sharp_from_angle(angle=math.radians(smooth))
        o = bpy.data.objects.new(name, me)
        col.objects.link(o)
        out.append(o)
    return out


def bake_ao(objects, blockers, rays=40, reach=7.0, gain=1.15, floor=0.0):
    """Occlusion into the corner colours' R: the cosine-weighted share of
    `rays` that get `reach` metres away (a hit further out counts less)."""
    verts, polys = [], []
    for o in blockers:
        base = len(verts)
        mw = o.matrix_world
        verts += [mw @ v.co for v in o.data.vertices]
        polys += [[base + i for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(verts, polys)
    dirs = []
    for i in range(rays):  # cosine-weighted spiral
        r = math.sqrt((i + 0.5) / rays)
        a = i * 2.399963
        dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(1 - r * r)))
    for o in objects:
        me = o.data
        ca = me.color_attributes["Color"]
        n = len(me.loops)
        cols = [0.0] * (n * 4)
        ca.data.foreach_get("color", cols)
        norms = [c.vector.copy() for c in me.corner_normals]
        cache = {}
        mw = o.matrix_world
        rot = mw.to_3x3()

        def sample(org, nn):
            t = nn.orthogonal().normalized()
            b = nn.cross(t)
            free = 0.0
            for d in dirs:
                hit = tree.ray_cast(org, t * d[0] + b * d[1] + nn * d[2], reach)
                free += 1.0 if hit[0] is None else (hit[3] / reach) ** 1.5 * 0.8
            return max(floor, min(1.0, free / rays * gain))
        for p in me.polygons:
            mid = mw @ p.center
            for i in p.loop_indices:
                v = me.loops[i].vertex_index
                nn = (rot @ norms[i]).normalized()
                at = mw @ me.vertices[v].co
                far = (at - mid).length
                if far > 0.2:
                    # A corner of a big face is often buried in its neighbour:
                    # look from a little way in, or the whole face goes dark.
                    cols[i * 4] = max(sample(at.lerp(mid, min(0.5, k / far)) + nn * 0.03, nn) for k in (0.06, 0.30))
                    continue
                key = (v, round(nn.x, 1), round(nn.y, 1), round(nn.z, 1))
                if key not in cache:
                    cache[key] = sample(at.lerp(mid, 0.2) + nn * 0.02, nn)
                cols[i * 4] = cache[key]
        ca.data.foreach_set("color", cols)
        me.update()


def export(objects, path):
    """Geometry, UVs, colours and material names; no textures."""
    os.makedirs(os.path.dirname(path), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objects:
        o.hide_set(False)
        o.select_set(True)
    bpy.context.view_layer.objects.active = objects[0]
    bpy.ops.export_scene.gltf(
        filepath=path, export_format="GLB", use_selection=True, export_apply=False,
        export_materials="EXPORT", export_image_format="NONE", export_vertex_color="ACTIVE", export_all_vertex_colors=False,
        export_active_vertex_color_when_no_material=True,
        export_normals=True, export_tangents=False, export_animations=False, export_yup=True)
    tris = sum(len(p.vertices) - 2 for o in objects if o.type == "MESH" for p in o.data.polygons)
    print("%s: %d objects, %d tris, %.1f MB" % (os.path.basename(path), len(objects), tris,
                                               os.path.getsize(path) / 1e6))
