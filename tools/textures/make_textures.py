"""Original seamless textures for the suburban house texture pool.

Everything is made from tileable noise (FFT-filtered, so it wraps exactly)
and simple geometry, so the output is ours to ship. Writes PNGs (and
*_normal.png maps) with real-world size tags into
assets/textures/suburban_house/<category>/, the folders TexturePool reads.

Usage: python3 tools/textures/make_textures.py [out_root] [--only name,...]
Re-running gives identical files (fixed seeds).

TEX_N=<pixels> (environment) renders at another size than 512. Patterns are laid
out relative to the tile, and the blurs and normal-map slopes scale with the size,
so a bigger render is the same texture with more detail. set_density.py uses this
to give every floor and wall the same pixels per foot.
"""
import os
import sys

import numpy as np
from PIL import Image

N = int(os.environ.get("TEX_N", "512"))
SCALE = N / 512.0          # how much bigger than the 512 px the looks were tuned at
ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "assets/textures/suburban_house"
ONLY = None
for a in sys.argv[1:]:
    if a.startswith("--only"):
        ONLY = set(a.split("=", 1)[1].split(","))


# ---------------------------------------------------------------- helpers

def rng(seed):
    return np.random.default_rng(seed)


def fractal(n=N, beta=2.0, seed=0, sx=1.0, sy=1.0, lo=1.0):
    """Tileable fractal noise in 0..1. beta: spectral slope (higher = smoother).
    sx/sy stretch the features (sx > 1 makes long streaks along x)."""
    r = rng(seed)
    w = r.standard_normal((n, n))
    fy = np.fft.fftfreq(n)[:, None] * n * sy
    fx = np.fft.fftfreq(n)[None, :] * n * sx
    f = np.sqrt(fx * fx + fy * fy)
    f[0, 0] = 1.0
    amp = 1.0 / np.maximum(f, lo) ** (beta / 2.0)
    amp[0, 0] = 0.0
    if n > 512:
        # Grain (chips, speckle, fibres) keeps its real size at a bigger render:
        # nothing finer than a 512 px render could hold. Edges drawn from the
        # tile's geometry (grout, joints, seams) still get the extra sharpness.
        raw_y = np.abs(np.fft.fftfreq(n)[:, None] * n)
        raw_x = np.abs(np.fft.fftfreq(n)[None, :] * n)
        amp[(raw_x > 256) | (raw_y > 256)] = 0.0
    out = np.real(np.fft.ifft2(np.fft.fft2(w) * amp))
    out -= out.min()
    return out / max(out.max(), 1e-9)


def smooth(a, k=1):
    """k passes of a small blur at 512 px; more passes at a bigger size so the blur
    covers the same share of the tile (its width grows with the square root)."""
    out = a.copy()
    for _ in range(max(k, round(k * SCALE * SCALE)) if k > 0 else 0):
        out = (out + np.roll(out, 1, 0) + np.roll(out, -1, 0) + np.roll(out, 1, 1) + np.roll(out, -1, 1)) / 5.0
    return out


def coords(n=N):
    y, x = np.mgrid[0:n, 0:n].astype(np.float64)
    return x / n, y / n


def mix(c0, c1, t):
    c0 = np.array(c0, dtype=np.float64)
    c1 = np.array(c1, dtype=np.float64)
    return c0 + (c1 - c0) * t[..., None]


def shade(rgb, t):
    """Multiply colour by a scalar field."""
    return rgb * t[..., None]


def normal_from(h, strength=2.0):
    strength *= SCALE          # same slope per inch at any size
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    nz = np.ones_like(h)
    l = np.sqrt(dx * dx + dy * dy + nz * nz)
    n = np.stack([-dx / l, dy / l, nz / l], -1)
    return (n * 0.5 + 0.5)


def save(category, name, rgb, height=None, strength=3.0):
    if ONLY and name.split("@")[0] not in ONLY:
        return
    d = os.path.join(ROOT, category)
    os.makedirs(d, exist_ok=True)
    img = np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8)
    Image.fromarray(img, "RGB").save(os.path.join(d, name + ".png"), optimize=True)
    if height is not None:
        nm = np.clip(normal_from(height, strength) * 255.0 + 0.5, 0, 255).astype(np.uint8)
        stem, _, tag = name.partition("@")
        Image.fromarray(nm, "RGB").save(os.path.join(d, stem + "_normal" + ("@" + tag if tag else "") + ".png"), optimize=True)
    print("  ", category, name)


def hexc(h):
    h = h.lstrip("#")
    return [int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4)]


def wood_grain(n, seed, rings=18.0, stretch=0.08, wobble=0.6):
    """Grain running along x: growth rings from a warped y coordinate, plus fibre streaks."""
    x, y = coords(n)
    warp = smooth(fractal(n, 4.0, seed, sx=4.0, sy=1.0), 8)            # long, gentle bends along the board
    warp2 = smooth(fractal(n, 3.0, seed + 2, sx=2.0, sy=1.0), 4)
    fine = fractal(n, 0.9, seed + 1, sx=8.0, sy=0.25)       # fibres
    v = (y + (warp - 0.5) * wobble * 0.35 + (warp2 - 0.5) * 0.04) * rings
    ring = 0.5 + 0.5 * np.sin(v * 2 * np.pi)
    ring = ring ** 2.5
    return np.clip(0.5 * ring + 0.5 * fine, 0, 1)


# ---------------------------------------------------------------- floors

def carpets():
    x, y = coords()
    for name, col, seed, kind in [
        ("berber_oat", "#b7a98c", 11, "loop"), ("plush_dusty_rose", "#9c7b7e", 12, "plush"),
        ("plush_slate_blue", "#56627a", 13, "plush"), ("shag_harvest", "#8a6a3a", 14, "shag"),
        ("loop_grey", "#7d7f7e", 15, "loop"), ("plush_teal", "#3f6b6b", 16, "plush"),
    ]:
        c = np.array(hexc(col))
        fine = fractal(N, 0.3, seed)
        clumps = fractal(N, 2.4, seed + 50)
        if kind == "loop":
            loops = (0.5 + 0.5 * np.sin(x * 2 * np.pi * 96) * np.sin((y + 0.5 * (np.floor(x * 96) % 2) / 96) * 2 * np.pi * 96)) ** 0.7
            h = 0.55 * loops + 0.3 * fine + 0.15 * clumps
            flecks = (fractal(N, 0.1, seed + 9) > 0.78) * 0.12
            t = 0.78 + 0.32 * h - flecks
        elif kind == "shag":
            strands = fractal(N, 0.1, seed + 3, sx=1.0, sy=4.0) * 0.5 + fractal(N, 0.1, seed + 4, sx=4.0, sy=1.0) * 0.5
            h = 0.7 * strands + 0.3 * clumps
            t = 0.45 + 0.9 * h
        else:
            h = 0.45 * fine + 0.55 * clumps
            t = 0.82 + 0.28 * h
        save("floors/carpet", name + "@2ft", shade(np.broadcast_to(c, (N, N, 3)), t), h, 2.5)


def wood_floors():
    for name, light, dark, seed in [
        ("oak_strip", "#b5895a", "#7d5733", 21), ("cherry_strip", "#8e4f34", "#5a2c1b", 22),
        ("maple_strip", "#d4b98f", "#a88a5f", 23), ("weathered_grey", "#9a948a", "#6a655d", 24),
    ]:
        planks = 12
        x, y = coords()
        r = rng(seed)
        row = np.floor(y * planks).astype(int)
        # Random seam offset per row; boards 1/2 .. 1 tile long.
        offs = r.random(planks)
        u = (x + offs[row]) % 1.0
        length = r.choice([0.25, 1.0 / 3.0, 0.5], planks)[row]      # boards a quarter to half the tile long
        idx = np.floor(u / length).astype(int)
        board_id = row * 8 + idx
        tone = r.random(planks * 8 + 8)[board_id]
        grain = wood_grain(N, seed, rings=planks * 1.6)
        t = np.clip(0.35 + 0.65 * grain, 0, 1)
        col = mix(hexc(dark), hexc(light), t * (0.75 + 0.25 * tone))
        col *= (0.88 + 0.12 * tone)[..., None]
        fy = (y * planks) % 1.0
        fu = (u / length) % 1.0
        edge = (fy < 0.035) | (fy > 0.965)
        end = (fu < 0.008) | (fu > 0.992)
        groove = edge | end
        col[groove] *= 0.45
        h = grain * 0.25
        h[groove] -= 0.8
        save("floors/wood", name + "@4ft", col, smooth(h), 2.0)


def tiles():
    x, y = coords()
    # 12 in ceramic, white / beige, 4 x 4 per 4 ft
    for name, col, grout, n, seed in [("ceramic_white_12in", "#e9e7e1", "#b9b4a9", 4, 31), ("travertine_beige_12in", "#cdbb9c", "#a4977f", 4, 32)]:
        r = rng(seed)
        cx = np.floor(x * n).astype(int)
        cy = np.floor(y * n).astype(int)
        tone = r.random((n, n))[cy, cx]
        noise = fractal(N, 1.6, seed)
        veins = fractal(N, 2.8, seed + 5, sx=3.0, sy=0.6) if "trav" in name else np.zeros((N, N))
        c = np.array(hexc(col)) * (0.92 + 0.08 * tone)[..., None]
        c = shade(c, 0.94 + 0.08 * noise - 0.05 * np.clip((veins - 0.7) * 6, 0, 1))
        fx, fy = (x * n) % 1.0, (y * n) % 1.0
        g = (fx < 0.02) | (fx > 0.98) | (fy < 0.02) | (fy > 0.98)
        c[g] = hexc(grout)
        h = np.where(g, 0.0, 1.0)
        save("floors/tile", name + "@4ft", c, smooth(h, 2), 3.0)
    # black/white checker 9 in
    n = 4
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    chk = ((cx + cy) % 2).astype(float)
    noise = fractal(N, 1.4, 33)
    c = mix(hexc("#efece4"), hexc("#1d1d1f"), chk)
    c = shade(c, 0.95 + 0.07 * noise)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    g = (fx < 0.012) | (fx > 0.988) | (fy < 0.012) | (fy > 0.988)
    c[g] = hexc("#8a8780")
    save("floors/tile", "checker_bw_9in@3ft", c, smooth(np.where(g, 0.0, 1.0), 2), 2.5)
    # 1 in mosaic (bathrooms)
    n = 24
    r = rng(34)
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    pal = np.array([hexc("#f2f2ee"), hexc("#dfe3e4"), hexc("#c9d3d6")])
    c = pal[r.integers(0, 3, (n, n))[cy, cx]]
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    g = (fx < 0.08) | (fx > 0.92) | (fy < 0.08) | (fy > 0.92)
    c[g] = hexc("#a9a7a0")
    save("floors/tile", "mosaic_1in@2ft", c, smooth(np.where(g, 0.0, 1.0)), 2.0)


def vinyl():
    x, y = coords()
    # 80s faux-brick sheet vinyl
    rows, cols = 8, 4
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * 0.5 / cols) % 1.0
    col = np.floor(u * cols).astype(int)
    r = rng(41)
    tone = r.random((rows, cols * 2))[row, col]
    c = mix(hexc("#a8653f"), hexc("#c98a5c"), tone)
    speck = fractal(N, 0.2, 41)
    c = shade(c, 0.9 + 0.15 * speck)
    fy, fx = (y * rows) % 1.0, (u * cols) % 1.0
    g = (fy < 0.05) | (fx < 0.025)
    c[g] = hexc("#d9cdb8")
    save("floors/vinyl", "faux_brick_80s@3ft", c)
    # faux tile with diamond inset
    n = 4
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    diamond = (np.abs(fx - 0.5) + np.abs(fy - 0.5)) < 0.22
    speck = fractal(N, 0.15, 42)
    c = np.broadcast_to(np.array(hexc("#e6dfcf")), (N, N, 3)).copy()
    c[diamond] = hexc("#8fa39a")
    c = shade(c, 0.93 + 0.1 * speck)
    g = (fx < 0.015) | (fy < 0.015)
    c[g] = hexc("#bdb3a0")
    save("floors/vinyl", "faux_tile_diamond@3ft", c)


# ---------------------------------------------------------------- walls & ceilings

def walls():
    x, y = coords()
    # orange-peel painted drywall
    for name, col, seed in [("paint_eggshell_blue", "#c7d3db", 51), ("paint_mint", "#cfe0cf", 52), ("paint_peach", "#ead2bf", 53), ("paint_butter", "#ece0b4", 54)]:
        peel = fractal(N, 0.9, seed)
        save("walls", name + "@2ft", shade(np.broadcast_to(np.array(hexc(col)), (N, N, 3)), 0.95 + 0.06 * peel), peel * 0.4, 1.5)
    # pinstripe wallpaper
    for name, a, b, seed in [("wallpaper_sage_stripe", "#c9cfb4", "#9aa585", 55), ("wallpaper_rose_stripe", "#e2c8c2", "#b98c86", 56)]:
        stripes = ((x * 12) % 1.0)
        band = (stripes < 0.35).astype(float) + 0.5 * ((stripes > 0.6) & (stripes < 0.66))
        paper = fractal(N, 1.0, seed)
        c = mix(hexc(a), hexc(b), np.clip(band, 0, 1))
        save("walls", name + "@2ft", shade(c, 0.96 + 0.05 * paper))
    # damask: motif on a half-drop lattice
    for name, bg, fg, seed in [("wallpaper_damask_cream", "#e5dcc6", "#c4b48e", 57), ("wallpaper_damask_burgundy", "#6e2a2f", "#8f4a4c", 58)]:
        cells = 4
        cx = (x * cells) % 1.0
        cy = (y * cells + 0.5 * (np.floor(x * cells) % 2)) % 1.0
        dx, dy = (cx - 0.5) * 2, (cy - 0.5) * 2
        rr = np.sqrt(dx * dx * 1.6 + dy * dy)
        ang = np.arctan2(dy, np.abs(dx))
        petal = np.cos(ang * 5) * 0.18 + 0.55
        motif = (rr < petal) & (rr > petal - 0.12)
        motif |= (rr < 0.16)
        motif |= (np.abs(dx) < 0.04) & (np.abs(dy) < 0.85)
        paper = fractal(N, 1.0, seed)
        c = mix(hexc(bg), hexc(fg), motif.astype(float))
        save("walls", name + "@2ft", shade(c, 0.96 + 0.05 * paper))
    # '70s dark wood paneling, groove every 16 in (3 per 4 ft) plus faux grooves
    for name, light, dark, seed in [("paneling_walnut", "#6d4a2c", "#3c2615", 59), ("paneling_knotty_pine", "#c79a63", "#8b6036", 60)]:
        g = wood_grain(N, seed, rings=10.0)
        g = np.rot90(g)          # grain runs vertically
        c = mix(hexc(dark), hexc(light), np.clip(0.3 + 0.7 * g, 0, 1))
        if "pine" in name:
            knots = fractal(N, 3.5, seed + 7)
            c = shade(c, 1.0 - 0.45 * np.clip((knots - 0.82) * 6, 0, 1))
        fx = (x * 3) % 1.0
        sub = (x * 9) % 1.0
        groove = (fx < 0.012) | (fx > 0.988)
        faux = ((sub < 0.006) | (sub > 0.994)) & ~groove
        c[groove] *= 0.3
        c[faux] *= 0.7
        h = g * 0.2
        h[groove] = -1.0
        h[faux] = -0.4
        save("walls", name + "@4ft", c, smooth(h), 2.5)
    # beadboard (bathrooms), white
    fx = (x * 16) % 1.0
    bead = np.exp(-((fx - 0.5) / 0.06) ** 2) * 0.6 - ((fx < 0.03) | (fx > 0.97)) * 1.0
    paint = fractal(N, 1.0, 61)
    c = shade(np.broadcast_to(np.array(hexc("#f0eee7")), (N, N, 3)), 0.9 + 0.08 * (bead + 1) / 1.6 + 0.03 * paint)
    save("walls", "beadboard_white@2ft", c, smooth(bead), 2.0)


def ceilings():
    for name, col, seed, beta in [("popcorn_white", "#ecebe6", 71, 0.7), ("popcorn_coarse", "#e6e3db", 72, 0.4), ("knockdown_white", "#efede8", 73, 2.2)]:
        h = fractal(N, beta, seed)
        if "knock" in name:
            h = np.clip((h - 0.45) * 4, 0, 1)
        t = (0.93 + 0.07 * h) if "knock" in name else (0.86 + 0.16 * h)
        save("ceilings", name + "@2ft", shade(np.broadcast_to(np.array(hexc(col)), (N, N, 3)), t), h, 2.0 if "knock" in name else 4.0)


# ---------------------------------------------------------------- exterior

def siding():
    x, y = coords()
    # vinyl lap siding: 4 in exposure, 12 courses per 4 ft
    for name, col, seed in [("lap_white", "#eceae3", 81), ("lap_almond", "#d9cba9", 82), ("lap_slate_blue", "#8d9dab", 83), ("lap_sage", "#a3ae92", 84), ("lap_buttercup", "#e3d08e", 85)]:
        courses = 12
        fy = (y * courses) % 1.0
        # Each course: shadow under the lip at the top, lighter toward the bottom.
        prof = np.clip(fy * 1.15, 0, 1) ** 0.6
        lip = fy < 0.06
        grain = fractal(N, 1.2, seed, sx=6.0, sy=0.25)
        t = 0.72 + 0.28 * prof + 0.04 * grain
        t[lip] = 0.55
        c = shade(np.broadcast_to(np.array(hexc(col)), (N, N, 3)), t)
        h = fy * 0.8 + grain * 0.05
        save("exterior/siding", name + "@4ft", c, h, 3.0)
    # brick, running bond
    for name, a, b, mortar, seed in [("brick_red", "#8e3b2b", "#6c2a1e", "#b8b2a6", 86), ("brick_tan", "#b88f67", "#8e6a48", "#c9c2b5", 87)]:
        rows, cols = 18, 6
        row = np.floor(y * rows).astype(int)
        u = (x + (row % 2) * 0.5 / cols) % 1.0
        col = np.floor(u * cols).astype(int)
        r = rng(seed)
        tone = r.random((rows, cols + 1))[row, col]
        noise = fractal(N, 1.0, seed)
        burn = fractal(N, 2.6, seed + 4)
        c = mix(hexc(b), hexc(a), np.clip(0.3 + 0.7 * tone, 0, 1))
        c = shade(c, 0.85 + 0.2 * noise - 0.12 * (burn > 0.7))
        fy, fx = (y * rows) % 1.0, (u * cols) % 1.0
        g = (fy < 0.12) | (fx < 0.035)
        c[g] = shade(np.array(hexc(mortar))[None, None, :] * np.ones((N, N, 1)), 0.9 + 0.1 * noise)[g]
        h = np.where(g, 0.0, 0.8 + 0.2 * noise)
        save("exterior/siding", name + "@4ft", c, smooth(h), 3.0)
    # cedar shakes: 7 rows per 4 ft, random widths
    rows = 7
    r = rng(88)
    row = np.floor(y * rows).astype(int)
    edges = [np.sort(np.concatenate([[0], r.random(9)])) for _ in range(rows)]
    shake = np.zeros((N, N), int)
    gap = np.zeros((N, N), bool)
    for i in range(rows):
        m = row == i
        e = edges[i]
        idx = np.searchsorted(e, x[m], side="right") - 1
        shake[m] = idx + i * 20
        dist = np.min(np.abs(x[m][:, None] - np.concatenate([e, [1.0]])[None, :]), axis=1)
        gap[m] = dist < 0.004
    tone = r.random(rows * 20 + 20)[shake]
    grain = np.rot90(wood_grain(N, 89, rings=30))
    c = mix(hexc("#5e4330"), hexc("#9a7451"), np.clip(0.25 + 0.55 * tone + 0.2 * grain, 0, 1))
    fy = (y * rows) % 1.0
    c = shade(c, 0.7 + 0.3 * fy)
    c[gap] *= 0.35
    h = fy * 0.7 + grain * 0.1
    h[gap] = -0.5
    save("exterior/siding", "cedar_shakes@4ft", c, smooth(h), 3.0)


def roofs():
    x, y = coords()
    for name, base, seed in [("three_tab_charcoal", "#3b3b3d", 91), ("three_tab_weathered_wood", "#5a4a3d", 92), ("three_tab_slate", "#4b5560", 93), ("three_tab_desert_tan", "#80705b", 94)]:
        rows, tabs = 10, 4
        row = np.floor(y * rows).astype(int)
        u = (x + (row % 2) * 0.5 / tabs + (row % 3) * 0.17) % 1.0
        tab = np.floor(u * tabs).astype(int)
        r = rng(seed)
        tone = r.random((rows, tabs + 1))[row, tab]
        gran = fractal(N, 0.05, seed)
        blot = fractal(N, 2.5, seed + 1)
        c = np.array(hexc(base)) * (0.85 + 0.25 * tone)[..., None]
        c = shade(c, 0.8 + 0.3 * gran + 0.08 * (blot - 0.5))
        fy, fx = (y * rows) % 1.0, (u * tabs) % 1.0
        shadow = fy > 0.86
        cut = (fx < 0.012) & (fy > 0.35)
        c[shadow] *= 0.45
        c[cut] *= 0.4
        h = 0.6 + 0.3 * gran + 0.4 * (1 - fy)
        h[shadow] = 0.0
        h[cut] = 0.1
        save("roofs", name + "@4ft", c, smooth(h), 2.5)


def ground():
    x, y = coords()
    for name, a, b, seed in [("lawn_kentucky", "#3f5f2a", "#6d8a3c", 101), ("lawn_dry_august", "#6b6a3a", "#9a8e52", 102)]:
        blades = fractal(N, 0.0, seed, sx=1.0, sy=3.0) * 0.7 + fractal(N, 0.0, seed + 5, sx=3.0, sy=1.0) * 0.3
        clumps = fractal(N, 2.4, seed + 1)
        dirt = fractal(N, 2.0, seed + 2)
        c = mix(hexc(a), hexc(b), np.clip(0.5 * blades + 0.5 * clumps, 0, 1))
        c = shade(c, 0.62 + 0.6 * blades)
        bare = np.clip((dirt - 0.8) * 5, 0, 1)
        c = c * (1 - bare[..., None]) + np.array(hexc("#5d4b35")) * bare[..., None]
        save("ground/lawn", name + "@6ft", c, blades * 0.5, 2.0)
    fine = fractal(N, 0.4, 103)
    stain = fractal(N, 2.6, 104)
    c = shade(np.broadcast_to(np.array(hexc("#a8a59e")), (N, N, 3)), 0.86 + 0.14 * fine - 0.1 * np.clip((stain - 0.65) * 3, 0, 1))
    brush = fractal(N, 0.8, 105, sx=4.0, sy=0.2)
    save("ground/concrete", "broom_finish@6ft", shade(c, 0.96 + 0.06 * brush), brush * 0.3 + fine * 0.2, 1.5)
    agg = fractal(N, 0.05, 106)
    stones = (agg > 0.72).astype(float) * 0.25 + (agg < 0.2) * -0.15
    patch = fractal(N, 2.4, 107)
    c = shade(np.broadcast_to(np.array(hexc("#3a3a3c")), (N, N, 3)), 0.85 + stones + 0.1 * patch)
    save("ground/asphalt", "worn_asphalt@6ft", c, agg * 0.4, 1.5)


def fences():
    x, y = coords()
    for name, light, dark, seed in [("cedar_privacy", "#a07a52", "#6d4f33", 111), ("grey_weathered_pine", "#8f8a80", "#5e5a53", 112)]:
        boards = 8
        b = np.floor(x * boards).astype(int)
        tone = rng(seed).random(boards)[b]
        g = np.rot90(wood_grain(N, seed, rings=14.0))
        c = mix(hexc(dark), hexc(light), np.clip(0.25 + 0.5 * g + 0.25 * tone, 0, 1))
        fx = (x * boards) % 1.0
        gap = (fx < 0.02) | (fx > 0.98)
        c[gap] *= 0.25
        h = g * 0.2
        h[gap] = -1
        save("fences", name + "@4ft", c, smooth(h), 2.5)


# ---------------------------------------------------------------- furniture, counters

def furniture():
    x, y = coords()
    for name, light, dark, seed, rings in [("veneer_oak", "#c09363", "#8c6136", 121, 5.0), ("veneer_walnut", "#6e4b31", "#3e2717", 122, 4.0), ("veneer_maple", "#dcc39b", "#b0915f", 123, 6.0), ("veneer_cherry", "#97553a", "#5f2e1e", 124, 4.5)]:
        g = wood_grain(N, seed, rings=rings, wobble=1.2)
        c = mix(hexc(dark), hexc(light), np.clip(0.2 + 0.8 * g, 0, 1))
        save("furniture/wood", name + "@2ft", c, g * 0.3, 1.0)
    # plaid (tartan): two band sets, woven
    for name, base, b1, b2, seed in [("plaid_hunter", "#2f4a35", "#7a2b2b", "#d6c27a", 125), ("plaid_navy_tan", "#25304a", "#b39b6d", "#8e3b39", 126)]:
        def bands(v, colw):
            out = np.zeros_like(v)
            for pos, w, val in colw:
                out = np.maximum(out, (np.abs(((v - pos + 0.5) % 1.0) - 0.5) < w) * val)
            return out
        sx = bands((x * 3) % 1.0, [(0.2, 0.08, 1.0), (0.6, 0.02, 0.6)])
        sy = bands((y * 3) % 1.0, [(0.2, 0.08, 1.0), (0.6, 0.02, 0.6)])
        twill = ((np.floor(x * N / 2) + np.floor(y * N / 2)) % 4 < 2).astype(float)
        warp = np.where(twill > 0, sx, sy)
        c = np.broadcast_to(np.array(hexc(base)), (N, N, 3)).copy()
        c = c * (1 - (sx * sy)[..., None] * 0.6) + np.array(hexc(b1)) * (warp * 0.7)[..., None]
        c = c + np.array(hexc(b2)) * ((bands((x * 3) % 1.0, [(0.6, 0.01, 1.0)]) + bands((y * 3) % 1.0, [(0.6, 0.01, 1.0)])) * 0.5)[..., None]
        c = shade(np.clip(c, 0, 1), 0.88 + 0.12 * twill)
        save("furniture/fabric", name + "@1ft", c)
    # tweed and corduroy
    tw = fractal(N, 0.2, 127)
    weave = ((np.floor(x * N / 3) + np.floor(y * N / 3)) % 2).astype(float)
    c = mix(hexc("#5d5244"), hexc("#a99880"), np.clip(0.6 * tw + 0.4 * weave, 0, 1))
    save("furniture/fabric", "tweed_brown@1ft", c, tw * 0.5, 1.5)
    fx = (x * 40) % 1.0
    rib = np.sin(fx * np.pi) ** 0.8
    nap = fractal(N, 0.6, 128)
    for name, col in [("corduroy_rust", "#9a4f2e"), ("corduroy_olive", "#69683a")]:
        c = shade(np.broadcast_to(np.array(hexc(col)), (N, N, 3)), 0.65 + 0.35 * rib + 0.06 * nap)
        save("furniture/fabric", name + "@1ft", c, rib, 2.0)


def counters():
    x, y = coords()
    speck = fractal(N, 0.05, 131)
    for name, base, a, b in [("laminate_speckled_almond", "#d8cdb5", "#8d7f66", "#f3ecdc"), ("laminate_speckled_grey", "#b9b8b2", "#6e6d68", "#e4e3de")]:
        c = np.broadcast_to(np.array(hexc(base)), (N, N, 3)).copy()
        c[speck > 0.8] = hexc(a)
        c[speck < 0.12] = hexc(b)
        save("counters", name + "@2ft", c)
    gr = fractal(N, 0.3, 132)
    big = fractal(N, 2.2, 133)
    c = mix(hexc("#2c2a28"), hexc("#7a6a5a"), np.clip(0.6 * gr + 0.4 * big, 0, 1))
    c[gr > 0.82] = hexc("#cfc6b8")
    c[(gr < 0.15)] = hexc("#14120f")
    save("counters", "granite_baltic@2ft", c)
    strips = 10
    s = np.floor(x * strips).astype(int)
    tone = rng(134).random(strips)[s]
    g = np.rot90(wood_grain(N, 135, rings=20.0))
    c = mix(hexc("#8d6236"), hexc("#d4a76f"), np.clip(0.2 + 0.4 * g + 0.4 * tone, 0, 1))
    fx = (x * strips) % 1.0
    c[(fx < 0.01) | (fx > 0.99)] *= 0.6
    save("counters", "butcher_block@2ft", c, g * 0.2, 1.0)


if __name__ == "__main__":
    for fn in [carpets, wood_floors, tiles, vinyl, walls, ceilings, siding, roofs, ground, fences, furniture, counters]:
        fn()
