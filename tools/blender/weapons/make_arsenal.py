"""Ten more melee weapons, picked from medievalwarfare.info/weapons.htm for
variety (bladed / blunt / polearm), at realistic sizes relative to the
arming sword (0.92 m) and the longsword (1.24 m):

  rondel dagger 0.39   falchion 0.93        Danish axe 1.25
  flanged mace 0.68    morningstar 0.75     war hammer 0.66
  flail 0.62 + chain   spear 2.10           halberd 2.05
  quarterstaff 1.90

All share the sword's Godot space: grip point at the origin, business end
along -Z, so the arming sword's fitted grip transform carries over. Each
entry in WEAPONS is a module-like namespace weapon_export.export accepts.
"""
import math
from types import SimpleNamespace

from mathutils import Vector

import weapon_kit as W


# ---------------------------------------------------------------- helpers

def _basis(direction):
    n = Vector(direction).normalized()
    up = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((1, 0, 0))
    t1 = n.cross(up).normalized()
    t2 = n.cross(t1).normalized()
    return n, t1, t2


def spike(name, p, direction, length, radius, col, material="Steel", seg=8):
    """A cone from p along direction."""
    p = Vector(p)
    n, t1, t2 = _basis(direction)
    base = [p + t1 * math.cos(a) * radius + t2 * math.sin(a) * radius
            for a in W.angles(seg)]
    tip = [p + n * length + t1 * math.cos(a) * radius * 0.02
           + t2 * math.sin(a) * radius * 0.02 for a in W.angles(seg)]
    return W.loft(name, [base, tip], col, material, caps=True)


def haft(name, col, z_head, z_butt, r, material="Wood", seg=10):
    """A plain shaft along Z (z_head < z_butt), capped."""
    return W.revolve(name, [(r * 0.92, z_head), (r, z_head + 0.02),
                            (r, z_butt - 0.02), (r * 0.92, z_butt)],
                     col, material, seg=seg)


def grip_wrap(name, col, z0, z1, r, material="Leather"):
    """A slightly swollen leather sleeve over the hand's stretch of haft."""
    zm = (z0 + z1) / 2.0
    return W.revolve(name, [(r, z0), (r + 0.0022, zm), (r, z1)],
                     col, material, seg=12)


def _rect_ring_x(x, half_y, z0, z1):
    """A 6-point ring in the plane normal to X: thin in Y, tall in Z."""
    zm = (z0 + z1) / 2.0
    return [Vector((x, 0.0, z0)), Vector((x, half_y, z0 * 0.35 + zm * 0.65)),
            Vector((x, half_y, z1 * 0.35 + zm * 0.65)), Vector((x, 0.0, z1)),
            Vector((x, -half_y, z1 * 0.35 + zm * 0.65)),
            Vector((x, -half_y, z0 * 0.35 + zm * 0.65))]


# ---------------------------------------------------------------- weapons

def _dagger(col):
    # Stiff triangular thrusting blade.
    rings = []
    root, tip = -0.030, -0.280
    for k in range(10):
        u = k / 9.0
        z = root + (tip - root) * u
        w = 0.0115 * (1.0 - u) ** 1.15 + 0.0004
        t = 0.0028 * (1.0 - u) + 0.0005
        rings.append([Vector((w, 0, z)), Vector((0, t, z)),
                      Vector((-w, 0, z)), Vector((0, -t, z))])
    W.loft("Blade", rings, col, "Steel", caps=True)
    # Rondel guard and pommel: the two discs the name comes from.
    W.revolve("Guard", [(0.004, -0.030), (0.0205, -0.027), (0.0205, -0.020),
                        (0.004, -0.017)], col, "DarkSteel", seg=20)
    W.revolve("Grip", [(0.0105, -0.017), (0.0125, 0.034), (0.0095, 0.085)],
              col, "Wood", seg=10)
    W.revolve("Pommel", [(0.004, 0.085), (0.019, 0.089), (0.019, 0.097),
                         (0.003, 0.101)], col, "DarkSteel", seg=20)


def _falchion(col):
    # Single edge on +X, broad clipped point near the tip.
    rings = []
    root, tip = -0.065, -0.845
    spine_x, spine_t = -0.011, 0.0042
    n = 26
    for k in range(n):
        u = k / (n - 1.0)
        z = root + (tip - root) * u
        w = 0.019 + 0.013 * (u / 0.86) ** 1.3 \
            if u < 0.86 else 0.032 * (1.0 - (u - 0.86) / 0.14) ** 0.8 + 0.001
        sx = spine_x if u < 0.86 else spine_x * (1.0 - (u - 0.86) / 0.14) ** 0.5
        st = spine_t * (1.0 - u * 0.55)
        rings.append([Vector((sx, st / 2, z)), Vector((w * 0.45, st / 3.2, z)),
                      Vector((w, 0, z)), Vector((w * 0.45, -st / 3.2, z)),
                      Vector((sx, -st / 2, z)), Vector((sx - 0.0024, 0, z))])
    W.loft("Blade", rings, col, "Steel", caps=True)
    # Short straight guard, octagonal bar.
    pts = [Vector((x, 0, -0.058)) for x in (-0.044, 0.044)]
    W.tube("Guard", pts, 0.0062, col, "DarkSteel", sides=8)
    W.revolve("Grip", [(0.0125, -0.052), (0.0145, 0.0), (0.0115, 0.052)],
              col, "Leather", seg=12)
    W.revolve("Pommel", [(0.004, 0.052), (0.020, 0.062), (0.020, 0.078),
                         (0.003, 0.086)], col, "DarkSteel", seg=16)


def _danish_axe(col):
    # Two-hand broad axe: 1.25 m haft, thin crescent blade, bearded edge.
    haft("Haft", col, -0.350, 0.900, 0.0155)
    grip_wrap("Grip", col, -0.020, 0.130, 0.0157)
    W.revolve("Collar", [(0.0185, -0.302), (0.0225, -0.292), (0.0225, -0.228),
                         (0.0185, -0.218)], col, "DarkSteel", seg=12)
    rings = []
    stops = [(0.016, 0.030, 0.011), (0.050, 0.046, 0.0050),
             (0.100, 0.072, 0.0028), (0.150, 0.102, 0.0020),
             (0.172, 0.125, 0.0005)]
    for x, half_h, t in stops:
        # The edge end flares into a crescent and drops into a beard.
        beard = 0.30 * max(0.0, x - 0.05)
        zc = -0.265 - beard * 0.45
        rings.append(_rect_ring_x(x, t, zc - half_h - beard, zc + half_h))
    W.loft("Head", rings, col, "Steel", caps=True)


def _flanged_mace(col):
    # All-steel haft, eight radial flanges.
    W.revolve("Haft", [(0.0095, -0.575), (0.011, -0.42), (0.011, 0.125),
                       (0.0095, 0.135)], col, "DarkSteel", seg=12)
    grip_wrap("Grip", col, -0.020, 0.120, 0.0118)
    W.revolve("Core", [(0.013, -0.575), (0.0205, -0.56), (0.0205, -0.44),
                       (0.013, -0.425)], col, "DarkSteel", seg=12)
    for i, a in enumerate(W.angles(8)):
        ca, sa = math.cos(a), math.sin(a)
        t = 0.0042  # flange thickness
        tx, ty = -sa * t / 2, ca * t / 2
        def ring(r, z0, z1):
            return [Vector((ca * r + tx, sa * r + ty, z0)),
                    Vector((ca * r + tx, sa * r + ty, z1)),
                    Vector((ca * r - tx, sa * r - ty, z1)),
                    Vector((ca * r - tx, sa * r - ty, z0))]
        W.loft("Flange_%d" % i,
               [ring(0.019, -0.572, -0.428), ring(0.040, -0.580, -0.420),
                ring(0.0445, -0.527, -0.473)],
               col, "Steel", caps=True)
    W.revolve("Finial", [(0.012, -0.58), (0.0065, -0.60), (0.0006, -0.608)],
              col, "Gilt", seg=12)
    W.revolve("Pommel", [(0.011, 0.135), (0.016, 0.148), (0.0005, 0.162)],
              col, "DarkSteel", seg=12)


def _morningstar(col):
    haft("Haft", col, -0.482, 0.150, 0.0148)
    grip_wrap("Grip", col, -0.015, 0.125, 0.0150)
    W.revolve("Collar", [(0.017, -0.470), (0.020, -0.462), (0.020, -0.436),
                         (0.017, -0.428)], col, "Gilt", seg=12)
    W.revolve("Ball", [(0.0004, -0.582), (0.026, -0.576), (0.045, -0.562),
                       (0.052, -0.530), (0.045, -0.498), (0.026, -0.484),
                       (0.0004, -0.478)], col, "DarkSteel", seg=18)
    k = 0
    c = Vector((0, 0, -0.530))
    dirs = [(math.cos(a), math.sin(a), 0.0) for a in W.angles(6)]
    dirs += [(math.cos(a + 0.52) * 0.7, math.sin(a + 0.52) * 0.7, s * 0.72)
             for s in (1.0, -1.0) for a in W.angles(3)]
    dirs += [(0.0, 0.0, -1.0)]
    for d in dirs:
        n = Vector(d).normalized()
        spike("Spike_%d" % k, c + n * 0.044, n, 0.047, 0.0115, col)
        k += 1


def _war_hammer(col):
    # Horseman's hammer: face on +X, curved beak on -X, top spike.
    W.revolve("Haft", [(0.0085, -0.520), (0.010, -0.40), (0.010, 0.125),
                       (0.0085, 0.135)], col, "DarkSteel", seg=12)
    grip_wrap("Grip", col, -0.020, 0.120, 0.0108)
    W.revolve("Socket", [(0.0125, -0.545), (0.0155, -0.535), (0.0155, -0.470),
                         (0.0125, -0.460)], col, "Steel", seg=12)
    # Hammer block with a slightly flared, milled face.
    def sq(x, h):
        c = []
        for a in W.angles(8):
            c.append(Vector((x, math.cos(a + math.pi / 8) * h,
                             -0.5075 + math.sin(a + math.pi / 8) * h)))
        return c
    W.loft("Block", [sq(0.014, 0.0145), sq(0.052, 0.0145), sq(0.060, 0.0175)],
           col, "Steel", caps=True)
    pts, radii = [], []
    for k in range(7):
        u = k / 6.0
        pts.append(Vector((-0.013 - 0.078 * u, 0.0,
                           -0.5075 - 0.052 * u * u)))
        radii.append(0.0112 * (1.0 - u) + 0.0016)
    W.tube("Beak", pts, 0.011, col, "Steel", sides=8, radii=radii)
    spike("TopSpike", (0.0, 0.0, -0.545), (0, 0, -1), 0.055, 0.0085, col)
    W.revolve("Pommel", [(0.010, 0.135), (0.0145, 0.147), (0.0005, 0.159)],
              col, "DarkSteel", seg=12)


def _flail(col):
    haft("Haft", col, -0.498, 0.120, 0.0135)
    grip_wrap("Grip", col, -0.018, 0.115, 0.0137)
    W.revolve("Cap", [(0.0145, -0.498), (0.0165, -0.508), (0.0165, -0.520),
                      (0.009, -0.528)], col, "DarkSteel", seg=12)
    # Staple, then four links, alternating planes, then the spiked ball.
    stpl = [Vector((math.cos(a) * 0.0135, 0, -0.528 - math.sin(a) * 0.0135))
            for a in [math.pi * k / 7 for k in range(8)]]
    W.tube("Staple", stpl, 0.0035, col, "DarkSteel", sides=6)
    for i in range(4):
        zc = -0.556 - 0.030 * i
        ring = []
        for a in W.angles(12):
            x, z = math.cos(a) * 0.0105, zc + math.sin(a) * 0.016
            p = Vector((x, 0, z)) if i % 2 == 0 else Vector((0, x, z))
            ring.append(p)
        W.tube("Link_%d" % i, ring, 0.0036, col, "Steel", closed=True, sides=6)
    W.revolve("Ball", [(0.0004, -0.712), (0.022, -0.706), (0.038, -0.692),
                       (0.044, -0.664), (0.038, -0.636), (0.022, -0.624),
                       (0.0004, -0.618)], col, "DarkSteel", seg=16)
    c = Vector((0, 0, -0.665))
    dirs = [(math.cos(a), math.sin(a), 0.15) for a in W.angles(5)]
    dirs += [(math.cos(a + 0.6) * 0.6, math.sin(a + 0.6) * 0.6, -0.8)
             for a in W.angles(3)]
    dirs += [(0, 0, -1)]
    for k, d in enumerate(dirs):
        n = Vector(d).normalized()
        spike("Spike_%d" % k, c + n * 0.036, n, 0.034, 0.009, col)


def _spear(col):
    haft("Haft", col, -1.000, 0.850, 0.0145)
    grip_wrap("Grip", col, -0.065, 0.065, 0.0147)
    W.revolve("Butt", [(0.0148, 0.850), (0.012, 0.878), (0.0006, 0.900)],
              col, "DarkSteel", seg=10)
    W.revolve("SocketC", [(0.0155, -1.000), (0.0175, -1.015), (0.0115, -1.075),
                          (0.0095, -1.085)], col, "Steel", seg=10)
    spike("Wing_r", (0.014, 0, -1.028), (1, 0, -0.25), 0.035, 0.0065, col)
    spike("Wing_l", (-0.014, 0, -1.028), (-1, 0, -0.25), 0.035, 0.0065, col)
    rings = []
    for k in range(9):
        u = k / 8.0
        z = -1.085 - 0.165 * u
        w = 0.0145 + 0.0135 * math.sin(min(u * 1.45, 1.0) * math.pi) * (1 - u * 0.4)
        if u > 0.999:
            w = 0.0006
        t = 0.0036 * (1.0 - u * 0.8) + 0.0005
        rings.append([Vector((w, 0, z)), Vector((0, t, z)),
                      Vector((-w, 0, z)), Vector((0, -t, z))])
    rings.append([Vector((0.0006, 0, -1.255)), Vector((0, 0.0005, -1.255)),
                  Vector((-0.0006, 0, -1.255)), Vector((0, -0.0005, -1.255))])
    W.loft("Blade", rings, col, "Steel", caps=True)


def _halberd(col):
    haft("Haft", col, -1.050, 0.750, 0.0160, seg=8)
    grip_wrap("Grip", col, -0.065, 0.065, 0.0162)
    W.revolve("SocketC", [(0.0175, -1.050), (0.0195, -1.038), (0.0195, -0.975),
                          (0.0168, -0.965)], col, "DarkSteel", seg=10)
    for s in (1.0, -1.0):
        W.tube("Langet_%d" % (s > 0),
               [Vector((0, s * 0.0168, -1.040)), Vector((0, s * 0.0168, -0.700))],
               0.0035, col, "DarkSteel", sides=6)
    # Axe blade on +X, convex edge.
    rings = []
    stops = [(0.030, 0.052, 0.0085), (0.080, 0.062, 0.0042),
             (0.135, 0.072, 0.0022), (0.162, 0.080, 0.0005)]
    for x, half_h, t in stops:
        bulge = 0.014 * max(0.0, (x - 0.03)) / 0.13
        rings.append(_rect_ring_x(x, t, -1.105 - half_h - bulge,
                                  -1.105 + half_h + bulge))
    W.loft("Blade", rings, col, "Steel", caps=True)
    # Rear beak.
    pts, radii = [], []
    for k in range(6):
        u = k / 5.0
        pts.append(Vector((-0.022 - 0.118 * u, 0.0, -1.105 - 0.040 * u * u)))
        radii.append(0.0115 * (1.0 - u) + 0.0018)
    W.tube("Beak", pts, 0.011, col, "Steel", sides=8, radii=radii)
    # Quadrangular top spike.
    sp = []
    for z, r in ((-1.050, 0.0130), (-1.090, 0.0105), (-1.330, 0.0006)):
        sp.append([Vector((r, 0, z)), Vector((0, r, z)),
                   Vector((-r, 0, z)), Vector((0, -r, z))])
    W.loft("Spike", sp, col, "Steel", caps=True)


def _quarterstaff(col):
    # Plain oak staff, slight middle swell, iron-shod ends.
    W.revolve("Staff", [(0.0135, -0.950), (0.0160, -0.300), (0.0168, 0.0),
                        (0.0160, 0.300), (0.0135, 0.950)], col, "Wood", seg=12)
    for s, nm in ((-1.0, "Shoe_t"), (1.0, "Shoe_b")):
        z0, z1 = 0.950 * s, 0.885 * s
        W.revolve(nm, [(0.0140, z0), (0.0150, z0 - s * 0.004),
                       (0.0142, z1)], col, "DarkSteel", seg=12)


# ---------------------------------------------------------------- registry

def _entry(name, node, collection, builder, tip, edge=None):
    def build():
        col = W.collection(collection)
        builder(col)
        return col

    def sockets():
        s = {"Socket_Grip": (0.0, 0.0, 0.0), "Socket_Tip": tip}
        if edge:
            s["Socket_Edge_Start"], s["Socket_Edge_End"] = edge
        return s

    return SimpleNamespace(NAME=name, NODE=node, COLLECTION=collection,
                           build=build, sockets=sockets)


WEAPONS = [
    _entry("rondel_dagger", "Dagger", "RondelDagger", _dagger, (0, 0, -0.280),
           edge=((0.009, 0, -0.06), (0.001, 0, -0.27))),
    _entry("falchion", "Falchion", "Falchion", _falchion, (0, 0, -0.845),
           edge=((0.024, 0, -0.12), (0.004, 0, -0.83))),
    _entry("danish_axe", "DanishAxe", "DanishAxe", _danish_axe,
           (0.178, 0, -0.325), edge=((0.178, 0, -0.21), (0.178, 0, -0.44))),
    _entry("flanged_mace", "FlangedMace", "FlangedMace", _flanged_mace,
           (0, 0, -0.608)),
    _entry("morningstar", "Morningstar", "Morningstar", _morningstar,
           (0, 0, -0.625)),
    _entry("war_hammer", "WarHammer", "WarHammer", _war_hammer,
           (0.060, 0, -0.5075)),
    _entry("flail", "Flail", "Flail", _flail, (0, 0, -0.745)),
    _entry("spear", "Spear", "Spear", _spear, (0, 0, -1.255)),
    _entry("halberd", "Halberd", "Halberd", _halberd, (0, 0, -1.330),
           edge=((0.182, 0, -1.01), (0.182, 0, -1.21))),
    _entry("quarterstaff", "Quarterstaff", "Quarterstaff", _quarterstaff,
           (0, 0, -0.950)),
]


def build_all():
    return [w.build() for w in WEAPONS]
