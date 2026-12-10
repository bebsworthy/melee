# The paladin's chest (inspiration/Paladin.png):
#   rigid: a gorget collar with a row of gems (neck_01); a breastplate with a
#          sunburst round a big amber gem and a pointed lower edge, and round
#          gem brooches at the shoulders with short cream cloth strips
#          (spine_03); belts and layered hip tassets (pelvis / thighs);
#   skinned: a gold mail skirt with a jagged hem, a dark red front skirt and
#          cream back cloth, and a long cream cape hung from both shoulders at
#          the back (the front view's reading; the back view's one-shoulder
#          drape was the other option).
#
# The knight's cape flaws to avoid: anchored BELOW the pauldrons (top z 1.44,
# behind the back only) so it cannot cut their backs, and its hem swings with
# the thighs so lunges don't push knee plates through it.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/make_chest.py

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

# Torso (bind pose): chest x +-0.177, y -0.129..0.163 (z 1.25..1.46);
# waist x +-0.125; hips x +-0.137. Slimmer than the knight's barrel.
CUIRASS = K.Profile([
    # h      a      f      b      y0      nf    nb
    (1.040, 0.148, 0.128, 0.118, -0.020, 1.85, 2.4),
    (1.140, 0.148, 0.130, 0.120, -0.016, 1.85, 2.4),
    (1.260, 0.170, 0.155, 0.140, -0.002, 1.95, 2.4),
    (1.360, 0.192, 0.172, 0.158, 0.014, 2.00, 2.4),
    (1.420, 0.196, 0.168, 0.160, 0.024, 2.00, 2.4),
    (1.458, 0.190, 0.148, 0.150, 0.030, 2.10, 2.4),
])
BREAST_TOP = 1.456
WAIST_LOW, POINT_LOW = 1.150, 1.048   # lower edge: sides to the pointed drop
NECK_HALF = 0.120
SUN_Z = 1.355                         # the sunburst's centre

GORGET = K.Profile([
    (1.462, 0.185, 0.148, 0.154, 0.030, 2.5, 2.5),
    (1.495, 0.168, 0.136, 0.150, 0.026, 2.3, 2.4),
    (1.535, 0.140, 0.120, 0.140, 0.020, 2.1, 2.3),
    (1.575, 0.098, 0.106, 0.108, 0.016, 2.0, 2.2),
])
GORGET_H = (1.466, 1.572)

BELT = (1.075, 1.112)

# Tassets: layered plates over each hip (left built, right mirrored).
TASSET = K.Profile([
    (0.780, 0.110, 0.126, 0.098, -0.006, 2.4, 2.0),
    (0.900, 0.116, 0.132, 0.098, -0.008, 2.4, 2.0),
    (1.000, 0.124, 0.144, 0.098, -0.010, 2.4, 2.0),
], x0=0.089)
TASSET_ARC = (-0.40, 1.30)
TASSETS = [(0.920, 1.000, 0.010), (0.860, 0.936, 0.015), (0.800, 0.876, 0.020)]

# The skirts hang round the hips and both thighs.
SKIRT = K.Profile([
    (0.480, 0.205, 0.158, 0.158, -0.004, 2.8, 2.8),
    (0.620, 0.202, 0.156, 0.156, -0.004, 2.8, 2.8),
    (0.800, 0.196, 0.154, 0.154, -0.004, 2.8, 2.8),
    (0.980, 0.170, 0.148, 0.144, -0.004, 2.4, 2.6),
    (1.060, 0.156, 0.136, 0.134, -0.004, 2.2, 2.4),
])
MAIL_TOP = 1.065
RED_FRONT = 0.62                 # the red skirt's half arc
CREAM_BACK = 0.80

CAPE = K.Profile([
    (0.380, 0.300, 0.16, 0.310, 0.045, 2.0, 2.0),
    (0.700, 0.265, 0.17, 0.275, 0.040, 2.0, 2.0),
    (1.050, 0.225, 0.16, 0.230, 0.030, 2.0, 2.1),
    (1.250, 0.198, 0.15, 0.205, 0.030, 2.0, 2.2),
    (1.440, 0.165, 0.14, 0.185, 0.032, 2.0, 2.2),
])
CAPE_ARC = 1.05                  # behind the back only, clear of the arms
CAPE_TOP = 1.438


def _peak(phi, arc):
    return max(0.0, 1.0 - abs(math.atan2(math.sin(phi), math.cos(phi))) / arc)


def breast_low(phi):
    """Straight at the waist, dropping to a point at the front centre."""
    return WAIST_LOW - (WAIST_LOW - POINT_LOW) * _peak(phi, 0.85) ** 1.5


def cape_weights(co):
    w = K.along(co.z, [(1.40, "spine_03"), (1.20, "spine_02"), (1.02, "pelvis")])
    d = 0.8 * K._smooth((1.0 - co.z) / 0.5)
    if d > 0.0:
        side = max(-1.0, min(1.0, co.x / 0.12))
        w = {b: v * (1.0 - d) for b, v in w.items()}
        w["thigh_l"] = d * (0.5 + 0.5 * side)
        w["thigh_r"] = d * (0.5 - 0.5 * side)
    return w


def sun(col, name, z, phi, gem_r, disc_r, ray_l, ray_n=16, gem="GemAmber"):
    """A sunburst in relief on the cuirass: a bossed disc and gem in a rope
    ring, with tapering rays lying on the plate (long and short alternating).
    Rays walk the surface in (h, phi) so they follow its curve."""
    c = CUIRASS.point(z, phi, 0.004)
    n = (CUIRASS.point(z, phi, 0.02) - c).normalized()
    parts = [PK.disc(name + "Disc", c, n, disc_r, 0.006, col, PK.mat("GoldEtched"),
                     verts=24)]
    parts += PK.gem(name + "Gem", c + n * 0.006, n, gem_r, col, gem)
    ring = [CUIRASS.point(z + math.cos(a) * (disc_r + 0.004),
                          phi + math.sin(a) * (disc_r + 0.004) / 0.18, 0.0045)
            for a in (2 * math.pi * i / 24 for i in range(24))]
    parts.append(K.tube(name + "Rope", ring, 0.0028, col, PK.mat("GoldBright"),
                        closed=True, sides=6))
    for i in range(ray_n):
        a = 2 * math.pi * (i + 0.5) / ray_n
        L = ray_l if i % 2 == 0 else ray_l * 0.60
        r0, r1 = disc_r + 0.010, disc_r + 0.010 + L
        pts, widths, dirs = [], [], []
        for k in range(4):
            t = k / 3.0
            r = r0 + (r1 - r0) * t
            h = z + math.cos(a) * r
            p = phi + math.sin(a) * r / 0.18
            q = CUIRASS.point(h, p, 0.0035 - 0.0015 * t)
            nn = (CUIRASS.point(h, p, 0.02) - q).normalized()
            tang = (CUIRASS.point(h + math.cos(a) * 0.01, p + math.sin(a) * 0.01 / 0.18,
                                  0.0035) - q).normalized()
            pts.append(q)
            widths.append(0.011 * (1.0 - t) + 0.002)
            dirs.append(nn.cross(tang))
        parts.append(PK.ribbon("%sRay%d" % (name, i), pts, widths, dirs, col,
                               PK.mat("Gold"), thickness=0.0035))
    return parts


def brooch(col, sx):
    """A round gem brooch at the shoulder with a short cream strip below."""
    c = Vector((sx * 0.148, -0.082, 1.425))
    n = Vector((sx * 0.25, -1.0, 0.25)).normalized()
    parts = [PK.disc("BroochDisc%s" % sx, c, n, 0.030, 0.008, col, PK.mat("GoldEtched"),
                     verts=20)]
    parts += PK.gem("BroochGem%s" % sx, c + n * 0.008, n, 0.014, col, "GemTeal")
    u = n.cross(Vector((0, 0, 1))).normalized()
    v = n.cross(u)
    spots = [(c + (u * math.cos(a) + v * math.sin(a)) * 0.0255 + n * 0.0075, n)
             for a in (2 * math.pi * i / 10 for i in range(10))]
    parts.append(K.rivets("BroochPearls%s" % sx, spots, 0.0035, col, PK.mat("GoldBright")))
    # The strip: a little cream banner hanging from the brooch.
    pts, widths, dirs = [], [], []
    for i in range(6):
        t = i / 5.0
        pts.append(c + Vector((sx * 0.004 * t, -0.012 + 0.025 * t, -0.03 - 0.145 * t)))
        widths.append(0.052 - 0.006 * t)
        dirs.append(Vector((1.0, sx * 0.15, 0.0)))
    parts.append(PK.ribbon("BroochStrip%s" % sx, pts, widths, dirs, col, PK.mat("Cream"),
                           thickness=0.0025))
    return parts


def build():
    arm = K.ensure_mannequin()
    col = K.collection("Chest")
    K.clear_collection(col)
    gold, etched, void = PK.mat("Gold"), PK.mat("GoldEtched"), PK.mat("PVoid")
    bright, leather = PK.mat("GoldBright"), PK.mat("PLeather")
    mail, cream, red = PK.mat("GoldMail"), PK.mat("Cream"), PK.mat("RedCloth")
    out = []

    # Breastplate and backplate: one shell, armholes cut, pointed lower edge.
    breast = K.sheet("Breastplate", CUIRASS, breast_low, BREAST_TOP, col, etched, seg=64,
                     rows=16, inner=void)
    holes = []
    for sx in (-1, 1):
        c = K.cylinder("armhole", (sx * 0.235, 0.025, 1.478), 0.090, 0.18, col,
                       rotation=(0, math.pi / 2, 0), verts=32)
        c.scale = (1.0, 1.15, 1.0)
        holes.append(c)
    K.cut(breast, holes)
    parts = [breast]
    parts += K.edge("BreastLowRim", CUIRASS, lambda p: breast_low(p) + 0.002, col, bright,
                    seg=64, radius=0.0035, offset=0.001)
    parts += K.edge("NeckRim", CUIRASS, BREAST_TOP - 0.003, col, bright, seg=96, offset=0.0005,
                    keep=lambda p: abs(p.x) < NECK_HALF)
    # The waist seam where the plackart would start.
    parts += K.edge("WaistSeam", CUIRASS, 1.192, col, bright, seg=40, radius=0.0025,
                    offset=0.0012, phi0=-1.25, phi1=1.25)
    # A keel from the point up toward the sun.
    keel = [CUIRASS.point(h, 0.0, 0.0022)
            for h in CUIRASS.heights(POINT_LOW + 0.016, SUN_Z - 0.065, 8)]
    parts.append(K.tube("Keel", keel, 0.0045, col, gold, sides=4))
    # The front sunburst round the amber gem, and the back's engraved sun.
    parts += sun(col, "Sun", SUN_Z, 0.0, 0.021, 0.038, 0.055)
    parts += sun(col, "BackSun", 1.395, math.pi, 0.012, 0.026, 0.034, ray_n=12,
                 gem="GemRed")
    # The back's vertical gem column below it.
    spots = [(1.330 - 0.042 * i, math.pi) for i in range(4)]
    parts += PK.gem_row("BackGem", CUIRASS, spots, 0.009, col,
                        ("GemBlue", "GemTeal", "GemBlue", "GemRed"), off=0.002)
    out.append(K.join("Breastplate", parts))

    # Gorget collar with its row of gems.
    parts = [K.sheet("GorgetPlate", GORGET, GORGET_H[0], GORGET_H[1], col, gold, seg=48,
                     rows=6, inner=void, thickness=0.0028)]
    parts += K.edge("GorgetRim", GORGET, GORGET_H[1] - 0.003, col, bright, seg=48,
                    radius=0.003, offset=0.0005)
    spots = [(1.505, p) for p in (-0.85, -0.51, -0.17, 0.17, 0.51, 0.85)]
    parts += PK.gem_row("GorgetGem", GORGET, spots, 0.0095, col,
                        ("GemTeal", "GemRed", "GemBlue", "GemBlue", "GemRed", "GemTeal"),
                        off=0.001)
    out.append(K.join("Gorget", parts))

    # Brooches ride spine_03, as the knight's did.
    out.append(K.join("Brooch", brooch(col, 1) + brooch(col, -1)))

    # Belt with a diagonal strap and a pouch at the right hip.
    FAULD = K.Profile([
        (0.990, 0.168, 0.150, 0.144, -0.004, 2.2, 2.4),
        (1.060, 0.158, 0.138, 0.132, -0.008, 2.0, 2.4),
        (1.140, 0.150, 0.132, 0.122, -0.018, 1.85, 2.4),
    ])
    parts = [K.sheet("Belt", FAULD, BELT[0], BELT[1], col, leather, offset=0.008, seg=56,
                     rows=3, thickness=0.004)]
    sway = lambda p: 1.015 + 0.030 * math.sin(p)
    parts.append(K.sheet("SwordBelt", FAULD, sway, lambda p: sway(p) + 0.026, col, leather,
                         offset=0.013, seg=56, rows=3, thickness=0.004))
    pc = FAULD.point(1.03, math.pi * 0.72, 0.02)
    parts.append(K.box("Pouch", (pc.x, pc.y, pc.z - 0.03), (0.075, 0.045, 0.085), col))
    parts[-1].data.materials.append(leather)
    # The belt buckle: a gilt frame and tongue at the front.
    bc = FAULD.point(sum(BELT) / 2, 0.0, 0.013)
    t = (FAULD.point(sum(BELT) / 2, 0.01, 0.013) - FAULD.point(sum(BELT) / 2, -0.01, 0.013)).normalized()
    up = Vector((0.0, 0.0, 1.0))
    hw, hh, r = 0.022, 0.021, 0.004
    loop = []
    for i, (sx2, sy2) in enumerate(((1, 1), (-1, 1), (-1, -1), (1, -1))):
        side = bc + t * (sx2 * (hw + r)) + up * (sy2 * hh)
        topp = bc + t * (sx2 * hw) + up * (sy2 * (hh + r))
        loop += [side, topp] if i % 2 == 0 else [topp, side]
    parts.append(K.tube("Buckle", loop, r, col, bright, closed=True, sides=6))
    parts.append(K.tube("BuckleTongue", [bc - up * hh, bc + up * (hh * 0.6)], r * 0.7, col,
                        bright, sides=6))
    out.append(K.join("Faulds", parts))

    # Tassets: two gold lames over each hip.
    parts = []
    for i, (h0, h1, off) in enumerate(TASSETS):
        parts.append(K.sheet("Tasset%d" % i, TASSET, h0, h1, col, etched, offset=off, seg=20,
                             rows=5, phi0=TASSET_ARC[0], phi1=TASSET_ARC[1], inner=void,
                             thickness=0.003))
        parts += K.edge("TassetRim%d" % i, TASSET, h0 + 0.003, col, bright, seg=20,
                        radius=0.0035, offset=off + 0.0005, phi0=TASSET_ARC[0],
                        phi1=TASSET_ARC[1])
    tasset_l = K.join("Tasset_l", parts)
    out += [tasset_l, K.mirror_x(tasset_l, "Tasset_r")]

    # Gold mail skirt with a jagged hem.
    skirt = K.sheet("MailSkirt", SKIRT, K.tatter(0.035, 0.0, 0.80), MAIL_TOP, col, mail,
                    offset=0.009, seg=72, rows=10, thickness=0.004)
    K.skin_weights(skirt, arm, K.skirt_weights(1.0, 0.75))
    out.append(skirt)

    # The red front skirt and the cream back cloth, both split per thigh.
    for name, centre, half, low, seed, m in (
            ("SkirtFront", 0.0, RED_FRONT, 0.66, 0.7, red),
            ("SkirtBack", math.pi, CREAM_BACK, 0.56, 2.1, cream)):
        hem = K.tatter(0.06, seed, low)
        flaps = []
        for i, (p0, p1) in enumerate(((centre + 0.03, centre + half),
                                      (centre - half, centre - 0.03))):
            flaps.append(K.sheet("%s%d" % (name, i), SKIRT, hem, MAIL_TOP - 0.01, col, m,
                                 offset=0.013, seg=20, rows=12, phi0=p0, phi1=p1,
                                 thickness=0.003))
        t = K.join(name, flaps)
        K.skin_weights(t, arm, lambda co: {"pelvis": 1.0 - (d := 0.7 * K._smooth((1.04 - co.z) / 0.2)),
                                           ("thigh_l" if co.x > 0 else "thigh_r"): d})
        out.append(t)

    # The cape: cream, hung at the back below the pauldrons, torn hem.
    cape = K.sheet("Cape", CAPE, K.tatter(0.12, 1.3, 0.40), CAPE_TOP, col, cream, seg=72,
                   rows=26, phi0=math.pi - CAPE_ARC, phi1=math.pi + CAPE_ARC, thickness=0.003)
    K.ripple(cape, CAPE, lambda h: 0.004 + 0.030 * max(0.0, min(1.0, (1.38 - h) / 0.9)), 8.0,
             0.6)
    K.skin_weights(cape, arm, cape_weights)
    out.append(cape)

    for ob in out:
        print(ob.name, "tris", K.tris(ob), "bbox", [round(v, 3) for v in ob.dimensions])
    return out


if __name__ == "__main__":
    build()
