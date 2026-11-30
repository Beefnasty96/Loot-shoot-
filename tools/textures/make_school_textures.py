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


# ================================================================ second set

def _block(rows, cols, x, y, offset=0.5):
    row = np.floor(y * rows).astype(int)
    u = (x + (row % 2) * offset / cols) % 1.0
    return row, np.floor(u * cols).astype(int), (u * cols) % 1.0, (y * rows) % 1.0


def cmu_more():
    """More block paints, a scuffed one, glazed block and plain painted drywall."""
    x, y = coords()
    row, col, fx, fy = _block(4, 2, x, y)
    face = joints(fx, fy, 0.02, 0.04)
    pores = fractal(N, 0.3, 401)
    pits = np.clip((fractal(N, 0.1, 402) - 0.8) * 5, 0, 1)
    for name, c0, seed in [("cmu_peach", "#e8cdb0", 1), ("cmu_lavender", "#cfc8dc", 2), ("cmu_pale_green_worn", "#bfd1b0", 3),
                           ("cmu_maroon", "#7a2f32", 4), ("cmu_navy", "#34466a", 5), ("cmu_school_gold", "#d8b04a", 6)]:
        peel = fractal(N, 0.9, 410 + seed)
        c = shade(flat_col(c0), 0.9 + 0.05 * face + 0.04 * pores + 0.03 * peel - 0.05 * pits)
        save("walls", name + "@32in", c, smooth(face * 0.8 + pores * 0.15 - pits * 0.3), 3.0)
    # Tan with scuffs and a darker band of grime low down (hallway wear).
    scuff = np.clip((fractal(N, 1.2, 420, sx=4.0, sy=0.5) - 0.62) * 4, 0, 1)
    c = shade(flat_col("#d6c8a8"), 0.9 + 0.05 * face + 0.04 * pores - 0.12 * scuff)
    save("walls", "cmu_tan_scuffed@32in", c, smooth(face * 0.8 + pores * 0.15), 3.0)
    # Glazed structural block: shiny 8x16 units, darker grout.
    tone = rng(421).random((4, 4))[row % 4, col % 4]
    g = mix(hexc("#e8dfc4"), hexc("#ddd2b2"), tone)
    g = mix(np.broadcast_to(np.array(hexc("#8f897b")), (N, N, 3)), g, joints(fx, fy, 0.015, 0.03))
    save("walls", "glazed_block_cream@32in", g, smooth(joints(fx, fy, 0.015, 0.03)), 2.5)
    d = shade(flat_col("#ece8de"), 0.96 + 0.04 * fractal(N, 1.6, 422))
    save("walls", "drywall_eggshell@4ft", d)


def wall_tile_more():
    x, y = coords()
    # 3x6 subway, running bond.
    row, col, fx, fy = _block(8, 4, x, y)
    face = joints(fx, fy, 0.03, 0.06)
    tone = rng(431).random((8, 8))[row, col]
    c = mix(np.broadcast_to(np.array(hexc("#a8a49a")), (N, N, 3)), shade(flat_col("#efeee9"), 0.95 + 0.05 * tone[..., None][..., 0]), face)
    save("walls/tile", "subway_3x6_white@2ft", c, smooth(face), 2.5)
    # 1 in mosaic, blue blend (pool walls).
    n = 24
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    f2 = joints((x * n) % 1.0, (y * n) % 1.0, 0.1, 0.1)
    pal = np.array([hexc("#5f9fc0"), hexc("#7fb6d1"), hexc("#3f84a9"), hexc("#a6cfe0")])
    c = pal[rng(432).integers(0, 4, (n, n))[cy, cx]]
    c = mix(np.broadcast_to(np.array(hexc("#d9dcd8")), (N, N, 3)), c, f2)
    save("walls/tile", "mosaic_1in_blue@2ft", c, smooth(f2), 2.0)
    for name, col0, seed in [("glazed_4in_green", "#6f9c7c", 433), ("glazed_4in_maroon", "#8a3a3c", 434)]:
        n = 6
        cx = np.floor(x * n).astype(int)
        cy = np.floor(y * n).astype(int)
        tone = rng(seed).random((n, n))[cy, cx]
        f3 = joints((x * n) % 1.0, (y * n) % 1.0, 0.05, 0.05)
        c = shade(flat_col(col0), 0.92 + 0.08 * tone)
        c = mix(np.broadcast_to(np.array(hexc("#c2beb3")), (N, N, 3)), c, f3)
        save("walls/tile", name + "@2ft", c, smooth(f3), 2.5)


def brick_more():
    x, y = coords()
    grit = fractal(N, 0.4, 441)
    sets = [("brick_cream", "#cdbb93", "#e0d0ad", "#d3cdbe", 442, 0.5), ("brick_orange", "#a8552f", "#c56d3e", "#cfc8b9", 443, 0.5),
            ("brick_ironspot", "#4d2b24", "#6e3b2d", "#a59d90", 444, 0.5), ("brick_old_red", "#8a3a2a", "#9c4a33", "#9a948a", 445, 0.5)]
    for name, a, b, mortar, seed, off in sets:
        row, col, fx, fy = _block(12, 4, x, y, off)
        face = joints(fx, fy, 0.03, 0.09)
        tone = rng(seed).random((12, 8))[row, col]
        c = shade(mix(hexc(a), hexc(b), tone), 0.88 + 0.18 * grit)
        if name == "brick_ironspot":
            c[fractal(N, 0.0, seed + 1) > np.quantile(fractal(N, 0.0, seed + 1), 0.96)] *= 0.45
        c = mix(np.broadcast_to(np.array(hexc(mortar)), (N, N, 3)), c, face)
        save("exterior/brick", name + "@32in", c, smooth(face * 0.9 + grit * 0.1), 4.0)
    # Flemish bond: header and stretcher alternate in every course.
    rows = 12
    row = np.floor(y * rows).astype(int)
    unit = 6.0                                   # header 1 + stretcher 2 = 3 per repeat, 2 repeats
    u = (x * unit + (row % 2) * 1.5) % 3.0
    is_header = u < 1.0
    fx = np.where(is_header, u, (u - 1.0) / 2.0) % 1.0
    face = joints(fx, (y * rows) % 1.0, 0.035, 0.09)
    c = np.where(is_header[..., None], np.array(hexc("#5d2b22")), np.array(hexc("#9a4632")))
    c = shade(c, 0.88 + 0.18 * grit)
    c = mix(np.broadcast_to(np.array(hexc("#cbc4b6")), (N, N, 3)), c, face)
    save("exterior/brick", "brick_flemish@32in", c, smooth(face * 0.9 + grit * 0.1), 4.0)


def vct_more():
    x, y = coords()
    n = 4
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    seam = (fx < 0.006) | (fx > 0.994) | (fy < 0.006) | (fy > 0.994)
    chips = fractal(N, 0.05, 451)
    streak = fractal(N, 1.2, 452, sx=3.0, sy=0.5)
    sets = [("vct_blue_checker", ["#e3ddcc", "#3f5f8c"], "checker"), ("vct_red_checker", ["#e3ddcc", "#8c3634"], "checker"),
            ("vct_speckle_grey", ["#c9c9c4", "#c2c3bf", "#cfcfca"], "random"), ("vct_tan_random", ["#cdb999", "#d8c7a9", "#bfa985", "#e0d2b8"], "random"),
            ("vct_border_gold", ["#e6dfcf", "#e6dfcf", "#e6dfcf", "#c9a23e"], "border")]
    for i, (name, cols, mode) in enumerate(sets):
        pal = np.array([hexc(c) for c in cols])
        if mode == "checker":
            idx = (cx + cy) % 2
        elif mode == "border":
            idx = np.where((cx == 0) | (cy == 0), 3, 0)
        else:
            idx = rng(453 + i).integers(0, len(cols), (n, n))[cy, cx]
        c = shade(pal[idx], 0.93 + 0.05 * streak)
        c[chips > np.quantile(chips, 0.9)] *= 0.82
        c[chips < np.quantile(chips, 0.08)] = np.minimum(c[chips < np.quantile(chips, 0.08)] * 1.08, 1.0)
        c[seam] *= 0.85
        save("floors/vinyl", name + "@4ft", c)


def terrazzo_more():
    x, y = coords()
    for name, base, chips_c, seed in [("terrazzo_green", "#8fa592", ["#eef0ea", "#3d5244", "#6c8572", "#c7c2b3"], 461),
                                      ("terrazzo_cream", "#ddd3bd", ["#f6f2e8", "#8c7b62", "#b8a68a", "#5a5248"], 462),
                                      ("terrazzo_charcoal", "#55565a", ["#e8e6e1", "#2a2a2d", "#8b8c90", "#b49a6d"], 463)]:
        c = flat_col(base)
        for i, cc in enumerate(chips_c):
            f = smooth(fractal(N, 0.0, seed + i * 10), 1)
            c[f > np.quantile(f, 0.93 - 0.02 * i)] = hexc(cc)
        c = shade(c, 0.95 + 0.06 * fractal(N, 2.0, seed + 99))
        fx, fy = x % 1.0, y % 1.0
        c[(fx < 0.004) | (fx > 0.996) | (fy < 0.004) | (fy > 0.996)] = hexc("#b08d57")
        save("floors/terrazzo", name + "@4ft", c)


def floor_tile_more():
    x, y = coords()
    # 2 in hex, white with a few black (old restrooms): Voronoi of two offset
    # lattices (10 across, 6 rows of pairs; squashed 4% so it tiles).
    cols, rows = 10, 6
    gx, gy = x * cols, y * rows * 2
    best = np.full(x.shape, 9.0)
    second = np.full(x.shape, 9.0)
    ident = np.zeros(x.shape, dtype=np.int64)
    for ox, oy in [(0.0, 0.0), (0.5, 1.0)]:
        for di in (-1, 0, 1):
            for dj in (-2, 0, 2):
                cx_ = np.floor(gx - ox) + ox + di + 0.5
                cy_ = np.floor((gy - oy) / 2.0) * 2.0 + oy + dj + 1.0
                d = np.hypot((gx - cx_), (gy - cy_) * 0.866)
                newbest = d < best
                second = np.where(newbest, best, np.minimum(second, d))
                ident = np.where(newbest, ((np.floor(cx_).astype(np.int64) % cols) * 73856093) ^ ((np.floor(cy_).astype(np.int64) % (rows * 2)) * 19349663), ident)
                best = np.where(newbest, d, best)
    face = np.clip((second - best) * 12.0, 0, 1)
    pick = (ident % 23) == 0
    c = np.where(pick[..., None], np.array(hexc("#2a2a2c")), np.array(hexc("#eceae4")))
    c = mix(np.broadcast_to(np.array(hexc("#a3a097")), (N, N, 3)), c, face)
    save("floors/tile", "hex_2in_white@2ft", c, smooth(face), 2.0)
    # Quarry, brown.
    n = 4
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    f2 = joints((x * n) % 1.0, (y * n) % 1.0, 0.04, 0.04)
    tone = rng(471).random((n, n))[cy, cx]
    c = shade(mix(hexc("#6b4632"), hexc("#7f5641"), tone), 0.9 + 0.12 * fractal(N, 0.8, 472))
    c = mix(np.broadcast_to(np.array(hexc("#5f5a52")), (N, N, 3)), c, f2)
    save("floors/tile", "quarry_brown_6in@2ft", c, smooth(f2), 2.5)
    # Grey epoxy with flake (locker rooms, kitchens).
    c = shade(flat_col("#8d9092"), 0.95 + 0.05 * fractal(N, 2.0, 473))
    fl = fractal(N, 0.0, 474)
    c[fl > np.quantile(fl, 0.93)] = hexc("#d5d5d0")
    c[fl < np.quantile(fl, 0.05)] = hexc("#3b3c3e")
    save("floors/tile", "epoxy_flake_grey@4ft", c)
    # Pool deck: small slip-resistant tile, pale blue-grey.
    n = 8
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    f3 = joints((x * n) % 1.0, (y * n) % 1.0, 0.06, 0.06)
    tone = rng(475).random((n, n))[cy, cx]
    c = shade(mix(hexc("#b9c7cc"), hexc("#c9d4d6"), tone), 0.94 + 0.06 * fractal(N, 0.2, 476))
    c = mix(np.broadcast_to(np.array(hexc("#8f9a9c")), (N, N, 3)), c, f3)
    save("floors/tile", "pool_deck_tile@2ft", c, smooth(f3 * 0.8 + fractal(N, 0.2, 476) * 0.2), 2.5)


def gym_more():
    x, y = coords()
    strips = 21
    s_ = np.floor(y * strips).astype(int)
    for name, a, b, seed in [("gym_maple_amber", "#b07a3c", "#cf9a58", 481), ("gym_maple_pale", "#dcbf93", "#efd8b2", 482)]:
        r = rng(seed)
        tone = r.random(strips)[s_]
        off = r.random(strips)[s_]
        grain = np.flipud(mt.wood_grain(N, seed + 1, rings=40.0))
        c = mix(hexc(a), hexc(b), np.clip(0.35 * tone + 0.65 * grain, 0, 1))
        fy = (y * strips) % 1.0
        c[(fy < 0.04) | (((x + off * 0.7) % 0.5) < 0.004)] *= 0.8
        save("floors/wood", name + "@4ft", c, grain * 0.15, 0.8)
    boards = 8
    s_ = np.floor(y * boards).astype(int)
    tone = rng(483).random(boards)[s_]
    grain = np.flipud(mt.wood_grain(N, 484, rings=22.0))
    c = mix(hexc("#5a3d27"), hexc("#7a5435"), np.clip(0.4 * tone + 0.6 * grain, 0, 1))
    c[((y * boards) % 1.0) < 0.03] *= 0.6
    save("floors/wood", "stage_oak_dark@4ft", c, grain * 0.2, 1.0)


def carpet_more():
    x, y = coords()
    for name, a, b, seed in [("loop_maroon", "#5a2228", "#7b3a40", 491), ("loop_forest", "#2c4433", "#4b6852", 492)]:
        loops = fractal(N, 0.0, seed)
        tweed = fractal(N, 0.6, seed + 1)
        c = mix(hexc(a), hexc(b), np.clip(0.55 * loops + 0.45 * tweed, 0, 1))
        save("floors/carpet", name + "@2ft", c, loops, 1.5)
    # 24 in carpet tiles laid quarter-turn: alternate the pile direction.
    loops = fractal(N, 0.0, 493)
    sx_ = fractal(N, 0.8, 494, sx=6.0, sy=0.3)
    sy_ = fractal(N, 0.8, 495, sx=0.3, sy=6.0)
    q = ((np.floor(x * 2) + np.floor(y * 2)) % 2).astype(bool)
    dirn = np.where(q, sx_, sy_)
    c = mix(hexc("#4a4c50"), hexc("#6b6e72"), np.clip(0.5 * loops + 0.5 * dirn, 0, 1))
    save("floors/carpet", "carpet_tile_grey@4ft", c, loops, 1.2)


def rubber():
    x, y = coords()
    # Raised-disc rubber (stair treads and landings).
    n = 16
    fx, fy = (x * n) % 1.0 - 0.5, (y * n) % 1.0 - 0.5
    disc = np.clip((0.3 - np.sqrt(fx * fx + fy * fy)) * 20, 0, 1)
    c = shade(flat_col("#242526"), 0.92 + 0.12 * disc + 0.04 * fractal(N, 1.0, 501))
    save("floors/rubber", "raised_disc_black@2ft", c, disc, 4.0)
    c = shade(flat_col("#5e6163"), 0.92 + 0.06 * fractal(N, 0.4, 502))
    fl = fractal(N, 0.0, 503)
    c[fl > np.quantile(fl, 0.95)] = hexc("#b9b9b4")
    save("floors/rubber", "rubber_tile_grey@2ft", c)


def ceilings_more():
    x, y = coords()
    fiss = fractal(N, 1.0, 511)
    worm = np.clip((fractal(N, 0.4, 512) - 0.7) * 4, 0, 1)
    grid = (x < 0.008) | (x > 0.992) | (np.abs((y * 2) % 1.0) < 0.016) | (np.abs((y * 2) % 1.0) > 0.984)
    # Water-stained: brown rings in one tile.
    base = shade(flat_col("#e6e4dd"), 0.95 + 0.03 * fiss - 0.12 * worm)
    cxy = (x - 0.6) ** 2 + (y - 0.27) ** 2
    wob = smooth(fractal(N, 2.0, 514), 3) * 0.05
    rr = np.sqrt(cxy) + wob
    blob = np.clip((0.13 - rr) * 12, 0, 1) * 0.25 + np.exp(-((rr - 0.13) ** 2) / 0.00006) * 0.45
    base = mix(base, np.broadcast_to(np.array(hexc("#a8865a")), (N, N, 3)), np.clip(blob * (y < 0.5), 0, 1))
    base[grid] = hexc("#f2f2f0")
    save("ceilings", "act_2x4_stained@4ft", base, smooth(np.where(grid, 1.0, 0.6 - worm * 0.4)), 2.5)
    # Dingy 2x4 (yellowed, smoke era).
    d = shade(flat_col("#ddd6c4"), 0.94 + 0.04 * fiss - 0.1 * worm)
    d[grid] = hexc("#e9e7e0")
    save("ceilings", "act_2x4_dingy@4ft", d, smooth(np.where(grid, 1.0, 0.6 - worm * 0.4)), 2.5)
    # 2x2 tegular: recessed edge reads as a shadow line inside the grid.
    g2 = (np.abs((x * 2) % 1.0 - 0.5) > 0.49) | (np.abs((y * 2) % 1.0 - 0.5) > 0.49)
    rev = (np.abs((x * 2) % 1.0 - 0.5) > 0.465) | (np.abs((y * 2) % 1.0 - 0.5) > 0.465)
    t = shade(flat_col("#ecebe6"), 0.96 + 0.04 * fractal(N, 0.5, 513))
    t[rev] *= 0.82
    t[g2] = hexc("#f6f6f4")
    save("ceilings", "act_2x2_tegular@4ft", t, smooth(np.where(g2, 1.0, np.where(rev, 0.3, 0.7))), 2.5)


def outside_more():
    x, y = coords()
    m = shade(flat_col("#2d2d2e"), 0.9 + 0.12 * fractal(N, 0.6, 521))
    gr = fractal(N, 0.0, 522)
    m[gr > np.quantile(gr, 0.9)] = hexc("#6a6760")
    seam = (y % 0.333) < 0.008
    m[seam] *= 0.7
    save("roofs", "mod_bitumen_black@8ft", m, gr * 0.5, 2.0)
    e = shade(flat_col("#3a3b3c"), 0.94 + 0.06 * fractal(N, 2.0, 523))
    save("roofs", "epdm_rubber@8ft", e)
    agg = fractal(N, 0.15, 524)
    patch = fractal(N, 2.4, 525)
    a = mix(hexc("#262627"), hexc("#3e3d3b"), np.clip(0.6 * agg + 0.4 * patch, 0, 1))
    blob = smooth(fractal(N, 3.0, 526), 4)
    a = mix(a, np.broadcast_to(np.array(hexc("#151516")), (N, N, 3)), np.clip((blob - 0.72) * 6, 0, 1))
    crack = np.abs(fractal(N, 2.5, 527, sx=3, sy=1) - 0.5) < 0.006
    a[crack] *= 0.4
    save("ground/asphalt", "asphalt_patched@4ft", a, agg * 0.6, 2.0)
    a2 = mix(hexc("#1c1c1d"), hexc("#2f2f30"), np.clip(agg, 0, 1))
    save("ground/asphalt", "asphalt_fresh@4ft", a2, agg * 0.4, 1.5)
    broom = fractal(N, 0.9, 528, sx=0.05, sy=6.0)
    fx = x % 1.0
    b = shade(flat_col("#bdb8ae"), 0.9 + 0.1 * broom)
    b[(fx < 0.006) | (fx > 0.994)] *= 0.6
    save("ground/concrete", "broom_finish@5ft", b, broom * 0.5, 1.5)
    gr2 = fractal(N, 0.4, 529)
    dirt = np.clip((fractal(N, 2.5, 530) - 0.65) * 4, 0, 1)
    l = mix(hexc("#3f5e2a"), hexc("#678c3f"), gr2)
    l = mix(l, np.broadcast_to(np.array(hexc("#7a6648")), (N, N, 3)), dirt * 0.8)
    save("ground/lawn", "school_lawn_worn@6ft", l, gr2, 2.0)


def furniture_more():
    x, y = coords()
    for name, a, b, seed in [("laminate_maple", "#cfae7c", "#ddbf91", 541), ("laminate_oak", "#b38b5c", "#c79e6c", 542)]:
        grain = mt.wood_grain(N, seed, rings=14.0)
        c = mix(hexc(a), hexc(b), grain)
        save("furniture/wood", name + "@4ft", c)
    sp = fractal(N, 0.1, 543)
    c = shade(flat_col("#d9cdb2"), 0.96 + 0.05 * sp)
    save("furniture/wood", "formica_tan@2ft", c)
    for name, col0, seed in [("velour_red", "#6e1418", 551), ("velour_blue", "#1f2f5e", 552)]:
        pile = fractal(N, 0.5, seed)
        c = shade(flat_col(col0), 0.82 + 0.3 * pile)
        save("furniture/fabric", name + "@2ft", c, pile, 1.0)
    tw = fractal(N, 0.0, 553)
    c = mix(hexc("#55575a"), hexc("#8a8c8e"), tw)
    save("furniture/fabric", "tweed_grey@1ft", c, tw, 1.0)
    for name, col0, seed in [("laminate_beige", "#d7cdb7", 561), ("laminate_grey", "#a9aba8", 562)]:
        c = shade(flat_col(col0), 0.96 + 0.05 * fractal(N, 0.1, seed))
        save("counters", name + "@2ft", c)


# ---------------------------------------------------------------- third set

def walls_set3():
    """More painted block colours, split-face and stack-bond block, painted brick, plaster."""
    x, y = coords()
    row, col, fx, fy = _block(4, 2, x, y)
    face = joints(fx, fy, 0.02, 0.04)
    pores = fractal(N, 0.3, 601)
    for name, colr, seed in [("cmu_rose", "#dcbcb4", 602), ("cmu_teal", "#9fc4c2", 603), ("cmu_slate_blue", "#9fb0c6", 604),
                             ("cmu_sage", "#b9c6a6", 605), ("cmu_ivory", "#efe7d2", 606), ("cmu_tan", "#cbb898", 607)]:
        peel = fractal(N, 0.9, seed)
        c = shade(flat_col(colr), 0.9 + 0.05 * face + 0.04 * pores + 0.03 * peel)
        save("walls", name + "@32in", c, smooth(face * 0.8 + pores * 0.15), 3.0)
    # Split-face block: rough broken faces.
    rough = fractal(N, 1.2, 611)
    c = shade(flat_col("#b9ad97"), 0.82 + 0.25 * rough)
    c = mix(np.broadcast_to(np.array(hexc("#a59c8c")), (N, N, 3)), c, face)
    save("walls", "cmu_split_face_tan@32in", c, smooth(face * 0.6 + rough * 0.5), 4.0)
    # Stack bond (joints line up), grey.
    sfx, sfy = (x * 2) % 1.0, (y * 4) % 1.0
    sface = joints(sfx, sfy, 0.02, 0.04)
    c = shade(flat_col("#cfd0cc"), 0.9 + 0.05 * sface + 0.05 * pores)
    save("walls", "cmu_stack_bond_grey@32in", c, smooth(sface * 0.8 + pores * 0.15), 3.0)
    # Painted interior brick.
    brow, bcol, bfx, bfy = _block(12, 4, x, y)
    bface = joints(bfx, bfy, 0.03, 0.09)
    grit = fractal(N, 0.4, 612)
    for name, colr in [("painted_brick_white", "#e8e5dc"), ("painted_brick_cream", "#e4d8b8")]:
        c = shade(flat_col(colr), 0.9 + 0.06 * bface + 0.05 * grit)
        save("walls", name + "@32in", c, smooth(bface * 0.8 + grit * 0.2), 3.0)
    # Old plaster.
    pl = fractal(N, 1.6, 613)
    c = shade(flat_col("#e9e4d6"), 0.93 + 0.07 * pl)
    save("walls", "plaster_old@4ft", c, pl * 0.3, 1.0)
    # Glazed block in blue and green (hall accents).
    for name, colr, seed in [("glazed_block_blue", "#5d7fa8", 614), ("glazed_block_green", "#5f8f6e", 615)]:
        tone = rng(seed).random((4, 4))[row, col]
        c = shade(flat_col(colr), 0.92 + 0.08 * tone)
        c = mix(np.broadcast_to(np.array(hexc("#c9c5ba")), (N, N, 3)), c, face)
        save("walls", name + "@32in", c, smooth(face), 2.5)


def tile_set3():
    x, y = coords()
    grout = "#c8c4b8"
    for name, colr, n, seed in [("glazed_4in_yellow", "#e2cf84", 6, 621), ("glazed_4in_blue", "#7f9fc4", 6, 622), ("square_6in_grey", "#b9bab6", 4, 623)]:
        cx = np.floor(x * n).astype(int)
        cy = np.floor(y * n).astype(int)
        tone = rng(seed).random((n, n))[cy, cx]
        f = joints((x * n) % 1.0, (y * n) % 1.0, 0.05, 0.05)
        c = shade(flat_col(colr), 0.92 + 0.08 * tone)
        c = mix(np.broadcast_to(np.array(hexc(grout)), (N, N, 3)), c, f)
        save("walls/tile", name + "@2ft", c, smooth(f), 2.5)
    # Green subway, running bond.
    row, col, fx, fy = _block(8, 4, x, y)
    f = joints(fx, fy, 0.025, 0.05)
    tone = rng(624).random((8, 8))[row, col]
    c = mix(np.broadcast_to(np.array(hexc("#cfcbc0")), (N, N, 3)), shade(flat_col("#7ea58d"), 0.92 + 0.08 * tone), f)
    save("walls/tile", "subway_3x6_green@2ft", c, smooth(f), 2.5)
    # Pool mosaics.
    for name, a, b, seed in [("mosaic_1in_aqua", "#5fb8c8", "#8fd2dc", 625), ("mosaic_1in_navy", "#24456e", "#335d8f", 626)]:
        n = 24
        cx = np.floor(x * n).astype(int)
        cy = np.floor(y * n).astype(int)
        tone = rng(seed).random((n, n))[cy, cx]
        f = joints((x * n) % 1.0, (y * n) % 1.0, 0.08, 0.08)
        c = mix(np.broadcast_to(np.array(hexc("#d9dcd8")), (N, N, 3)), mix(hexc(a), hexc(b), tone), f)
        save("walls/tile", name + "@2ft", c, smooth(f), 2.0)


def brick_set3():
    x, y = coords()
    grit = fractal(N, 0.4, 631)
    for name, a, b, mortar, rows, cols, seed in [("brick_roman_buff", "#c8b089", "#d9c39d", "#cfc8b6", 18, 2, 632),
                                                 ("brick_grey_modular", "#7c7a76", "#95938e", "#bdb9b0", 12, 4, 633),
                                                 ("brick_dark_red", "#6e2a20", "#7f3426", "#9f988c", 12, 4, 634),
                                                 ("brick_painted_white", "#e6e3da", "#ece9e1", "#dcd8ce", 12, 4, 635)]:
        row, col, fx, fy = _block(rows, cols, x, y)
        face = joints(fx, fy, 0.02 if cols == 2 else 0.03, 0.12 if rows == 18 else 0.09)
        tone = rng(seed).random((rows, cols * 2))[row, col]
        c = shade(mix(hexc(a), hexc(b), tone), 0.88 + 0.18 * grit)
        c = mix(np.broadcast_to(np.array(hexc(mortar)), (N, N, 3)), c, face)
        save("exterior/brick", name + "@32in", c, smooth(face * 0.9 + grit * 0.1), 4.0)


def floors_set3():
    x, y = coords()
    # VCT.
    n = 4
    cx = np.floor(x * n).astype(int)
    cy = np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    seam = (fx < 0.006) | (fx > 0.994) | (fy < 0.006) | (fy > 0.994)
    chips = fractal(N, 0.05, 641)
    streak = fractal(N, 1.2, 642, sx=3.0, sy=0.5)
    for name, cols, checker, seed in [("vct_mint", ["#cfe0d2", "#c6d9c9", "#d7e6d9"], False, 643),
                                      ("vct_maroon_checker", ["#e6dfcf", "#7d3434"], True, 644),
                                      ("vct_blue_random", ["#d8d9d6", "#9db2c8", "#d3d5d2", "#6f87a3"], False, 645),
                                      ("vct_terracotta", ["#c98f6c", "#bd8463", "#d29b79"], False, 646)]:
        idx = (cx + cy) % 2 if checker else rng(seed).integers(0, len(cols), (n, n))[cy, cx]
        c = np.array([hexc(cc) for cc in cols])[idx]
        c = shade(c, 0.93 + 0.05 * streak)
        c[chips > 0.83] *= 0.8
        c[seam] *= 0.85
        save("floors/vinyl", name + "@4ft", c)
    # Sheet vinyl with a marbled look.
    marb = fractal(N, 1.4, 647, sx=2.0, sy=0.6)
    c = mix(hexc("#d9d3c6"), hexc("#bdb5a5"), np.clip(marb, 0, 1))
    save("floors/vinyl", "sheet_vinyl_marble@6ft", c)
    # Terrazzo.
    for name, base, chips_c, seed in [("terrazzo_blue", "#8ea1b4", ["#eef0f0", "#2e3b4c", "#c9d2db"], 651),
                                      ("terrazzo_gold", "#cdb88c", ["#f3ead7", "#6f5a3a", "#a88d5b"], 652),
                                      ("terrazzo_black_white", "#2f2f30", ["#efede7", "#8d8a84", "#c8c4bb"], 653)]:
        c = flat_col(base)
        for i, cc in enumerate(chips_c):
            f = smooth(fractal(N, 0.0, seed + i * 10), 1)
            c[f > np.quantile(f, 0.93 - 0.02 * i)] = hexc(cc)
        c = shade(c, 0.95 + 0.06 * fractal(N, 2.0, seed + 99))
        strip = (x % 1.0 < 0.004) | (x % 1.0 > 0.996) | (y % 1.0 < 0.004) | (y % 1.0 > 0.996)
        c[strip] = hexc("#b08d57")
        save("floors/terrazzo", name + "@4ft", c)
    # Tiles (names steer them: hex/ceramic restrooms, quarry kitchen, epoxy locker rooms, pool deck).
    hx = x * 10.0
    hy = y * 6.0 / 0.866
    c = flat_col("#d9d8d3")
    rowi = np.floor(hy).astype(int)
    u = (hx + (rowi % 2) * 0.5) % 1.0
    v = hy % 1.0
    d = np.sqrt((u - 0.5) ** 2 + ((v - 0.5) * 0.866) ** 2)
    f = np.clip((0.43 - d) / 0.05, 0, 1)
    tone = rng(661).random((7, 11))[rowi % 6, np.floor(hx + (rowi % 2) * 0.5).astype(int) % 10]
    c = mix(np.broadcast_to(np.array(hexc("#9c9a94")), (N, N, 3)), shade(flat_col("#c9c8c2"), 0.93 + 0.08 * tone[..., None][..., 0]), f)
    save("floors/tile", "ceramic_penny_round_grey@2ft", c, smooth(f), 2.0)
    for name, colr, n, seed in [("ceramic_2in_beige", "#d3c4a6", 12, 662), ("ceramic_2in_blue", "#8aa3bf", 12, 663)]:
        cx2 = np.floor(x * n).astype(int)
        cy2 = np.floor(y * n).astype(int)
        tone = rng(seed).random((n, n))[cy2, cx2]
        f = joints((x * n) % 1.0, (y * n) % 1.0, 0.06, 0.06)
        c = mix(np.broadcast_to(np.array(hexc("#a9a59b")), (N, N, 3)), shade(flat_col(colr), 0.92 + 0.08 * tone), f)
        save("floors/tile", name + "@2ft", c, smooth(f), 2.0)
    n = 4
    cx3 = np.floor(x * n).astype(int)
    cy3 = np.floor(y * n).astype(int)
    tone = rng(664).random((n, n))[cy3, cx3]
    f = joints((x * n) % 1.0, (y * n) % 1.0, 0.04, 0.04)
    c = mix(np.broadcast_to(np.array(hexc("#5e5a55")), (N, N, 3)), shade(flat_col("#b2997a"), 0.88 + 0.14 * tone + 0.05 * fractal(N, 0.5, 665)), f)
    save("floors/tile", "quarry_tan_6in@2ft", c, smooth(f), 2.5)
    fl = fractal(N, 0.0, 666)
    c = shade(flat_col("#b9a88e"), 0.97 + 0.03 * fractal(N, 1.0, 667))
    c[fl > np.quantile(fl, 0.9)] = hexc("#5d5248")
    c[fl < np.quantile(fl, 0.08)] = hexc("#efe8dc")
    save("floors/tile", "epoxy_flake_tan@4ft", c)
    n = 8
    f = joints((x * n) % 1.0, (y * n) % 1.0, 0.05, 0.05)
    c = mix(np.broadcast_to(np.array(hexc("#c9cfd2")), (N, N, 3)), shade(flat_col("#9ec2d0"), 0.92 + 0.08 * fractal(N, 0.4, 668)), f)
    save("floors/tile", "pool_deck_tile_blue@2ft", c, smooth(f), 2.5)
    # Wood.
    for name, a, b, seed in [("gym_maple_worn", "#c9a571", "#ddb985", 671), ("stage_pine", "#b98d58", "#cfa26b", 672)]:
        grain = mt.wood_grain(N, seed, rings=22.0)
        boards = np.floor(x * 16).astype(int)
        tone = rng(seed + 1).random(16)[boards]
        c = shade(mix(hexc(a), hexc(b), grain), 0.9 + 0.12 * tone[..., None][..., 0])
        seamx = (x * 16) % 1.0 < 0.03
        c[seamx] *= 0.82
        if "worn" in name:
            wear = np.clip(fractal(N, 1.6, seed + 2) - 0.2, 0, 1)
            c = mix(c, np.minimum(c * 1.12, 1.0), wear)
        save("floors/wood", name + "@4ft", c, grain * 0.15, 0.8)
    # Carpet.
    for name, a, b, seed in [("loop_burgundy", "#4f1f25", "#6e2f36", 681), ("berber_beige", "#b9ab90", "#d0c4ab", 682), ("carpet_tile_blue", "#2f4565", "#4b6386", 683)]:
        loops = fractal(N, 0.0, seed)
        tweed = fractal(N, 0.6, seed + 1)
        c = mix(hexc(a), hexc(b), np.clip(0.55 * loops + 0.45 * tweed, 0, 1))
        if "tile" in name:
            seam = ((x * 2) % 1.0 < 0.005) | ((y * 2) % 1.0 < 0.005)
            c[seam] *= 0.85
        save("floors/carpet", name + ("@4ft" if "tile" in name else "@2ft"), c, loops, 1.5)
    # Rubber.
    disc = np.zeros((N, N))
    n = 8
    u, v = (x * n) % 1.0, (y * n) % 1.0
    disc = np.clip((0.3 - np.sqrt((u - 0.5) ** 2 + (v - 0.5) ** 2)) / 0.04, 0, 1)
    c = shade(flat_col("#5a5c5e"), 0.9 + 0.1 * disc)
    save("floors/rubber", "raised_disc_grey@2ft", c, disc, 4.0)
    sp = fractal(N, 0.0, 691)
    c = shade(flat_col("#2d3e5a"), 0.95 + 0.05 * fractal(N, 1.0, 692))
    c[sp > np.quantile(sp, 0.9)] = hexc("#d6d8d8")
    save("floors/rubber", "rubber_speckle_blue@4ft", c)


def misc_set3():
    x, y = coords()
    # Ceilings.
    fiss = fractal(N, 1.0, 701)
    grid = (x < 0.008) | (x > 0.992) | (np.abs((y * 2) % 1.0) < 0.016) | (np.abs((y * 2) % 1.0) > 0.984)
    for name, colr, seed in [("act_2x4_sandstone", "#e2dbcc", 702), ("act_2x4_yellowed", "#e4dbbf", 703)]:
        b = shade(flat_col(colr), 0.93 + 0.05 * fiss + 0.03 * fractal(N, 0.6, seed))
        b[grid] = hexc("#f1f0ec")
        save("ceilings", name + "@4ft", b, smooth(np.where(grid, 1.0, 0.6)), 2.5)
    grid2 = (x < 0.008) | (x > 0.992) | (np.abs((x * 2) % 1.0) < 0.016) | (np.abs((x * 2) % 1.0) > 0.984) | (np.abs((y * 2) % 1.0) < 0.016) | (np.abs((y * 2) % 1.0) > 0.984)
    fine = fractal(N, 0.8, 704)
    b = shade(flat_col("#ebeae5"), 0.93 + 0.06 * fine)
    b[grid2] = hexc("#f4f4f2")
    save("ceilings", "act_2x2_fine_fissured@4ft", b, smooth(np.where(grid2, 1.0, 0.65 - fine * 0.1)), 2.5)
    # Roofs.
    stones = fractal(N, 0.0, 711)
    c = shade(mix(hexc("#4f4d4a"), hexc("#8a857d"), np.clip(stones, 0, 1)), 0.9 + 0.1 * fractal(N, 1.2, 712))
    save("roofs", "gravel_ballast_dark@4ft", c, stones, 3.0)
    m = shade(flat_col("#b4b8ba"), 0.96 + 0.04 * fractal(N, 1.5, 713))
    seam = (x * 2) % 1.0 < 0.008
    m[seam] *= 0.9
    save("roofs", "tpo_membrane_grey@8ft", m)
    # Counters.
    for name, colr, seed in [("laminate_blue", "#8ea5bd", 721), ("laminate_almond", "#e0d5bd", 722)]:
        c = shade(flat_col(colr), 0.96 + 0.05 * fractal(N, 0.1, seed))
        save("counters", name + "@2ft", c)
    # Furniture laminates and fabrics.
    for name, a, b, seed in [("laminate_walnut", "#6b4a32", "#7f5a3e", 731), ("laminate_cherry", "#8e4f34", "#a15f40", 732)]:
        grain = mt.wood_grain(N, seed, rings=14.0)
        save("furniture/wood", name + "@4ft", mix(hexc(a), hexc(b), grain))
    c = shade(flat_col("#ece9e1"), 0.97 + 0.04 * fractal(N, 0.1, 733))
    save("furniture/wood", "formica_white@2ft", c)
    for name, colr, seed in [("velour_green", "#1f4a33", 741), ("velour_maroon", "#4e1622", 742)]:
        pile = fractal(N, 0.5, seed)
        save("furniture/fabric", name + "@2ft", shade(flat_col(colr), 0.82 + 0.3 * pile), pile, 1.0)
    tw = fractal(N, 0.0, 743)
    save("furniture/fabric", "tweed_blue@1ft", mix(hexc("#33445e"), hexc("#5d7090"), tw), tw, 1.0)
    # Ground.
    agg = fractal(N, 0.0, 751)
    c = shade(flat_col("#a8a49b"), 0.9 + 0.1 * fractal(N, 1.0, 752))
    c[agg > np.quantile(agg, 0.82)] = hexc("#6f6a62")
    c[agg < np.quantile(agg, 0.1)] = hexc("#d8d2c4")
    save("ground/concrete", "exposed_aggregate@4ft", c, agg * 0.6, 2.0)
    cr = np.abs(fractal(N, 1.0, 753)) < 0.02
    a = shade(flat_col("#3a3b3c"), 0.9 + 0.12 * fractal(N, 0.2, 754))
    a[cr] *= 0.55
    save("ground/asphalt", "asphalt_cracked@4ft", a, np.where(cr, 0.0, 1.0), 2.0)


if __name__ == "__main__":
    for fn in [cmu, wall_tile, brick, roofs, ground, vct, terrazzo, quarry_and_ceramic, gym_maple, carpet, ceilings, counters,
               cmu_more, wall_tile_more, brick_more, vct_more, terrazzo_more, floor_tile_more, gym_more, carpet_more, rubber,
               ceilings_more, outside_more, furniture_more, walls_set3, tile_set3, brick_set3, floors_set3, misc_set3]:
        fn()
