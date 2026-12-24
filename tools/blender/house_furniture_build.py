"""Builds the furniture of the generated suburban houses: a 1990s set in one glb.

Usage:  python3 tools/blender/house_furniture_build.py <repo_root> [--only=name,...]
Writes  assets/furniture/house/house_furniture.glb   one node per piece
        scripts/levels/gen/house_pieces.gd           each piece's bounds

Shapes and finishing: furniture_kit.py; bits and a few whole pieces come from
cabin_furniture_build.py. Same axes and rules as there (metres, back toward -z).

These have no colliders of their own: the generator's plain Furniture still lays down its
boxes (so layouts, cover, bullets and the AI's paths don't change) and HouseFurniture hangs
one of these on them in place of what they looked like. So a piece keeps to the size its
plain version has. Where the generator asks for a range of widths, there are two or three
sizes here and the nearest is stretched a little.

Materials that change from house to house have role names, not textures: wood1 / wood2 (the
house's woods), cab (kitchen cabinets), fab / fab2 (upholstery), sheet (bedding), appl
(appliances), col (a plain colour), car, brick, shade.
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import furniture_kit as fk  # noqa: E402
import cabin_furniture_build as cb  # noqa: E402
from furniture_kit import BLACK, BRASS, CHROME, IRON, STEEL, TAU, Piece  # noqa: E402

fk.PIECES.clear()                      # the cabin's own set isn't built here
piece, PIECES = fk.piece, fk.PIECES

ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
ROOT = os.path.abspath(ARGS[0] if ARGS else ".")
ONLY = next((set(a.split("=", 1)[1].split(",")) for a in sys.argv[1:] if a.startswith("--only=")), None)
OUT = os.path.join(ROOT, "assets", "furniture", "house")
W1, W2 = "wood1", "wood2"
WHITE, PORC, BEIGE, DARK = "#eceae2", "#f1efe8", "#d8cfb6", "#1c1d1f"


def also(name, **kw):
    """Register the same builder under another name with other arguments."""
    def reg(fn, *a, **k):
        def build(p):
            fn(p, *a, **k)
        build.__name__ = name
        PIECES.append((name, build, kw))
    return reg


def bracket_feet(p, w, d, mat, col=None, h=0.07):
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.09, h, 0.06), (sx * (w / 2 - 0.05), h / 2, sz * (d / 2 - 0.035)), mat, col, 0.006, cut=0)


def casework(p, w, h, d, mat, col=None, feet=0.07, top=0.022, over=0.012):
    """A plain chest: carcass, moulded top, a base on bracket feet. Its front is at z = d/2 - 0.012."""
    p.box((w - 0.02, h - feet - top, d - 0.024), (0, feet + (h - feet - top) / 2, -0.012), mat, col, 0.004, skip="-z")
    p.box((w + over, top, d + over / 2), (0, h - top / 2, 0), mat, col, 0.007, grain=0, skip="-z")
    p.box((w, 0.05, d - 0.010), (0, feet + 0.008, -0.005), mat, col, 0.008, grain=0, skip="-z")
    bracket_feet(p, w, d - 0.02, mat, col, feet)
    return d / 2 - 0.024


def fronts(p, cols, rows, w, y0, y1, z, mat, col=None, gap=0.010, handle="knob", hcol=BRASS, x=0.0, ratio=None):
    """A bank of drawer fronts filling w x (y0..y1) on the plane z."""
    ratio = ratio or [1.0] * rows
    tot = float(sum(ratio))
    y = y1
    for r in range(rows):
        h = (y1 - y0) * ratio[r] / tot
        for c in range(cols):
            cw = w / cols
            cb.drawer(p, x - w / 2 + cw * (c + 0.5), y - h / 2, z, cw - gap, h - gap, mat, col, 0.018, handle, hcol)
        y -= h


# ================================================================ seating

def _cushy(p, w, seats, style, d=0.90, h=0.87):
    """Sofas. 'a': rolled arms and a pleated skirt; 'b': square arms on tapered legs."""
    aw = 0.21 if style == "a" else 0.17
    m = "fab"
    iw = w - 2 * aw
    if style == "a":
        p.box((w - 0.05, 0.13, d - 0.05), (0, 0.105, 0.0), m, 0.86, 0.006, grain=0)
        n = max(4, int(round(w / 0.33)))
        for k in range(n + 1):                                   # the skirt's pleats
            p.box((0.020, 0.135, 0.014), (-w / 2 + 0.04 + (w - 0.08) * k / n, 0.105, d / 2 - 0.022), m, 0.72, 0.004, cut=0)
        p.box((w - 0.03, 0.15, d - 0.04), (0, 0.245, 0), m, None, 0.018, grain=0)
        for s in (-1, 1):
            x = s * (w / 2 - aw / 2)
            p.puff((aw - 0.04, 0.38, d - 0.04), (x, 0.36, 0), m, None, 0.03, 0.004, div=2)
            p.puff((aw + 0.03, 0.17, d - 0.01), (x + s * 0.008, 0.585, 0), m, None, 0.083, 0.0, seg=3, div=2)
            p.lathe([(0.074, 0.0), (0.070, 0.006), (0.052, 0.010), (0.0, 0.011)], (x + s * 0.008, 0.585, d / 2 - 0.005), m, 0.9, 16, rot=(90, 0, 0))
    else:
        for sx in (-1, 1):
            for sz in (-1, 1):
                p.lathe([(0.013, 0), (0.024, 0.11)], (sx * (w / 2 - 0.09), 0, sz * (d / 2 - 0.09)), W1, None, 8)
        p.box((w - 0.02, 0.20, d - 0.03), (0, 0.205, 0), m, None, 0.020, grain=0, seg=2)
        for s in (-1, 1):
            p.puff((aw, 0.52, d - 0.02), (s * (w / 2 - aw / 2), 0.375, 0), m, None, 0.035, 0.004, div=2)
    p.puff((iw + 0.06, h - 0.22, 0.21), (0, (h + 0.20) / 2, -d / 2 + 0.115), m, None, 0.075, 0.0, rot=(-5, 0, 0), div=2)
    cw = (iw - 0.01) / seats
    for i in range(seats):
        x = -iw / 2 + 0.005 + cw * (i + 0.5)
        p.puff((cw - 0.012, 0.15, d - 0.27), (x, 0.405, 0.105), m, None, 0.045, 0.018, sag=0.010)
        if style == "a":
            p.puff((cw - 0.016, 0.42, 0.19), (x, 0.665, -d / 2 + 0.30), m, None, 0.075, 0.030, rot=(-12, 0, 0))
        else:
            p.puff((cw - 0.014, 0.36, 0.15), (x, 0.640, -d / 2 + 0.275), m, None, 0.045, 0.014, rot=(-10, 0, 0))
    for s in (-1, 1):
        if seats > 2 or s > 0:
            p.puff((0.38, 0.38, 0.13), (s * (iw / 2 - 0.20), 0.655, -d / 2 + 0.43), "fab2", None, 0.06, 0.028, rot=(-20, s * -5, s * 9))


also("sofa3_a")(_cushy, 2.1, 3, "a")
also("sofa3_b")(_cushy, 2.1, 3, "b")
also("sofa2_a")(_cushy, 1.55, 2, "a", 0.87)
also("sofa2_b")(_cushy, 1.55, 2, "b", 0.87)


@piece()
def recliner(p):
    m = "fab"
    p.box((0.84, 0.10, 0.80), (0, 0.06, -0.02), "satin", "#241d18", 0.008)
    for s in (-1, 1):
        p.puff((0.20, 0.50, 0.84), (s * 0.35, 0.36, 0.0), m, None, 0.075, 0.012, seg=2, div=2)
        p.puff((0.22, 0.13, 0.62), (s * 0.35, 0.615, 0.05), m, None, 0.06, 0.012, seg=2, div=2)
    p.puff((0.52, 0.22, 0.66), (0, 0.385, 0.09), m, None, 0.075, 0.03, sag=0.02)
    p.puff((0.54, 0.22, 0.13), (0, 0.235, 0.405), m, None, 0.05, 0.012)
    p.puff((0.72, 0.34, 0.26), (0, 0.585, -0.27), m, None, 0.10, 0.02, rot=(-12, 0, 0))
    p.puff((0.70, 0.34, 0.25), (0, 0.845, -0.335), m, None, 0.10, 0.03, rot=(-14, 0, 0))
    p.puff((0.56, 0.17, 0.15), (0, 0.965, -0.27), m, None, 0.07, 0.02, rot=(-16, 0, 0))
    p.tube([(0.455, 0.30, 0.05), (0.475, 0.34, 0.12), (0.475, 0.40, 0.22)], [0.012, 0.012, 0.017], W1, None, 7, smooth=2)


@piece()
def beanbag(p):
    p.lathe([(0, 0), (0.27, 0.005), (0.385, 0.09), (0.40, 0.20), (0.35, 0.33), (0.24, 0.45), (0.13, 0.52), (0.05, 0.535), (0, 0.53)], (0, 0, 0), "col", None, 21, sharp=180)
    for k in range(7):
        a = TAU * k / 7
        pts = [(0.387, 0.09), (0.402, 0.20), (0.352, 0.33), (0.242, 0.452), (0.132, 0.522), (0.03, 0.538)]
        p.tube([(r * math.cos(a), y, r * math.sin(a)) for r, y in pts], 0.005, "col", 0.72, 4)


def _coffee(p, style, w=1.10, d=0.60, h=0.445):
    if style == "a":
        p.box((w, 0.028, d), (0, h - 0.014, 0), W1, None, 0.009, grain=0)
        p.box((w - 0.10, 0.075, d - 0.10), (0, h - 0.065, 0), W1, 0.9, 0.004, grain=0)
        for sx in (-1, 1):
            for sz in (-1, 1):
                cb.turned_leg(p, sx * (w / 2 - 0.075), sz * (d / 2 - 0.075), h - 0.03, W1, 0.92, 0.027)
        p.box((w - 0.16, 0.018, d - 0.16), (0, 0.12, 0), W1, None, 0.004, grain=0)
        p.box((0.25, 0.05, 0.19), (-0.22, 0.155, 0.02), "satin", "#5a241f", 0.003, cut=0)
        p.box((0.22, 0.04, 0.17), (0.20, 0.149, -0.02), "satin", "#2f4536", 0.003, rot=(0, 9, 0), cut=0)
        p.pic("gbook", 0.24, 0.18, (-0.22, 0.1808, 0.02), (-90, 0, 0))
    else:
        for s in (-1, 1):                                        # a chest-style table: panelled sides, a drawer each end
            p.box((0.05, h - 0.03, d - 0.05), (s * (w / 2 - 0.06), (h - 0.03) / 2, 0), W1, None, 0.006, grain=1)
        p.box((w - 0.14, 0.17, d - 0.08), (0, h - 0.115, 0), W1, 0.94, 0.004, grain=0)
        for s in (-1, 1):
            with p.at((0, 0, 0), (0, 0 if s > 0 else 180, 0)):
                for q in (-1, 1):
                    cb.drawer(p, q * (w - 0.16) / 4, h - 0.115, d / 2 - 0.041, (w - 0.20) / 2, 0.135, W1, None, 0.014, "pull", BRASS)
        p.box((w - 0.10, 0.022, d - 0.06), (0, 0.06, 0), W1, None, 0.005, grain=0)
        p.box((w + 0.01, 0.026, d), (0, h - 0.013, 0), W1, None, 0.008, grain=0)
    for k, (n, x, z, r) in enumerate([("mag1", 0.27, 0.05, 14), ("mag0", 0.31, 0.02, -9)]):
        p.box((0.205, 0.004, 0.275), (x, h + 0.002 + k * 0.0042, z), "satin", "#e3ded0", 0, rot=(0, r, 0), cut=0, skip="-y")
        p.pic(n, 0.20, 0.27, (x, h + 0.0046 + k * 0.0042, z), (-90, r, 0))
    with p.at((-0.05, h, 0.14), (0, 62, 0)):                       # the remote
        p.box((0.046, 0.018, 0.165), (0, 0.009, 0), "satin", DARK, 0.004, cut=0)
        for k in range(8):
            p.box((0.009, 0.003, 0.008), (-0.011 + 0.022 * (k % 2), 0.0192, -0.05 + 0.028 * (k // 2)), "satin", "#9a9da1", 0, cut=0, skip="-y")
    p.lathe([(0, 0.0), (0.05, 0), (0.11, 0.035), (0.125, 0.065), (0.118, 0.066), (0.05, 0.014), (0, 0.012)], (-0.32, h, -0.04), "satin", "#c9b48d", 16)
    for k in range(5):
        a = k * 1.3
        p.ball(0.030, (-0.32 + 0.045 * math.cos(a), h + 0.045 + 0.012 * (k % 2), -0.04 + 0.045 * math.sin(a)), "satin", ["#8f5a3a", "#b98a5a", "#7a6a3a"][k % 3], 8, 5)


also("coffee_a")(_coffee, "a")
also("coffee_b")(_coffee, "b")


@piece()
def end_a(p):
    z = casework(p, 0.50, 0.60, 0.50, W1)
    cb.drawer(p, 0, 0.475, z, 0.44, 0.14, W1, None, 0.018, "knob")
    cb.shaker(p, 0, 0.255, z, 0.44, 0.27, W1, None, handle=(0.17, 0.07, BRASS))


@piece()
def end_b(p):
    p.box((0.50, 0.026, 0.50), (0, 0.587, 0), W1, None, 0.008, grain=0)
    p.box((0.42, 0.10, 0.42), (0, 0.525, 0), W1, 0.93, 0.004)
    cb.drawer(p, 0, 0.525, 0.21, 0.36, 0.080, W1, None, 0.014, "knob")
    for sx in (-1, 1):
        for sz in (-1, 1):
            cb.turned_leg(p, sx * 0.195, sz * 0.195, 0.575, W1, 0.94, 0.023)
    p.box((0.40, 0.018, 0.40), (0, 0.17, 0), W1, None, 0.004, grain=0)
    p.box((0.20, 0.05, 0.26), (0.02, 0.204, 0), "satin", "#7a6a48", 0.003, rot=(0, 7, 0), cut=0)


@piece(contact=False)
def lamp_a(p):
    """A ginger-jar lamp. 0.6 m tall."""
    p.cyl(0.062, 0.018, (0, 0.009, 0), W1, 0.8, 14, 0.004)
    p.lathe([(0.045, 0.018), (0.070, 0.05), (0.090, 0.115), (0.088, 0.17), (0.055, 0.225), (0.032, 0.24), (0.036, 0.252), (0.0, 0.255)], (0, 0, 0), "col", None, 18)
    p.cyl(0.007, 0.12, (0, 0.31, 0), "metal", BRASS, 7, 0)


@piece(contact=False, floor=False)
def lamp_a__lamp(p):
    cb.lamp_shade(p, 0.180, 0.105, 0.22, 0.30, n=16)


@piece(contact=False)
def lamp_b(p):
    """A brass candlestick lamp."""
    p.lathe([(0, 0), (0.075, 0), (0.078, 0.010), (0.045, 0.024), (0.018, 0.035), (0.013, 0.07), (0.024, 0.09), (0.013, 0.115), (0.013, 0.20), (0.026, 0.225), (0.012, 0.25), (0.012, 0.36), (0, 0.36)],
            (0, 0, 0), "metal", BRASS, 14)


@piece(contact=False, floor=False)
def lamp_b__lamp(p):
    cb.lamp_shade(p, 0.165, 0.085, 0.20, 0.31, n=16)


@piece()
def floor_lamp(p):
    p.lathe([(0, 0), (0.15, 0), (0.155, 0.012), (0.10, 0.028), (0.022, 0.045), (0.013, 0.07), (0.013, 0.62), (0.024, 0.65), (0.013, 0.68), (0.013, 1.44), (0, 1.44)], (0, 0, 0), "metal", BRASS, 18)
    p.cyl(0.10, 0.012, (0, 0.72, 0), W1, None, 18, 0.004)


@piece(contact=False, floor=False)
def floor_lamp__lamp(p):
    cb.lamp_shade(p, 0.21, 0.115, 0.25, 1.40, n=16)


def _pot(p, r, h, mat, col):
    p.lathe([(0, 0), (r * 0.72, 0), (r * 0.95, h * 0.86), (r * 1.06, h * 0.87), (r * 1.06, h), (r * 0.95, h), (r * 0.92, h * 0.90), (0, h * 0.90)], (0, 0, 0), mat, col, 16)


@piece()
def plant_a(p):
    """A weeping fig."""
    _pot(p, 0.17, 0.30, "paint", "#a5583a")
    p.cyl(0.15, 0.008, (0, 0.272, 0), "paint", "#2c2119", 12, 0)
    for k in range(3):                                            # a braided trunk
        p.tube([(0.018 * math.cos(k * 2.1 + t * 5.0), 0.26 + 0.62 * t, 0.018 * math.sin(k * 2.1 + t * 5.0)) for t in [i / 8 for i in range(9)]], 0.012, "paint", "#7a6248", 5)
    for k in range(64):
        a, u = k * 2.39996, p.r.random()
        y = 0.80 + 0.78 * u
        r = 0.24 * math.sqrt(max(0.05, 1 - ((u - 0.42) / 0.62) ** 2)) * p.r.uniform(0.55, 1.0)
        cb.leaf(p, r * 0.55 * math.cos(a), y, -r * 0.55 * math.sin(a), math.degrees(a), p.r.uniform(-60, 5), p.r.uniform(0.10, 0.14))
    for k in range(6):
        a = k * 1.05
        p.tube([(0, 0.86, 0), (0.16 * math.cos(a), 1.12 + 0.05 * (k % 3), 0.16 * math.sin(a))], [0.007, 0.003], "paint", "#6a5a3c", 4)


@piece()
def plant_b(p):
    """A peace lily in a glazed pot."""
    _pot(p, 0.17, 0.28, "satin", "#3f5f6a")
    p.cyl(0.15, 0.008, (0, 0.255, 0), "paint", "#2c2119", 12, 0)
    for k in range(26):
        a = k * 2.39996
        out = 0.17 * (1 - k / 30.0)                              # how far its stalk leans out
        up = 0.16 + 0.30 * (k / 26.0) + p.r.uniform(0, 0.05)
        ex, ez = out * math.cos(a), -out * math.sin(a)
        p.tube([(ex * 0.1, 0.26, ez * 0.1), (ex, 0.26 + up, ez)], 0.004, "paint", "#5b7a3f", 4)
        cb.leaf(p, ex, 0.26 + up, ez, math.degrees(a), 58 - 45 * (1 - k / 26.0), p.r.uniform(0.17, 0.23))
    for k in range(3):
        a = k * 2.2 + 0.4
        x, z = 0.10 * math.cos(a), -0.10 * math.sin(a)
        p.tube([(0, 0.26, 0), (x, 0.84 + 0.05 * k, z)], 0.004, "paint", "#7a9a5a", 4)
        cb.leaf(p, x, 0.83 + 0.05 * k, z, math.degrees(a), 62, 0.15, "#eef0e2")


# ================================================================ storage and electronics

def _bookshelf(p, w, h=1.80, d=0.32):
    for s in (-1, 1):
        p.box((0.024, h, d), (s * (w / 2 - 0.012), h / 2, 0), W1, None, 0.004, grain=1, skip="-z")
    p.box((w - 0.04, h - 0.06, 0.008), (0, h / 2, -d / 2 + 0.006), W1, 0.72, 0, grain=1, skip="-z")
    p.box((w, 0.028, d), (0, h - 0.014, 0), W1, None, 0.005, skip="-z")
    p.box((w - 0.04, 0.08, d - 0.02), (0, 0.04, 0), W1, 0.95, 0.004, skip="-z")
    x0, x1 = -w / 2 + 0.032, w / 2 - 0.032
    ys = [0.08, 0.43, 0.77, 1.11, 1.44]
    decor = p.r.sample(range(5), 3)
    for i, y in enumerate(ys):
        p.box((w - 0.046, 0.020, d - 0.02), (0, y + 0.010, 0), W1, None, 0.003, skip="-z")
        t = y + 0.020
        hm = [0.31, 0.29, 0.29, 0.28, 0.29][i] - 0.015
        if i not in decor:
            cb.book_row(p, x0, x1 - 0.05 * p.r.random(), t, 0.02, hm, 0.18)
            continue
        cut = x0 + (x1 - x0) * p.r.uniform(0.48, 0.60)
        cb.book_row(p, x0, cut, t, 0.02, hm, 0.18)
        cx = (cut + x1) / 2 + 0.01
        k = decor.index(i)
        if k == 0:
            with p.at((cx, t, -0.01), (-9, -8, 0)):
                cb.framed(p, "pic7", 0.15, 0.12, (0, 0.085, 0), W2, mat=0.004, rail=0.016)
        elif k == 1:                                              # games in boxes
            for q, (cc, r) in enumerate([("#2f5f8a", 2), ("#b03a2e", -3), ("#d9a72a", 1), ("#3f6a4a", -2)]):
                p.box((min(0.30, x1 - cut - 0.04), 0.042, 0.21), (cx, t + 0.021 + q * 0.0425, 0.02), "satin", cc, 0.002, rot=(0, r, 0), cut=0)
        else:
            p.lathe([(0, 0), (0.04, 0), (0.062, 0.05), (0.058, 0.11), (0.030, 0.15), (0.036, 0.175), (0.030, 0.175), (0, 0.15)], (cx, t, 0.02), "satin", "#3f5f6a", 14)


also("bookshelf_s", wall=True)(_bookshelf, 0.85)
also("bookshelf_l", wall=True)(_bookshelf, 1.12)


@piece(contact=False)
def crt(p):
    """A 25-inch set: 0.64 m wide, 0.55 m tall, 0.545 m deep, standing on y = 0."""
    s = 0.64
    p.box((s, s * 0.85, 0.16), (0, s * 0.425, s * 0.425 - 0.08), "satin", "#242528", 0.018, seg=2)
    p.frustum((-s * 0.30, s * 0.30, -s * 0.425, 0.12, 0.03), (-s * 0.27, s * 0.27, -s * 0.36, 0.12, s * 0.66), "satin", "#1d1e20")
    p.box((s * 0.92, s * 0.78, 0.13), (0, s * 0.43, 0.06), "satin", "#212225", 0.02)
    z = s * 0.425
    p.puff((s * 0.83, s * 0.63, 0.024), (0, s * 0.49, z - 0.004), "satin", "#46504d", 0.011, 0.010)
    p.box((s * 0.88, 0.055, 0.010), (0, 0.048, z + 0.002), "satin", "#17181a", 0.003, cut=0)
    for k in range(5):
        p.box((0.020, 0.009, 0.005), (0.07 + k * 0.032, 0.048, z + 0.009), "satin", "#8d9094", 0.001, cut=0)
    p.box((0.006, 0.006, 0.004), (0.25, 0.048, z + 0.009), "satin", "#a32a22", 0, cut=0)


@piece(contact=False, floor=False)
def rabbit_ears(p):
    """Stands on a set: y 0 = its top."""
    for q in (-1, 1):
        p.tube([(q * 0.02, 0.01, -0.02), (q * 0.20, 0.25, -0.05)], 0.0022, "metal", CHROME, 4)
    p.ball(0.030, (0, 0.0, -0.02), "satin", BLACK, 10, 5, sy=0.55)


def _vcr(p, x, y, z, w=0.42):
    p.box((w, 0.085, 0.28), (x, y + 0.0425, z), "satin", "#1f2022", 0.004)
    p.box((0.19, 0.030, 0.003), (x - 0.06, y + 0.055, z + 0.141), "satin", "#0b0c0d", 0, cut=0, skip="-z")
    p.pic("gauge2", 0.095, 0.036, (x + 0.12, y + 0.050, z + 0.1418))


@piece(wall=True)
def tvstand(p):
    """A stand with glass-less doors either side of the VCR. The set goes on top (0.55)."""
    w, h, d = 1.20, 0.55, 0.45
    z = casework(p, w, h, 0.10, W1) and 0.0                      # the back's skirting only
    for x in (-w / 2 + 0.013, -0.24, 0.24, w / 2 - 0.013):
        p.box((0.024, h - 0.10, d - 0.02), (x, 0.075 + (h - 0.10) / 2, 0), W1, None, 0.003, grain=1, skip="-z")
    p.box((w + 0.012, 0.024, d + 0.006), (0, h - 0.012, 0), W1, None, 0.007, grain=0, skip="-z")
    p.box((w, 0.075, d - 0.01), (0, 0.0375, 0), W1, 0.94, 0.006, grain=0, skip="-z")
    p.box((w - 0.03, 0.018, d - 0.03), (0, 0.084, 0), W1, None, 0.002, skip="-z")
    p.box((0.46, 0.016, d - 0.04), (0, 0.315, 0), W1, None, 0.002, skip="-z")
    p.box((w - 0.03, h - 0.11, 0.008), (0, 0.30, -d / 2 + 0.03), W1, 0.6, 0, skip="-z")
    for s in (-1, 1):
        cb.shaker(p, s * 0.42, 0.305, d / 2 - 0.012, 0.345, 0.425, W1, None, handle=(-s * 0.135, 0.02, BRASS))
    _vcr(p, 0, 0.324, 0.03)
    p.pic("vhs", 0.44, 0.165, (0, 0.178, 0.10))
    p.box((0.44, 0.165, 0.10), (0, 0.176, 0.049), "satin", "#1a1a1a", 0, cut=0, skip="-z")


@piece(wall=True)
def entertainment(p):
    """A wall unit: the set in the middle, stereo, tapes and shelves up both sides."""
    w, h, d = 1.60, 1.80, 0.50
    p.box((w, 0.07, d - 0.01), (0, 0.035, 0), W1, 0.94, 0.006, grain=0, skip="-z")
    p.box((w - 0.02, 0.43, d - 0.02), (0, 0.285, 0), W1, None, 0.004, grain=0, skip="-z")
    for s in (-1, 1):
        cb.shaker(p, s * 0.215, 0.285, d / 2 - 0.010, 0.41, 0.39, W1, None, handle=(-s * 0.165, 0.0, BRASS))
        cb.shaker(p, s * 0.615, 0.285, d / 2 - 0.010, 0.33, 0.39, W1, None, handle=(-s * 0.125, 0.0, BRASS))
        for x in (s * (w / 2 - 0.013), s * (w / 2 - 0.35 + 0.013)):
            p.box((0.024, h - 0.55, d - 0.02), (x, 0.50 + (h - 0.55) / 2, 0), W1, None, 0.003, grain=1, skip="-z")
        for y in (0.84, 1.16, 1.45):
            p.box((0.31, 0.018, d - 0.05), (s * (w / 2 - 0.175), y, 0), W1, None, 0.002, grain=0, skip="-z")
    p.box((w, 0.024, d), (0, 0.508, 0), W1, None, 0.006, grain=0, skip="-z")
    p.box((w + 0.03, 0.05, d + 0.02), (0, h - 0.025, 0.003), W1, None, 0.014, grain=0, skip="-z")
    p.box((w - 0.02, h - 0.52, 0.010), (0, 0.50 + (h - 0.52) / 2, -d / 2 + 0.010), W1, 0.55, 0, grain=1, skip="-z")
    p.box((w - 0.70, 0.024, d - 0.03), (0, 1.30, 0), W1, None, 0.003, grain=0, skip="-z")
    x = w / 2 - 0.175
    for k, y in enumerate((0.85, 0.97)):                          # hi-fi: amplifier and tape deck
        p.box((0.29, 0.105, 0.28), (-x, y - 0.33 + 0.0525, 0.05), "satin", "#1f2022", 0.004, cut=0)
        p.pic("gauge2", 0.24, 0.090, (-x, y - 0.33 + 0.0525, 0.1905))
    p.box((0.20, 0.27, 0.20), (-x, 0.985, 0.06), "satin", "#1a1a1b", 0.006, cut=0)
    p.box((0.18, 0.25, 0.004), (-x, 0.985, 0.162), "weave", "#2a2723", 0, cut=0, skip="-z")
    p.box((0.20, 0.27, 0.20), (x, 0.985, 0.06), "satin", "#1a1a1b", 0.006, cut=0)
    p.box((0.18, 0.25, 0.004), (x, 0.985, 0.162), "weave", "#2a2723", 0, cut=0, skip="-z")
    p.box((0.28, 0.20, 0.16), (x, 0.622, 0.06), "satin", "#1a1a1a", 0, cut=0, skip="-z")
    p.pic("vhs", 0.28, 0.20, (x, 0.622, 0.1405))
    cb.book_row(p, -x - 0.14, -x + 0.14, 1.169, 0.03, 0.25, 0.17)
    with p.at((x, 1.169, 0.03), (-8, -10, 0)):
        cb.framed(p, "pic7", 0.17, 0.135, (0, 0.10, 0), W2, mat=0.004, rail=0.016)
    p.lathe([(0, 0), (0.045, 0), (0.07, 0.06), (0.05, 0.13), (0.028, 0.16), (0.036, 0.18), (0, 0.17)], (-x, 1.459, 0.04), "satin", "#7a3a30", 14)
    cb.book_row(p, x - 0.14, x + 0.10, 1.459, 0.03, 0.26, 0.17)
    cb.book_row(p, -0.40, 0.12, 1.312, 0.03, 0.30, 0.18)
    p.lathe([(0, 0), (0.05, 0), (0.12, 0.04), (0.13, 0.07), (0.12, 0.07), (0.04, 0.012), (0, 0.012)], (0.28, 1.312, 0.05), "satin", "#c9b48d", 16)


@piece(wall=True)
def piano(p):
    """An upright. 1.5 x 0.6 x 1.25."""
    w = 1.50
    p.box((w - 0.08, 1.16, 0.30), (0, 0.60, -0.14), W2, None, 0.006, grain=0, skip="-z")
    p.box((w, 0.035, 0.36), (0, 1.2325, -0.12), W2, None, 0.010, grain=0, skip="-z")
    for s in (-1, 1):
        p.box((0.05, 1.21, 0.35), (s * (w / 2 - 0.025), 0.605, -0.125), W2, None, 0.008, grain=1, skip="-z")
        p.box((0.05, 0.16, 0.27), (s * (w / 2 - 0.025), 0.70, 0.165), W2, None, 0.018, seg=2)
        cb.turned_leg(p, s * (w / 2 - 0.05), 0.255, 0.63, W2, None, 0.034)
    p.box((w - 0.10, 0.055, 0.29), (0, 0.655, 0.155), W2, None, 0.006, grain=0)
    p.pic("keysd", w - 0.12, 0.145, (0, 0.722, 0.215), (-90, 0, 0))
    p.box((w - 0.12, 0.032, 0.146), (0, 0.704, 0.215), "satin", "#e9e4d6", 0, cut=0)
    p.box((w - 0.10, 0.045, 0.022), (0, 0.690, 0.302), W2, None, 0.005, grain=0)
    p.box((w - 0.12, 0.10, 0.018), (0, 0.775, 0.120), W2, 0.9, 0.004, grain=0, rot=(-14, 0, 0))
    cb.shaker(p, 0, 1.01, 0.010, w - 0.14, 0.36, W2, None, 0.05)
    cb.shaker(p, 0, 0.36, 0.010, w - 0.14, 0.46, W2, None, 0.06)
    p.box((0.62, 0.018, 0.05), (0, 0.900, 0.045), W2, None, 0.004)
    with p.at((0, 0.91, 0.045), (-13, 0, 0)):
        p.pic("sheetm", 0.20, 0.155, (-0.105, 0.082, 0.002))
        p.pic("sheetm", 0.20, 0.155, (0.105, 0.082, 0.002))
    for x in (-0.09, 0.0, 0.09):
        p.box((0.030, 0.010, 0.09), (x, 0.055, 0.05), "metal", BRASS, 0.004, cut=0)
    with p.at((0.46, 1.25, -0.12), (-8, -12, 0)):
        cb.framed(p, "pic7", 0.17, 0.135, (0, 0.095, 0), W1, mat=0.004, rail=0.016)
    p.lathe([(0, 0), (0.045, 0), (0.016, 0.02), (0.011, 0.10), (0.022, 0.13), (0.022, 0.15), (0, 0.15)], (-0.52, 1.25, -0.12), "metal", BRASS, 12)
    cb.candle(p, -0.52, 1.40, -0.12, 0.12, 0.011)


@piece(wall=True, ao=0.4)
def fireplace(p):
    """A brick fireplace to the ceiling: brass-edged firebox, white mantel.
    1.8 x 0.55 (HouseFurniture gives it colliders with the opening left out)."""
    w, d, H = 1.80, 0.55, 2.436
    f = d / 2
    ow, oy0, oy1 = 0.86, 0.10, 0.80
    dep = f + d / 2
    zc = (f - d / 2) / 2
    for s in (-1, 1):
        p.box(((w - ow) / 2, oy1, dep), (s * (w + ow) / 4, oy1 / 2, zc), "brick", None, 0, cut=0.4, grain=0, skip="-z")
    p.box((w, H - oy1, dep), (0, (H + oy1) / 2, zc), "brick", None, 0, cut=0.5, grain=0, skip="-z")
    for k in range(13):                                          # soldier course over the opening
        p.box((0.070, 0.20, 0.03), (-0.462 + k * 0.077, oy1 + 0.10, f + 0.008), "brick", 0.92, 0.006, grain=1, cut=0, skip="-z", vary=0.12)
    p.box((ow, oy0, 0.03), (0, oy0 / 2, f - 0.015), "brick", 0.96, 0, grain=0, cut=0.2, skip="-z")
    p.box((ow, oy0, dep - 0.02), (0, oy0 / 2, zc), "paint", "#2a221e", 0)
    p.box((ow, oy1 - oy0, 0.02), (0, (oy0 + oy1) / 2, -d / 2 + 0.04), "paint", "#1d1714", 0, cut=0.2, skip="-z")
    for s in (-1, 1):
        p.box((0.012, oy1 - oy0, dep - 0.04), (s * (ow / 2 - 0.004), (oy0 + oy1) / 2, zc), "paint", "#2c211b", 0, cut=0.2)
        p.box((0.030, oy1 - oy0, 0.014), (s * (ow / 2 - 0.013), (oy0 + oy1) / 2, f + 0.004), "metal", BRASS, 0.003, cut=0)
    p.box((ow, 0.012, dep - 0.04), (0, oy1 - 0.004, zc), "paint", "#120d0b", 0)
    p.box((ow, 0.035, 0.014), (0, oy1 - 0.016, f + 0.004), "metal", BRASS, 0.003, cut=0)
    # Mantel: a shelf on a dentil moulding and two pilasters' caps, painted.
    p.box((w + 0.20, 0.045, 0.30), (0, 1.3225, f + 0.04), "satin", WHITE, 0.010, grain=0)
    p.box((w + 0.10, 0.05, 0.20), (0, 1.275, f + 0.02), "satin", WHITE, 0.016, grain=0)
    p.box((w + 0.02, 0.10, 0.07), (0, 1.20, f + 0.02), "satin", WHITE, 0.006, grain=0)
    for k in range(18):
        p.box((0.045, 0.028, 0.02), (-0.85 + k * 0.1, 1.236, f + 0.062), "satin", WHITE, 0.003, cut=0, skip="-z")
    y = oy0
    for x in (-0.20, 0.20):                                      # grate, cold logs
        p.tube([(x, y + 0.22, 0.12), (x, y + 0.07, 0.11), (x, y + 0.07, -0.14)], 0.011, "metal", IRON, 6)
    for k in range(4):
        p.tube([(-0.24, y + 0.07, -0.14 + k * 0.06), (0.24, y + 0.07, -0.14 + k * 0.06)], 0.007, "metal", IRON, 5)
    cb.split_log(p, 0.0, y + 0.125, -0.09, 0.048, 0.46, (0, 6, 91), 8)
    cb.split_log(p, 0.02, y + 0.122, 0.02, 0.045, 0.42, (0, -5, 89), 8)
    cb.split_log(p, -0.02, y + 0.205, -0.03, 0.042, 0.40, (0, 12, 93), 8)
    m = 1.345
    p.cyl(0.10, 0.030, (0, m + 0.115, f + 0.06), W2, None, 22, 0.006, rot=(90, 0, 0))
    p.pic("clockd", 0.170, 0.170, (0, m + 0.115, f + 0.0755))
    p.box((0.13, 0.025, 0.06), (0, m + 0.0125, f + 0.06), W2, None, 0.005)
    for x in (-0.62, 0.62):
        p.lathe([(0, 0), (0.045, 0), (0.016, 0.02), (0.011, 0.12), (0.022, 0.16), (0.024, 0.18), (0, 0.18)], (x, m, f + 0.05), "metal", BRASS, 12)
        cb.candle(p, x, m + 0.18, f + 0.05, 0.16, 0.012)
    with p.at((-0.34, m, f + 0.02), (-8, 6, 0)):
        cb.framed(p, "pic7", 0.18, 0.144, (0, 0.10, 0), W2, mat=0.006, rail=0.018)
    p.lathe([(0, 0), (0.05, 0), (0.08, 0.07), (0.07, 0.15), (0.035, 0.20), (0.045, 0.23), (0.038, 0.23), (0, 0.20)], (0.33, m, f + 0.05), "satin", "#5f7f8a", 16)


@piece(contact=False)
def hearth(p):
    """The slate laid in front of the fireplace."""
    p.box((1.50, 0.022, 0.36), (0, 0.011, 0.275 + 0.18), "granite", "#5b6068", 0.006, grain=0)


@piece(contact=False, floor=False)
def ceiling_fan(p):
    """Five blades and a light kit. Origin at the ceiling."""
    p.lathe([(0, 0), (0.075, 0), (0.070, -0.035), (0.020, -0.050), (0.020, -0.115), (0.075, -0.125), (0.115, -0.150), (0.118, -0.215), (0.080, -0.240), (0.045, -0.246), (0, -0.246)][::-1], (0, 0, 0), "metal", BRASS, 20)
    for k in range(5):
        with p.at((0, -0.205, 0), (0, k * 72 + 11, 0)):
            p.box((0.13, 0.010, 0.035), (0.165, 0.0, 0), "metal", BRASS, 0.003, cut=0)
            p.prism([(0, -0.055), (0.40, -0.070), (0.445, -0.045), (0.445, 0.045), (0.40, 0.070), (0, 0.055)], 0.010, (0.215, 0.002, 0), W1, None, 0.003, rot=(82, 0, 0))
    for k in range(3):
        a = TAU * k / 3
        with p.at((0.085 * math.cos(a), -0.262, 0.085 * math.sin(a)), (0, -math.degrees(a), 0)):
            with p.at((0, 0, 0), (0, 0, 38)):
                p.lathe([(0.055, -0.095), (0.048, -0.06), (0.024, -0.02), (0.018, 0.0), (0, 0.004)], (0, 0, 0), "satin", "#f1ead8", 12, sharp=120)
                p.lathe([(0.0, -0.03), (0.022, -0.028), (0.046, -0.062), (0.053, -0.095)], (0, 0, 0), "satin", "#fff6df", 12, sharp=120)


def _picture(p, k, w=0.60):
    """w wide, 0.8 w tall, framed, its middle 1.55 above the floor, back on z = 0."""
    h = w * 0.8
    gold = k in (1, 2, 5)
    cb.framed(p, "pic%d" % k, w - 0.05, h - 0.04, (0, 1.55, 0), "satin" if gold else W1, "#b0904e" if gold else None, 0.032, 0.022 if k != 2 else 0.004)


for _k in range(8):
    also("picture_%d" % _k, contact=False, floor=False, wall=True)(_picture, _k)


def _poster(p, k, w=0.55):
    h = w * 1.45
    p.pic("post%d" % k, w, h, (0, 1.60, 0.004))
    for sx in (-1, 1):
        for sy in (-1, 1):
            p.ball(0.006, (sx * (w / 2 - 0.02), 1.60 + sy * (h / 2 - 0.02), 0.006), "satin", ["#b3261e", "#2f5f8a", "#c9a227", "#3f8a4f"][(sx + 1 + (sy + 1) // 2) % 4], 6, 3)


for _k in range(6):
    also("poster_%d" % _k, contact=False, floor=False)(_poster, _k)


@piece(contact=False)
def rug(p):
    """One metre square: stretched to size."""
    p.box((1, 0.012, 1), (0, 0.006, 0), "rug", None, 0, cut=0.5, skip="-y", vary=0, uv=lambda c, n: (c.x + 0.5, 0.5 - c.z))


# ================================================================ dining

def _table(p, w, d, h=0.765):
    """Turned legs, an apron, a cloth runner and something in the middle."""
    p.box((w, 0.030, d), (0, h - 0.015, 0), W1, None, 0.011, grain=0)
    p.box((w - 0.14, 0.085, d - 0.14), (0, h - 0.072, 0), W1, 0.93, 0.004, grain=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            x, z = sx * (w / 2 - 0.085), sz * (d / 2 - 0.085)
            p.box((0.066, 0.115, 0.066), (x, h - 0.088, z), W1, None, 0.004, grain=1)
            p.lathe([(0.018, 0), (0.026, 0.03), (0.018, 0.06), (0.024, 0.20), (0.036, 0.42), (0.024, 0.52), (0.034, 0.55), (0.030, 0.60), (0.033, h - 0.14)], (x, 0, z), W1, None, 10)
    p.box((w * 0.72, 0.003, d * 0.34), (0, h + 0.0015, 0), "fab2", None, 0, cut=0.4, skip="-y", grain=0)
    p.lathe([(0, 0), (0.055, 0), (0.060, 0.010), (0.085, 0.06), (0.070, 0.13), (0.040, 0.17), (0.048, 0.19), (0.040, 0.19), (0, 0.16)], (0, h + 0.003, 0), "satin", "#e6e0cf", 16)
    for k in range(16):
        a = k * 2.4
        r, y = 0.05 + 0.05 * p.r.random(), 0.30 + 0.12 * p.r.random()
        x, z = r * math.cos(a), r * math.sin(a)
        p.tube([(0, h + 0.17, 0), (x, h + y, z)], 0.0025, "paint", "#56713f", 3)
        if k % 2:
            p.ball(0.026, (x, h + y, z), "paint", ["#c4524a", "#e3b04a", "#e9dfd0", "#a86a9a"][(k // 2) % 4], 7, 4, sy=0.7)
        else:
            cb.leaf(p, x * 0.6, h + y * 0.8, z * 0.6, math.degrees(-a), 40, 0.10)


also("table_s")(_table, 1.38, 0.82)
also("table_l")(_table, 1.85, 0.95)


@piece()
def chair_a(p):
    """A bow-back Windsor. Seat at 0.47, back to 0.97, 0.44 square."""
    p.puff((0.43, 0.040, 0.42), (0, 0.450, 0.01), W1, None, 0.018, 0.0, seg=2, div=2, sag=0.008)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.tube([(sx * 0.205, 0.0, 0.01 + sz * 0.195), (sx * 0.150, 0.20, 0.01 + sz * 0.150), (sx * 0.130, 0.435, 0.01 + sz * 0.130)], [0.010, 0.018, 0.013], W1, 0.94, 7, smooth=2)
        p.tube([(sx * 0.165, 0.17, -0.150), (sx * 0.165, 0.17, 0.165)], 0.008, W1, 0.94, 5)
    p.tube([(-0.165, 0.17, 0.01), (0.165, 0.17, 0.01)], 0.008, W1, 0.94, 5)
    bow = [(0.185 * math.cos(math.pi * k / 10), 0.47 + 0.50 * math.sin(math.pi * k / 10) ** 0.62, -0.165 - 0.055 * math.sin(math.pi * k / 10) ** 0.62) for k in range(11)]
    p.tube(bow, 0.0115, W1, None, 7)
    for k in range(5):
        x = -0.110 + 0.055 * k
        top = 0.47 + 0.50 * max(0.0, 1 - (x / 0.185) ** 2) ** 0.31
        p.tube([(x * 0.85, 0.465, -0.160), (x, top, -0.165 - 0.055 * (top - 0.47) / 0.5)], 0.0065, W1, None, 5)


@piece()
def chair_b(p):
    """A slat-back with an upholstered seat."""
    for sx in (-1, 1):
        p.box((0.034, 0.44, 0.034), (sx * 0.195, 0.22, 0.195), W1, None, 0.004, grain=1, taper=(1.0, 1.0))
        p.beam((sx * 0.190, 0.0, -0.200), (sx * 0.190, 0.46, -0.185), 0.036, 0.034, W1, None, 0.004)
        p.beam((sx * 0.190, 0.45, -0.185), (sx * 0.190, 0.97, -0.225), 0.036, 0.030, W1, None, 0.004)
        p.box((0.020, 0.055, 0.36), (sx * 0.195, 0.405, 0.005), W1, 0.95, 0.003)
    for z in (0.195, -0.185):
        p.box((0.36, 0.055, 0.020), (0, 0.405, z), W1, 0.95, 0.003, cut=0)
    p.puff((0.42, 0.055, 0.41), (0, 0.455, 0.010), "fab2", None, 0.024, 0.010, div=2)
    p.prism([(-0.205, 0), (0.205, 0), (0.205, 0.060), (0.10, 0.085), (-0.10, 0.085), (-0.205, 0.060)], 0.022, (0, 0.895, -0.222), W1, None, 0.004, rot=(-4, 0, 0))
    p.box((0.36, 0.035, 0.018), (0, 0.585, -0.196), W1, None, 0.003, cut=0)
    for k in range(4):
        x = -0.114 + 0.076 * k
        p.beam((x, 0.59, -0.196), (x, 0.905, -0.220), 0.012, 0.040, W1, None, 0.002, roll=90)


@piece(wall=True)
def hutch(p):
    """A china cabinet: plates standing behind the bars of its doors. 1.35 x 0.45 x 1.93."""
    w, d = 1.35, 0.45
    z = casework(p, w, 0.85, d, W1)
    for k in range(3):
        x = (k - 1) * (w - 0.06) / 3
        cb.drawer(p, x, 0.735, z, (w - 0.06) / 3 - 0.012, 0.125, W1, None, 0.018, "pull", BRASS)
        cb.shaker(p, x, 0.390, z, (w - 0.06) / 3 - 0.012, 0.52, W1, None, handle=(0.155 * (1 if k == 0 else -1), 0.16, BRASS))
    dt, zc = d * 0.6, -d * 0.2
    b, t = 0.85, 1.93
    for s in (-1, 1):
        p.box((0.024, t - b - 0.03, dt), (s * (w / 2 - 0.015), (b + t) / 2, zc), W1, None, 0.004, grain=1, skip="-z")
    p.box((w - 0.03, t - b, 0.008), (0, (b + t) / 2, zc - dt / 2 + 0.006), W1, 0.62, 0, grain=1, skip="-z")
    p.box((w + 0.03, 0.05, dt + 0.03), (0, t - 0.025, zc + 0.008), W1, None, 0.014, grain=0, skip="-z")
    fz = zc + dt / 2
    for y in (0.90, 1.24, 1.56):
        p.box((w - 0.05, 0.016, dt - 0.03), (0, y, zc), W1, None, 0.002, grain=0, skip="-z")
    for k in range(3):                                           # door frames with bars
        x = (k - 1) * (w - 0.03) / 3
        dw, dh = (w - 0.03) / 3 - 0.008, t - b - 0.10
        cy = b + 0.035 + dh / 2
        for s in (-1, 1):
            p.box((0.036, dh, 0.016), (x + s * (dw - 0.036) / 2, cy, fz), W1, None, 0.003, grain=1, cut=0)
            p.box((dw - 0.07, 0.036, 0.016), (x, cy + s * (dh - 0.036) / 2, fz), W1, None, 0.003, grain=0, cut=0)
        p.box((0.010, dh - 0.07, 0.008), (x, cy, fz), W1, None, 0, grain=1, cut=0)
        for q in (-1, 1):
            p.box((dw - 0.07, 0.010, 0.008), (x, cy + q * dh / 6, fz), W1, None, 0, grain=0, cut=0)
        cb.knob(p, x + (dw / 2 - 0.018) * (1 if k == 0 else -1), cy, fz + 0.008, BRASS, 0.009)
    bz = zc - 0.055
    for i, y in enumerate((0.908, 1.248, 1.568)):
        for k in range(5):
            x = -0.50 + k * 0.25
            if (i + k) % 3 != 2:
                p.lathe([(0, 0), (0.055, 0), (0.095, 0.012), (0.092, 0.015), (0.055, 0.004), (0, 0.004)], (x, y + 0.095, bz - 0.03), "satin", ["#e8e6dc", "#5f7f9a", "#e8e6dc"][k % 3], 14, rot=(80, 0, 0))
            else:
                p.lathe([(0, 0), (0.030, 0), (0.048, 0.035), (0.046, 0.06), (0.042, 0.06), (0, 0.02)], (x, y, bz + 0.07), "satin", "#e8e6dc", 10)
                p.lathe([(0, 0), (0.030, 0), (0.048, 0.035), (0.046, 0.06), (0.042, 0.06), (0, 0.02)], (x + 0.07, y, bz + 0.03), "satin", "#5f7f9a", 10)


def _sideboard(p, w, d=0.45):
    z = casework(p, w, 0.85, d, W1)
    n = max(2, int(round(w / 0.45)))
    cw = (w - 0.05) / n
    for k in range(n):
        x = (k - (n - 1) / 2) * cw
        cb.drawer(p, x, 0.735, z, cw - 0.012, 0.125, W1, None, 0.018, "pull", BRASS)
        cb.shaker(p, x, 0.390, z, cw - 0.012, 0.52, W1, None, handle=((cw / 2 - 0.045) * (1 if k % 2 == 0 else -1), 0.16, BRASS))
    p.lathe([(0, 0), (0.045, 0), (0.075, 0.07), (0.066, 0.16), (0.032, 0.22), (0.042, 0.25), (0.034, 0.25), (0, 0.21)], (w * 0.30, 0.85, 0), "satin", "#4d6f8f", 16)
    p.box((w * 0.45, 0.003, 0.24), (-w * 0.08, 0.8515, 0.03), "fab2", None, 0, cut=0.3, skip="-y")
    with p.at((-w * 0.24, 0.853, -0.03), (-9, 10, 0)):
        cb.framed(p, "pic7", 0.18, 0.144, (0, 0.10, 0), W2, mat=0.006, rail=0.018)
    p.lathe([(0, 0.0), (0.05, 0), (0.12, 0.04), (0.135, 0.07), (0.128, 0.07), (0.05, 0.014), (0, 0.012)], (w * 0.02, 0.853, 0.04), "satin", "#c9b48d", 16)


also("sideboard_s", wall=True)(_sideboard, 0.95, 0.42)
also("sideboard_l", wall=True)(_sideboard, 1.40)


# ================================================================ kitchen

def _base(p, w, kind, d=0.58):
    """One base cabinet, no top (that's laid over the whole run). Its back is at z = -d/2, 0.86 tall."""
    f = d / 2 - 0.022
    b = -d / 2
    if kind != "sink":
        p.box((w, 0.76, f - b), (0, 0.48, (f + b) / 2), "cab", 0.94, 0.002, skip="-z", grain=1)
    else:                                                        # hollow, for the bowl
        for s in (-1, 1):
            p.box((0.018, 0.76, f - b), (s * (w / 2 - 0.009), 0.48, (f + b) / 2), "cab", 0.94, 0, skip="-z", grain=1)
        p.box((w, 0.50, f - b), (0, 0.35, (f + b) / 2), "cab", 0.94, 0, skip="-z", grain=1)
        p.box((w, 0.24, 0.018), (0, 0.74, f - 0.009), "cab", 0.94, 0, skip="-z", grain=0)
    p.box((w, 0.10, f - b - 0.07), (0, 0.05, (f + b) / 2 - 0.035), "paint", "#26251f", 0, skip="-z -y", cut=0)
    if kind == "door":
        cb.drawer(p, 0, 0.775, f, w - 0.024, 0.140, "cab", None, 0.020, "knob", BRASS)
        cb.shaker(p, 0, 0.405, f, w - 0.024, 0.560, "cab", None, 0.06, handle=(w / 2 - 0.045, 0.21, BRASS), cut=0.13)
    elif kind == "drawers":
        fronts(p, 1, 4, w - 0.012, 0.115, 0.855, f, "cab", None, 0.012, "knob", BRASS, ratio=[0.8, 1, 1.1, 1.3])
    else:
        p.box((w - 0.024, 0.140, 0.020), (0, 0.775, f + 0.010), "cab", None, 0.005, grain=0, skip="-z")
        for s in (-1, 1):
            cb.shaker(p, s * (w - 0.012) / 4, 0.405, f, (w - 0.024) / 2 - 0.004, 0.560, "cab", None, 0.06, handle=(-s * (w / 4 - 0.050), 0.21, BRASS), cut=0.13)


also("base_door", wall=True)(_base, 0.50, "door")
also("base_drawers", wall=True)(_base, 0.50, "drawers")
also("base_sink", wall=True)(_base, 0.90, "sink")


@piece(contact=False, floor=False, wall=True)
def sink_bowl(p):
    """A double steel sink dropped in the top, and its tap. y 0 = the counter's top; the hole is 0.78 x 0.44."""
    w, d = 0.80, 0.46
    for s in (-1, 1):
        p.box((w, 0.006, 0.030), (0, 0.003, s * (d / 2 - 0.015)), "metal", "#b4b8bc", 0.002, cut=0)
        p.box((0.030, 0.006, d), (s * (w / 2 - 0.015), 0.003, 0), "metal", "#b4b8bc", 0.002, cut=0)
    p.box((0.030, 0.006, d - 0.05), (0, 0.003, 0), "metal", "#b4b8bc", 0.002, cut=0)
    for s in (-1, 1):
        cx, bw, bd, dp = s * 0.1925, 0.355, 0.40, 0.17
        p.frustum((cx - bw / 2 + 0.03, cx + bw / 2 - 0.03, -bd / 2 + 0.03, bd / 2 - 0.03, -dp), (cx - bw / 2 + 0.03, cx + bw / 2 - 0.03, -bd / 2 + 0.03, bd / 2 - 0.03, -dp + 0.002), "metal", "#8b8f94")
        for q in (-1, 1):                                        # the bowl's sides, facing in
            p.box((bw, dp, 0.004), (cx, -dp / 2, q * (bd / 2 - 0.006)), "metal", "#a4a8ad", 0, cut=0, rot=(q * -7, 0, 0))
            p.box((0.004, dp, bd), (cx + q * (bw / 2 - 0.006), -dp / 2, 0), "metal", "#a4a8ad", 0, cut=0, rot=(0, 0, q * 7))
        p.cyl(0.030, 0.004, (cx, -dp + 0.006, 0), "metal", "#6b6f74", 12, 0)
    z = -d / 2 + 0.012
    p.box((0.22, 0.022, 0.045), (0, 0.016, z), "metal", CHROME, 0.008, cut=0)
    p.tube([(0, 0.02, z), (0, 0.15, z), (0, 0.20, z + 0.05), (0, 0.185, z + 0.15), (0, 0.15, z + 0.17)], 0.0095, "metal", CHROME, 8, smooth=3)
    for s in (-1, 1):
        p.cyl(0.019, 0.038, (s * 0.085, 0.045, z), "metal", CHROME, 9, 0.005)
    p.cyl(0.013, 0.05, (0.17, 0.04, z), "satin", "#2b2c2e", 8, 0.004)


@piece(contact=False, floor=False, wall=True)
def upper(p):
    """A wall cabinet, 0.5 wide: y 1.475 to 2.225, back on z = 0."""
    w, h, d = 0.50, 0.75, 0.33
    p.box((w, h, d - 0.02), (0, 1.85, (d - 0.02) / 2), "cab", 0.94, 0.002, grain=1, skip="-z")
    cb.shaker(p, 0, 1.85, d - 0.02, w - 0.012, h - 0.012, "cab", None, 0.06, handle=(w / 2 - 0.040, -0.30, BRASS), cut=0.13)


@piece(contact=False)
def toaster(p):
    p.box((0.28, 0.17, 0.16), (0, 0.100, 0), "metal", "#b4b8bc", 0.030, seg=3)
    p.box((0.29, 0.030, 0.165), (0, 0.020, 0), "satin", DARK, 0.008, cut=0)
    for z in (-0.030, 0.030):
        p.box((0.20, 0.004, 0.024), (0, 0.1845, z), "paint", "#101010", 0, cut=0)
    p.box((0.020, 0.018, 0.045), (0.150, 0.125, 0), "satin", DARK, 0.004, cut=0)


@piece(contact=False)
def microwave(p):
    p.box((0.52, 0.29, 0.36), (0, 0.155, 0), "appl", None, 0.010)
    p.box((0.355, 0.215, 0.006), (-0.070, 0.158, 0.182), "satin", "#0f1011", 0.002, cut=0)
    p.box((0.115, 0.25, 0.006), (0.190, 0.155, 0.182), "satin", "#26282b", 0.002, cut=0)
    p.pic("gauge2", 0.095, 0.038, (0.190, 0.245, 0.1862))
    for k in range(12):
        p.box((0.022, 0.014, 0.003), (0.160 + (k % 3) * 0.030, 0.200 - (k // 3) * 0.025, 0.186), "satin", "#8d9094", 0, cut=0, skip="-z")
    cb.pull(p, 0.122, 0.155, 0.184, 0.18, "#b4b8bc", up=True)


@piece(contact=False)
def coffeemaker(p):
    p.box((0.19, 0.035, 0.23), (0, 0.0175, 0), "satin", DARK, 0.008, cut=0)
    p.box((0.19, 0.32, 0.085), (0, 0.16, -0.0725), "satin", DARK, 0.010)
    p.box((0.19, 0.10, 0.21), (0, 0.285, -0.008), "satin", DARK, 0.012)
    p.lathe([(0, 0), (0.052, 0), (0.068, 0.03), (0.066, 0.085), (0.044, 0.12), (0.046, 0.135), (0, 0.135)], (0, 0.037, 0.045), "satin", "#2a1a12", 12)
    p.tube([(0.052, 0.16, 0.06), (0.10, 0.155, 0.09), (0.10, 0.08, 0.09), (0.062, 0.065, 0.07)], 0.007, "satin", DARK, 5, smooth=2)


@piece(contact=False)
def canisters(p):
    for x, r, h in ((-0.17, 0.070, 0.20), (-0.02, 0.060, 0.165), (0.105, 0.050, 0.13), (0.205, 0.042, 0.10)):
        cb.jar(p, x, 0, 0, r, h, "#d9cba8", "#7a4a2b")


@piece(contact=False)
def dishrack(p):
    for z in (-0.13, 0.13):
        p.tube([(-0.19, 0.012, z), (0.19, 0.012, z), (0.19, 0.095, z), (-0.19, 0.095, z)], 0.0035, "satin", "#e4e2da", 4, closed=True)
    for k in range(7):
        x = -0.17 + k * 0.056
        p.tube([(x, 0.012, -0.13), (x, 0.012, 0.13)], 0.0025, "satin", "#e4e2da", 4)
    for k in range(4):
        p.lathe([(0, 0), (0.07, 0), (0.112, 0.014), (0.109, 0.017), (0.07, 0.005), (0, 0.005)], (-0.15 + k * 0.045, 0.125, 0.0), "satin", ["#e8e2d2", "#5f7f9a"][k % 2], 14, rot=(0, 0, -80))
    cb.mug(p, 0.10, 0.016, 0.05, "#7a2a22", 120)
    cb.mug(p, 0.10, 0.016, -0.06, "#d9a72a", 200)


@piece(contact=False)
def counter_clutter(p):
    """A loaf, a fruit bowl, cereal, a knife block."""
    p.lathe([(0, 0.0), (0.05, 0), (0.12, 0.045), (0.135, 0.08), (0.128, 0.08), (0.05, 0.014), (0, 0.012)], (-0.17, 0, 0.03), "satin", "#7a9a86", 16)
    for k in range(6):
        a = k * 1.05
        p.ball(0.037, (-0.17 + 0.055 * math.cos(a), 0.065 + 0.02 * (k % 2), 0.03 + 0.055 * math.sin(a)), "satin", ["#c9432f", "#e3942a", "#d9c23a", "#6f9a3a"][k % 4], 9, 5)
    for x, n, r in ((0.05, "cereal0", 6), (0.155, "cereal1", -8)):
        with p.at((x, 0, -0.10), (0, r, 0)):
            p.box((0.19 * 0.5, 0.28, 0.055), (0, 0.14, 0), "satin", "#d9a72a" if n == "cereal0" else "#a83227", 0.002, cut=0)
            p.pic(n, 0.092, 0.275, (0, 0.14, 0.0282))
    with p.at((0.29, 0, -0.05), (0, -20, 0)):
        p.prism([(-0.055, 0), (0.065, 0), (0.065, 0.09), (-0.02, 0.19), (-0.055, 0.165)], 0.095, (0, 0, 0), W2, None, 0.005, rot=(0, -90, 0))
        for k in range(5):
            p.beam((-0.034 + 0.017 * k, 0.16, 0.012), (-0.034 + 0.017 * k, 0.235, 0.070), 0.020, 0.011, "satin", DARK, 0.003)


@piece(contact=False)
def papertowel(p):
    p.cyl(0.075, 0.014, (0, 0.007, 0), W1, None, 14, 0.003)
    p.cyl(0.058, 0.26, (0, 0.145, 0), "paint", "#efece2", 16, 0.003)
    p.cyl(0.010, 0.33, (0, 0.17, 0), W1, None, 7, 0.003)


@piece(wall=True)
def fridge(p):
    """A top-freezer fridge with a family's worth of paper on it. 0.8 x 0.75 x 1.72."""
    w, d, h = 0.79, 0.75, 1.72
    f = d / 2 - 0.075
    p.box((w, h - 0.05, d - 0.075), (0, 0.05 + (h - 0.05) / 2, -0.0375), "appl", None, 0.012, skip="-z")
    p.box((w - 0.04, 0.05, d - 0.14), (0, 0.025, -0.03), "paint", "#1c1c1c", 0, skip="-y -z")
    p.box((w - 0.004, 0.545, 0.066), (0, h - 0.278, f + 0.036), "appl", None, 0.014, seg=2)
    p.box((w - 0.004, 1.080, 0.066), (0, 0.605, f + 0.036), "appl", None, 0.014, seg=2)
    for y, ln in ((h - 0.40, 0.24), (0.96, 0.32)):
        p.box((0.030, ln, 0.018), (w / 2 - 0.055, y, f + 0.090), "satin", "#8a8780", 0.006, cut=0)
        for s in (-1, 1):
            p.box((0.026, 0.026, 0.026), (w / 2 - 0.055, y + s * (ln / 2 - 0.016), f + 0.076), "satin", "#8a8780", 0.004, cut=0)
    p.box((0.13, 0.022, 0.004), (-0.24, h - 0.09, f + 0.071), "metal", CHROME, 0.001, cut=0)
    z = f + 0.0705
    for n, ww, hh, x, y, r in [("draw0", 0.23, 0.18, -0.15, 0.96, -3), ("draw1", 0.20, 0.156, 0.09, 0.90, 4), ("list", 0.10, 0.125, -0.24, 1.40, 2), ("pic7", 0.13, 0.104, -0.02, 1.42, -5), ("label", 0.11, 0.055, -0.26, 0.74, 0)]:
        p.pic(n, ww, hh, (x, y, z), (0, 0, r))
        p.cyl(0.011, 0.006, (x, y + hh * 0.40, z + 0.003), "satin", p.r.choice(["#b3261e", "#2f5f8a", "#c9a227", "#3f8a4f"]), 7, 0.001, rot=(90, 0, 0))
    p.box((0.34, 0.12, 0.24), (-0.12, h + 0.06, -0.08), "weave", "#b98f5b", 0.016, seg=2)
    for k, c in enumerate(["#8b2a22", "#e8e2d2"]):
        p.box((0.20, 0.028, 0.26), (0.20, h + 0.014 + k * 0.0285, -0.06), "satin", c, 0.003, rot=(0, 6 * k, 0), cut=0)


@piece(wall=True)
def stove(p):
    """An electric coil range with its panel at the back. 0.76 x 0.66 x 0.92 (1.10 with the panel)."""
    w, d, h = 0.758, 0.66, 0.92
    f = d / 2 - 0.035
    p.box((w, h - 0.11, d - 0.035), (0, 0.10 + (h - 0.11) / 2, -0.0175), "appl", None, 0.006, skip="-z")
    p.box((w - 0.03, 0.10, d - 0.10), (0, 0.05, -0.03), "paint", "#1a1a1a", 0, skip="-y -z")
    p.box((w - 0.012, 0.505, 0.034), (0, 0.545, f + 0.017), "appl", None, 0.009, cut=0.5)
    p.box((w - 0.20, 0.25, 0.004), (0, 0.545, f + 0.0355), "satin", "#0c0d0f", 0.001, cut=0)
    p.box((w - 0.012, 0.165, 0.030), (0, 0.200, f + 0.015), "appl", None, 0.008, cut=0.5)
    cb.pull(p, 0, 0.745, f + 0.033, 0.56, "#b4b8bc")
    p.box((w - 0.012, 0.070, 0.022), (0, 0.845, f + 0.011), "appl", None, 0.006, cut=0.5)
    p.box((w, 0.016, d - 0.02), (0, h - 0.008, -0.01), "appl", 0.96, 0.005)
    for x, z, r in ((-0.19, 0.13, 0.095), (0.19, 0.13, 0.075), (-0.19, -0.13, 0.075), (0.19, -0.13, 0.095)):
        p.lathe([(r * 1.16, 0.002), (r * 1.10, 0.006), (r * 0.98, 0.001)], (x, h, z), "metal", CHROME, 18)
        for q in range(4):
            rr = r * (0.92 - 0.22 * q)
            p.tube([(x + rr * math.cos(TAU * k / 14), h + 0.013, z + rr * math.sin(TAU * k / 14)) for k in range(14)], 0.0058, "satin", "#26262a", 4, closed=True)
    p.box((w, 0.19, 0.06), (0, h + 0.095, -d / 2 + 0.030), "appl", None, 0.010, cut=0.5)
    p.box((w - 0.05, 0.12, 0.003), (0, h + 0.100, -d / 2 + 0.0615), "satin", "#17181a", 0.001, cut=0)
    p.pic("gauge2", 0.20, 0.080, (0, h + 0.100, -d / 2 + 0.0637))
    for s in (-1, 1):
        for q in (0.17, 0.27):
            p.cyl(0.019, 0.022, (s * q, h + 0.100, -d / 2 + 0.072), "satin", "#d8d6ce", 10, 0.004, rot=(90, 0, 0))
    p.lathe([(0, 0), (0.095, 0), (0.105, 0.01), (0.105, 0.11), (0.100, 0.11), (0.098, 0.02), (0, 0.016)], (-0.19, h + 0.019, -0.13), "metal", "#a4a8ad", 16)
    p.lathe([(0.108, 0.108), (0.09, 0.122), (0.03, 0.132), (0, 0.133)], (-0.19, h + 0.019, -0.13), "metal", "#b4b8bc", 16)
    p.ball(0.014, (-0.19, h + 0.163, -0.13), "satin", DARK, 7, 4)
    for s in (-1, 1):
        p.box((0.05, 0.016, 0.02), (-0.19 + s * 0.125, h + 0.11, -0.13), "satin", DARK, 0.004, cut=0)
    p.box((0.15, 0.19, 0.005), (0.16, 0.655, f + 0.066), "fab2", None, 0.002, cut=0.1)


# ================================================================ bedrooms

def _bed(p, w, L, style, pillows):
    """'a': a panelled wooden bed; 'b': a painted iron one. Mattress top near 0.56, the head at -z."""
    hb = 1.00
    if style == "a":
        p.box((w + 0.02, 0.62, 0.045), (0, 0.66, -L / 2 + 0.012), W1, None, 0.006, grain=0)
        arch = [(-w / 2 - 0.02, 0)] + [(w / 2 + 0.02, 0)] + [((w / 2 + 0.02) * math.cos(math.pi * k / 10), 0.03 + 0.10 * math.sin(math.pi * k / 10)) for k in range(0, 11)]
        p.prism(arch, 0.055, (0, 0.96, -L / 2 + 0.012), W1, None, 0.010, grain=0)
        n = 2 if w < 1.2 else 3
        for k in range(n):
            cw = (w - 0.12) / n
            p.box((cw - 0.06, 0.24, 0.012), ((k - (n - 1) / 2) * cw, 0.82, -L / 2 + 0.040), W1, 0.95, 0.006, grain=0, cut=0.5, skip="-z")
        for s in (-1, 1):
            p.box((0.065, hb, 0.065), (s * (w / 2 - 0.005), hb / 2, -L / 2 + 0.018), W1, None, 0.008, grain=1)
            p.ball(0.037, (s * (w / 2 - 0.005), hb + 0.030, -L / 2 + 0.018), W1, None, 9, 6)
            p.box((0.065, 0.50, 0.065), (s * (w / 2 - 0.005), 0.25, L / 2 - 0.030), W1, None, 0.008, grain=1)
            p.ball(0.037, (s * (w / 2 - 0.005), 0.528, L / 2 - 0.030), W1, None, 9, 6)
            p.box((0.030, 0.16, L - 0.10), (s * (w / 2 - 0.010), 0.235, 0), W1, None, 0.006, grain=2)
        p.box((w - 0.05, 0.26, 0.035), (0, 0.30, L / 2 - 0.030), W1, None, 0.008, grain=0)
        p.box((w + 0.01, 0.035, 0.055), (0, 0.440, L / 2 - 0.030), W1, None, 0.010, grain=0)
    else:
        c, r = "#22242a", 0.013
        for z, h in ((-L / 2 + 0.018, 1.02), (L / 2 - 0.030, 0.55)):
            for s in (-1, 1):
                p.tube([(s * (w / 2 - 0.01), 0.0, z), (s * (w / 2 - 0.01), h, z)], 0.017, "satin", c, 9)
                p.ball(0.028, (s * (w / 2 - 0.01), h + 0.022, z), "metal", BRASS, 9, 6)
            top = [((w / 2 - 0.01) * math.cos(math.pi * k / 12), h - 0.10 + 0.17 * math.sin(math.pi * k / 12) ** 0.8, z) for k in range(13)]
            p.tube(top, r, "satin", c, 7)
            for y in ((0.62, h - 0.12) if h > 0.8 else (0.28, h - 0.12)):
                p.tube([(-w / 2 + 0.01, y, z), (w / 2 - 0.01, y, z)], r, "satin", c, 7)
            n = max(4, int(w / 0.17))
            for k in range(1, n):
                x = -w / 2 + 0.01 + (w - 0.02) * k / n
                y1 = h - 0.10 + 0.17 * max(0.0, 1 - (x / (w / 2 - 0.01)) ** 2) ** 0.4
                p.tube([(x, 0.62 if h > 0.8 else 0.28, z), (x, y1, z)], 0.0075, "satin", c, 5)
        for s in (-1, 1):
            p.box((0.025, 0.05, L - 0.08), (s * (w / 2 - 0.02), 0.265, 0), "satin", c, 0.004, grain=2)
    p.puff((w - 0.08, 0.18, L - 0.12), (0, 0.255, 0), "weave", "#cfc8ba", 0.04, 0.0, div=2)
    p.puff((w - 0.06, 0.20, L - 0.11), (0, 0.440, 0), "weave", "#ece6d8", 0.05, 0.006, div=2)
    ql, drop, top = L - 0.62, 0.36, 0.575
    z0 = L / 2 - 0.075 - ql / 2
    t = fk.TILE["sheet"]

    def drape(co, _n):                                           # the cloth's pattern runs on over the edges
        down = max(0.0, (drop / 2 - 0.02) - co.y)
        return ((co.x + math.copysign(down if abs(co.x) > w / 2 - 0.05 else 0.0, co.x)) / t, (-co.z - (down if co.z > ql / 2 - 0.05 else 0.0)) / t)
    p.puff((w + 0.035, drop, ql), (0, top - drop / 2, z0), "sheet", None, 0.055, 0.014, uv=drape, div=6, vary=0)
    p.puff((w + 0.030, 0.050, 0.26), (0, top + 0.004, z0 - ql / 2 + 0.09), "weave", "#ece6d8", 0.024, 0.006, div=4)
    pw = min(0.62, w * (0.60 if pillows == 1 else 0.44))
    for k in range(pillows):
        x = 0.0 if pillows == 1 else (k - 0.5) * w * 0.47
        p.puff((pw, 0.15, 0.40), (x, 0.625, -L / 2 + 0.30), "weave", "#f0ebe0", 0.065, 0.028, rot=(-15, 0, 0), seg=2)
        p.puff((pw * 0.92, 0.14, 0.36), (x, 0.695, -L / 2 + 0.42), "sheet", 0.95, 0.06, 0.026, rot=(-34, 0, 0), seg=2)


for _n, _w, _L, _pl in (("twin", 0.99, 1.95, 1), ("full", 1.37, 1.95, 2), ("queen", 1.52, 2.03, 2), ("king", 1.93, 2.03, 2)):
    for _s in "ab":
        also("bed_%s_%s" % (_n, _s), wall=True)(_bed, _w, _L, _s, _pl)


@piece(wall=True)
def nightstand(p):
    z = casework(p, 0.47, 0.60, 0.41, W1)
    cb.drawer(p, 0, 0.480, z, 0.415, 0.130, W1, None, 0.018, "knob")
    cb.drawer(p, 0, 0.330, z, 0.415, 0.150, W1, None, 0.018, "knob")
    cb.drawer(p, 0, 0.175, z, 0.415, 0.140, W1, None, 0.018, "knob")


@piece(contact=False)
def clock_radio(p):
    p.box((0.18, 0.062, 0.10), (0, 0.031, 0), "satin", "#1c1c1e", 0.008, cut=0)
    p.box((0.10, 0.034, 0.003), (-0.022, 0.033, 0.0505), "satin", "#120a0a", 0, cut=0)
    for x in (-0.055, -0.038, -0.012, 0.005):
        p.box((0.009, 0.020, 0.002), (x, 0.033, 0.0525), "glow", "#ff4a30", 0, cut=0, vary=0)


def _dresser(p, w, cols, d=0.48, h=0.85):
    z = casework(p, w, h, d, W1)
    fronts(p, cols, 3, w - 0.05, 0.135, h - 0.035, z, W1, None, 0.012, "pull" if cols > 1 else "knob", BRASS, ratio=[0.8, 1, 1.1])


also("dresser_s", wall=True)(_dresser, 0.98, 1)
also("dresser_m", wall=True)(_dresser, 1.25, 2)
also("dresser_l", wall=True)(_dresser, 1.58, 3)


@piece(contact=False, wall=True)
def dresser_mirror(p):
    """Stands on a dresser: y 0 = its top, back on z = 0. 0.95 wide."""
    w, h, r = 0.95, 0.86, 0.055
    for s in (-1, 1):
        p.box((r, h - 0.06, 0.030), (s * (w - r) / 2, (h - 0.06) / 2, 0.028), W1, None, 0.007, grain=1)
    p.box((w - 2 * r, r, 0.030), (0, r / 2, 0.028), W1, None, 0.007, grain=0)
    crown = [(-w / 2, 0), (w / 2, 0)] + [(w / 2 * math.cos(math.pi * k / 10), 0.02 + 0.09 * math.sin(math.pi * k / 10)) for k in range(11)]
    p.prism(crown, 0.034, (0, h - 0.10, 0.028), W1, None, 0.008, grain=0)
    p.box((w - 2 * r + 0.004, h - 0.10 - r + 0.004, 0.006), (0, r + (h - 0.10 - r) / 2, 0.030), "mirror2", None, 0, cut=0, vary=0)


@piece(contact=False)
def dresser_things(p):
    """Bottles, a jewellery box, a photo."""
    p.box((0.20, 0.09, 0.14), (0.20, 0.045, 0), W2, None, 0.006)
    p.box((0.21, 0.014, 0.15), (0.20, 0.094, 0), W2, None, 0.005, cut=0)
    for x, h, r, c in ((-0.06, 0.11, 0.022, "#a86a8a"), (0.0, 0.08, 0.020, "#5f8a9a"), (0.05, 0.13, 0.017, "#c9a45f")):
        p.cyl(r, h, (x, h / 2, 0.02), "satin", c, 10, 0.006)
        p.cyl(r * 0.5, 0.022, (x, h + 0.010, 0.02), "metal", BRASS, 8, 0.003)
    with p.at((-0.24, 0, -0.01), (-9, 14, 0)):
        cb.framed(p, "pic7", 0.16, 0.128, (0, 0.09, 0), W2, mat=0.004, rail=0.016)


@piece(wall=True)
def armoire(p):
    """1.0 x 0.6 x 1.9."""
    w, h, d = 1.0, 1.90, 0.60
    z = casework(p, w, h - 0.04, d, W1)
    p.box((w + 0.06, 0.060, d + 0.03), (0, h - 0.030, 0.006), W1, None, 0.018, grain=0, skip="-z", seg=2)
    for s in (-1, 1):
        cb.shaker(p, s * 0.235, 1.52, z, 0.462, 0.56, W1, None, 0.07)
        cb.shaker(p, s * 0.235, 0.87, z, 0.462, 0.72, W1, None, 0.07, handle=(-s * 0.185, 0.22, BRASS))
        cb.drawer(p, s * 0.235, 0.305, z, 0.462, 0.34, W1, None, 0.018, "pull", BRASS)


@piece()
def toy_chest(p):
    """A painted toy chest, its lid shut on most of it. 0.8 x 0.45 x 0.45."""
    w, h, d = 0.80, 0.45, 0.44
    p.box((w, h - 0.06, d), (0, 0.03 + (h - 0.06) / 2, 0), "col", None, 0.008)
    p.box((w + 0.02, 0.030, d + 0.015), (0, h - 0.015, 0), "col", 0.93, 0.010)
    p.box((w - 0.04, 0.03, d - 0.03), (0, 0.015, 0), "col", 0.7, 0)
    f = d / 2 + 0.001
    for k, (x, c) in enumerate([(-0.24, "#e9e4d2"), (0.0, "#e6c14a"), (0.24, "#e9e4d2")]):   # stars
        pts = []
        for i in range(10):
            a = i * math.pi / 5
            rr = 0.085 if i % 2 == 0 else 0.036
            pts.append((-rr * math.sin(a), rr * math.cos(a)))
        p.prism(pts, 0.006, (x, 0.22, f), "satin", c, 0)
    p.puff((0.17, 0.17, 0.14), (-0.22, h + 0.085, -0.02), "weave", "#b98a5a", 0.07, 0.01)            # a bear
    p.ball(0.062, (-0.22, h + 0.215, -0.01), "weave", "#b98a5a", 10, 6)
    for s in (-1, 1):
        p.ball(0.022, (-0.22 + s * 0.045, h + 0.268, -0.02), "weave", "#a87a4a", 7, 5)
        p.ball(0.007, (-0.22 + s * 0.022, h + 0.226, 0.048), "satin", "#141210", 6, 4)
        p.puff((0.055, 0.055, 0.12), (-0.22 + s * 0.060, h + 0.030, 0.075), "weave", "#b98a5a", 0.026, 0.0)
        p.puff((0.05, 0.12, 0.05), (-0.22 + s * 0.095, h + 0.105, 0.02), "weave", "#b98a5a", 0.024, 0.0, rot=(0, 0, s * 24))
    p.ball(0.024, (-0.22, h + 0.202, 0.045), "weave", "#d9b98a", 7, 5)
    p.ball(0.095, (0.20, h + 0.095, 0.02), "satin", "#c9432f", 14, 9)
    for k, (x, z, c, r) in enumerate([(0.02, 0.10, "#2f5f8a", 12), (0.075, 0.12, "#d9a72a", -20)]):
        p.box((0.055, 0.055, 0.055), (x, h + 0.0275, z), "satin", c, 0.005, rot=(0, r, 0), cut=0)


@piece()
def crib(p):
    """0.75 x 1.35, slatted, made up."""
    w, d = 0.75, 1.35
    c = "#efece2"
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.045, 0.99, 0.045), (sx * (w / 2 - 0.0225), 0.495, sz * (d / 2 - 0.0225)), "satin", c, 0.006, grain=1)
            p.ball(0.026, (sx * (w / 2 - 0.0225), 1.010, sz * (d / 2 - 0.0225)), "satin", c, 8, 5)
        for y in (0.30, 0.94):
            p.box((0.028, 0.045, d - 0.09), (sx * (w / 2 - 0.0225), y, 0), "satin", c, 0.006, grain=2)
        for k in range(12):
            p.box((0.014, 0.60, 0.022), (sx * (w / 2 - 0.0225), 0.62, -d / 2 + 0.115 + k * 0.102), "satin", c, 0.003, cut=0)
    for sz in (-1, 1):
        arch = [(-w / 2 + 0.03, 0), (w / 2 - 0.03, 0)] + [((w / 2 - 0.03) * math.cos(math.pi * k / 8), 0.62 + 0.10 * math.sin(math.pi * k / 8)) for k in range(9)]
        p.prism(arch, 0.022, (0, 0.28, sz * (d / 2 - 0.0225)), "satin", c, 0.005)
    p.puff((w - 0.07, 0.12, d - 0.07), (0, 0.50, 0), "weave", "#e9e4d6", 0.035, 0.004, div=2)
    p.puff((w - 0.075, 0.05, d * 0.62), (0, 0.575, 0.22), "sheet", None, 0.022, 0.008, div=4)
    p.puff((0.30, 0.06, 0.20), (0, 0.585, -d / 2 + 0.20), "weave", "#f0ebe0", 0.028, 0.012)
    p.tube([(-w / 2 + 0.02, 0.95, -d / 2 + 0.06), (-w / 2 + 0.02, 1.36, -d / 2 + 0.06), (-0.10, 1.44, -d / 2 + 0.22), (0, 1.40, -d / 2 + 0.30)], 0.009, "satin", c, 6, smooth=3)
    for k in range(4):                                           # a mobile
        a = TAU * k / 4
        x, z = 0.13 * math.cos(a), -d / 2 + 0.30 + 0.13 * math.sin(a)
        p.tube([(0, 1.395, -d / 2 + 0.30), (x, 1.385, z)], 0.004, "satin", c, 4)
        p.tube([(x, 1.385, z), (x, 1.25, z)], 0.0012, "satin", c, 3)
        p.ball(0.032, (x, 1.22, z), "satin", ["#d9a72a", "#5f8fb0", "#c9635a", "#6fa56a"][k], 8, 5)


def _closet(p, w):
    """The doors of a built-in: a cased opening with four-panel bi-folds. Origin on the wall's face at the
    floor, facing +z; the casing is w wide and door height."""
    h, c = 2.03, "#efece4"
    for s in (-1, 1):
        p.box((0.065, h + 0.06, 0.018), (s * (w / 2 - 0.0325), (h + 0.06) / 2, 0.009), "satin", c, 0.004, grain=1, cut=0.6, skip="-z")
    p.box((w, 0.070, 0.022), (0, h + 0.045, 0.011), "satin", c, 0.005, grain=0, cut=0.6, skip="-z")
    iw = w - 0.13
    n = 4 if w > 1.4 else 2
    dw = iw / n
    for k in range(n):
        x = -iw / 2 + dw * (k + 0.5)
        p.box((dw - 0.005, h - 0.012, 0.006), (x, h / 2 + 0.004, 0.003), "satin", c, 0, cut=0.6, skip="-z")
        for (y, ph) in ((0.42, 0.62), (1.38, 1.10)):
            m = 0.055
            for s in (-1, 1):                                    # raised mouldings round each panel
                p.box((0.016, ph, 0.010), (x + s * (dw / 2 - m), y, 0.009), "satin", c, 0.004, grain=1, cut=0, skip="-z")
                p.box((dw - 2 * m + 0.016, 0.016, 0.010), (x, y + s * ph / 2, 0.009), "satin", c, 0.004, grain=0, cut=0, skip="-z")
        if k in ((n // 2 - 1, n // 2) if n == 4 else (0, 1)):
            cb.knob(p, x + (dw / 2 - 0.035) * (1 if k < n / 2 else -1), 0.95, 0.007, BRASS, 0.016)


also("closet_s", contact=False)(_closet, 1.20)
also("closet_l", contact=False)(_closet, 1.70)


def _desk(p, w, dd=0.62):
    """The generator's desk: top at 0.765, drawers on the right, a panel on the left. dd deep, back on z = 0."""
    z0 = dd / 2
    p.box((w, 0.030, dd), (0, 0.750, z0), W1, None, 0.008, grain=0, skip="-z")
    px = w / 2 - 0.22
    p.box((0.42, 0.735, dd - 0.06), (px, 0.3675, z0 - 0.010), W1, None, 0.004, grain=1, skip="-z")
    fronts(p, 1, 3, 0.40, 0.07, 0.725, dd - 0.040, W1, None, 0.010, "pull", BRASS, x=px, ratio=[0.8, 0.9, 1.6])
    p.box((0.026, 0.735, dd - 0.05), (-w / 2 + 0.03, 0.3675, z0), W1, None, 0.004, grain=1)
    p.box((w - 0.48, 0.32, 0.014), (-0.19, 0.57, 0.06), W1, 0.85, 0.002, grain=0)
    p.box((w - 0.50, 0.065, 0.016), (-0.19, 0.70, dd - 0.045), W1, None, 0.003, grain=0, cut=0.5)


also("desk_s", wall=True)(_desk, 1.15)
also("desk_l", wall=True)(_desk, 1.45, 0.68)


@piece(contact=False)
def desk_pc(p):
    """A beige desktop PC with its monitor on top, keyboard and mouse. y 0 = the desk's top."""
    c = BEIGE
    p.box((0.43, 0.115, 0.40), (0, 0.0575, 0), "satin", c, 0.008)
    f = 0.201
    p.box((0.15, 0.026, 0.004), (0.10, 0.080, f), "satin", "#b9b097", 0.001, cut=0)
    p.box((0.11, 0.005, 0.005), (0.10, 0.080, f + 0.001), "satin", "#2a2822", 0, cut=0)
    p.box((0.15, 0.030, 0.004), (0.10, 0.038, f), "satin", "#c9c0a6", 0.001, cut=0)
    p.cyl(0.010, 0.006, (-0.17, 0.045, f + 0.002), "satin", "#8d8878", 9, 0.001, rot=(90, 0, 0))
    p.box((0.008, 0.005, 0.003), (-0.13, 0.045, f + 0.001), "glow", "#4fe06a", 0, cut=0, vary=0)
    for k in range(3):
        p.box((0.07, 0.004, 0.003), (-0.11, 0.085 - k * 0.008, f), "satin", "#8d8878", 0, cut=0)
    p.cyl(0.10, 0.018, (0, 0.124, 0.02), "satin", c, 16, 0.005)
    p.box((0.40, 0.345, 0.14), (0, 0.325, 0.095), "satin", c, 0.016, seg=2)
    p.frustum((-0.17, 0.17, -0.18, 0.06, 0.17), (-0.15, 0.15, -0.13, 0.06, 0.46), "satin", "#cfc6ac")
    p.puff((0.315, 0.245, 0.022), (0, 0.345, 0.162), "satin", "#1c2326", 0.010, 0.009)
    for k in range(4):
        p.box((0.018, 0.008, 0.004), (0.06 + k * 0.026, 0.180, 0.166), "satin", "#a89f86", 0, cut=0)
    with p.at((0, 0, 0.300), (3, 0, 0)):
        p.box((0.44, 0.022, 0.155), (0, 0.014, 0), "satin", c, 0.006, cut=0.3)
        for r in range(5):
            for q in range(4 if r < 4 else 3):
                w = 0.088 if r < 4 else (0.18 if q == 1 else 0.075)
                x = -0.155 + q * 0.094 if r < 4 else (-0.16, -0.02, 0.12)[q]
                p.box((w, 0.007, 0.020), (x, 0.028, -0.052 + r * 0.025), "satin", "#efe9d6" if (r + q) % 3 else "#bdb59c", 0.002, cut=0, skip="-y")
    p.puff((0.062, 0.034, 0.105), (0.295, 0.018, 0.290), "satin", c, 0.016, 0.003)
    p.tube([(0.295, 0.016, 0.24), (0.27, 0.006, 0.16), (0.24, 0.006, 0.05)], 0.0022, "satin", "#8d8878", 4, smooth=3)


@piece(contact=False)
def desk_things(p):
    """A brass lamp, a stack of papers, books, a pencil pot."""
    p.lathe([(0, 0), (0.075, 0), (0.078, 0.012), (0.02, 0.024), (0.010, 0.04), (0.010, 0.30), (0, 0.30)], (-0.30, 0, -0.04), "metal", BRASS, 16)
    p.tube([(-0.30, 0.29, -0.04), (-0.30, 0.36, -0.01), (-0.30, 0.37, 0.07)], 0.008, "metal", BRASS, 7, smooth=3)
    p.lathe([(0.075, -0.05), (0.060, -0.01), (0.022, 0.025), (0, 0.028)], (-0.30, 0.365, 0.075), "satin", "#2f4f3f", 16, sharp=120)
    p.lathe([(0, 0.01), (0.02, 0.012), (0.055, -0.014), (0.072, -0.05)], (-0.30, 0.365, 0.075), "satin", "#f1ead8", 16, sharp=120)
    for k in range(3):
        p.box((0.215, 0.008, 0.28), (0.02 + 0.004 * k, 0.004 + k * 0.0082, 0.04), "paint", ["#efece2", "#e6dcc4", "#f3f0e6"][k], 0.001, rot=(0, 4 * k - 5, 0), cut=0)
    p.pic("list", 0.13, 0.165, (0.03, 0.0255, 0.05), (-90, 4, 0))
    for k, c in enumerate(["#23384a", "#84402c", "#a5987c"]):
        p.box((0.17, 0.032, 0.23), (0.28, 0.016 + k * 0.0325, -0.02), "satin", c, 0.003, rot=(0, 5 - 6 * k, 0), cut=0)
    p.lathe([(0, 0), (0.036, 0), (0.038, 0.095), (0.034, 0.095), (0.033, 0.01), (0, 0.01)], (-0.14, 0, -0.10), "satin", "#7a2a22", 12)
    for k, c in enumerate(["#c9a227", "#1c1c1e", "#2f5f8a", "#c9a227"]):
        a = k * 1.7
        p.beam((-0.14 + 0.01 * math.cos(a), 0.012, -0.10 + 0.01 * math.sin(a)), (-0.14 + 0.030 * math.cos(a), 0.16, -0.10 + 0.030 * math.sin(a)), 0.007, 0.007, "satin", c, 0.001)


@piece()
def chair_office(p):
    """A swivel chair where the plain one was: seat 0.47, back to 0.97."""
    for k in range(5):
        with p.at((0, 0, 0), (0, 72 * k + 18, 0)):
            p.beam((0.02, 0.095, 0), (0.25, 0.065, 0), 0.030, 0.040, "satin", DARK, 0.007)
            p.cyl(0.024, 0.030, (0.245, 0.024, 0), "satin", "#0f0f10", 9, 0.005, rot=(90, 0, 0))
    p.cyl(0.026, 0.30, (0, 0.26, 0), "metal", STEEL, 10, 0)
    p.box((0.24, 0.03, 0.24), (0, 0.405, 0), "satin", DARK, 0.006, cut=0)
    p.puff((0.45, 0.075, 0.44), (0, 0.450, 0.01), "fab2", None, 0.034, 0.012)
    p.beam((0, 0.42, -0.17), (0, 0.72, -0.252), 0.05, 0.016, "satin", DARK, 0.004)
    p.puff((0.40, 0.36, 0.065), (0, 0.790, -0.205), "fab2", None, 0.030, 0.012, rot=(-7, 0, 0))
    p.box((0.37, 0.32, 0.018), (0, 0.790, -0.248), "satin", DARK, 0.007, rot=(-7, 0, 0), cut=0)


# ================================================================ bathrooms and laundry

@piece(wall=True)
def toilet(p):
    """0.5 x 0.7."""
    p.lathe([(0.105, 0), (0.120, 0.015), (0.100, 0.08), (0.100, 0.20), (0.150, 0.32), (0.185, 0.375), (0.188, 0.395), (0.150, 0.398), (0.13, 0.33), (0, 0.24)], (0, 0, 0.10), "satin", PORC, 20, squash=1.28, sharp=60)
    p.box((0.20, 0.36, 0.26), (0, 0.18, -0.16), "satin", PORC, 0.03, seg=2)
    p.lathe([(0.192, 0), (0.197, 0.010), (0.192, 0.020), (0.0, 0.026)], (0, 0.398, 0.10), "satin", PORC, 20, squash=1.28)
    p.box((0.19, 0.03, 0.05), (0, 0.412, -0.135), "satin", PORC, 0.008, cut=0)
    p.box((0.44, 0.34, 0.185), (0, 0.565, -0.235), "satin", PORC, 0.022, seg=2)
    p.box((0.46, 0.034, 0.205), (0, 0.752, -0.233), "satin", PORC, 0.012, seg=2)
    p.tube([(-0.17, 0.66, -0.140), (-0.17, 0.66, -0.120), (-0.11, 0.652, -0.118)], 0.006, "metal", CHROME, 6)
    p.box((0.20, 0.09, 0.09), (0.05, 0.814, -0.235), "fab2", None, 0.010, seg=2)
    p.tube([(0.19, 0.0, -0.30), (0.19, 0.16, -0.30), (0.15, 0.30, -0.26)], 0.006, "metal", CHROME, 5, smooth=2)


@piece(wall=True)
def tub(p):
    """An alcove tub, 1.5 x 0.76 x 0.5, its curtain pulled back."""
    w, d, h = 1.50, 0.76, 0.50
    p.box((w, h - 0.02, 0.05), (0, (h - 0.02) / 2, d / 2 - 0.025), "satin", PORC, 0.010, seg=2, cut=0.4)
    for s in (-1, 1):
        p.box((0.05, h - 0.02, d - 0.05), (s * (w / 2 - 0.025), (h - 0.02) / 2, -0.02), "satin", PORC, 0.006)
        p.box((0.085, 0.035, d), (s * (w / 2 - 0.0425), h - 0.0175, 0), "satin", PORC, 0.012, seg=2)
        p.box((w - 0.12, 0.035, 0.080), (0, h - 0.0175, s * (d / 2 - 0.040)), "satin", PORC, 0.012, seg=2)
    bw, bd = w - 0.17, d - 0.16
    for s in (-1, 1):                                            # the basin, facing in
        p.box((bw, 0.40, 0.006), (0, 0.29, s * (bd / 2 - 0.025)), "satin", "#e6e4dc", 0, rot=(s * -8, 0, 0), cut=0.3)
        p.box((0.006, 0.40, bd), (s * (bw / 2 - 0.035), 0.29, 0), "satin", "#e6e4dc", 0, rot=(0, 0, s * 11), cut=0.3)
    p.box((bw - 0.12, 0.012, bd - 0.10), (0, 0.105, 0), "satin", "#e6e4dc", 0.004, cut=0.3)
    x = -w / 2 + 0.03
    p.cyl(0.040, 0.012, (x + 0.075, 0.36, 0), "metal", CHROME, 14, 0.003, rot=(0, 0, 79))
    p.tube([(x + 0.01, 0.62, 0), (x + 0.10, 0.625, 0), (x + 0.135, 0.595, 0)], 0.018, "metal", CHROME, 8, smooth=2)
    p.cyl(0.055, 0.014, (x - 0.012, 0.85, 0), "metal", CHROME, 16, 0.004, rot=(0, 0, 90))
    p.cyl(0.018, 0.06, (x + 0.025, 0.85, 0), "metal", CHROME, 10, 0.004, rot=(0, 0, 90))
    p.tube([(x - 0.02, 1.98, 0), (x + 0.06, 2.01, 0), (x + 0.13, 1.965, 0)], 0.009, "metal", CHROME, 7, smooth=2)
    p.lathe([(0.014, 0), (0.042, -0.05), (0.042, -0.058), (0, -0.058)][::-1], (x + 0.135, 1.965, 0), "metal", CHROME, 12, rot=(0, 0, 28))
    p.tube([(-w / 2, 2.02, d / 2 - 0.05), (w / 2, 2.02, d / 2 - 0.05)], 0.012, "metal", CHROME, 8)
    import bmesh
    bm = bmesh.new()                                             # the curtain, bunched at one end
    n, cw, x1 = 30, 0.44, w / 2 - 0.02
    rows = []
    for (t, k, a) in ((0.0, 0.92, 0.016), (0.12, 0.96, 0.024), (0.6, 1.0, 0.030), (1.0, 1.05, 0.036)):
        rows.append([bm.verts.new((x1 - i / n * cw * k, 2.005 - t * 1.62, d / 2 - 0.05 + a * math.sin(i / n * TAU * 6 + t))) for i in range(n + 1)])
    for a, b in zip(rows, rows[1:]):
        for i in range(n):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
    p.emit(bm, "curtain", None, sharp=180, uv=lambda c, _n: (c.x * 2.6 / 0.4, c.y / 0.4), vary=0)
    p.cyl(0.028, 0.17, (w / 2 - 0.16, h + 0.085, -d / 2 + 0.045), "satin", "#5f9a8a", 10, 0.008)
    p.cyl(0.026, 0.15, (w / 2 - 0.23, h + 0.075, -d / 2 + 0.045), "satin", "#e3b04a", 10, 0.008)


@piece(contact=False, floor=False)
def tub_post(p):
    """Holds the curtain rod up at an end with no wall."""
    p.tube([(0, 2.02, 0), (0, 2.43, 0)], 0.008, "metal", CHROME, 7)
    p.cyl(0.028, 0.008, (0, 2.430, 0), "metal", CHROME, 12, 0.002)


@piece(wall=True)
def shower_fit(p):
    """The shower's tray, tap and rose (its glass is the generator's own). 0.9 x 0.9."""
    p.box((0.90, 0.10, 0.90), (0, 0.05, 0), "satin", PORC, 0.012, seg=2)
    p.box((0.80, 0.004, 0.80), (0, 0.099, 0), "satin", "#d8d6ce", 0, cut=0.3)
    p.cyl(0.035, 0.004, (0, 0.103, 0), "metal", CHROME, 14, 0)
    z = -0.45 + 0.012
    p.cyl(0.065, 0.014, (0, 1.12, z), "metal", CHROME, 18, 0.004, rot=(90, 0, 0))
    p.cyl(0.020, 0.06, (0, 1.12, z + 0.035), "metal", CHROME, 10, 0.004, rot=(90, 0, 0))
    p.tube([(0, 1.96, z), (0, 1.99, z + 0.08), (0, 1.94, z + 0.15)], 0.009, "metal", CHROME, 7, smooth=2)
    p.lathe([(0, -0.06), (0.045, -0.06), (0.045, -0.052), (0.014, 0.0)], (0, 1.94, z + 0.15), "metal", CHROME, 12, rot=(-30, 0, 0))
    for y in (1.05, 1.30):
        p.box((0.26, 0.008, 0.10), (-0.30, y, z + 0.055), "metal", CHROME, 0.002, cut=0)
    for x, h, c in ((-0.38, 0.17, "#5f9a8a"), (-0.31, 0.15, "#e3b04a"), (-0.24, 0.19, "#c98aa0")):
        p.cyl(0.026, h, (x, 1.054 + h / 2, z + 0.055), "satin", c, 10, 0.007)


def _oval(p, rect, y, c, r, mat, col, n=24):
    """A flat top (x0, x1, z0, z1) at height y with an oval hole: middle c, half sizes r."""
    import bmesh
    bm = bmesh.new()
    x0, x1, z0, z1 = rect
    angs = sorted([TAU * k / n for k in range(n)] + [math.atan2(z - c[1], x - c[0]) % TAU for x in (x0, x1) for z in (z0, z1)])
    ring = []
    for a in angs:
        dx, dz = math.cos(a), math.sin(a)
        t = min(((x1 if dx > 0 else x0) - c[0]) / dx if abs(dx) > 1e-6 else 9e9, ((z1 if dz > 0 else z0) - c[1]) / dz if abs(dz) > 1e-6 else 9e9)
        q = 1.0 / math.hypot(dx / r[0], dz / r[1])
        ring.append((bm.verts.new((c[0] + dx * q, y, c[1] + dz * q)), bm.verts.new((c[0] + dx * t, y, c[1] + dz * t))))
    for (a0, b0), (a1, b1) in zip(ring, ring[1:] + ring[:1]):
        bm.faces.new((a0, a1, b1, b0))
    bm.normal_update()
    for f in bm.faces:
        if f.normal.y < 0:
            f.normal_flip()
    p.emit(bm, mat, col, sharp=180, vary=0)


def _vanity(p, w, bowls, d=0.55):
    """Cabinet and a moulded marble top with its bowl."""
    z = d / 2 - 0.045
    b = -d / 2
    p.box((w - 0.01, 0.70, z - b), (0, 0.45, (z + b) / 2), "cab", 0.94, 0, grain=1, skip="-z +y")
    p.box((w - 0.03, 0.10, z - b - 0.06), (0, 0.05, (z + b) / 2 - 0.03), "paint", "#26251f", 0, skip="-z -y")
    n = 1 if w < 0.7 else (2 if w < 1.2 else 4)
    cw = (w - 0.03) / n
    for k in range(n):
        x = (k - (n - 1) / 2) * cw
        if n == 4 and k == 1:
            fronts(p, 1, 4, cw * 2, 0.115, 0.785, z, "cab", None, 0.012, "knob", BRASS, x=0.0)
        elif n == 4 and k == 2:
            continue
        else:
            cb.shaker(p, x, 0.45, z, cw - 0.012, 0.665, "cab", None, 0.06, handle=((cw / 2 - 0.045) * (1 if k == 0 else -1), 0.24, BRASS), cut=0.13)
    t = 0.83
    m = "#e6dfd0"
    xs = [0.0] if bowls == 1 else [-w * 0.32, w * 0.32]
    p.box((w + 0.02, 0.032, d), (0, t - 0.016, 0), "satin", m, 0, cut=0.4, skip="-z +y -y", vary=0)
    for x in xs:
        half = (w / 2 + 0.01) / len(xs)
        mid = math.copysign(half, x) if len(xs) > 1 else 0.0
        _oval(p, (mid - half, mid + half, b, d / 2), t, (x, 0.02), (0.178, 0.150), "satin", m)
        p.lathe([(0, -0.115), (0.08, -0.105), (0.142, -0.06), (0.170, -0.014), (0.1785, 0.0005)][::-1], (x, t, 0.02), "satin", "#cbc2ae", 24, squash=0.150 / 0.178, sharp=180)
        p.cyl(0.018, 0.004, (x, t - 0.108, 0.02), "metal", CHROME, 10, 0)
        zt = b + 0.075
        p.box((0.15, 0.018, 0.045), (x, t + 0.009, zt), "metal", CHROME, 0.007, cut=0)
        p.tube([(x, t + 0.01, zt), (x, t + 0.07, zt + 0.02), (x, t + 0.075, zt + 0.10), (x, t + 0.055, zt + 0.115)], 0.010, "metal", CHROME, 8, smooth=2)
        for s in (-1, 1):
            p.cyl(0.017, 0.032, (x + s * 0.058, t + 0.030, zt), "metal", CHROME, 9, 0.005)
    p.box((w + 0.02, 0.09, 0.018), (0, t + 0.045, b + 0.009), "satin", m, 0.004, cut=0.5, skip="-z")
    sx = w / 2 - 0.07
    if w > 0.8:
        p.cyl(0.030, 0.095, (-sx + 0.02, t + 0.048, 0.02), "satin", "#5f8a9a", 12, 0.006)
        for q in range(3):
            p.beam((-sx + 0.02, t + 0.02, 0.02), (-sx + 0.02 + 0.03 * math.cos(q * 2), t + 0.17, 0.02 + 0.03 * math.sin(q * 2)), 0.007, 0.007, "satin", ["#c9432f", "#3f8a4f", "#2f5f8a"][q], 0.002)
        p.cyl(0.026, 0.14, (sx, t + 0.07, -0.02), "satin", "#efe9da", 12, 0.008)
        p.cyl(0.009, 0.04, (sx, t + 0.155, -0.02), "metal", CHROME, 7, 0.003)


def _bath_mirror(p, w):
    """Over a vanity: a framed mirror and a light bar. Back on z = 0."""
    mw = min(w, 1.4) - 0.10
    p.box((mw, 0.80, 0.005), (0, 1.45, 0.0045), "mirror2", None, 0, cut=0, vary=0, skip="-z")
    for s in (-1, 1):
        p.box((0.030, 0.86, 0.018), (s * (mw / 2 + 0.010), 1.45, 0.009), "cab", None, 0.004, grain=1, cut=0, skip="-z")
        p.box((mw + 0.05, 0.030, 0.018), (0, 1.45 + s * 0.415, 0.009), "cab", None, 0.004, grain=0, cut=0, skip="-z")
    bl = min(mw, 0.95)
    p.box((bl, 0.075, 0.030), (0, 1.955, 0.015), "metal", BRASS, 0.006, cut=0, skip="-z")
    k = max(3, int(bl / 0.17))
    for i in range(k):
        p.ball(0.040, ((i - (k - 1) / 2) * bl / k, 1.955, 0.075), "satin", "#fbf3de", 10, 7)


also("bath_mirror_s", contact=False, floor=False, wall=True)(_bath_mirror, 0.60)
also("bath_mirror_m", contact=False, floor=False, wall=True)(_bath_mirror, 0.90)
also("bath_mirror_l", contact=False, floor=False, wall=True)(_bath_mirror, 1.50)
also("vanity_s", wall=True)(_vanity, 0.60, 1)
also("vanity_m", wall=True)(_vanity, 0.90, 1)
also("vanity_l", wall=True)(_vanity, 1.50, 2)


def _washer(p, kind):
    """0.69 x 0.68 x 0.92, panel to 1.07."""
    c = "#e9e7df"
    p.box((0.68, 0.88, 0.665), (0, 0.475, 0.0), "satin", c, 0.014, seg=2)
    p.box((0.62, 0.035, 0.58), (0, 0.0175, 0), "paint", "#1c1c1c", 0, skip="-y")
    p.box((0.68, 0.16, 0.10), (0, 0.985, -0.285), "satin", c, 0.014, seg=2)
    p.box((0.62, 0.105, 0.003), (0, 0.990, -0.2335), "satin", "#9a9da1", 0, cut=0)
    p.cyl(0.032, 0.03, (0.18, 0.990, -0.218), "metal", CHROME, 14, 0.006, rot=(90, 0, 0))
    for k in range(3):
        p.cyl(0.014, 0.02, (-0.21 + k * 0.075, 0.990, -0.223), "satin", DARK, 9, 0.004, rot=(90, 0, 0))
    if kind == "w":
        p.box((0.56, 0.012, 0.46), (0, 0.920, 0.055), "satin", "#f1efe8", 0.005)
        p.box((0.12, 0.012, 0.02), (0, 0.926, 0.290), "satin", "#b9b7ae", 0.004, cut=0)
        with p.at((-0.22, 0.926, -0.12), (0, 14, 0)):
            p.box((0.15, 0.215, 0.085), (0, 0.1075, 0), "satin", "#d2561f", 0.004, cut=0)
            p.pic("soap", 0.145, 0.208, (0, 0.1075, 0.0432))
    else:
        p.box((0.46, 0.42, 0.014), (0, 0.53, 0.338), "satin", "#f1efe8", 0.010, seg=2)
        p.box((0.10, 0.03, 0.02), (-0.16, 0.53, 0.351), "satin", "#b9b7ae", 0.006, cut=0)
        with p.at((0.02, 0.916, 0.06), (0, 6, 0)):
            p.box((0.46, 0.20, 0.30), (0, 0.10, 0), "satin", "#8fa9bd", 0.020, taper=(1.12, 1.12), skip="+y")
            p.puff((0.44, 0.14, 0.29), (0, 0.185, 0), "weave", "#d8d3c4", 0.05, 0.015, rot=(0, 0, 3))
            p.puff((0.26, 0.10, 0.20), (0.06, 0.250, 0.01), "fab2", None, 0.045, 0.012, rot=(4, -18, -5))


also("washer", wall=True)(_washer, "w")
also("dryer", wall=True)(_washer, "d")


@piece(wall=True)
def utility_sink(p):
    """0.6 x 0.55 x 0.88."""
    c = "#e4e2da"
    p.frustum((-0.24, 0.24, -0.21, 0.21, 0.52), (-0.28, 0.28, -0.25, 0.25, 0.86), "satin", c)
    for s in (-1, 1):
        p.box((0.60, 0.030, 0.045), (0, 0.868, s * 0.245), "satin", c, 0.008, cut=0)
        p.box((0.045, 0.030, 0.50), (s * 0.275, 0.868, 0), "satin", c, 0.008, cut=0)
        for sz in (-1, 1):
            p.beam((s * 0.23, 0.0, sz * 0.20), (s * 0.20, 0.55, sz * 0.17), 0.030, 0.030, "satin", "#8d9094", 0.004)
    p.box((0.51, 0.004, 0.45), (0, 0.8615, 0), "paint", "#5d5c57", 0, cut=0.2)
    z = -0.245
    p.box((0.20, 0.03, 0.04), (0, 0.900, z), "metal", CHROME, 0.007, cut=0)
    p.tube([(0, 0.90, z), (0, 1.05, z), (0, 1.08, z + 0.08), (0, 1.02, z + 0.15)], 0.010, "metal", CHROME, 7, smooth=3)
    for s in (-1, 1):
        p.cyl(0.018, 0.035, (s * 0.075, 0.930, z), "metal", CHROME, 8, 0.004)
    p.tube([(0, 0.52, 0), (0, 0.36, 0), (0, 0.30, -0.12), (0, 0.30, -0.26)], 0.020, "satin", "#efece2", 7, smooth=2)


@piece()
def shelving(p):
    """Wire-and-steel shelves full of a house's odds and ends. 1.05 x 0.44 x 1.8."""
    w, h, d = 1.05, 1.80, 0.44
    c = "#7a7f84"
    for x in (-1, 1):
        for z in (-1, 1):
            p.box((0.032, h, 0.004), (x * (w / 2 - 0.016), h / 2, z * (d / 2 - 0.002)), "satin", c, 0, cut=0.6)
            p.box((0.004, h, 0.032), (x * (w / 2 - 0.002), h / 2, z * (d / 2 - 0.018)), "satin", c, 0, cut=0.6)
    ys = [0.10, 0.55, 1.00, 1.42]
    for y in ys:
        p.box((w - 0.01, 0.028, d - 0.012), (0, y, 0), "satin", "#8b9095", 0.003, cut=0.5)
    t = [y + 0.014 for y in ys]
    cb.carton(p, -0.26, t[0], 0.0, (0.44, 0.33, 0.36), 2)
    cb.carton(p, 0.26, t[0], 0.01, (0.40, 0.27, 0.34), -4, True, "#b8956a")
    with p.at((-0.27, t[1], 0.0), (0, 3, 0)):                     # a tool box
        p.box((0.42, 0.17, 0.20), (0, 0.085, 0), "satin", "#8d1f1a", 0.010)
        p.box((0.42, 0.05, 0.20), (0, 0.195, 0), "satin", "#8d1f1a", 0.014)
        p.tube([(-0.09, 0.215, 0), (-0.08, 0.25, 0), (0.08, 0.25, 0), (0.09, 0.215, 0)], 0.008, "metal", CHROME, 6)
        for x in (-0.13, 0.13):
            p.box((0.04, 0.05, 0.010), (x, 0.165, 0.102), "metal", CHROME, 0.003, cut=0)
    for k, cc in enumerate(["#e8e2d2", "#2f5f8a", "#3f6a4a"]):
        x = 0.10 + k * 0.17
        p.cyl(0.075, 0.17, (x, t[1] + 0.085, 0.03), "metal", "#a4a8ad", 14, 0.004)
        p.cyl(0.076, 0.07, (x, t[1] + 0.075, 0.03), "satin", cc, 14, 0)
        p.tube([(x - 0.074, t[1] + 0.13, 0.03), (x, t[1] + 0.215, 0.05), (x + 0.074, t[1] + 0.13, 0.03)], 0.0025, "metal", STEEL, 4, smooth=3)
    cb.carton(p, -0.24, t[2], 0.0, (0.40, 0.22, 0.32), -3)
    with p.at((0.24, t[2], 0.0), (0, 6, 0)):                      # Christmas in a tub
        p.box((0.42, 0.24, 0.30), (0, 0.12, 0), "satin", "#2f6a4a", 0.018, seg=2)
        p.box((0.44, 0.035, 0.32), (0, 0.250, 0), "satin", "#a8302a", 0.010)
    for k, cc in enumerate(["#d2561f", "#efe9da", "#5f8a9a", "#e3b04a", "#1c1c1e"]):
        hh = 0.16 + 0.03 * (k % 3)
        p.cyl(0.036, hh, (-0.42 + k * 0.095, t[3] + hh / 2, 0.05), "satin", cc, 10, 0.010)
        p.cyl(0.016, 0.03, (-0.42 + k * 0.095, t[3] + hh + 0.014, 0.05), "satin", DARK, 8, 0.004)
    p.ball(0.115, (0.17, t[3] + 0.115, 0.0), "satin", "#b5562a", 14, 9)
    for k in range(4):
        p.tube([(0.39 + 0.085 * math.cos(TAU * i / 14), t[3] + 0.014 + k * 0.022, 0.085 * math.sin(TAU * i / 14)) for i in range(14)], 0.011, "satin", "#d9632a", 5, closed=True)


# ================================================================ office, hall, garage

@piece(wall=True)
def filing_cabinet(p):
    """Four drawers: 0.45 x 0.6 x 1.3."""
    w, h, d = 0.45, 1.30, 0.60
    c = "#8f8b7c"
    p.box((w, h, d - 0.02), (0, h / 2, -0.01), "satin", c, 0.006, skip="-z")
    f = d / 2 - 0.020
    for k in range(4):
        y = 0.19 + k * 0.310
        p.box((w - 0.030, 0.295, 0.020), (0, y, f + 0.010), "satin", "#9a9686", 0.005, skip="-z")
        p.box((0.12, 0.022, 0.026), (0, y + 0.045, f + 0.030), "metal", CHROME, 0.007, cut=0)
        p.box((0.085, 0.045, 0.005), (0, y + 0.100, f + 0.021), "metal", STEEL, 0.001, cut=0)
        p.box((0.070, 0.032, 0.004), (0, y + 0.100, f + 0.0235), "paint", "#f0ece0", 0, cut=0)
    cb.carton(p, -0.02, h, -0.03, (0.32, 0.20, 0.38), 5, False, "#b8956a")
    p.cyl(0.009, 0.006, (w / 2 - 0.045, h - 0.050, f + 0.022), "metal", CHROME, 8, 0.001, rot=(90, 0, 0))


@piece(wall=True)
def gun_safe(p):
    """0.75 x 0.6 x 1.5."""
    w, h, d = 0.75, 1.50, 0.60
    c = "#2a2f2c"
    f = d / 2 - 0.045
    p.box((w, h - 0.03, d - 0.045), (0, 0.03 + (h - 0.03) / 2, -0.0225), "satin", c, 0.014, seg=2, skip="-z")
    p.box((w - 0.06, 0.03, d - 0.10), (0, 0.015, -0.02), "paint", "#101211", 0, skip="-y")
    p.box((w - 0.08, h - 0.13, 0.042), (0, 0.03 + (h - 0.03) / 2, f + 0.021), "satin", c, 0.012, seg=2)
    p.box((w - 0.068, h - 0.118, 0.004), (0, 0.03 + (h - 0.03) / 2, f + 0.003), "metal", CHROME, 0, cut=0)
    z = f + 0.0425
    W, H, cy = w - 0.18, h - 0.26, 0.03 + (h - 0.03) / 2
    for s in (-1, 1):
        p.box((0.005, H, 0.0012), (s * W / 2, cy, z), "metal", BRASS, 0, cut=0, skip="-z")
        p.box((W, 0.005, 0.0012), (0, cy + s * H / 2, z), "metal", BRASS, 0, cut=0, skip="-z")
    x = 0.13
    p.cyl(0.055, 0.020, (x, 1.02, z + 0.010), "metal", CHROME, 20, 0.006, rot=(90, 0, 0))
    p.pic("dial", 0.094, 0.094, (x, 1.02, z + 0.0206))
    p.cyl(0.022, 0.022, (x, 1.02, z + 0.031), "satin", BLACK, 12, 0.005, rot=(90, 0, 0))
    p.cyl(0.028, 0.034, (x, 0.81, z + 0.017), "metal", CHROME, 14, 0.005, rot=(90, 0, 0))
    for k in range(3):
        a = TAU * k / 3 + math.pi / 2
        q = (x + 0.088 * math.cos(a), 0.81 + 0.088 * math.sin(a), z + 0.036)
        p.tube([(x, 0.81, z + 0.030), q], [0.009, 0.007], "metal", CHROME, 7)
        p.ball(0.014, q, "metal", CHROME, 8, 6)
    for y in (0.30, 1.22):
        p.cyl(0.016, 0.12, (-w / 2 + 0.035, y, f + 0.022), "metal", CHROME, 10, 0.004)


@piece(wall=True)
def bench_foyer(p):
    """0.95 x 0.4 x 0.45: a lift-up seat, a cushion, shoes."""
    w, d = 0.95, 0.40
    p.box((w - 0.03, 0.34, d - 0.03), (0, 0.23, -0.005), W1, 0.96, 0.004, grain=0, skip="-z")
    p.box((w, 0.028, d), (0, 0.411, 0), W1, None, 0.008, grain=0)
    p.box((w - 0.01, 0.06, d - 0.01), (0, 0.03, 0), W1, 0.94, 0.008, grain=0)
    for k in range(2):
        cb.shaker(p, (k - 0.5) * (w - 0.06) / 2, 0.235, d / 2 - 0.021, (w - 0.07) / 2, 0.30, W1, None, 0.05)
    p.puff((w - 0.05, 0.055, d - 0.05), (0, 0.448, 0), "fab2", None, 0.026, 0.008, div=4)


@piece()
def coat_rack(p):
    """A hall tree with coats on it. 0.4 square, 1.75 tall."""
    for k in range(4):
        a = TAU * k / 4 + TAU / 8
        p.tube([(0.015 * math.cos(a), 0.26, 0.015 * math.sin(a)), (0.12 * math.cos(a), 0.17, 0.12 * math.sin(a)), (0.205 * math.cos(a), 0.012, 0.205 * math.sin(a))], [0.016, 0.014, 0.012], W1, None, 7, smooth=2)
        p.tube([(0, 1.60, 0), (0.085 * math.cos(a), 1.575, 0.085 * math.sin(a)), (0.135 * math.cos(a), 1.66, 0.135 * math.sin(a))], [0.011, 0.010, 0.012], W1, None, 6, smooth=2)
    p.lathe([(0.020, 0.10), (0.026, 0.28), (0.018, 0.34), (0.022, 0.90), (0.030, 0.94), (0.020, 0.99), (0.018, 1.56), (0.030, 1.62), (0.022, 1.68), (0.026, 1.73), (0, 1.76)], (0, 0, 0), W1, None, 12)
    cb.coat(p, 0.0, 1.62, 0.025, "satin", "#3a4660", 0.80, 0.42, 0)
    cb.coat(p, 0.0, 1.60, -0.025, "weave", "#8a6b3f", 0.74, 0.40, 180)
    with p.at((0.10, 1.66, 0.09), (12, 40, 8)):
        p.lathe([(0.088, 0.0), (0.092, 0.03), (0.072, 0.075), (0.036, 0.10), (0, 0.105)], (0, 0, 0), "satin", "#8d2f28", 12, sharp=70)
        p.prism([(-0.075, 0), (0.075, 0), (0.06, 0.055), (0.0, 0.075), (-0.06, 0.055)], 0.006, (0, 0.004, 0.07), "satin", "#8d2f28", 0.002, rot=(90, 0, 0))


@piece()
def car(p):
    """A mid-'90s sedan, nose toward +z. 1.78 x 4.7 x 1.42."""
    hw = 0.88
    arch = lambda c, r: [(c + r * math.cos(math.pi - math.pi * k / 8), 0.30 + r * 0.98 * math.sin(math.pi * k / 8)) for k in range(9)]   # noqa: E731
    side = [(-2.27, 0.30)] + arch(-1.42, 0.375) + arch(1.42, 0.375) + [(2.24, 0.30), (2.31, 0.44), (2.29, 0.62), (2.18, 0.71), (0.98, 0.90), (-1.42, 0.93), (-2.22, 0.88), (-2.32, 0.74), (-2.31, 0.44)]
    p.prism(side, 2 * hw, (0, 0, 0), "car", None, 0.045, rot=(0, -90, 0), sharp=38)
    # Cabin: dark glass, painted roof and pillars.
    gl, y0, y1 = "#11161a", 0.90, 1.385
    a, b = (-0.79, 0.79, -1.62, 1.02, y0), (-0.60, 0.60, -0.98, 0.22, y1)
    p.frustum(a, b, "satin", gl)
    p.puff((1.24, 0.060, 1.28), (0, y1 + 0.010, -0.38), "car", None, 0.028, 0.012, div=3)
    for s in (-1, 1):
        c = lambda z0, z1, q0=0.0, q1=0.0: ((s * (0.79 + q0), y0 - 0.01, z0), (s * (0.605 + q1), y1, z1))      # noqa: E731
        for z0, z1, wd in ((1.03, 0.225, 0.055), (-0.30, -0.335, 0.060), (-1.55, -0.95, 0.095)):
            q = c(z0, z1)
            p.beam(q[0], q[1], wd, 0.030, "car", None, 0.006, roll=64)
        p.box((0.020, 0.022, 2.50), (s * 0.795, 0.905, -0.30), "satin", DARK, 0.004, cut=0)
        x = s * (hw + 0.0005)
        for z in (0.92, -0.32, -1.34):                           # door cuts
            p.box((0.003, 0.52, 0.007), (x, 0.63, z), "paint", "#0d0d0e", 0, cut=0)
        p.box((0.020, 0.045, 4.05 - 1.55), (x, 0.52, -0.02), "satin", "#232427", 0.006)          # the rubbing strip
        for z in (-0.16, -1.18):
            p.box((0.018, 0.030, 0.13), (x + s * 0.004, 0.80, z), "car", 0.8, 0.007, cut=0)
        p.box((0.15, 0.10, 0.09), (s * (hw + 0.035), 0.955, 0.80), "car", None, 0.022, seg=2)
        for z in (-1.42, 1.42):                                  # wheels
            with p.at((s * (hw - 0.095), 0.315, z), (0, 0, -90 * s)):
                p.lathe([(0, -0.09), (0.26, -0.09), (0.302, -0.070), (0.315, -0.03), (0.315, 0.055), (0.295, 0.085), (0.215, 0.090), (0.205, 0.070), (0, 0.062)], (0, 0, 0), "paint", "#141416", 20)
                p.lathe([(0.206, 0.066), (0.196, 0.088), (0.150, 0.078), (0.060, 0.094), (0, 0.098)], (0, 0, 0), "metal", "#b4b8bc", 20)
                for k in range(7):
                    q = TAU * k / 7
                    p.box((0.075, 0.004, 0.032), (0.128 * math.cos(q), 0.0825, 0.128 * math.sin(q)), "paint", "#232427", 0, rot=(0, -math.degrees(q), 0), cut=0)
            p.box((0.20, 0.36, 0.74), (s * (hw - 0.21), 0.47, z), "paint", "#0b0b0c", 0, cut=0)
        # Lamps.
        p.box((0.40, 0.125, 0.07), (s * 0.60, 0.640, 2.265), "satin", "#d9dde0", 0.020, seg=2, rot=(-10, s * 9, 0))
        p.box((0.13, 0.115, 0.07), (s * 0.835, 0.638, 2.205), "satin", "#c9782a", 0.018, seg=2, rot=(-10, s * 34, 0))
        p.box((0.42, 0.145, 0.06), (s * 0.61, 0.765, -2.275), "satin", "#8b1f1a", 0.016, seg=2, rot=(0, s * -5, 0))
        p.box((0.15, 0.060, 0.064), (s * 0.55, 0.735, -2.280), "satin", "#d9d2c6", 0.008, cut=0)
    p.box((0.62, 0.085, 0.05), (0, 0.645, 2.285), "satin", "#17181a", 0.010)
    for k in range(3):
        p.box((0.60, 0.007, 0.055), (0, 0.620 + k * 0.025, 2.288), "metal", CHROME, 0.002, cut=0)
    for z, s in ((2.30, 1), (-2.31, -1)):
        p.box((1.74, 0.19, 0.11), (0, 0.465, z), "car", 0.94, 0.045, seg=2)
        p.box((1.70, 0.030, 0.118), (0, 0.475, z), "satin", "#232427", 0.006, cut=0.6)
    p.box((1.30, 0.07, 0.05), (0, 0.375, 2.325), "paint", "#121214", 0.006)
    p.pic("plate", 0.305, 0.152, (0, 0.655, -2.3165), (0, 180, 0))
    p.pic("plate", 0.305, 0.152, (0, 0.475, 2.3605))
    p.box((1.50, 0.16, 4.2), (0, 0.27, 0), "paint", "#101011", 0)
    p.box((0.007, 0.004, 1.02), (-0.70, 0.858, 1.58), "paint", "#0d0d0e", 0, rot=(9, 0, 0), cut=0)
    p.box((0.007, 0.004, 1.02), (0.70, 0.858, 1.58), "paint", "#0d0d0e", 0, rot=(9, 0, 0), cut=0)
    for x in (-0.36, 0.20):                                      # wipers
        p.beam((x, 0.925, 1.02), (x + 0.36, 0.975, 0.965), 0.012, 0.010, "satin", DARK, 0.002)
    p.cyl(0.028, 0.10, (0.52, 0.27, -2.31), "metal", STEEL, 10, 0, rot=(90, 0, 0))
    p.tube([(0.58, 0.88, -1.95), (0.58, 1.55, -2.05)], 0.0025, "satin", DARK, 4)


@piece(wall=True)
def workbench(p):
    cb.workbench(p)


@piece()
def tool_chest(p):
    cb.tool_chest(p)


@piece()
def water_heater(p):
    cb.water_heater(p)


@piece()
def mower(p):
    """A push mower with its bag, the handle stood up at the back. 0.55 x 0.9."""
    c = "#a8241c"
    p.prism([(-0.25, -0.24), (0.25, -0.24), (0.27, -0.05), (0.22, 0.26), (0.0, 0.31), (-0.22, 0.26), (-0.27, -0.05)], 0.15, (0, 0.175, 0.10), "satin", c, 0.022, rot=(90, 0, 0))
    p.cyl(0.155, 0.11, (0, 0.305, 0.10), "satin", "#26282b", 18, 0.012)
    p.box((0.21, 0.09, 0.17), (0.02, 0.395, 0.11), "satin", "#33363a", 0.016, seg=2)
    p.cyl(0.115, 0.05, (0, 0.44, 0.10), "satin", "#1c1d1f", 16, 0.010)
    p.box((0.06, 0.04, 0.05), (-0.13, 0.385, 0.19), "metal", STEEL, 0.008, cut=0)
    p.cyl(0.020, 0.028, (0.10, 0.45, 0.16), "satin", "#1c1d1f", 9, 0.004)
    for sx in (-1, 1):
        for z, r in ((0.33, 0.092), (-0.17, 0.105)):
            with p.at((sx * 0.265, r, z), (0, 0, -90 * sx)):
                p.cyl(r, 0.045, (0, 0, 0), "paint", "#17181a", 16, 0.010)
                p.cyl(r * 0.60, 0.050, (0, 0, 0), "satin", "#d8d6ce", 12, 0.004)
        p.tube([(sx * 0.215, 0.19, -0.14), (sx * 0.205, 0.58, -0.29), (sx * 0.200, 0.96, -0.405)], 0.011, "satin", "#3a3d40", 7)
    p.tube([(-0.200, 0.96, -0.405), (-0.17, 1.00, -0.417), (0.17, 1.00, -0.417), (0.200, 0.96, -0.405)], 0.013, "satin", DARK, 7, smooth=2)
    p.tube([(-0.195, 0.91, -0.375), (0.195, 0.91, -0.375)], 0.005, "metal", STEEL, 5)
    p.puff((0.36, 0.26, 0.26), (0, 0.27, -0.31), "weave", "#3a3d3c", 0.07, 0.012)
    p.box((0.30, 0.04, 0.10), (0, 0.32, -0.12), "satin", DARK, 0.008, cut=0)


@piece(wall=True)
def chest_freezer(p):
    """1.1 x 0.65 x 0.85."""
    c = "#e9e7df"
    p.box((1.10, 0.74, 0.64), (0, 0.41, 0), "satin", c, 0.014, seg=2)
    p.box((1.04, 0.045, 0.58), (0, 0.0225, 0), "paint", "#1c1c1c", 0, skip="-y")
    p.box((1.11, 0.072, 0.65), (0, 0.816, 0), "satin", c, 0.018, seg=2)
    p.box((1.09, 0.008, 0.635), (0, 0.779, 0), "paint", "#8d8a82", 0, cut=0)
    p.box((0.20, 0.026, 0.026), (0, 0.800, 0.335), "satin", "#8d9094", 0.008, cut=0)
    p.box((0.13, 0.020, 0.003), (-0.42, 0.72, 0.3215), "metal", CHROME, 0, cut=0)
    p.box((0.007, 0.007, 0.004), (0.46, 0.115, 0.3215), "satin", "#c23a2e", 0, cut=0)
    cb.carton(p, -0.30, 0.852, -0.05, (0.36, 0.24, 0.32), 8)
    p.box((0.30, 0.06, 0.22), (0.24, 0.882, 0.02), "satin", "#2f5f8a", 0.006, rot=(0, -12, 0))


def _box(p, size, col, open_top):
    cb.carton(p, 0, 0, 0, size, 0, not open_top, col)
    if open_top:
        w, h, d = size
        for s in (-1, 1):
            p.box((w, 0.004, 0.13), (0, h + 0.030, s * (d / 2 + 0.050)), "paint", col, 0, rot=(s * 28, 0, 0), cut=0)
        p.box((w - 0.02, 0.003, d - 0.02), (0, h + 0.0015, 0), "paint", "#4a3a28", 0, cut=0)
        p.puff((w * 0.7, 0.09, d * 0.6), (0, h + 0.010, 0), "weave", "#8a9a9a", 0.04, 0.01, rot=(0, 14, 4))


also("carton_a")(_box, (0.50, 0.38, 0.42), "#a98258", False)
also("carton_b")(_box, (0.50, 0.38, 0.42), "#b8956a", False)
also("carton_c")(_box, (0.50, 0.36, 0.42), "#a07a50", True)


# ================================================================ out

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    fk._MATS.clear()
    os.makedirs(OUT, exist_ok=True)
    rows, total = [], 0
    for name, fn, kw in PIECES:
        if ONLY and name not in ONLY:
            continue
        p = Piece(name, **kw)
        fn(p)
        ob, tris, lo, hi = p.finish()
        total += tris
        print("  %-18s %5d tris  %.2f x %.2f x %.2f  %s" % (name, tris, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, " ".join(sorted({m.name for m in ob.data.materials}))))
        rows.append((name, [round(v, 3) for v in (*lo, *(hi - lo))]))
    print("%d pieces, %d tris" % (len(rows), total))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "house_furniture.glb" if not ONLY else "only.glb"), export_format="GLB", export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True, export_tangents=False,
                              export_animations=False, export_skins=False, export_morph=False)
    if ONLY:
        return
    with open(os.path.join(ROOT, "scripts", "levels", "gen", "house_pieces.gd"), "w") as f:
        f.write("class_name HousePieces\n## Written by tools/blender/house_furniture_build.py: don't edit by hand.\n"
                "## Each piece's bounds (its colliders are the plain Furniture's).\n\nconst PIECES := {\n")
        for name, b in rows:
            f.write('\t"%s": AABB(Vector3(%g, %g, %g), Vector3(%g, %g, %g)),\n' % (name, *b))
        f.write("}\n")


if __name__ == "__main__":
    main()
