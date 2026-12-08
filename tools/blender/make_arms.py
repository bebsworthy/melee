# The knight's arms (left built, right mirrored): a pauldron (clavicle), a
# rerebrace of lames (upperarm), a couter with a fan (lowerarm, at the elbow),
# a vambrace (lowerarm) and a gauntlet cuff with a back-of-hand plate (hand).
# Finger scales cover only the backs of the fingers (skinned to the finger
# bones), so the palm and the sword grip fit stay as they were.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/make_arms.py

import importlib
import math
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
if HERE not in sys.path:
    sys.path.insert(0, HERE)
import armor_kit as K  # noqa: E402

importlib.reload(K)

# The left arm lies along +x in the T-pose, palms down: h is world x, a is the
# vertical half size (+z is up), f / b the depth to the front (-y) / back.
ARM_FRAME = dict(origin=(0.0, 0.065, 1.441), axis=(1, 0, 0), side=(0, 0, 1), front=(0, -1, 0))
UP = math.pi / 2


def arm_profile(stations):
    return K.Profile(stations, **ARM_FRAME)


PAULDRON = arm_profile([
    # h      a      f      b      y0      nf   nb
    (0.090, 0.072, 0.128, 0.100, -0.034, 2.0, 2.0),
    (0.130, 0.092, 0.126, 0.100, -0.028, 2.0, 2.0),
    (0.190, 0.110, 0.114, 0.106, -0.010, 2.0, 2.0),
    (0.250, 0.115, 0.108, 0.104, 0.000, 2.0, 2.0),
    (0.310, 0.102, 0.098, 0.096, 0.000, 2.0, 2.0),
    (0.345, 0.088, 0.090, 0.090, 0.000, 2.0, 2.0),
])
PAULDRON_H = (0.092, 0.335)
PAULDRON_ARC = (-0.45, math.pi + 0.6)

UPPERARM = arm_profile([
    (0.270, 0.084, 0.088, 0.090, 0.0, 2.0, 2.0),
    (0.340, 0.079, 0.085, 0.086, 0.0, 2.0, 2.0),
    (0.400, 0.073, 0.080, 0.080, 0.0, 2.0, 2.0),
    (0.450, 0.069, 0.075, 0.075, 0.0, 2.0, 2.0),
])
REREBRACE = [(0.300, 0.350, 0.000), (0.340, 0.390, 0.003)]  # mail shows below, as in the art

COUTER = arm_profile([
    (0.425, 0.074, 0.070, 0.076, 0.0, 2.0, 2.0),
    (0.466, 0.080, 0.074, 0.082, 0.0, 2.0, 2.0),
    (0.510, 0.074, 0.068, 0.074, 0.0, 2.0, 2.0),
])
COUTER_H = (0.428, 0.508)
COUTER_ARC = (0.75, 2 * math.pi - 0.75)  # all but the crook of the elbow
FAN = arm_profile([
    # The wing: a shell standing well out of the outer elbow.
    (0.420, 0.084, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.448, 0.122, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.470, 0.134, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.492, 0.120, 0.07, 0.07, 0.0, 2.0, 2.0),
    (0.514, 0.084, 0.07, 0.07, 0.0, 2.0, 2.0),
])
FAN_H, FAN_ARC = (0.424, 0.510), 0.62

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
               (0.830, 0.862, 0.009)]   # the last one over the knuckles
HAND_ARC = (UP - 1.05, UP + 1.05)


# Finger scales: (bone, start, end) along each phalanx bone, as fractions of
# its length; the bones run along the backs of the fingers (the finger's
# middle is ~7 mm palmward), so each scale is a shell over the back and sides.
FINGERS = ("index", "middle", "ring", "pinky")
SCALE_ARC = 1.60                 # either side of the back of the finger


def finger_scales(arm, col, steel, side):
    """One skinned mesh of scales over the backs of the fingers and thumb,
    each scale weighted to its phalanx bone."""
    from mathutils import Vector
    bones = arm.data.bones
    parts = []
    for f in FINGERS + ("thumb",):
        for i in (1, 2, 3):
            b = bones["%s_0%d_%s" % (f, i, side)]
            head, tail = b.head_local.copy(), b.tail_local.copy()
            L = (tail - head).length
            axis = (tail - head).normalized()
            up = Vector((0.0, 0.0, 1.0))
            back = (up - axis * up.dot(axis)).normalized()      # the back of the finger
            if f == "thumb":   # its nail faces out and up, away from the palm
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
            if i == 3:  # the tip: past the end of the bone, closing to a point
                st = st[:2] + [(L + 0.010, a * 0.85, d * 0.9, d, 0.007, 2.0, 2.0),
                               (L + 0.020, a * 0.35, d * 0.45, d, 0.009, 2.0, 2.0)]
                hi = L + 0.019
            prof = K.Profile(st, origin=head, axis=axis, side=lat, front=back)
            ob = K.sheet("Scale", prof, -0.002, hi, col, steel, seg=12, rows=5 if i == 3 else 3,
                         phi0=-SCALE_ARC, phi1=SCALE_ARC, thickness=0.0018)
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


def haute_piece(col, material):
    """The upswept flange on the pauldron's neck side (the art's spike):
    a fin standing up across the top, tallest over the shoulder."""
    from mathutils import Vector
    h, arc = 0.132, 1.1
    base, normals, heights = [], [], []
    for i in range(13):
        u = i / 12
        phi = UP - arc + 2 * arc * u
        base.append(PAULDRON.point(h, phi, -0.002))
        out = PAULDRON.point(h, phi, 0.01) - PAULDRON.point(h, phi, 0.0)
        normals.append((out.normalized() + Vector((-0.35, 0.0, 0.0))).normalized())
        heights.append(0.008 + 0.03 * math.sin(math.pi * u) ** 1.5)
    return K.fin("HautePiece", base, normals, heights, 0.004, col, material)


def build():
    arm = K.ensure_mannequin()
    col = K.collection("Arms")
    K.clear_collection(col)
    steel, gilt, void = K.mat("Steel"), K.mat("Gilt"), K.mat("Void")
    etched = K.mat("Etched")
    pieces = []

    # Pauldron: a cap over the top of the shoulder, gilt all round its edge.
    parts = [K.sheet("Pauldron", PAULDRON, PAULDRON_H[0], PAULDRON_H[1], col, steel, seg=36,
                     rows=12, phi0=PAULDRON_ARC[0], phi1=PAULDRON_ARC[1], inner=void,
                     thickness=0.0035)]
    parts += K.edge("PauldronRim", PAULDRON, PAULDRON_H[1] - 0.003, col, gilt, radius=0.0045,
                    seg=36, phi0=PAULDRON_ARC[0], phi1=PAULDRON_ARC[1])
    for phi in PAULDRON_ARC:
        pts = [PAULDRON.point(h, phi, 0.001) for h in PAULDRON.heights(PAULDRON_H[0] + 0.01,
                                                                     PAULDRON_H[1] - 0.003, 10)]
        parts.append(K.tube("PauldronSide", pts, 0.0045, col, gilt, sides=6))
    # A ridge across the top, from the neck side out to the rim.
    pts = [PAULDRON.point(h, UP, 0.0) for h in PAULDRON.heights(PAULDRON_H[0] + 0.015,
                                                              PAULDRON_H[1] - 0.004, 10)]
    parts.append(K.tube("PauldronRidge", pts, 0.005, col, steel, sides=4))
    # The art's broad etched border above the rim.
    parts.append(K.sheet("PauldronBand", PAULDRON, 0.296, PAULDRON_H[1] - 0.004, col, etched,
                         offset=0.0012, seg=36, rows=3, phi0=PAULDRON_ARC[0] + 0.03,
                         phi1=PAULDRON_ARC[1] - 0.03, thickness=0.0012))
    parts += K.edge("PauldronBandRim", PAULDRON, 0.297, col, gilt, radius=0.0028, seg=36,
                    phi0=PAULDRON_ARC[0], phi1=PAULDRON_ARC[1], offset=0.0015)
    parts.append(haute_piece(col, steel))
    pieces.append(K.join("Pauldron_l", parts))

    # Rerebrace: three lames down the upper arm.
    parts = []
    for i, (h0, h1, off) in enumerate(REREBRACE):
        parts.append(K.sheet("Rere%d" % i, UPPERARM, h0, h1, col, steel, offset=off, seg=32,
                             rows=4, inner=void, thickness=0.0025))
        parts += K.edge("RereRim%d" % i, UPPERARM, h1 - 0.002, col, gilt, seg=32, radius=0.003,
                        offset=off + 0.0005)
    pieces.append(K.join("Rerebrace_l", parts))

    # Couter: a cup round the elbow and a fan on its outer (upper) side.
    parts = [K.sheet("Couter", COUTER, COUTER_H[0], COUTER_H[1], col, steel, seg=32, rows=8,
                     phi0=COUTER_ARC[0], phi1=COUTER_ARC[1], inner=void)]
    parts.append(K.sheet("Fan", FAN, FAN_H[0], FAN_H[1], col, steel, seg=14, rows=12,
                         phi0=UP - FAN_ARC, phi1=UP + FAN_ARC, inner=void))
    rim = [FAN.point(h, UP - FAN_ARC, 0.002) for h in FAN.heights(FAN_H[0], FAN_H[1], 10)]
    rim += [FAN.point(FAN_H[1], UP - FAN_ARC + 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 10)]
    rim += [FAN.point(h, UP + FAN_ARC, 0.002) for h in FAN.heights(FAN_H[1], FAN_H[0], 10)][1:]
    rim += [FAN.point(FAN_H[0], UP + FAN_ARC - 2 * FAN_ARC * i / 9, 0.002) for i in range(1, 9)]
    parts.append(K.tube("FanRim", rim, 0.003, col, gilt, closed=True, sides=6))
    pts = [FAN.point(h, UP, 0.001) for h in FAN.heights(FAN_H[0] + 0.006, FAN_H[1] - 0.006, 8)]
    parts.append(K.tube("FanRidge", pts, 0.004, col, steel, sides=4))
    pieces.append(K.join("Couter_l", parts))

    # Vambrace with gilt rims at both ends and a ridge along the top.
    parts = [K.sheet("Vambrace", FOREARM, VAMBRACE_H[0], VAMBRACE_H[1], col, steel, seg=32,
                     rows=10, inner=void)]
    for h in (VAMBRACE_H[0] + 0.003, VAMBRACE_H[1] - 0.003):
        parts += K.edge("VambraceRim", FOREARM, h, col, gilt, seg=32, radius=0.0035,
                        offset=0.0005)
    pts = [FOREARM.point(h, UP, 0.0) for h in FOREARM.heights(VAMBRACE_H[0] + 0.01,
                                                            VAMBRACE_H[1] - 0.01, 8)]
    parts.append(K.tube("VambraceRidge", pts, 0.004, col, steel, sides=4))
    # An etched plate down the outer forearm, framed in gilt.
    lo, hi, arc = VAMBRACE_H[0] + 0.03, VAMBRACE_H[1] - 0.03, 0.72
    parts.append(K.sheet("VambracePanel", FOREARM, lo, hi, col, etched, offset=0.0012, seg=16,
                         rows=10, phi0=UP - arc, phi1=UP + arc, thickness=0.0012))
    frame = [FOREARM.point(h, UP - arc, 0.0018) for h in FOREARM.heights(lo, hi, 8)]
    frame += [FOREARM.point(hi, UP - arc + 2 * arc * i / 9, 0.0018) for i in range(1, 10)]
    frame += [FOREARM.point(h, UP + arc, 0.0018) for h in FOREARM.heights(hi, lo, 8)][1:]
    frame += [FOREARM.point(lo, UP + arc - 2 * arc * i / 9, 0.0018) for i in range(1, 9)]
    parts.append(K.tube("VambracePanelRim", frame, 0.0026, col, gilt, closed=True, sides=6))
    pieces.append(K.join("Vambrace_l", parts))

    # Gauntlet: a flared cuff and two plates over the back of the hand.
    parts = [K.sheet("Cuff", CUFF, CUFF_H[0], CUFF_H[1], col, steel, seg=32, rows=6,
                     inner=void)]
    parts.append(K.sheet("CuffPanel", CUFF, CUFF_H[0] + 0.012, CUFF_H[1] - 0.008, col, etched,
                         offset=0.0012, seg=14, rows=5, phi0=UP - 0.9, phi1=UP + 0.9,
                         thickness=0.0012))
    parts += K.edge("CuffRim", CUFF, CUFF_H[1] - 0.002, col, gilt, seg=32, radius=0.0035)
    for i, (h0, h1, off) in enumerate(HAND_PLATES):
        parts.append(K.sheet("HandPlate%d" % i, HAND, h0, h1, col, steel, offset=off, seg=14,
                             rows=4, phi0=HAND_ARC[0], phi1=HAND_ARC[1], inner=void,
                             thickness=0.0025))
    pieces.append(K.join("Gauntlet_l", parts))

    for side in ("l", "r"):
        fingers = finger_scales(arm, col, steel, side)
        print(fingers.name, "tris", K.tris(fingers))
    for ob in pieces:
        r = K.mirror_x(ob, ob.name[:-2] + "_r")
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions], "+", r.name)


if __name__ == "__main__":
    build()
