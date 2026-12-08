# Procedural "aged" shaders for the armor, in the inspiration's look: dark warm
# gunmetal with grime in the hollows and worn bright edges, tarnished etched
# gilt, dark mail, dirty cloth and leather. They are baked to textures for the
# game (armor_bake.py); everything here reads Object coordinates, so the
# pattern sticks to the piece when it moves.
#
# Edge wear uses Geometry > Pointiness and AO, which only Cycles evaluates:
# preview and bake with Cycles.

import bpy


class G:
    """A tiny node-graph builder."""

    def __init__(self, mat):
        self.nt = mat.node_tree
        self.nt.nodes.clear()
        self.x = 0
        self.out = self.node("ShaderNodeOutputMaterial")
        self.bsdf = self.node("ShaderNodeBsdfPrincipled")
        self.link(self.bsdf.outputs[0], self.out.inputs["Surface"])
        tc = self.node("ShaderNodeTexCoord")
        self.co = tc.outputs["Object"]

    def node(self, kind, **props):
        n = self.nt.nodes.new(kind)
        n.location = (self.x, 0)
        self.x -= 220
        for k, v in props.items():
            setattr(n, k, v)
        return n

    def link(self, a, b):
        self.nt.links.new(a, b)

    def _in(self, n, name, kind=None):
        for i in n.inputs:
            if i.name == name and (kind is None or i.type == kind) and i.enabled:
                return i
        for i in n.inputs:
            if i.name == name and (kind is None or i.type == kind):
                return i
        raise KeyError(name)

    def _set(self, sock, v):
        if hasattr(v, "is_linked") or hasattr(v, "links"):
            self.link(v, sock)
        elif isinstance(v, (tuple, list)):
            sock.default_value = tuple(v) + ((1.0,) if len(v) == 3 and len(sock.default_value) == 4 else ())
        else:
            sock.default_value = v

    def noise(self, scale, detail=6.0, rough=0.55, distortion=0.0, vector=None):
        n = self.node("ShaderNodeTexNoise")
        self.link(vector or self.co, n.inputs["Vector"])
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough
        n.inputs["Distortion"].default_value = distortion
        return n.outputs["Fac"]

    def ramp(self, fac, a, b, lo=0.0, hi=1.0):
        """Float fac remapped lo..hi -> a..b (clamped)."""
        n = self.node("ShaderNodeMapRange", clamp=True)
        self.link(fac, n.inputs["Value"])
        n.inputs["From Min"].default_value = lo
        n.inputs["From Max"].default_value = hi
        n.inputs["To Min"].default_value = a
        n.inputs["To Max"].default_value = b
        return n.outputs["Result"]

    def math(self, op, a, b=0.0, clamp=True):
        n = self.node("ShaderNodeMath", operation=op, use_clamp=clamp)
        self._set(n.inputs[0], a)
        self._set(n.inputs[1], b)
        return n.outputs[0]

    def mix(self, fac, a, b):
        n = self.node("ShaderNodeMix", data_type="RGBA")
        self._set(self._in(n, "Factor", "VALUE"), fac)
        self._set(self._in(n, "A", "RGBA"), a)
        self._set(self._in(n, "B", "RGBA"), b)
        for o in n.outputs:
            if o.type == "RGBA":
                return o

    def cavity(self, distance=0.012):
        """1 in hollows and crevices, 0 on open surfaces."""
        n = self.node("ShaderNodeAmbientOcclusion", only_local=True, samples=16)
        n.inputs["Distance"].default_value = distance
        return self.math("SUBTRACT", 1.0, n.outputs["AO"])

    def edges(self, lo=0.52, hi=0.58):
        """1 on convex edges (Pointiness)."""
        g = self.node("ShaderNodeNewGeometry")
        return self.ramp(g.outputs["Pointiness"], 0.0, 1.0, lo, hi)

    def bump(self, height, strength=0.3, distance=0.002, normal=None):
        n = self.node("ShaderNodeBump")
        n.inputs["Strength"].default_value = strength
        n.inputs["Distance"].default_value = distance
        self.link(height, n.inputs["Height"])
        if normal is not None:
            self.link(normal, n.inputs["Normal"])
        return n.outputs["Normal"]

    def finish(self, base, metal, rough, normal=None):
        self._set(self.bsdf.inputs["Base Color"], base)
        self._set(self.bsdf.inputs["Metallic"], metal)
        self._set(self.bsdf.inputs["Roughness"], rough)
        if normal is not None:
            self.link(normal, self.bsdf.inputs["Normal"])


def steel(g, base=(0.065, 0.062, 0.058), ret=False):
    # Large dull stains, mottling and specks: the art's steel is more grime
    # than polish.
    stains = g.ramp(g.noise(3.5, 8.0, 0.65), 0.0, 1.0, 0.38, 0.62)
    mottle = g.ramp(g.noise(14.0, 6.0, 0.6), 0.0, 1.0, 0.35, 0.7)
    speck = g.ramp(g.noise(60.0, 4.0, 0.6), 0.0, 1.0, 0.52, 0.7)
    grime = g.math("MAXIMUM", stains, g.math("MULTIPLY", speck, 0.7))
    cav = g.cavity(0.02)
    edge = g.edges(0.56, 0.66)
    col = g.mix(g.math("MULTIPLY", mottle, 0.5), base, (0.048, 0.046, 0.043))
    col = g.mix(grime, col, (0.04, 0.027, 0.016))
    col = g.mix(g.math("MULTIPLY", cav, 0.9), col, (0.01, 0.008, 0.006))
    col = g.mix(g.math("MULTIPLY", edge, 0.3), col, (0.2, 0.19, 0.18))
    scratches = g.ramp(g.noise(9.0, 2.0, 0.5, vector=_stretch(g, (1.0, 1.0, 40.0))), 0.0, 1.0,
                       0.48, 0.52)
    rough = g.math("ADD", g.ramp(grime, 0.3, 0.68), g.math("MULTIPLY", scratches, -0.15),
                   clamp=True)
    rough = g.math("ADD", rough, g.math("MULTIPLY", mottle, 0.08))
    metal = g.ramp(grime, 0.95, 0.35)
    pits = g.noise(140.0, 3.0, 0.7)
    normal = g.bump(pits, 0.1, 0.001)
    if ret:
        return col, metal, rough, normal
    g.finish(col, metal, rough, normal)


def filigree(g, scale=16.0):
    """1 on thin scrolling lines (a distorted wave), else 0."""
    wave = g.node("ShaderNodeTexWave", wave_type="BANDS", bands_direction="DIAGONAL")
    g.link(g.co, wave.inputs["Vector"])
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Distortion"].default_value = 14.0
    wave.inputs["Detail"].default_value = 3.0
    wave.inputs["Detail Scale"].default_value = 1.5
    return g.ramp(wave.outputs["Fac"], 1.0, 0.0, 0.2, 0.36)


def etched(g):
    """Steel with gilt filigree inlaid (the breastplate's panel)."""
    col, metal, rough, normal = steel(g, ret=True)
    lines = filigree(g, 14.0)
    tarnish = g.ramp(g.noise(7.0, 6.0, 0.6), 0.0, 1.0, 0.42, 0.8)
    gold = g.mix(tarnish, (0.46, 0.3, 0.085), (0.16, 0.1, 0.035))
    col = g.mix(lines, col, gold)
    metal = g.math("MAXIMUM", metal, lines)
    rough = g.mix(lines, rough, (0.4, 0.4, 0.4))
    g.finish(col, metal, rough, g.bump(lines, 0.25, 0.001, normal))


def gilt(g):
    tarnish = g.ramp(g.noise(7.0, 6.0, 0.6), 0.0, 1.0, 0.42, 0.75)
    cav = g.cavity(0.01)
    lines = filigree(g, 18.0)  # engraved scrolls
    col = g.mix(tarnish, (0.42, 0.27, 0.075), (0.12, 0.075, 0.028))
    col = g.mix(g.math("MAXIMUM", g.math("MULTIPLY", lines, 0.75), g.math("MULTIPLY", cav, 0.9)),
                col, (0.06, 0.04, 0.02))
    col = g.mix(g.math("MULTIPLY", g.edges(0.56, 0.66), 0.35), col, (0.7, 0.53, 0.24))
    rough = g.ramp(tarnish, 0.36, 0.66)
    g.finish(col, g.ramp(tarnish, 1.0, 0.6), rough, g.bump(lines, 0.35, 0.0015))


def mail(g, scale=110.0):
    """Rings on a regular grid (~9 mm), projected three ways and blended by
    the normal: random Voronoi cells read as cracked stone, not mail."""
    geo = g.node("ShaderNodeNewGeometry")
    nrm = g.node("ShaderNodeSeparateXYZ")
    g.link(geo.outputs["Normal"], nrm.inputs[0])
    sep = g.node("ShaderNodeSeparateXYZ")
    g.link(g.co, sep.inputs[0])
    ring, total = None, None
    for (a, b), axis in (((1, 2), 0), ((0, 2), 1), ((0, 1), 2)):
        cmb = g.node("ShaderNodeCombineXYZ")
        g.link(sep.outputs[b], cmb.inputs[1])
        # Every other row shifted half a ring, as the rings interlock.
        row = g.math("FLOOR", g.math("MULTIPLY", sep.outputs[b], scale, clamp=False), clamp=False)
        shift = g.math("MULTIPLY", g.math("MODULO", row, 2.0, clamp=False), 0.5 / scale,
                       clamp=False)
        u = g.math("ADD", sep.outputs[a], shift, clamp=False)
        g.link(u, cmb.inputs[0])
        v = g.node("ShaderNodeTexVoronoi", voronoi_dimensions="2D", feature="F1")
        g.link(cmb.outputs[0], v.inputs["Vector"])
        v.inputs["Scale"].default_value = scale
        v.inputs["Randomness"].default_value = 0.0
        d = v.outputs["Distance"]
        band = g.math("MULTIPLY", g.ramp(d, 0.0, 1.0, 0.28, 0.38), g.ramp(d, 1.0, 0.0, 0.50, 0.60))
        w = g.math("POWER", g.math("ABSOLUTE", nrm.outputs[axis]), 4.0)
        part = g.math("MULTIPLY", band, w)
        ring = part if ring is None else g.math("ADD", ring, part, clamp=False)
        total = w if total is None else g.math("ADD", total, w, clamp=False)
    ring = g.math("DIVIDE", ring, g.math("MAXIMUM", total, 0.001, clamp=False))
    grime = g.ramp(g.noise(6.0, 6.0, 0.6), 0.0, 1.0, 0.45, 0.75)
    col = g.mix(grime, (0.075, 0.072, 0.066), (0.035, 0.028, 0.02))
    col = g.mix(g.math("SUBTRACT", 1.0, ring), col, (0.012, 0.011, 0.009))
    g.finish(col, g.ramp(grime, 0.95, 0.6), g.ramp(ring, 0.75, 0.45), g.bump(ring, 0.5, 0.0015))


def fabric(g, base, dirt=(0.07, 0.06, 0.04), weave=240.0, stain=None):
    grime = g.ramp(g.noise(4.0, 8.0, 0.6), 0.0, 1.0, 0.4, 0.8)
    threads = g.noise(weave, 2.0, 0.5, vector=_stretch(g, (1.0, 1.0, 3.0)))
    col = g.mix(grime, base, dirt)
    if stain is not None:  # mould / moss patches
        patches = g.ramp(g.noise(2.5, 8.0, 0.7, distortion=1.5), 0.0, 1.0, 0.6, 0.72)
        col = g.mix(g.math("MULTIPLY", patches, 0.85), col, stain)
    col = g.mix(g.math("MULTIPLY", g.cavity(0.02), 0.6), col, (0.02, 0.018, 0.015))
    g.finish(col, 0.0, g.ramp(grime, 0.82, 0.95), g.bump(threads, 0.12, 0.001))


def leather(g, base=(0.026, 0.0135, 0.0068)):
    grime = g.ramp(g.noise(9.0, 6.0, 0.6), 0.0, 1.0, 0.4, 0.8)
    grain = g.noise(90.0, 6.0, 0.7)
    col = g.mix(grime, base, (0.013, 0.008, 0.005))
    col = g.mix(g.math("MULTIPLY", g.edges(0.56, 0.66), 0.25), col, (0.055, 0.033, 0.018))
    g.finish(col, 0.0, g.ramp(grime, 0.5, 0.8), g.bump(grain, 0.15, 0.001))


def void(g):
    g.finish((0.015, 0.013, 0.012), 0.0, 1.0)


def _stretch(g, s):
    n = g.node("ShaderNodeMapping")
    g.link(g.co, n.inputs["Vector"])
    n.inputs["Scale"].default_value = s
    return n.outputs["Vector"]


BUILDERS = {
    "Steel": steel,
    "DarkSteel": lambda g: steel(g, (0.055, 0.053, 0.05)),
    "Gilt": gilt,
    "Etched": etched,
    "Mail": mail,
    "Gambeson": lambda g: fabric(g, (0.045, 0.036, 0.027)),
    "Tabard": lambda g: fabric(g, (0.045, 0.043, 0.018), (0.02, 0.018, 0.01)),
    "Cloth": lambda g: fabric(g, (0.085, 0.017, 0.012), (0.035, 0.018, 0.012),
                              stain=(0.06, 0.075, 0.035)),
    "Leather": leather,
    "Plume": lambda g: fabric(g, (0.17, 0.155, 0.12), (0.07, 0.06, 0.045), weave=400.0),
    "Void": void,
}


def build(mat, name):
    if name not in BUILDERS:
        return False
    mat.use_nodes = True
    BUILDERS[name](G(mat))
    return True
