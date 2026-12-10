# Procedural shaders for the paladin set, after inspiration/Paladin.png: warm
# aged gold with engraved scrollwork, gold mail, cream cloth with gold
# embroidery, dark red embroidered cloth, cabochon gems. Baked to textures for
# the game later, like the knight's (armor_bake.py). Everything reads Object
# coordinates; edge wear and cavities need Cycles (Pointiness, AO).

import importlib
import os
import sys

HERE = os.path.dirname(os.path.abspath(__file__))
PARENT = os.path.dirname(HERE)
if PARENT not in sys.path:
    sys.path.insert(0, PARENT)
import armor_shaders as S  # noqa: E402

importlib.reload(S)

GOLD = (0.650, 0.370, 0.085)         # warm aged gold
GOLD_DARK = (0.160, 0.082, 0.022)    # tarnish and hollows
GOLD_BRIGHT = (0.950, 0.700, 0.300)  # worn high edges


def gold(g, base=GOLD, engrave=0.0):
    """Aged gold plate; engrave > 0 inlays darker engraved scrollwork."""
    tarnish = g.ramp(g.noise(6.0, 6.0, 0.6), 0.0, 1.0, 0.40, 0.78)
    cav = g.cavity(0.012)
    col = g.mix(tarnish, base, tuple(c * 0.52 for c in base))
    col = g.mix(g.math("MULTIPLY", cav, 0.9), col, GOLD_DARK)
    col = g.mix(g.math("MULTIPLY", g.edges(0.55, 0.66), 0.42), col, GOLD_BRIGHT)
    normal = None
    if engrave:
        lines = S.filigree(g, engrave)
        col = g.mix(g.math("MULTIPLY", lines, 0.38), col, GOLD_DARK)
        normal = g.bump(lines, 0.30, 0.0012)
    g.finish(col, g.ramp(tarnish, 1.0, 0.72), g.ramp(tarnish, 0.32, 0.58), normal)


def gold_mail(g, scale=110.0):
    """armor_shaders.mail's interlocked-ring grid, in gold."""
    geo = g.node("ShaderNodeNewGeometry")
    nrm = g.node("ShaderNodeSeparateXYZ")
    g.link(geo.outputs["Normal"], nrm.inputs[0])
    sep = g.node("ShaderNodeSeparateXYZ")
    g.link(g.co, sep.inputs[0])
    ring, total = None, None
    for (a, b), axis in (((1, 2), 0), ((0, 2), 1), ((0, 1), 2)):
        cmb = g.node("ShaderNodeCombineXYZ")
        g.link(sep.outputs[b], cmb.inputs[1])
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
    col = g.mix(grime, (0.42, 0.27, 0.085), (0.17, 0.10, 0.034))
    col = g.mix(g.math("SUBTRACT", 1.0, ring), col, (0.045, 0.027, 0.010))
    g.finish(col, g.ramp(grime, 1.0, 0.7), g.ramp(ring, 0.72, 0.42), g.bump(ring, 0.5, 0.0015))


def _cloth(g, base, dirt, gold_lines, weave=240.0, line_mix=0.55):
    """Cloth with gold embroidery worked in (filigree lines turned metallic)."""
    grime = g.ramp(g.noise(4.0, 8.0, 0.6), 0.0, 1.0, 0.45, 0.85)
    threads = g.noise(weave, 2.0, 0.5, vector=S._stretch(g, (1.0, 1.0, 3.0)))
    col = g.mix(grime, base, dirt)
    col = g.mix(g.math("MULTIPLY", g.cavity(0.02), 0.6), col, tuple(c * 0.3 for c in dirt))
    metal = 0.0
    if gold_lines:
        lines = S.filigree(g, gold_lines)
        col = g.mix(g.math("MULTIPLY", lines, line_mix), col, (0.52, 0.36, 0.11))
        metal = g.math("MULTIPLY", lines, line_mix * 0.9)
    g.finish(col, metal, g.ramp(grime, 0.75, 0.93), g.bump(threads, 0.12, 0.001))


def cream(g):
    _cloth(g, (0.500, 0.430, 0.310), (0.22, 0.185, 0.125), 26.0)


def red_cloth(g):
    _cloth(g, (0.220, 0.028, 0.024), (0.085, 0.014, 0.012), 30.0, line_mix=0.32)


def gem(g, color):
    """A cabochon: deep glassy colour, bright where it catches light."""
    depth = g.noise(28.0, 3.0, 0.5)
    glow = tuple(min(1.0, c * 2.6 + 0.04) for c in color)
    col = g.mix(g.math("MULTIPLY", depth, 0.35), color, glow)
    col = g.mix(g.math("MULTIPLY", g.edges(0.5, 0.62), 0.5), col, glow)
    g.finish(col, 0.0, 0.08)
    for name in ("Coat Weight",):
        try:
            g.bsdf.inputs[name].default_value = 1.0
        except KeyError:
            pass


BUILDERS = {
    "Gold": gold,
    "GoldEtched": lambda g: gold(g, engrave=44.0),
    "GoldBright": lambda g: gold(g, (0.72, 0.50, 0.17)),
    "GoldMail": gold_mail,
    "Cream": cream,
    "RedCloth": red_cloth,
    "PLeather": lambda g: S.leather(g, (0.085, 0.042, 0.019)),
    "Padding": lambda g: S.fabric(g, (0.052, 0.038, 0.026)),
    "GemRed": lambda g: gem(g, (0.38, 0.012, 0.022)),
    "GemBlue": lambda g: gem(g, (0.015, 0.05, 0.40)),
    "GemTeal": lambda g: gem(g, (0.012, 0.30, 0.24)),
    "GemAmber": lambda g: gem(g, (0.65, 0.28, 0.025)),
    "PVoid": lambda g: g.finish((0.015, 0.013, 0.012), 0.0, 1.0),
}


def build(mat, name):
    if name not in BUILDERS:
        return False
    mat.use_nodes = True
    BUILDERS[name](S.G(mat))
    return True
