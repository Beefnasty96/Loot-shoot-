"""Original seamless textures for the bank texture pool.

Same approach as make_textures.py (tileable FFT noise + simple geometry, so the
output is ours to ship): polished marble and granite, limestone ashlar and a
rusticated base, travertine, white stucco (EIFS), raised wood paneling, large
porcelain tile, vinyl plank, bank carpet tile and a plaster ceiling. Writes PNGs
(+ *_normal maps for the bumpy ones) with size tags into assets/textures/bank/<category>/.
The bank also borrows the school's folders (block, VCT, ACT ceilings, brick).

Usage: python3 tools/textures/make_bank_textures.py [out_root] [--only name,...]
Re-running gives identical files (fixed seeds).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import make_textures as mt  # noqa: E402
from make_textures import N, coords, fractal, hexc, mix, rng, save, shade, smooth  # noqa: E402

mt.ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "assets/textures/bank"


def flat_col(col):
    return np.broadcast_to(np.array(hexc(col)), (N, N, 3)).copy()


def joints(fx, fy, wx, wy):
    ex = np.minimum(fx, 1.0 - fx) / wx
    ey = np.minimum(fy, 1.0 - fy) / wy
    return np.clip(np.minimum(ex, ey), 0, 1)


def veins(seed, freq=3.0, sharp=10.0, sx=1.0, sy=1.0):
    """Marble veining: thin lines where a smoothly warped sine crosses zero (tileable)."""
    x, y = coords()
    t1 = fractal(N, 3.2, seed, sx=sx, sy=sy)      # big, smooth folds
    t2 = fractal(N, 2.4, seed + 1)                # smaller wiggle
    cloud = fractal(N, 1.8, seed + 2)
    v = np.sin(2 * np.pi * (freq * x + 1.0 * y) + 9.0 * (t1 - 0.5) + 2.5 * (t2 - 0.5))
    return np.exp(-sharp * np.abs(v)), cloud


def _blocks(rows, cols, x, y, offset=0.5):
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * offset / cols) % 1.0
    col = np.floor(u * cols).astype(int)
    return row, col, (u * cols) % 1.0, (y * rows) % 1.0


# ---------------------------------------------------------------- floors

def marble():
    """Polished marble floor tiles (24 in), each tile its own cut of the slab."""
    x, y = coords()
    n = 2
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    seam = ((x * n) % 1.0 < 0.004) | ((x * n) % 1.0 > 0.996) | ((y * n) % 1.0 < 0.004) | ((y * n) % 1.0 > 0.996)
    for name, base, vein_c, cloud, seed in [("marble_carrara", "#e9e8e4", "#8f939a", "#d6d6d4", 801),
                                            ("marble_crema", "#e6d8bd", "#a8916a", "#d9c8a8", 802),
                                            ("marble_nero", "#25262a", "#d8d6d0", "#34353a", 803),
                                            ("marble_verde", "#2f4a3d", "#c9d6cc", "#3c5a4a", 804)]:
        v, t = veins(seed, 1.0, 22.0, 1.5, 0.7)
        v2, _ = veins(seed + 7, 2.0, 40.0)
        c = mix(hexc(base), hexc(cloud), np.clip(t, 0, 1))
        c = mix(c, np.broadcast_to(np.array(hexc(vein_c)), (N, N, 3)), np.clip(v * 0.85 + v2 * 0.35, 0, 1))
        flip = rng(seed + 20).random((n, n))[cy, cx] > 0.5
        c = np.where(flip[..., None], c[:, ::-1], c)
        c[seam] *= 0.8
        save("floors/marble", name + "@4ft", c)
    # Black and white checkerboard of marble squares (the classic banking hall).
    vw, tw = veins(811, 1.0, 22.0)
    vb, tb = veins(812, 1.0, 22.0)
    white = mix(mix(hexc("#ecebe6"), hexc("#d8d8d5"), np.clip(tw, 0, 1)), np.broadcast_to(np.array(hexc("#9a9ea4")), (N, N, 3)), np.clip(vw * 0.8, 0, 1))
    black = mix(mix(hexc("#1f2023"), hexc("#2e2f33"), np.clip(tb, 0, 1)), np.broadcast_to(np.array(hexc("#bdbab3")), (N, N, 3)), np.clip(vb * 0.7, 0, 1))
    n = 2
    chk = ((np.floor(x * n) + np.floor(y * n)) % 2).astype(bool)
    c = np.where(chk[..., None], black, white)
    seam = ((x * n) % 1.0 < 0.004) | ((x * n) % 1.0 > 0.996) | ((y * n) % 1.0 < 0.004) | ((y * n) % 1.0 > 0.996)
    c[seam] *= 0.75
    save("floors/marble", "marble_checker@4ft", c)


def porcelain():
    """Large-format porcelain tile, 24 x 48 in, offset a third."""
    x, y = coords()
    for name, col, seed in [("porcelain_greige_24x48", "#c9c3b8", 821), ("porcelain_concrete_24x48", "#a9a9a6", 822), ("porcelain_white_24x48", "#e3e1dc", 823)]:
        row, col_i, fx, fy = _blocks(4, 1, x, y, offset=1.0 / 3.0)
        f = joints(fx, fy, 0.003, 0.006)
        tone = rng(seed).random((4, 2))[row % 4, col_i % 2]
        c = shade(flat_col(col), 0.94 + 0.05 * tone + 0.04 * fractal(N, 1.2, seed + 1))
        c = mix(np.broadcast_to(np.array(hexc("#8d8a84")), (N, N, 3)), c, f)
        save("floors/tile", name + "@8ft", c, smooth(f), 1.5)


def plank():
    """Luxury vinyl plank (7 x 48 in), random joints."""
    x, y = coords()
    for name, a, b, seed in [("lvp_oak_grey", "#9c948a", "#b1a99e", 831), ("lvp_walnut", "#6a4b34", "#7d5a40", 832), ("lvp_white_oak", "#c4ad8a", "#d4bf9c", 833)]:
        grain = mt.wood_grain(N, seed, rings=26.0)
        rows = 8
        row = np.floor(y * rows).astype(int)
        offs = rng(seed + 1).random(rows)
        u = (x + offs[row]) % 1.0
        tone = rng(seed + 2).random((rows, 2))[row, (u * 2).astype(int) % 2]
        c = shade(mix(hexc(a), hexc(b), grain), 0.92 + 0.1 * tone)
        seam = ((y * rows) % 1.0 < 0.02) | ((u * 2) % 1.0 < 0.004)
        c[seam] *= 0.8
        save("floors/wood", name + "@8ft", c, grain * 0.1, 0.6)


def carpet_tiles():
    x, y = coords()
    for name, a, b, seed in [("bank_carpet_navy", "#1e2b45", "#30405e", 841), ("bank_carpet_charcoal", "#33353a", "#474a50", 842), ("bank_carpet_burgundy", "#4a1d24", "#5f2a32", 843)]:
        loops = fractal(N, 0.0, seed)
        stripe = (np.sin(2 * np.pi * (x * 8 + 0.15 * fractal(N, 1.0, seed + 1))) > 0.6).astype(float)
        c = mix(hexc(a), hexc(b), np.clip(0.55 * loops + 0.3 * stripe, 0, 1))
        seam = ((x * 2) % 1.0 < 0.004) | ((y * 2) % 1.0 < 0.004)
        c[seam] *= 0.85
        save("floors/carpet", name + "@4ft", c, loops, 1.5)


# ---------------------------------------------------------------- walls and outside

def stone():
    """Limestone ashlar (24 x 48 in blocks) and a rusticated base with deep joints."""
    x, y = coords()
    for name, col, seed in [("limestone_ashlar", "#d8cfbd", 851), ("limestone_grey_ashlar", "#c8c6bf", 852), ("sandstone_ashlar", "#cdb592", 853)]:
        row, col_i, fx, fy = _blocks(4, 2, x, y)
        f = joints(fx, fy, 0.008, 0.016)
        tone = rng(seed).random((4, 4))[row, col_i % 4]
        grain = fractal(N, 1.4, seed + 1)
        pits = np.clip((fractal(N, 0.1, seed + 2) - 0.85) * 6, 0, 1)
        c = shade(flat_col(col), 0.9 + 0.07 * tone + 0.06 * grain - 0.06 * pits)
        c = mix(np.broadcast_to(np.array(hexc("#b9b2a3")), (N, N, 3)), c, f)
        save("exterior/stone", name + "@8ft", c, smooth(f * 0.8 + grain * 0.15 - pits * 0.2), 3.0)
    # Rusticated: big blocks with chamfered, deep V joints (the ground storey of a classic bank).
    row, col_i, fx, fy = _blocks(2, 1, x, y)
    f = joints(fx, fy, 0.05, 0.1)
    grain = fractal(N, 1.2, 861)
    tone = rng(860).random((2, 2))[row, col_i % 2]
    c = shade(flat_col("#d4cab6"), 0.6 + 0.35 * f + 0.06 * grain + 0.04 * tone)
    save("exterior/stone", "limestone_rusticated@8ft", c, smooth(f), 5.0)
    # Travertine (inside: banking hall walls, counter fronts).
    lay = fractal(N, 1.8, 871, sx=4.0, sy=0.3)
    holes = np.clip((fractal(N, 0.2, 872, sx=3.0, sy=0.5) - 0.8) * 5, 0, 1)
    c = shade(mix(hexc("#d9c9a8"), hexc("#c6b18b"), np.clip(lay, 0, 1)), 1.0 - 0.25 * holes)
    save("walls", "travertine@4ft", c, smooth(1.0 - holes), 2.0)


def stucco():
    """EIFS / stucco: fine sand finish (the white entry tower of a modern branch)."""
    for name, col, seed in [("eifs_white", "#ecebe5", 881), ("eifs_cream", "#e8dfc9", 882), ("eifs_tan", "#d3c3a3", 883)]:
        sand = fractal(N, 0.0, seed)
        drift = fractal(N, 2.0, seed + 1)
        c = shade(flat_col(col), 0.94 + 0.04 * sand + 0.03 * drift)
        save("exterior/stucco", name + "@4ft", c, sand, 1.5)


def paneling():
    """Raised wood panels (inside the classic banking hall, offices and the board room)."""
    x, y = coords()
    for name, a, b, seed in [("panel_mahogany", "#5a2a1c", "#6d3624", 891), ("panel_walnut", "#4b3424", "#5e4330", 892), ("panel_oak", "#9b7146", "#ad8255", 893)]:
        grain = mt.wood_grain(N, seed, rings=12.0)
        grain_v = mt.wood_grain(N, seed + 5, rings=12.0).T
        u, v = (x * 2) % 1.0, y % 1.0       # two panels across, one high per repeat
        inset = (u > 0.12) & (u < 0.88) & (v > 0.08) & (v < 0.92)
        bevel = np.clip(np.minimum(np.minimum(u - 0.12, 0.88 - u), np.minimum(v - 0.08, 0.92 - v)) / 0.04, 0, 1)
        g = np.where(inset, grain_v, grain)
        c = mix(hexc(a), hexc(b), g)
        light = np.where(inset, 0.92 + 0.12 * bevel, 1.0)
        # Frame shadow lines round each panel.
        edge = inset & (bevel < 0.15)
        c = shade(c, light)
        c[edge] *= 0.75
        h = np.where(inset, 0.4 + 0.6 * bevel, 1.0)
        save("walls/paneling", name + "@4ft", c, smooth(h), 3.0)


def counters_and_ceiling():
    """Granite counter tops, and a smooth plaster ceiling."""
    for name, base, specks, seed in [("granite_black", "#1d1d20", ["#4a4a50", "#8c8c90"], 901),
                                     ("granite_ubatuba", "#1f2620", ["#3d5a40", "#a59a6a"], 902),
                                     ("granite_baltic_brown", "#4b3a2e", ["#8a6a4a", "#1e1a18"], 903)]:
        c = flat_col(base)
        for i, sc in enumerate(specks):
            f = fractal(N, 0.0, seed + i * 10)
            c[f > np.quantile(f, 0.86 - 0.08 * i)] = hexc(sc)
        c = shade(c, 0.95 + 0.06 * fractal(N, 1.5, seed + 99))
        save("counters", name + "@2ft", c)
    pl = fractal(N, 1.6, 911)
    c = shade(flat_col("#efece4"), 0.96 + 0.04 * pl)
    save("ceilings", "plaster_smooth@4ft", c, pl * 0.2, 0.5)


if __name__ == "__main__":
    for fn in [marble, porcelain, plank, carpet_tiles, stone, stucco, paneling, counters_and_ceiling]:
        fn()
