"""Original seamless textures for the school texture pool.

Same approach as make_textures.py (tileable FFT noise + simple geometry, so
the output is ours to ship): painted concrete block, glazed wall tile, brick,
VCT, terrazzo, quarry tile, gym maple, commercial carpet, 2x4 lay-in ceiling
tile, flat roofs, parking-lot asphalt and sidewalk. Writes PNGs (+ *_normal
maps for the bumpy ones) with size tags into assets/textures/school/<category>/.

Usage: python3 tools/textures/make_school_textures.py [out_root] [--only name,...]
Re-running gives identical files (fixed seeds).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import make_textures as mt  # noqa: E402
from make_textures import N, coords, fractal, hexc, mix, rng, save, shade, smooth  # noqa: E402

mt.ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "assets/textures/school"


def flat_col(col):
    return np.broadcast_to(np.array(hexc(col)), (N, N, 3)).copy()


def joints(fx, fy, wx, wy):
    """Height of a concave mortar / grout joint (0 in the joint, 1 on the face)."""
    ex = np.minimum(fx, 1.0 - fx) / wx
    ey = np.minimum(fy, 1.0 - fy) / wy
    return np.clip(np.minimum(ex, ey), 0, 1)


# ---------------------------------------------------------------- walls

def cmu():
    """Painted 8 x 16 in concrete block, running bond: 2 blocks x 4 courses per 32 in."""
    x, y = coords()
    rows, cols = 4, 2
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * 0.5 / cols) % 1.0
    fx, fy = (u * cols) % 1.0, (y * rows) % 1.0
    face = joints(fx, fy, 0.02, 0.04)
    pores = fractal(N, 0.3, 201)
    pits = np.clip((fractal(N, 0.1, 202) - 0.8) * 5, 0, 1)
    for name, col, seed in [("cmu_cream", "#e2d9c0", 1), ("cmu_buff", "#d8cdae", 2), ("cmu_sky", "#c1d1db", 3), ("cmu_mint", "#c6dbc6", 4),
                            ("cmu_butter", "#e7da9f", 5), ("cmu_grey", "#d5d5d0", 6), ("cmu_seafoam", "#a9cbbd", 7), ("cmu_white", "#ebeae4", 8)]:
        peel = fractal(N, 0.9, 210 + seed)
        c = shade(flat_col(col), 0.9 + 0.05 * face + 0.04 * pores + 0.03 * peel - 0.05 * pits)
        h = face * 0.8 + pores * 0.15 - pits * 0.3
        save("walls", name + "@32in", c, smooth(h), 3.0)


def wall_tile():
    x, y = coords()
    for name, col, n, seed in [("glazed_4in_white", "#eceae4", 6, 221), ("glazed_4in_mint", "#bcd8c8", 6, 222), ("glazed_4in_buff", "#e0d2b0", 6, 223)]:
        r = rng(seed)
        cx = np.floor(x * n).astype(int)
        cy = np.floor(y * n).astype(int)
        tone = r.random((n, n))[cy, cx]
        fx, fy = (x * n) % 1.0, (y * n) % 1.0
        face = joints(fx, fy, 0.05, 0.05)
        c = shade(flat_col(col), 0.94 + 0.06 * tone)
        c = mix(np.broadcast_to(np.array(hexc("#b8b4aa")), (N, N, 3)), c, face)
        save("walls/tile", name + "@2ft", c, smooth(face), 2.5)


# ---------------------------------------------------------------- outside

def brick():
    """Modular brick, running bond: 4 bricks x 12 courses per 32 in."""
    x, y = coords()
    rows, cols = 12, 4
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * 0.5 / cols) % 1.0
    col = np.floor(u * cols).astype(int)
    fx, fy = (u * cols) % 1.0, (y * rows) % 1.0
    face = joints(fx, fy, 0.03, 0.09)
    grit = fractal(N, 0.4, 231)
    for name, a, b, mortar, seed in [("brick_red", "#8e3d2c", "#b0583f", "#c9c3b5", 232), ("brick_brown", "#5e3326", "#7d4532", "#b9b2a4", 233),
                                     ("brick_tan", "#b89a72", "#d1b58e", "#d8d2c4", 234), ("brick_blend", "#7a3a2d", "#a8704f", "#c4bdb0", 235)]:
        tone = rng(seed).random((rows, cols * 2))[row, col]
        c = mix(hexc(a), hexc(b), tone)
        c = shade(c, 0.88 + 0.18 * grit)
        c = mix(np.broadcast_to(np.array(hexc(mortar)), (N, N, 3)), c, face)
        save("exterior/brick", name + "@32in", c, smooth(face * 0.9 + grit * 0.1), 4.0)


def roofs():
    x, y = coords()
    stones = smooth(fractal(N, 0.0, 241), 2)
    stones = (stones - stones.min()) / (stones.max() - stones.min())
    stones = np.clip((stones - 0.35) * 3.0, 0, 1)
    big = fractal(N, 2.0, 242)
    c = mix(hexc("#4a4844"), hexc("#b3aea5"), np.clip(0.75 * stones + 0.25 * big, 0, 1))
    save("roofs", "gravel_ballast@4ft", c, stones, 3.0)
    seam = (x * 1.0) % 1.0
    m = shade(flat_col("#d9dbd8"), 0.94 + 0.05 * fractal(N, 2.5, 243))
    m[(seam < 0.006) | (seam > 0.994)] *= 0.82
    save("roofs", "membrane_white@8ft", m)


def ground():
    x, y = coords()
    agg = fractal(N, 0.15, 251)
    patch = fractal(N, 2.4, 252)
    c = mix(hexc("#2a2a2b"), hexc("#4a4946"), np.clip(0.55 * agg + 0.45 * patch, 0, 1))
    c[agg > 0.86] = hexc("#6d6a64")
    save("ground/asphalt", "lot_asphalt@4ft", c, agg * 0.6, 2.0)
    fx, fy = x % 1.0, y % 1.0
    joint = (fx < 0.006) | (fx > 0.994) | (fy < 0.006) | (fy > 0.994)
    s = shade(flat_col("#b3afa6"), 0.9 + 0.1 * fractal(N, 1.2, 253))
    s[joint] *= 0.6
    save("ground/concrete", "sidewalk_5ft@5ft", s, np.where(joint, 0.0, 1.0), 2.0)


# ---------------------------------------------------------------- floors

def vct():
    """12 in vinyl composition tile, 4 x 4 per 4 ft, with the through-body speckle."""
    x, y = coords()
    n = 4
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    seam = (fx < 0.006) | (fx > 0.994) | (fy < 0.006) | (fy > 0.994)
    chips = fractal(N, 0.05, 261)
    streak = fractal(N, 1.2, 262, sx=3.0, sy=0.5)
    sets = [
        ("vct_cream", ["#e4dccb", "#ddd4c1", "#e9e2d2"], 263),
        ("vct_checker_tan", ["#e6dfcf", "#b7a68a"], 264),
        ("vct_grey_blue", ["#d7d8d4", "#d0d2cf", "#8fa0b0"], 265),
        ("vct_white_black", ["#ebe9e3", "#ebe9e3", "#ebe9e3", "#2b2b2c"], 266),
        ("vct_green_cream", ["#e5dfcc", "#7f9a83"], 267),
    ]
    for name, cols, seed in sets:
        r = rng(seed)
        if "checker" in name or "green" in name:
            idx = (cx + cy) % 2
        else:
            idx = r.integers(0, len(cols), (n, n))[cy, cx]
        pal = np.array([hexc(c) for c in cols])
        c = pal[idx]
        c = shade(c, 0.93 + 0.05 * streak)
        c[chips > 0.83] *= 0.8
        c[chips < 0.12] = np.minimum(c[chips < 0.12] * 1.08, 1.0)
        c[seam] *= 0.85
        save("floors/vinyl", name + "@4ft", c)


def terrazzo():
    x, y = coords()
    for name, base, chips_c, seed in [("terrazzo_grey", "#b9b5ad", ["#efece6", "#57524b", "#8e8a83", "#c9b89c"], 271),
                                      ("terrazzo_rose", "#c9b2a3", ["#f2ebe4", "#6b4c42", "#a88370", "#e0d3c5"], 272)]:
        r = rng(seed)
        c = flat_col(base)
        for i, cc in enumerate(chips_c):
            f = smooth(fractal(N, 0.0, seed + i * 10), 1)          # marble chips, a few px across
            c[f > np.quantile(f, 0.93 - 0.02 * i)] = hexc(cc)
        c = shade(c, 0.95 + 0.06 * fractal(N, 2.0, seed + 99))
        fx, fy = x % 1.0, y % 1.0
        strip = (fx < 0.004) | (fx > 0.996) | (fy < 0.004) | (fy > 0.996)
        c[strip] = hexc("#b08d57")          # brass divider strips, 4 ft grid
        save("floors/terrazzo", name + "@4ft", c)


def quarry_and_ceramic():
    x, y = coords()
    n = 4
    r = rng(281)
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    face = joints(fx, fy, 0.04, 0.04)
    tone = r.random((n, n))[cy, cx]
    c = mix(hexc("#8a3b26"), hexc("#a5502f"), tone)
    c = shade(c, 0.9 + 0.12 * fractal(N, 0.8, 282))
    c = mix(np.broadcast_to(np.array(hexc("#6f6a62")), (N, N, 3)), c, face)
    save("floors/tile", "quarry_red_6in@2ft", c, smooth(face), 2.5)
    n = 8
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    face = joints(fx, fy, 0.06, 0.06)
    pal = np.array([hexc("#d9d8d2"), hexc("#cfd0cb"), hexc("#8d9aa1")])
    c = pal[rng(283).choice(3, (n, n), p=[0.48, 0.44, 0.08])[cy, cx]]
    c = mix(np.broadcast_to(np.array(hexc("#9b978e")), (N, N, 3)), c, face)
    save("floors/tile", "ceramic_3in_grey@2ft", c, smooth(face), 2.0)


def gym_maple():
    """2 1/4 in maple strip, boards running one way, staggered end joints."""
    x, y = coords()
    strips = 21                          # per 4 ft
    s = np.floor(y * strips).astype(int)
    r = rng(291)
    tone = r.random(strips)[s]
    off = r.random(strips)[s]
    grain = np.flipud(mt.wood_grain(N, 292, rings=40.0))
    c = mix(hexc("#c79a63"), hexc("#e3bf8c"), np.clip(0.35 * tone + 0.65 * grain, 0, 1))
    fy = (y * strips) % 1.0
    ends = ((x + off * 0.7) % 0.5) < 0.004
    c[(fy < 0.04) | ends] *= 0.78
    c = shade(c, 0.97 + 0.04 * fractal(N, 2.0, 293))
    save("floors/wood", "gym_maple@4ft", c, grain * 0.15, 0.8)


def carpet():
    x, y = coords()
    for name, a, b, seed in [("loop_navy", "#2d3a52", "#4a5a78", 301), ("loop_charcoal", "#3b3c3e", "#5f6064", 302), ("loop_teal", "#2e4f52", "#4d7174", 303)]:
        loops = fractal(N, 0.0, seed)
        tweed = fractal(N, 0.6, seed + 1)
        rowsx = 0.5 + 0.5 * np.sin(y * N * np.pi / 2)
        c = mix(hexc(a), hexc(b), np.clip(0.5 * loops + 0.3 * tweed + 0.2 * rowsx, 0, 1))
        save("floors/carpet", name + "@2ft", c, loops, 1.5)


def ceilings():
    """2 x 4 ft lay-in acoustic tile in a white grid (one repeat = 4 ft)."""
    x, y = coords()
    fiss = fractal(N, 1.0, 311, sx=1.0, sy=1.0)
    worm = np.clip((fractal(N, 0.4, 312) - 0.7) * 4, 0, 1)
    tone = rng(313).random((2, 1))
    t = tone[np.floor(y * 2).astype(int), 0]
    base = shade(flat_col("#e9e8e3"), 0.95 + 0.03 * t[..., None][..., 0] + 0.03 * fiss - 0.12 * worm)
    grid = (x < 0.008) | (x > 0.992) | (np.abs((y * 2) % 1.0) < 0.016) | (np.abs((y * 2) % 1.0) > 0.984)
    base[grid] = hexc("#f4f4f2")
    h = np.where(grid, 1.0, 0.6 - worm * 0.4)
    save("ceilings", "act_2x4_fissured@4ft", base, smooth(h), 2.5)
    pin = fractal(N, 0.0, 314)
    c2 = shade(flat_col("#ecebe7"), 0.95 + 0.04 * fractal(N, 1.5, 315))
    c2[pin > 0.88] *= 0.85
    grid2 = (x < 0.008) | (x > 0.992) | (np.abs((x * 2) % 1.0) < 0.016) | (np.abs((x * 2) % 1.0) > 0.984) | (np.abs((y * 2) % 1.0) < 0.016) | (np.abs((y * 2) % 1.0) > 0.984)
    c2[grid2] = hexc("#f4f4f2")
    save("ceilings", "act_2x2_pinhole@4ft", c2, smooth(np.where(grid2, 1.0, 0.7)), 2.0)


def counters():
    x, y = coords()
    brush = fractal(N, 1.0, 321, sx=0.05, sy=6.0)
    c = shade(flat_col("#b8bcbe"), 0.88 + 0.14 * brush)
    save("counters", "stainless_brushed@2ft", c)
    speck = fractal(N, 0.05, 322)
    c = flat_col("#1e1f21")
    c[speck > 0.85] = hexc("#3a3c40")
    save("counters", "epoxy_resin_black@2ft", c)


if __name__ == "__main__":
    for fn in [cmu, wall_tile, brick, roofs, ground, vct, terrazzo, quarry_and_ceramic, gym_maple, carpet, ceilings, counters]:
        fn()
