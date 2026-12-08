# The knight's close helm and gorget (see inspiration: a close helm with a
# pointed visor, an eye slit, breaths below it, a gilt brow band and comb, and a
# flared gorget of three lames).
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_helm.py

import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import armor_kit as K  # noqa: E402

importlib.reload(K)
from mathutils import Vector  # noqa: E402

SEG = 48

# Rides `Head`. Head (bind pose): x +-0.087, y -0.118..0.112, z 1.551..1.829.
HELM = K.Profile([
    # h      a      f      b      y0     nf    nb
    (1.495, 0.106, 0.118, 0.126, 0.008, 1.90, 2.2),
    (1.530, 0.104, 0.118, 0.118, 0.005, 1.90, 2.2),
    (1.560, 0.108, 0.132, 0.124, 0.000, 1.60, 2.2),
    (1.610, 0.113, 0.146, 0.130, 0.000, 1.45, 2.2),
    (1.660, 0.116, 0.147, 0.135, 0.000, 1.50, 2.2),
    (1.705, 0.117, 0.140, 0.138, 0.000, 1.70, 2.2),
    (1.750, 0.114, 0.132, 0.138, 0.000, 1.90, 2.2),
    (1.790, 0.104, 0.118, 0.128, 0.000, 2.00, 2.2),
    (1.822, 0.084, 0.094, 0.104, 0.000, 2.00, 2.1),
    (1.845, 0.055, 0.062, 0.070, 0.000, 2.00, 2.0),
    (1.856, 0.024, 0.027, 0.030, 0.000, 2.00, 2.0),
])
HELM_TOP = 1.860
HELM_BOTTOM = 1.530
NAPE = 0.035  # the lower edge drops this much at the back, over the nape


def helm_low(phi):
    return HELM_BOTTOM - NAPE * max(0.0, -math.cos(phi)) ** 1.5

SLIT_Z, SLIT_H, SLIT_W = 1.705, 0.016, 0.096

# The visor: a plate over the skull's face with a pointed beak, split by the
# eye slit into a lower plate (with the breaths) and a brow plate.
VISOR = K.Profile([
    # The art's armet: a sharp beak that juts furthest just under the eye
    # slit and runs back to the chin; above the slit the brow plate keeps the
    # point and tucks into the skull.
    (1.575, 0.110, 0.135, 0.12, 0.0, 1.60, 2.2),
    (1.610, 0.118, 0.160, 0.13, 0.0, 1.25, 2.2),
    (1.650, 0.122, 0.186, 0.135, 0.0, 1.05, 2.2),
    (1.690, 0.123, 0.200, 0.137, 0.0, 1.00, 2.2),
    (1.720, 0.123, 0.186, 0.14, 0.0, 1.12, 2.2),
    (1.750, 0.121, 0.160, 0.14, 0.0, 1.40, 2.2),
    (1.785, 0.110, 0.128, 0.135, 0.0, 1.85, 2.2),
])
VISOR_ARC = 1.52
VISOR_LOW = (1.578, SLIT_Z - SLIT_H / 2)
VISOR_BROW = (SLIT_Z + SLIT_H / 2, 1.785)
PANEL_ARC = 0.85                 # the etched arch on the brow plate


def panel_top(phi):
    return 1.772 - 0.038 * (abs(phi) / PANEL_ARC) ** 1.6

# Rides `neck_01`: two lames, a collar over the traps.
GORGET = K.Profile([
    # A collar: wide enough for the traps, tight at the front so the
    # breastplate's top edge (about z 1.47) slips under it.
    (1.468, 0.188, 0.150, 0.155, 0.030, 2.6, 2.6),
    (1.495, 0.172, 0.138, 0.152, 0.026, 2.4, 2.4),
    (1.535, 0.142, 0.122, 0.142, 0.020, 2.1, 2.3),
    (1.588, 0.093, 0.104, 0.104, 0.016, 2.0, 2.2),
])
LAMES = [(1.526, 1.588, 0.000), (1.470, 1.536, 0.004)]


def comb(col, material):
    """A raised fin from the brow over the top to the nape (the art's comb):
    tallest over the crown."""
    line = [HELM.point(h, 0.0, -0.001) for h in HELM.heights(VISOR_BROW[1] - 0.006, 1.854, 9)]
    line.append(Vector((0, 0, HELM_TOP - 0.001)))
    line += [HELM.point(h, math.pi, -0.001) for h in HELM.heights(1.854, 1.62, 12)][1:]
    centre = Vector((0.0, 0.0, 1.69))
    normals, heights = [], []
    for i, p in enumerate(line):
        a, b = line[max(i - 1, 0)], line[min(i + 1, len(line) - 1)]
        t = (b - a).normalized()
        n = Vector((0.0, -t.z, t.y))          # perpendicular in the y-z plane
        if n.dot(p - centre) < 0:
            n = -n
        normals.append(n)
        u = i / (len(line) - 1)
        heights.append(0.004 + 0.018 * math.sin(math.pi * min(1.0, u * 1.4)) ** 0.7)
    return K.fin("Comb", line, normals, heights, 0.008, col, material)


def plume_parts(col, gilt, material, strands=44, seed=3):
    """A horsehair plume from a gilt socket at the crown, falling back and
    to the left, as in the art."""
    import random
    rnd = random.Random(seed)
    root = Vector((0.0, 0.035, HELM_TOP + 0.002))
    out = [K.cylinder("PlumeSocket", root, 0.012, 0.022, col, verts=12, material=gilt,
                      rotation=(-0.5, 0, 0))]
    for k in range(strands):
        # Each strand rises out of the socket, arcs back clear of the skull
        # and falls, fanning out (mostly to the left, +x) as it goes.
        side = rnd.uniform(-0.5, 1.0)
        reach = rnd.uniform(0.6, 1.0)
        lift = rnd.uniform(0.03, 0.06)
        start = Vector((rnd.uniform(-0.006, 0.006), rnd.uniform(-0.006, 0.006), 0.0))
        pts, radii = [], []
        for i in range(12):
            u = i / 11
            back = 0.2 * reach * math.sin(u * math.pi * 0.6) + 0.02 * u
            drop = 0.34 * reach * u ** 1.8
            sway = 0.09 * side * u ** 1.2 + 0.01 * math.sin(u * 6 + k)
            pts.append(root + start * (1 + 4 * u) + Vector((sway, back,
                                                            lift * math.sin(u * math.pi * 0.9) - drop)))
            radii.append(1.0 - 0.8 * u)
        out.append(K.tube("Plume", pts, rnd.uniform(0.003, 0.0045), col, material, sides=4,
                          radii=radii))
    return out


def build():
    K.ensure_mannequin()
    col = K.collection("Helm")
    K.clear_collection(col)
    steel, gilt, void = K.mat("Steel"), K.mat("Gilt"), K.mat("Void")
    etched, plume = K.mat("Etched"), K.mat("Plume")

    # Skull and visor: one shell, dark inside, then the slit and the breaths.
    top = HELM.st[-1][0]
    phis = [2 * math.pi * i / SEG for i in range(SEG)]
    rings = [[HELM.point(helm_low(p) + (top - helm_low(p)) * t / 27, p) for p in phis]
             for t in range(28)]
    shell = K.loft("Helm", rings, col, steel, cap_top=Vector((0, 0, HELM_TOP)))
    shell.data.materials.append(void)
    sol = K.solidify(shell, 0.003)
    sol.material_offset = 1
    sol.material_offset_rim = 0
    K.apply_all(shell)
    cutters = [K.box("slit", (0, -0.14, SLIT_Z), (2 * SLIT_W, 0.16, SLIT_H), col)]
    for z in (1.612, 1.632, 1.652):
        for x in (0.028, 0.044, 0.060):
            for sx in (-1, 1):
                cutters.append(K.cylinder("breath", (sx * x, -0.12, z), 0.0042, 0.12, col,
                                          rotation=(math.pi / 2, 0, 0), verts=8))
    K.cut(shell, cutters)

    parts = [shell]
    # The visor plates, then the same breaths through the lower one.
    for name, (h0, h1), rows, m in (("VisorLow", VISOR_LOW, 12, steel),
                                    ("VisorBrow", VISOR_BROW, 8, steel)):
        rings = [K.ring(VISOR, h, 40, 0.0, -VISOR_ARC, VISOR_ARC) for h in VISOR.heights(h0, h1, rows)]
        plate = K.loft(name, rings, col, m, closed=False)
        plate.data.materials.append(void)
        sol = K.solidify(plate, 0.003)
        sol.material_offset = 1
        sol.material_offset_rim = 0
        K.apply_all(plate)
        parts.append(plate)
    K.cut(parts[1], [K.cylinder("breath", (sx * x, -0.13, z), 0.0042, 0.12, col,
                                rotation=(math.pi / 2, 0, 0), verts=8)
                     for z in (1.612, 1.632, 1.652) for x in (0.028, 0.044, 0.060)
                     for sx in (-1, 1)])
    # The etched brow plate keeps gilt rims along the slit and its top; the
    # lower plate a rolled rim and a keel down the prow.
    parts.append(K.tube("BrowRim", K.ring(VISOR, VISOR_BROW[0] + 0.002, 40, 0.0008, -VISOR_ARC,
                                          VISOR_ARC), 0.0028, col, gilt, sides=6))
    parts.append(K.sheet("BrowPanel", VISOR, VISOR_BROW[0] + 0.004, panel_top, col, etched,
                         offset=0.0012, seg=32, rows=6, phi0=-PANEL_ARC, phi1=PANEL_ARC,
                         thickness=0.0015))
    parts += K.edge("BrowPanelRim", VISOR, lambda p: panel_top(p) - 0.001, col, gilt, seg=32,
                    radius=0.0026, offset=0.0016, phi0=-PANEL_ARC, phi1=PANEL_ARC)
    parts.append(K.tube("VisorRim", K.ring(VISOR, VISOR_LOW[0] + 0.002, 40, 0.0005, -VISOR_ARC,
                                           VISOR_ARC), 0.0035, col, gilt, sides=6))
    parts.append(K.tube("Keel", [VISOR.point(h, 0.0, 0.0) for h in
                                 VISOR.heights(VISOR_LOW[0] + 0.004, VISOR_LOW[1] - 0.002, 8)],
                        0.0042, col, steel, sides=6))
    parts += K.edge("Rim", HELM, lambda p: helm_low(p) + 0.003, col, gilt, radius=0.004,
                    seg=SEG)
    parts.append(comb(col, steel))
    parts += plume_parts(col, gilt, plume)
    # Visor pivots.
    for sx in (-1, 1):
        p = VISOR.point(SLIT_Z, sx * VISOR_ARC, 0.003)
        parts.append(K.cylinder("Pivot", p, 0.016, 0.008, col, rotation=(0, math.pi / 2, 0),
                                verts=16, material=gilt))
    helm = K.join("Helm", parts)

    # Gorget lames, each with a rolled gilt rim at its lower edge.
    lames = []
    for i, (h0, h1, off) in enumerate(LAMES):
        rings = [K.ring(GORGET, h, SEG, off) for h in GORGET.heights(h0, h1, 6)]
        lame = K.loft("Lame%d" % i, rings, col, steel)
        K.solidify(lame, 0.0025)
        lames.append(lame)
        lames.append(K.tube("LameRim%d" % i, K.ring(GORGET, h0 + 0.002, SEG, off + 0.0005),
                            0.0035, col, gilt, closed=True, sides=6))
    gorget = K.join("Gorget", lames)

    for ob in (helm, gorget):
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions])
    return helm, gorget


if __name__ == "__main__":
    build()
