# Tileable PBR textures for the colosseum, computed with numpy (no photo or
# library source: ours, CC0). Every surface is three maps:
#   <name>_albedo.jpg   sRGB
#   <name>_normal.jpg   OpenGL (Y+)
#   <name>_arh.jpg      R = ambient occlusion, G = roughness, B = height
# Run inside Blender (it has numpy and writes the images):
#   import arena_textures; arena_textures.make_all()      # or make("sand")

import math
import os

import bpy
import numpy as np

ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
OUT_DIR = os.path.join(ROOT, "assets", "arena", "textures")


# --- noise (all of it wraps) -------------------------------------------------

def spectral(n, beta, seed, lo=1.0, hi=None, sx=1.0, sy=1.0):
    """Noise with a |f|^-beta spectrum between lo and hi cycles per tile, zero
    mean, unit deviation. sx / sy > 1 stretch it along x / y."""
    rng = np.random.default_rng(seed)
    f = np.fft.rfft2(rng.standard_normal((n, n)))
    fy = np.fft.fftfreq(n)[:, None] * n * sy
    fx = np.fft.rfftfreq(n)[None, :] * n * sx
    r = np.sqrt(fx * fx + fy * fy)
    r[0, 0] = 1.0
    amp = r ** -beta
    amp *= 1.0 / (1.0 + (lo / r) ** 8)
    if hi is not None:
        amp *= 1.0 / (1.0 + (r / hi) ** 8)
    amp[0, 0] = 0.0
    out = np.fft.irfft2(f * amp, s=(n, n))
    return (out - out.mean()) / (out.std() + 1e-9)


def worley(n, k, seed, jitter=0.9):
    """F1, F2 (in cells) and the nearest cell's random value, k x k cells."""
    rng = np.random.default_rng(seed)
    px = rng.random((k, k)) * jitter + (1 - jitter) / 2
    py = rng.random((k, k)) * jitter + (1 - jitter) / 2
    val = rng.random((k, k))
    c = (np.arange(n) + 0.5) / n * k
    x, y = np.meshgrid(c, c)
    ix, iy = np.floor(x).astype(int), np.floor(y).astype(int)
    f1 = np.full((n, n), 9.0)
    f2 = np.full((n, n), 9.0)
    v = np.zeros((n, n))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            jx, jy = (ix + ox) % k, (iy + oy) % k
            d = np.hypot(ix + ox + px[jy, jx] - x, iy + oy + py[jy, jx] - y)
            near = d < f1
            f2 = np.where(near, f1, np.minimum(f2, d))
            v = np.where(near, val[jy, jx], v)
            f1 = np.where(near, d, f1)
    return f1, f2, v


def blur(a, px):
    """Gaussian blur, wrapping."""
    n, m = a.shape
    fy = np.fft.fftfreq(n)[:, None]
    fx = np.fft.rfftfreq(m)[None, :]
    g = np.exp(-2.0 * (math.pi * px) ** 2 * (fx * fx + fy * fy))
    return np.fft.irfft2(np.fft.rfft2(a) * g, s=a.shape)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def mix(a, b, t):
    if np.ndim(t) == 2 and (np.ndim(a) == 3 or np.ndim(a) == 1):
        t = t[..., None]
    return a * (1.0 - t) + b * t


def rgb(h):
    """sRGB 0..1 from "#rrggbb"."""
    return np.array([int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5)])


def flat(n, color):
    return np.ones((n, n, 1)) * color


# --- writing -----------------------------------------------------------------

def save(name, arr, quality=90, ext="jpg"):
    """arr: (h, w) or (h, w, 3|4) in 0..1, row 0 = bottom (v = 0)."""
    os.makedirs(OUT_DIR, exist_ok=True)
    if arr.ndim == 2:
        arr = np.repeat(arr[..., None], 3, axis=2)
    h, w, c = arr.shape
    px = np.ones((h, w, 4), dtype=np.float32)
    px[..., :c] = np.clip(arr, 0.0, 1.0)
    img = bpy.data.images.new(name, w, h, alpha=(c == 4), float_buffer=False)
    img.pixels.foreach_set(px.ravel())
    img.file_format = "PNG" if ext == "png" else "JPEG"
    path = os.path.join(OUT_DIR, "%s.%s" % (name, ext))
    if ext == "png":
        img.save(filepath=path)
    else:
        img.save(filepath=path, quality=quality)
    bpy.data.images.remove(img)
    write_import(path, "normal" if name.endswith("_normal") else
                 ("data" if name.endswith("_arh") else "color"))
    return path


def write_import(path, kind):
    """Import settings (VRAM compressed, mipmaps): Godot only finds out that a
    texture is used in 3D inside the editor."""
    imp = path + ".import"
    if os.path.exists(imp):
        return
    with open(imp, "w") as f:
        f.write('[remap]\n\nimporter="texture"\ntype="CompressedTexture2D"\n\n[deps]\n\n'
                'source_file="res://%s"\n\n[params]\n\ncompress/mode=2\n'
                'compress/high_quality=%s\ncompress/normal_map=%d\n'
                'mipmaps/generate=true\nroughness/mode=0\ndetect_3d/compress_to=0\n'
                % (os.path.relpath(path, ROOT), "true" if kind == "color" else "false",
                   1 if kind == "normal" else 2))


def normal_map(height, metres):
    """From a height field in metres over a tile `metres` wide."""
    n = height.shape[0]
    step = metres / n
    dx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) / (2 * step)
    dy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) / (2 * step)
    nz = 1.0 / np.sqrt(dx * dx + dy * dy + 1.0)
    return np.stack([-dx * nz, -dy * nz, nz], axis=-1) * 0.5 + 0.5


def cavity(height, px, gain):
    """Occlusion from a height field: how far below its surroundings."""
    return np.clip(1.0 - np.maximum(blur(height, px) - height, 0.0) * gain, 0.0, 1.0)


def write(name, albedo, height, rough, metres, ao_gain=60.0, ao_px=8):
    ao = cavity(height, ao_px, ao_gain) * cavity(height, ao_px * 4, ao_gain * 0.4)
    h = height - height.min()
    h = h / max(h.max(), 1e-9)
    save(name + "_albedo", albedo, 91)
    save(name + "_normal", normal_map(height, metres), 93)
    save(name + "_arh", np.stack([ao, np.clip(rough, 0, 1), h], axis=-1), 90)
    print("texture", name)


# --- masonry -------------------------------------------------------------------

def courses(n, metres, rows, per_row, seed, wobble=0.004, spread=0.35):
    """Blocks in courses: distance (m) to the nearest joint, and per-pixel block
    random values (3)."""
    rng = np.random.default_rng(seed)
    c = (np.arange(n) + 0.5) / n * metres
    x, y = np.meshgrid(c, c)
    x = x + spectral(n, 1.4, seed + 1, 6, 80) * wobble
    y = y + spectral(n, 1.4, seed + 2, 6, 80) * wobble
    ch = metres / rows
    row = np.floor(y / ch).astype(int) % rows
    fy = y / ch - np.floor(y / ch)
    dist = np.minimum(fy, 1 - fy) * ch
    vals = np.zeros((n, n, 3))
    corner = np.full((n, n), 9.0)
    for r in range(rows):
        w = 1.0 + (rng.random(per_row) - 0.5) * 2 * spread
        edges = np.concatenate([[0], np.cumsum(w / w.sum())]) * metres
        off = rng.random() * metres
        m = row == r
        xx = (x[m] + off) % metres
        i = np.clip(np.searchsorted(edges, xx, side="right") - 1, 0, per_row - 1)
        dx = np.minimum(xx - edges[i], edges[i + 1] - xx)
        corner[m] = np.hypot(np.maximum(0.06 - dx, 0), np.maximum(0.06 - dist[m], 0))
        dist[m] = np.minimum(dist[m], dx)
        rv = rng.random((per_row, 3))
        vals[m] = rv[i]
    corner[corner > 1] = 0.0
    return dist, vals, corner


def travertine_pits(n, seed, amount=1.0):
    """Horizontal voids of travertine, 0..1 (1 = hole)."""
    a = spectral(n, 0.9, seed, 10, 220, sx=1.0, sy=0.28)
    b = spectral(n, 0.7, seed + 1, 30, 300, sx=1.0, sy=0.35)
    zones = smooth(-0.2, 1.1, spectral(n, 1.6, seed + 2, 2, 14, sx=1, sy=0.5))
    return smooth(1.55, 2.3, a + 0.35 * b) * zones * amount


def ashlar(n=2048):
    """Aged travertine blocks, 4 x 4 m, courses of 0.5 m."""
    m = 4.0
    dist, v, corner = courses(n, m, 8, 4, 11)
    big = spectral(n, 1.7, 21, 1, 24)
    fine = spectral(n, 1.0, 22, 24, 500)
    wear = 0.016 + 0.010 * smooth(-0.5, 1.8, spectral(n, 1.5, 23, 4, 60)) + corner * 0.35
    edge = smooth(0.0, 1.0, (dist - 0.003) / wear)
    pits = travertine_pits(n, 24)
    chips = smooth(1.5, 2.2, spectral(n, 1.5, 25, 8, 90)) * smooth(0.11, 0.02, dist)
    layers = spectral(n, 1.2, 26, 3, 70, sx=1.0, sy=0.22)
    h = edge * 0.013 + (v[..., 0] - 0.5) * 0.006 * edge - pits * 0.006 - chips * 0.010 \
        + fine * 0.00035 + big * 0.0006 + layers * 0.0003
    base = mix(flat(n, rgb("#b79f7b")), rgb("#cfbd9b"), v[..., 1])
    base = mix(base, rgb("#a89a84"), smooth(0.72, 0.95, v[..., 2]) * 0.8)
    base = base * (1.0 + 0.055 * layers + 0.03 * fine + 0.05 * big)[..., None]
    base = mix(base, rgb("#8a6c49"), smooth(0.4, 2.2, spectral(n, 1.6, 27, 2, 30)) * 0.5)
    base = mix(base, rgb("#57503f"), smooth(0.9, 2.6, spectral(n, 1.5, 28, 2, 60)) * 0.55)
    base = mix(base, rgb("#d9cbae"), chips * 0.7)
    base = mix(base, rgb("#4a3b2a"), (1 - edge) * 0.72)
    base = mix(base, rgb("#5a4630"), pits * 0.75)
    write("ashlar", base, h, 0.84 + 0.05 * fine - 0.08 * smooth(0, 2, big), m)


def stone(n=1024):
    """Travertine without joints (trims, seats, columns), 2 x 2 m."""
    m = 2.0
    big = spectral(n, 1.7, 41, 1, 20)
    fine = spectral(n, 1.0, 42, 20, 400)
    layers = spectral(n, 1.3, 43, 2, 60, sx=1.0, sy=0.2)
    pits = travertine_pits(n, 44, 0.9)
    dents = smooth(1.5, 2.6, spectral(n, 1.6, 45, 5, 60))
    h = big * 0.0009 + fine * 0.0004 + layers * 0.0005 - pits * 0.005 - dents * 0.005
    base = mix(flat(n, rgb("#bfa985")), rgb("#d3c3a4"), smooth(-1.5, 1.5, layers))
    base = base * (1.0 + 0.03 * fine + 0.05 * big)[..., None]
    base = mix(base, rgb("#8f7350"), smooth(0.5, 2.3, spectral(n, 1.6, 46, 2, 20)) * 0.45)
    base = mix(base, rgb("#5b5342"), smooth(0.9, 2.5, spectral(n, 1.5, 47, 2, 50)) * 0.45)
    base = mix(base, rgb("#594630"), pits * 0.75)
    write("stone", base, h, 0.80 + 0.05 * fine - 0.05 * big, m)


def marble(n=1024):
    """Veined, polished-then-weathered marble, 2 x 2 m."""
    m = 2.0
    warp = spectral(n, 1.8, 61, 1, 12)
    a = spectral(n, 1.7, 62, 1, 14)
    vein = np.exp(-np.abs(a + 0.35 * warp) * 16.0) * smooth(-0.6, 1.2, warp)
    thin = np.exp(-np.abs(spectral(n, 1.6, 63, 3, 40) + 0.2) * 26.0) * 0.5
    fine = spectral(n, 0.9, 64, 30, 400)
    cloud = spectral(n, 1.8, 65, 1, 10)
    base = mix(flat(n, rgb("#d8cdbb")), rgb("#ece5d7"), smooth(-1.6, 1.6, cloud))
    base = mix(base, rgb("#7d7468"), np.clip(vein * 0.65 + thin * 0.35, 0, 1))
    base = mix(base, rgb("#a98e66"), smooth(0.9, 2.4, spectral(n, 1.6, 66, 2, 20)) * 0.45)
    h = fine * 0.00012 + cloud * 0.0004 - vein * 0.0004
    write("marble", base, h, 0.42 + 0.05 * fine + 0.14 * smooth(0, 2, cloud), m)


def brick(n=1024):
    """Roman brick (opus testaceum), 2 x 2 m: thin long bricks, thick mortar."""
    m = 2.0
    dist, v, _c = courses(n, m, 28, 7, 71, wobble=0.0014, spread=0.2)
    fine = spectral(n, 1.0, 72, 20, 400)
    big = spectral(n, 1.7, 73, 1, 16)
    edge = smooth(0.006, 0.017, dist + fine * 0.0012)
    gone = smooth(0.93, 0.97, v[..., 2])
    base = mix(flat(n, rgb("#7d4a33")), rgb("#a06a47"), v[..., 0])
    base = mix(base, rgb("#5b3a2c"), smooth(0.7, 1.0, v[..., 1]) * 0.8)
    base = base * (1.0 + 0.06 * fine + 0.08 * big)[..., None]
    base = mix(base, rgb("#8f8067") * (1 + 0.05 * fine)[..., None], 1 - edge)
    base = mix(base, rgb("#3c332a"), smooth(0.6, 2.4, big) * 0.5)
    h = edge * 0.006 * (1 - gone) + (v[..., 0] - 0.5) * 0.004 * edge + fine * 0.0005
    write("brick", base, h, 0.90 + 0.03 * fine, m)


def plaster(n=2048):
    """Pompeian red wall painting, chipped to lime and to stone; 4 x 4 m."""
    m = 4.0
    big = spectral(n, 1.7, 81, 1, 16)
    fine = spectral(n, 1.0, 82, 30, 600)
    wash = spectral(n, 1.4, 83, 2, 40, sx=1.0, sy=0.45)
    loss = spectral(n, 1.9, 84, 2, 120) + 0.16 * spectral(n, 1.2, 85, 40, 400)
    lime = smooth(1.42, 1.50, loss)
    bare = smooth(1.85, 1.95, loss)
    cells1, cells2, _v = worley(n, 9, 86)
    crack = smooth(0.030, 0.008, (cells2 - cells1) + 0.02 * spectral(n, 1.4, 87, 8, 120)) \
        * smooth(0.2, 1.4, spectral(n, 1.6, 88, 1, 12))
    red = mix(flat(n, rgb("#6f2118")), rgb("#8a3122"), smooth(-1.6, 1.6, wash))
    red = mix(red, rgb("#9c5a42"), smooth(0.2, 2.2, big) * 0.7)     # bleached
    red = mix(red, rgb("#4d120f"), smooth(0.5, 2.4, -big) * 0.6)
    red = red * (1.0 + 0.045 * fine)[..., None]
    base = mix(red, rgb("#c9b48e") * (1 + 0.05 * fine)[..., None], lime)
    base = mix(base, rgb("#93805f") * (1 + 0.07 * fine + 0.05 * big)[..., None], bare)
    base = mix(base, rgb("#2e1a12"), crack * 0.75)
    h = -lime * 0.003 - bare * 0.007 - crack * 0.004 + fine * 0.00025 + big * 0.0012
    write("plaster", base, h, 0.66 + 0.2 * np.maximum(lime, bare) + 0.04 * fine, m, ao_gain=80)


# --- ground --------------------------------------------------------------------

def sand(n=2048):
    """Trampled arena sand, 4 x 4 m: scuffs, prints, pebbles, faint ripples."""
    m = 4.0
    rng = np.random.default_rng(101)
    big = spectral(n, 1.8, 102, 1, 14)
    mid = spectral(n, 1.5, 103, 6, 60)
    grain = spectral(n, 0.15, 104, 200, 1000)
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    phase = 2 * math.pi * (22 * y + 5 * x) + 1.5 * spectral(n, 1.8, 105, 1, 12)
    ripple = (np.sin(phase) * 0.5 + 0.5) ** 1.6 * smooth(0.1, 1.5, spectral(n, 1.8, 106, 1, 8))
    # Trampled: overlapping soft dents at two sizes, deeper in some places.
    warp = spectral(n, 1.6, 109, 4, 60)
    d1, _b, v1 = worley(n, 15, 110)
    d2, _b, v2 = worley(n, 31, 111)
    tread = smooth(-1.2, 1.2, spectral(n, 1.8, 112, 1, 8))
    h = big * 0.003 + mid * 0.0022 + ripple * 0.0022 * (1 - tread) + grain * 0.0004
    h -= blur(smooth(0.62, 0.1, d1 + 0.10 * warp) * v1, 5) * 0.013 * (0.35 + 0.65 * tread)
    h -= blur(smooth(0.60, 0.1, d2 + 0.12 * warp) * v2, 3) * 0.009 * (0.35 + 0.65 * tread)
    h += blur(np.abs(spectral(n, 1.3, 113, 12, 160)), 1.5) * 0.0011
    # A few prints: a sole and a heel, along short walks.
    def stamp(cx, cy, ang, lx, ly, depth):
        dx = (x - cx + 0.5) % 1.0 - 0.5
        dy = (y - cy + 0.5) % 1.0 - 0.5
        u = (dx * math.cos(ang) + dy * math.sin(ang)) * m / lx
        w = (-dx * math.sin(ang) + dy * math.cos(ang)) * m / ly
        r = np.sqrt(u * u + w * w) + 0.10 * warp
        return -depth * smooth(1.15, 0.55, r) + depth * 0.22 * np.exp(-((r - 1.25) / 0.25) ** 2)
    for _w in range(4):
        px, py, a = rng.random(), rng.random(), rng.random() * 2 * math.pi
        for i in range(rng.integers(3, 7)):
            side = 0.10 if i % 2 else -0.10
            sx = px + (math.cos(a) * 0.62 * i - math.sin(a) * side) / m
            sy = py + (math.sin(a) * 0.62 * i + math.cos(a) * side) / m
            t = a + rng.normal(0, 0.12)
            d = 0.007 * rng.uniform(0.4, 1.0)
            h += stamp(sx, sy, t, 0.085, 0.05, d)
            h += stamp(sx - math.cos(t) * 0.13 / m, sy - math.sin(t) * 0.13 / m, t, 0.04, 0.038, d)
            a += rng.normal(0, 0.05)
    f1, _f2, v = worley(n, 60, 108)
    peb = smooth(0.16, 0.07, f1) * (v > 0.86)
    h += peb * 0.005
    base = mix(flat(n, rgb("#b9986a")), rgb("#c6a779"), smooth(-1.8, 1.8, big + 0.5 * mid))
    base = base * (1.0 + 0.05 * grain)[..., None]
    base = mix(base, rgb("#8f7048"), smooth(0.0, 0.007, blur(h, 12) - h) * 0.6)
    base = mix(base, rgb("#dcc497"), smooth(0.0, 0.006, h - blur(h, 16)) * 0.55)
    base = mix(base, mix(flat(n, rgb("#8d7a60")), rgb("#b5a58a"), v), peb)
    write("sand", base, h, 0.95 - 0.12 * peb + 0.0 * big, m, ao_gain=45, ao_px=10)


# --- wood, metal, cloth ----------------------------------------------------------

def wood(n=1024):
    """Weathered planks running along v, 2 x 2 m, eight boards."""
    m = 2.0
    rng = np.random.default_rng(121)
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    k = 8
    bx = x * k + 0.02 * spectral(n, 1.6, 122, 1, 12)
    i = np.floor(bx).astype(int) % k
    fx = bx - np.floor(bx)
    d = np.minimum(fx, 1 - fx) / k * m
    edge = smooth(0.002, 0.010, d)
    grain = np.zeros((n, n))
    g = spectral(n, 1.1, 123, 4, 500, sx=1.0, sy=1.0)
    long = spectral(n, 1.0, 124, 2, 420, sx=0.9, sy=14.0)
    for b in range(k):
        grain = np.where(i == b, np.roll(long, rng.integers(0, n), 0), grain)
    v = rng.random(k)[i]
    split = smooth(1.5, 2.3, grain)
    base = mix(flat(n, rgb("#54402c")), rgb("#7c6245"), v)
    base = base * (1.0 + 0.13 * grain + 0.04 * g)[..., None]
    base = mix(base, rgb("#857a68"), smooth(0.2, 2.0, spectral(n, 1.6, 125, 2, 20)) * 0.4)
    base = mix(base, rgb("#21180f"), np.maximum(1 - edge, split * 0.7) * 0.85)
    h = edge * 0.006 + grain * 0.0007 - split * 0.002 + (v - 0.5) * 0.003
    write("wood", base, h, 0.82 + 0.04 * g, m)


def iron(n=512):
    """Forged, rusted iron, 1 x 1 m."""
    m = 1.0
    big = spectral(n, 1.6, 141, 2, 20)
    fine = spectral(n, 1.0, 142, 10, 250)
    rust = smooth(0.1, 1.2, big + 0.5 * fine)
    base = mix(flat(n, rgb("#3a3632")), rgb("#55504a"), smooth(-1.5, 1.5, fine))
    base = mix(base, mix(flat(n, rgb("#5e3319")), rgb("#83492a"), smooth(-1, 1.5, fine)), rust * 0.85)
    h = fine * 0.0005 + big * 0.0008
    write("iron", base, h, 0.52 + 0.33 * rust, m)


def bronze(n=512):
    """Old bronze: warm where rubbed, verdigris in the hollows; 1 x 1 m."""
    m = 1.0
    big = spectral(n, 1.6, 161, 2, 16)
    fine = spectral(n, 1.1, 162, 8, 250)
    green = smooth(0.3, 1.5, big + 0.6 * fine)
    base = mix(flat(n, rgb("#8a6236")), rgb("#b98d52"), smooth(-1.5, 1.5, fine))
    base = mix(base, rgb("#54422c"), smooth(0.2, 2.0, -big) * 0.6)
    base = mix(base, rgb("#5f8673"), green * 0.8)
    h = fine * 0.0003 + big * 0.0006 + green * 0.0004
    write("bronze", base, h, 0.36 + 0.42 * green + 0.04 * fine, m)


def cloth(n=512):
    """Coarse weave, grey (the shader tints it), 0.5 x 0.5 m."""
    m = 0.5
    c = (np.arange(n) + 0.5) / n * 64
    x, y = np.meshgrid(c, c)
    ix, iy = np.floor(x), np.floor(y)
    over = ((ix + iy) % 2) == 0
    warp = np.sin((x - ix) * math.pi) * np.where(over, 1.0, 0.45)
    weft = np.sin((y - iy) * math.pi) * np.where(over, 0.45, 1.0)
    h = np.maximum(warp, weft)
    slub = spectral(n, 1.1, 181, 4, 120, sx=0.2) * 0.5 + spectral(n, 1.1, 182, 4, 120, sy=0.2) * 0.5
    stain = spectral(n, 1.6, 183, 1, 10)
    base = flat(n, np.array([0.80, 0.80, 0.80])) * (0.80 + 0.2 * h + 0.06 * slub + 0.05 * stain)[..., None]
    write("cloth", base, (h + 0.25 * slub) * 0.0009, 0.92 + 0.02 * slub, m, ao_gain=200, ao_px=3)


# --- drawn ornament ----------------------------------------------------------------

def segment(x, y, a, b, r0, r1=None):
    """Signed distance to a tapering capsule from a to b."""
    r1 = r0 if r1 is None else r1
    ax, ay = a
    dx, dy = b[0] - ax, b[1] - ay
    t = np.clip(((x - ax) * dx + (y - ay) * dy) / (dx * dx + dy * dy + 1e-12), 0, 1)
    return np.hypot(x - ax - t * dx, y - ay - t * dy) - (r0 + (r1 - r0) * t)


def box(x, y, cx, cy, hx, hy):
    qx, qy = np.abs(x - cx) - hx, np.abs(y - cy) - hy
    return np.hypot(np.maximum(qx, 0), np.maximum(qy, 0)) + np.minimum(np.maximum(qx, qy), 0)


def leaf(x, y, cx, cy, ang, length, width):
    u = (x - cx) * math.cos(ang) + (y - cy) * math.sin(ang)
    w = -(x - cx) * math.sin(ang) + (y - cy) * math.cos(ang)
    t = np.clip(u / length, 0, 1)
    half = width * np.sin(math.pi * t ** 0.75)
    return np.where((u < 0) | (u > length), np.hypot(u - np.clip(u, 0, length), w),
                    np.abs(w) - half)


def wreath(x, y, r, size=1.0):
    """Laurel wreath open at the top, centred on 0."""
    d = np.full(x.shape, 9.0)
    for side in (1, -1):
        for i in range(13):
            a = math.radians(-90 + side * (8 + i * 11.2))
            cx, cy = r * math.cos(a), r * math.sin(a)
            tang = a + side * math.pi / 2
            s = size * (1.0 - 0.022 * i)
            for off in (0.55, -0.55, 0.0):
                d = np.minimum(d, leaf(x, y, cx, cy, tang + off * side, 0.30 * r * s, 0.055 * r * s))
    return d


def gladius(x, y, s):
    """Point-down short sword, centred on 0, about 2 s tall."""
    d = segment(x, y, (0, 0.28 * s), (0, -0.78 * s), 0.085 * s, 0.075 * s)
    d = np.minimum(d, np.maximum(np.abs(x) + (-(y + 0.78 * s)) * 0.42 - 0.085 * s,
                                 np.maximum(-(y + 1.0 * s), y + 0.75 * s)))
    d = np.minimum(d, box(x, y, 0, 0.33 * s, 0.24 * s, 0.045 * s))
    d = np.minimum(d, box(x, y, 0, 0.55 * s, 0.045 * s, 0.20 * s))
    return np.minimum(d, np.hypot(x, y - 0.83 * s) - 0.10 * s)


def meander(x, y):
    """Greek key on a unit of 8 x 8 (x wraps every 8), distance to its line."""
    x = x % 8.0
    pts = [(1, 1), (1, 7), (7, 7), (7, 2.7), (3, 2.7), (3, 4.9), (5, 4.9)]
    d = np.full(x.shape, 9.0)
    for off in (-8.0, 0.0, 8.0):
        for a, b in zip(pts[:-1], pts[1:]):
            d = np.minimum(d, segment(x + off, y, a, b, 0.0))
        d = np.minimum(d, segment(x + off, y, (1, 1), (9, 1), 0.0))
    return d


def frieze(n=1024):
    """The band over the podium panels: a raised, painted Greek key between
    fillets. The tile is 1.6 x 0.4 m (four keys), drawn on a square image."""
    c = (np.arange(n) + 0.5) / n
    x, y = np.meshgrid(c, c)
    d = meander(x * 32.0, (y - 0.5) * 8.0 / 0.74 + 4.0)
    fine = spectral(n, 1.0, 201, 20, 400)
    worn = spectral(n, 1.4, 202, 4, 120)
    key = smooth(0.62, 0.42, d)
    lines = np.maximum(smooth(0.035, 0.028, np.abs(y - 0.045)), smooth(0.035, 0.028, np.abs(y - 0.955)))
    ground = mix(flat(n, rgb("#20313a")), rgb("#33474a"), smooth(-1.5, 1.5, worn))
    gold = mix(flat(n, rgb("#b98c45")), rgb("#d8b778"), smooth(-1.5, 1.5, fine))
    up = np.maximum(key, lines)
    base = mix(ground, gold, up)
    loss = smooth(0.75, 1.0, worn + 0.3 * fine)
    base = mix(base, rgb("#bfa985") * (1 + 0.05 * fine)[..., None], loss)
    h = blur(up, 1.5) * 0.010 + fine * 0.0003 - loss * 0.001
    # Not square in metres: the normal's x slope is four times flatter.
    nm = normal_map(h, 0.4)
    nm[..., 0] = (nm[..., 0] - 0.5) * 0.25 + 0.5
    ao = cavity(h, 6, 60)
    save("frieze_albedo", base, 92)
    save("frieze_normal", nm, 93)
    save("frieze_arh", np.stack([ao, 0.72 + 0.1 * loss, np.clip(h / 0.011, 0, 1)], axis=-1), 90)
    print("texture frieze")


def banner(n=1024):
    """Crimson banner with a gold wreath and sword; 1 wide x 2 tall, alpha =
    the frayed cloth. Second one (purple) for the emperor's box."""
    h, w = n * 2, n
    gx, gy = np.meshgrid((np.arange(w) + 0.5) / w - 0.5, (np.arange(h) + 0.5) / h * 2.0)
    # tile noise is square: stack it
    def nz(beta, seed, lo, hi, **k):
        a = spectral(n, beta, seed, lo, hi, **k)
        return np.concatenate([a, a], axis=0)
    fine = nz(1.0, 222, 30, 500)
    wash = nz(1.6, 223, 1, 16)
    streak = nz(1.2, 224, 2, 80, sx=1.0, sy=8.0)
    d = wreath(gx, gy - 1.18, 0.27)
    d = np.minimum(d, gladius(gx, gy - 1.18, 0.21))
    key = meander((gx + 0.5) * 64.0, (gy - 0.36) / 0.10 * 8.0) / 64.0
    key2 = meander((gx + 0.5) * 64.0, (gy - 1.80) / 0.10 * 8.0) / 64.0
    edge = 0.5 - np.abs(gx)
    stripes = np.minimum.reduce([np.abs(edge - 0.045) - 0.007, np.abs(gy - 0.33) - 0.006,
                                 np.abs(gy - 0.485) - 0.006, np.abs(gy - 1.77) - 0.006,
                                 np.abs(gy - 1.925) - 0.006])
    band = np.where(edge > 0.06, np.minimum(key, key2) - 0.0075, 9.0)
    gold = smooth(0.003, -0.002, np.minimum.reduce([d, stripes, band]))
    gold = gold * (0.82 + 0.18 * smooth(1.6, 0.4, nz(1.3, 225, 8, 200)))
    fray = 0.05 + 0.03 * np.sin(gx * 36.0) ** 2 + 0.02 * streak
    alpha = smooth(0.0, 0.004, gy - np.maximum(fray, 0.004))
    holes = smooth(2.35, 2.45, nz(1.5, 226, 3, 60)) * smooth(0.9, 0.2, gy)
    alpha = alpha * (1 - holes)
    for name, lo, hi in (("banner_red", "#4c0d12", "#86191b"), ("banner_purple", "#2a0f33", "#54204f")):
        base = mix(np.ones((h, w, 1)) * rgb(lo), rgb(hi), smooth(-1.5, 1.6, wash + 0.4 * streak))
        base = base * (1.0 + 0.05 * fine)[..., None]
        base = mix(base, mix(np.ones((h, w, 1)) * rgb("#a6782f"), rgb("#d9b163"), smooth(-1, 1, fine)), gold)
        base = mix(base, rgb("#6f5a42"), smooth(0.55, 0.05, gy)[..., None] * 0.45)
        rgba = np.concatenate([np.clip(base, 0, 1), alpha[..., None]], axis=-1)
        save(name, rgba, ext="png")
    print("texture banner")


def medallion(n=1024):
    """The worn stone emblem in the middle of the sand: R = groove and joint
    depth, G = tone; 1 = the disc's edge at the image border."""
    c = (np.arange(n) + 0.5) / n * 2 - 1
    x, y = np.meshgrid(c, c)
    r = np.hypot(x, y)
    a = np.arctan2(y, x)
    d = np.minimum(wreath(x, y, 0.47), gladius(x, y + 0.01, 0.36))
    rings = np.minimum.reduce([np.abs(r - q) - 0.006 for q in (0.64, 0.68, 0.90, 0.97)])
    k = 24
    wedge = np.abs(((a / (2 * math.pi) * k) % 1.0) - 0.5) / k * 2 * math.pi * r
    joints = np.where((r > 0.68) & (r < 0.90), wedge - 0.005, 9.0)
    groove = smooth(0.006, -0.006, np.minimum.reduce([d, rings, joints]))
    key = meander(a / (2 * math.pi) * 8 * 36, (r - 0.905) / 0.06 * 8) / 8 * 0.06
    groove = np.maximum(groove, smooth(0.006, 0.002, np.where((r > 0.905) & (r < 0.965), key, 9)))
    seg = np.floor(a / (2 * math.pi) * k + 0.5) % k
    tone = np.where((r > 0.68) & (r < 0.90), 0.35 + 0.3 * ((seg * 7) % 5) / 4, 0.62)
    tone = np.where(r < 0.64, 0.75, tone)
    save("medallion_arh", np.stack([groove, tone, np.zeros_like(r)], axis=-1), 92)
    print("texture medallion")


def clouds(n=1024):
    """Sky noise, tiling: R = billows, G = wisps, B = fine."""
    f = spectral(n, 1.55, 241, 2, 400)
    w = spectral(n, 1.45, 242, 2, 400, sx=0.35, sy=1.0)
    g = spectral(n, 1.2, 243, 8, 400)
    s = lambda a: np.clip(a * 0.16 + 0.5, 0, 1)
    save("clouds_arh", np.stack([s(f), s(w), s(g)], axis=-1), 93)
    print("texture clouds")


ALL = {"ashlar": ashlar, "stone": stone, "marble": marble, "brick": brick, "plaster": plaster,
       "sand": sand, "wood": wood, "iron": iron, "bronze": bronze, "cloth": cloth,
       "frieze": frieze, "banner": banner, "medallion": medallion, "clouds": clouds}


def make(*names):
    for k in names:
        ALL[k]()


def make_all():
    make(*ALL)
