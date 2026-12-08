# The knight's chest, after the inspiration's chest sheet:
#   rigid: a barrel breastplate with a keel, an etched gilt panel and armholes
#          (spine_03), a pointed plackart (spine_02), two faulds, a waist belt
#          and a slanted sword belt (pelvis), two-lame tassets with gilt borders
#          (thigh_l / thigh_r);
#   skinned: a mail skirt and an olive tabard with a torn hem (pelvis + thighs),
#          a tattered red cape (spine_03 -> pelvis).
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_chest.py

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

# Torso (bind pose): chest x +-0.177, y -0.129..0.163 (z 1.25..1.46);
# waist x +-0.125, y -0.124..0.09 (z 1.1..1.22); hips x +-0.137 (z 1.0).
# The breastplate stands 3-4 cm proud of the chest: the art's barrel chest.
CUIRASS = K.Profile([
    # h      a      f      b      y0      nf    nb
    (1.100, 0.145, 0.128, 0.118, -0.020, 1.80, 2.4),
    (1.180, 0.146, 0.130, 0.120, -0.018, 1.80, 2.4),
    (1.240, 0.160, 0.146, 0.128, -0.010, 1.90, 2.4),
    (1.300, 0.186, 0.170, 0.152, 0.006, 2.00, 2.4),
    (1.360, 0.200, 0.180, 0.162, 0.018, 2.00, 2.4),
    (1.420, 0.203, 0.170, 0.162, 0.026, 2.00, 2.4),
    (1.458, 0.196, 0.150, 0.152, 0.032, 2.10, 2.4),
])
BREAST = (1.188, 1.456)          # spine_03
PLACKART_LOW = 1.098             # spine_02
PLACKART_SIDE, PLACKART_PEAK = 1.205, 1.290
NECK_HALF = 0.122                # the top edge left between the armholes
PANEL_ARC = 0.82                 # the etched panel over the upper chest
PANEL_TOP, PANEL_SIDE, PANEL_TIP = 1.446, 1.400, 1.322

FAULD = K.Profile([
    (0.990, 0.170, 0.152, 0.146, -0.004, 2.2, 2.4),
    (1.040, 0.162, 0.142, 0.138, -0.006, 2.1, 2.4),
    (1.100, 0.153, 0.134, 0.128, -0.016, 1.9, 2.4),
    (1.140, 0.150, 0.132, 0.122, -0.019, 1.8, 2.4),
])
FAULDS = [(1.045, 1.104, 0.000), (0.995, 1.056, 0.004)]
BELT = (1.090, 1.132)


def buckle(name, profile, h, phi, off, w, ht, col, material, r=0.0045):
    """A rectangular frame buckle with its tongue, lying on the profile's
    surface (a plain box reads as all edge wear in the shader)."""
    from mathutils import Vector
    c = profile.point(h, phi, off)
    t = (profile.point(h, phi + 0.01, off) - profile.point(h, phi - 0.01, off)).normalized()
    up = Vector((0.0, 0.0, 1.0))
    up = (up - t * up.dot(t)).normalized()
    hw, hh = w / 2 - r, ht / 2 - r
    loop = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        side = c + t * (sx * (hw + r)) + up * (sy * hh)   # chamfered corner
        top = c + t * (sx * hw) + up * (sy * (hh + r))
        loop += [side, top] if i % 2 == 0 else [top, side]
    frame = K.tube(name, loop, r, col, material, closed=True, sides=6)
    tongue = K.tube(name + "Tongue", [c - up * hh, c + up * (hh * 0.6)], r * 0.7, col,
                    material, sides=6)
    return [frame, tongue]


def sword_belt(phi):
    return 1.030 + 0.032 * math.sin(phi)  # high on the left hip, low on the right


# Left tasset around thigh_l (x 0.089): big squarish plates, front and outside.
TASSET = K.Profile([
    (0.770, 0.112, 0.128, 0.10, -0.006, 2.4, 2.0),
    (0.900, 0.118, 0.134, 0.10, -0.008, 2.4, 2.0),
    (0.995, 0.126, 0.146, 0.10, -0.010, 2.4, 2.0),
], x0=0.089)
TASSET_ARC = (-0.42, 1.28)
TASSETS = [(0.880, 0.990, 0.014), (0.775, 0.893, 0.019)]   # over the mail and tabard

# Round the hips and both thighs; the cloth hangs from under the faulds.
SKIRT = K.Profile([
    (0.480, 0.210, 0.160, 0.160, -0.004, 2.8, 2.8),
    (0.600, 0.205, 0.158, 0.158, -0.004, 2.8, 2.8),
    (0.780, 0.200, 0.156, 0.156, -0.004, 2.8, 2.8),
    (0.850, 0.195, 0.154, 0.152, -0.004, 2.8, 2.8),
    (0.980, 0.172, 0.150, 0.145, -0.004, 2.4, 2.6),
    (1.060, 0.158, 0.138, 0.135, -0.004, 2.2, 2.4),
])
MAIL_TOP = 1.06
TABARD_TOP = 1.07
TABARD_FRONT = 0.85              # half arc of the front panel (rad)
TABARD_BACK = 0.95
TABARD_SPLIT = 0.03              # half the gap between a panel's two flaps

CAPE = K.Profile([
    # Gathered under the mantle between the pauldrons, narrow behind the arms
    # down to the hands, then flaring to the hem.
    (0.380, 0.330, 0.16, 0.330, 0.040, 2.0, 2.0),
    (0.700, 0.290, 0.17, 0.290, 0.030, 2.0, 2.0),
    (1.050, 0.236, 0.16, 0.232, 0.010, 2.0, 2.1),
    (1.250, 0.200, 0.15, 0.200, 0.022, 2.0, 2.2),
    (1.380, 0.100, 0.14, 0.190, 0.028, 2.0, 2.2),   # gathered between the pauldrons
    (1.500, 0.072, 0.12, 0.175, 0.032, 2.0, 2.2),
])
CAPE_ARC = 1.22                  # either side of straight back
CAPE_TOP = 1.500

# The mantle: a red cowl over the shoulder tops and down the back over the
# cape's top, open at the front so the gorget and the etched chest show.
MANTLE = K.Profile([
    (1.330, 0.262, 0.200, 0.222, 0.020, 2.2, 2.2),
    (1.420, 0.244, 0.188, 0.208, 0.022, 2.2, 2.2),
    (1.500, 0.214, 0.176, 0.190, 0.024, 2.1, 2.2),
    (1.550, 0.186, 0.166, 0.176, 0.022, 2.0, 2.1),
    (1.578, 0.178, 0.160, 0.170, 0.020, 2.0, 2.1),   # the rolled cowl
    (1.600, 0.150, 0.140, 0.148, 0.018, 2.0, 2.0),
    (1.618, 0.118, 0.114, 0.120, 0.016, 2.0, 2.0),
])
MANTLE_TOP = 1.618
MANTLE_OPEN = 1.2                # the front opening, either side of straight ahead


def mantle_low(phi):
    """Low down the back, high over the shoulders (the pauldrons ride there),
    torn all round."""
    c = math.cos(phi)
    base = 1.570 - 0.17 * abs(c) ** 1.6
    return base + K.tatter(0.035, 0.9)(phi)


def cape_weights(co):
    """Spine down to the pelvis; below the hips the hem follows the thighs a
    little, so a stride swings it instead of passing through it."""
    w = K.along(co.z, [(1.40, "spine_03"), (1.20, "spine_02"), (1.02, "pelvis")])
    d = 0.8 * K._smooth((1.0 - co.z) / 0.5)
    if d > 0.0:
        side = max(-1.0, min(1.0, co.x / 0.12))
        w = {b: v * (1.0 - d) for b, v in w.items()}
        w["thigh_l"] = d * (0.5 + 0.5 * side)
        w["thigh_r"] = d * (0.5 - 0.5 * side)
    return w


def tabard_weights(co):
    """Pelvis at the belt, then each flap mostly on its own thigh (wholly, it
    swings out like a plate)."""
    d = 0.7 * K._smooth((1.04 - co.z) / 0.2)
    b = "thigh_l" if co.x > 0 else "thigh_r"
    return {"pelvis": 1.0 - d, b: d}


def mantle_weights(co):
    """Neck and spine, with the shoulder parts riding the clavicles (as the
    pauldrons do), so a raised arm lifts them instead of pushing through."""
    w = K.along(co.z, [(1.59, "neck_01"), (1.53, "spine_03")])
    c = 0.7 * K._smooth((abs(co.x) - 0.09) / 0.08)
    if c > 0.0:
        w = {b: v * (1.0 - c) for b, v in w.items()}
        w["clavicle_l" if co.x > 0 else "clavicle_r"] = c
    return w


def _peak(phi, arc):
    return max(0.0, 1.0 - abs(math.atan2(math.sin(phi), math.cos(phi))) / arc)


def plackart_top(phi):
    return PLACKART_SIDE + (PLACKART_PEAK - PLACKART_SIDE) * _peak(phi, 1.15)


def panel_low(phi):
    return PANEL_SIDE - (PANEL_SIDE - PANEL_TIP) * _peak(phi, PANEL_ARC) ** 1.4


def build():
    arm = K.ensure_mannequin()
    col = K.collection("Chest")
    K.clear_collection(col)
    steel, gilt, void = K.mat("Steel"), K.mat("Gilt"), K.mat("Void")
    leather, mail = K.mat("Leather"), K.mat("Mail")
    tabard, cloth = K.mat("Tabard"), K.mat("Cloth")
    out = []

    # Breastplate and backplate as one shell, then the armholes.
    breast = K.sheet("Breastplate", CUIRASS, BREAST[0], BREAST[1], col, steel, seg=64, rows=16,
                     inner=void)
    holes = []
    for sx in (-1, 1):
        c = K.cylinder("armhole", (sx * 0.240, 0.025, 1.480), 0.092, 0.18, col,
                       rotation=(0, math.pi / 2, 0), verts=32)
        c.scale = (1.0, 1.15, 1.0)
        holes.append(c)
    K.cut(breast, holes)
    parts = [breast]
    # The etched panel over the upper chest, pointed down at the middle.
    parts.append(K.sheet("Panel", CUIRASS, panel_low, PANEL_TOP, col, K.mat("Etched"), offset=0.0012,
                         seg=40, rows=8, phi0=-PANEL_ARC, phi1=PANEL_ARC, thickness=0.0015))
    parts += K.edge("PanelRim", CUIRASS, lambda p: panel_low(p) + 0.002, col, gilt, seg=40,
                    radius=0.003, offset=0.002, phi0=-PANEL_ARC, phi1=PANEL_ARC)
    keel = [CUIRASS.point(h, 0.0, 0.002)
            for h in CUIRASS.heights(PLACKART_PEAK - 0.02, BREAST[1] - 0.01, 12)]
    parts.append(K.tube("Keel", keel, 0.0055, col, steel, sides=4))
    parts += K.edge("NeckRim", CUIRASS, BREAST[1] - 0.003, col, gilt, seg=96, offset=0.0005,
                    keep=lambda p: abs(p.x) < NECK_HALF)
    out.append(K.join("Breastplate", parts))

    # Plackart: over the breastplate's lower half, pointed at the front.
    plack = K.sheet("Plackart", CUIRASS, PLACKART_LOW, plackart_top, col, steel, offset=0.006,
                    seg=64, rows=8, inner=void)
    rim = K.edge("PlackartRim", CUIRASS, lambda p: plackart_top(p) - 0.003, col, gilt, seg=96,
                 offset=0.0065)
    out.append(K.join("Plackart", [plack] + rim))

    # Faulds, the waist belt and the slanted sword belt, with buckles.
    parts = []
    for i, (h0, h1, off) in enumerate(FAULDS):
        parts.append(K.sheet("Fauld%d" % i, FAULD, h0, h1, col, steel, offset=off, seg=56,
                             rows=5, inner=void, thickness=0.0025))
        parts += K.edge("FauldRim%d" % i, FAULD, h0 + 0.002, col, gilt, seg=56,
                        offset=off + 0.0005)
    parts.append(K.sheet("Belt", FAULD, BELT[0], BELT[1], col, leather, offset=0.008, seg=56,
                         rows=3, thickness=0.004))
    parts.append(K.sheet("SwordBelt", FAULD, sword_belt, lambda p: sword_belt(p) + 0.028, col,
                         leather, offset=0.014, seg=56, rows=3, thickness=0.004))
    for name, h, phi, off, size in (("Buckle", sum(BELT) / 2, 0.0, 0.014, (0.052, 0.01, 0.05)),
                                    ("Buckle2", sword_belt(0.35) + 0.014, 0.35, 0.02,
                                     (0.04, 0.01, 0.036))):
        parts += buckle(name, FAULD, h, phi, off, size[0], size[2], col, gilt)
    out.append(K.join("Faulds", parts))

    # Tassets: two big lames with gilt all round, left built, right mirrored.
    parts = []
    for i, (h0, h1, off) in enumerate(TASSETS):
        parts.append(K.sheet("Tasset%d" % i, TASSET, h0, h1, col, steel, offset=off, seg=20,
                             rows=6, phi0=TASSET_ARC[0], phi1=TASSET_ARC[1], inner=void,
                             thickness=0.003))
        parts += K.edge("TassetRim%d" % i, TASSET, h0 + 0.003, col, gilt, seg=20, radius=0.004,
                        offset=off + 0.0005, phi0=TASSET_ARC[0], phi1=TASSET_ARC[1])
        for phi in TASSET_ARC:
            pts = [TASSET.point(h, phi, off + 0.0005) for h in TASSET.heights(h0 + 0.003, h1, 6)]
            parts.append(K.tube("TassetSide", pts, 0.004, col, gilt, sides=6))
    tasset_l = K.join("Tasset_l", parts)
    out += [tasset_l, K.mirror_x(tasset_l, "Tasset_r")]

    # Mail skirt (pointed hem) and the tabard (front and back panels, torn).
    skirt = K.sheet("MailSkirt", SKIRT, K.tatter(0.03, 0.0, 0.83), MAIL_TOP, col, mail,
                    offset=0.009, seg=72, rows=10, thickness=0.004)
    K.skin_weights(skirt, arm, K.skirt_weights(1.0, 0.75))
    out.append(skirt)
    # Each panel is two flaps, one per thigh (the art's split front), so a
    # stride parts them instead of pushing a knee through the cloth.
    for name, centre, half, low, seed in (("TabardFront", 0.0, TABARD_FRONT, 0.54, 0.7),
                                          ("TabardBack", math.pi, TABARD_BACK, 0.50, 2.1)):
        hem = K.tatter(0.10, seed, low)
        flaps = []
        for i, (p0, p1) in enumerate(((centre + TABARD_SPLIT, centre + half),
                                      (centre - half, centre - TABARD_SPLIT))):
            t = K.sheet("%s%d" % (name, i), SKIRT, hem, TABARD_TOP, col, tabard, offset=0.0, seg=24,
                        rows=14, phi0=p0, phi1=p1, thickness=0.003)
            flaps.append(t)
        t = K.join(name, flaps)
        K.skin_weights(t, arm, tabard_weights)
        out.append(t)

    # The cape: behind the shoulders down to the calves, its hem in tatters.
    cape = K.sheet("Cape", CAPE, K.tatter(0.13, 1.3, 0.36), CAPE_TOP, col, cloth, seg=96,
                   rows=30, phi0=math.pi - CAPE_ARC, phi1=math.pi + CAPE_ARC, thickness=0.003)
    # Folds that open toward the hem.
    K.ripple(cape, CAPE, lambda h: 0.004 + 0.034 * max(0.0, min(1.0, (1.42 - h) / 0.9)), 9.0, 0.6)
    K.skin_weights(cape, arm, cape_weights)
    out.append(cape)

    # The mantle over the shoulders and the cape's top, a gilt brooch
    # clasping it at the front of the left shoulder.
    mantle = K.sheet("Mantle", MANTLE, mantle_low, MANTLE_TOP, col, cloth, seg=72, rows=12,
                     phi0=MANTLE_OPEN, phi1=2 * math.pi - MANTLE_OPEN, thickness=0.004)
    K.ripple(mantle, MANTLE, lambda h: 0.004 + 0.014 * max(0.0, min(1.0, (1.60 - h) / 0.2)),
             11.0, 2.2)
    K.skin_weights(mantle, arm, mantle_weights)
    out.append(mantle)
    phi = MANTLE_OPEN + 0.06
    c = MANTLE.point(1.575, phi, 0.020)
    n = (MANTLE.point(1.575, phi, 0.03) - c).normalized()
    u = n.cross(Vector((0.0, 0.0, 1.0))).normalized()
    v = n.cross(u)
    ring_pts = [c + (u * math.cos(t) + v * math.sin(t)) * 0.017
                for t in (2 * math.pi * i / 20 for i in range(20))]
    brooch = [K.tube("BroochRim", ring_pts, 0.0045, col, gilt, closed=True, sides=6),
              K.rivets("BroochBoss", [(c, n)], 0.011, col, gilt, sides=12)]
    out.append(K.join("Brooch", brooch))
    for ob in out:
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions])


if __name__ == "__main__":
    build()
