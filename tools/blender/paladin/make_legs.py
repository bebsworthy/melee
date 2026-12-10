# The paladin's legs (left built, right mirrored): engraved cuisses with a
# pointed top, knee cops with a teal gem and side wings, engraved greaves and
# pointed sabatons, all gold.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/make_legs.py

import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import paladin_kit as PK  # noqa: E402

importlib.reload(PK)
K = PK.K

LEG_X = 0.089
OUT = math.pi / 2

CUISSE = K.Profile([
    # h      a      f      b      y0      nf   nb
    (0.575, 0.072, 0.088, 0.070, -0.004, 2.0, 2.0),
    (0.700, 0.088, 0.104, 0.085, -0.004, 2.0, 2.0),
    (0.820, 0.095, 0.118, 0.095, -0.004, 2.0, 2.0),
    (0.880, 0.098, 0.122, 0.100, -0.004, 2.0, 2.0),
], x0=LEG_X)
CUISSE_H = (0.585, 0.800)
CUISSE_ARC = (-1.0, 1.95)
CUISSE_PEAK = 0.875              # the pointed top over the front of the thigh


def cuisse_top(phi):
    k = max(0.0, 1.0 - abs(math.atan2(math.sin(phi - 0.45), math.cos(phi - 0.45))) / 1.0)
    return CUISSE_H[1] + (CUISSE_PEAK - CUISSE_H[1]) * k ** 1.6


POLEYN = K.Profile([
    (0.465, 0.070, 0.088, 0.06, 0.000, 2.0, 2.0),
    (0.510, 0.080, 0.106, 0.06, -0.002, 1.9, 2.0),
    (0.540, 0.082, 0.112, 0.06, -0.002, 1.8, 2.0),
    (0.570, 0.080, 0.106, 0.06, -0.002, 1.9, 2.0),
    (0.605, 0.075, 0.097, 0.06, -0.002, 2.0, 2.0),
], x0=LEG_X)
POLEYN_H = (0.470, 0.600)
POLEYN_ARC = (-1.35, 1.35)
FAN = K.Profile([
    (0.478, 0.082, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.510, 0.120, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.535, 0.132, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.560, 0.120, 0.09, 0.06, 0.0, 2.0, 2.0),
    (0.592, 0.082, 0.09, 0.06, 0.0, 2.0, 2.0),
], x0=LEG_X)
FAN_H, FAN_ARC = (0.482, 0.588), 0.6

GREAVE = K.Profile([
    (0.120, 0.055, 0.066, 0.066, 0.041, 1.7, 2.0),
    (0.210, 0.062, 0.066, 0.066, 0.053, 1.7, 2.0),
    (0.318, 0.075, 0.078, 0.078, 0.053, 1.7, 2.0),
    (0.370, 0.086, 0.085, 0.085, 0.047, 1.7, 2.0),
    (0.425, 0.088, 0.082, 0.082, 0.030, 1.7, 2.0),
    (0.480, 0.085, 0.090, 0.085, 0.010, 1.8, 2.0),
], x0=LEG_X)
GREAVE_LOW = 0.112
GREAVE_FRONT, GREAVE_BACK = 0.478, 0.425


def greave_top(phi):
    a = abs(math.atan2(math.sin(phi), math.cos(phi)))
    k = max(0.0, 1.0 - a / math.pi)             # linear: a chevron point at the front
    return GREAVE_BACK + (GREAVE_FRONT - GREAVE_BACK) * k ** 0.85


FOOT = K.Profile([
    (-0.030, 0.056, 0.126, 0.0, -0.012, 2.0, 2.0),
    (0.040, 0.058, 0.083, 0.0, -0.012, 2.0, 2.0),
    (0.100, 0.067, 0.058, 0.0, -0.012, 2.0, 2.0),
    (0.160, 0.068, 0.042, 0.0, -0.012, 2.2, 2.0),
    (0.215, 0.052, 0.032, 0.0, -0.012, 2.0, 2.0),
    (0.255, 0.030, 0.024, 0.0, -0.012, 1.8, 2.0),
    (0.282, 0.010, 0.015, 0.0, -0.012, 1.6, 2.0),
    (0.296, 0.002, 0.009, 0.0, -0.012, 1.6, 2.0),
], origin=(LEG_X, 0.0, 0.0), axis=(0, -1, 0), side=(1, 0, 0), front=(0, 0, 1))
FOOT_ARC = (-math.pi / 2, math.pi / 2)
SABATON = [(-0.030, 0.030, 0.000), (0.020, 0.054, 0.002), (0.046, 0.080, 0.004),
           (0.072, 0.106, 0.006)]
TOE = [(0.098, 0.130, 0.008), (0.122, 0.154, 0.010), (0.146, 0.294, 0.012)]
STRAPS = [0.650, 0.760]


def build():
    K.ensure_mannequin()
    col = K.collection("Legs")
    K.clear_collection(col)
    gold, etched, void = PK.mat("Gold"), PK.mat("GoldEtched"), PK.mat("PVoid")
    bright, leather = PK.mat("GoldBright"), PK.mat("PLeather")
    pieces = []

    # Cuisse: engraved, pointed top, leather straps behind.
    parts = [K.sheet("Cuisse", CUISSE, CUISSE_H[0], cuisse_top, col, etched, seg=28, rows=12,
                     phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1], inner=void)]
    parts += K.edge("CuisseRim", CUISSE, CUISSE_H[0] + 0.002, col, bright, seg=28,
                    phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1])
    parts += K.edge("CuisseTop", CUISSE, lambda p: cuisse_top(p) - 0.003, col, bright, seg=28,
                    radius=0.003, phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1])
    keel = [CUISSE.point(h, 0.45, 0.004) for h in
            CUISSE.heights(CUISSE_H[0] + 0.012, CUISSE_PEAK - 0.014, 12)]
    parts.append(K.tube("CuisseKeel", keel, 0.0042, col, gold, sides=4))
    parts += K.edge("CuisseTop2", CUISSE, lambda p: cuisse_top(p) - 0.016, col, bright,
                    seg=28, radius=0.002, phi0=CUISSE_ARC[0], phi1=CUISSE_ARC[1])
    back0, back1 = CUISSE_ARC[1] - 0.05, 2 * math.pi + CUISSE_ARC[0] + 0.05
    for i, h in enumerate(STRAPS):
        parts.append(K.sheet("Strap%d" % i, CUISSE, h - 0.011, h + 0.011, col, leather,
                             offset=0.004, seg=20, rows=2, phi0=back0, phi1=back1,
                             thickness=0.003))
        bc = CUISSE.point(h, CUISSE_ARC[1] - 0.12, 0.008)
        bn = (CUISSE.point(h, CUISSE_ARC[1] - 0.12, 0.03)
              - CUISSE.point(h, CUISSE_ARC[1] - 0.12, 0.0)).normalized()
        parts.append(PK.disc("Buckle%d" % i, bc, bn, 0.009, 0.004, col, bright, verts=12))
    pieces.append(K.join("Cuisse_l", parts))

    # Poleyn: knee cup, teal gem, side wing.
    parts = [K.sheet("Poleyn", POLEYN, POLEYN_H[0], POLEYN_H[1], col, gold, seg=28, rows=10,
                     phi0=POLEYN_ARC[0], phi1=POLEYN_ARC[1], inner=void)]
    for h in (POLEYN_H[0] + 0.002, POLEYN_H[1] - 0.002):
        parts += K.edge("PoleynRim", POLEYN, h, col, bright, seg=28, phi0=POLEYN_ARC[0],
                        phi1=POLEYN_ARC[1])
    # Diamond frame around the knee gem, like the sheet's lozenge plate.
    dia = [(0.596, 0.0), (0.575, 0.34), (0.537, 0.55), (0.499, 0.34),
           (0.476, 0.0), (0.499, -0.34), (0.537, -0.55), (0.575, -0.34)]
    pts = [POLEYN.point(h, p, 0.0045) for h, p in dia]
    parts.append(K.tube("KneeFrame", pts, 0.0035, col, bright, closed=True, sides=6))
    pts2 = [POLEYN.point(0.537 + (h - 0.537) * 0.60, p * 0.60, 0.0035) for h, p in dia]
    parts.append(K.tube("KneeFrame2", pts2, 0.0025, col, bright, closed=True, sides=6))
    c = POLEYN.point(0.537, 0.0, 0.002)
    n = (POLEYN.point(0.537, 0.0, 0.02) - POLEYN.point(0.537, 0.0, 0.0)).normalized()
    up_g = (POLEYN.point(0.56, 0.0, 0.002) - POLEYN.point(0.52, 0.0, 0.002)).normalized()
    parts += PK.gem("KneeGem", c, n, 0.011, col, "GemTeal", ry=0.019, up=up_g)
    parts.append(K.sheet("Fan", FAN, FAN_H[0], FAN_H[1], col, gold, seg=14, rows=12,
                         phi0=OUT - FAN_ARC, phi1=OUT + FAN_ARC, inner=void))
    rim = [FAN.point(h, OUT - FAN_ARC, 0.002) for h in FAN.heights(FAN_H[0], FAN_H[1], 10)]
    rim += [FAN.point(FAN_H[1], OUT - FAN_ARC + 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 10)]
    rim += [FAN.point(h, OUT + FAN_ARC, 0.002) for h in FAN.heights(FAN_H[1], FAN_H[0], 10)][1:]
    rim += [FAN.point(FAN_H[0], OUT + FAN_ARC - 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 9)]
    parts.append(K.tube("FanRim", rim, 0.003, col, bright, closed=True, sides=6))
    pieces.append(K.join("Poleyn_l", parts))

    # Greave: engraved, keeled.
    parts = [K.sheet("Greave", GREAVE, GREAVE_LOW, greave_top, col, etched, seg=40, rows=16,
                     inner=void)]
    parts += K.edge("GreaveRim", GREAVE, lambda p: greave_top(p) - 0.003, col, bright, seg=40)
    parts += K.edge("GreaveRim2", GREAVE, lambda p: greave_top(p) - 0.016, col, bright,
                    seg=40, radius=0.002)
    parts += K.edge("GreaveFoot", GREAVE, GREAVE_LOW + 0.003, col, bright, seg=40)
    parts.append(K.sheet("CalfStrap", GREAVE, 0.292, 0.314, col, leather, offset=0.004,
                         seg=24, rows=2, thickness=0.003))
    sc = GREAVE.point(0.303, OUT, 0.008)
    sn = (GREAVE.point(0.303, OUT, 0.03) - GREAVE.point(0.303, OUT, 0.0)).normalized()
    parts.append(PK.disc("CalfBuckle", sc, sn, 0.009, 0.004, col, bright, verts=12))
    pts = [GREAVE.point(h, 0.0, 0.0) for h in GREAVE.heights(GREAVE_LOW + 0.01,
                                                             GREAVE_FRONT - 0.008, 12)]
    parts.append(K.tube("GreaveKeel", pts, 0.004, col, gold, sides=4))
    pieces.append(K.join("Greave_l", parts))

    # Sabaton lames and the pointed toe cap.
    for name, lames in (("Sabaton_l", SABATON), ("Toe_l", TOE)):
        parts = []
        for i, (h0, h1, off) in enumerate(lames):
            parts.append(K.sheet("%s%d" % (name, i), FOOT, h0, h1, col, gold, offset=off,
                                 seg=20, rows=5, phi0=FOOT_ARC[0], phi1=FOOT_ARC[1],
                                 inner=void, thickness=0.0025))
            parts += K.edge("%sRim%d" % (name, i), FOOT, h1 - 0.002, col, bright, seg=20,
                            radius=0.0025, offset=off + 0.0005, phi0=FOOT_ARC[0],
                            phi1=FOOT_ARC[1])
        pieces.append(K.join(name, parts))

    for ob in pieces:
        r = K.mirror_x(ob, ob.name[:-2] + "_r")
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions],
              "+", r.name)


if __name__ == "__main__":
    build()
