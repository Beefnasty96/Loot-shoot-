"""Original textures for the cabin (the home base) and its furniture.

Same recipe as make_textures.py: tileable noise and simple geometry, so the
output is ours to ship. Writes assets/textures/cabin/<name>.png and
<name>_normal.png. The names are what CabinKit (scripts/levels/cabin_kit.gd)
and tools/blender/cabin_furniture_build.py use for their materials.

  Tiling:  log_wall, floor_plank, ceiling_board, stone_wall, concrete_wall,
           concrete_floor, wood_walnut, wood_oak, wood_pine, bark, stone, leather,
           weave, plaid_red, plaid_green, butcher, granite, pegboard
  One go (UV 0-1): quilt, rug_lodge, rug_braided, print (an atlas: map, pictures,
           clock face, stencils, log ends)

Usage: python3 tools/textures/make_cabin_textures.py [--only=name,...]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

_argv, sys.argv = sys.argv, sys.argv[:1]
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import make_textures as mt  # noqa: E402
sys.argv = _argv
from make_textures import coords, fractal, hexc, mix, normal_from, rng, smooth, wood_grain  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "cabin")
ONLY = None
for a in sys.argv[1:]:
    if a.startswith("--only"):
        ONLY = set(a.split("=", 1)[1].split(","))


def want(name):
    return ONLY is None or name in ONLY


def save(name, rgb, height=None, strength=3.0):
    os.makedirs(OUT, exist_ok=True)
    img = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(img).save(os.path.join(OUT, name + ".png"))
    if height is not None:
        nm = np.clip(normal_from(height, strength) * 255.0 + 0.5, 0, 255).astype(np.uint8)
        Image.fromarray(nm).save(os.path.join(OUT, name + "_normal.png"))
    print("  ", name)


def per_row(n, count, r, fn):
    """Row index and position across it (0..1) for `count` boards stacked in y."""
    x, y = coords(n)
    row = np.minimum((y * count).astype(int), count - 1)
    return x, y, row, (y * count) % 1.0


def knots(n, seed, count, rx, ry):
    """Darkening (0..1) and swirl from a few elongated knots, tileable."""
    r = rng(seed)
    x, y = coords(n)
    out = np.zeros((n, n))
    for _ in range(count):
        cx, cy, s = r.random(), r.random(), r.uniform(0.6, 1.3)
        dx = (x - cx + 0.5) % 1.0 - 0.5
        dy = (y - cy + 0.5) % 1.0 - 0.5
        d = np.sqrt((dx / (rx * s)) ** 2 + (dy / (ry * s)) ** 2)
        out = np.maximum(out, np.clip(1.25 - d, 0, 1) * (0.75 + 0.25 * np.sin(d * 14.0)))
    return out


# ---------------------------------------------------------------- the building

def log_wall():
    n, logs = 1024, 5
    x, y, row, fy = per_row(n, logs, None, None)
    r = rng(301)
    tone = r.uniform(0.82, 1.1, logs)[row]
    wob = (fractal(n, 4.0, 302, sx=3.0, sy=1.0) - 0.5) * 0.10
    v = np.clip(fy + wob, 0, 1)
    round_h = np.sqrt(np.clip(1.0 - ((v - 0.5) / 0.5) ** 2, 0, 1))          # half a log
    grain = wood_grain(n, 303, rings=34.0, wobble=0.5)
    fibre = fractal(n, 1.0, 304, sx=14.0, sy=0.3)
    kn = knots(n, 305, 9, 0.016, 0.013)
    checks = np.zeros((n, n))                                               # drying cracks along the logs
    for i in range(logs):
        for _ in range(3):
            c, x0, ln = (i + r.uniform(0.3, 0.75)) / logs, r.random(), r.uniform(0.15, 0.4)
            u = (x - x0) % 1.0
            line = c + (fractal(n, 3.0, int(r.integers(1000, 9000)), sx=2.0, sy=2.0)[:1, :] - 0.5) * 0.015
            taper = np.clip(np.minimum(u, ln - u) * 14.0, 0, 1)
            checks = np.maximum(checks, np.exp(-((y - line) / 0.0016) ** 2) * taper)
    col = mix(hexc("#7a5232"), hexc("#bb8a58"), np.clip(0.2 + 0.55 * grain + 0.35 * fibre, 0, 1))
    col = col * tone[..., None]
    col = mix_to(col, "#4a2c18", kn * 0.7)
    col = mix_to(col, "#2c1a0e", checks * 0.85)
    shade = 0.42 + 0.58 * round_h ** 0.75
    col = col * shade[..., None]
    chink = np.clip((0.075 - np.minimum(v, 1 - v)) / 0.03, 0, 1)
    dirt = fractal(n, 1.8, 306)
    col = mix_arr(col, np.array(hexc("#a3957c")) * (0.66 + 0.3 * dirt)[..., None], chink)
    h = round_h * (1 - chink) * 9.0 + chink * 1.2 + fibre * 0.35 - checks * 1.2 - kn * 0.25 + dirt * chink * 0.4
    save("log_wall", col, smooth(h, 1), 2.6)


def mix_to(col, hexcol, t):
    return col + (np.array(hexc(hexcol)) - col) * np.clip(t, 0, 1)[..., None]


def mix_arr(a, b, t):
    return a + (b - a) * np.clip(t, 0, 1)[..., None]


def boards(n, planks, seed, light, dark, gap, ends=(0.34, 0.5, 1.0), rings=1.4, knot=0, spread=0.16):
    """Floor or ceiling boards along x: colour and height."""
    x, y, row, fy = per_row(n, planks, None, None)
    r = rng(seed)
    off = r.random(planks)
    u = (x + off[row]) % 1.0
    ln = r.choice(ends, planks)[row]
    idx = (u / ln).astype(int)
    bid = row * 6 + idx
    tone = r.random(planks * 6 + 6)[bid]
    shift = (r.random(planks * 6 + 6) * n).astype(int)[bid]
    g = wood_grain(n, seed + 1, rings=planks * rings, wobble=0.55)
    yy, xx = np.mgrid[0:n, 0:n]
    g = g[yy, (xx + shift) % n]                       # every board its own piece of grain
    fibre = fractal(n, 1.0, seed + 2, sx=12.0, sy=0.3)
    col = mix(hexc(dark), hexc(light), np.clip(0.12 + 0.6 * g + 0.32 * fibre, 0, 1))
    col = col * (1.0 - spread + 2.0 * spread * tone)[..., None]
    if knot:
        col = mix_to(col, dark, knots(n, seed + 3, knot, 0.010, 0.008) * 0.8)
    fu = (u % ln)
    e = np.minimum(fy, 1 - fy) / planks
    ee = np.minimum(fu, ln - fu)
    groove = np.clip(1.0 - np.minimum(e / gap, ee / gap), 0, 1)
    col = col * (1.0 - 0.78 * groove ** 0.7)[..., None]
    round_edge = np.clip(np.minimum(e, ee) / (gap * 3.0), 0, 1)
    h = round_edge * 2.0 + fibre * 0.4 + g * 0.25 - groove * 1.6
    return col, smooth(h, 1)


def floor_plank():
    col, h = boards(1024, 10, 311, "#946941", "#4e331f", 0.0021, knot=8)
    wear = fractal(1024, 2.6, 319)
    save("floor_plank", col * (0.86 + 0.28 * wear)[..., None], h, 2.4)


def ceiling_board():
    col, h = boards(512, 8, 321, "#c99f69", "#94683c", 0.0045, ends=(1.0, 0.5), knot=7, spread=0.1)
    save("ceiling_board", col, h, 2.4)


def voronoi(n, cells, seed, jitter=0.85, ysq=1.0):
    r = rng(seed)
    pts = np.array([((i + 0.5 + (r.random() - 0.5) * jitter) / cells[0], (j + 0.5 + (r.random() - 0.5) * jitter) / cells[1])
                    for j in range(cells[1]) for i in range(cells[0])])
    x, y = coords(n)
    warp = (fractal(n, 2.6, seed + 5) - 0.5) * 0.05
    d1, d2, who = np.full((n, n), 9.0), np.full((n, n), 9.0), np.zeros((n, n), int)
    for k, (px, py) in enumerate(pts):
        dx = (x + warp - px + 0.5) % 1.0 - 0.5
        dy = ((y - warp - py + 0.5) % 1.0 - 0.5) * ysq
        d = np.sqrt(dx * dx + dy * dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, k, who)
        d1 = np.where(near, d, d1)
    return d1, d2, who, len(pts)


STONES = ["#8b8378", "#7a746d", "#9a8c78", "#6d6a69", "#a39a8b", "#857462", "#74706a"]


def stone_wall():
    n = 1024
    d1, d2, who, k = voronoi(n, (7, 9), 331, ysq=1.45)
    edge = d2 - d1
    r = rng(332)
    pal = np.array([hexc(c) for c in STONES])
    base = pal[r.integers(0, len(STONES), k)][who] * r.uniform(0.85, 1.12, k)[who][..., None]
    rough = fractal(n, 1.6, 333)
    speck = fractal(n, 0.6, 334)
    col = base * (0.72 + 0.4 * rough + 0.16 * speck)[..., None]
    mortar = np.clip(1.0 - edge / 0.013, 0, 1)
    dome = np.clip(edge / 0.055, 0, 1) ** 0.5
    col = col * (0.62 + 0.38 * dome)[..., None]
    col = mix_arr(col, np.array(hexc("#6f695f")) * (0.7 + 0.35 * speck)[..., None], mortar)
    save("stone_wall", col, smooth(dome * 7.0 + rough * 2.4 + speck * 0.5 - mortar * 1.0, 1), 2.4)


def stone():
    """One stone's face, neutral: the modelled fireplace stones tint it."""
    n = 512
    a, b, c = fractal(n, 2.2, 335), fractal(n, 1.2, 336), fractal(n, 0.4, 337)
    t = 0.62 + 0.34 * a + 0.2 * b + 0.08 * (c - 0.5)
    vein = np.exp(-(np.abs(fractal(n, 2.8, 338) - 0.5) / 0.012) ** 2) * 0.12
    col = np.stack([t * 1.0, t * 0.985, t * 0.96], -1) + vein[..., None]
    save("stone", col * 0.92, a * 3.0 + b * 2.2 + c * 0.5, 2.6)


def concrete_wall():
    n = 512
    x, y = coords(n)
    big, mid, fine = fractal(n, 2.8, 341), fractal(n, 1.6, 342), fractal(n, 0.4, 343)
    t = 0.80 + 0.14 * big + 0.10 * mid + 0.05 * (fine - 0.5)
    col = np.array(hexc("#a9a69e")) * t[..., None]
    r = rng(344)
    pits = np.zeros((n, n))
    for _ in range(120):
        cx, cy, s = r.random(), r.random(), r.uniform(0.002, 0.005)
        d = np.sqrt(((x - cx + 0.5) % 1 - 0.5) ** 2 + ((y - cy + 0.5) % 1 - 0.5) ** 2)
        pits = np.maximum(pits, np.clip(1.3 - d / s, 0, 1))
    seam = np.exp(-((((y + 0.5) % 1.0) - 0.5) / 0.004) ** 2)                 # the form boards' joint
    col = col * (1.0 - 0.4 * pits - 0.22 * seam)[..., None]
    streak = fractal(n, 2.0, 345, sx=0.25, sy=5.0)
    col = col * (0.9 + 0.16 * streak)[..., None]
    save("concrete_wall", col, mid * 0.7 + fine * 0.12 - pits * 1.2 + seam * 0.8, 1.3)


def concrete_floor():
    n = 512
    big, mid, fine = fractal(n, 2.4, 351), fractal(n, 1.5, 352), fractal(n, 0.3, 353)
    t = 0.74 + 0.30 * big + 0.12 * mid + 0.05 * (fine - 0.5)
    col = np.array(hexc("#7d7a74")) * t[..., None]
    crack = np.exp(-(np.abs(fractal(n, 2.9, 354) - 0.52) / 0.0022) ** 2) * (big > 0.55)
    col = col * (1.0 - 0.45 * crack)[..., None]
    save("concrete_floor", col, mid * 0.9 + fine * 0.35 - crack * 1.0, 1.6)


# ---------------------------------------------------------------- furniture

def woods():
    for name, light, dark, seed, rings, kn in [
            ("wood_walnut", "#80573a", "#3f2818", 361, 15.0, 0), ("wood_oak", "#c0915c", "#865b33", 364, 17.0, 0),
            ("wood_pine", "#d6b07b", "#a87a48", 367, 11.0, 5)]:
        if not want(name):
            continue
        n = 512
        g = wood_grain(n, seed, rings=rings, wobble=0.8)
        fibre = fractal(n, 0.9, seed + 1, sx=14.0, sy=0.25)
        pores = (fractal(n, 0.5, seed + 2, sx=10.0, sy=0.4) > 0.68) * 1.0
        t = np.clip(0.10 + 0.62 * g + 0.34 * fibre, 0, 1)
        col = mix(hexc(dark), hexc(light), t) * (1.0 - 0.10 * smooth(pores, 1))[..., None]
        h = fibre * 0.6 + g * 0.35 - pores * 0.25
        if kn:
            k = knots(n, seed + 3, kn, 0.022, 0.014)
            col = mix_to(col, "#6b4222", k * 0.75)
        save(name, col, smooth(h, 1), 1.6)


def bark():
    n = 512
    d1, d2, who, _ = voronoi(n, (7, 22), 371, ysq=2.6)
    crack = np.clip(1.0 - (d2 - d1) / 0.03, 0, 1)
    f = fractal(n, 1.6, 372)
    col = mix(hexc("#4b382a"), hexc("#86694f"), np.clip(f * 1.1 - 0.05, 0, 1)) * (1.0 - 0.6 * crack)[..., None]
    save("bark", col.transpose(1, 0, 2), smooth(f * 2.5 - crack * 4.0, 1).T, 2.4)


def leather():
    n = 512
    d1, d2, who, k = voronoi(n, (46, 46), 381)
    cell = np.clip((d2 - d1) / 0.006, 0, 1)
    big, mid = fractal(n, 2.6, 382), fractal(n, 1.8, 383)
    crease = np.exp(-(np.abs(fractal(n, 3.0, 384) - 0.5) / 0.006) ** 2)
    t = 0.62 + 0.36 * big + 0.16 * mid
    col = np.array(hexc("#7c4a2b")) * t[..., None] * (0.86 + 0.14 * cell)[..., None]
    col = mix_to(col, "#a8683d", np.clip(big * 1.6 - 1.0, 0, 1) * 0.5)          # worn lighter in places
    col = col * (1.0 - 0.28 * crease)[..., None]
    save("leather", col, smooth(cell * 0.8 + mid * 1.5 - crease * 1.4, 1), 1.7)


def _weave(n, threads):
    x, y = coords(n)
    a = np.abs(np.sin(x * np.pi * threads))
    b = np.abs(np.sin(y * np.pi * threads))
    over = (np.floor(x * threads) + np.floor(y * threads)) % 2
    return np.where(over > 0, a ** 0.5 * (0.6 + 0.4 * b), b ** 0.5 * (0.6 + 0.4 * a))


def weave():
    n = 512
    w = _weave(n, 64)
    f, g = fractal(n, 0.8, 391, sx=4.0, sy=0.5), fractal(n, 0.8, 392, sx=0.5, sy=4.0)
    t = 0.80 + 0.16 * w + 0.10 * (f + g - 1.0)
    save("weave", np.stack([t, t * 0.985, t * 0.955], -1), smooth(w * 1.6 + (f + g) * 0.3, 1), 1.3)


def plaids():
    n = 512
    x, y = coords(n)
    w = _weave(n, 64)
    twill = ((np.floor(x * 128) + np.floor(y * 128)) % 4 < 2) * 1.0
    fz = fractal(n, 0.6, 393)
    for name, base, dark, line in [("plaid_red", "#9b2a22", "#1f1b1c", None), ("plaid_green", "#3d5a40", "#1d2b33", "#c9b268")]:
        if not want(name):
            continue

        def band(v):
            return ((v * 2.0) % 1.0 < 0.5) * 1.0
        bx, by = band(x), band(y)
        t = (bx * 0.5 + by * 0.5)
        col = mix(hexc(base), hexc(dark), np.clip(t + (twill - 0.5) * 0.35 * ((t > 0.2) & (t < 0.8)), 0, 1))
        if line:
            for v in (x, y):
                d = np.abs(((v * 2.0) % 1.0) - 0.75)
                col = mix_to(col, line, np.clip(1.4 - d / 0.022, 0, 1) * (0.55 + 0.35 * twill))
        col = col * (0.80 + 0.16 * w + 0.16 * fz)[..., None]
        save(name, col, smooth(w * 1.2 + fz, 1), 1.0)


def butcher():
    n = 512
    x, y, row, fy = per_row(n, 14, None, None)
    r = rng(401)
    off, ln = r.random(14)[row], 0.5
    idx = (((x + off) % 1.0) / ln).astype(int)
    tone = r.random(40)[row * 2 + idx]
    g = wood_grain(n, 402, rings=26.0, wobble=0.4)
    f = fractal(n, 0.9, 403, sx=10.0, sy=0.3)
    col = mix(hexc("#9a6a3c"), hexc("#d2a468"), np.clip(0.25 + 0.4 * g + 0.4 * f, 0, 1)) * (0.80 + 0.32 * tone)[..., None]
    j = (np.minimum(fy, 1 - fy) < 0.03) | ((((x + off) % 1.0) % ln) < 0.003)
    col = col * np.where(j, 0.72, 1.0)[..., None]
    save("butcher", col, f * 0.3 + np.where(j, -0.4, 0.0), 1.0)


def granite():
    n = 512
    a, b, c = fractal(n, 1.0, 411), fractal(n, 0.8, 412), fractal(n, 1.8, 413)
    col = np.broadcast_to(np.array(hexc("#3c3d40")), (n, n, 3)) * (0.75 + 0.5 * c)[..., None]
    col = mix_to(col, "#8d8a84", (a > np.quantile(a, 0.90)) * 0.8)
    col = mix_to(col, "#15161a", (b > np.quantile(b, 0.86)) * 0.85)
    save("granite", col)


def pegboard():
    n = 128
    x, y = coords(n)
    fx, fy = (x * 4) % 1.0 - 0.5, (y * 4) % 1.0 - 0.5
    d = np.sqrt(fx * fx + fy * fy)
    hole = np.clip((0.14 - d) / 0.04, 0, 1)
    f = fractal(n, 1.0, 421)
    save("pegboard", np.array(hexc("#a98457")) * (0.86 + 0.2 * f)[..., None] * (1 - 0.86 * hole)[..., None], -hole * 1.5, 2.0)


# ---------------------------------------------------------------- one-piece pictures

def _tex(img, seed, amount=0.16, n=1024):
    """Printed or dyed cloth: a weave and some fading over a drawn picture."""
    a = np.asarray(img.convert("RGB"), np.float64) / 255.0
    w = _weave(n, 200)
    f = fractal(n, 1.8, seed)
    return a * (1.0 - amount + amount * w)[..., None] * (0.84 + 0.26 * f)[..., None], w


def quilt():
    """A log-cabin and star patchwork quilt, 6 x 6 blocks with a border."""
    n, S = 1024, 2
    N = n * S
    im = Image.new("RGB", (N, N), "#26343f")
    d = ImageDraw.Draw(im)
    m = N * 0.06
    cell = (N - 2 * m) / 6
    lights, darks = ["#d9cbb0", "#c9b48d", "#e3d9c4", "#b9a27c"], ["#7a2b26", "#2f4a3f", "#26384d", "#8a5a2c", "#4a2f27"]
    r = rng(431)
    for j in range(6):
        for i in range(6):
            x0, y0 = m + i * cell, m + j * cell
            if (i + j) % 2 == 0:                                    # log cabin: strips round a red heart
                a, b, c, e = x0, y0, x0 + cell, y0 + cell
                t = cell / 9.0
                for k in range(4):
                    for s in range(4):
                        colr = (lights if s < 2 else darks)[int(r.integers(0, 4))]
                        box = [(a, b, c, b + t), (c - t, b, c, e), (a, e - t, c, e), (a, b, a + t, e)][s]
                        d.rectangle(box, fill=colr)
                    a, b, c, e = a + t, b + t, c - t, e - t
                d.rectangle((a, b, c, e), fill="#a03a2c")
            else:                                                   # eight-point star
                d.rectangle((x0, y0, x0 + cell, y0 + cell), fill="#e0d5bd")
                q = cell / 4.0
                col = darks[int(r.integers(0, 3))]
                P = lambda u, v: (x0 + u * q, y0 + v * q)           # noqa: E731
                for tri in [((1, 1), (2, 0), (2, 1)), ((2, 1), (2, 0), (3, 1)), ((3, 1), (4, 2), (3, 2)), ((3, 2), (4, 2), (3, 3)),
                            ((3, 3), (2, 4), (2, 3)), ((2, 3), (2, 4), (1, 3)), ((1, 3), (0, 2), (1, 2)), ((1, 2), (0, 2), (1, 1))]:
                    d.polygon([P(*p) for p in tri], fill=col)
                d.rectangle((*P(1, 1), *P(3, 3)), fill="#a8792f")
            d.rectangle((x0, y0, x0 + cell, y0 + cell), outline="#1d2830", width=int(5 * S))
    d.rectangle((m * 0.45, m * 0.45, N - m * 0.45, N - m * 0.45), outline="#a8792f", width=int(7 * S))
    im = im.resize((n, n), Image.LANCZOS)
    col, w = _tex(im, 432)
    x, y = coords(n)
    k = 24.0
    puff = np.abs(np.sin(x * np.pi * k)) ** 0.5 * np.abs(np.sin(y * np.pi * k)) ** 0.5
    save("quilt", col * (0.80 + 0.22 * puff)[..., None], smooth(puff * 3.0 + w * 0.3, 1), 1.8)


def rug_lodge():
    """A flat-woven lodge rug: stepped diamonds, sawtooth and banded borders."""
    n, S = 1024, 1
    G = 128                                                         # drawn on a coarse grid, like knots
    px = np.zeros((G, G), int)
    pal = ["#6e221d", "#c8b38a", "#232a33", "#a8702c", "#46574c", "#3a1b18"]
    x, y = np.meshgrid(np.arange(G), np.arange(G))
    cx = np.abs(x - 63.5)
    cy = np.abs(((y + 16) % 32) - 15.5)                             # medallions down the middle
    step = np.floor(cx / 3) * 3 + np.floor(cy / 1.5) * 3
    px[:] = 0
    for lim, c in [(42, 2), (36, 1), (30, 0), (21, 3), (15, 2), (9, 1), (3, 0)]:
        px[step < lim] = c
    side = np.abs(cx - 42)
    cy2 = np.abs((y % 32) - 15.5)
    s2 = np.floor(side / 2) * 2 + np.floor(cy2 / 1.0) * 1
    for lim, c in [(12, 1), (9, 4), (5, 3)]:
        px[s2 < lim] = c
    e = np.minimum(np.minimum(x, G - 1 - x), np.minimum(y, G - 1 - y))
    along = np.where(np.minimum(x, G - 1 - x) < np.minimum(y, G - 1 - y), y, x)
    px[e < 14] = 2
    tooth = np.abs((along % 8) - 3.5)
    px[(e < 13) & (e >= 6) & ((e - 6) < (4 - tooth) * 1.8)] = 1
    px[(e >= 13) & (e < 15)] = 3
    px[(e < 6)] = 0
    px[(e < 5) & (e >= 3)] = 1
    px[e < 1] = 5
    img = np.array([hexc(c) for c in pal])[px]
    img = np.repeat(np.repeat(img, n // G, 0), n // G, 1)
    ribs = 0.5 + 0.5 * np.sin(np.arange(n) * 2 * np.pi / 8.0)[:, None]
    f, g = fractal(n, 1.6, 441), fractal(n, 0.7, 442, sx=6.0, sy=0.5)
    save("rug_lodge", img * (0.72 + 0.12 * ribs + 0.18 * f + 0.16 * g)[..., None], smooth(ribs * np.ones((n, n)) * 1.2 + g, 1), 1.2)


def rug_braided():
    """An oval braided rag rug, rings of colour (the mesh is an oval: UVs run 0-1 across it)."""
    n = 512
    x, y = coords(n)
    dx, dy = (x - 0.5) * 2, (y - 0.5) * 2
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)
    rings = 17
    k = np.clip((rad * rings).astype(int), 0, rings)
    f = (rad * rings) % 1.0
    cols = np.array([hexc(c) for c in ["#c7b793", "#5d3a2a", "#8b3a2c", "#c7b793", "#38485a", "#8a7a55", "#5a6a55", "#38485a", "#c7b793",
                                       "#7a3026", "#4c3a30", "#c7b793", "#51604d", "#8b3a2c", "#c7b793", "#38485a", "#3a2a24", "#3a2a24"]])[k]
    tw = np.sin(ang * (k + 0.5) * 9.0 + (f - 0.5) * 3.0)
    col = cols * (0.72 + 0.20 * np.sin(f * np.pi) + 0.14 * tw)[..., None]
    fz = fractal(n, 0.7, 451)
    save("rug_braided", col * (0.86 + 0.2 * fz)[..., None], smooth(np.sin(f * np.pi) * 2.0 + tw * 0.8, 1), 1.8)


def _font(sz, bold=True):
    for p in ["/usr/share/fonts/truetype/dejavu/DejaVuSans%s.ttf" % ("-Bold" if bold else ""), "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"]:
        if os.path.exists(p):
            return ImageFont.truetype(p, sz)
    return ImageFont.load_default(sz)


def _landscape(w, h, seed, sky, far, near, water=None, sun=None):
    """An original little painting: sky, ridges, trees, maybe a lake."""
    r = rng(seed)
    im = Image.new("RGB", (w, h))
    d = ImageDraw.Draw(im)
    a, b = np.array(hexc(sky[0])), np.array(hexc(sky[1]))
    for y in range(h):
        c = a + (b - a) * min(1.0, y / (h * 0.6))
        d.line((0, y, w, y), fill=tuple(int(v * 255) for v in c))
    if sun:
        d.ellipse((w * 0.62, h * 0.18, w * 0.62 + h * 0.13, h * 0.31), fill=sun)
    for k in range(4):
        base = h * (0.42 + 0.09 * k)
        c = np.array(hexc(far)) + (np.array(hexc(near)) - np.array(hexc(far))) * (k / 3.0)
        pts, v = [(0, h)], base
        for i in range(41):
            v += r.normal(0, h * 0.028) + (base - v) * 0.12
            pts.append((w * i / 40.0, v))
        d.polygon(pts + [(w, h)], fill=tuple(int(q * 255) for q in c))
    if water:
        d.rectangle((0, h * 0.78, w, h), fill=water)
        for _ in range(40):
            x, y = r.random() * w, h * (0.79 + 0.2 * r.random())
            d.line((x, y, x + w * 0.09, y), fill="#d8d2b8", width=1)
    for _ in range(26):
        x = r.random() * w
        if abs(x - w * 0.5) < w * 0.17:
            continue
        y, t = h * (0.80 + 0.2 * r.random()), h * r.uniform(0.18, 0.34)
        for q in range(4):
            f = q / 4.0
            d.polygon([(x - t * 0.17 * (1.1 - f), y - t * f), (x + t * 0.17 * (1.1 - f), y - t * f), (x, y - t * (f + 0.42))],
                      fill=tuple(int(v * 255 * r.uniform(0.8, 1.1)) for v in hexc("#1f3328")))
    return im.filter(ImageFilter.GaussianBlur(0.7))


# The atlas: name -> (x, y, w, h) in 1024 px. cabin_furniture_build.py has the same table.
ATLAS = {
    "map": (0, 0, 512, 384), "lake": (512, 0, 256, 192), "dusk": (768, 0, 256, 192), "pines": (512, 192, 192, 256),
    "clock": (704, 192, 128, 128), "ends": (832, 192, 128, 128), "calendar": (704, 320, 128, 176), "note": (832, 320, 96, 128),
    "ammo": (0, 384, 256, 128), "crate": (256, 384, 256, 128), "locker": (0, 512, 256, 96), "med": (256, 512, 128, 128),
    "screen": (0, 640, 256, 192), "photo1": (384, 512, 128, 96), "photo2": (512, 512, 128, 96), "photo3": (640, 512, 128, 96),
    "dial": (768, 512, 128, 128), "target": (256, 640, 192, 256), "white": (1000, 1000, 24, 24), "paper": (896, 512, 128, 128),
    "topo2": (448, 640, 256, 256), "gauge": (704, 640, 128, 64), "spines": (704, 704, 256, 128), "ops": (0, 832, 256, 160),
}


def _contours(w, h, seed, ink="#8d6b3f", paper="#e6dcc0", green="#c6cfa2"):
    big = max(w, h)
    f = fractal(big if big % 2 == 0 else big + 1, 5.2, seed)[:h, :w]
    col = mix(hexc(green), hexc(paper), np.clip((f - 0.35) * 3.0, 0, 1))
    lv = f * 26.0
    line = np.abs((lv + 0.5) % 1.0 - 0.5)
    gy, gx = np.gradient(lv)
    wd = np.clip(np.sqrt(gx * gx + gy * gy), 0.02, 1) * 0.75
    col = mix_to(col, ink, np.clip(1.4 - line / wd, 0, 1) * 0.7)
    return Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8)), f


def print_atlas():
    n = 1024
    im = Image.new("RGB", (n, n), "#ffffff")

    def put(name, pic):
        x, y, w, h = ATLAS[name]
        im.paste(pic.resize((w, h), Image.LANCZOS), (x, y))

    # The county map on the mission board: contours, a river, roads, a grid and pencilled marks.
    m, f = _contours(1024, 768, 461)
    d = ImageDraw.Draw(m)
    r = rng(462)

    def wander(x, y, dx, dy, steps, wob):
        pts = []
        for i in range(steps + 1):
            pts.append((x + dx * i / steps + r.normal(0, wob), y + dy * i / steps + r.normal(0, wob)))
        return pts
    d.line(wander(-10, 180, 1050, 420, 26, 12), fill="#6f9fb5", width=13, joint="curve")
    d.line(wander(300, -10, 240, 800, 18, 9), fill="#b0493a", width=8, joint="curve")
    d.line(wander(-10, 620, 1050, -330, 22, 8), fill="#7a7467", width=6, joint="curve")
    for i in range(1, 8):
        d.line((i * 128, 0, i * 128, 768), fill="#9aa3a8", width=1)
    for i in range(1, 6):
        d.line((0, i * 128, 1024, i * 128), fill="#9aa3a8", width=1)
    for (x, y) in [(330, 250), (700, 470), (820, 180), (190, 590)]:
        for k in range(r.integers(4, 8)):
            a, b = x + r.normal(0, 34), y + r.normal(0, 28)
            d.rectangle((a, b, a + 12, b + 9), fill="#3f3a36")
        d.ellipse((x - 62, y - 56, x + 62, y + 56), outline="#c0281e", width=6)
    d.line((805, 165, 835, 195), fill="#c0281e", width=7)
    d.line((835, 165, 805, 195), fill="#c0281e", width=7)
    d.rectangle((0, 0, 1023, 767), outline="#f2ead4", width=26)
    d.rectangle((24, 24, 999, 743), outline="#4a4438", width=3)
    put("map", m)
    t, _ = _contours(512, 512, 463, ink="#4a6a7d", paper="#dfe3dc", green="#cfd9cf")
    ImageDraw.Draw(t).rectangle((0, 0, 511, 511), outline="#f4f4ee", width=16)
    put("topo2", t)
    put("lake", _landscape(512, 384, 464, ("#8fb0c4", "#e9d9b8"), "#8d9db0", "#3b5240", water="#5f8496"))
    put("dusk", _landscape(512, 384, 465, ("#3b3f63", "#e08a4c"), "#8a6272", "#2a2c38", sun="#f7d9a0"))
    put("pines", _landscape(384, 512, 466, ("#b9c6c4", "#ece6d6"), "#a3b1ab", "#4c6353"))

    c = Image.new("RGB", (256, 256), "#efe6cf")
    d = ImageDraw.Draw(c)
    d.ellipse((4, 4, 251, 251), fill="#f3ebd6", outline="#3a2a1c", width=6)
    for i in range(60):
        a = i * np.pi / 30.0
        r0 = 0.80 if i % 5 == 0 else 0.86
        d.line((128 + 112 * r0 * np.sin(a), 128 - 112 * r0 * np.cos(a), 128 + 104 * np.sin(a), 128 - 104 * np.cos(a)), fill="#2a211a", width=5 if i % 5 == 0 else 2)
    for a, ln, w in [(np.radians(306), 58, 10), (np.radians(54), 84, 6)]:
        d.line((128, 128, 128 + ln * np.sin(a), 128 - ln * np.cos(a)), fill="#1c1612", width=w)
    d.ellipse((119, 119, 137, 137), fill="#8a6a30")
    put("clock", c)

    # The sawn end of a log: rings, a couple of checks.
    q = 256
    x, y = coords(q)
    wob = fractal(q, 3.0, 467) * 0.10
    rr = np.sqrt((x - 0.48) ** 2 + (y - 0.52) ** 2) + wob
    ring = 0.5 + 0.5 * np.sin(rr * 2 * np.pi * 22)
    col = mix(hexc("#a97c4c"), hexc("#dcb985"), np.clip(ring * 0.8 + 0.2 * fractal(q, 0.8, 468), 0, 1))
    ang = np.arctan2(y - 0.52, x - 0.48)
    for a0 in (0.6, 2.9, -1.7):
        col = mix_to(col, "#5a3a20", np.clip(1.3 - np.abs(((ang - a0 + np.pi) % (2 * np.pi)) - np.pi) * rr / 0.006, 0, 1) * (rr < 0.45) * 0.8)
    put("ends", Image.fromarray(np.clip(col * 255, 0, 255).astype(np.uint8)))

    c = Image.new("RGB", (256, 352), "#f2efe6")
    d = ImageDraw.Draw(c)
    c.paste(_landscape(256, 160, 469, ("#9fc0d6", "#f0e4c8"), "#90a5b5", "#41563f"), (0, 0))
    d.text((128, 180), "DECEMBER", font=_font(26), fill="#8b2a22", anchor="mm")
    for i in range(31):
        gx, gy = (i + 1) % 7, (i + 1) // 7
        d.text((22 + gx * 35, 214 + gy * 27), str(i + 1), font=_font(15), fill="#2a2a2a", anchor="mm")
        if i < 21:
            d.line((12 + gx * 35, 206 + gy * 27, 32 + gx * 35, 222 + gy * 27), fill="#b0463a", width=2)
    put("calendar", c)
    for name, bg, lines in [("note", "#efe08f", 7), ("paper", "#ece8dc", 9)]:
        x0, y0, w, h = ATLAS[name]
        c = Image.new("RGB", (w * 2, h * 2), bg)
        d = ImageDraw.Draw(c)
        for i in range(lines):
            yy = 26 + i * (h * 2 - 40) / lines
            d.line((18, yy, 18 + (w * 2 - 40) * r.uniform(0.45, 1.0), yy + r.normal(0, 1)), fill="#4b4f63", width=5)
        put(name, c)

    def stencil(name, bg, fg, rows, wear=0.25):
        x0, y0, w, h = ATLAS[name]
        c = Image.new("RGB", (w * 2, h * 2), bg)
        d = ImageDraw.Draw(c)
        for (tx, sz, yy) in rows:
            d.text((w, h * 2 * yy), tx, font=_font(sz), fill=fg, anchor="mm")
        a = np.asarray(c, np.float64) / 255.0
        big = 512 if max(w, h) * 2 <= 512 else 1024
        k = fractal(big, 1.2, sum(map(ord, name)))[:h * 2, :w * 2]
        a = mix_arr(a, np.broadcast_to(np.array(hexc(bg)), a.shape), np.clip((k - 0.55) * 8, 0, 1) * wear * 2) * (0.86 + 0.24 * k)[..., None]
        put(name, Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)))
    stencil("ammo", "#454c33", "#d9c24a", [("5.56 MM", 78, 0.28), ("BALL  840 CTG", 44, 0.58), ("LOT 07-19", 36, 0.80)])
    stencil("crate", "#b08d5c", "#33261a", [("7.62 x 39", 70, 0.30), ("1120 ROUNDS", 46, 0.60), ("HANDLE WITH CARE", 32, 0.82)])
    stencil("locker", "#4a5236", "#d8d3b8", [("U.S.", 84, 0.36), ("LOCKER, FOOT", 38, 0.76)])
    c = Image.new("RGB", (256, 256), "#e9e7df")
    d = ImageDraw.Draw(c)
    d.rectangle((100, 40, 156, 216), fill="#b3261e")
    d.rectangle((40, 100, 216, 156), fill="#b3261e")
    put("med", c)

    # A scanner / CRT picture.
    c = Image.new("RGB", (512, 384), "#0d1712")
    d = ImageDraw.Draw(c)
    for i in range(9):
        d.text((30, 34 + i * 38), "%03d.%03d  %s" % (r.integers(118, 470), r.integers(0, 999), ["CLEAR", "SCAN", "COUNTY", "TAC 2", "OPEN"][int(r.integers(0, 5))]),
               font=_font(24), fill="#69d08c" if i != 3 else "#e8d27a")
    put("screen", c)
    # The laptop: FIELD OPS, a map with the jobs on it, a list, a bar.
    c = Image.new("RGB", (768, 480), "#0c1a24")
    g = m.resize((470, 352), Image.LANCZOS)
    a = np.asarray(g, np.float64) / 255.0
    lum = a.mean(-1)
    red = np.clip((a[..., 0] - a[..., 1] - 0.18) * 4, 0, 1)
    a = np.stack([0.05 + 0.10 * lum, 0.16 + 0.42 * lum, 0.24 + 0.46 * lum], -1)
    a = mix_arr(a, np.broadcast_to(np.array(hexc("#ff7a4a")), a.shape), red)
    c.paste(Image.fromarray(np.clip(a * 255, 0, 255).astype(np.uint8)), (22, 84))
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, 768, 58), fill="#15384a")
    d.text((26, 30), "FIELD OPS", font=_font(34), fill="#d9f3ff", anchor="lm")
    d.ellipse((720, 20, 738, 38), fill="#5fe08a")
    for i, col_ in enumerate(["#ffb45a", "#5fc7e8", "#5fc7e8"]):
        y = 84 + i * 90
        d.rectangle((514, y, 746, y + 76), fill="#143243", outline=col_, width=3)
        for k_, ln in enumerate((170, 120, 90)):
            d.rectangle((530, y + 14 + k_ * 19, 530 + ln, y + 23 + k_ * 19), fill="#a9d9ea" if k_ == 0 else "#4f8197")
    d.rectangle((514, 366, 746, 436), fill="#1f6d52")
    d.text((630, 401), "READY", font=_font(30), fill="#e6fff2", anchor="mm")
    put("ops", c)
    for k, (nm, sky, far, near) in enumerate([("photo1", ("#a9c3cf", "#ecdfc3"), "#8f9fa0", "#46573f"), ("photo2", ("#c9b48f", "#efe0bd"), "#9c8a70", "#4c3f33"),
                                              ("photo3", ("#8799ab", "#d9d9d2"), "#77828b", "#2f3b3a")]):
        p = _landscape(256, 192, 470 + k, sky, far, near)
        d = ImageDraw.Draw(p)
        for i in range(2 + k):                                           # some people a long way off
            x = 90 + i * 34
            d.ellipse((x - 7, 104, x + 7, 120), fill="#3a2c24")
            d.rectangle((x - 11, 120, x + 11, 166), fill=["#59402f", "#3f4b3a", "#6b2f28", "#2f3a4a"][i % 4])
        d.rectangle((0, 0, 255, 191), outline="#f3efe4", width=12)
        put(nm, p)

    c = Image.new("RGB", (256, 256), "#1a1b1c")                          # safe dial
    d = ImageDraw.Draw(c)
    d.ellipse((6, 6, 249, 249), fill="#c9c6bd")
    d.ellipse((58, 58, 197, 197), fill="#1d1e20")
    for i in range(100):
        a = i * np.pi / 50.0
        r0 = 82 if i % 10 == 0 else (94 if i % 5 == 0 else 102)
        d.line((128 + r0 * np.sin(a), 128 - r0 * np.cos(a), 128 + 114 * np.sin(a), 128 - 114 * np.cos(a)), fill="#17181a", width=4 if i % 10 == 0 else 2)
    put("dial", c)
    c = Image.new("RGB", (384, 512), "#e6dfca")                          # paper silhouette target
    d = ImageDraw.Draw(c)
    d.polygon([(142, 40), (242, 40), (252, 150), (330, 190), (344, 470), (40, 470), (54, 190), (132, 150)], fill="#2b2c2e")
    for k in range(4):
        d.ellipse((192 - 26 - 28 * k, 286 - 34 - 34 * k, 192 + 26 + 28 * k, 286 + 34 + 34 * k), outline="#d9d2bd", width=3)
    for _ in range(9):
        a, b = r.normal(194, 26), r.normal(280, 34)
        d.ellipse((a - 6, b - 6, a + 6, b + 6), fill="#efe9d6")
    put("target", c)
    c = Image.new("RGB", (256, 128), "#d8d5cc")                          # gauges and knobs
    d = ImageDraw.Draw(c)
    for k in range(3):
        d.ellipse((14 + k * 80, 24, 84 + k * 80, 94), fill="#f4f2ea", outline="#222222", width=5)
        d.line((49 + k * 80, 59, 49 + k * 80 + [-20, 14, 22][k], 34 + k * 5), fill="#b3261e", width=5)
    put("gauge", c)
    c = Image.new("RGB", (512, 256), "#2a211b")                          # a row of book spines
    d = ImageDraw.Draw(c)
    x = 0
    cols = ["#5a241f", "#23384a", "#2f4536", "#8a6b35", "#3a302a", "#a5987c", "#6b4a2c", "#443a55"]
    while x < 512:
        w = int(r.integers(18, 40))
        cc = cols[int(r.integers(0, len(cols)))]
        d.rectangle((x, 0, x + w - 2, 255), fill=cc)
        for yy in (30, 40, 206):
            d.line((x + 3, yy, x + w - 5, yy), fill="#cdb67a", width=3)
        d.rectangle((x + 5, 70, x + w - 8, 150), fill="#d5c493" if r.random() < 0.4 else cc)
        x += w
    put("spines", c)
    im.save(os.path.join(OUT, "print.png"))
    print("   print")


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, fn in [("log_wall", log_wall), ("floor_plank", floor_plank), ("ceiling_board", ceiling_board), ("stone_wall", stone_wall),
                     ("stone", stone), ("concrete_wall", concrete_wall), ("concrete_floor", concrete_floor), ("bark", bark), ("leather", leather),
                     ("weave", weave), ("butcher", butcher), ("granite", granite), ("pegboard", pegboard), ("quilt", quilt),
                     ("rug_lodge", rug_lodge), ("rug_braided", rug_braided), ("print", print_atlas)]:
        if want(name):
            fn()
    if any(want(k) for k in ("wood_walnut", "wood_oak", "wood_pine")):
        woods()
    if want("plaid_red") or want("plaid_green"):
        plaids()


if __name__ == "__main__":
    main()
