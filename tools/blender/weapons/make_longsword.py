"""The longsword, matching the knight armor: an aged steel blade with a
fuller, dark steel crossguard and scent-stopper pommel, gilt ferrules and an
etched chappe over the blade root (the knight's Etched borders), a two-hand
leather grip.

Godot sword space (as data/weapons/ expects): grip point at the origin, blade
along -Z, edges +/-X, flats +/-Y. The grip region matches the arming sword's
(guard at -0.047), so its fitted grip transform carries over.
"""
import math

from mathutils import Vector

import weapon_kit as W

NAME = "longsword"
NODE = "Sword"
COLLECTION = "Longsword"

# Blade (z < 0 toward the tip).
BLADE_ROOT = -0.075
TIP = -1.03
POINT_START = -0.88
HW_BASE, HW_POINT = 0.026, 0.0165
HT_BASE, HT_POINT = 0.0034, 0.0016
FULLER_END = -0.64
FULLER_HW, FULLER_D = 0.006, 0.0014
# Crossguard: a bar along X, dipping toward the blade at the tips.
GUARD_TOP = -0.047
GUARD_SPAN = 0.105
# Two-hand grip, then the scent-stopper pommel.
GRIP_END = 0.150
POMMEL_TIP = 0.212


def half_width(z):
    if z >= POINT_START:
        u = min(max((z - BLADE_ROOT) / (POINT_START - BLADE_ROOT), 0.0), 1.0)
        return HW_BASE + (HW_POINT - HW_BASE) * u
    s = min(max((z - POINT_START) / (TIP - POINT_START), 0.0), 1.0)
    return HW_POINT * (1.0 - s ** 1.7)


def half_thick(z):
    if z >= POINT_START:
        u = min(max((z - BLADE_ROOT) / (POINT_START - BLADE_ROOT), 0.0), 1.0)
        return HT_BASE + (HT_POINT - HT_BASE) * u
    s = min(max((z - POINT_START) / (TIP - POINT_START), 0.0), 1.0)
    return HT_POINT * (1.0 - 0.75 * s)


def smoothstep(a, b, x):
    t = min(max((x - a) / (b - a), 0.0), 1.0)
    return t * t * (3.0 - 2.0 * t)


def section(z, scale=1.0):
    """The blade cross-section: edges at +/-x, a flat plateau with a fuller
    groove (12 points, a ring in the xy plane at z)."""
    hw = max(half_width(z), 4e-4) * scale
    t = half_thick(z) * scale
    pw = hw * 0.48
    f = 0.0
    if BLADE_ROOT - 0.012 > z > FULLER_END:
        f = smoothstep(BLADE_ROOT - 0.012, BLADE_ROOT - 0.03, z) \
            * smoothstep(FULLER_END, FULLER_END + 0.06, z)
    fw = min(FULLER_HW * f, pw * 0.8)
    fd = FULLER_D * f
    pts = [(hw, 0.0), (pw, t), (fw, t), (0.0, t - fd), (-fw, t), (-pw, t),
           (-hw, 0.0), (-pw, -t), (-fw, -t), (0.0, -(t - fd)), (fw, -t), (pw, -t)]
    return [Vector((x, y, z)) for x, y in pts]


def _blade(col):
    zs = [BLADE_ROOT + 0.004 + (POINT_START - BLADE_ROOT - 0.004) * i / 44 for i in range(45)]
    zs += [POINT_START + (TIP - POINT_START) * i / 11.0 for i in range(1, 12)]
    W.loft("Blade", [section(z) for z in zs], col, "Steel", caps=True)


def _chappe(col):
    """An etched collar over the blade root (a rainguard), the knight's
    etched border pattern on the sword."""
    rings = []
    for i in range(7):
        u = i / 6.0
        z = BLADE_ROOT + 0.002 - 0.044 * u
        flare = 1.55 - 0.25 * u
        r = section(z, scale=flare)
        rings.append([Vector((p.x, p.y * (2.6 - 0.9 * u), p.z)) for p in r])
    W.loft("Chappe", rings, col, "Etched", caps=True)


def _octagon(x, zc, hz, hy):
    c = 0.35
    pts = [(1, c), (c, 1), (-c, 1), (-1, c), (-1, -c), (-c, -1), (c, -1), (1, -c)]
    return [Vector((x, py * hy, zc + px * hz)) for px, py in pts]


def _guard(col):
    """An octagonal bar along X: a tall centre block, slim arms, small end
    knobs, the arms dipping toward the blade."""
    zc = (GUARD_TOP + BLADE_ROOT) * 0.5
    xs = [0.0, 0.014, 0.019, 0.036, 0.068, 0.088, 0.093, 0.099, GUARD_SPAN]
    hz = [0.0145, 0.0145, 0.0100, 0.0088, 0.0076, 0.0070, 0.0088, 0.0088, 0.0058]
    hy = [0.0115, 0.0115, 0.0085, 0.0074, 0.0064, 0.0060, 0.0078, 0.0078, 0.0050]
    for side, tag in ((-1.0, "_l"), (1.0, "_r")):
        rings = []
        for x, z, y in zip(xs, hz, hy):
            dip = -0.0075 * (x / GUARD_SPAN) ** 2.0
            rings.append(_octagon(x * side, zc + dip, z, y))
        if side < 0:
            rings = [list(reversed(r)) for r in rings]
        W.loft("Guard" + tag, rings, col, "Gilt", caps=True)


def _ferrule(col, name, z0, z1):
    W.revolve(name, [(0.0150, z0), (0.0170, z0 + (z1 - z0) * 0.25),
                     (0.0170, z0 + (z1 - z0) * 0.75), (0.0150, z1)],
              col, "Gilt")


def _grip(col):
    """Leather over a cord wrap: waisted for two hands, a helical ridge."""
    z0, z1 = GUARD_TOP + 0.010, GRIP_END - 0.010
    rings = []
    n, seg, pitch = 90, 20, 0.0085
    for i in range(n + 1):
        u = i / n
        z = z0 + (z1 - z0) * u
        swell = 1.0 + 0.05 * math.sin(math.pi * u) - 0.06 * math.sin(math.pi * u) ** 6
        ring = []
        for a in W.angles(seg):
            phase = 2.0 * math.pi * (z / pitch) - a
            ridge = 1.0 + 0.045 * (0.5 + 0.5 * math.cos(phase)) ** 4
            rx = (0.0150 - 0.0030 * u) * swell * ridge
            ry = (0.0102 - 0.0022 * u) * swell * ridge
            ring.append(Vector((math.cos(a) * rx, math.sin(a) * ry, z)))
        rings.append(ring)
    W.loft("Grip", rings, col, "Leather")
    _ferrule(col, "Ferrule_b", GUARD_TOP + 0.001, GUARD_TOP + 0.013)
    _ferrule(col, "Ferrule_t", GRIP_END - 0.013, GRIP_END - 0.001)


def _pommel(col):
    """A faceted gilt scent-stopper with a dark tang button."""
    prof = [(0.0105, GRIP_END - 0.002), (0.0150, GRIP_END + 0.014),
            (0.0185, GRIP_END + 0.030), (0.0185, GRIP_END + 0.040),
            (0.0115, POMMEL_TIP - 0.008), (0.0085, POMMEL_TIP - 0.004)]
    W.revolve("Pommel", prof, col, "Gilt", seg=8, smooth=False)
    W.revolve("Pommel_button", [(0.0060, POMMEL_TIP - 0.006), (0.0068, POMMEL_TIP - 0.002),
                                (0.0045, POMMEL_TIP)], col, "DarkSteel", seg=8)


def sockets():
    return {
        "Socket_Grip": (0.0, 0.0, 0.0),
        "Socket_Tip": (0.0, 0.0, TIP),
        "Socket_Edge_Start": (half_width(-0.105), 0.0, -0.105),
        "Socket_Edge_End": (half_width(POINT_START), 0.0, POINT_START),
    }


def build():
    col = W.collection(COLLECTION)
    _blade(col)
    _chappe(col)
    _guard(col)
    _grip(col)
    _pommel(col)
    return col
