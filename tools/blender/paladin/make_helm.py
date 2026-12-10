# The paladin's helm (inspiration/Paladin.png, HELM views): a rounded gold
# skull under ONE flat front plate — crown band, central peak with a lozenge
# frame, V-brow and nasal bar are a single engraved piece, gem-set all round.
# The face is one dark opening: wedge-shaped eye gaps between the plate's brow
# edge and big engraved cheek plates. Feathered wings rise steeply from the
# band's temples; a slim two-lame neck guard behind. Rides `Head`.
#
# Live:     exec(open(p).read(), {"__file__": p, "__name__": "__main__"})
# Headless: Blender -b --python tools/blender/paladin/make_helm.py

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

SEG = 48

# Head (bind pose): x +-0.087, y -0.118..0.112, z 1.551..1.829. Rounder than
# the knight's: a bowl skull, cheeks closing toward the chin.
SKULL = K.Profile([
    # h      a      f      b      y0     nf    nb
    (1.520, 0.100, 0.112, 0.118, 0.004, 1.9, 2.1),
    (1.560, 0.104, 0.122, 0.122, 0.000, 1.8, 2.1),
    (1.620, 0.110, 0.136, 0.130, 0.000, 1.7, 2.1),
    (1.680, 0.114, 0.140, 0.136, 0.000, 1.8, 2.1),
    (1.730, 0.115, 0.136, 0.138, 0.000, 1.9, 2.1),
    (1.780, 0.110, 0.124, 0.132, 0.000, 2.0, 2.1),
    (1.820, 0.094, 0.104, 0.114, 0.000, 2.0, 2.0),
    (1.850, 0.062, 0.068, 0.076, 0.000, 2.0, 2.0),
    (1.866, 0.026, 0.028, 0.032, 0.000, 2.0, 2.0),
])
SKULL_TOP = 1.870
SKULL_BOTTOM = 1.525
NAPE = 0.030

# The front plate keeps the skull's shape below the band and carries on
# upward where the dome closes, so its peak can stand above the crown.
PLATE = K.Profile([
    (1.520, 0.100, 0.112, 0.118, 0.004, 1.9, 2.1),
    (1.560, 0.104, 0.122, 0.122, 0.000, 1.8, 2.1),
    (1.620, 0.110, 0.136, 0.130, 0.000, 1.7, 2.1),
    (1.680, 0.114, 0.140, 0.136, 0.000, 1.8, 2.1),
    (1.730, 0.115, 0.136, 0.138, 0.000, 1.9, 2.1),
    (1.780, 0.110, 0.124, 0.132, 0.000, 2.0, 2.1),
    (1.860, 0.098, 0.106, 0.116, 0.000, 2.0, 2.0),
    (1.920, 0.094, 0.096, 0.102, 0.000, 2.0, 2.0),
    (2.010, 0.092, 0.088, 0.094, 0.000, 2.0, 2.0),
])

BAND_TOP = 1.838        # the band's top edge at the sides
BAND_LOW = 1.700        # its bottom edge at the sides
V_POINT = 1.640         # the brow V above the nasal
NASAL_PHI = 0.165       # the nasal bar's half width, as an angle
NASAL_BOT = 1.532
PEAK_TOP = 2.002        # the central peak's tip
PLATE_OFF = 0.0100


def skull_low(phi):
    """Dips over the nape, and to a slight chin point at the front."""
    return (SKULL_BOTTOM - NAPE * max(0.0, -math.cos(phi)) ** 1.5
            - 0.016 * _peak(phi, 0.55) ** 1.8)


def _peak(phi, arc):
    return max(0.0, 1.0 - abs(math.atan2(math.sin(phi), math.cos(phi))) / arc)


def _wrap(phi):
    return abs(math.atan2(math.sin(phi), math.cos(phi)))


def plate_hi(phi):
    """The plate's top edge: a tall central peak, two pairs of small
    crenellation points along the band."""
    h = BAND_TOP
    h += (PEAK_TOP - BAND_TOP) * _peak(phi, 0.32) ** 1.15
    for p in (0.62, 1.18):
        h += 0.042 * _peak(phi - p, 0.15) ** 1.1
        h += 0.042 * _peak(phi + p, 0.15) ** 1.1
    return h


def plate_lo(phi):
    """The plate's bottom edge: band at the sides and back, dipping to the
    brow V, then plunging down the nasal bar at the front."""
    a = _wrap(phi)
    if a < NASAL_PHI:
        return NASAL_BOT
    t = min(1.0, (a - NASAL_PHI) / 0.60)
    return V_POINT + (BAND_LOW - V_POINT) * t ** 0.8


def cheek_hi(a):
    """A cheek plate's top edge rises going outward: the eye gap under the
    brow is widest at the nasal and pinches shut at the temple."""
    t = (a - 0.26) / 0.86
    return 1.610 + 0.095 * max(0.0, min(1.0, t)) ** 0.85


def cheek_lo(a):
    """Its lower edge sweeps down to a rounded point below the jaw."""
    return 1.550 - 0.045 * max(0.0, 1.0 - abs(a - 0.42) / 0.48) ** 1.2


def phi_at_x(profile, h, x):
    """The phi (0..pi/2) where the profile's surface reaches that x."""
    lo, hi = 0.0, math.pi / 2
    for _ in range(28):
        mid = (lo + hi) / 2
        if profile.point(h, mid).x < x:
            lo = mid
        else:
            hi = mid
    return (lo + hi) / 2


def front_plate(col, etched, bright):
    """The one-piece front: crown band, peak, brow V and nasal, with bright
    rims tracing both edges and the gems set straight into it."""
    parts = [K.sheet("FrontPlate", PLATE, plate_lo, plate_hi, col, etched,
                     offset=PLATE_OFF, seg=128, rows=7, thickness=0.004)]
    n = 160
    for which, fn, dz in (("PlateRimLow", plate_lo, 0.003),
                          ("PlateRimHigh", plate_hi, -0.003)):
        pts = [PLATE.point(fn(p) + dz, p, PLATE_OFF + 0.0012)
               for p in (2 * math.pi * i / n - math.pi for i in range(n))]
        parts.append(K.tube(which, pts, 0.0028, col, bright, closed=True, sides=6))
    # The lozenge frame on the peak, its gem, and the band's stones.
    loz = [PLATE.point(z, p, PLATE_OFF + 0.0022)
           for z, p in ((1.856, 0.0), (1.908, 0.28), (1.960, 0.0), (1.908, -0.28))]
    parts.append(K.tube("PeakLozenge", loz, 0.0045, col, bright, closed=True, sides=6))
    c = PLATE.point(1.908, 0.0, PLATE_OFF + 0.002)
    nrm = (PLATE.point(1.908, 0.0, PLATE_OFF + 0.03) - c).normalized()
    parts += PK.gem("PeakGem", c, nrm, 0.0105, col, "GemRed", ry=0.0150, up=(0, 0, 1))
    c = PLATE.point(1.765, 0.0, PLATE_OFF + 0.002)
    nrm = (PLATE.point(1.765, 0.0, PLATE_OFF + 0.03) - c).normalized()
    parts += PK.gem("BandGem", c, nrm, 0.0160, col, "GemRed", ry=0.0270, up=(0, 0, 1))
    spots = [(1.772, p) for p in (-0.92, -0.58, -0.30, 0.30, 0.58, 0.92)]
    parts += PK.gem_row("BandGemS", PLATE, spots, 0.0080, col,
                        ("GemBlue", "GemRed", "GemBlue", "GemBlue", "GemRed", "GemBlue"),
                        off=PLATE_OFF + 0.002)
    spots = [(1.848, p) for p in (-1.18, -0.62, 0.62, 1.18)]
    parts += PK.gem_row("PointGem", PLATE, spots, 0.0052, col,
                        ("GemBlue", "GemRed", "GemRed", "GemBlue"), off=PLATE_OFF + 0.002)
    return parts


def wing(col, gold, sx):
    """One temple wing, rising steeply from the band: a solid blade under two
    rows of shingled feathers, and a scroll volute at the root."""
    B = Vector((sx * 0.100, -0.045, 1.765))
    n0 = Vector((sx * 0.72, -0.28, 0.36)).normalized()
    e_back = (Vector((0, 1, 0)) - n0 * n0.y).normalized()
    e_up = n0.cross(e_back)
    if e_up.z < 0:
        e_up = -e_up
    parts = []

    def fan(k, n, lead=-0.10, sweep=1.50):
        """u 0 = the long near-vertical inner feather beside the peak; u 1 =
        the short near-horizontal outer one, as on the sheet."""
        u = k / (n - 1)
        b = lead + sweep * u
        d = (e_up * math.cos(b) + e_back * math.sin(b)
             + n0 * (0.20 + 0.34 * u)).normalized()
        return u, d, 0.230 - 0.125 * u ** 1.2

    def feather(name, root, d, L, w, curl, thick=0.0035):
        chord = d.cross(n0).normalized()
        pts, widths, dirs = [], [], []
        for i in range(6):
            t = i / 5.0
            p = root + d * (L * t) + e_back * (0.10 * L * t * t) - n0 * (curl * L * t * t)
            pts.append(p)
            widths.append(w * (0.55 + 0.50 * math.sin(math.pi * t) ** 0.7))
            dirs.append(chord)
        widths[-1] = w * 0.45            # a rounded tip, not a needle
        return PK.ribbon(name, pts, widths, dirs, col, gold, thickness=thick)

    # A solid blade under the feathers, so the silhouette reads as one wing.
    rings = []
    for k in range(10):
        u, d, L = fan(k, 10)
        r0 = B + e_back * (0.040 * u) - e_up * (0.018 * u) - n0 * 0.004
        bow = e_back * (0.10 * L * 0.85 ** 2)
        rings.append([r0 + d * (L * 0.04), r0 + d * (L * 0.90) + bow])
    blade = K.loft("WingBlade", rings, col, gold, closed=False)
    K.solidify(blade, 0.005, offset=0.0)
    K.apply_all(blade)
    parts.append(blade)

    N = 10
    for k in range(N):
        u, d, L = fan(k, N)
        root = B + e_back * (0.040 * u) - e_up * (0.018 * u) + n0 * (0.0022 * (N - k))
        parts.append(feather("Primary%d" % k, root, d, L, 0.034, 0.05 + 0.02 * u))
    # Coverts: a shorter row lying over the primaries' roots.
    M = 7
    for k in range(M):
        u, d, L = fan(k, M, lead=-0.06, sweep=1.40)
        root = B + e_back * (0.034 * u) - e_up * (0.014 * u) + n0 * (0.0022 * (M - k) + 0.007)
        parts.append(feather("Covert%d" % k, root, d, L * 0.48, 0.032, 0.03 + 0.02 * u,
                             thick=0.003))
    # The volute: a gilt scroll coiled at the root.
    vc = B + e_back * 0.004 - e_up * 0.002 + n0 * 0.014
    pts, radii = [], []
    for i in range(14):
        t = i / 13.0
        ang = t * math.pi * 1.7 - 0.6
        r = 0.018 * (1.0 - 0.72 * t)
        pts.append(vc + e_up * (r * math.sin(ang)) - e_back * (r * math.cos(ang)))
        radii.append(1.0 - 0.45 * t)
    parts.append(K.tube("Volute", pts, 0.0050, col, PK.mat("GoldBright"), sides=6,
                        radii=radii))
    return parts


def build():
    K.ensure_mannequin()
    col = K.collection("Helm")
    K.clear_collection(col)
    gold, etched, void = PK.mat("Gold"), PK.mat("GoldEtched"), PK.mat("PVoid")
    bright = PK.mat("GoldBright")

    # Skull: one shell, dark inside, the whole face cut open between the
    # cheek plates (the plate's nasal bar divides the dark).
    top = SKULL.st[-1][0]
    phis = [2 * math.pi * i / SEG for i in range(SEG)]
    rings = [[SKULL.point(skull_low(p) + (top - skull_low(p)) * t / 27, p) for p in phis]
             for t in range(28)]
    shell = K.loft("Skull", rings, col, gold, cap_top=Vector((0, 0, SKULL_TOP)))
    shell.data.materials.append(void)
    sol = K.solidify(shell, 0.003)
    sol.material_offset = 1
    sol.material_offset_rim = 0
    K.apply_all(shell)
    K.cut(shell, [K.box("face", (0, -0.14, 1.600), (0.150, 0.16, 0.210), col)])
    parts = [shell]

    # Gilt rim along the lower edge, round the back half only.
    parts += K.edge("Rim", SKULL, lambda p: skull_low(p) + 0.003, col, bright, radius=0.0035,
                    seg=SEG, keep=lambda pt: pt.y > -0.06 or abs(pt.x) > 0.095)

    # Cheek plates: big etched plates, tops rising outward under the brow so
    # the eye gaps are wedges, open at the nasal, shut at the temple.
    for s in (-1, 1):
        lo_f = lambda p: cheek_lo(_wrap(p))
        hi_f = lambda p: cheek_hi(_wrap(p))
        p0, p1 = s * 0.26, s * 1.12
        parts.append(K.sheet("Cheek", SKULL, lo_f, hi_f, col, etched, offset=0.006,
                             seg=10, rows=7, phi0=p0, phi1=p1, thickness=0.0025))
        frame = []
        for i in range(8):
            a = 0.26 + (1.12 - 0.26) * i / 7
            frame.append(SKULL.point(cheek_hi(a), s * a, 0.0075))
        for i in range(1, 8):
            a = 1.12 - (1.12 - 0.26) * i / 7
            frame.append(SKULL.point(cheek_lo(a), s * a, 0.0075))
        parts.append(K.tube("CheekTrim", frame, 0.0022, col, bright, closed=True, sides=6))

    parts += front_plate(col, etched, bright)
    parts += wing(col, gold, 1)
    parts += wing(col, gold, -1)

    # Neck guard: two slim lames round the back.
    guard = K.Profile([
        (1.400, 0.148, 0.075, 0.170, 0.020, 2.0, 2.0),
        (1.460, 0.126, 0.085, 0.148, 0.012, 2.0, 2.0),
        (1.520, 0.108, 0.094, 0.126, 0.005, 2.0, 2.1),
        (1.560, 0.100, 0.104, 0.118, 0.002, 1.9, 2.1),
    ])
    for i, (h0, h1, off) in enumerate(((1.486, 1.558, 0.004), (1.408, 1.498, 0.010))):
        parts.append(K.sheet("NeckGuard%d" % i, guard, h0, h1, col, etched, offset=off,
                             seg=28, rows=5, phi0=math.pi - 1.0, phi1=math.pi + 1.0,
                             inner=void, thickness=0.003))
        parts += K.edge("NeckGuardRim%d" % i, guard, h0 + 0.003, col, bright, radius=0.003,
                        offset=off + 0.0005, seg=28, phi0=math.pi - 1.0, phi1=math.pi + 1.0)

    helm = K.join("Helm", parts)
    print(helm.name, "tris", K.tris(helm), "bbox", [round(v, 3) for v in helm.dimensions])
    return helm


if __name__ == "__main__":
    build()
