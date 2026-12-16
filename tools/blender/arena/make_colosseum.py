# The colosseum of the Trial of Arms (docs/design/10-trial-spec.md §8), built
# in Blender from arena_kit's parts. East (+X) is the Gate of Death, west the
# Gate of Life, north (+Y here, -Z in Godot) the emperor's box.
#
# From the sand outward:
#   podium   0..4 m      painted panels, barred cells, the bronze railing
#   gates                two flat gatehouses, each with a 6 m brick tunnel
#   lower seats          four rows behind the railing
#   gallery  5.8..10.4   an arcade over a dark corridor
#   upper seats          four rows
#   crown    12.2..18    an arcade of loose blocks, open to the sky, broken down
#                        in the south-west (the sun comes through) and north-east
#   velarium             the awning over the south-east
# `SLOT_*` empties mark where Godot puts props (braziers, banners, statues ...).
#
# Live: import make_colosseum; make_colosseum.make(); .finish()
# Headless: Blender -b --python tools/blender/arena/export_arena.py

import importlib
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

if os.path.dirname(os.path.abspath(__file__)) not in sys.path:
    sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import arena_kit as K  # noqa: E402

importlib.reload(K)
from arena_kit import A, B, Build, Rigid, Ring  # noqa: E402

OUT = os.path.join(K.ROOT, "assets", "arena")
COL = "Colosseum"

GATE_W = 3.2       # half width of a gatehouse (m)
ARCH_W, ARCH_Z = 1.75, 2.1  # the gates' arch: half width, spring line
TUNNEL = 6.6       # how far the tunnels reach
PODIUM = 4.0
BAYS = 12          # podium bays from gate to gate
BOX_W = 3.6        # half width of the emperor's box
GALLERY_D, GALLERY_Z, GALLERY_TOP, GALLERY_N = 5.0, 5.8, 10.4, 36
CROWN_D, CROWN_Z, CROWN_N = 9.2, 12.2, 40
ROW_H = 0.45


# --- sand ----------------------------------------------------------------------

def sand(b):
    """The floor: fine toward the wall, where it drifts up against the stone.
    Flat to 2 cm wherever a capsule can stand."""
    rings = [0.0, 0.2, 0.4, 0.55, 0.7, 0.8, 0.87, 0.92, 0.95, 0.97, 0.985, 1.0, 1.02]
    seg = 144

    def pt(k, i):
        t = 2 * math.pi * i / seg
        p, n = K.ellipse(t)
        p = p * k if k <= 1.0 else p + n * 0.35
        gate = min(max(abs(p.y) - GATE_W + 0.2, 0.0) / 0.8, 1.0)  # none at the gates
        d = (1.0 - k) * B
        drift = max(0.0, 1.0 - d / 0.42) ** 2 * (0.10 + 0.07 * math.sin(t * 23) + 0.06 * math.sin(t * 9 + 1))
        return Vector((p.x, p.y, max(0.0, drift) * gate))
    b.place, b.u0, b.tone = (lambda v: Vector(v)), (lambda x: x), 0.0
    for k0, k1 in zip(rings[:-1], rings[1:]):
        for i in range(seg):
            q = [pt(k0, i), pt(k1, i), pt(k1, i + 1), pt(k0, i + 1)]
            if k0 == 0.0:
                q.pop()
            b.poly(q, "sand", [(p.x, p.y) for p in q])
    for t in (0.0, math.pi):  # the tunnels' floor
        b.on(Rigid(t))
        for i in range(8):
            y0, y1 = -0.2 + i * 0.95, -0.2 + (i + 1) * 0.95
            for x0, x1 in ((-2.0, 0.0), (0.0, 2.0)):
                q = [(x0, y0, 0.004), (x1, y0, 0.004), (x1, y1, 0.004), (x0, y1, 0.004)]
                b.poly(q, "sand", [(p.x, p.y) for p in (b.place(Vector(v)) for v in q)])


# --- podium ----------------------------------------------------------------------

PLINTH = [(-0.24, -0.1), (-0.24, 0.40), (-0.20, 0.46), (-0.16, 0.48), (-0.16, 0.56), (-0.10, 0.62), (0.0, 0.64)]
CORNICE = [(-0.10, 3.26), (-0.12, 3.42), (-0.24, 3.44), (-0.26, 3.50), (-0.38, 3.54), (-0.42, 3.62),
           (-0.42, 3.72), (-0.46, 3.76), (-0.47, 3.86), (-0.44, 4.0)]


def podium_bay(b, w, kind, i):
    h = w / 2
    b.shade()
    b.moulding(PLINTH, -h, h, "stone", 0.4, caps=False)
    b.shade()
    b.moulding([(0.0, 2.72), (-0.13, 2.73), (-0.17, 2.77), (-0.17, 2.82), (-0.11, 2.86)], -h, h, "stone", 0.3, caps=False)
    n = 4
    for k in range(n):  # the painted key
        x0, x1 = -h + w * k / n, -h + w * (k + 1) / n
        uv = [(b.u0(x0), 0), (b.u0(x1), 0), (b.u0(x1), 0.4), (b.u0(x0), 0.4)]
        b.poly([(x0, -0.10, 2.86), (x1, -0.10, 2.86), (x1, -0.10, 3.26), (x0, -0.10, 3.26)], "frieze", uv)
    b.shade()
    b.moulding(CORNICE, -h, h, "stone", 0.3, caps=False)
    b.dentils(-h, h, -0.235, -0.10, 3.28, 3.42, "stone")
    # Pilasters, half at either end.
    for s in (-1, 1):
        b.shade()
        x0, x1 = (-h, -h + 0.24) if s < 0 else (h - 0.24, h)
        b.box(x0, x1, -0.14, 0.1, 0.64, 2.72, "stone", skip="YzZ")
        q0, q1 = (-h, -h + 0.29) if s < 0 else (h - 0.29, h)
        b.box(q0, q1, -0.19, 0.1, 2.50, 2.60, "stone", skip="Y")
        b.box(q0, q1, -0.17, 0.1, 2.60, 2.72, "stone", skip="Y")
        b.box(q0, q1, -0.18, 0.1, 0.64, 0.78, "stone", skip="Y")
    l, r = -h + 0.24, h - 0.24
    if kind == "cell":
        b.shade()
        b.arch_wall(l, r, 0.64, 2.72, 0.0, 0.72, 1.62, 0.0, 0.75, "ashlar", "stone", back=False)
        b.voussoirs(0.0, 1.62, 0.72, 0.98, -0.05, 0.1, "stone", 9, 0.05)
        b.poly([(-1.0, 0.75, 0.4), (1.0, 0.75, 0.4), (1.0, 0.75, 2.6), (-1.0, 0.75, 2.6)], "brick")
        b.box(-0.95, 0.95, -0.12, 0.1, 0.64, 0.74, "stone", 0.015)
        for k in range(7):
            x = -0.6 + 0.2 * k
            top = 1.62 + math.sqrt(max(0.0, 0.72 ** 2 - x * x))
            b.bar((x, 0.16, 0.7), (x, 0.16, top), 0.021, "iron", 6)
        for z in (1.05, 1.55, 2.0):
            b.box(-0.73, 0.73, 0.135, 0.185, z - 0.025, z + 0.025, "iron")
        b.slot("cell", 0.0, 0.45, 1.4)
        return
    b.shade()
    n = 4
    for k in range(n):
        x0, x1 = l + (r - l) * k / n, l + (r - l) * (k + 1) / n
        b.box(x0, x1, 0.0, 0.1, 0.64, 1.7, "plaster", skip="xXYzZ")
        b.box(x0, x1, 0.0, 0.1, 1.7, 2.72, "plaster", skip="xXYzZ")
    b.shade()  # a moulded frame on the painting
    for a, c, z0, z1 in ((l + 0.14, r - 0.14, 0.80, 0.86), (l + 0.14, r - 0.14, 2.50, 2.56),
                         (l + 0.14, l + 0.20, 0.86, 2.50), (r - 0.20, r - 0.14, 0.86, 2.50)):
        b.box(a, c, -0.045, 0.02, z0, z1, "stone", 0.012)
    if kind == "shield":
        for s in (-1, 1):
            b.bar((-0.80 * s, -0.07, 0.98), (0.80 * s, -0.10, 2.38), 0.021, "wood", 6)
            d = Vector((1.6 * s, 0, 1.4)).normalized()
            tip = Vector((0.80 * s, -0.10, 2.38))
            b.bar(tip, tip + d * 0.10, 0.02, "bronze", 6, 0.05)
            b.bar(tip + d * 0.10, tip + d * 0.36, 0.05, "bronze", 4, 0.002)
        b.disc(0, -0.06, 1.68, [(0.56, 0.0), (0.56, 0.05), (0.50, 0.075), (0.47, 0.05), (0.30, 0.11),
                                (0.28, 0.14), (0.17, 0.15), (0.14, 0.19), (0.08, 0.25), (0.0, 0.27)], "bronze", 28)
        for k in range(12):
            a = 2 * math.pi * k / 12
            x, z = 0.385 * math.cos(a), 1.68 + 0.385 * math.sin(a)
            b.disc(x, -0.14, z, [(0.035, 0.0), (0.02, 0.03), (0.0, 0.035)], "bronze", 6)
    elif kind == "banner":
        b.bar((-0.95, -0.56, 3.60), (0.95, -0.56, 3.60), 0.028, "bronze", 8, caps=True)
        for s in (-1, 1):
            b.bar((0.78 * s, -0.40, 3.66), (0.78 * s, -0.57, 3.60), 0.02, "iron", 6)
            b.lathe(0.98 * s, -0.56, [(0.0, 3.545), (0.045, 3.57), (0.055, 3.60), (0.045, 3.63), (0.0, 3.655)], 8, "bronze")
        b.slot("banner", 0.0, -0.56, 3.60)


def railing(b, w, i):
    """Posts over the pilasters, bronze lattice between, a stone rail."""
    h = w / 2
    b.shade()
    b.box(-h, h, -0.30, 1.6, 3.99, 4.0, "stone", skip="xXyYz")
    b.box(-h - 0.17, -h + 0.17, -0.27, 0.07, 4.0, 4.88, "stone", 0.015)
    b.box(-h - 0.21, -h + 0.21, -0.31, 0.11, 4.88, 5.0, "stone", 0.025)
    l, r = -h + 0.17, h - 0.17
    b.box(l, r, -0.18, -0.02, 4.0, 4.10, "stone", 0.015)
    b.shade()
    b.box(l, r, -0.21, 0.01, 4.80, 4.92, "stone", 0.025)
    n = 5
    st = (r - l) / n
    for k in range(n):
        x0 = l + k * st
        b.bar((x0, -0.10, 4.1), (x0 + st, -0.10, 4.8), 0.016, "bronze")
        b.bar((x0 + st, -0.12, 4.1), (x0, -0.12, 4.8), 0.016, "bronze")
        b.disc(x0 + st / 2, -0.13, 4.45, [(0.075, 0.0), (0.07, 0.02), (0.0, 0.03)], "bronze", 8)
        if k:
            b.box(x0 - 0.018, x0 + 0.018, -0.135, -0.085, 4.1, 4.8, "bronze")


def podium(b):
    ring = Ring(0.0)
    half = ring.length / 2
    w = (half - 2 * GATE_W) / BAYS
    kinds = ["shield", "cell", "banner", "shield", "cell", "banner"]
    kinds = kinds + kinds[::-1]
    for side in (0, 1):  # 0 = north (counter clockwise from east), 1 = south
        for i in range(BAYS):
            s = side * half + GATE_W + (i + 0.5) * w
            b.on(ring.at(s))
            if side == 0 and i in (5, 6):
                continue
            podium_bay(b, w, kinds[i], i)
            railing(b, w, i)
            if i % 3 == 0 and i:
                b.slot("brazier", w / 2, -0.10, 5.0)


# --- gates -----------------------------------------------------------------------

def gate(b, t, words, death):
    b.on(Rigid(t))
    y = -0.75
    w = GATE_W + 0.08
    b.shade()
    b.arch_wall(-w, w, -0.05, 4.62, 0.0, ARCH_W, ARCH_Z, y, 0.05, "ashlar", "stone", 18)
    for s in (-1, 1):
        b.poly([(s * w, y if s > 0 else 2.0, -0.05), (s * w, 2.0 if s > 0 else y, -0.05),
                (s * w, 2.0 if s > 0 else y, 5.6), (s * w, y if s > 0 else 2.0, 5.6)], "ashlar")
    # Jambs, imposts and the arch's stones.
    for s in (-1, 1):
        b.shade()
        x0, x1 = sorted((s * ARCH_W, s * (ARCH_W + 0.42)))
        b.box(x0, x1, y - 0.07, y + 0.1, 0.0, 0.42, "stone", 0.02)
        b.box(x0, x1, y - 0.05, y + 0.1, 0.42, ARCH_Z - 0.18, "stone", 0.01)
        x0, x1 = sorted((s * (ARCH_W - 0.07), s * (ARCH_W + 0.48)))
        b.box(x0, x1, y - 0.11, 0.0, ARCH_Z - 0.18, ARCH_Z, "stone", 0.025)
    b.voussoirs(0.0, ARCH_Z, ARCH_W, ARCH_W + 0.46, y - 0.07, y + 0.1, "stone", 15, 0.16)
    b.disc(0, y - 0.14, ARCH_Z + ARCH_W + 0.30, [(0.25, 0.0), (0.24, 0.05), (0.18, 0.07), (0.16, 0.04),
                                                 (0.09, 0.10), (0.0, 0.14)], "bronze", 18)
    # Two free columns carry a broken-forward entablature.
    cx, cy = 2.62, y - 0.52
    for s in (-1, 1):
        b.shade()
        b.column(s * cx, cy, 0.0, 4.62, 0.23, "marble", True, 16, pedestal=0.95)
    EN = [(0.0, 4.62), (0.0, 4.80), (-0.03, 4.80), (-0.03, 4.92), (-0.08, 4.96), (-0.02, 5.0), (-0.02, 5.36),
          (-0.10, 5.40), (-0.12, 5.46), (-0.26, 5.50), (-0.30, 5.58), (-0.30, 5.64), (-0.34, 5.68), (-0.34, 5.76)]
    b.shade()
    b.moulding([(y + p[0], p[1]) for p in EN], -cx + 0.33, cx - 0.33, "marble", 0.4, caps=False)
    for s in (-1, 1):
        b.shade()
        e = 0.33
        # Mitred round three sides: the same line swept in plan.
        path = [(s * cx - e, y), (s * cx - e, cy - e), (s * cx + e, cy - e), (s * cx + e, y)]
        for (px, pz), (qx, qz) in zip(EN[:-1], EN[1:]):
            def off(o):
                return [(path[0][0] + o, path[0][1]), (path[1][0] + o, path[1][1] + o),
                        (path[2][0] - o, path[2][1] + o), (path[3][0] - o, path[3][1])]
            a, c = off(px), off(qx)
            for k in range(3):
                b.poly([(*a[k], pz), (*a[k + 1], pz), (*c[k + 1], qz), (*c[k], qz)], "marble")
        b.box(s * cx - e, s * cx + e, cy - e, y, 4.60, 4.62, "marble", skip="xXyYZ")
        o = 0.34
        b.poly([(s * cx - e - o, cy - e - o, 5.76), (s * cx + e + o, cy - e - o, 5.76),
                (s * cx + e + o, 0.4, 5.76), (s * cx - e - o, 0.4, 5.76)], "stone")
        b.box(s * cx - 0.36, s * cx + 0.36, cy - 0.36, cy + 0.36, 5.76, 6.02, "marble", 0.03)
        b.slot("statue_guard" if not death else "statue_death", s * cx, cy, 6.02, 0.0)
    b.text(words, 0.0, y - 0.02, 5.05, 0.25, "bronze", 0.025)
    # The attic and its gable.
    b.shade()
    b.box(-1.95, 1.95, y - 0.05, 0.9, 5.76, 6.35, "ashlar", 0.02)
    b.box(-2.05, 2.05, y - 0.14, 0.95, 6.35, 6.47, "stone", 0.03)
    z0, rise, hx = 6.47, 0.95, 2.05
    b.poly([(-hx + 0.1, y - 0.03, z0), (hx - 0.1, y - 0.03, z0), (0, y - 0.03, z0 + rise - 0.08)], "stone")
    for s in (-1, 1):
        sl = math.atan2(rise, hx)
        ln = math.hypot(rise, hx)
        old = b.m
        b.m = Matrix.Translation((s * hx, 0, z0)) @ Matrix.Rotation(s * sl, 4, "Y")
        x0, x1 = sorted((0.0, -s * ln))
        b.shade()
        b.box(x0, x1, y - 0.18, 0.95, -0.02, 0.13, "stone", 0.025)
        b.m = old
    if death:  # a round shield and crossed swords; a wreath over the Gate of Life
        b.disc(0, y - 0.03, z0 + 0.36, [(0.26, 0.0), (0.25, 0.05), (0.21, 0.04), (0.08, 0.09), (0.0, 0.12)], "bronze", 18)
        for s in (-1, 1):
            b.bar((-0.62 * s, y - 0.05, z0 + 0.12), (0.5 * s, y - 0.05, z0 + 0.56), 0.02, "bronze", 4, 0.012)
    else:
        for s in (-1, 1):
            for k in range(9):
                a = math.radians(-90 + s * (12 + k * 17))
                x, z = 0.25 * math.cos(a), z0 + 0.36 + 0.25 * math.sin(a)
                d = Vector((-math.sin(a) * s, 0, math.cos(a) * s))
                n = Vector((math.cos(a), 0, math.sin(a)))
                for o in (0.5, -0.5):
                    q = (d + n * o).normalized() * 0.13
                    b.bar((x, y - 0.05, z), (x + q.x, y - 0.06, z + q.z), 0.022, "bronze", 4, 0.004)
    b.slot("eagle", 0.0, y + 0.1, z0 + rise + 0.12, 0.0, 0.8)
    # The tunnel: a ribbed brick vault, a plank door at its end.
    seg = 14
    b.shade()
    yy = [0.05, 1.2, 2.4, 3.6, 4.8, TUNNEL]
    for y0, y1 in zip(yy[:-1], yy[1:]):
        for s in (-1, 1):
            for z0_, z1_ in ((-0.05, 1.0), (1.0, ARCH_Z)):
                p = [(s * ARCH_W, y0, z0_), (s * ARCH_W, y1, z0_), (s * ARCH_W, y1, z1_), (s * ARCH_W, y0, z1_)]
                b.poly(p if s < 0 else p[::-1], "brick")
        for i in range(seg):
            a0, a1 = math.pi * i / seg, math.pi * (i + 1) / seg
            p = [(ARCH_W * math.cos(a), ARCH_Z + ARCH_W * math.sin(a)) for a in (a0, a1)]
            b.poly([(p[0][0], y0, p[0][1]), (p[1][0], y0, p[1][1]), (p[1][0], y1, p[1][1]), (p[0][0], y1, p[0][1])],
                   "brick", [(y0, a0 * ARCH_W), (y0, a1 * ARCH_W), (y1, a1 * ARCH_W), (y1, a0 * ARCH_W)])
    for y0 in (1.1, 3.5, 5.9):
        b.shade()
        for s in (-1, 1):
            x0, x1 = sorted((s * ARCH_W, s * (ARCH_W - 0.16)))
            b.box(x0, x1, y0, y0 + 0.4, 0.0, ARCH_Z, "stone", 0.015)
        b.arc_moulding(0, ARCH_Z, ARCH_W - 0.16, [(0.16, y0 + 0.4), (0.0, y0 + 0.4), (0.0, y0), (0.16, y0)][::-1], "stone", seg)
    for s in (-1, 1):
        b.slot("torch", s * (ARCH_W - 0.02), 2.35, 1.75, -s * math.pi / 2)
        b.slot("torch", s * (ARCH_W - 0.02), 4.75, 1.75, -s * math.pi / 2)
    b.shade()
    b.poly([(-ARCH_W, TUNNEL, 0), (ARCH_W, TUNNEL, 0), (ARCH_W, TUNNEL, ARCH_Z)]
           + [(ARCH_W * math.cos(math.pi * i / seg), TUNNEL, ARCH_Z + ARCH_W * math.sin(math.pi * i / seg))
              for i in range(1, seg + 1)], "wood")
    for z in (0.5, 1.5, 2.5):
        b.box(-ARCH_W, ARCH_W, TUNNEL - 0.04, TUNNEL, z - 0.07, z + 0.07, "iron")
    b.box(-0.03, 0.03, TUNNEL - 0.05, TUNNEL, 0.0, 3.8, "iron")
    b.slot("gate", 0.0, 0.30, 0.0)


# --- stands ----------------------------------------------------------------------

def in_box(p):
    """Inside the emperor's box's footprint (it replaces the lower seats)."""
    return p.y > B - 2.0 and abs(p.x) < BOX_W + 0.02 and p.y < B + 4.9


def swept(b, ring, line, mat, step=1.2, hole=None, jitter=0.0):
    """An open (y, z) line, walked up and outward, all round the ring, in
    stones about `step` long."""
    n = round(ring.length / step / 4) * 4
    w = ring.length / n
    r = ring.at(0.0)
    b.on(r)
    for i in range(n):
        x1, x0 = -i * w, -(i + 1) * w
        if hole is not None:
            q0, q1 = r((x0, line[-1][0], 0)), r((x1, line[-1][0], 0))
            if hole(q0) and hole(q1):
                continue
        b.shade()
        dz = b.rnd(-jitter, jitter)
        g = 0.012 if jitter else 0.0
        ln = [(p[0], p[1] + (dz if 0 < k < len(line) - 1 or len(line) < 3 else 0.0)) for k, p in enumerate(line)]
        for p, q in zip(ln[:-1], ln[1:]):
            b.poly([(x0 + g, *p), (x1 - g, *p), (x1 - g, *q), (x0 + g, *q)], mat)


def seats(b, y0, z0, rows, depth, ring, hole, stairs, skip=None):
    for i in range(rows):
        y, z = y0 + i * depth, z0 + i * ROW_H
        line = [(y, z - 0.02), (y, z + ROW_H - 0.10), (y - 0.05, z + ROW_H - 0.07), (y - 0.05, z + ROW_H - 0.02),
                (y - 0.03, z + ROW_H), (y + depth + 0.02, z + ROW_H)]
        swept(b, ring, line, "stone", 1.25, hole, 0.010)
    for s in stairs:
        b.on(ring.at(s))
        for i in range(rows):
            y, z = y0 + i * depth, z0 + i * ROW_H
            b.shade()
            b.box(-0.5, 0.5, y - depth / 2, y + 0.02, z - 0.02, z + ROW_H / 2, "stone", 0.015)
            b.shade()
            b.box(-0.5, 0.5, y - 0.06, y + depth / 2 + 0.02, z + ROW_H / 2, z + ROW_H + 0.012, "stone", 0.015)


def stands(b):
    r0 = Ring(0.0)
    seats(b, 1.55, PODIUM, 4, 0.65, Ring(2.8), in_box,
          [Ring(2.8).length * (k + 0.5) / 18 for k in range(18) if k not in (4,)])
    top = PODIUM + 4 * ROW_H
    swept(b, r0, [(4.12, top), (GALLERY_D + 2.4, top)], "stone", 1.5, in_box)
    z = GALLERY_TOP
    seats(b, 6.15, z, 4, 0.62, Ring(7.0), None, [Ring(7.0).length * (k + 0.5) / 20 for k in range(20)])
    swept(b, r0, [(4.6, z), (6.15, z)], "stone", 1.5)
    swept(b, r0, [(8.6, CROWN_Z), (CROWN_D + 1.0, CROWN_Z)], "stone", 1.5)
    # The outside: never seen, but it keeps the sun out of the corridor.
    ring = Ring(CROWN_D + 0.95)
    b.on(ring.at(0.0))
    n, w = 72, ring.length / 72
    b.tone = 0.5
    for i in range(n):
        x1, x0 = -i * w, -(i + 1) * w
        b.poly([(x1, CROWN_D + 0.95, -0.2), (x0, CROWN_D + 0.95, -0.2),
                (x0, CROWN_D + 0.95, CROWN_Z), (x1, CROWN_D + 0.95, CROWN_Z)], "ashlar")


def gallery(b):
    ring = Ring(GALLERY_D)
    w = ring.length / GALLERY_N
    h = w / 2
    z0, z1 = GALLERY_Z, GALLERY_TOP
    spring, hw = z0 + 2.15, 1.08
    for i in range(GALLERY_N):
        b.on(ring.at(i * w))
        q = b.place(Vector((0, GALLERY_D, 0)))
        if q.y > 0 and abs(q.x) < 0.5:
            continue  # behind the emperor's box
        y = GALLERY_D
        b.shade()
        b.arch_wall(-h, h, z0, z1 - 0.85, 0.0, hw, spring, y, y + 0.55, "ashlar", "stone", 14)
        b.shade()
        b.arc_moulding(0, spring, hw, [(0.0, y), (0.0, y - 0.04), (0.09, y - 0.04), (0.11, y - 0.07),
                                       (0.22, y - 0.07), (0.25, y - 0.10), (0.30, y - 0.10), (0.30, y)][::1], "stone", 14)
        b.box(-0.15, 0.15, y - 0.16, y, spring + hw - 0.03, spring + hw + 0.40, "stone", 0.02)
        for s in (-1, 1):
            x0, x1 = sorted((s * (hw - 0.05), s * (hw + 0.34)))
            b.box(x0, x1, y - 0.12, y + 0.3, spring - 0.16, spring, "stone", 0.02)
        b.shade()
        b.column(-h, y, z0, z1 - 0.85, 0.22, "stone", False, 10, half=True)
        b.shade()
        e = z1 - 0.85
        b.moulding([(y - 0.20, e), (y - 0.20, e + 0.20), (y - 0.26, e + 0.23), (y - 0.18, e + 0.26), (y - 0.18, e + 0.50),
                    (y - 0.26, e + 0.54), (y - 0.40, e + 0.58), (y - 0.44, e + 0.66), (y - 0.44, e + 0.74),
                    (y - 0.50, e + 0.78), (y - 0.50, z1 + 0.02)], -h, h, "stone", y + 0.4, caps=False)
        # A low wall before the upper seats.
        b.box(-h, h, y - 0.38, y - 0.18, z1, z1 + 0.62, "stone", div=1.2, skip="xXz")
        b.box(-h, h, y - 0.42, y - 0.14, z1 + 0.62, z1 + 0.74, "stone", 0.02)
        # The corridor behind.
        yb = y + 2.4
        for x0, x1 in ((-h, 0), (0, h)):
            k = (yb + A) / (y + A)
            for q0, q1 in ((z0, z0 + 2), (z0 + 2, z1)):
                b.poly([(x0, yb, q0), (x1, yb, q0), (x1, yb, q1), (x0, yb, q1)], "brick")
        if i % 4 == 2:
            b.slot("statue_niche", 0.0, y + 0.75, z0 + 0.45)
            b.box(-0.45, 0.45, y + 0.3, y + 1.2, z0, z0 + 0.45, "marble", 0.03)
        elif i % 4 == 0 and i not in (0, GALLERY_N // 2):
            b.slot("glow", 0.0, y + 1.3, z0 + 1.1)


# --- the crown ---------------------------------------------------------------------

def crown_top(t, z_full):
    """How high the crown still stands at the angle t (deg, from east through
    north): a wide breach in the south-west, a smaller one in the north-east."""
    def dip(mid, wide, soft, depth):
        d = abs((t - mid + 180) % 360 - 180)
        return depth * (1.0 - math.tanh(max(0.0, d - wide) / soft)) if d > wide else depth
    z = z_full
    z -= dip(213, 15, 9, 5.6)
    z -= dip(48, 6, 7, 3.4)
    z -= 0.9 * max(0.0, math.sin(math.radians(t * 7 + 40))) ** 6
    return z


def clip(poly, nx, nz, c):
    """Keeps nx * x + nz * z >= c."""
    out = []
    for i, p in enumerate(poly):
        q = poly[(i + 1) % len(poly)]
        a, b_ = nx * p[0] + nz * p[1] - c, nx * q[0] + nz * q[1] - c
        if a >= 0:
            out.append(p)
        if (a >= 0) != (b_ >= 0):
            f = a / (a - b_)
            out.append((p[0] + (q[0] - p[0]) * f, p[1] + (q[1] - p[1]) * f))
    return out


def stone_block(b, poly, y0, y1, mat, e=0.02):
    """A block with any convex front [(x, z)], counter clockwise; its front and
    back edges are chamfered."""
    if len(poly) < 3:
        return
    area = sum(p[0] * q[1] - q[0] * p[1] for p, q in zip(poly, poly[1:] + poly[:1])) / 2
    if area < 0.012:
        return
    cx = sum(p[0] for p in poly) / len(poly)
    cz = sum(p[1] for p in poly) / len(poly)
    size = max(max(abs(p[0] - cx), abs(p[1] - cz)) for p in poly)
    k = max(0.5, 1.0 - e / max(size, 0.05) * 1.3)
    ins = [(cx + (p[0] - cx) * k, cz + (p[1] - cz) * k) for p in poly]
    b.poly([(x, y0, z) for x, z in ins], mat)
    b.poly([(x, y1, z) for x, z in reversed(ins)], mat)
    for i in range(len(poly)):
        j = (i + 1) % len(poly)
        p, q, pi, qi = poly[i], poly[j], ins[i], ins[j]
        b.poly([(p[0], y0 + e, p[1]), (q[0], y0 + e, q[1]), (qi[0], y0, qi[1]), (pi[0], y0, pi[1])], mat)
        b.poly([(q[0], y0 + e, q[1]), (p[0], y0 + e, p[1]), (p[0], y1 - e, p[1]), (q[0], y1 - e, q[1])], mat)
        b.poly([(q[0], y1 - e, q[1]), (p[0], y1 - e, p[1]), (pi[0], y1, pi[1]), (qi[0], y1, qi[1])], mat)


def crown(b):
    ring = Ring(CROWN_D)
    w = ring.length / CROWN_N
    h = w / 2
    y0, y1 = CROWN_D, CROWN_D + 0.9
    z0, full = CROWN_Z, 18.1
    sill, spring, hw = z0 + 0.96, z0 + 2.75, 1.12
    body = full - 1.45  # the entablature's foot
    ch = 0.48
    rows = round((body - z0) / ch)
    ch = (body - z0) / rows
    for i in range(CROWN_N):
        s = (i + 0.5) * w
        b.on(ring.at(s))

        def top(x):
            t = math.degrees(ring.angle(s - x))
            return crown_top(t, full) + 0.45 * math.sin(s * 3.1 + x * 4.3) * (1 if crown_top(t, full) < full - 0.6 else 0)
        for r in range(rows):
            a, c = z0 + r * ch, z0 + (r + 1) * ch
            cuts = [-h, -h + w * b.rnd(0.16, 0.22), -h + w * b.rnd(0.36, 0.42), w * b.rnd(0.02, 0.08),
                    h - w * b.rnd(0.22, 0.30), h]
            if r % 2:
                cuts = [-h] + [-q for q in reversed(cuts[1:-1])] + [h]
            for x0, x1 in zip(cuts[:-1], cuts[1:]):
                cx, cz = (x0 + x1) / 2, (a + c) / 2
                if cz + b.rnd(-0.2, 0.2) > top(cx):
                    continue
                g = 0.006
                poly = [(x0 + g, a + g), (x1 - g, a + g), (x1 - g, c - g), (x0 + g, c - g)]
                if c > sill:  # the opening
                    if cz < spring:
                        pl = clip(poly, -1, 0, hw)     # left of it
                        pr = clip(poly, 1, 0, hw)
                        parts = [pl, pr]
                        if c <= sill + 0.1:
                            parts = [poly]
                    else:
                        ang = math.atan2(cz - spring, cx)
                        far = max(math.hypot(p[0], p[1] - spring) for p in poly)
                        if far < hw:
                            continue
                        parts = [clip(poly, math.cos(ang), math.sin(ang), hw + math.sin(ang) * spring)]
                else:
                    parts = [poly]
                worn = top(cx) - cz < 1.0
                for p in parts:
                    b.shade()
                    o = b.rnd(-0.012, 0.012) * (3 if worn else 1)
                    stone_block(b, p, y0 + o, y1 + o, "ashlar" if b.rng.random() < 0.0 else "stone", 0.022)
        # Pilasters and the entablature, in stones that go with the wall.
        for r in range(0, rows, 2):
            a, c = z0 + r * ch, min(z0 + (r + 2) * ch, body)
            if c - 0.3 < top(-h):
                b.shade()
                e = 0.06 if r == 0 or c >= body - 0.01 else 0.0
                b.box(-h - 0.24 - e, -h + 0.24 + e, y0 - 0.16 - e, y0 + 0.05, a + 0.004, c - 0.004, "stone", 0.018)
        EN = [(-0.16, 0.0), (-0.16, 0.26), (-0.22, 0.30), (-0.14, 0.34), (-0.14, 0.72), (-0.24, 0.78), (-0.40, 0.84),
              (-0.46, 0.94), (-0.46, 1.06), (-0.54, 1.12), (-0.54, 1.22)]
        for k in range(3):
            x0, x1 = -h + w * k / 3, -h + w * (k + 1) / 3
            if body + 0.5 < top((x0 + x1) / 2):
                b.shade()
                d = b.rnd(-0.012, 0.012)
                b.moulding([(y0 + p[0] + d, body + p[1]) for p in EN], x0 + 0.006, x1 - 0.006, "stone", y1 + 0.1)
                if b.rng.random() < 0.8:  # what is left of a coping
                    b.shade()
                    b.box(x0 + 0.02, x1 - 0.02, y0 - 0.10, y1 + 0.02, body + 1.22, body + 1.22 + b.rnd(0.20, 0.26), "stone", 0.03)


def rubble(b):
    """What fell from the crown, lying on the seats under the breaches."""
    for mid, wide, n in ((213, 22, 95), (48, 12, 34)):
        for _ in range(n):
            t = math.radians(b.rng.gauss(mid, wide * 0.5))
            u = b.rng.random()
            y = 9.0 - 2.9 * u ** 1.4 if b.rng.random() < 0.80 else 1.6 + 2.6 * b.rng.random()
            if y > 8.6:
                z = CROWN_Z
            elif y > 5.5:
                z = GALLERY_TOP + max(0, math.ceil((y - 6.15) / 0.62)) * ROW_H
            else:
                z = PODIUM + max(0, math.ceil((y - 1.55) / 0.65)) * ROW_H
            b.on(Rigid(t))
            q = b.place(Vector((0, y, 0)))
            if in_box(q):
                continue
            sx, sy, sz = b.rnd(0.14, 0.46), b.rnd(0.12, 0.34), b.rnd(0.10, 0.22)
            b.m = Matrix.Translation((0, y, z + sz * 0.75)) @ Matrix.Rotation(b.rnd(0, 6.28), 4, "Z") \
                @ Matrix.Rotation(b.rnd(-0.35, 0.35), 4, "X") @ Matrix.Rotation(b.rnd(-0.35, 0.35), 4, "Y")
            b.shade()
            b.box(-sx, sx, -sy, sy, -sz, sz, "stone", b.rnd(0.025, 0.06))
            b.m = Matrix.Identity(4)


# --- the emperor's box ------------------------------------------------------------

def imperial(b):
    b.on(Rigid(math.pi / 2))
    y, w = -0.62, BOX_W
    zf = 4.0
    # Front: marble over a plinth, a great wreath between two hangings.
    b.shade()
    b.moulding([(y + p[0], p[1]) for p in PLINTH], -w, w, "marble", 0.6)
    b.box(-w, w, y, 0.6, 0.64, 3.4, "marble", div=1.2, skip="YzZ")
    for x0, x1 in ((-w, -w + 0.5), (-1.25, -0.95), (0.95, 1.25), (w - 0.5, w)):
        b.shade()
        b.box(x0, x1, y - 0.09, y + 0.05, 0.64, 3.1, "marble", 0.012)
        b.box(x0 - 0.04, x1 + 0.04, y - 0.13, y + 0.05, 2.92, 3.1, "marble", 0.015)
        for k in range(3):
            xx = x0 + (x1 - x0) * (k + 0.5) / 3
            b.box(xx - 0.025, xx + 0.025, y - 0.105, y, 0.80, 2.80, "marble", 0.008)
    b.shade()
    b.moulding([(y, 3.1), (y - 0.14, 3.12), (y - 0.16, 3.24), (y - 0.12, 3.28), (y - 0.12, 3.62), (y - 0.22, 3.66),
                (y - 0.34, 3.72), (y - 0.38, 3.80), (y - 0.38, 3.90), (y - 0.42, 3.94), (y - 0.42, zf)], -w - 0.05, w + 0.05,
               "marble", 0.6)
    b.dentils(-w, w, y - 0.20, y - 0.10, 3.54, 3.65, "marble")
    b.text("FAVOR POPVLI", 0.0, y - 0.12, 3.34, 0.18, "bronze", 0.025)
    # The wreath (bronze) on red plaster.
    b.box(-0.95, 0.95, y - 0.02, y, 0.80, 3.0, "plaster", skip="Y")
    for s in (-1, 1):
        for k in range(15):
            a = math.radians(-90 + s * (6 + k * 10.5))
            x, z = 0.60 * math.cos(a), 1.92 + 0.60 * math.sin(a)
            d = Vector((-math.sin(a) * s, 0, math.cos(a) * s))
            n = Vector((math.cos(a), 0, math.sin(a)))
            for o, ln in ((0.6, 0.25), (-0.6, 0.25), (0.0, 0.28)):
                q = (d + n * o).normalized() * ln
                mid = Vector((x, y - 0.07, z)) + q * 0.5 + n * o * 0.04
                side = Vector((-q.z, 0, q.x)).normalized() * 0.05
                tip = Vector((x, y - 0.06, z)) + q
                c = Vector((x, y - 0.05, z))
                b.poly([c, mid - side, mid + Vector((0, -0.035, 0))], "bronze")
                b.poly([c, mid + Vector((0, -0.035, 0)), mid + side], "bronze")
                b.poly([mid - side, tip, mid + Vector((0, -0.035, 0))], "bronze")
                b.poly([mid + Vector((0, -0.035, 0)), tip, mid + side], "bronze")
    b.slot("eagle", 0.0, y - 0.12, 1.72, 0.0, 0.62)
    for s in (-1, 1):
        b.slot("banner_purple", s * 2.18, y - 0.50, 3.62)
        b.bar((s * 2.18 - 0.95, y - 0.50, 3.62), (s * 2.18 + 0.95, y - 0.50, 3.62), 0.03, "bronze", 8, caps=True)
    # Floor, steps, side walls.
    b.shade()
    b.box(-w, w, y - 0.40, 4.85, zf - 0.05, zf, "marble", div=1.2, skip="xXyYz")
    b.box(-2.2, 2.2, 1.9, 4.6, zf, zf + 0.18, "marble", 0.02)
    b.box(-1.7, 1.7, 2.2, 4.6, zf + 0.18, zf + 0.36, "marble", 0.02)
    for s in (-1, 1):
        b.shade()
        x0, x1 = sorted((s * w, s * (w - 0.28)))
        b.box(x0, x1, 0.9, 4.9, zf, 8.3, "marble", skip="z")
        b.box(x0 - 0.03, x1 + 0.03, 0.2, 0.95, zf, zf + 1.0, "marble", 0.02)
    b.box(-w, w, 4.60, 4.9, zf, 8.3, "plaster", div=1.2, skip="xXYzZ")
    b.box(-w, w, 4.52, 4.62, zf + 0.36, zf + 0.6, "marble", skip="Y")
    # Balustrade.
    for x in (-w + 0.2, -1.2, 1.2, w - 0.2):
        b.shade()
        b.box(x - 0.2, x + 0.2, y - 0.28, y + 0.12, zf, zf + 0.84, "marble", 0.02)
    for x0, x1 in ((-w + 0.4, -1.4), (-1.0, 1.0), (1.4, w - 0.4)):
        b.box(x0, x1, y - 0.18, y + 0.02, zf + 0.72, zf + 0.84, "marble", 0.025)
        b.box(x0, x1, y - 0.16, y, zf, zf + 0.09, "marble", 0.015)
        n = max(2, round((x1 - x0) / 0.25))
        for k in range(n):
            x = x0 + (x1 - x0) * (k + 0.5) / n
            b.lathe(x, y - 0.08, [(0.05, zf + 0.09), (0.05, zf + 0.13), (0.028, zf + 0.17), (0.062, zf + 0.33),
                                  (0.05, zf + 0.45), (0.025, zf + 0.58), (0.045, zf + 0.66), (0.045, zf + 0.72)], 8, "marble", cap=False)
    # Columns, entablature, gable.
    ct = 7.45
    for x in (-w + 0.2, -1.2, 1.2, w - 0.2):
        b.shade()
        b.column(x, y - 0.08, zf + 0.84, ct, 0.17, "marble", True, 14)
    EN = [(0.0, ct), (0.0, ct + 0.14), (-0.03, ct + 0.14), (-0.03, ct + 0.28), (-0.08, ct + 0.33), (-0.02, ct + 0.36),
          (-0.02, ct + 0.66), (-0.10, ct + 0.70), (-0.22, ct + 0.76), (-0.28, ct + 0.84), (-0.28, ct + 0.92),
          (-0.32, ct + 0.96), (-0.32, ct + 1.04)]
    f = y - 0.28
    b.shade()
    b.moulding([(f + p[0], p[1]) for p in EN], -w - 0.1, w + 0.1, "marble", y + 0.16)
    b.dentils(-w, w, f - 0.12, f, ct + 0.60, ct + 0.69, "marble", 0.08, 0.07)
    for s in (-1, 1):  # returns along the sides
        x0, x1 = sorted((s * (w + 0.1), s * (w - 0.28)))
        b.box(x0, x1, y + 0.1, 4.9, ct, ct + 1.04, "marble", skip="z")
    b.box(-w, w, y + 0.1, 4.9, ct + 0.40, ct + 0.42, "wood", div=1.2, skip="xXyYZ")
    z0, rise, hx = ct + 1.04, 1.25, w + 0.42
    b.poly([(-hx + 0.2, f, z0), (hx - 0.2, f, z0), (0, f, z0 + rise - 0.1)], "marble")
    for s in (-1, 1):
        sl, ln = math.atan2(rise, hx), math.hypot(rise, hx)
        old = b.m
        b.m = Matrix.Translation((s * hx, 0, z0)) @ Matrix.Rotation(s * sl, 4, "Y")
        x0, x1 = sorted((0.0, -s * ln))
        b.shade()
        b.box(x0, x1, f - 0.34, 4.9, 0.0, 0.16, "marble", 0.03)
        b.box(x0, x1, f - 0.22, f + 0.1, -0.12, 0.02, "marble", 0.02)
        b.m = old
        b.slot("eagle", s * (hx - 0.25), f - 0.1, z0 + 0.2, -s * 0.35, 0.75)
    b.disc(0, f, z0 + 0.50, [(0.34, 0.0), (0.33, 0.07), (0.28, 0.09), (0.26, 0.05), (0.10, 0.12), (0.0, 0.16)], "bronze", 22)
    for s in (-1, 1):
        for k in range(5):  # rays of a sun, shrinking toward the corners
            x = s * (0.62 + k * 0.34)
            q = 0.30 - k * 0.055
            b.box(x - 0.05, x + 0.05, f - 0.05, f, z0 + 0.12, z0 + 0.12 + q, "bronze", 0.015)
    b.slot("eagle", 0.0, f - 0.1, z0 + rise + 0.12, 0.0, 1.25)
    # Throne on its dais, standards either side.
    d = zf + 0.36
    b.shade()
    b.box(-0.62, 0.62, 2.9, 3.9, d, d + 0.14, "marble", 0.02)
    b.box(-0.46, 0.46, 3.05, 3.75, d + 0.14, d + 0.56, "marble", 0.03)
    b.box(-0.40, 0.40, 3.03, 3.62, d + 0.56, d + 0.66, "purple", 0.04)
    for s in (-1, 1):
        x0, x1 = sorted((s * 0.42, s * 0.56))
        b.box(x0, x1, 3.02, 3.72, d + 0.14, d + 0.92, "bronze", 0.03)
        b.lathe(s * 0.49, 3.08, [(0.0, d + 0.92), (0.08, d + 0.96), (0.09, d + 1.02), (0.05, d + 1.09), (0.0, d + 1.10)], 10, "bronze")
    b.box(-0.52, 0.52, 3.68, 3.86, d + 0.14, d + 1.85, "bronze", 0.04)
    b.box(-0.40, 0.40, 3.64, 3.70, d + 0.70, d + 1.70, "purple", 0.03)
    b.disc(0, 3.68, d + 1.95, [(0.30, 0.0), (0.29, 0.05), (0.22, 0.07), (0.0, 0.09)], "bronze", 18)
    for s in (-1, 1):
        b.slot("standard", s * 1.25, 2.75, d)
        b.slot("brazier", s * 1.95, 1.0, zf)
    # Curtains drawn to the columns.
    for s in (-1, 1):
        for x_, flip in ((w - 0.30, 1), (1.2, 1), (1.2, -1)):
            curtain(b, s * x_, y + 0.22, zf + 0.5, ct, -s * flip)


def curtain(b, x, y, z0, z1, side):
    """A drape hung from the beam and tied back to a column."""
    rows, cols = 14, 8
    pts = []
    for i in range(rows + 1):
        t = i / rows
        z = z1 + (z0 - z1) * t
        tie = 0.62
        wide = 0.95 * (1 - t / tie) ** 1.5 + 0.10 if t < tie else 0.10 + 0.22 * (t - tie) / (1 - tie)
        row = []
        for k in range(cols + 1):
            u = k / cols
            fold = 0.05 * math.sin(u * math.pi * 7) * (0.6 + 0.4 * wide)
            row.append((x + side * wide * u, y + fold, z - 0.10 * math.sin(u * math.pi) * (1 - t)))
        pts.append(row)
    for i in range(rows):
        for k in range(cols):
            q = [pts[i + 1][k], pts[i + 1][k + 1], pts[i][k + 1], pts[i][k]]
            sw = [0.15 * k / cols] * 4
            uv = [(v[0], v[2]) for v in q]
            b.poly(q if side > 0 else q[::-1], "purple", uv if side > 0 else uv[::-1], sw)


# --- the awning ---------------------------------------------------------------------

def velarium(b):
    """Canvas strips on ropes from masts on the crown, over the south-east
    stands; one hangs torn."""
    ring = Ring(CROWN_D)
    a0, a1 = math.radians(262), math.radians(338)
    s0 = next(s for s in range(0, int(ring.length)) if ring.angle(s) >= a0)
    s1 = next(s for s in range(0, int(ring.length)) if ring.angle(s) >= a1)
    n = 9
    w = (s1 - s0) / n
    ytop, ylow, ztop, zlow = CROWN_D - 0.7, 0.9, 19.3, 13.6
    for i in range(n + 1):
        b.on(Ring(CROWN_D).at(s0 + i * w))
        b.shade()
        b.bar((0, CROWN_D - 0.28, CROWN_Z), (0, CROWN_D - 0.50, 20.4), 0.085, "wood", 8, 0.06, caps=True)
        for z in (14.2, 17.0):
            b.box(-0.13, 0.13, CROWN_D - 0.52, CROWN_D, z - 0.06, z + 0.06, "iron")
        b.lathe(0, CROWN_D - 0.50, [(0.0, 20.38), (0.09, 20.42), (0.11, 20.5), (0.07, 20.58), (0.0, 20.6)], 8, "bronze")
        rope = []
        for k in range(9):
            t = k / 8
            rope.append((0, ytop + (ylow - 0.5 - ytop) * t, ztop + (zlow - ztop) * t - 1.3 * 4 * t * (1 - t) * 0.5))
        for p, q in zip(rope[:-1], rope[1:]):
            b.bar(p, q, 0.016, "rope", 4)
    b.on(Ring(CROWN_D).at(s0))
    for i in range(n):
        mat = "red" if i % 2 else "ochre"
        torn = i == 2
        b.on(Ring(CROWN_D).at(s0 + (i + 0.5) * w))
        cols, rows = 8, 20
        end = b.rnd(0.86, 1.0) if not torn else 0.52
        grid = []
        for r in range(rows + 1):
            t = r / rows * end
            row = []
            for c in range(cols + 1):
                u = c / cols
                edge = 4 * u * (1 - u)
                ragged = (0.5 * math.sin(c * 2.6 + i) if torn and r == rows else 0.0)
                y = ytop + (ylow - ytop) * t + ragged * 0.6
                z = ztop + (zlow - ztop) * t - 1.3 * 4 * t * (1 - t) * 0.5 - 0.42 * edge - 0.05 * math.sin(r * 1.1 + c)
                if torn and t > 0.40:
                    z -= (t - 0.40) * 9.0 * (0.4 + 0.6 * u)
                    y += (t - 0.40) * 3.0
                row.append((((u - 0.5) * (w - 0.10)), y, z))
            grid.append(row)
        for r in range(rows):
            for c in range(cols):
                q = [grid[r][c], grid[r][c + 1], grid[r + 1][c + 1], grid[r + 1][c]]
                sw = [4 * (k / cols) * (1 - k / cols) * 0.8 + (0.6 * rr / rows if torn else 0.15)
                      for k, rr in ((c, r), (c + 1, r), (c + 1, r + 1), (c, r + 1))]
                uv = [(c * w / cols, -r * 0.45), ((c + 1) * w / cols, -r * 0.45),
                      ((c + 1) * w / cols, -(r + 1) * 0.45), (c * w / cols, -(r + 1) * 0.45)]
                b.poly(q, mat, uv, sw)


# --- all ---------------------------------------------------------------------------

PARTS = {"Podium": podium, "Stands": stands, "Gallery": gallery, "Crown": crown}


def make(only=None):
    """Builds the meshes and the slots into the COL collection."""
    K.clear(COL)
    col = K.collection(COL)
    slots = []
    objs = []

    def done(b, split=True, smooth=38.0):
        objs.extend(K.to_objects(b, COL, split, smooth))
        slots.extend(b.slots)
    for k, (name, fn) in enumerate(PARTS.items()):
        if only and name not in only:
            continue
        b = Build(name, 10 + k)
        fn(b)
        done(b)
    if not only:
        b = Build("Sand", 1)
        sand(b)
        done(b, False)
        b = Build("GateOfDeath", 2)
        gate(b, 0.0, "PORTA LIBITINENSIS", True)
        done(b, False)
        b = Build("GateOfLife", 3)
        gate(b, math.pi, "PORTA TRIVMPHALIS", False)
        done(b, False)
        b = Build("ImperialBox", 4)
        imperial(b)
        done(b, False)
        b = Build("Rubble", 5)
        rubble(b)
        done(b, False)
        b = Build("Velarium", 6)
        velarium(b)
        done(b, False, 80)
    count = {}
    for kind, m in slots:
        i = count[kind] = count.get(kind, -1) + 1
        e = bpy.data.objects.new("SLOT_%s_%02d" % (kind, i), None)
        e.empty_display_size = 0.3
        e.matrix_world = m
        col.objects.link(e)
    tris = sum(len(p.vertices) - 2 for o in objs for p in o.data.polygons)
    print("colosseum: %d meshes, %d tris, slots %s" % (len(objs), tris, count))
    return objs


def finish(rays=40):
    """Bakes the occlusion and writes assets/arena/colosseum.glb."""
    col = bpy.data.collections[COL]
    meshes = [o for o in col.objects if o.type == "MESH"]
    solid = [o for o in meshes if o.name != "Velarium"]
    K.bake_ao(meshes, solid, rays)
    K.export(meshes + [o for o in col.objects if o.type == "EMPTY"], os.path.join(OUT, "colosseum.glb"))
