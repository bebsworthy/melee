# The knight's legs (left built, right mirrored): a cuisse (thigh), a poleyn
# with a fan (calf, at the knee), a closed greave (calf) and sabaton lames
# (foot, then ball for the toe). Nothing goes under the sole.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_legs.py

import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import armor_kit as K  # noqa: E402

importlib.reload(K)

LEG_X = 0.089  # thigh_l / calf_l / foot_l axis
OUT = math.pi / 2  # phi of the outer side (+x) on the left leg

# Front and outer side of the thigh only: the inner thighs nearly touch.
CUISSE = K.Profile([
    # h      a      f      b      y0      nf   nb
    (0.575, 0.072, 0.088, 0.070, -0.004, 2.0, 2.0),
    (0.700, 0.088, 0.104, 0.085, -0.004, 2.0, 2.0),
    (0.820, 0.095, 0.118, 0.095, -0.004, 2.0, 2.0),
    (0.870, 0.098, 0.122, 0.100, -0.004, 2.0, 2.0),
], x0=LEG_X)
CUISSE_H = (0.585, 0.860)
CUISSE_ARC = (-1.0, 1.95)

POLEYN = K.Profile([
    # A rounder cup, standing proud over the kneecap.
    (0.465, 0.070, 0.088, 0.06, 0.000, 2.0, 2.0),
    (0.510, 0.080, 0.106, 0.06, -0.002, 1.9, 2.0),
    (0.540, 0.082, 0.112, 0.06, -0.002, 1.8, 2.0),
    (0.570, 0.080, 0.106, 0.06, -0.002, 1.9, 2.0),
    (0.605, 0.075, 0.097, 0.06, -0.002, 2.0, 2.0),
], x0=LEG_X)
POLEYN_H = (0.470, 0.600)
POLEYN_ARC = (-1.35, 1.35)
FAN = K.Profile([
    # The wing on the outer knee: a shell, as on the couters.
    (0.478, 0.082, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.510, 0.118, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.535, 0.130, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.560, 0.118, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.592, 0.082, 0.09, 0.06, 0.0, 2.0, 2.0),
], x0=LEG_X)
FAN_H, FAN_ARC = (0.482, 0.588), 0.6

# Calf: shin in front, a deep calf behind, so the centre moves back.
GREAVE = K.Profile([
    (0.120, 0.055, 0.066, 0.066, 0.041, 1.7, 2.0),
    (0.210, 0.062, 0.066, 0.066, 0.053, 1.7, 2.0),
    (0.318, 0.075, 0.078, 0.078, 0.053, 1.7, 2.0),
    (0.370, 0.086, 0.085, 0.085, 0.047, 1.7, 2.0),
    (0.425, 0.088, 0.082, 0.082, 0.030, 1.7, 2.0),
    (0.480, 0.085, 0.090, 0.085, 0.010, 1.8, 2.0),
], x0=LEG_X)
GREAVE_LOW = 0.112
GREAVE_FRONT, GREAVE_BACK = 0.478, 0.425  # the top dips behind the knee


def greave_top(phi):
    k = (1.0 + math.cos(phi)) / 2.0  # 1 at the front, 0 behind
    return GREAVE_BACK + (GREAVE_FRONT - GREAVE_BACK) * k


# Sabaton: h runs forward (-y) along the foot, f is the height of its top.
# At the sides (phi = +-pi/2) it stops 12 mm above the sole.
FOOT = K.Profile([
    (-0.030, 0.056, 0.126, 0.0, -0.012, 2.0, 2.0),
    (0.040, 0.058, 0.083, 0.0, -0.012, 2.0, 2.0),
    (0.100, 0.067, 0.058, 0.0, -0.012, 2.0, 2.0),
    (0.160, 0.068, 0.042, 0.0, -0.012, 2.2, 2.0),
    (0.215, 0.052, 0.032, 0.0, -0.012, 2.0, 2.0),
    (0.255, 0.030, 0.024, 0.0, -0.012, 1.8, 2.0),
    (0.282, 0.010, 0.015, 0.0, -0.012, 1.6, 2.0),
    (0.296, 0.002, 0.009, 0.0, -0.012, 1.6, 2.0),  # a pointed, closed toe
], origin=(LEG_X, 0.0, 0.0), axis=(0, -1, 0), side=(1, 0, 0), front=(0, 0, 1))
FOOT_ARC = (-math.pi / 2, math.pi / 2)
# The art's sabatons: many narrow lames, then a long pointed toe cap.
SABATON = [(-0.030, 0.030, 0.000), (0.020, 0.054, 0.002), (0.046, 0.080, 0.004),
           (0.072, 0.106, 0.006)]  # foot_l
TOE = [(0.098, 0.130, 0.008), (0.122, 0.154, 0.010), (0.146, 0.294, 0.012)]  # ball_l
STRAPS = [0.640, 0.725, 0.810]  # leather straps round the back of the thigh


def buckle_on(profile, h, phi, off, col, material, w=0.024, ht=0.026, r=0.0028):
    """A small frame buckle lying on a profile (the straps')."""
    from mathutils import Vector
    c = profile.point(h, phi, off)
    t = (profile.point(h, phi + 0.01, off) - profile.point(h, phi - 0.01, off)).normalized()
    up = profile.axis
    up = (up - t * up.dot(t)).normalized()
    hw, hh = w / 2 - r, ht / 2 - r
    loop = []
    for i, (sx, sy) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        side = c + t * (sx * (hw + r)) + up * (sy * hh)
        top = c + t * (sx * hw) + up * (sy * (hh + r))
        loop += [side, top] if i % 2 == 0 else [top, side]
    return [K.tube("StrapBuckle", loop, r, col, material, closed=True, sides=6)]


def build():
    K.ensure_mannequin()
    col = K.collection("Legs")
    K.clear_collection(col)
    steel, gilt, void = K.mat("Steel"), K.mat("Gilt"), K.mat("Void")
    leather = K.mat("Leather")
    pieces = []

    # Cuisse: front and outer plate with a keel and a gilt lower rim.
    parts = [K.sheet("Cuisse", CUISSE, CUISSE_H[0], CUISSE_H[1], col, steel, seg=28, rows=12,
                     phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1], inner=void)]
    parts += K.edge("CuisseRim", CUISSE, CUISSE_H[0] + 0.002, col, gilt, seg=28,
                    phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1])
    pts = [CUISSE.point(h, 0.0, 0.0) for h in CUISSE.heights(CUISSE_H[0] + 0.01, CUISSE_H[1], 8)]
    parts.append(K.tube("CuisseKeel", pts, 0.0045, col, steel, sides=4))
    # Gilt top edge with a row of rivets under it, as in the art.
    parts += K.edge("CuisseTop", CUISSE, CUISSE_H[1] - 0.003, col, gilt, seg=28, radius=0.003,
                    phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1])
    spots = []
    for i in range(9):
        phi = CUISSE_ARC[0] + 0.12 + (CUISSE_ARC[1] - CUISSE_ARC[0] - 0.24) * i / 8
        p = CUISSE.point(CUISSE_H[1] - 0.016, phi, 0.0)
        spots.append((p, CUISSE.point(CUISSE_H[1] - 0.016, phi, 0.01) - p))
    parts.append(K.rivets("CuisseRivets", spots, 0.0045, col, steel))
    # Straps round the back, each with a buckle on the outer side.
    back0, back1 = CUISSE_ARC[1] - 0.05, 2 * math.pi + CUISSE_ARC[0] + 0.05
    for i, h in enumerate(STRAPS):
        parts.append(K.sheet("Strap%d" % i, CUISSE, h - 0.011, h + 0.011, col, leather,
                             offset=0.004, seg=20, rows=2, phi0=back0, phi1=back1,
                             thickness=0.003))
        parts += buckle_on(CUISSE, h, back0 + 0.28, 0.008, col, gilt)
    pieces.append(K.join("Cuisse_l", parts))

    # Poleyn: a cup over the knee, gilt rims, a fan on the outside.
    parts = [K.sheet("Poleyn", POLEYN, POLEYN_H[0], POLEYN_H[1], col, steel, seg=28, rows=10,
                     phi0=POLEYN_ARC[0], phi1=POLEYN_ARC[1], inner=void)]
    for h in (POLEYN_H[0] + 0.002, POLEYN_H[1] - 0.002):
        parts += K.edge("PoleynRim", POLEYN, h, col, gilt, seg=28, phi0=POLEYN_ARC[0],
                        phi1=POLEYN_ARC[1])
    parts.append(K.sheet("Fan", FAN, FAN_H[0], FAN_H[1], col, steel, seg=14, rows=12,
                         phi0=OUT - FAN_ARC, phi1=OUT + FAN_ARC, inner=void))
    rim = [FAN.point(h, OUT - FAN_ARC, 0.002) for h in FAN.heights(FAN_H[0], FAN_H[1], 10)]
    rim += [FAN.point(FAN_H[1], OUT - FAN_ARC + 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 10)]
    rim += [FAN.point(h, OUT + FAN_ARC, 0.002) for h in FAN.heights(FAN_H[1], FAN_H[0], 10)][1:]
    rim += [FAN.point(FAN_H[0], OUT + FAN_ARC - 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 9)]
    parts.append(K.tube("FanRim", rim, 0.003, col, gilt, closed=True, sides=6))
    pts = [FAN.point(h, OUT, 0.001) for h in FAN.heights(FAN_H[0] + 0.006, FAN_H[1] - 0.006, 8)]
    parts.append(K.tube("FanRidge", pts, 0.004, col, steel, sides=4))
    pieces.append(K.join("Poleyn_l", parts))

    # Greave: closed round the calf, its top lower behind the knee.
    parts = [K.sheet("Greave", GREAVE, GREAVE_LOW, greave_top, col, steel, seg=40, rows=16,
                     inner=void)]
    parts += K.edge("GreaveRim", GREAVE, lambda p: greave_top(p) - 0.003, col, gilt, seg=40)
    parts += K.edge("GreaveFoot", GREAVE, GREAVE_LOW + 0.003, col, gilt, seg=40)
    pts = [GREAVE.point(h, 0.0, 0.0) for h in GREAVE.heights(GREAVE_LOW + 0.01,
                                                           GREAVE_FRONT - 0.008, 12)]
    parts.append(K.tube("GreaveKeel", pts, 0.004, col, steel, sides=4))
    pieces.append(K.join("Greave_l", parts))

    # Sabaton: lames over the instep (foot), then the toe (ball).
    for name, lames in (("Sabaton_l", SABATON), ("Toe_l", TOE)):
        parts = []
        for i, (h0, h1, off) in enumerate(lames):
            parts.append(K.sheet("%s%d" % (name, i), FOOT, h0, h1, col, steel, offset=off,
                                 seg=20, rows=5, phi0=FOOT_ARC[0], phi1=FOOT_ARC[1],
                                 inner=void, thickness=0.0025))
            parts += K.edge("%sRim%d" % (name, i), FOOT, h1 - 0.002, col, gilt, seg=20,
                            radius=0.0025, offset=off + 0.0005, phi0=FOOT_ARC[0],
                            phi1=FOOT_ARC[1])
        pieces.append(K.join(name, parts))

    for ob in pieces:
        r = K.mirror_x(ob, ob.name[:-2] + "_r")
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions], "+", r.name)


if __name__ == "__main__":
    build()
