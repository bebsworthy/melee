# The paladin's arms (left built, right mirrored): a massive pauldron that
# the detail pass turns into a lion's head, with a raised collar plate behind
# and layered lames below; a winged couter; an engraved vambrace with a gem;
# a gauntlet cuff, hand plates and finger scales. Gold mail shows at the
# joints (the undersuit's).
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/make_arms.py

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
from mathutils import Vector  # noqa: E402

ARM_FRAME = dict(origin=(0.0, 0.065, 1.441), axis=(1, 0, 0), side=(0, 0, 1), front=(0, -1, 0))
UP = math.pi / 2


def arm_profile(stations):
    return K.Profile(stations, **ARM_FRAME)


# Bigger and rounder than the knight's: the lion head needs the mass.
PAULDRON = arm_profile([
    # h      a      f      b      y0      nf   nb
    (0.085, 0.080, 0.132, 0.104, -0.034, 2.0, 2.0),
    (0.130, 0.102, 0.132, 0.106, -0.026, 2.0, 2.0),
    (0.190, 0.122, 0.122, 0.112, -0.008, 2.0, 2.0),
    (0.250, 0.122, 0.112, 0.108, 0.000, 2.0, 2.0),
    (0.300, 0.105, 0.100, 0.098, 0.000, 2.0, 2.0),
    (0.335, 0.090, 0.092, 0.092, 0.000, 2.0, 2.0),
])
PAULDRON_H = (0.088, 0.260)
PAULDRON_ARC = (-0.50, math.pi + 0.65)
LAMES = [(0.245, 0.300, 0.004), (0.285, 0.340, 0.008), (0.325, 0.380, 0.012)]

UPPERARM = arm_profile([
    (0.270, 0.084, 0.088, 0.090, 0.0, 2.0, 2.0),
    (0.340, 0.079, 0.085, 0.086, 0.0, 2.0, 2.0),
    (0.400, 0.073, 0.080, 0.080, 0.0, 2.0, 2.0),
    (0.460, 0.069, 0.075, 0.075, 0.0, 2.0, 2.0),
])

COUTER = arm_profile([
    (0.425, 0.074, 0.070, 0.076, 0.0, 2.0, 2.0),
    (0.466, 0.082, 0.076, 0.084, 0.0, 2.0, 2.0),
    (0.510, 0.074, 0.068, 0.074, 0.0, 2.0, 2.0),
])
COUTER_H = (0.428, 0.508)
COUTER_ARC = (0.75, 2 * math.pi - 0.75)

# The elbow wing: a swept shell on the outer elbow (feathered later).
FAN = arm_profile([
    (0.415, 0.086, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.448, 0.110, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.470, 0.122, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.492, 0.110, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.520, 0.086, 0.07, 0.07, 0.0, 2.0, 2.0),
])
FAN_H, FAN_ARC = (0.420, 0.515), 0.62

FOREARM = arm_profile([
    (0.500, 0.078, 0.070, 0.074, 0.0, 2.0, 2.0),
    (0.600, 0.074, 0.066, 0.070, 0.0, 2.0, 2.0),
    (0.715, 0.061, 0.057, 0.058, 0.0, 2.0, 2.0),
])
VAMBRACE_H = (0.502, 0.718)

CUFF = arm_profile([
    (0.705, 0.068, 0.064, 0.064, 0.0, 2.0, 2.0),
    (0.740, 0.070, 0.066, 0.066, 0.0, 2.0, 2.0),
    (0.778, 0.080, 0.074, 0.074, 0.0, 2.0, 2.0),
])
CUFF_H = (0.706, 0.776)
HAND = arm_profile([
    (0.770, 0.040, 0.054, 0.054, 0.0, 2.0, 2.0),
    (0.835, 0.034, 0.056, 0.056, 0.0, 2.0, 2.0),
    (0.865, 0.030, 0.054, 0.054, 0.0, 2.0, 2.0),
])
HAND_PLATES = [(0.770, 0.796, 0.000), (0.790, 0.816, 0.003), (0.810, 0.836, 0.006),
               (0.830, 0.862, 0.009)]
HAND_ARC = (UP - 1.05, UP + 1.05)

FINGERS = ("index", "middle", "ring", "pinky")
SCALE_ARC = 1.60


def finger_scales(arm, col, material, side):
    """The knight's finger scales, in gold (one skinned mesh per hand)."""
    bones = arm.data.bones
    parts = []
    for f in FINGERS + ("thumb",):
        for i in (1, 2, 3):
            b = bones["%s_0%d_%s" % (f, i, side)]
            head, tail = b.head_local.copy(), b.tail_local.copy()
            L = (tail - head).length
            axis = (tail - head).normalized()
            up = Vector((0.0, 0.0, 1.0))
            back = (up - axis * up.dot(axis)).normalized()
            if f == "thumb":
                back = (back + Vector((0.0, -0.6, 0.0))).normalized()
                back = (back - axis * back.dot(axis)).normalized()
            lat = axis.cross(back)
            knuckle = i == 1
            a = 0.0112 if f != "pinky" else 0.0100
            d0 = (0.022 if knuckle else 0.0165) if f != "thumb" else 0.019
            d1 = (0.0175 if knuckle else 0.016) if f != "thumb" else 0.018
            d = d1
            st = [(-0.003, a, d0, d0, 0.007, 2.0, 2.0),
                  (L * 0.5, a + 0.0003, (d0 + d1) / 2, d, 0.007, 2.0, 2.0),
                  (L - 0.003, a + 0.0012, d1 + 0.0012, d, 0.007, 2.0, 2.0)]
            hi = L - 0.002
            if i == 3:
                st = st[:2] + [(L + 0.010, a * 0.85, d * 0.9, d, 0.007, 2.0, 2.0),
                               (L + 0.020, a * 0.35, d * 0.45, d, 0.009, 2.0, 2.0)]
                hi = L + 0.019
            prof = K.Profile(st, origin=head, axis=axis, side=lat, front=back)
            ob = K.sheet("Scale", prof, -0.002, hi, col, material, seg=12,
                         rows=5 if i == 3 else 3, phi0=-SCALE_ARC, phi1=SCALE_ARC,
                         thickness=0.0018)
            g = ob.vertex_groups.new(name=b.name)
            g.add(list(range(len(ob.data.vertices))), 1.0, "REPLACE")
            parts.append(ob)
    ob = K.join("Fingers_" + side, parts)
    mw = ob.matrix_world.copy()
    ob.parent = arm
    ob.parent_type = "OBJECT"
    ob.matrix_parent_inverse = arm.matrix_world.inverted()
    ob.matrix_world = mw
    mod = ob.modifiers.new("Armature", "ARMATURE")
    mod.object = arm
    return ob


def crest(col, material, bright):
    """The ribbed halo plate behind the lion's head (the sheet's scalloped
    arc), standing off the pauldron's neck side."""
    h, arc = 0.122, 1.50
    base, normals, heights = [], [], []
    for i in range(15):
        u = i / 14
        phi = UP - arc + 2 * arc * u
        base.append(PAULDRON.point(h, phi, 0.002))
        out = PAULDRON.point(h, phi, 0.012) - PAULDRON.point(h, phi, 0.0)
        normals.append((out.normalized() + Vector((-0.10, 0.0, 0.80))).normalized())
        heights.append(0.018 + 0.085 * math.sin(math.pi * u) ** 1.1)
    parts = [K.fin("Crest", base, normals, heights, 0.005, col, material)]
    # Radial ribs and a bright rolled rim along the scallop.
    for i in range(2, 13, 2):
        a, b = base[i] + normals[i] * 0.002, base[i] + normals[i] * (heights[i] - 0.003)
        parts.append(K.tube("CrestRib", [a, (a + b) / 2 + normals[i] * 0.0015, b],
                            0.0028, col, material, sides=6))
    rim = [base[i] + normals[i] * heights[i] for i in range(15)]
    parts.append(K.tube("CrestRim", rim, 0.0030, col, bright, sides=6))
    return parts


def lion_head(col, gold, bright, void):
    """The lion's head, sculpted in parts: a lofted skull and muzzle, an open
    lower jaw over a dark mouth, brow and nose ridges, ears, and two rings of
    swept mane locks."""
    C0 = PAULDRON.point(0.165, UP, 0.0)
    axis_pt = PAULDRON.point(0.165, UP, -0.5)
    n_out = (C0 - axis_pt).normalized()           # off the pauldron's surface
    f = Vector((0.88, -0.40, 0.18)).normalized()  # the face looks out-forward
    u2 = (n_out - f * n_out.dot(f)).normalized()  # head-up follows the dome
    u2 = (u2 - f * 0.10).normalized()             # the brow leans back a touch
    s2 = f.cross(u2).normalized()
    C = C0 + n_out * 0.040

    def ring(t, rx, ry, dz, n=14, squash_top=0.0, ne=2.0):
        pts = []
        ex = 2.0 / ne - 1.0 if ne != 0 else 1.0
        for i in range(n):
            a = 2 * math.pi * i / n
            cx = math.copysign(abs(math.cos(a)) ** (ex + 1), math.cos(a))
            sy = math.copysign(abs(math.sin(a)) ** (ex + 1), math.sin(a))
            y = sy * ry
            if y > 0:
                y *= (1.0 - squash_top)           # flatten the brow plane
            pts.append(C + f * t + s2 * (cx * rx) + u2 * (y + dz))
        return pts

    skull = [ring(-0.048, 0.043, 0.037, 0.004, squash_top=0.10),
             ring(-0.020, 0.046, 0.040, 0.004, squash_top=0.12),
             ring(0.006, 0.038, 0.032, 0.001, squash_top=0.15, ne=2.5),
             ring(0.020, 0.028, 0.019, -0.007, ne=3.2),
             ring(0.036, 0.026, 0.016, -0.008, ne=3.4),
             ring(0.047, 0.023, 0.013, -0.009, ne=3.4)]
    head = K.loft("LionHead", skull, col, gold, closed=True,
                  cap_top=C + f * 0.051 - u2 * 0.010,
                  cap_bottom=C - f * 0.054 + u2 * 0.004)
    parts = [head]
    # The open jaw, and the dark of the mouth behind it.
    fj = (f - u2 * 0.50).normalized()
    Cj = C + f * 0.004 - u2 * 0.024
    jaw = [[Cj + fj * t + s2 * (math.cos(2 * math.pi * i / 10) * rx)
            + u2 * (math.sin(2 * math.pi * i / 10) * ry) for i in range(10)]
           for t, rx, ry in ((0.000, 0.019, 0.009), (0.018, 0.015, 0.007),
                             (0.032, 0.011, 0.005))]
    parts.append(K.loft("LionJaw", jaw, col, gold, closed=True,
                        cap_top=Cj + fj * 0.037, cap_bottom=Cj - fj * 0.003))
    parts.append(PK.disc("LionMouth", C + f * 0.022 - u2 * 0.016 - fj * 0.004, fj,
                         0.011, 0.002, col, void, verts=10))
    # The muzzle ridge, a flat triangular nose, one heavy brow ledge with
    # dark sockets beneath it, and the ears.
    ridge = [C + f * t + u2 * (0.028 - 0.013 * (t - 0.002) / 0.030) for t in
             (0.002, 0.012, 0.022, 0.032)]
    ridge = [p - u2 * 0.004 for p in ridge]
    parts.append(PK.ribbon("LionRidge", ridge, [0.015, 0.013, 0.012, 0.011],
                           [s2] * 4, col, gold, thickness=0.003))
    tip = C + f * 0.047 + u2 * 0.006
    nosep = [tip - f * 0.006 + u2 * 0.004, tip + f * 0.004 - u2 * 0.003]
    parts.append(PK.ribbon("LionNose", nosep, [0.013, 0.005],
                           [s2] * 2, col, bright, thickness=0.0028))
    brow = [C + f * 0.010 + s2 * sx + u2 * (0.024 - 0.006 * (1 - abs(sx) / 0.032))
            for sx in (-0.032, -0.016, 0.0, 0.016, 0.032)]
    brow = [b + f * (0.004 * (1 - abs(i - 2) / 2)) for i, b in enumerate(brow)]
    parts.append(PK.ribbon("LionBrow", brow, [0.008, 0.012, 0.013, 0.012, 0.008],
                           [(u2 + f * 0.55).normalized()] * 5, col, gold,
                           thickness=0.0045))
    for sg in (-1, 1):
        eye = C + f * 0.015 + s2 * (sg * 0.016) + u2 * 0.013
        parts += PK.gem("LionEye", eye, (f + u2 * 0.25).normalized(), 0.0045, col,
                        "PVoid", bezel=False)
        ear = [C - f * 0.038 + s2 * (sg * 0.030) + u2 * 0.032,
               C - f * 0.050 + s2 * (sg * 0.036) + u2 * 0.044]
        parts.append(PK.ribbon("LionEar", ear, [0.015, 0.004],
                               [(s2 * sg - f * 0.3).normalized()] * 2, col, gold,
                               thickness=0.004))
    # The mane: two rings of pointed locks swept back round the head.
    import random
    rng = random.Random(7)
    for ring_i, (nk, back, rad, L0, w0) in enumerate(((14, 0.026, 0.040, 0.055, 0.028),
                                                      (11, 0.044, 0.056, 0.085, 0.034),
                                                      (8, 0.058, 0.062, 0.105, 0.038))):
        B2 = C - f * back
        for i in range(nk):
            a = 2 * math.pi * (i + 0.5 * ring_i) / nk
            r_i = u2 * math.cos(a) + s2 * math.sin(a)
            fade = 0.55 + 0.45 * max(0.0, min(1.0, (r_i.dot(n_out) + 0.9) / 1.6))
            L = (L0 + rng.uniform(-0.006, 0.010)) * fade
            root = B2 + r_i * (rad * (0.88 + 0.10 * fade))
            d = (r_i * 0.62 - f * 0.78).normalized()
            chord = d.cross((f + r_i * 0.4).normalized()).normalized()
            pts, widths, dirs = [], [], []
            for k in range(5):
                t = k / 4.0
                p = root + d * (L * t) - f * (0.35 * L * t * t) + r_i * (0.06 * L * t * t)
                pts.append(p)
                widths.append(w0 * fade * (1.0 - 0.72 * t))
                dirs.append(chord)
            parts.append(PK.ribbon("Lock", pts, widths, dirs, col,
                                   bright if ring_i == 0 else gold, thickness=0.003))
    return parts


def build():
    arm = K.ensure_mannequin()
    col = K.collection("Arms")
    K.clear_collection(col)
    gold, etched, void = PK.mat("Gold"), PK.mat("GoldEtched"), PK.mat("PVoid")
    bright = PK.mat("GoldBright")
    pieces = []

    # Pauldron: the cap (the lion head's mass), its collar, three lames below.
    parts = [K.sheet("Pauldron", PAULDRON, PAULDRON_H[0], PAULDRON_H[1], col, gold, seg=36,
                     rows=12, phi0=PAULDRON_ARC[0], phi1=PAULDRON_ARC[1], inner=void,
                     thickness=0.0035)]
    parts += K.edge("PauldronRim", PAULDRON, PAULDRON_H[1] - 0.003, col, bright,
                    radius=0.0045, seg=36, phi0=PAULDRON_ARC[0], phi1=PAULDRON_ARC[1])
    parts += crest(col, etched, bright)
    parts += lion_head(col, gold, bright, void)
    for i, (h0, h1, off) in enumerate(LAMES):
        parts.append(K.sheet("Lame%d" % i, PAULDRON, h0, h1, col, etched, offset=off, seg=32,
                             rows=4, phi0=PAULDRON_ARC[0] + 0.1, phi1=PAULDRON_ARC[1] - 0.1,
                             inner=void, thickness=0.0028))
        parts += K.edge("LameRim%d" % i, PAULDRON, h1 - 0.002, col, bright, seg=32,
                        radius=0.003, offset=off + 0.0005, phi0=PAULDRON_ARC[0] + 0.1,
                        phi1=PAULDRON_ARC[1] - 0.1)
    # The round side disc with its red gem (the arm sheet's ear disc).
    c = PAULDRON.point(0.205, 2.25, 0.006)
    n = (PAULDRON.point(0.205, 2.25, 0.02) - PAULDRON.point(0.205, 2.25, 0.0)).normalized()
    parts.append(PK.disc("EarDisc", c, n, 0.035, 0.009, col, etched, verts=20))
    parts += PK.gem("EarGem", c + n * 0.009, n, 0.015, col, "GemRed")
    pieces.append(K.join("Pauldron_l", parts))

    # Couter: a cup round the elbow with the wing on its outer side.
    parts = [K.sheet("Couter", COUTER, COUTER_H[0], COUTER_H[1], col, gold, seg=32, rows=8,
                     phi0=COUTER_ARC[0], phi1=COUTER_ARC[1], inner=void)]
    parts.append(K.sheet("Fan", FAN, FAN_H[0], FAN_H[1], col, gold, seg=14, rows=12,
                         phi0=UP - FAN_ARC, phi1=UP + FAN_ARC, inner=void))
    rim = [FAN.point(h, UP - FAN_ARC, 0.002) for h in FAN.heights(FAN_H[0], FAN_H[1], 10)]
    rim += [FAN.point(FAN_H[1], UP - FAN_ARC + 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 10)]
    rim += [FAN.point(h, UP + FAN_ARC, 0.002) for h in FAN.heights(FAN_H[1], FAN_H[0], 10)][1:]
    rim += [FAN.point(FAN_H[0], UP + FAN_ARC - 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 9)]
    parts.append(K.tube("FanRim", rim, 0.003, col, bright, closed=True, sides=6))
    # Ridges over the wing, so it reads as layered plates like the sheet's.
    for j, dp in enumerate((-0.38, -0.13, 0.13, 0.38)):
        ridge = [FAN.point(h, UP + dp * (0.45 + 0.55 * (h - FAN_H[0]) / (FAN_H[1] - FAN_H[0])),
                           0.0035) for h in FAN.heights(FAN_H[0] + 0.008, FAN_H[1] - 0.008, 8)]
        parts.append(K.tube("FanRidge%d" % j, ridge, 0.0028, col, gold, sides=6))
    pieces.append(K.join("Couter_l", parts))

    # Vambrace: engraved, gilt rims, a red gem near the wrist.
    parts = [K.sheet("Vambrace", FOREARM, VAMBRACE_H[0], VAMBRACE_H[1], col, etched, seg=32,
                     rows=10, inner=void)]
    for h in (VAMBRACE_H[0] + 0.003, VAMBRACE_H[1] - 0.003):
        parts += K.edge("VambraceRim", FOREARM, h, col, bright, seg=32, radius=0.0035,
                        offset=0.0005)
    # A raised pointed-oval panel on the outer face, the gem at its heart.
    pv0, pv1 = 0.516, 0.660
    pw = lambda h: 0.52 * max(0.0, math.sin(math.pi * (h - pv0) / (pv1 - pv0))) ** 0.7
    parts.append(K.sheet("VambracePanel", FOREARM,
                         lambda p: pv0, lambda p: pv1, col, etched, offset=0.0035,
                         seg=10, rows=8, phi0=UP - 0.52, phi1=UP + 0.52,
                         thickness=0.002))
    frame = [FOREARM.point(pv0 + (pv1 - pv0) * i / 15,
                           UP + pw(pv0 + (pv1 - pv0) * i / 15), 0.005) for i in range(16)]
    frame += [FOREARM.point(pv1 - (pv1 - pv0) * i / 15,
                            UP - pw(pv1 - (pv1 - pv0) * i / 15), 0.005) for i in range(16)]
    parts.append(K.tube("PanelFrame", frame, 0.0024, col, bright, closed=True, sides=6))
    c = FOREARM.point(0.560, UP, 0.0045)
    n = (FOREARM.point(0.560, UP, 0.02) - FOREARM.point(0.560, UP, 0.0)).normalized()
    parts += PK.gem("VambraceGem", c, n, 0.011, col, "GemRed")
    pieces.append(K.join("Vambrace_l", parts))

    # Gauntlet: flared cuff and hand plates.
    parts = [K.sheet("Cuff", CUFF, CUFF_H[0], CUFF_H[1], col, gold, seg=32, rows=6,
                     inner=void)]
    parts += K.edge("CuffRim", CUFF, CUFF_H[1] - 0.002, col, bright, seg=32, radius=0.0035)
    spots = []
    for i in range(8):
        p = UP - 1.0 + 2.0 * i / 7
        pt = CUFF.point(0.716, p, 0.0015)
        spots.append((pt, pt - CUFF.point(0.716, p, -0.01)))
    parts.append(K.rivets("CuffRivet", spots, 0.0028, col, bright))
    for i, (h0, h1, off) in enumerate(HAND_PLATES):
        parts.append(K.sheet("HandPlate%d" % i, HAND, h0, h1, col, gold, offset=off, seg=14,
                             rows=4, phi0=HAND_ARC[0], phi1=HAND_ARC[1], inner=void,
                             thickness=0.0025))
    pieces.append(K.join("Gauntlet_l", parts))

    for side in ("l", "r"):
        fingers = finger_scales(arm, col, gold, side)
        print(fingers.name, "tris", K.tris(fingers))
    for ob in pieces:
        r = K.mirror_x(ob, ob.name[:-2] + "_r")
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions],
              "+", r.name)


if __name__ == "__main__":
    build()
