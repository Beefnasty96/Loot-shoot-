"""Original seamless textures for the shopping mall texture pool.

Same approach as make_textures.py (tileable FFT noise + simple geometry, so the
output is ours to ship): polished granite and travertine floor tiles, a diagonal
marble checker, terrazzo with brass divider strips, large porcelain and wood-look
tile, quarry tile and mosaics for the food court, oak herringbone and parquet and
carpet tile for the stores; concourse walls (trowelled plaster in three colours,
limestone cladding, oak and walnut slats, board-formed concrete, painted brick),
store wallpapers; and ceilings (smooth gypsum, 2x2 lay-in, linear metal slats).
Writes PNGs (+ *_normal maps for the bumpy ones) with size tags into
assets/textures/mall/<category>/. The mall also borrows the school's, the bank's
and the theater's folders.

Usage: python3 tools/textures/make_mall_textures.py [out_root] [--only name,...]
Re-running gives identical files (fixed seeds).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import make_textures as mt  # noqa: E402
from make_textures import N, coords, fractal, hexc, mix, rng, save, shade, smooth  # noqa: E402

mt.ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "assets/textures/mall"


def flat_col(col):
    return np.broadcast_to(np.array(hexc(col)), (N, N, 3)).copy()


def joints(fx, fy, wx, wy):
    """1 inside a tile, falling to 0 in its grout lines (fx, fy: position in the tile 0..1)."""
    ex = np.minimum(fx, 1.0 - fx) / wx
    ey = np.minimum(fy, 1.0 - fy) / wy
    return np.clip(np.minimum(ex, ey), 0, 1)


def grid(n, x, y):
    return np.floor(x * n).astype(int), np.floor(y * n).astype(int), (x * n) % 1.0, (y * n) % 1.0


def veins(seed, freq=1.0, sharp=22.0, sx=1.5, sy=0.7):
    x, y = coords()
    t1 = fractal(N, 3.2, seed, sx=sx, sy=sy)
    t2 = fractal(N, 2.4, seed + 1)
    cloud = fractal(N, 1.8, seed + 2)
    v = np.sin(2 * np.pi * (freq * x + y) + 9.0 * (t1 - 0.5) + 2.5 * (t2 - 0.5))
    return np.exp(-sharp * np.abs(v)), cloud


def speckle(seed, colours, density):
    """Granite / terrazzo chips: a few colours scattered at the given densities."""
    out = []
    for i, d in enumerate(density):
        f = fractal(N, 0.0, seed + i)
        out.append(f > np.quantile(f, 1.0 - d))
    return out


# ---------------------------------------------------------------- floors

def granite():
    """Polished granite, 24 in tiles: grey salt-and-pepper and black with silver flecks."""
    x, y = coords()
    for name, base, chips, seed in [("mall_granite_grey", "#9a9a98", [("#2a2a2c", 0.16), ("#e8e6e2", 0.14), ("#6d6a68", 0.2)], 901),
                                    ("mall_granite_black", "#1c1c1f", [("#5a5b60", 0.12), ("#a9a9ad", 0.05), ("#3a3335", 0.15)], 902)]:
        c = shade(flat_col(base), 0.92 + 0.12 * fractal(N, 1.6, seed))
        masks = speckle(seed + 10, [h for h, _ in chips], [d for _, d in chips])
        for (h, _), m in zip(chips, masks):
            c[m] = hexc(h)
        cx, cy, fx, fy = grid(2, x, y)
        f = joints(fx, fy, 0.004, 0.004)
        c = mix(np.broadcast_to(np.array(hexc("#55534f")), (N, N, 3)), c, f)
        save("floors/marble", name + "@4ft", c)


def travertine_floor():
    """Honed travertine tiles (18 in), cream with the stone's pits and banding."""
    x, y = coords()
    band = fractal(N, 2.8, 911, sx=0.25, sy=3.0)
    pits = fractal(N, 0.4, 912)
    c = mix(hexc("#e3d3b4"), hexc("#cdb68f"), np.clip(band * 1.2 - 0.1, 0, 1))
    c = shade(c, 1.0 - 0.35 * (pits > np.quantile(pits, 0.985)))
    cx, cy, fx, fy = grid(3, x, y)
    f = joints(fx, fy, 0.006, 0.006)
    c = mix(np.broadcast_to(np.array(hexc("#bfae8e")), (N, N, 3)), c, f)
    save("floors/marble", "mall_travertine@54in", c, smooth(f) - 0.3 * (pits > np.quantile(pits, 0.985)), 1.5)


def marble_diamond():
    """Diamond checker of cream and rose marble (the tiles set at 45 degrees)."""
    x, y = coords()
    u, v = (x + y) % 1.0, (x - y) % 1.0
    chk = ((np.floor(u * 2) + np.floor(v * 2)) % 2).astype(bool)
    va, ta = veins(921)
    vb, tb = veins(922)
    cream = mix(mix(hexc("#ebe2d2"), hexc("#d9cdb8"), np.clip(ta, 0, 1)), flat_col("#b4a58c"), np.clip(va * 0.7, 0, 1))
    rose = mix(mix(hexc("#b98a80"), hexc("#a3766d"), np.clip(tb, 0, 1)), flat_col("#eadad2"), np.clip(vb * 0.6, 0, 1))
    c = np.where(chk[..., None], rose, cream)
    seam = ((u * 2) % 1.0 < 0.004) | ((u * 2) % 1.0 > 0.996) | ((v * 2) % 1.0 < 0.004) | ((v * 2) % 1.0 > 0.996)
    c[seam] *= 0.78
    save("floors/marble", "mall_marble_diamond@6ft", c)


def terrazzo_brass():
    """Poured terrazzo in big panels divided by brass strips: cream, and rose."""
    x, y = coords()
    for name, base, chips, seed in [("mall_terrazzo_brass_cream", "#e4dccb", [("#8c8478", 0.08), ("#fbf8f2", 0.06), ("#b99c74", 0.05)], 931),
                                    ("mall_terrazzo_brass_rose", "#d3b3a8", [("#7f6a62", 0.08), ("#f3e7e2", 0.07), ("#a8635a", 0.04)], 932)]:
        c = shade(flat_col(base), 0.95 + 0.08 * fractal(N, 1.4, seed))
        masks = speckle(seed + 10, [h for h, _ in chips], [d for _, d in chips])
        for (h, _), m in zip(chips, masks):
            c[m] = hexc(h)
        strip = ((x % 0.5) < 0.006) | ((y % 0.5) < 0.006)
        c[strip] = hexc("#b8923f")
        save("floors/terrazzo", name + "@8ft", c, strip.astype(float) * 0.2, 1.0)


def porcelain():
    """Store and concourse porcelain: 24 in squares (beige, grey) and 8 x 48 in wood-look planks."""
    x, y = coords()
    for name, col, seed in [("mall_porcelain_24_beige", "#d2c6b2", 941), ("mall_porcelain_24_grey", "#b3b2ae", 942)]:
        cx, cy, fx, fy = grid(2, x, y)
        tone = rng(seed).random((2, 2))[cy % 2, cx % 2]
        c = shade(flat_col(col), 0.94 + 0.05 * tone + 0.05 * fractal(N, 1.3, seed + 1))
        f = joints(fx, fy, 0.005, 0.005)
        c = mix(flat_col("#8f8a82"), c, f)
        save("floors/tile", name + "@4ft", c, smooth(f), 1.2)
    rows = 6
    row = np.floor(y * rows).astype(int)
    offs = rng(943).random(rows)
    u = (x + offs[row]) % 1.0
    grain = mt.wood_grain(N, 944, rings=30.0)
    tone = rng(945).random((rows, 2))[row, (u * 2).astype(int) % 2]
    c = shade(mix(hexc("#9b7c5c"), hexc("#b4946f"), grain), 0.9 + 0.12 * tone)
    seam = ((y * rows) % 1.0 < 0.012) | ((u * 2) % 1.0 < 0.004)
    c[seam] = hexc("#6c5a48")
    save("floors/tile", "mall_porcelain_woodlook@8ft", c, (~seam).astype(float) * 0.5 + grain * 0.1, 1.0)


def quarry():
    """Food court quarry tile, 8 in squares: terracotta and red, with dark grout."""
    x, y = coords()
    for name, a, b, seed in [("mall_quarry_terracotta", "#b2643c", "#c4774b", 951), ("mall_quarry_red", "#8e3a2c", "#a2493a", 952)]:
        cx, cy, fx, fy = grid(6, x, y)
        tone = rng(seed).random((6, 6))[cy % 6, cx % 6]
        c = mix(hexc(a), hexc(b), np.clip(tone * 0.8 + 0.3 * fractal(N, 0.8, seed + 1), 0, 1))
        f = joints(fx, fy, 0.05, 0.05)
        c = mix(flat_col("#4d4842"), c, f)
        save("floors/tile", name + "@4ft", c, smooth(f, 2), 2.5)


def store_wood():
    """Oak herringbone and walnut parquet (squares of four strips, turned alternately)."""
    x, y = coords()
    # Herringbone: strips 4 units long, 1 wide, at 45 degrees, alternating.
    n = 8.0
    u = (x + y) * n / 2.0
    v = (x - y) * n / 2.0
    k = np.floor(u).astype(int)
    alt = (k % 2) == 0
    along = np.where(alt, v + k * 0.5, -v + k * 0.5)
    piece = np.floor(along / 2.0).astype(int)
    tone = (np.sin(piece * 12.9898 + k * 78.233) * 43758.5453) % 1.0
    grain = mt.wood_grain(N, 961, rings=22.0)
    c = shade(mix(hexc("#a98058"), hexc("#c49c70"), grain), 0.86 + 0.16 * tone)
    seam = ((u % 1.0) < 0.03) | (((along / 2.0) % 1.0) < 0.012)
    c[seam] *= 0.7
    save("floors/wood", "mall_oak_herringbone@4ft", c, (~seam).astype(float) * 0.4, 1.0)
    # Parquet.
    cx, cy, fx, fy = grid(4, x, y)
    turn = ((cx + cy) % 2).astype(bool)
    strip = np.where(turn, np.floor(fx * 4), np.floor(fy * 4)).astype(int)
    tone = rng(962).random((4, 4, 4))[cy % 4, cx % 4, strip % 4]
    g1 = mt.wood_grain(N, 963, rings=18.0)
    g2 = g1.T
    grain = np.where(turn, g2, g1)
    c = shade(mix(hexc("#5a3d27"), hexc("#74503a"), grain), 0.86 + 0.18 * tone)
    seam = (np.where(turn, (fx * 4) % 1.0, (fy * 4) % 1.0) < 0.03) | (fx < 0.008) | (fy < 0.008)
    c[seam] *= 0.65
    save("floors/wood", "mall_oak_parquet_walnut@4ft", c, (~seam).astype(float) * 0.4, 1.0)


def carpet_tile():
    x, y = coords()
    for name, a, b, seed in [("mall_carpet_tile_slate", "#4a5058", "#5d646d", 971), ("mall_carpet_tile_taupe", "#7a6e62", "#8d8174", 972)]:
        loops = fractal(N, 0.0, seed)
        cx, cy, fx, fy = grid(2, x, y)
        turn = ((cx + cy) % 2).astype(bool)
        lines = np.where(turn, np.sin(2 * np.pi * x * 24), np.sin(2 * np.pi * y * 24)) > 0.5
        c = mix(hexc(a), hexc(b), np.clip(0.6 * loops + 0.35 * lines, 0, 1))
        seam = (fx < 0.004) | (fy < 0.004)
        c[seam] *= 0.85
        save("floors/carpet", name + "@4ft", c, loops, 1.5)


# ---------------------------------------------------------------- walls

def plaster():
    """Trowelled plaster, three colours: soft clouds and faint trowel arcs."""
    for name, col, seed in [("mall_plaster_white", "#ecebe6", 1001), ("mall_plaster_warm", "#e6dccb", 1002), ("mall_plaster_grey", "#cfd0cd", 1003)]:
        cloud = fractal(N, 2.2, seed)
        arcs = fractal(N, 1.2, seed + 1, sx=3.0, sy=0.5)
        c = shade(flat_col(col), 0.95 + 0.06 * cloud + 0.03 * arcs)
        save("walls", name + "@6ft", c, cloud * 0.3 + arcs * 0.2, 0.8)


def cladding():
    """Limestone cladding panels (24 x 48 in), stack bond with a narrow reveal."""
    x, y = coords()
    cx, cy, fx, fy = grid(2, x, y * 0.5 + 0.0)
    rows = 4
    row = np.floor(y * rows).astype(int)
    fy = (y * rows) % 1.0
    fx = (x * 2) % 1.0
    col = np.floor(x * 2).astype(int)
    tone = rng(1011).random((rows, 2))[row % rows, col % 2]
    stone = fractal(N, 1.8, 1012)
    c = shade(mix(hexc("#dccfb6"), hexc("#cbbb9c"), stone), 0.94 + 0.07 * tone)
    f = joints(fx, fy, 0.01, 0.02)
    c = mix(flat_col("#7b7262"), c, f)
    save("walls", "mall_stone_cladding@8ft", c, smooth(f) + 0.1 * stone, 2.0)


def slats():
    """Vertical wood slats over black felt: oak and walnut."""
    x, y = coords()
    for name, a, b, seed in [("mall_slat_oak", "#b38b5f", "#c9a174", 1021), ("mall_slat_walnut", "#5c3f2a", "#73523a", 1022)]:
        grain = mt.wood_grain(N, seed, rings=16.0).T
        n = 16
        fx = (x * n) % 1.0
        slat = (fx > 0.12) & (fx < 0.88)
        tone = rng(seed + 1).random(n)[np.floor(x * n).astype(int) % n]
        c = shade(mix(hexc(a), hexc(b), grain), 0.88 + 0.14 * tone)
        c[~slat] = hexc("#141414")
        save("walls", name + "@4ft", c, slat.astype(float), 3.0)


def board_concrete():
    """Board-formed concrete: plank marks, form-tie holes on a grid."""
    x, y = coords()
    rows = 8
    row = np.floor(y * rows).astype(int)
    tone = rng(1031).random(rows)[row % rows]
    grain = fractal(N, 2.0, 1032, sx=4.0, sy=0.3)
    c = shade(flat_col("#a6a49e"), 0.9 + 0.08 * tone + 0.08 * grain)
    seam = (y * rows) % 1.0 < 0.012
    c[seam] *= 0.82
    tx, ty = (x * 2) % 1.0, (y * 2) % 1.0
    tie = ((tx - 0.5) ** 2 + (ty - 0.5) ** 2) < 0.0012
    c[tie] = hexc("#55534f")
    save("walls", "mall_concrete_board@8ft", c, grain * 0.4 - tie * 0.8 - seam * 0.3, 2.0)


def painted_brick():
    """Brick painted white (a store's back wall)."""
    x, y = coords()
    rows = 12
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * 0.125) % 1.0
    fx = (u * 4) % 1.0
    fy = (y * rows) % 1.0
    f = joints(fx, fy, 0.03, 0.08)
    rough = fractal(N, 1.0, 1041)
    c = shade(flat_col("#ecebe5"), 0.9 + 0.1 * rough)
    c = mix(flat_col("#c9c7c0"), c, f)
    save("walls", "mall_brick_painted@32in", c, smooth(f) + 0.2 * rough, 2.5)


def wallpaper():
    """Store wallpapers: a two-tone stripe and a simple damask-ish repeat."""
    x, y = coords()
    stripe = ((x * 8) % 1.0) < 0.5
    c = np.where(stripe[..., None], flat_col("#d9d2c2"), flat_col("#c9bfa8"))
    c = shade(c, 0.97 + 0.03 * fractal(N, 1.0, 1051))
    save("walls", "mall_wallpaper_stripe@2ft", c)
    u, v = (x * 4) % 1.0 - 0.5, (y * 4) % 1.0 - 0.5
    r = np.sqrt(u * u + v * v)
    ang = np.arctan2(v, u)
    petal = (r < 0.3 + 0.08 * np.cos(4 * ang)) & (r > 0.12)
    diamond = (np.abs(u) + np.abs(v)) > 0.48
    c = flat_col("#2f4a45")
    c[petal | diamond] = hexc("#4f6d64")
    save("walls", "mall_wallpaper_damask_teal@2ft", c)


def mosaics():
    """Food court and restroom mosaics: 1 in glass tile, blue blend and terracotta blend."""
    x, y = coords()
    for name, cols, seed in [("mall_mosaic_blue", ["#2f6f9a", "#3f86b4", "#5aa0c8", "#9cc8de", "#22557a"], 1061),
                             ("mall_mosaic_terracotta", ["#b5603a", "#c97a4e", "#d9a070", "#8f4a2e", "#e6c79f"], 1062)]:
        n = 24
        cx, cy, fx, fy = grid(n, x, y)
        pick = rng(seed).integers(0, len(cols), (n, n))[cy % n, cx % n]
        c = np.zeros((N, N, 3))
        for i, h in enumerate(cols):
            c[pick == i] = hexc(h)
        f = joints(fx, fy, 0.12, 0.12)
        c = mix(flat_col("#d8d4cc"), c, f)
        save("walls/tile", name + "@2ft", c, smooth(f), 1.5)


# ---------------------------------------------------------------- ceilings

def ceilings():
    x, y = coords()
    c = shade(flat_col("#efeeea"), 0.97 + 0.03 * fractal(N, 2.4, 1071))
    save("ceilings", "mall_gypsum_smooth@8ft", c)
    cx, cy, fx, fy = grid(2, x, y)
    pin = fractal(N, 0.0, 1072) > 0.93
    c = shade(flat_col("#f1f0ec"), 1.0 - 0.08 * pin)
    f = joints(fx, fy, 0.012, 0.012)
    c = mix(flat_col("#d8d8d6"), c, f)
    save("ceilings", "mall_act_2x2_white@4ft", c, smooth(f), 1.5)
    n = 24
    fy2 = (y * n) % 1.0
    gap = fy2 < 0.25
    c = shade(flat_col("#d9dbdd"), 0.96 + 0.04 * np.sin(2 * np.pi * fy2))
    c[gap] = hexc("#1c1c1e")
    save("ceilings", "mall_metal_linear@4ft", c, (~gap).astype(float), 2.0)


if __name__ == "__main__":
    for fn in [granite, travertine_floor, marble_diamond, terrazzo_brass, porcelain, quarry, store_wood, carpet_tile,
               plaster, cladding, slats, board_concrete, painted_brick, wallpaper, mosaics, ceilings]:
        fn()
