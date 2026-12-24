"""Builds the cabin's furniture (the home base): about seventy pieces in one glb.

Usage:  python3 tools/blender/cabin_furniture_build.py <repo_root> [--only=name,...]
Writes  assets/furniture/cabin/cabin_furniture.glb   one node per piece
        scripts/levels/cabin_pieces.gd               each piece's colliders and size

The shapes and the finishing (chamfers, normals, occlusion) are in furniture_kit.py.
Every piece is its own function below, in metres, in the game's axes: x along the wall
it stands against, y up, its back toward -z, the origin on the floor in the middle.
"""
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from furniture_kit import (BLACK, BRASS, CHROME, CREAM, GREEN, IRON, OLIVE, PIECES, STEEL, TAU, Piece, piece)  # noqa: E402

ARGS = [a for a in sys.argv[1:] if not a.startswith("--")]
ROOT = os.path.abspath(ARGS[0] if ARGS else ".")
ONLY = next((set(a.split("=", 1)[1].split(",")) for a in sys.argv[1:] if a.startswith("--only=")), None)
OUT = os.path.join(ROOT, "assets", "furniture", "cabin")
WAL, OAK, PINE = "wood_walnut", "wood_oak", "wood_pine"


# ================================================================ bits used all over

def knob(p, x, y, z, col=BRASS, r=0.013):
    p.lathe([(0.006, 0), (0.006, 0.012), (r, 0.016), (r, 0.024), (r * 0.6, 0.03), (0, 0.031)], (x, y, z), "metal", col, 8, rot=(90, 0, 0))


def pull(p, x, y, z, w=0.1, col=STEEL, up=False):
    """A bar handle standing off the face."""
    a, b = ((0, -w / 2, 0), (0, w / 2, 0)) if up else ((-w / 2, 0, 0), (w / 2, 0, 0))
    with p.at((x, y, z)):
        p.tube([a, (a[0], a[1], 0.028), (b[0], b[1], 0.028), b], 0.0055, "metal", col, 6)


def shaker(p, x, y, z, w, h, mat, col=None, rail=0.055, t=0.02, handle=None, cut=0.42):
    """A frame-and-panel door or drawer front, centred at (x, y), its back on z.
    cut: how finely the panel is divided (its shading; paint shows it more than wood)."""
    c = z + t / 2
    for s in (-1, 1):
        p.box((rail, h, t), (x + s * (w - rail) / 2, y, c), mat, col, 0.003, grain=1, cut=0, skip="-z")
        p.box((w - 2 * rail, rail, t), (x, y + s * (h - rail) / 2, c), mat, col, 0.003, grain=0, cut=0, skip="-z")
    p.box((w - 2 * rail, h - 2 * rail, t * 0.4), (x, y, z + t * 0.2), mat, col, 0, grain=1 if h > w else 0, skip="-z", cut=cut)
    if handle:
        knob(p, x + handle[0], y + handle[1], z + t, handle[2] if len(handle) > 2 else BRASS)


def drawer(p, x, y, z, w, h, mat, col=None, t=0.02, handle="knob", hcol=BRASS):
    p.box((w, h, t), (x, y, z + t / 2), mat, col, 0.005, grain=0, cut=0.5, skip="-z")
    if handle == "knob":
        for s in ((-1, 1) if w > 0.45 else (0,)):
            knob(p, x + s * w * 0.28, y, z + t, hcol)
    elif handle == "pull":
        pull(p, x, y, z + t, min(0.14, w * 0.4), hcol)


def turned_leg(p, x, z, h, mat, col=None, r=0.03):
    p.lathe([(r * 0.62, 0), (r * 0.8, h * 0.06), (r * 0.55, h * 0.12), (r * 0.7, h * 0.3), (r, h * 0.62), (r * 0.7, h * 0.72), (r * 0.95, h * 0.76),
             (r * 0.95, h * 0.82), (r * 0.8, h * 0.84), (r * 0.8, h)], (x, 0, z), mat, col, 10)


def book(p, x, y, z, w, h, d, col, rot=(0, 0, 0)):
    """One book, spine toward +z (or lying flat when turned)."""
    p.box((w, h, d), (x, y, z), "satin", col, 0.0025, rot=rot, cut=0, vary=0.05)


BOOKS = ["#5a241f", "#23384a", "#2f4536", "#8a6b35", "#3a302a", "#a5987c", "#6b4a2c", "#443a55", "#7b7466", "#26303a", "#84402c", "#c2b48f"]


def book_row(p, x0, x1, y, z, hmax=0.25, d=0.17):
    """Books standing in a row, a few leaning, some gaps."""
    x = x0
    while x < x1 - 0.03:
        w = p.r.uniform(0.018, 0.046)
        if x + w > x1:
            break
        h = hmax * p.r.uniform(0.72, 0.98)
        c = p.r.choice(BOOKS)
        lean = p.r.uniform(6, 11) if p.r.random() < 0.08 else 0
        book(p, x + w / 2 + (0.02 if lean else 0), y + h / 2, z, w, h, d * p.r.uniform(0.88, 1.0), c, (0, 0, lean))
        if w > 0.028 and not lean:
            for k in (0.18, 0.80):
                p.box((w * 0.9, 0.006, 0.002), (x + w / 2, y + h * k, z + d / 2 + 0.0005), "satin", "#c9ae6b", 0, cut=0, skip="-z")
        x += w + (0.032 if lean else 0.0015)


def mug(p, x, y, z, col=CREAM, rot=0.0):
    with p.at((x, y, z), (0, rot, 0)):
        p.lathe([(0.0, 0.002), (0.036, 0), (0.040, 0.01), (0.040, 0.092), (0.036, 0.092), (0.035, 0.075), (0, 0.074)], (0, 0, 0), "satin", col, 12)
        p.tube([(0.038, 0.075, 0), (0.066, 0.07, 0), (0.066, 0.032, 0), (0.038, 0.024, 0)], 0.006, "satin", col, 6, smooth=2)


def candle(p, x, y, z, h=0.12, r=0.022):
    p.cyl(r, h, (x, y + h / 2, z), "satin", "#e9dfc6", 10, 0.004)
    p.ball(0.006, (x, y + h + 0.012, z), "glow", "#ffb45a", 6, 4, sy=2.0)


def ammo_can(p, x, y, z, rot=0.0, scale=1.0, col=OLIVE, label=True):
    with p.at((x, y, z), (0, rot, 0), scale):
        p.box((0.28, 0.165, 0.145), (0, 0.0825, 0), "satin", col, 0.006)
        p.box((0.29, 0.022, 0.155), (0, 0.176, 0), "satin", col, 0.005, cut=0)
        p.tube([(-0.07, 0.187, 0), (-0.06, 0.207, 0), (0.06, 0.207, 0), (0.07, 0.187, 0)], 0.005, "metal", IRON, 6)
        p.box((0.012, 0.07, 0.05), (0.146, 0.14, 0), "metal", IRON, 0.003, cut=0)
        if label:
            p.pic("ammo", 0.21, 0.105, (0, 0.085, 0.0735))


def carton(p, x, y, z, size, rot=0.0, tape=True, col="#a98258"):
    with p.at((x, y, z), (0, rot, 0)):
        w, h, d = size
        p.box(size, (0, h / 2, 0), "paint", col, 0.004, skip="-y")
        if tape:
            p.box((0.05, 0.001, d + 0.002), (0, h + 0.0006, 0), "satin", "#c8a878", 0, cut=0, skip="-y")
            p.box((0.05, 0.07, 0.001), (0, h - 0.035, d / 2 + 0.0006), "satin", "#c8a878", 0, cut=0, skip="-z")


def crate(p, x, y, z, size=(0.62, 0.3, 0.36), rot=0.0, label=True):
    """A wooden ammunition crate with rope handles."""
    w, h, d = size
    with p.at((x, y, z), (0, rot, 0)):
        p.box((w, h, d), (0, h / 2, 0), PINE, "#cdb890", 0.004)
        for s in (-1, 1):
            p.box((0.06, h + 0.012, d + 0.016), (s * (w / 2 - 0.05), h / 2, 0), PINE, "#b59a6c", 0.004, grain=1)
            p.tube([(s * w / 2, h * 0.62, -0.07), (s * (w / 2 + 0.03), h * 0.48, -0.03), (s * (w / 2 + 0.03), h * 0.48, 0.03), (s * w / 2, h * 0.62, 0.07)],
                   0.008, "weave", "#b09a6c", 6, smooth=2)
        p.box((w, 0.004, d * 0.98), (0, h * 0.8, 0), "paint", "#4a3a28", 0, cut=0)
        if label:
            p.pic("crate", w * 0.6, h * 0.62, (0, h * 0.42, d / 2 + 0.0015))


def framed(p, pic, w, h, at, frame=WAL, col=None, rail=0.035, mat=0.03, rot=(0, 0, 0)):
    """A picture on the wall: frame, mount and print, its back on z = 0 of `at`."""
    with p.at(at, rot):
        W, H = w + 2 * mat, h + 2 * mat
        for s in (-1, 1):
            p.box((rail, H + 2 * rail, 0.024), (s * (W + rail) / 2, 0, 0.012), frame, col, 0.005, grain=1, cut=0, skip="-z")
            p.box((W, rail, 0.024), (0, s * (H + rail) / 2, 0.012), frame, col, 0.005, grain=0, cut=0, skip="-z")
        p.box((W, H, 0.008), (0, 0, 0.004), "paint", "#e9e4d6", 0, cut=0, skip="-z")
        p.pic(pic, w, h, (0, 0, 0.0092))


def split_log(p, x, y, z, r, ln, rot=(0, 0, 0), n=8, char=False):
    p.cyl(r, ln, (x, y, z), "bark", "#8c8078" if char else None, n, 0, rot=rot, ends="ends")


def coat(p, x, y, z, mat, col=None, ln=0.78, w=0.44, rot=0.0, collar=True):
    """A jacket hanging on a peg, its back to the wall."""
    with p.at((x, y, z), (0, rot, 0)):
        prof = [(0.035, 0.0), (0.10, -0.03), (0.175, -0.075), (0.200, -0.14), (0.190, -0.32), (0.195, -0.55), (0.215, -ln)]
        k = w / 0.44
        p.lathe([(0.0, -ln)] + [(r * k, yy) for r, yy in reversed(prof)] + [(0.0, 0.005)], (0, 0, 0.085), mat, col, 14, sharp=75, squash=0.38)
        for s in (-1, 1):
            p.tube([(s * 0.13 * k, -0.075, 0.09), (s * 0.215 * k, -0.17, 0.10), (s * 0.235 * k, -0.40, 0.115), (s * 0.225 * k, -0.66, 0.125)],
                   [0.055, 0.060, 0.052, 0.046], mat, col, 9, smooth=2)
        p.box((0.010, ln - 0.10, 0.006), (0, -ln / 2 - 0.03, 0.166), "satin", "#3a332c", 0, cut=0, skip="-z")
        if collar:
            p.tube([(-0.07, -0.02, 0.05), (-0.075, -0.045, 0.13), (0, -0.09, 0.158), (0.075, -0.045, 0.13), (0.07, -0.02, 0.05)], 0.022, mat, col, 7, smooth=2)


def boot(p, x, z, rot=0.0, col="#4b3324"):
    with p.at((x, 0, z), (0, rot, 0)):
        p.box((0.10, 0.028, 0.30), (0, 0.014, 0), "paint", "#1d1a18", 0.010, cut=0)
        p.puff((0.095, 0.10, 0.28), (0, 0.075, 0.005), "leather", col, 0.045, 0.0, seg=2)
        p.lathe([(0.044, 0.09), (0.047, 0.17), (0.052, 0.27), (0.045, 0.27), (0.0, 0.24)], (0, 0, -0.07), "leather", col, 10, sharp=60)


def lamp_shade(p, r0, r1, h, y, col="#ffe2b0", n=20):
    """An open drum or cone shade, lit from inside."""
    p.lathe([(r0, y), (r1, y + h)], (0, 0, 0), "shade", col, n, sharp=180, vary=0)
    p.lathe([(r1 - 0.004, y + h), (r0 - 0.004, y)], (0, 0, 0), "shade", "#fff0d0", n, sharp=180, vary=0)
    for r, yy in ((r0, y), (r1, y + h)):
        p.tube([(r * math.cos(TAU * k / n), yy, r * math.sin(TAU * k / n)) for k in range(n)], 0.004, "satin", "#6e5a3c", 5, closed=True)


# ================================================================ living room

def _sofa(p, mat, col, w, d, seats, pillows=(), throw=None, feet=WAL, nails=False, h=0.86):
    p.box((w - 0.08, 0.17, d - 0.10), (0, 0.205, -0.01), mat, col, 0.012, grain=0)
    for x in (-1, 1):
        for z in (-1, 1):
            p.lathe([(0.020, 0), (0.032, 0.02), (0.026, 0.05), (0.036, 0.125)], (x * (w / 2 - 0.10), 0, z * (d / 2 - 0.10)), feet, None, 10)
    aw = 0.23
    for s in (-1, 1):
        ax = s * (w / 2 - aw / 2)
        p.puff((aw - 0.03, 0.42, d - 0.05), (ax, 0.33, 0), mat, col, 0.035, 0.006)
        p.puff((aw + 0.03, 0.17, d - 0.01), (ax, 0.575, 0), mat, col, 0.082, 0.0, seg=3)
        if nails:
            for k in range(9):
                p.ball(0.0085, (ax - 0.075 + 0.15 * (k / 8.0), 0.505 - 0.0, d / 2 - 0.022), "metal", BRASS, 6, 3)
            for k in range(7):
                for q in (-1, 1):
                    p.ball(0.0085, (ax + q * 0.082, 0.17 + k * 0.052, d / 2 - 0.024), "metal", BRASS, 6, 3)
    p.puff((w - 2 * aw + 0.06, h - 0.22, 0.22), (0, (h + 0.18) / 2, -d / 2 + 0.13), mat, col, 0.09, 0.0, rot=(-6, 0, 0))
    iw = (w - 2 * aw - 0.01) / seats
    for i in range(seats):
        x = -(w - 2 * aw) / 2 + 0.005 + iw * (i + 0.5)
        p.puff((iw - 0.012, 0.17, d - 0.30), (x, 0.375, 0.115), mat, col, 0.05, 0.022, sag=0.012)
        p.puff((iw - 0.016, 0.44, 0.19), (x, 0.655, -d / 2 + 0.315), mat, col, 0.075, 0.028, rot=(-13, 0, 0))
    for (x, pm, pc, tilt) in pillows:
        q = 0.44 if seats > 1 else 0.38
        p.puff((q, q, 0.15), (x, 0.445 + q / 2, -d / 2 + 0.46), pm, pc, 0.07, 0.03, rot=(-20, tilt * 0.6, tilt), seg=2)
    if throw:
        side, tm, tc = throw
        x = side * (w / 2 - aw / 2)
        for (sz, at, rot) in [((aw + 0.055, 0.018, 0.42), (x, 0.666, 0.10), (0, 0, 0)), ((0.018, 0.36, 0.42), (x + side * (aw / 2 + 0.024), 0.50, 0.10), (0, 0, 0)),
                              ((0.018, 0.20, 0.42), (x - side * (aw / 2 + 0.022), 0.575, 0.10), (0, 0, 0))]:
            p.box(sz, at, tm, tc, 0.008, rot, grain=2)
        for k in range(14):
            p.box((0.006, 0.05, 0.010), (x + side * (aw / 2 + 0.024), 0.300, -0.095 + k * 0.030), tm, tc, 0, cut=0)
    p.solid((w, 0.46, d), (0, 0.23, 0), "upholstery")
    p.solid((w, h - 0.46, 0.30), (0, 0.46 + (h - 0.46) / 2, -d / 2 + 0.15), "upholstery")
    for s in (-1, 1):
        p.solid((aw, 0.20, d), (s * (w / 2 - aw / 2), 0.56, 0), "upholstery")


@piece()
def sofa_leather(p):
    _sofa(p, "leather", None, 2.15, 0.95, 3, pillows=[(-0.66, "plaid_red", None, 8), (0.64, "weave", "#d8c9a4", -10)], throw=(1, "weave", "#7d4334"), nails=True)


@piece()
def armchair_leather(p):
    _sofa(p, "leather", None, 0.96, 0.92, 1, pillows=[(0.0, "plaid_red", None, 6)], nails=True, h=0.94)


@piece()
def ottoman(p):
    p.puff((0.62, 0.24, 0.48), (0, 0.29, 0), "leather", None, 0.05, 0.025)
    p.box((0.58, 0.07, 0.44), (0, 0.165, 0), "leather", 0.85, 0.01)
    for x in (-1, 1):
        for z in (-1, 1):
            p.lathe([(0.018, 0), (0.030, 0.02), (0.024, 0.06), (0.032, 0.135)], (x * 0.24, 0, z * 0.17), WAL, None, 10)
    p.solid((0.62, 0.42, 0.48), (0, 0.21, 0), "upholstery")


@piece()
def coffee_table(p):
    """A live-edge walnut slab on iron legs, with what people leave on one."""
    n, W, D = 26, 1.28, 0.66
    pts = []
    for i in range(n):                                # an oblong with wandering long edges
        a = TAU * i / n
        c, s = math.cos(a), math.sin(a)
        x = math.copysign(abs(c) ** 0.35, c) * W / 2
        z = math.copysign(abs(s) ** 0.45, s) * D / 2 * (1 + p.r.uniform(-0.07, 0.05))
        pts.append((x, z))
    p.prism(pts, 0.062, (0, 0.405, 0), WAL, "#ffffff", 0.012, rot=(90, 0, 0), grain=0)
    p.prism([(x * 1.012, z * 1.02) for x, z in pts], 0.034, (0, 0.392, 0), "bark", "#9d8a78", 0.008, rot=(90, 0, 0))
    for s in (-1, 1):
        with p.at((s * 0.44, 0, 0)):
            p.box((0.06, 0.012, 0.50), (0, 0.006, 0), "metal", IRON, 0.003, cut=0)
            p.box((0.06, 0.012, 0.50), (0, 0.367, 0), "metal", IRON, 0.003, cut=0)
            for z in (-1, 1):
                p.beam((0, 0.01, z * 0.235), (0, 0.365, z * 0.19), 0.06, 0.014, "metal", IRON, 0.003)
    y = 0.437
    for k, (c, w, d, r) in enumerate([("#23384a", 0.21, 0.28, 8), ("#84402c", 0.19, 0.26, 3), ("#a5987c", 0.16, 0.23, 14)]):
        p.box((w, 0.030, d), (-0.36, y + 0.015 + k * 0.031, 0.02), "satin", c, 0.003, rot=(0, r, 0), cut=0)
        p.box((w - 0.006, 0.022, d - 0.004), (-0.36 + 0.004, y + 0.015 + k * 0.031, 0.02), "paint", "#e6dcc4", 0, rot=(0, r, 0), cut=0)
    mug(p, 0.05, y, 0.14, "#3d5663", 40)
    p.lathe([(0, 0.004), (0.10, 0), (0.115, 0.008), (0.120, 0.028), (0.114, 0.028), (0.108, 0.012), (0, 0.010)], (0.34, y, -0.06), "metal", IRON, 18)
    for x, z, h in [(0.31, -0.08, 0.13), (0.375, -0.055, 0.09), (0.335, -0.01, 0.06)]:
        candle(p, x, y + 0.010, z, h)
    with p.at((0.10, y, -0.13), (0, -24, 0)):
        p.box((0.21, 0.005, 0.28), (0, 0.0025, 0), "satin", "#e3ded0", 0.001, cut=0)
        p.pic("pines", 0.20, 0.27, (0, 0.0056, 0), (-90, 0, 0))
    p.solid((1.26, 0.44, 0.62), (0, 0.22, 0), "wood")


@piece()
def side_table(p):
    p.cyl(0.27, 0.030, (0, 0.565, 0), OAK, "#d9b98d", 28, 0.007)
    p.lathe([(0.028, 0.16), (0.046, 0.20), (0.028, 0.25), (0.024, 0.36), (0.036, 0.46), (0.030, 0.50), (0.060, 0.55)], (0, 0, 0), OAK, "#c9a476", 14)
    for k in range(3):
        with p.at((0, 0, 0), (0, k * 120 + 30, 0)):
            p.tube([(0.015, 0.20, 0), (0.11, 0.155, 0), (0.20, 0.045, 0), (0.245, 0.016, 0)], [0.024, 0.022, 0.017, 0.014], OAK, "#c9a476", 8, smooth=3)
    p.box((0.16, 0.024, 0.22), (0.10, 0.592, 0.10), "satin", "#2f4536", 0.003, rot=(0, 28, 0), cut=0)
    p.solid((0.44, 0.58, 0.44), (0, 0.29, 0), "wood")


@piece(contact=False)
def lamp_table(p):
    """A stoneware table lamp (the shade is lamp_table__lamp)."""
    p.lathe([(0.0, 0), (0.060, 0), (0.066, 0.012), (0.055, 0.02), (0.082, 0.07), (0.092, 0.12), (0.080, 0.18), (0.045, 0.225), (0.026, 0.245), (0.024, 0.262), (0.0, 0.262)],
            (0, 0, 0), "satin", "#4e6660", 18)
    p.cyl(0.008, 0.10, (0, 0.305, 0), "metal", BRASS, 8, 0)
    p.solid((0.17, 0.27, 0.17), (0, 0.135, 0), "porcelain")


@piece(contact=False, floor=False)
def lamp_table__lamp(p):
    lamp_shade(p, 0.165, 0.115, 0.20, 0.29)


@piece()
def floor_lamp(p):
    """An oak tripod with a drum shade."""
    for k in range(3):
        with p.at((0, 0, 0), (0, k * 120 + 90, 0)):
            p.tube([(0.24, 0.0, 0), (0.03, 1.28, 0)], [0.013, 0.018], OAK, "#b98f5e", 8)
    p.cyl(0.055, 0.035, (0, 1.29, 0), "metal", BRASS, 14, 0.005)
    p.cyl(0.035, 0.02, (0, 0.62, 0), "metal", BRASS, 12, 0.004)
    p.cyl(0.009, 0.14, (0, 1.37, 0), "metal", BRASS, 8, 0)
    p.solid((0.30, 1.35, 0.30), (0, 0.675, 0), "wood")


@piece(contact=False, floor=False)
def floor_lamp__lamp(p):
    lamp_shade(p, 0.22, 0.20, 0.26, 1.36, n=24)


@piece(contact=False)
def rug_lodge(p):
    w, d = 2.3, 3.3
    p.box((w, 0.012, d), (0, 0.006, 0), "rug_lodge", None, 0.004, cut=0.6, skip="-y", vary=0, uv=lambda c, n: (c.x / w + 0.5, 0.5 - c.z / d))
    for s in (-1, 1):
        for k in range(46):
            x = -w / 2 + w * (k + 0.5) / 46
            p.box((0.022, 0.006, 0.075), (x, 0.004, s * (d / 2 + 0.034)), "weave", "#cdbb95", 0, rot=(0, p.r.uniform(-9, 9), 0), cut=0, skip="-y")


@piece(contact=False)
def rug_round(p):
    n, a, b = 40, 1.15, 0.80
    p.prism([(a * math.cos(TAU * i / n), b * math.sin(TAU * i / n)) for i in range(n)], 0.014, (0, 0.007, 0), "rug_braided", None, 0.006, rot=(90, 0, 0),
            uv=lambda c, n_: (c.x / a / 2 + 0.5, c.y / b / 2 + 0.5), vary=0)


@piece(wall=True, ao=0.4)
def fireplace(p):
    """River stone from the hearth to the ceiling, an iron grate, a timber mantel. The
    chimney breast stands 0.55 m out from the wall, the hearth another 0.42."""
    B = -0.50                                         # the wall
    front, W, H, ow, oy0, oy1 = 0.05, 2.0, 2.44, 1.0, 0.16, 0.86
    pal = ["#a89d8e", "#8f8880", "#b7a68e", "#827d79", "#bdb2a0", "#9f8c76", "#8a857f", "#a39078"]

    def rock(w, h, d, at, rot=(0, 0, 0)):
        p.puff((w, h, d), at, "stone", p.r.choice(pal), min(w, h, d) * 0.36, p.r.uniform(0.004, 0.016), rot=rot, seg=1, div=1, vary=0.12)

    mortar = "#5d564d"
    # The core (mortar): either side of the opening, over it, the breast above the mantel.
    for s in (-1, 1):
        p.box(((W - ow) / 2 - 0.02, 1.32, 0.50), (s * (W + ow) / 4, 0.66, B + 0.25), "paint", mortar, 0, cut=0.5)
    p.box((ow + 0.1, 1.32 - oy1, 0.50), (0, (1.32 + oy1) / 2, B + 0.25), "paint", mortar, 0)
    p.box((1.52, H - 1.32, 0.38), (0, (H + 1.32) / 2, B + 0.19), "paint", mortar, 0, cut=0.5)
    for s in (-1, 1):
        p.core(((W - ow) / 2 - 0.02, 1.32, 0.50), (s * (W + ow) / 4, 0.66, B + 0.25))
    p.core((ow + 0.1, 1.32 - oy1, 0.50), (0, (1.32 + oy1) / 2, B + 0.25))
    p.core((1.52, H - 1.32, 0.38), (0, (H + 1.32) / 2, B + 0.19))
    # The firebox: brick, sooted.
    p.box((ow, oy1, 0.03), (0, oy1 / 2, B + 0.10), "paint", "#2a221e", 0, cut=0.2)
    for s in (-1, 1):
        p.box((0.03, oy1, 0.46), (s * (ow / 2 - 0.02), oy1 / 2, B + 0.32), "paint", "#38291f", 0, cut=0.2)
        for k in range(6):
            p.box((0.005, 0.006, 0.44), (s * (ow / 2 - 0.037), oy0 + 0.06 + k * 0.105, B + 0.32), "paint", "#1d1613", 0, cut=0)
    for k in range(6):
        p.box((ow - 0.06, 0.006, 0.004), (0, oy0 + 0.06 + k * 0.105, B + 0.117), "paint", "#171210", 0, cut=0)
    p.box((ow, 0.04, 0.46), (0, oy1 + 0.015, B + 0.32), "paint", "#15100e", 0)
    # The hearth: a stone step.
    p.box((ow, oy0, 0.55), (0, oy0 / 2 - 0.004, B + 0.32), "stone", "#6f665c", 0.004)
    x = -W / 2 - 0.10
    while x < W / 2 + 0.09:
        w = min(p.r.uniform(0.36, 0.58), W / 2 + 0.10 - x)
        if W / 2 + 0.10 - x - w < 0.2:
            w = W / 2 + 0.10 - x
        p.puff((w - 0.012, oy0, 0.44), (x + w / 2, oy0 / 2, front + 0.21), "stone", p.r.choice(pal), 0.022, 0.003, seg=1, div=2, vary=0.1)
        x += w
    # Stones, course by course: the face and the two sides.
    y = 0.0
    while y < H - 0.03:
        h = min(p.r.uniform(0.125, 0.205), H - y)
        if H - y - h < 0.09:
            h = H - y
        upper = y + h / 2 > 1.36
        hw, fz = (0.76, B + 0.38) if upper else (W / 2, front)
        x = -hw
        while x < hw - 0.02:
            w = min(p.r.uniform(0.15, 0.36), hw - x)
            if hw - x - w < 0.10:
                w = hw - x
            cx = x + w / 2
            blocked = y + h * 0.5 < oy1 and x + w > -ow / 2 + 0.002 and x < ow / 2 - 0.002
            if blocked and x < -ow / 2 - 0.08:            # trim to the opening
                w = -ow / 2 - x
                cx, blocked = x + w / 2, False
            elif blocked and x + w > ow / 2 + 0.08:
                nx = ow / 2
                w = x + w - nx
                x = nx
                cx, blocked = x + w / 2, False
            arch = oy1 - 0.02 < y + h * 0.5 < oy1 + 0.24 and abs(cx) < ow / 2 + 0.12
            if not blocked and not arch:
                dd = p.r.uniform(0.09, 0.135)
                rock(w - 0.010, h - 0.010, dd, (cx, y + h / 2, fz + dd / 2 - 0.075), (0, 0, p.r.uniform(-1.5, 1.5)))
            x += w
        for s in (-1, 1):
            depth = fz - B
            z = B
            for q in range(2):
                dz = depth * (p.r.uniform(0.42, 0.58) if q == 0 else 1.0) if q == 0 else fz - z
                rock(0.10, h - 0.010, dz - 0.010, (s * (hw - 0.022), y + h / 2, z + dz / 2))
                z += dz
        y += h
    k = 8                                                 # the arch stones over the opening
    for i in range(k):
        t = (i + 0.5) / k * 2 - 1
        rock((ow + 0.22) / k - 0.008, 0.25 + 0.035 * (1 - t * t), 0.14, (t * (ow + 0.22) / 2, oy1 + 0.115 + 0.017 * (1 - t * t), front + 0.012), (0, 0, -t * 7))
    # Mantel: one big hewn timber on two brackets.
    p.box((2.16, 0.17, 0.34), (0, 1.375, front - 0.03), WAL, "#e8d8c8", 0.020, seg=2)
    for s in (-1, 1):
        p.prism([(0, 0), (0.17, 0.17), (0.17, 0.21), (-0.02, 0.21), (-0.02, 0)], 0.12, (s * 0.80, 1.085, front + 0.03), WAL, "#d8c4b0", 0.008, rot=(0, -90, 0))
    # The grate and the fire's wood (the flames are Hearth's, in code).
    for s in (-1, 1):
        p.tube([(s * 0.27, oy0 + 0.30, B + 0.52), (s * 0.27, oy0 + 0.09, B + 0.50), (s * 0.27, oy0 + 0.09, B + 0.16)], 0.013, "metal", IRON, 8)
        p.ball(0.024, (s * 0.27, oy0 + 0.32, B + 0.52), "metal", BRASS, 10, 6)
        for z in (0.20, 0.46):
            p.cyl(0.010, 0.09, (s * 0.27, oy0 + 0.045, B + z), "metal", IRON, 6, 0)
    for k in range(6):
        p.tube([(-0.30, oy0 + 0.085, B + 0.18 + k * 0.06), (0.30, oy0 + 0.085, B + 0.18 + k * 0.06)], 0.008, "metal", IRON, 6)
    split_log(p, 0.0, oy0 + 0.155, B + 0.24, 0.062, 0.62, (0, 6, 91), 9, True)
    split_log(p, 0.03, oy0 + 0.150, B + 0.40, 0.056, 0.56, (0, -5, 89), 9, True)
    split_log(p, -0.02, oy0 + 0.250, B + 0.32, 0.052, 0.52, (0, 14, 94), 9, True)
    for _ in range(26):
        s = p.r.uniform(0.012, 0.030)
        p.box((s, s * 0.8, s), (p.r.uniform(-0.30, 0.30), oy0 + p.r.uniform(0.012, 0.04), B + p.r.uniform(0.17, 0.48)), "glow", p.r.choice(["#ff6a1e", "#e2431a", "#ff8d33", "#8a2412"]), 0.004,
              rot=(p.r.uniform(0, 90), p.r.uniform(0, 90), 0), cut=0, vary=0)
    p.box((0.86, 0.018, 0.40), (0, oy0 + 0.006, B + 0.33), "paint", "#4a4542", 0.006)
    for s in (-1, 1):
        p.solid(((W - ow) / 2, 1.32, 0.57), (s * (W + ow) / 4, 0.66, B + 0.285), "brick")
    p.solid((ow, 1.32 - oy1, 0.57), (0, (1.32 + oy1) / 2, B + 0.285), "brick")
    p.solid((ow, oy1, 0.12), (0, oy1 / 2, B + 0.06), "brick")
    p.solid((1.54, H - 1.32, 0.42), (0, (H + 1.32) / 2, B + 0.21), "brick")
    p.solid((W + 0.2, oy0, 0.97), (0, oy0 / 2, B + 0.485), "brick")
    p.solid((2.16, 0.17, 0.34), (0, 1.375, front - 0.03), "wood")


@piece(contact=False, floor=False)
def mantel_decor(p):
    """On the mantel: a clock, candlesticks, a photo, a lantern, pine cones. Origin on its top."""
    with p.at((-0.10, 0, 0)):                              # a round-topped mantel clock
        p.box((0.30, 0.03, 0.11), (0, 0.015, 0), WAL, None, 0.006)
        arch = [(-0.125, 0), (0.125, 0), (0.125, 0.10)] + [(0.125 * math.cos(a), 0.10 + 0.125 * math.sin(a)) for a in [math.pi * k / 10 for k in range(1, 10)]] + [(-0.125, 0.10)]
        p.prism(arch, 0.085, (0, 0.03, 0), WAL, None, 0.006)
        p.cyl(0.088, 0.010, (0, 0.135, 0.044), "metal", BRASS, 22, 0.003, rot=(90, 0, 0))
        p.pic("clock", 0.148, 0.148, (0, 0.135, 0.0496))
    for x, h in ((-0.62, 0.20), (-0.50, 0.14), (0.42, 0.17)):
        p.lathe([(0.0, 0), (0.042, 0), (0.045, 0.008), (0.014, 0.022), (0.011, h * 0.5), (0.018, h * 0.55), (0.011, h * 0.62), (0.013, h - 0.02), (0.026, h - 0.012), (0.026, h), (0, h)],
                (x, 0, 0), "metal", BRASS, 12)
        candle(p, x, h, 0, 0.13, 0.011)
    with p.at((0.18, 0, -0.03), (-10, 0, 0)):
        framed(p, "photo2", 0.20, 0.15, (0, 0.115, 0), mat=0.008, rail=0.022)
    with p.at((0.72, 0, 0.0)):                             # a railroad lantern
        p.lathe([(0.0, 0), (0.062, 0), (0.066, 0.01), (0.062, 0.05), (0.040, 0.06), (0, 0.06)], (0, 0, 0), "satin", "#7a2a22", 14)
        p.lathe([(0.036, 0.06), (0.050, 0.10), (0.046, 0.15), (0.034, 0.18)], (0, 0, 0), "glass", "#dfe8ea", 12, sharp=180)
        p.lathe([(0.044, 0.18), (0.046, 0.19), (0.030, 0.205), (0.030, 0.23), (0.0, 0.235)], (0, 0, 0), "satin", "#7a2a22", 12)
        for s in (-1, 1):
            p.tube([(s * 0.058, 0.03, 0), (s * 0.066, 0.11, 0), (s * 0.040, 0.20, 0)], 0.005, "satin", "#7a2a22", 6, smooth=2)
        p.tube([(-0.06, 0.12, 0), (-0.05, 0.26, 0.0), (0.05, 0.26, 0.0), (0.06, 0.12, 0)], 0.003, "metal", IRON, 5, smooth=3)
    for x, z, s in ((-0.86, 0.02, 1.0), (-0.79, -0.04, 0.85), (0.92, 0.02, 0.9)):
        p.lathe([(0, 0), (0.022 * s, 0.006), (0.033 * s, 0.026 * s), (0.028 * s, 0.050 * s), (0.013 * s, 0.075 * s), (0, 0.082 * s)], (x, 0, z), "bark", "#8a6a50", 9, sharp=20)


@piece(contact=False, floor=False, wall=True)
def antlers(p):
    """A rack of antlers on a shield, hung on the chimney breast (origin at the shield's middle, back on z 0)."""
    p.prism([(0, -0.19), (0.10, -0.11), (0.135, 0.02), (0.125, 0.15), (0.06, 0.135), (0, 0.17), (-0.06, 0.135), (-0.125, 0.15), (-0.135, 0.02), (-0.10, -0.11)],
            0.025, (0, 0, 0.0125), WAL, None, 0.007)
    p.puff((0.10, 0.12, 0.05), (0, 0.03, 0.045), "leather", "#8a6a4a", 0.024, 0.0)
    bone = "#c9b691"
    for s in (-1, 1):
        beam = [(s * 0.030, 0.06, 0.06), (s * 0.075, 0.12, 0.085), (s * 0.19, 0.17, 0.10), (s * 0.31, 0.26, 0.14), (s * 0.345, 0.40, 0.20), (s * 0.29, 0.52, 0.25)]
        p.tube(beam, [0.022, 0.020, 0.018, 0.016, 0.012, 0.004], "satin", bone, 8, smooth=4)
        for a, b, c in [((0.085, 0.125, 0.09), (0.10, 0.17, 0.17), (0.085, 0.25, 0.20)), ((0.19, 0.17, 0.10), (0.19, 0.27, 0.15), (0.165, 0.37, 0.18)),
                        ((0.29, 0.24, 0.13), (0.27, 0.34, 0.18), (0.225, 0.44, 0.215)), ((0.345, 0.38, 0.19), (0.385, 0.46, 0.21), (0.40, 0.54, 0.22))]:
            p.tube([(s * q[0], q[1], q[2]) for q in (a, b, c)], [0.014, 0.011, 0.003], "satin", bone, 7, smooth=3)


@piece()
def log_holder(p):
    """An iron hoop of split wood by the hearth."""
    for z in (-0.13, 0.13):
        p.tube([(0.30 * math.cos(a), 0.36 + 0.30 * math.sin(a), z) for a in [TAU * k / 28 for k in range(28)]], 0.010, "metal", IRON, 7, closed=True)
        for s in (-1, 1):
            p.tube([(s * 0.13, 0.090, z), (s * 0.20, 0.010, z)], 0.010, "metal", IRON, 6)
    for x in (-0.19, 0.19):
        p.tube([(x, 0.012, -0.15), (x, 0.012, 0.15)], 0.009, "metal", IRON, 6)
    y = 0.135
    for row, n in enumerate((3, 4, 5, 4)):
        for k in range(n):
            r = p.r.uniform(0.046, 0.056)
            split_log(p, (k - (n - 1) / 2) * 0.108 + p.r.uniform(-0.008, 0.008), y + row * 0.096, p.r.uniform(-0.02, 0.02), r, 0.36, (90, 0, p.r.uniform(0, 360)), p.r.choice([6, 7, 8]))
    p.solid((0.56, 0.62, 0.36), (0, 0.33, 0), "wood")


@piece()
def fire_tools(p):
    p.cyl(0.10, 0.018, (0, 0.009, 0), "metal", IRON, 18, 0.005)
    p.cyl(0.009, 0.68, (0, 0.35, 0), "metal", IRON, 8, 0)
    p.ball(0.020, (0, 0.705, 0), "metal", BRASS, 10, 6)
    p.tube([(-0.075, 0.60, 0), (0.075, 0.60, 0)], 0.007, "metal", IRON, 6)
    for x, kind in ((-0.07, "poker"), (0.0, "shovel"), (0.07, "brush")):
        z = 0.028
        p.cyl(0.006, 0.50, (x, 0.36, z), "metal", IRON, 6, 0)
        p.lathe([(0.006, 0.60), (0.013, 0.62), (0.010, 0.68), (0.014, 0.70), (0, 0.71)], (x, 0, z), "metal", BRASS, 8)
        if kind == "poker":
            p.tube([(x, 0.16, z), (x, 0.10, z), (x + 0.02, 0.085, z), (x + 0.03, 0.11, z)], 0.006, "metal", IRON, 6)
        elif kind == "shovel":
            p.box((0.075, 0.11, 0.006), (x, 0.09, z), "metal", IRON, 0.002, cut=0)
        else:
            p.lathe([(0.026, 0.05), (0.030, 0.10), (0.016, 0.14), (0.008, 0.15)], (x, 0, z), "weave", "#8a6e48", 10)


@piece()
def plant(p):
    """A rubber plant in a woven basket."""
    p.lathe([(0, 0), (0.13, 0), (0.165, 0.06), (0.175, 0.16), (0.160, 0.27), (0.148, 0.27), (0.150, 0.23), (0, 0.23)], (0, 0, 0), "weave", "#b98f5b", 18)
    for k in range(5):
        p.tube([(0.171 * math.cos(TAU * i / 20), 0.045 + k * 0.045, 0.171 * math.sin(TAU * i / 20)) for i in range(20)], 0.007, "weave", "#8f6a3f", 4, closed=True)
    p.cyl(0.145, 0.01, (0, 0.235, 0), "paint", "#2c2119", 14, 0)
    for s in range(6):
        a0 = TAU * s / 6 + p.r.uniform(-0.3, 0.3)
        lean, h = p.r.uniform(0.10, 0.26), p.r.uniform(0.75, 1.15)
        pt = lambda t: (0.03 * math.cos(a0) + lean * t ** 1.6 * math.cos(a0), 0.23 + h * t, 0.03 * math.sin(a0) + lean * t ** 1.6 * math.sin(a0))  # noqa: E731
        p.tube([pt(k / 4) for k in range(5)], [0.010, 0.009, 0.008, 0.006, 0.004], "paint", "#4a4a2c", 5)
        for k in range(8):
            t = 0.28 + 0.72 * k / 7
            x, y, z = pt(t)
            leaf(p, x, y, z, math.degrees(a0) + k * 137.5, p.r.uniform(18, 48), p.r.uniform(0.17, 0.25) * (1.1 - 0.35 * t))
    p.solid((0.34, 0.30, 0.34), (0, 0.15, 0), "wood")


def leaf(p, x, y, z, yaw, pitch, ln, col=None):
    import bmesh
    bm = bmesh.new()
    w = ln * 0.30
    rows = [(0.0, 0.0, 0.0), (0.28, 0.85, 0.020), (0.62, 1.0, 0.012), (1.0, 0.0, -0.05)]
    prev = None
    for t, k, lift in rows:
        c = bm.verts.new((t * ln, lift * 0.5, 0))
        e = [bm.verts.new((t * ln, lift * 0.5 + 0.018 * k, s * w * k)) for s in (-1, 1)] if k else None
        if prev:
            pc, pe = prev
            if pe and e:
                bm.faces.new((pc, c, e[0], pe[0]))
                bm.faces.new((pc, pe[1], e[1], c))
            elif e:
                bm.faces.new((pc, c, e[0]))
                bm.faces.new((pc, e[1], c))
            else:
                bm.faces.new((pc, c, pe[0]))
                bm.faces.new((pc, pe[1], c))
        prev = (c, e)
    bmesh.ops.recalc_face_normals(bm, faces=list(bm.faces))
    if sum(f.normal.y for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=list(bm.faces))
    p.emit(bm, "leaf", col or p.r.choice(["#4a6b36", "#3d5c30", "#5b7a3f", "#355329"]), (x, y, z), (0, yaw, pitch), sharp=60)


@piece(contact=False, floor=False, wall=True)
def picture_lake(p):
    framed(p, "lake", 0.72, 0.52, (0, 0, 0), OAK)


@piece(contact=False, floor=False, wall=True)
def picture_dusk(p):
    framed(p, "dusk", 0.60, 0.44, (0, 0, 0), WAL)


@piece(contact=False, floor=False, wall=True)
def picture_pines(p):
    framed(p, "pines", 0.42, 0.56, (0, 0, 0), WAL)


@piece(contact=False, floor=False, wall=True)
def snowshoes(p):
    """A crossed pair of snowshoes on the wall."""
    for s in (-1, 1):
        with p.at((0, 0, 0.022 + 0.020 * (s > 0)), (0, 0, s * 24)):
            loop = [(0, 0.42), (0.085, 0.38), (0.115, 0.24), (0.105, 0.05), (0.055, -0.20), (0.014, -0.42), (0.012, -0.58), (-0.012, -0.58), (-0.014, -0.42), (-0.055, -0.20), (-0.105, 0.05),
                    (-0.115, 0.24), (-0.085, 0.38)]
            p.tube([(x, y, 0) for x, y in loop], 0.0095, OAK, "#c79a64", 6, smooth=3, closed=True)
            for y, w in ((0.24, 0.112), (0.02, 0.10)):
                p.beam((-w, y, 0), (w, y, 0), 0.024, 0.010, OAK, "#b98a55", 0.002)
            for k in range(-6, 7):
                for q in (-1, 1):
                    x0, y0 = k * 0.026, 0.38
                    x1, y1 = k * 0.026 + q * 0.16, -0.12
                    f = lambda t: (x0 + (x1 - x0) * t, y0 + (y1 - y0) * t)      # noqa: E731
                    def inside(q2):
                        x, y = q2
                        lim = 0.112 if y > 0.05 else 0.112 * max(0.0, (y + 0.52) / 0.57)
                        return abs(x) < lim * (1 if y < 0.30 else max(0.0, (0.42 - y) / 0.12))
                    ts = [t / 24 for t in range(25) if inside(f(t / 24))]
                    if len(ts) > 2:
                        a, b = f(ts[0]), f(ts[-1])
                        p.beam((a[0], a[1], 0), (b[0], b[1], 0), 0.0032, 0.0032, "weave", "#b7a27a", 0)


@piece(wall=True)
def bookcase(p):
    w, h, d = 1.10, 1.98, 0.32
    c = "#d2ab7b"
    for s in (-1, 1):
        p.box((0.032, h - 0.06, d), (s * (w / 2 - 0.016), h / 2, 0), OAK, c, 0.005, grain=1)
    p.box((w - 0.05, h - 0.12, 0.012), (0, h / 2, -d / 2 + 0.006), OAK, "#a98358", 0, grain=1, skip="-z")
    p.box((w + 0.05, 0.035, d + 0.035), (0, h - 0.0175, 0.01), OAK, c, 0.008)
    p.box((w + 0.02, 0.03, d + 0.02), (0, h - 0.05, 0.005), OAK, c, 0.010)
    p.box((w, 0.10, d - 0.01), (0, 0.05, 0), OAK, c, 0.006)
    ys = [0.10, 0.50, 0.86, 1.22, 1.57]
    z = 0.02
    for i, y in enumerate(ys):
        p.box((w - 0.06, 0.026, d - 0.02), (0, y + 0.013, 0), OAK, c, 0.004, grain=0)
        t = y + 0.026
        x0, x1 = -w / 2 + 0.04, w / 2 - 0.04
        if i == 0:
            book_row(p, x0, 0.02, t, z, 0.33, 0.22)
            ammo_can(p, 0.21, t, 0.02, 4, 0.95)
            ammo_can(p, 0.215, t + 0.185, 0.02, -7, 0.80, "#3f3a33", False)
        elif i == 1:
            book_row(p, x0, x1 - 0.30, t, z, 0.28)
            with p.at((x1 - 0.14, t, 0.03), (0, -14, 0)):   # a field radio
                p.box((0.22, 0.15, 0.09), (0, 0.075, 0), "satin", "#3a3d33", 0.012)
                p.box((0.11, 0.08, 0.006), (-0.045, 0.08, 0.046), "satin", "#26271f", 0.002, cut=0)
                for k in range(5):
                    p.box((0.10, 0.004, 0.004), (-0.045, 0.05 + k * 0.015, 0.050), "satin", "#55594a", 0, cut=0)
                for k in range(2):
                    p.cyl(0.015, 0.014, (0.062, 0.11 - k * 0.055, 0.050), "metal", STEEL, 10, 0.003, rot=(90, 0, 0))
                p.cyl(0.003, 0.20, (0.09, 0.25, -0.02), "metal", STEEL, 5, 0)
        elif i == 2:
            with p.at((x0 + 0.13, t, 0.0), (-9, 6, 0)):
                framed(p, "photo1", 0.17, 0.13, (0, 0.10, 0), mat=0.006, rail=0.020)
            book_row(p, x0 + 0.29, x1, t, z, 0.27)
        elif i == 3:
            book_row(p, x0, x0 + 0.52, t, z, 0.26)
            p.lathe([(0, 0), (0.05, 0), (0.075, 0.05), (0.078, 0.10), (0.045, 0.16), (0.034, 0.19), (0.042, 0.215), (0.036, 0.215), (0, 0.18)], (0.17, t, 0.02), "satin", "#8a3f2b", 16)
            for k, cc in enumerate(["#26303a", "#c2b48f", "#5a241f", "#2f4536"]):
                p.box((0.20, 0.028, 0.15), (0.36, t + 0.014 + k * 0.0285, 0.03), "satin", cc, 0.002, rot=(0, p.r.uniform(-8, 8), 0), cut=0)
        else:
            book_row(p, x0 + 0.36, x1, t, z, 0.27)
            with p.at((x0 + 0.17, t, 0.02), (0, 18, 0)):    # a little ship's clock
                p.cyl(0.085, 0.05, (0, 0.10, 0), "metal", BRASS, 20, 0.008, rot=(90, 0, 0))
                p.pic("clock", 0.13, 0.13, (0, 0.10, 0.0256))
                p.box((0.13, 0.025, 0.06), (0, 0.0125, 0), WAL, None, 0.005)
    p.solid((w, h, d), (0, h / 2, 0), "cabinet")


# ================================================================ by the doors

@piece(wall=True)
def entry_bench(p):
    w, d = 1.0, 0.38
    c = "#c99c68"
    p.box((w, 0.045, d), (0, 0.4425, 0), OAK, c, 0.008)
    for s in (-1, 1):
        p.box((0.045, 0.42, d - 0.04), (s * (w / 2 - 0.05), 0.21, 0), OAK, c, 0.006, grain=1)
    p.box((w - 0.14, 0.022, d - 0.06), (0, 0.13, 0), OAK, c, 0.004)
    p.box((w - 0.14, 0.07, 0.022), (0, 0.385, d / 2 - 0.04), OAK, c, 0.004)
    for x, r, cc in [(-0.33, 4, "#5b3d29"), (-0.21, -3, "#5b3d29")]:
        with p.at((0, 0.141, 0)):
            boot(p, x, 0.0, r, cc)
    with p.at((0.0, 0.141, 0)):
        boot(p, 0.06, 0.01, 6, "#2d2a28")
        boot(p, 0.18, -0.01, -2, "#2d2a28")
    p.puff((0.40, 0.09, 0.30), (0.22, 0.51, 0.0), "plaid_red", None, 0.04, 0.012)
    p.puff((0.24, 0.05, 0.16), (-0.28, 0.49, 0.02), "leather", "#c99b62", 0.022, 0.004, rot=(0, 24, 0))
    p.solid((w, 0.47, d), (0, 0.235, 0), "wood")


@piece(contact=False, floor=False, wall=True)
def coat_hooks(p):
    """A pegged board with coats and hats on it. Origin at the board's middle, back on z 0."""
    p.box((1.05, 0.13, 0.024), (0, 0, 0.012), OAK, "#b98a55", 0.006)
    p.box((1.12, 0.022, 0.13), (0, 0.076, 0.065), OAK, "#b98a55", 0.005)
    xs = [-0.42, -0.21, 0.0, 0.21, 0.42]
    for x in xs:
        p.tube([(x, 0.0, 0.022), (x, -0.012, 0.06), (x, 0.022, 0.085)], 0.0065, "metal", IRON, 6, smooth=2)
        p.ball(0.011, (x, 0.024, 0.087), "metal", IRON, 8, 5)
    coat(p, -0.42 + 0.05, 0.0, 0.02, "plaid_red", None)
    coat(p, 0.21, 0.0, 0.02, "weave", "#8a6b3f", 0.86, 0.48, 3)
    with p.at((0.0, -0.02, 0.085), (68, 0, 0)):             # a cap
        p.lathe([(0.085, 0.0), (0.090, 0.03), (0.070, 0.075), (0.035, 0.10), (0, 0.105)], (0, 0, 0), "weave", "#5d6647", 14, sharp=70)
        p.prism([(-0.075, 0), (0.075, 0), (0.06, 0.055), (0.0, 0.075), (-0.06, 0.055)], 0.006, (0, 0.004, 0.07), "weave", "#4d553b", 0.002, rot=(90, 0, 0))
    with p.at((-0.25, 0.087, 0.07), (0, 20, 0)):            # a felt hat on the shelf
        p.lathe([(0, 0.0), (0.155, 0.006), (0.160, 0.012), (0.10, 0.012), (0.092, 0.05), (0.084, 0.10), (0.05, 0.112), (0, 0.098)], (0, 0, 0), "weave", "#4a3a2c", 20, sharp=60, squash=0.86)
        p.lathe([(0.1005, 0.014), (0.098, 0.034)], (0, 0, 0), "satin", "#201a16", 20, squash=0.86)
    p.puff((0.26, 0.07, 0.11), (0.22, 0.122, 0.065), "weave", "#7a2c26", 0.03, 0.008)


@piece(contact=False)
def door_mat(p):
    p.box((0.86, 0.016, 0.52), (0, 0.008, 0), "weave", "#6d5638", 0.004, skip="-y")
    for s in (-1, 1):
        p.box((0.80, 0.003, 0.03), (0, 0.0175, s * 0.20), "weave", "#2c241b", 0, cut=0, skip="-y")


@piece(contact=False, floor=False, wall=True)
def mission_board(p):
    """The cork board: the county map, photos, notes and string. Origin at its middle, back on z 0."""
    W, H = 1.28, 0.86
    p.box((W, H, 0.016), (0, 0, 0.010), "weave", "#b98e58", 0, skip="-z", cut=0.3)
    for s in (-1, 1):
        p.box((0.045, H + 0.09, 0.032), (s * (W / 2 + 0.0225), 0, 0.016), WAL, None, 0.006, grain=1, skip="-z")
        p.box((W, 0.045, 0.032), (0, s * (H / 2 + 0.0225), 0.016), WAL, None, 0.006, grain=0, skip="-z")
    f = 0.0195
    p.pic("map", 0.74, 0.555, (-0.20, 0.08, f))
    notes = [("photo1", 0.17, 0.128, 0.40, 0.29, -5), ("photo2", 0.17, 0.128, 0.43, 0.09, 4), ("photo3", 0.17, 0.128, 0.39, -0.10, -3), ("note", 0.09, 0.12, -0.51, -0.31, 6),
             ("note", 0.09, 0.12, -0.39, -0.32, -4), ("paper", 0.15, 0.15, -0.17, -0.32, 3), ("calendar", 0.16, 0.22, 0.10, -0.30, 0), ("paper", 0.14, 0.14, 0.47, -0.31, -6)]
    for n, w, h, x, y, r in notes:
        p.pic(n, w, h, (x, y, f + 0.0012), (0, 0, r))
        p.ball(0.0075, (x, y + h * 0.42, f + 0.007), "satin", p.r.choice(["#b3261e", "#c9a227", "#2f5f8a"]), 7, 4)
    mapped = lambda u, v: (-0.20 + (u - 0.5) * 0.74, 0.08 + (0.5 - v) * 0.555, f + 0.010)   # noqa: E731
    spots = [mapped(0.32, 0.325), mapped(0.684, 0.612), mapped(0.80, 0.234), mapped(0.186, 0.768)]
    ends = [(0.33, 0.29, f + 0.010), (0.36, 0.09, f + 0.010), (0.33, -0.10, f + 0.010), (-0.39, -0.27, f + 0.010)]
    for a in spots:
        p.ball(0.009, a, "satin", "#b3261e", 7, 4)
    for a, b in ((0, 1), (1, 2), (3, 0)):
        p.tube([spots[a], spots[b]], 0.0018, "satin", "#c0281e", 4)
    for a, b in ((2, 0), (1, 1), (1, 2), (3, 3)):
        p.tube([spots[a], ends[b]], 0.0018, "satin", "#c0281e", 4)


@piece(wall=True)
def desk(p):
    """The laptop's desk: walnut, drawers one side, with the things that live on it. Top at 0.765."""
    w, d = 1.55, 0.72
    p.box((w, 0.038, d), (0, 0.746, 0), WAL, "#f2e2d2", 0.008)
    px = w / 2 - 0.235
    p.box((0.42, 0.66, d - 0.08), (px, 0.395, -0.01), WAL, "#e2ccb8", 0.005)
    p.box((0.44, 0.06, d - 0.06), (px, 0.03, -0.01), WAL, "#c9b19c", 0.006)
    for k, (y, h) in enumerate([(0.625, 0.16), (0.44, 0.17), (0.215, 0.24)]):
        drawer(p, px, y, d / 2 - 0.05, 0.37, h, WAL, "#ecd8c6", 0.018, "pull", BRASS)
    for z in (-1, 1):
        turned_leg(p, -w / 2 + 0.06, z * (d / 2 - 0.07), 0.727, WAL, "#e2ccb8", 0.034)
    p.box((w - 0.56, 0.085, 0.022), (-0.21, 0.683, d / 2 - 0.05), WAL, "#e2ccb8", 0.004, grain=0)
    p.box((0.022, 0.085, d - 0.16), (-w / 2 + 0.06, 0.683, 0), WAL, "#e2ccb8", 0.004, grain=2)
    p.box((w - 0.56, 0.30, 0.016), (-0.21, 0.575, -d / 2 + 0.05), WAL, "#c9b19c", 0.003, grain=0)
    t = 0.765
    p.box((0.62, 0.004, 0.42), (0.15, t + 0.002, 0.10), "leather", "#5f7a63", 0.0015)
    with p.at((-0.57, t, -0.10), (0, 22, 0)):               # the police scanner
        p.box((0.27, 0.115, 0.20), (0, 0.0635, 0), "satin", "#2b2d2f", 0.008)
        p.pic("screen", 0.115, 0.064, (-0.055, 0.078, 0.1008), mat="screen")
        for k in range(3):
            for j in range(3):
                p.box((0.018, 0.012, 0.006), (0.035 + k * 0.026, 0.045 + j * 0.022, 0.102), "satin", "#8d9094", 0.002, cut=0)
        p.cyl(0.013, 0.014, (0.107, 0.095, 0.105), "metal", STEEL, 10, 0.003, rot=(90, 0, 0))
        p.cyl(0.003, 0.34, (0.11, 0.29, -0.07), "metal", STEEL, 5, 0)
        for s in (-1, 1):
            p.box((0.04, 0.008, 0.16), (s * 0.09, 0.004, 0), "paint", BLACK, 0, cut=0)
    with p.at((0.62, t, 0.10), (0, -12, 0)):                # folders and a notepad
        p.box((0.23, 0.012, 0.30), (0, 0.006, 0), "paint", "#b89a62", 0.002, cut=0)
        p.box((0.23, 0.010, 0.30), (0.012, 0.018, 0.006), "paint", "#c4a972", 0.002, rot=(0, 5, 0), cut=0)
        p.pic("paper", 0.17, 0.22, (0.0, 0.0245, 0.0), (-90, 6, 0))
        p.cyl(0.0042, 0.145, (0.05, 0.030, 0.03), "satin", "#1f3a5a", 6, 0, rot=(90, 30, 0))
    mug(p, -0.30, t, 0.17, "#7a2a22", 200)
    p.lathe([(0, 0), (0.038, 0), (0.040, 0.10), (0.036, 0.10), (0.035, 0.01), (0, 0.01)], (0.70, t, -0.22), "satin", "#3d5663", 12)
    for k, c in enumerate(["#c9a227", "#1c1c1e", "#7a2a22", "#2f5f8a"]):
        a = k * 1.7
        p.beam((0.70 + 0.012 * math.cos(a), t + 0.012, -0.22 + 0.012 * math.sin(a)), (0.70 + 0.032 * math.cos(a), t + 0.165, -0.22 + 0.032 * math.sin(a)), 0.007, 0.007, "satin", c, 0.001)
    p.solid((w, 0.05, d), (0, 0.74, 0), "wood")
    p.solid((0.44, 0.72, d - 0.06), (px, 0.36, 0), "cabinet")
    p.solid((0.07, 0.72, d - 0.08), (-w / 2 + 0.06, 0.36, 0), "wood")


@piece(contact=False)
def laptop(p):
    """The laptop, open. The keyboard faces +z (whoever's sat there), the screen's lit."""
    body, dark = "#3a3d41", "#17181a"
    p.box((0.345, 0.018, 0.240), (0, 0.010, 0), "satin", body, 0.004, cut=0)
    p.box((0.290, 0.001, 0.100), (0, 0.0193, -0.040), "satin", dark, 0, cut=0, skip="-y")
    for r in range(5):
        n = 14 if r < 4 else 5
        for k in range(n):
            w = 0.0165 if r < 4 else (0.105 if k == 2 else 0.030)
            x = -0.1345 + k * 0.0207 if r < 4 else [-0.125, -0.090, 0.0, 0.090, 0.125][k]
            p.box((w, 0.003, 0.0155), (x, 0.0208, -0.079 + r * 0.0192), "satin", "#26282b", 0.0008, cut=0, skip="-y", vary=0.02)
    p.box((0.095, 0.0006, 0.060), (0, 0.0193, 0.070), "satin", "#4a4e53", 0, cut=0, skip="-y")
    with p.at((0, 0.018, -0.118), (-16, 0, 0)):
        p.box((0.345, 0.232, 0.008), (0, 0.118, -0.004), "satin", body, 0.004, cut=0)
        p.box((0.330, 0.216, 0.001), (0, 0.120, 0.0004), "satin", dark, 0, cut=0, skip="-z")
        p.pic("ops", 0.306, 0.192, (0, 0.122, 0.0014), mat="screen")
        p.cyl(0.012, 0.0008, (0, 0.110, -0.0085), "metal", STEEL, 12, 0, rot=(90, 0, 0))
    for s in (-1, 1):
        p.cyl(0.006, 0.05, (s * 0.11, 0.020, -0.117), "satin", dark, 8, 0, rot=(0, 0, 90))


@piece(contact=False)
def lamp_bank(p):
    """A brass banker's lamp (the green glass is lamp_bank__lamp)."""
    p.lathe([(0, 0), (0.085, 0), (0.090, 0.010), (0.070, 0.022), (0.020, 0.032), (0.012, 0.05), (0.010, 0.20), (0.016, 0.22), (0.010, 0.24), (0.010, 0.33), (0, 0.335)], (0, 0, 0), "metal", BRASS, 18, squash=0.8)
    for s in (-1, 1):
        p.tube([(0, 0.30, 0), (s * 0.07, 0.335, 0), (s * 0.128, 0.31, 0)], 0.006, "metal", BRASS, 6, smooth=2)
    p.solid((0.18, 0.33, 0.14), (0, 0.165, 0), "sheet_metal")


@piece(contact=False, floor=False)
def lamp_bank__lamp(p):
    with p.at((0, 0.30, 0), (18, 0, 0)):
        n, r, ln = 9, 0.075, 0.27
        arc = [(r * math.cos(math.pi * k / (n - 1)), r * 0.72 * math.sin(math.pi * k / (n - 1))) for k in range(n)]
        for k in range(n - 1):
            (z0, y0), (z1, y1) = arc[k], arc[k + 1]
            a = math.degrees(math.atan2(y1 - y0, z1 - z0))
            p.box((ln, math.hypot(z1 - z0, y1 - y0) + 0.002, 0.004), (0, (y0 + y1) / 2, (z0 + z1) / 2), "shade", "#5f9a63", 0, rot=(90 - a, 0, 0), cut=0, vary=0)
        for s in (-1, 1):
            p.prism([(z, y) for z, y in arc], 0.004, (s * ln / 2, 0, 0), "shade", "#4f8a55", 0, rot=(0, -90, 0), vary=0)
        p.box((ln - 0.04, 0.012, 0.03), (0, 0.012, 0), "glow", "#fff0c8", 0.004, cut=0, vary=0)


@piece()
def chair_desk(p):
    """An oak banker's chair on casters."""
    c = "#c79a66"
    for k in range(5):
        with p.at((0, 0, 0), (0, 72 * k + 18, 0)):
            p.beam((0.03, 0.105, 0), (0.29, 0.080, 0), 0.040, 0.045, OAK, c, 0.008)
            p.cyl(0.026, 0.022, (0.285, 0.027, 0), "satin", BLACK, 10, 0.004, rot=(90, 0, 0))
            p.cyl(0.008, 0.04, (0.285, 0.06, 0), "metal", IRON, 6, 0)
    p.cyl(0.028, 0.32, (0, 0.27, 0), "metal", IRON, 12, 0)
    p.cyl(0.075, 0.03, (0, 0.415, 0), "metal", IRON, 12, 0.006)
    p.puff((0.46, 0.045, 0.44), (0, 0.452, 0), OAK, c, 0.022, 0.0, seg=2)
    p.puff((0.40, 0.045, 0.37), (0, 0.482, 0.005), "leather", None, 0.02, 0.012)
    arc = [(0.245 * math.sin(a), 0.70, -0.235 * math.cos(a)) for a in [math.radians(v) for v in range(-105, 106, 15)]]
    p.tube(arc, 0.019, OAK, c, 8)
    for i in range(1, len(arc) - 1, 2):
        x, y, z = arc[i]
        p.tube([(x * 0.80, 0.465, z * 0.80), (x * 0.95, 0.58, z * 0.95), (x, y, z)], [0.009, 0.013, 0.009], OAK, c, 6)
    for s in (-1, 1):
        x, y, z = arc[0] if s < 0 else arc[-1]
        p.tube([(x * 0.90, 0.465, z + 0.02), (x, y, z)], [0.014, 0.014], OAK, c, 7)
    for k in range(5):
        a = math.radians(-32 + 16 * k)
        p.tube([(0.24 * math.sin(a), 0.71, -0.23 * math.cos(a)), (0.25 * math.sin(a), 0.93, -0.30 * math.cos(a))], 0.009, OAK, c, 6)
    p.tube([(0.26 * math.sin(math.radians(v)), 0.935, -0.305 * math.cos(math.radians(v))) for v in range(-42, 43, 14)], 0.021, OAK, c, 8)
    p.solid((0.46, 0.50, 0.46), (0, 0.25, 0), "wood")
    p.solid((0.46, 0.45, 0.07), (0, 0.72, -0.25), "wood")


# ================================================================ dining

@piece()
def dining_table(p):
    """An oak trestle table, laid with a runner, a bowl of apples, mugs and a card game."""
    w, d = 1.75, 0.88
    c = "#cfa06a"
    for k in range(5):
        p.box((w - 0.26, 0.042, d / 5 - 0.003), (0, 0.739, (k - 2) * d / 5), OAK, c, 0.004, grain=0, vary=0.10)
    for s in (-1, 1):
        p.box((0.128, 0.044, d + 0.012), (s * (w / 2 - 0.064), 0.739, 0), OAK, c, 0.006, grain=2)
        x = s * 0.60
        p.box((0.09, 0.08, 0.72), (x, 0.04, 0), OAK, "#b98a55", 0.012, taper=(0.9, 0.85))
        p.box((0.09, 0.07, 0.66), (x, 0.682, 0), OAK, "#b98a55", 0.010)
        p.box((0.085, 0.58, 0.16), (x, 0.36, 0), OAK, "#b98a55", 0.010, grain=1)
        for z in (-1, 1):
            p.beam((x, 0.10, z * 0.27), (x, 0.63, z * 0.09), 0.05, 0.05, OAK, "#b98a55", 0.006)
    p.box((1.46, 0.10, 0.045), (0, 0.30, 0), OAK, "#b98a55", 0.008)
    t = 0.7615
    p.box((1.30, 0.003, 0.34), (0, t + 0.0015, 0), "plaid_red", None, 0, cut=0.3, skip="-y", grain=0)
    p.lathe([(0, 0.0), (0.06, 0), (0.065, 0.012), (0.14, 0.055), (0.155, 0.085), (0.147, 0.087), (0.13, 0.06), (0.05, 0.022), (0, 0.02)], (0.02, t + 0.003, 0), WAL, "#f0dcc4", 20)
    for x, z, y, cc in [(-0.03, 0.03, 0.065, "#9c2b22"), (0.07, 0.025, 0.065, "#a8392a"), (0.02, -0.045, 0.065, "#8f9a3a"), (0.025, 0.012, 0.120, "#a02c22")]:
        p.lathe([(0, -0.028), (0.020, -0.032), (0.036, -0.012), (0.037, 0.010), (0.024, 0.030), (0.006, 0.026), (0, 0.024)], (x, t + y, z), "satin", cc, 10, sharp=180)
    mug(p, -0.50, t, 0.27, CREAM, 70)
    mug(p, 0.52, t, -0.26, "#3d5663", 250)
    for k in range(9):                                       # cards and chips
        p.box((0.062, 0.0012, 0.088), (-0.46 + p.r.uniform(-0.12, 0.12), t + 0.002 + k * 0.0012, -0.18 + p.r.uniform(-0.10, 0.10)), "satin", "#efece2" if k % 3 else "#8d2f28", 0,
              rot=(0, p.r.uniform(0, 180), 0), cut=0, skip="-y")
    for x, z, cc, n in [(0.40, 0.22, "#a32a22", 7), (0.445, 0.20, "#25486b", 4), (0.42, 0.262, "#e4dfd0", 9)]:
        p.cyl(0.020, 0.0035 * n, (x, t + 0.0035 * n / 2, z), "satin", cc, 12, 0.001)
    p.solid((w, 0.06, d), (0, 0.735, 0), "wood")
    for s in (-1, 1):
        p.solid((0.10, 0.70, 0.60), (s * 0.60, 0.35, 0), "wood")


@piece()
def bench_dining(p):
    w, c = 1.45, "#cfa06a"
    for z in (-1, 1):
        p.box((w, 0.040, 0.165), (0, 0.435, z * 0.085), OAK, c, 0.007, grain=0)
    for s in (-1, 1):
        p.box((0.05, 0.40, 0.28), (s * (w / 2 - 0.20), 0.215, 0), OAK, "#b98a55", 0.008, grain=1)
        p.box((0.06, 0.05, 0.33), (s * (w / 2 - 0.20), 0.025, 0), OAK, "#b98a55", 0.008)
    p.box((w - 0.42, 0.07, 0.030), (0, 0.24, 0), OAK, "#b98a55", 0.005)
    p.solid((w, 0.45, 0.33), (0, 0.225, 0), "wood")


@piece()
def chair_ladder(p):
    """A ladder-back with a woven seat."""
    c = "#b98a55"
    for s in (-1, 1):
        p.lathe([(0.012, 0), (0.019, 0.03), (0.019, 0.44), (0.013, 0.46), (0, 0.465)], (s * 0.205, 0, 0.19), OAK, c, 8)
        p.tube([(s * 0.180, 0.0, -0.185), (s * 0.180, 0.44, -0.185), (s * 0.186, 0.72, -0.20), (s * 0.190, 1.00, -0.245)], [0.013, 0.019, 0.018, 0.013], OAK, c, 8, smooth=2)
        p.ball(0.018, (s * 0.190, 1.01, -0.247), OAK, c, 8, 6, sy=1.3)
        for y in (0.13, 0.27):
            p.tube([(s * 0.203, y, 0.185), (s * 0.182, y, -0.182)], 0.010, OAK, c, 6)
    for y in (0.16, 0.30):
        p.tube([(-0.203, y, 0.19), (0.203, y, 0.19)], 0.010, OAK, c, 6)
    p.tube([(-0.18, 0.20, -0.185), (0.18, 0.20, -0.185)], 0.010, OAK, c, 6)
    for k, y in enumerate((0.58, 0.74, 0.90)):
        z = -0.193 - 0.018 * k
        pts = [(-0.185, 0), (0.185, 0), (0.185, 0.050), (0.09, 0.072), (0, 0.078), (-0.09, 0.072), (-0.185, 0.050)]
        p.prism(pts, 0.012, (0, y, z), OAK, c, 0.003, rot=(-8, 0, 0))
    p.puff((0.42, 0.045, 0.385), (0, 0.445, 0.002), "weave", "#b0925f", 0.020, 0.006)
    p.solid((0.44, 0.47, 0.42), (0, 0.235, 0), "wood")
    p.solid((0.40, 0.54, 0.05), (0, 0.74, -0.215), "wood")


# ================================================================ kitchen

def plate_stack(p, x, y, z, n=5, r=0.12, col="#e8e2d2"):
    for k in range(n):
        p.lathe([(0, 0), (r * 0.6, 0), (r, 0.012), (r * 0.97, 0.014), (r * 0.6, 0.004), (0, 0.004)], (x, y + k * 0.007, z), "satin", col, 16)


def jar(p, x, y, z, r, h, col, lid="#6e5034"):
    p.lathe([(0, 0), (r, 0), (r * 1.03, 0.01), (r * 1.03, h - 0.02), (r * 0.85, h), (0, h)], (x, y, z), "satin", col, 12)
    p.cyl(r * 0.86, 0.018, (x, y + h + 0.009, z), "satin", lid, 12, 0.004)


def carcass(p, x0, x1, d, col=GREEN, back=-0.31, top=0.86):
    p.box((x1 - x0, top - 0.10, d - 0.04), ((x0 + x1) / 2, 0.10 + (top - 0.10) / 2, back + (d - 0.04) / 2), "satin", col, 0.003, skip="-z")
    p.box((x1 - x0, 0.10, d - 0.11), ((x0 + x1) / 2, 0.05, back + (d - 0.11) / 2), "paint", "#26251f", 0, skip="-z -y")


@piece(wall=True)
def kitchen_sink(p):
    """The run under the window: 2.15 m of shaker cabinets, a butcher-block top, a farmhouse sink."""
    w, d, f = 2.15, 0.62, 0.27                                  # f: the carcass's face
    x0, x1 = -w / 2, w / 2
    sx = 0.10                                                   # the sink, under the window
    carcass(p, x0, sx - 0.40, d)
    carcass(p, sx - 0.40, sx + 0.40, d, top=0.655)
    carcass(p, sx + 0.40, x1, d)
    c = GREEN
    for (cx, cw) in [(x0 + 0.23, 0.42), (x1 - 0.20, 0.36)]:      # drawer over a door, each end
        drawer(p, cx, 0.765, f, cw, 0.15, "satin", c, 0.02, "pull", BRASS)
        shaker(p, cx, 0.40, f, cw, 0.545, "satin", c, handle=((cw / 2 - 0.045) * (1 if cx < 0 else -1), 0.20, BRASS))
    for s in (-1, 1):                                           # doors under the sink
        shaker(p, sx + s * 0.205, 0.345, f, 0.40, 0.435, "satin", c, handle=(-s * 0.155, 0.13, BRASS))
    a, b = x0 + 0.45, sx - 0.42
    if b - a > 0.2:
        for k, (y, h) in enumerate([(0.765, 0.15), (0.555, 0.235), (0.28, 0.285)]):
            drawer(p, (a + b) / 2, y, f, b - a - 0.02, h, "satin", c, 0.02, "pull", BRASS)
    a, b = sx + 0.42, x1 - 0.39
    if b - a > 0.05:
        p.box((b - a - 0.006, 0.735, 0.02), ((a + b) / 2, 0.4825, f + 0.01), "satin", c, 0.004)
    # The top, in three pieces round the sink.
    for q0, q1 in ((x0 - 0.005, sx - 0.39), (sx + 0.39, x1 + 0.005)):
        p.box((q1 - q0, 0.042, d + 0.005), ((q0 + q1) / 2, 0.881, 0.0025), "butcher", None, 0.005, grain=0)
    p.box((0.78, 0.042, 0.10), (sx, 0.881, -0.26), "butcher", None, 0.004, grain=0)
    # Sink: a white apron front, hollow.
    z0, z1 = -0.21, 0.325
    p.box((0.78, 0.235, 0.035), (sx, 0.7775, z1 - 0.0175), "satin", "#eeeade", 0.010, seg=2)
    p.box((0.78, 0.225, 0.035), (sx, 0.7725, z0 + 0.0175), "satin", "#eeeade", 0.006)
    for s in (-1, 1):
        p.box((0.035, 0.225, z1 - z0), (sx + s * 0.3725, 0.7725, (z0 + z1) / 2), "satin", "#eeeade", 0.006)
    p.box((0.74, 0.02, z1 - z0 - 0.03), (sx, 0.675, (z0 + z1) / 2), "satin", "#ddd8ca", 0)
    p.cyl(0.035, 0.006, (sx, 0.688, 0.05), "metal", STEEL, 14, 0.002)
    t = 0.902
    p.cyl(0.026, 0.02, (sx, t + 0.01, -0.255), "metal", BRASS, 12, 0.004)
    p.tube([(sx, t, -0.255), (sx, t + 0.20, -0.255), (sx, t + 0.30, -0.21), (sx, t + 0.29, -0.10), (sx, t + 0.20, -0.06)], 0.011, "metal", BRASS, 9, smooth=4)
    for s in (-1, 1):
        p.cyl(0.018, 0.035, (sx + s * 0.11, t + 0.017, -0.255), "metal", BRASS, 10, 0.004)
        p.tube([(sx + s * 0.11, t + 0.04, -0.255), (sx + s * 0.165, t + 0.052, -0.245)], 0.006, "metal", BRASS, 6)
    jar(p, sx + 0.24, t, -0.25, 0.030, 0.13, "#7a9a6a", "#2b2a2a")
    # On the counter: a drying rack, a knife block, a chopping board and a loaf.
    with p.at((-0.62, t, 0.0), (0, 0, 0)):
        for z in (-0.15, 0.15):
            p.tube([(-0.20, 0.012, z), (0.20, 0.012, z), (0.20, 0.10, z), (-0.20, 0.10, z)], 0.0035, "metal", CHROME, 5, closed=True)
        for k in range(9):
            x = -0.18 + k * 0.045
            p.tube([(x, 0.012, -0.15), (x, 0.012, 0.15)], 0.0025, "metal", CHROME, 4)
        for k in range(4):
            p.lathe([(0, 0), (0.07, 0), (0.115, 0.014), (0.112, 0.017), (0.07, 0.005), (0, 0.005)], (-0.155 + k * 0.045, 0.130, 0.0), "satin", "#e8e2d2", 16, rot=(0, 0, -80))
        mug(p, 0.10, 0.016, 0.06, "#7a2a22", 120)
        mug(p, 0.10, 0.016, -0.06, "#3d5663", 200)
    with p.at((0.83, t, -0.13), (0, -18, 0)):
        p.prism([(-0.06, 0), (0.07, 0), (0.07, 0.10), (-0.02, 0.21), (-0.06, 0.18)], 0.10, (0, 0, 0), WAL, None, 0.006, rot=(0, -90, 0))
        for k in range(5):
            p.beam((-0.036 + 0.018 * k, 0.175, 0.012), (-0.036 + 0.018 * k, 0.255, 0.075), 0.022, 0.012, "satin", BLACK, 0.003)
    with p.at((0.66, t, 0.12), (0, 9, 0)):
        p.box((0.38, 0.022, 0.24), (0, 0.011, 0), OAK, "#c79a64", 0.006)
        p.puff((0.22, 0.10, 0.11), (-0.03, 0.070, 0), "paint", "#a9713a", 0.045, 0.006, vary=0)
        p.box((0.018, 0.075, 0.09), (0.12, 0.060, 0.0), "paint", "#d8b27c", 0.006, rot=(0, 0, -14), cut=0)
    p.solid((w, 0.90, d), (0, 0.45, 0), "cabinet")


@piece(wall=True)
def kitchen_corner(p):
    """The corner piece between the stove and the sink run: a top, and the coffee."""
    w, d = 0.76, 0.62
    carcass(p, -w / 2, w / 2, d)
    p.box((w + 0.002, 0.042, d + 0.005), (0, 0.881, 0.0025), "butcher", None, 0.005, grain=0)
    t = 0.902
    with p.at((-0.08, t, -0.12), (0, 10, 0)):                    # a drip coffee maker
        p.box((0.20, 0.035, 0.24), (0, 0.0175, 0), "satin", BLACK, 0.008)
        p.box((0.20, 0.33, 0.09), (0, 0.165, -0.075), "satin", BLACK, 0.010)
        p.box((0.20, 0.10, 0.22), (0, 0.295, -0.005), "satin", BLACK, 0.012)
        p.box((0.15, 0.030, 0.004), (0, 0.30, 0.107), "metal", STEEL, 0, cut=0)
        p.lathe([(0, 0), (0.055, 0), (0.072, 0.03), (0.070, 0.09), (0.046, 0.13), (0.048, 0.145), (0, 0.145)], (0, 0.037, 0.045), "satin", "#2a1a12", 14)
        p.tube([(0.055, 0.17, 0.06), (0.105, 0.165, 0.09), (0.105, 0.085, 0.09), (0.066, 0.07, 0.07)], 0.007, "satin", BLACK, 6, smooth=2)
    jar(p, 0.13, t, -0.20, 0.055, 0.19, "#c9b48d")
    jar(p, 0.25, t, -0.19, 0.050, 0.15, "#b98f5b")
    jar(p, 0.245, t, -0.07, 0.042, 0.11, "#7a4a2b")
    p.solid((w, 0.90, d), (0, 0.45, 0), "cabinet")


@piece(contact=False, floor=False, wall=True)
def kitchen_upper(p):
    """A wall cabinet with glass-less shaker doors. Origin at its bottom, back on z 0... its middle at z 0.17."""
    w, h, d = 0.76, 0.74, 0.33
    p.box((w, h, d), (0, h / 2, 0), "satin", GREEN, 0.004, skip="-z")
    for s in (-1, 1):
        shaker(p, s * w / 4, h / 2, d / 2, w / 2 - 0.012, h - 0.016, "satin", GREEN, handle=(-s * (w / 4 - 0.045), -h / 2 + 0.09, BRASS))
    p.box((w + 0.04, 0.045, d + 0.03), (0, h + 0.02, 0.012), "satin", GREEN, 0.012)
    p.solid((w, h, d), (0, h / 2, 0), "cabinet")


@piece(contact=False, floor=False, wall=True)
def kitchen_shelves(p):
    """Two open shelves on iron brackets with the crockery out. Origin at the lower shelf's middle, back on z -0.12."""
    w = 0.78
    for y in (0.0, 0.36):
        p.box((w, 0.032, 0.24), (0, y, 0), WAL, "#f0dcc8", 0.006)
        for s in (-1, 1):
            p.prism([(0, 0), (0.17, 0.17), (0.17, 0.185), (0, 0.185)], 0.012, (s * (w / 2 - 0.10), y - 0.20, -0.118), "metal", IRON, 0.002, rot=(0, -90, 0))
    t = 0.016
    plate_stack(p, -0.24, t, 0.0, 7)
    plate_stack(p, 0.02, t, 0.0, 5, 0.085, "#3d5663")
    for k, (x, c) in enumerate([(0.17, "#e8e2d2"), (0.27, "#7a2a22")]):
        mug(p, x, t, 0.02, c, 60 + k * 30)
        mug(p, x, t + 0.092, 0.02, "#e8e2d2", 80 + k * 50)
    t = 0.376
    for x, r, h, c in [(-0.29, 0.052, 0.17, "#d8c9a4"), (-0.17, 0.048, 0.14, "#a9713a"), (-0.055, 0.045, 0.12, "#5d3a2a"), (0.05, 0.040, 0.10, "#8a9a5a")]:
        jar(p, x, t, 0.0, r, h, c)
    p.lathe([(0, 0), (0.05, 0), (0.095, 0.05), (0.110, 0.09), (0.104, 0.09), (0.05, 0.02), (0, 0.015)], (0.24, t, 0.0), "satin", "#c9b48d", 16)
    p.solid((w, 0.40, 0.22), (0, 0.18, 0), "wood")


@piece(wall=True)
def stove(p):
    """A black and steel range with a kettle and a skillet on it."""
    w, d, h = 0.76, 0.66, 0.915
    p.box((w - 0.004, h - 0.10, d - 0.03), (0, 0.10 + (h - 0.10) / 2, -0.015), "satin", "#2b2c2e", 0.006)
    p.box((w - 0.03, 0.10, d - 0.10), (0, 0.05, -0.03), "paint", "#141414", 0, skip="-y")
    f = d / 2 - 0.03
    p.box((w - 0.02, 0.50, 0.035), (0, 0.475, f + 0.017), "metal", "#85888c", 0.008, cut=0.5)
    p.box((w - 0.20, 0.28, 0.004), (0, 0.485, f + 0.0365), "satin", "#0c0d0f", 0.001, cut=0)
    p.box((w - 0.02, 0.105, 0.032), (0, 0.160, f + 0.016), "metal", "#85888c", 0.008, cut=0.5)
    pull(p, 0, 0.675, f + 0.034, 0.58, CHROME)
    pull(p, 0, 0.185, f + 0.031, 0.44, CHROME)
    p.box((w - 0.004, 0.12, 0.045), (0, 0.80, f + 0.012), "metal", "#85888c", 0.008, rot=(-14, 0, 0), cut=0.5)
    for k in range(5):
        x = -0.28 + k * 0.14
        p.lathe([(0.024, 0), (0.024, 0.008), (0.019, 0.012), (0.017, 0.034), (0, 0.035)], (x, 0.803, f + 0.036), "satin", BLACK, 12, rot=(76, 0, 0))
    p.box((w - 0.01, 0.014, d - 0.06), (0, h + 0.002, -0.02), "satin", "#17181a", 0.004)
    for x in (-0.185, 0.185):
        for z in (-0.165, 0.115):
            p.cyl(0.050, 0.014, (x, h + 0.014, z), "metal", IRON, 14, 0.004)
        p.box((0.32, 0.010, 0.012), (x, h + 0.036, -0.29), "metal", IRON, 0.003, cut=0)
        p.box((0.32, 0.010, 0.012), (x, h + 0.036, 0.245), "metal", IRON, 0.003, cut=0)
        for q in (-0.154, -0.05, 0.05, 0.154):
            p.box((0.012, 0.012, 0.54), (x + q, h + 0.036, -0.022), "metal", IRON, 0.003, cut=0)
        p.box((0.32, 0.010, 0.012), (x, h + 0.036, -0.022), "metal", IRON, 0.003, cut=0)
        for q in (-1, 1):
            for z in (-0.28, 0.235):
                p.box((0.014, 0.03, 0.014), (x + q * 0.15, h + 0.020, z), "metal", IRON, 0, cut=0)
    p.box((w, 0.14, 0.05), (0, h + 0.07, -d / 2 + 0.025), "metal", "#85888c", 0.010, cut=0.5)
    p.pic("gauge", 0.17, 0.066, (0, h + 0.085, -d / 2 + 0.0506))
    t = h + 0.042
    p.lathe([(0, 0), (0.092, 0), (0.105, 0.02), (0.100, 0.07), (0.066, 0.115), (0.035, 0.128), (0.034, 0.135), (0, 0.14)], (-0.185, t, -0.165), "satin", "#7a2a22", 18)
    p.ball(0.013, (-0.185, t + 0.150, -0.165), "satin", BLACK, 8, 5)
    p.tube([(-0.115, t + 0.045, -0.13), (-0.075, t + 0.075, -0.10), (-0.050, t + 0.115, -0.085)], [0.018, 0.013, 0.010], "satin", "#7a2a22", 8, smooth=2)
    p.tube([(-0.255, t + 0.10, -0.165), (-0.245, t + 0.205, -0.165), (-0.185, t + 0.235, -0.165), (-0.125, t + 0.205, -0.165), (-0.115, t + 0.10, -0.165)], 0.007, "satin", BLACK, 6, smooth=3)
    p.lathe([(0, 0), (0.105, 0), (0.130, 0.042), (0.124, 0.044), (0.102, 0.008), (0, 0.007)], (0.185, t, 0.10), "metal", IRON, 20)
    p.tube([(0.10, t + 0.035, 0.19), (0.02, t + 0.045, 0.275), (-0.035, t + 0.042, 0.335)], [0.010, 0.011, 0.013], "metal", IRON, 7, smooth=2)
    p.box((0.16, 0.20, 0.006), (-0.12, 0.57, f + 0.070), "plaid_green", None, 0.002, cut=0.1)
    p.solid((w, h + 0.03, d), (0, (h + 0.03) / 2, 0), "appliance")


@piece(contact=False, floor=False, wall=True)
def stove_hood(p):
    """A steel hood and its flue. Origin at its lower lip, back on z -0.25."""
    p.box((0.76, 0.055, 0.50), (0, 0.0275, 0), "metal", "#85888c", 0.006)
    p.box((0.70, 0.003, 0.44), (0, -0.001, 0), "metal", "#4a4d50", 0, cut=0)
    p.frustum((-0.375, 0.375, -0.248, 0.245, 0.055), (-0.15, 0.15, -0.248, 0.032, 0.30), "metal", "#8d9094")
    p.box((0.29, 0.62, 0.28), (0, 0.60, -0.11), "metal", "#8d9094", 0.006, grain=1)
    p.solid((0.76, 0.29, 0.50), (0, 0.145, 0), "sheet_metal")


@piece(wall=True)
def fridge(p):
    """A round-shouldered cream fridge with chrome handles and things stuck to it."""
    w, d, h = 0.76, 0.70, 1.76
    col = "#ddd2b4"
    p.box((w, h - 0.06, d - 0.08), (0, 0.06 + (h - 0.06) / 2, -0.04), "satin", col, 0.045, seg=3)
    p.box((w - 0.06, 0.06, d - 0.16), (0, 0.03, -0.05), "paint", "#1c1c1c", 0, skip="-y")
    f = d / 2 - 0.08
    p.puff((w - 0.006, 0.42, 0.075), (0, h - 0.225, f + 0.040), "satin", col, 0.035, 0.004, seg=3, vary=0)
    p.puff((w - 0.006, 1.20, 0.075), (0, 0.705, f + 0.040), "satin", col, 0.035, 0.004, seg=3, vary=0)
    for y, ln in ((h - 0.30, 0.17), (1.10, 0.26)):
        p.tube([(w / 2 - 0.075, y - ln / 2, f + 0.070), (w / 2 - 0.075, y - ln / 2 + 0.02, f + 0.115), (w / 2 - 0.075, y + ln / 2 - 0.02, f + 0.115), (w / 2 - 0.075, y + ln / 2, f + 0.070)],
               0.011, "metal", CHROME, 8, smooth=2)
    p.box((0.17, 0.028, 0.008), (-0.20, h - 0.13, f + 0.081), "metal", CHROME, 0.003, cut=0)
    z = f + 0.0835
    for n, ww, hh, x, y, r in [("calendar", 0.17, 0.235, -0.16, 1.06, 1), ("photo3", 0.13, 0.098, 0.08, 1.14, -5), ("note", 0.085, 0.113, 0.055, 0.98, 6)]:
        p.pic(n, ww, hh, (x, y, z), (0, 0, r))
        p.cyl(0.010, 0.006, (x, y + hh * 0.42, z + 0.003), "satin", p.r.choice(["#b3261e", "#2f5f8a", "#c9a227"]), 8, 0.001, rot=(90, 0, 0))
    p.box((0.42, 0.13, 0.30), (-0.08, h + 0.065, -0.10), "weave", "#b98f5b", 0.018, seg=2)
    p.solid((w, h, d - 0.04), (0, h / 2, 0), "appliance")


@piece(contact=False, floor=False, wall=True)
def pan_rack(p):
    """Three iron pans on a rail. Origin at the rail, back on z 0."""
    p.box((0.60, 0.05, 0.018), (0, 0, 0.009), WAL, None, 0.004)
    for k, (x, r) in enumerate([(-0.19, 0.105), (0.02, 0.085), (0.20, 0.070)]):
        p.tube([(x, 0, 0.018), (x, -0.004, 0.040), (x, 0.016, 0.048)], 0.004, "metal", IRON, 5)
        p.tube([(x, -0.012, 0.036), (x, -0.13, 0.034)], [0.009, 0.012], "metal", IRON, 6)
        p.lathe([(0, 0), (r * 0.82, 0), (r, 0.036), (r * 0.95, 0.036), (r * 0.80, 0.007), (0, 0.007)], (x, -0.13 - r, 0.018), "metal", IRON, 18, rot=(90, 0, 0))


@piece(contact=False, floor=False)
def pendant(p):
    """An enamelled barn pendant on a cord. Origin at the ceiling; the shade's lip is 0.78 down."""
    p.cyl(0.055, 0.025, (0, -0.0125, 0), "metal", IRON, 14, 0.006)
    p.cyl(0.004, 0.50, (0, -0.27, 0), "satin", BLACK, 5, 0)
    p.lathe([(0.0, -0.50), (0.032, -0.50), (0.034, -0.56), (0.060, -0.585), (0.10, -0.62), (0.185, -0.735), (0.205, -0.78)][::-1], (0, 0, 0), "satin", "#2f4536", 24, sharp=75)
    p.lathe([(0.0, -0.575), (0.055, -0.592), (0.095, -0.628), (0.180, -0.738), (0.200, -0.78)], (0, 0, 0), "satin", "#ece6d4", 24, sharp=120)


@piece(contact=False, floor=False)
def pendant__lamp(p):
    p.ball(0.045, (0, -0.68, 0), "glow", "#ffe6b8", 12, 8, vary=0)


@piece(contact=False, floor=False)
def ceiling_globe(p):
    """A schoolhouse globe on a brass collar, close to the ceiling. Origin at the ceiling."""
    p.lathe([(0.070, 0), (0.074, -0.012), (0.058, -0.030), (0.040, -0.040), (0.040, -0.060), (0.066, -0.075), (0.066, -0.088), (0, -0.088)][::-1], (0, 0, 0), "metal", BRASS, 18)


@piece(contact=False, floor=False)
def ceiling_globe__lamp(p):
    p.lathe([(0, -0.235), (0.06, -0.228), (0.110, -0.200), (0.128, -0.160), (0.115, -0.120), (0.080, -0.096), (0.062, -0.084)], (0, 0, 0), "glow", "#fff0d2", 20, sharp=180, vary=0)


def _curtains(p, w, h, mat, col=None):
    """A rod with a gathered curtain either side. Origin at the window's middle top, back on z 0."""
    import bmesh
    y = 0.10
    p.tube([(-w / 2 - 0.20, y, 0.07), (w / 2 + 0.20, y, 0.07)], 0.010, "metal", IRON, 7)
    for s in (-1, 1):
        p.ball(0.020, (s * (w / 2 + 0.215), y, 0.07), "metal", IRON, 8, 6)
        p.tube([(s * (w / 2 + 0.17), y, 0.0), (s * (w / 2 + 0.17), y, 0.07)], 0.007, "metal", IRON, 5)
        n, cw = 22, 0.25
        x0 = s * (w / 2 + 0.17)
        bm = bmesh.new()
        rows = []
        for j, (t, k, amp) in enumerate([(0.0, 1.0, 0.016), (0.10, 0.94, 0.022), (0.55, 0.92, 0.026), (1.0, 1.05, 0.034)]):
            row = []
            for i in range(n + 1):
                u = i / n
                row.append(bm.verts.new((x0 - s * u * cw * k, y + 0.012 - t * h, 0.07 + amp * math.sin(u * TAU * 4.0 + 0.5 * j * (0.3)))))
            rows.append(row)
        for a, b in zip(rows, rows[1:]):
            for i in range(n):
                q = (a[i], b[i], b[i + 1], a[i + 1])
                bm.faces.new(q if s < 0 else q[::-1])
        p.emit(bm, "cloth2_" + mat if mat.startswith("plaid") else mat, col, sharp=180, uv=lambda c, _n: (c.x * 1.7 / 0.42, c.y / 0.42), vary=0)


@piece(contact=False, floor=False, wall=True, ao=0.12)
def curtains_red(p):
    _curtains(p, 1.0, 1.32, "plaid_red")


@piece(contact=False, floor=False, wall=True, ao=0.12)
def curtains_green(p):
    _curtains(p, 0.9, 1.32, "plaid_green")


# ================================================================ loft

@piece()
def sofa_plaid(p):
    _sofa(p, "plaid_green", None, 1.95, 0.92, 2, pillows=[(-0.55, "weave", "#d8c9a4", 9), (0.55, "leather", None, -8)], throw=(-1, "weave", "#b9a27c"))


@piece()
def trunk(p):
    """A steamer trunk for a coffee table."""
    w, h, d = 0.98, 0.42, 0.52
    p.box((w, h * 0.66, d), (0, h * 0.33 + 0.01, 0), WAL, "#d9c0a4", 0.006, grain=0)
    p.box((w, h * 0.32, d), (0, h * 0.84 + 0.008, 0), WAL, "#d9c0a4", 0.014, grain=0)
    for z in (-0.17, 0.0, 0.17):
        p.box((w + 0.012, 0.014, 0.05), (0, h + 0.012, z), OAK, "#c79a64", 0.004, grain=0)
    for x in (-0.30, 0.30):
        p.box((0.055, h + 0.022, d + 0.014), (x, h / 2 + 0.010, 0), "leather", "#c0926a", 0.004)
        p.box((0.045, 0.05, 0.010), (x, h * 0.66, d / 2 + 0.012), "metal", BRASS, 0.003, cut=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            for y in (0.045, h - 0.02):
                p.box((0.075, 0.075, 0.075), (sx * (w / 2 - 0.030), y, sz * (d / 2 - 0.030)), "metal", BRASS, 0.010, cut=0)
        p.tube([(sx * (w / 2), 0.24, -0.08), (sx * (w / 2 + 0.03), 0.22, -0.05), (sx * (w / 2 + 0.03), 0.22, 0.05), (sx * (w / 2), 0.24, 0.08)], 0.010, "leather", "#8a5a38", 6, smooth=2)
    p.box((0.09, 0.075, 0.014), (0, h * 0.68, d / 2 + 0.007), "metal", BRASS, 0.004, cut=0)
    t = h + 0.020
    p.box((0.30, 0.035, 0.22), (-0.22, t + 0.0175, 0.02), "satin", "#2f4536", 0.003, rot=(0, 14, 0), cut=0)
    p.box((0.27, 0.030, 0.20), (-0.22, t + 0.050, 0.02), "satin", "#5a241f", 0.003, rot=(0, -4, 0), cut=0)
    mug(p, 0.10, t, 0.10, "#e8e2d2", 20)
    with p.at((0.27, t, -0.04), (0, 30, 0)):
        p.box((0.05, 0.022, 0.17), (0, 0.011, 0), "satin", BLACK, 0.005, cut=0)
        for k in range(8):
            p.box((0.010, 0.003, 0.009), (-0.012 + 0.024 * (k % 2), 0.0235, -0.055 + 0.030 * (k // 2)), "satin", "#8d9094", 0, cut=0)
    p.solid((w, h + 0.02, d), (0, (h + 0.02) / 2, 0), "wood")


@piece(wall=True)
def media_console(p):
    """A low oak console, a picture-tube TV on it, a tape deck and tapes under."""
    w, h, d = 1.40, 0.50, 0.46
    c = "#c4935c"
    p.box((w, 0.032, d), (0, h - 0.016, 0), OAK, c, 0.006)
    p.box((w - 0.02, 0.028, d - 0.02), (0, 0.095, 0), OAK, c, 0.004)
    for x in (-w / 2 + 0.016, -0.235, 0.235, w / 2 - 0.016):
        p.box((0.028, h - 0.12, d - 0.015), (x, h / 2 + 0.03, 0), OAK, c, 0.004, grain=1)
    p.box((w - 0.04, h - 0.13, 0.010), (0, h / 2 + 0.03, -d / 2 + 0.010), OAK, "#8d6a42", 0, skip="-z")
    for x in (-1, 1):
        shaker(p, x * 0.462, h / 2 + 0.035, d / 2 - 0.008, 0.43, h - 0.145, OAK, c, handle=(-x * 0.17, 0.0, IRON))
        for z in (-1, 1):
            p.lathe([(0.014, 0), (0.024, 0.082)], (x * (w / 2 - 0.08), 0, z * (d / 2 - 0.07)), OAK, c, 8)
    p.box((0.42, 0.075, 0.30), (0, 0.150, 0.03), "satin", "#1f2022", 0.005)
    p.box((0.18, 0.030, 0.004), (-0.05, 0.158, 0.181), "satin", "#0b0c0d", 0, cut=0)
    p.box((0.05, 0.010, 0.004), (0.13, 0.156, 0.182), "glow", "#46d0a0", 0, cut=0, vary=0)
    p.box((0.44, 0.014, d - 0.06), (0, 0.28, 0), OAK, c, 0.003)
    x = -0.20
    while x < 0.19:                                             # tapes
        cc = p.r.choice(["#1c1c1e", "#5a241f", "#23384a", "#b9a27c", "#3a302a"])
        p.box((0.026, 0.19 * 0.55 + 0.0, 0.19), (x + 0.013, 0.287 + 0.052, 0.06), "satin", cc, 0.002, cut=0)
        x += 0.0275
    # The set.
    y0 = h
    p.box((0.72, 0.56, 0.10), (0.0, y0 + 0.31, 0.12), "satin", "#26272a", 0.022, seg=2)
    p.prism([(-0.33, 0.04), (0.33, 0.04), (0.33, 0.55), (-0.33, 0.55)], 0.12, (0, y0, 0.03), "satin", "#222326", 0.01)
    p.box((0.46, 0.38, 0.18), (0, y0 + 0.30, -0.10), "satin", "#1e1f22", 0.03, seg=1)
    p.puff((0.60, 0.44, 0.030), (0, y0 + 0.335, 0.163), "satin", "#14191b", 0.014, 0.012, seg=2)
    p.box((0.66, 0.028, 0.012), (0, y0 + 0.075, 0.172), "satin", "#17181a", 0.004)
    for k in range(5):
        p.box((0.022, 0.010, 0.006), (0.12 + k * 0.035, y0 + 0.075, 0.180), "satin", "#8d9094", 0.002, cut=0)
    p.box((0.44, 0.04, 0.26), (0, y0 + 0.02, 0.02), "satin", "#1c1d1f", 0.008)
    for s in (-1, 1):
        p.tube([(s * 0.02, y0 + 0.585, 0.0), (s * 0.20, y0 + 0.86, -0.02)], 0.0025, "metal", CHROME, 4)
    p.ball(0.030, (0, y0 + 0.592, 0.0), "satin", BLACK, 10, 5, sy=0.6)
    for s in (-1, 1):                                          # speakers
        p.box((0.17, 0.29, 0.17), (s * 0.55, y0 + 0.145, 0.02), WAL, None, 0.006, grain=1)
        p.box((0.15, 0.27, 0.006), (s * 0.55, y0 + 0.145, 0.106), "weave", "#2a2723", 0.002, cut=0)
    p.solid((w, h, d), (0, h / 2, 0), "cabinet")
    p.solid((0.72, 0.58, 0.36), (0, h + 0.29, 0.0), "crt")


@piece(wall=True)
def gear_locker(p):
    """A two-door steel locker, olive, vents and lever handles, cases on top."""
    w, h, d = 1.12, 1.82, 0.56
    c = "#565d44"
    p.box((w, h - 0.09, d), (0, 0.09 + (h - 0.09) / 2, 0), "satin", c, 0.008)
    p.box((w - 0.04, 0.09, d - 0.06), (0, 0.045, -0.01), "paint", "#23251d", 0, skip="-y")
    f = d / 2
    for s in (-1, 1):
        x = s * w / 4
        p.box((w / 2 - 0.022, h - 0.15, 0.020), (x, 0.09 + (h - 0.09) / 2, f + 0.010), "satin", c, 0.007)
        p.box((w / 2 - 0.13, h - 0.62, 0.006), (x, 0.92, f + 0.022), "satin", c, 0.003, skip="-z")
        for y0 in (1.60, 0.24):
            for k in range(5):
                p.box((0.26, 0.007, 0.010), (x, y0 + k * 0.026, f + 0.022), "satin", "#2b2e22", 0.002, rot=(24, 0, 0), cut=0)
        for y in (0.35, 0.95, 1.60):
            p.cyl(0.011, 0.09, (s * (w / 2 - 0.004), y, f + 0.012), "satin", c, 8, 0.002)
    p.box((0.045, 0.17, 0.012), (0.055, 0.98, f + 0.026), "metal", STEEL, 0.004, cut=0)
    p.box((0.024, 0.15, 0.020), (0.055, 0.945, f + 0.045), "metal", CHROME, 0.006, cut=0)
    p.cyl(0.012, 0.008, (0.055, 1.035, f + 0.035), "metal", BRASS, 10, 0.002, rot=(90, 0, 0))
    p.pic("med", 0.085, 0.085, (-0.10, 1.40, f + 0.0262), (0, 0, 0))
    t = h
    with p.at((-0.20, t, 0.0), (0, 4, 0)):                       # a hard rifle case
        p.box((0.62, 0.115, 0.32), (0, 0.0575, 0), "satin", "#1d1e20", 0.016, seg=2)
        p.box((0.625, 0.008, 0.325), (0, 0.062, 0), "satin", "#0f1011", 0, cut=0)
        for x in (-0.20, 0.20):
            p.box((0.05, 0.045, 0.012), (x, 0.062, 0.164), "metal", STEEL, 0.004, cut=0)
        p.tube([(-0.06, 0.055, 0.160), (-0.055, 0.050, 0.190), (0.055, 0.050, 0.190), (0.06, 0.055, 0.160)], 0.008, "satin", BLACK, 6, smooth=2)
    ammo_can(p, 0.35, t, 0.03, -8)
    p.solid((w, h, d), (0, h / 2, 0), "sheet_metal")


@piece()
def gear_bench(p):
    """A low bench with a packed duffel on it and boots under."""
    w, d = 1.20, 0.40
    p.box((w, 0.045, d), (0, 0.44, 0), PINE, "#c7a676", 0.008)
    for s in (-1, 1):
        for z in (-1, 1):
            p.beam((s * (w / 2 - 0.08), 0, z * (d / 2 - 0.03)), (s * (w / 2 - 0.13), 0.42, z * (d / 2 - 0.09)), 0.05, 0.05, PINE, "#b8935f", 0.007)
        p.box((0.035, 0.05, d - 0.16), (s * (w / 2 - 0.11), 0.24, 0), PINE, "#b8935f", 0.004)
    p.box((w - 0.24, 0.05, 0.028), (0, 0.24, 0), PINE, "#b8935f", 0.004)
    t = 0.4625
    with p.at((-0.16, t, 0.0), (0, 3, 0)):
        p.puff((0.68, 0.29, 0.31), (0, 0.145, 0), "weave", OLIVE, 0.125, 0.0, seg=4, sag=0.018)
        p.box((0.56, 0.007, 0.016), (0, 0.283, 0), "satin", "#22231c", 0, cut=0.1)
        for x in (-0.17, 0.17):
            p.box((0.035, 0.302, 0.322), (x, 0.146, 0), "weave", "#2f3324", 0.10, seg=3, cut=0)
        for z in (-1, 1):
            p.tube([(-0.17, 0.20, z * 0.150), (-0.10, 0.315, z * 0.075), (0.10, 0.315, z * 0.075), (0.17, 0.20, z * 0.150)], 0.011, "weave", "#2f3324", 6, smooth=3)
        p.box((0.20, 0.13, 0.02), (0, 0.13, 0.155), "weave", "#454b32", 0.008)
    p.puff((0.25, 0.055, 0.20), (0.40, t + 0.028, 0.0), "weave", "#8a7a55", 0.022, 0.004)
    p.puff((0.23, 0.045, 0.19), (0.40, t + 0.078, 0.0), "plaid_red", None, 0.020, 0.004)
    boot(p, 0.10, 0.02, 5, "#6d5334")
    boot(p, 0.23, 0.0, -4, "#6d5334")
    p.solid((w, 0.46, d), (0, 0.23, 0), "wood")
    p.solid((0.66, 0.27, 0.30), (-0.16, 0.60, 0), "upholstery")


@piece()
def armchair_plaid(p):
    _sofa(p, "plaid_red", None, 0.94, 0.88, 1, pillows=[(0.0, "weave", "#d8c9a4", 5)], h=0.92)


# ================================================================ bedroom

@piece(wall=True)
def bed_log(p):
    """A queen-sized log bed made up with a quilt. Its head is at the back (-z)."""
    W, L = 1.62, 2.16
    c = "#d8b27e"

    def log(a, b, r, **kw):
        a, b = [list(q) for q in (a, b)]
        p.tube([a, [(a[i] + b[i]) / 2 + p.r.uniform(-0.004, 0.004) for i in range(3)], b], [r * p.r.uniform(0.95, 1.05), r, r * p.r.uniform(0.93, 1.05)], PINE, c, 10, smooth=2, **kw)
    for z, h in ((-L / 2 + 0.07, 1.30), (L / 2 - 0.07, 0.82)):
        for s in (-1, 1):
            x = s * (W / 2 + 0.01)
            log((x, 0.0, z), (x, h, z), 0.066)
            p.ball(0.067, (x, h, z), PINE, c, 10, 6, sy=0.45)
        for y in ([0.62, 1.16] if h > 1 else [0.40, 0.70]):
            log((-W / 2, y, z), (W / 2, y, z), 0.048)
        y0, y1 = (0.64, 1.14) if h > 1 else (0.42, 0.68)
        for k in range(7):
            x = -W / 2 + W * (k + 1) / 8
            log((x, y0, z), (x, y1, z), 0.024)
    for s in (-1, 1):
        log((s * (W / 2 - 0.02), 0.30, -L / 2 + 0.07), (s * (W / 2 - 0.02), 0.30, L / 2 - 0.07), 0.055)
    p.puff((W - 0.10, 0.20, L - 0.26), (0, 0.36, 0), "weave", "#cfc6b2", 0.05, 0.0)
    p.puff((W - 0.08, 0.20, L - 0.24), (0, 0.52, 0), "weave", "#efe8d8", 0.06, 0.008)
    # The quilt: over the top and down both sides and the foot; its UVs run round the edge.
    qw, ql, drop, top = W + 0.03, 1.50, 0.34, 0.655
    z0 = L / 2 - 0.115 - ql / 2

    def quilt_uv(co, _n):
        down = max(0.0, top - 0.02 - (co.y + top - drop / 2))
        return (0.5 + (co.x + math.copysign(down if abs(co.x) > qw / 2 - 0.06 else 0.0, co.x)) / (qw + 2 * drop),
                0.5 - (co.z + (down if co.z > ql / 2 - 0.05 else 0.0)) / (ql + 0.45))
    p.puff((qw, drop, ql), (0, top - drop / 2, z0), "quilt", None, 0.055, 0.012, uv=quilt_uv, div=8, vary=0)
    p.puff((qw - 0.01, 0.055, 0.30), (0, top + 0.004, z0 - ql / 2 + 0.10), "weave", "#e9e0cc", 0.026, 0.006)
    for s in (-1, 1):
        p.puff((0.66, 0.17, 0.42), (s * 0.375, 0.70, -L / 2 + 0.37), "weave", "#efe8d8", 0.075, 0.03, rot=(-16, s * 3, 0), seg=3)
        p.puff((0.50, 0.15, 0.36), (s * 0.34, 0.77, -L / 2 + 0.54), "plaid_red", None, 0.065, 0.028, rot=(-38, s * -5, 0), seg=2)
    p.puff((qw + 0.015, 0.05, 0.42), (0, top + 0.012, L / 2 - 0.40), "plaid_red", None, 0.024, 0.006, div=6)
    for s in (-1, 1):
        p.puff((0.03, 0.26, 0.42), (s * (qw / 2 + 0.008), top - 0.12, L / 2 - 0.40), "plaid_red", None, 0.014, 0.002)
    p.solid((W + 0.10, 0.62, L - 0.10), (0, 0.33, 0), "mattress")
    p.solid((W + 0.14, 1.30, 0.13), (0, 0.65, -L / 2 + 0.07), "wood")
    p.solid((W + 0.14, 0.82, 0.13), (0, 0.41, L / 2 - 0.07), "wood")


@piece(wall=True)
def nightstand(p):
    w, h, d = 0.52, 0.60, 0.42
    c = "#d8b27e"
    p.box((w, 0.035, d), (0, h - 0.0175, 0), PINE, c, 0.008)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl(0.026, h - 0.035, (sx * (w / 2 - 0.045), (h - 0.035) / 2, sz * (d / 2 - 0.045)), PINE, c, 10, 0.005)
    p.box((w - 0.10, 0.17, d - 0.07), (0, h - 0.125, 0), PINE, c, 0.004)
    drawer(p, 0, h - 0.122, d / 2 - 0.035, w - 0.13, 0.135, PINE, "#e2c08e", 0.018, "knob", IRON)
    p.box((w - 0.08, 0.022, d - 0.08), (0, 0.17, 0), PINE, c, 0.004)
    for k, (cc, s) in enumerate([("#23384a", 0.24), ("#6b4a2c", 0.22), ("#7b7466", 0.20)]):
        p.box((s, 0.032, s * 0.72), (0.03, 0.198 + k * 0.033, 0.0), "satin", cc, 0.003, rot=(0, p.r.uniform(-12, 12), 0), cut=0)
    with p.at((0.15, h, 0.10), (0, -16, 0)):                      # an alarm clock
        p.box((0.13, 0.055, 0.07), (0, 0.0275, 0), "satin", "#1c1c1e", 0.008)
        p.box((0.095, 0.030, 0.003), (0, 0.030, 0.036), "satin", "#0c0a0a", 0, cut=0)
        for k, x in enumerate((-0.030, -0.014, 0.010, 0.026)):
            p.box((0.008, 0.018, 0.002), (x, 0.030, 0.0380), "glow", "#ff4a30", 0, cut=0, vary=0)
    p.solid((w, h, d), (0, h / 2, 0), "wood")


@piece(wall=True)
def dresser(p):
    """Six drawers and a mirror in a pine frame."""
    w, h, d = 1.36, 0.88, 0.50
    c = "#d8b27e"
    p.box((w + 0.03, 0.036, d + 0.02), (0, h - 0.018, 0.005), PINE, c, 0.009)
    p.box((w, h - 0.13, d - 0.02), (0, 0.095 + (h - 0.13) / 2, 0), PINE, c, 0.006)
    p.box((w - 0.04, 0.09, d - 0.06), (0, 0.05, 0), PINE, "#a98a5e", 0.006)
    ys = [(0.745, 0.15), (0.545, 0.21), (0.300, 0.25)]
    for s in (-1, 1):
        for y, hh in ys:
            drawer(p, s * (w / 4 - 0.004), y, d / 2 - 0.012, w / 2 - 0.05, hh, PINE, "#e2c08e", 0.020, "knob", IRON)
    with p.at((0, h, -d / 2 + 0.045), (-5, 0, 0)):
        W, H, r = 0.92, 0.80, 0.06
        for s in (-1, 1):
            p.box((r, H, 0.034), (s * (W - r) / 2, H / 2 + 0.03, 0), PINE, c, 0.008, grain=1)
            p.box((W - 2 * r, r, 0.034), (0, H / 2 + 0.03 + s * (H - r) / 2, 0), PINE, c, 0.008, grain=0)
        p.box((W - 2 * r + 0.004, H - 2 * r + 0.004, 0.006), (0, H / 2 + 0.03, 0.002), "mirror", "#c4ced2", 0, cut=0, vary=0)
    t = h
    p.box((0.30, 0.014, 0.20), (-0.44, t + 0.007, 0.06), WAL, None, 0.005)
    p.cyl(0.024, 0.09, (-0.50, t + 0.059, 0.03), "satin", "#5a7a86", 12, 0.006)
    p.cyl(0.018, 0.12, (-0.42, t + 0.074, 0.04), "satin", "#8a5a2c", 12, 0.006)
    p.cyl(0.026, 0.012, (-0.38, t + 0.020, 0.10), "metal", STEEL, 14, 0.003)
    with p.at((0.46, t, 0.02), (-8, -16, 0)):
        framed(p, "photo3", 0.17, 0.13, (0, 0.095, 0), mat=0.006, rail=0.020)
    with p.at((0.10, t, 0.11), (0, 30, 0)):                       # a felt hat, left here
        p.lathe([(0, 0.0), (0.160, 0.006), (0.165, 0.014), (0.10, 0.012), (0.094, 0.05), (0.086, 0.105), (0.05, 0.118), (0, 0.102)], (0, 0, 0), "weave", "#8a7350", 20, sharp=60, squash=0.86)
        p.lathe([(0.1015, 0.014), (0.099, 0.036)], (0, 0, 0), "satin", "#3a2a1c", 20, squash=0.86)
    p.solid((w, h, d), (0, h / 2, 0), "cabinet")


@piece()
def footlocker(p):
    """An olive army footlocker: steel edges, hasp, latches, rope handles."""
    w, h, d = 1.02, 0.44, 0.52
    c = "#5a6144"
    p.box((w, 0.30, d), (0, 0.155, 0), "satin", c, 0.004)
    p.box((w, 0.125, d), (0, 0.375, 0), "satin", c, 0.006)
    e = "#33372a"
    for y in (0.018, 0.293, 0.324, h - 0.016):
        for q in (-1, 1):
            p.box((w + 0.010, 0.026, 0.014), (0, y, q * (d / 2 - 0.001)), "metal", e, 0.003, cut=0.5)
            p.box((0.014, 0.026, d + 0.010), (q * (w / 2 - 0.001), y, 0), "metal", e, 0.003, cut=0.5)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.040, 0.27, 0.040), (sx * (w / 2 - 0.014), 0.155, sz * (d / 2 - 0.014)), "metal", e, 0.003, cut=0)
            p.box((0.040, 0.10, 0.040), (sx * (w / 2 - 0.014), 0.378, sz * (d / 2 - 0.014)), "metal", e, 0.003, cut=0)
        p.box((0.012, 0.03, 0.18), (sx * (w / 2 + 0.006), 0.235, 0), "metal", e, 0.003, cut=0)
        p.tube([(sx * (w / 2 + 0.010), 0.235, -0.07), (sx * (w / 2 + 0.035), 0.195, -0.05), (sx * (w / 2 + 0.035), 0.195, 0.05), (sx * (w / 2 + 0.010), 0.235, 0.07)], 0.009, "leather", "#6d4a30", 6, smooth=2)
    f = d / 2
    p.box((0.070, 0.115, 0.012), (0, 0.300, f + 0.008), "metal", STEEL, 0.004, cut=0)
    p.box((0.030, 0.030, 0.024), (0, 0.280, f + 0.020), "metal", BRASS, 0.004, cut=0)
    for x in (-0.33, 0.33):
        p.box((0.045, 0.085, 0.012), (x, 0.310, f + 0.008), "metal", STEEL, 0.004, cut=0)
        p.box((0.028, 0.050, 0.010), (x, 0.300, f + 0.017), "metal", STEEL, 0.003, cut=0)
    p.pic("locker", 0.36, 0.135, (0.0, 0.140, f + 0.0010))
    p.solid((w, h, d), (0, h / 2, 0), "wood")


@piece()
def rocking_chair(p):
    c = "#a8743f"
    for s in (-1, 1):
        x = s * 0.255
        pts = [(x, 0.085, -0.42), (x, 0.030, -0.22), (x, 0.016, 0.0), (x, 0.028, 0.22), (x, 0.075, 0.42)]
        p.tube(pts, 0.017, OAK, c, 8, smooth=4)
        p.lathe([(0.013, 0.02), (0.020, 0.10), (0.015, 0.20), (0.021, 0.30), (0.016, 0.42), (0.018, 0.64)], (x, 0, 0.21), OAK, c, 9)
        p.tube([(x, 0.028, -0.20), (x * 0.95, 0.40, -0.215), (x * 0.92, 0.76, -0.27), (x * 0.90, 1.12, -0.36)], [0.018, 0.020, 0.019, 0.014], OAK, c, 9, smooth=3)
        p.puff((0.075, 0.028, 0.50), (x * 1.02, 0.655, 0.0), OAK, c, 0.013, 0.0)
        for y in (0.16, 0.28):
            p.tube([(x, y, 0.21), (x * 0.97, y, -0.205)], 0.010, OAK, c, 6)
        for k in range(2):
            z = -0.05 + k * 0.13
            p.lathe([(0.008, 0.42), (0.013, 0.53), (0.008, 0.645)], (x * 0.99, 0, z), OAK, c, 7)
    for z, y in ((0.21, 0.20), (0.21, 0.32), (-0.205, 0.22)):
        p.tube([(-0.25, y, z), (0.25, y, z)], 0.010, OAK, c, 6)
    p.puff((0.54, 0.040, 0.48), (0, 0.415, 0.0), OAK, c, 0.018, 0.0, rot=(-3, 0, 0))
    for k in range(6):
        x = -0.17 + k * 0.068
        p.tube([(x, 0.42, -0.215), (x, 0.74, -0.262), (x, 1.02, -0.330)], [0.008, 0.012, 0.008], OAK, c, 6, smooth=2)
    p.prism([(-0.245, 0), (0.245, 0), (0.235, 0.09), (0.12, 0.125), (0, 0.135), (-0.12, 0.125), (-0.235, 0.09)], 0.022, (0, 1.00, -0.335), OAK, c, 0.006, rot=(-13, 0, 0))
    p.puff((0.46, 0.055, 0.42), (0, 0.460, 0.01), "plaid_green", None, 0.025, 0.014, rot=(-3, 0, 0))
    p.box((0.42, 0.44, 0.022), (0.02, 0.80, -0.255), "weave", "#7a2c26", 0.008, rot=(-14, 0, 0), cut=0.12)
    p.solid((0.54, 0.44, 0.50), (0, 0.24, 0), "wood")
    p.solid((0.50, 0.66, 0.07), (0, 0.79, -0.28), "wood")


# ================================================================ basement

@piece(wall=True)
def workbench(p):
    """The gunsmith's bench: heavy timber, drawers, a vise, a cleaning mat, tools on a pegboard."""
    w, h, d = 2.05, 0.92, 0.72
    c = "#c9a470"
    for k in range(4):
        p.box((w, 0.055, d / 4 - 0.002), (0, h - 0.0275, (k - 1.5) * d / 4), PINE, c, 0.004, grain=0, vary=0.10)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.095, h - 0.055, 0.095), (sx * (w / 2 - 0.07), (h - 0.055) / 2, sz * (d / 2 - 0.07)), PINE, "#b8935f", 0.007, grain=1)
        p.box((0.045, 0.12, d - 0.20), (sx * (w / 2 - 0.07), h - 0.12, 0), PINE, "#b8935f", 0.005)
        p.box((0.045, 0.09, d - 0.20), (sx * (w / 2 - 0.07), 0.19, 0), PINE, "#b8935f", 0.005)
    p.box((w - 0.20, 0.14, 0.035), (0, h - 0.128, -d / 2 + 0.06), PINE, "#b8935f", 0.005)
    p.box((w - 0.12, 0.028, d - 0.12), (0, 0.235, 0), PINE, "#b8935f", 0.005, grain=0)
    # Drawers along the front, right of the knee space.
    for k in range(3):
        x = -0.62 + k * 0.62
        p.box((0.58, 0.15, 0.50), (x, h - 0.135, 0.05), PINE, "#b8935f", 0.004)
        drawer(p, x, h - 0.135, d / 2 - 0.058, 0.56, 0.135, PINE, "#d6b684", 0.020, "pull", IRON)
    # Under it.
    ammo_can(p, -0.72, 0.249, 0.05, 3)
    ammo_can(p, -0.72, 0.434, 0.05, -5, 0.96)
    ammo_can(p, -0.40, 0.249, 0.04, -2)
    crate(p, 0.18, 0.249, 0.02, (0.56, 0.27, 0.36))
    carton(p, 0.72, 0.249, 0.02, (0.34, 0.24, 0.34), 6)
    t = h
    # The cleaning mat: solvent, oil, patches, brushes, a rod, a stripped slide's worth of small parts.
    p.box((0.80, 0.005, 0.44), (-0.08, t + 0.0025, 0.08), "weave", "#2f4a3f", 0.002, cut=0.3)
    p.box((0.74, 0.001, 0.38), (-0.08, t + 0.0055, 0.08), "weave", "#38584a", 0, cut=0, skip="-y")
    for x, r, hh, cc, lid in [(-0.42, 0.022, 0.09, "#c9a227", BLACK), (-0.36, 0.020, 0.075, "#b3261e", "#e8e2d2"), (-0.42, 0.018, 0.06, "#2f5f8a", BLACK)]:
        p.cyl(r, hh, (x, t + hh / 2 + 0.005, -0.10 if hh != 0.06 else 0.0), "satin", cc, 12, 0.005)
        p.cyl(r * 0.5, 0.022, (x, t + hh + 0.016, -0.10 if hh != 0.06 else 0.0), "satin", lid, 8, 0.003)
    p.tube([(-0.30, t + 0.011, 0.24), (0.26, t + 0.011, 0.20)], 0.0032, "metal", BRASS, 6)
    p.cyl(0.011, 0.09, (0.29, t + 0.014, 0.198), OAK, "#a8743f", 8, 0.004, rot=(0, 4, 90))
    for k in range(4):
        with p.at((-0.20 + k * 0.055, t + 0.010, 0.05), (0, 12, 0)):
            p.cyl(0.004, 0.07, (0, 0, 0), "metal", STEEL, 6, 0, rot=(90, 0, 0))
            p.cyl(0.008, 0.035, (0, 0.002, -0.05), "satin", ["#c9a227", BLACK, "#b08d4a", "#e8e2d2"][k], 8, 0.002, rot=(90, 0, 0))
    p.box((0.13, 0.012, 0.09), (0.18, t + 0.011, 0.02), "metal", STEEL, 0.004, cut=0)
    for k in range(7):
        p.cyl(0.004, p.r.uniform(0.012, 0.03), (0.18 + p.r.uniform(-0.05, 0.05), t + 0.021, 0.02 + p.r.uniform(-0.03, 0.03)), "metal", "#3c3e40", 6, 0, rot=(90, p.r.uniform(0, 180), 0))
    p.box((0.10, 0.018, 0.10), (0.06, t + 0.014, -0.08), "weave", "#ece6d6", 0.004, rot=(0, 10, 0), cut=0)
    # A bench vise on the front corner.
    with p.at((0.72, t, 0.17), (0, 0, 0)):
        v = "#3d5663"
        p.cyl(0.075, 0.028, (0, 0.014, 0), "satin", v, 14, 0.005)
        p.box((0.075, 0.075, 0.17), (0, 0.065, 0.01), "satin", v, 0.010)
        p.box((0.150, 0.085, 0.045), (0, 0.120, -0.035), "satin", v, 0.010)
        p.box((0.150, 0.085, 0.040), (0, 0.120, 0.050), "satin", v, 0.010)
        for z in (-0.010, 0.027):
            p.box((0.140, 0.030, 0.008), (0, 0.148, z), "metal", STEEL, 0.002, cut=0)
        p.cyl(0.013, 0.14, (0, 0.085, 0.13), "metal", STEEL, 10, 0.003, rot=(90, 0, 0))
        p.tube([(-0.085, 0.085, 0.185), (0.085, 0.085, 0.185)], 0.006, "metal", STEEL, 6)
        for s in (-1, 1):
            p.ball(0.010, (s * 0.088, 0.085, 0.185), "metal", STEEL, 7, 5)
    # Parts bins at the back left.
    for k in range(4):
        x = -0.88 + (k % 2) * 0.135
        y = t + (k // 2) * 0.085
        p.box((0.125, 0.075, 0.16), (x, y + 0.0375, -0.24), "satin", ["#8d2f28", "#c9a227", "#2f5f8a", "#8d2f28"][k], 0.004, cut=0)
        p.box((0.105, 0.004, 0.13), (x, y + 0.074, -0.235), "paint", "#26241f", 0, cut=0)
    # Pegboard, with outlines of order.
    bz = -d / 2 + 0.012
    p.box((w, 0.98, 0.014), (0, t + 0.51, bz), "pegboard", None, 0, cut=0.3, skip="-z")
    for s in (-1, 1):
        p.box((0.05, 1.02, 0.028), (s * (w / 2 - 0.025), t + 0.51, bz + 0.004), PINE, "#b8935f", 0.004, grain=1)
        p.box((w - 0.10, 0.05, 0.028), (0, t + 0.51 + s * 0.485, bz + 0.004), PINE, "#b8935f", 0.004, grain=0)
    f = bz + 0.022
    for k in range(6):                                           # wrenches, big to small
        x, s = -0.86 + k * 0.062, 1.0 - k * 0.09
        p.beam((x, t + 0.80, f), (x, t + 0.80 - 0.21 * s, f), 0.014 * s + 0.003, 0.006, "metal", STEEL, 0.002)
        p.cyl(0.017 * s, 0.008, (x, t + 0.80, f), "metal", STEEL, 9, 0.002, rot=(90, 0, 0))
        p.cyl(0.015 * s, 0.008, (x, t + 0.80 - 0.21 * s, f), "metal", STEEL, 9, 0.002, rot=(90, 0, 0))
    for k in range(6):                                           # screwdrivers
        x = -0.40 + k * 0.052
        p.cyl(0.012, 0.085, (x, t + 0.80, f + 0.006), "satin", ["#b3261e", "#c9a227", "#1c1c1e"][k % 3], 8, 0.004)
        p.cyl(0.0032, 0.13 - k * 0.010, (x, t + 0.80 - 0.0425 - (0.13 - k * 0.010) / 2, f + 0.006), "metal", STEEL, 6, 0)
    for k, x in enumerate((0.02, 0.17)):                        # hammers
        p.cyl(0.012, 0.27, (x, t + 0.665, f + 0.010), OAK, "#c79a64", 8, 0.004)
        p.box((0.105 - 0.02 * k, 0.030, 0.030), (x, t + 0.81, f + 0.010), "metal", IRON if k == 0 else BRASS, 0.006, cut=0)
    for s in (-1, 1):                                            # pliers
        p.tube([(0.30 + s * 0.006, t + 0.82, f), (0.30 - s * 0.008, t + 0.77, f), (0.30 + s * 0.032, t + 0.70, f), (0.30 + s * 0.022, t + 0.63, f)], [0.006, 0.009, 0.007, 0.007], "satin", "#b3261e", 6, smooth=2)
    with p.at((0.60, t + 0.72, f + 0.004), (0, 0, -8)):         # a hand saw
        p.prism([(-0.20, 0.02), (0.20, -0.045), (0.20, 0.045), (-0.20, 0.045)], 0.003, (0, 0, 0), "metal", STEEL, 0)
        p.prism([(0.19, -0.055), (0.29, -0.045), (0.30, 0.050), (0.19, 0.052)], 0.018, (0, 0, 0), OAK, "#a8743f", 0.005)
    p.lathe([(0.030, -0.012), (0.052, -0.012), (0.052, 0.012), (0.030, 0.012)], (-0.80, t + 0.40, f + 0.010), "satin", "#8a8d90", 16, rot=(90, 0, 0))
    p.lathe([(0.030, -0.012), (0.050, -0.012), (0.050, 0.012), (0.030, 0.012)], (-0.67, t + 0.40, f + 0.010), "satin", "#c9a227", 16, rot=(90, 0, 0))
    p.pic("target", 0.24, 0.32, (0.80, t + 0.32, bz + 0.0085), (0, 0, 2))
    p.pic("paper", 0.17, 0.17, (0.60, t + 0.30, bz + 0.0085), (0, 0, -3))
    p.box((0.74, 0.022, 0.13), (-0.10, t + 0.42, -d / 2 + 0.078), PINE, c, 0.004, grain=0)
    for k in range(6):
        p.cyl(0.024, 0.09 + 0.02 * (k % 3), (-0.40 + k * 0.075, t + 0.431 + (0.09 + 0.02 * (k % 3)) / 2, -d / 2 + 0.078), "satin", ["#8d2f28", "#e8e2d2", "#2f5f8a", "#4d5338", "#c9a227", "#1c1c1e"][k], 10, 0.006)
    p.box((0.13, 0.085, 0.09), (0.14, t + 0.474, -d / 2 + 0.075), "satin", "#a98258", 0.003, cut=0)
    p.solid((w, 0.08, d), (0, h - 0.04, 0), "wood")
    p.solid((w - 0.06, h - 0.08, d - 0.08), (0, (h - 0.08) / 2, 0), "wood")
    p.solid((w, 1.0, 0.03), (0, h + 0.5, -d / 2 + 0.015), "wood")


@piece(contact=False)
def lamp_clamp(p):
    """A swing-arm bench lamp. Origin where it's clamped."""
    p.cyl(0.028, 0.03, (0, 0.015, 0), "satin", "#8d2f28", 12, 0.005)
    p.tube([(0, 0.03, 0), (0.0, 0.31, -0.10)], 0.008, "satin", "#8d2f28", 6)
    p.tube([(0, 0.31, -0.10), (0.0, 0.50, 0.20)], 0.008, "satin", "#8d2f28", 6)
    p.cyl(0.016, 0.03, (0, 0.31, -0.10), "metal", STEEL, 10, 0.003, rot=(0, 0, 90))
    with p.at((0, 0.49, 0.23), (24, 0, 0)):
        p.lathe([(0.095, -0.11), (0.078, -0.05), (0.034, 0.0), (0.028, 0.05), (0, 0.055)], (0, 0, 0), "satin", "#8d2f28", 18, sharp=70)
        p.lathe([(0.0, -0.02), (0.032, -0.015), (0.073, -0.055), (0.091, -0.11)], (0, 0, 0), "satin", "#efe8d6", 18, sharp=120)


@piece(contact=False, floor=False)
def lamp_clamp__lamp(p):
    with p.at((0, 0.49, 0.23), (24, 0, 0)):
        p.ball(0.030, (0, -0.062, 0), "glow", "#ffeccc", 10, 6, vary=0)


@piece()
def tool_chest(p):
    """A red roll cab with a top chest."""
    w, d = 0.72, 0.48
    c = "#8d1f1a"
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.cyl(0.045, 0.030, (sx * (w / 2 - 0.07), 0.045, sz * (d / 2 - 0.07)), "satin", BLACK, 12, 0.006, rot=(0, 0, 90))
            p.box((0.05, 0.03, 0.06), (sx * (w / 2 - 0.07), 0.090, sz * (d / 2 - 0.07)), "metal", STEEL, 0.003, cut=0)
    p.box((w, 0.62, d), (0, 0.415, 0), "satin", c, 0.010)
    p.box((w + 0.01, 0.020, d + 0.01), (0, 0.735, 0), "satin", BLACK, 0.005)
    p.box((w - 0.05, 0.36, d - 0.07), (0, 0.925, -0.015), "satin", c, 0.010)
    p.box((w - 0.045, 0.035, d - 0.065), (0, 1.120, -0.015), "satin", c, 0.012)
    f = d / 2
    for y, h in [(0.660, 0.085), (0.565, 0.085), (0.430, 0.165), (0.225, 0.215)]:
        p.box((w - 0.06, h, 0.014), (0, y, f + 0.006), "satin", "#9c251f", 0.004, skip="-z")
        p.box((w - 0.10, 0.018, 0.022), (0, y + h / 2 - 0.016, f + 0.020), "metal", CHROME, 0.005, cut=0)
    g = d / 2 - 0.05
    for y, h in [(1.050, 0.070), (0.970, 0.070), (0.890, 0.070), (0.800, 0.085)]:
        p.box((w - 0.10, h, 0.014), (0, y, g + 0.006), "satin", "#9c251f", 0.004, skip="-z")
        p.box((w - 0.14, 0.015, 0.020), (0, y + h / 2 - 0.014, g + 0.018), "metal", CHROME, 0.004, cut=0)
    p.tube([(w / 2, 0.66, -0.14), (w / 2 + 0.045, 0.66, -0.14), (w / 2 + 0.045, 0.66, 0.14), (w / 2, 0.66, 0.14)], 0.010, "metal", CHROME, 7)
    t = 1.138
    p.cyl(0.028, 0.16, (-0.20, t + 0.08, -0.05), "satin", "#2f5f8a", 12, 0.008)
    p.box((0.20, 0.05, 0.12), (0.10, t + 0.025, 0.0), "satin", "#c9a227", 0.008, rot=(0, 14, 0), cut=0)
    p.solid((w, 0.74, d), (0, 0.37, 0), "sheet_metal")
    p.solid((w - 0.05, 0.40, d - 0.07), (0, 0.94, -0.015), "sheet_metal")


@piece(wall=True)
def gun_safe(p):
    """A tall steel safe: a thick door, a dial, a five-spoke handle, hinges, a pinstripe."""
    w, h, d = 1.02, 1.62, 0.64
    c = "#26302b"
    p.box((w, h - 0.04, d), (0, 0.04 + (h - 0.04) / 2, 0), "satin", c, 0.014, seg=2)
    p.box((w - 0.08, 0.04, d - 0.08), (0, 0.02, 0), "paint", "#101211", 0, skip="-y")
    f = d / 2
    p.box((w - 0.10, h - 0.16, 0.050), (0.0, 0.04 + (h - 0.04) / 2, f + 0.024), "satin", c, 0.014, seg=2)
    p.box((w - 0.085, h - 0.145, 0.004), (0.0, 0.04 + (h - 0.04) / 2, f + 0.003), "metal", CHROME, 0, cut=0)
    z = f + 0.0500
    W, H, cy = w - 0.22, h - 0.30, 0.04 + (h - 0.04) / 2
    for s in (-1, 1):                                            # gold line
        p.box((0.006, H, 0.0012), (s * W / 2, cy, z), "metal", BRASS, 0, cut=0, skip="-z")
        p.box((W, 0.006, 0.0012), (0, cy + s * H / 2, z), "metal", BRASS, 0, cut=0, skip="-z")
    hx_ = 0.20
    p.cyl(0.066, 0.022, (hx_, 1.14, z + 0.011), "metal", CHROME, 24, 0.006, rot=(90, 0, 0))
    p.pic("dial", 0.112, 0.112, (hx_, 1.14, z + 0.0226))
    p.cyl(0.026, 0.024, (hx_, 1.14, z + 0.034), "satin", BLACK, 14, 0.005, rot=(90, 0, 0))
    p.cyl(0.036, 0.040, (hx_, 0.90, z + 0.020), "metal", CHROME, 16, 0.006, rot=(90, 0, 0))
    for k in range(5):
        a = TAU * k / 5 + math.pi / 2
        q = (hx_ + 0.115 * math.cos(a), 0.90 + 0.115 * math.sin(a), z + 0.048)
        p.tube([(hx_ + 0.02 * math.cos(a), 0.90 + 0.02 * math.sin(a), z + 0.036), q], [0.010, 0.008], "metal", CHROME, 7)
        p.ball(0.016, q, "metal", CHROME, 9, 6)
    for y in (0.32, 1.32):
        p.cyl(0.020, 0.15, (-w / 2 + 0.045, y, f + 0.026), "metal", CHROME, 12, 0.004)
    p.box((0.20, 0.050, 0.003), (-0.17, 1.34, z + 0.001), "metal", BRASS, 0.001, cut=0)
    ammo_can(p, -0.28, h, 0.0, 6)
    with p.at((0.18, h, 0.02), (0, -20, 0)):                      # ear defenders
        p.tube([(-0.085, 0.045, 0), (-0.080, 0.13, 0), (0, 0.175, 0), (0.080, 0.13, 0), (0.085, 0.045, 0)], 0.008, "satin", BLACK, 6, smooth=3)
        for s in (-1, 1):
            p.puff((0.050, 0.095, 0.075), (s * 0.085, 0.050, 0), "satin", "#8d2f28", 0.022, 0.0)
    p.solid((w, h, d + 0.05), (0, h / 2, 0.025), "steel")


@piece()
def shelving(p):
    """Steel storage shelves, 2.4 m wide, loaded."""
    w, h, d = 2.40, 1.88, 0.50
    c = "#5d646a"
    for x in (-w / 2 + 0.02, 0.0, w / 2 - 0.02):
        for z in (-1, 1):
            p.box((0.040, h, 0.004), (x, h / 2, z * (d / 2 - 0.002)), "satin", c, 0, cut=0.5)
            p.box((0.004, h, 0.040), (x + (0.018 if x > 0 else -0.018 if x < 0 else 0.0), h / 2, z * (d / 2 - 0.022)), "satin", c, 0, cut=0.5)
            for k in range(16):
                p.box((0.010, 0.022, 0.0012), (x, 0.10 + k * 0.112, z * (d / 2 + 0.0002)), "paint", "#17191b", 0, cut=0)
    levels = [0.12, 0.58, 1.04, 1.50]
    for y in levels:
        for z in (-1, 1):
            p.box((w, 0.050, 0.020), (0, y - 0.012, z * (d / 2 - 0.014)), "satin", "#b0562a", 0.003, cut=0.6)
        p.box((w - 0.03, 0.016, d - 0.05), (0, y + 0.006, 0), PINE, "#c9b088", 0.002, grain=0)
    t = [y + 0.014 for y in levels]
    # Floor level: heavy things.
    crate(p, -0.86, t[0], 0.0, (0.60, 0.30, 0.40), 2)
    ammo_can(p, -0.36, t[0], 0.05, 2)
    ammo_can(p, -0.36, t[0] + 0.187, 0.05, -4)
    with p.at((0.18, t[0], 0.0), (0, 3, 0)):                      # a jerry can
        p.box((0.165, 0.37, 0.33), (0, 0.185, 0), "satin", "#4d5338", 0.022, seg=2)
        for z in (-0.085, 0.0, 0.085):
            p.tube([(0, 0.365, z - 0.04), (0, 0.405, z - 0.03), (0, 0.405, z + 0.03), (0, 0.365, z + 0.04)], 0.007, "satin", "#4d5338", 5)
        for s in (-1, 1):
            p.beam((s * 0.0835, 0.06, -0.12), (s * 0.0835, 0.30, 0.12), 0.012, 0.004, "satin", "#3d432c", 0.001)
            p.beam((s * 0.0835, 0.30, -0.12), (s * 0.0835, 0.06, 0.12), 0.012, 0.004, "satin", "#3d432c", 0.001)
    crate(p, 0.72, t[0], 0.0, (0.66, 0.27, 0.40), -2)
    # Second: cartons, a cooler.
    carton(p, -0.92, t[1], 0.0, (0.44, 0.30, 0.38), 3)
    carton(p, -0.44, t[1], 0.02, (0.36, 0.22, 0.34), -4)
    carton(p, -0.45, t[1] + 0.22, 0.02, (0.30, 0.14, 0.28), 6, True, "#b8956a")
    with p.at((0.36, t[1], 0.0), (0, -3, 0)):
        p.box((0.52, 0.27, 0.34), (0, 0.135, 0), "satin", "#8d2f28", 0.020, seg=2)
        p.box((0.54, 0.065, 0.36), (0, 0.300, 0), "satin", "#e8e2d2", 0.018, seg=2)
        p.box((0.11, 0.035, 0.012), (0, 0.265, 0.176), "satin", "#e8e2d2", 0.004, cut=0)
    carton(p, 0.93, t[1], 0.0, (0.40, 0.33, 0.36), 2)
    # Third: ammo, first aid, water.
    for k, x in enumerate((-1.00, -0.68)):
        ammo_can(p, x, t[2], 0.06, 3 - 5 * k)
        ammo_can(p, x, t[2] + 0.187, 0.06, -3 + 4 * k, 0.94, "#3f3a33", False)
    with p.at((-0.27, t[2], 0.03), (0, 4, 0)):
        p.box((0.36, 0.23, 0.18), (0, 0.115, 0), "satin", "#e8e6de", 0.014, seg=2)
        p.pic("med", 0.13, 0.13, (0, 0.115, 0.0907))
        p.tube([(-0.06, 0.23, 0), (-0.05, 0.262, 0), (0.05, 0.262, 0), (0.06, 0.23, 0)], 0.007, "satin", "#1c1c1e", 6)
    for k in range(3):
        x = 0.20 + k * 0.155
        p.lathe([(0, 0), (0.066, 0), (0.070, 0.015), (0.070, 0.19), (0.045, 0.235), (0.018, 0.250), (0.018, 0.272), (0, 0.273)], (x, t[2], 0.02), "satin", "#a9c4cf", 14)
        p.cyl(0.021, 0.018, (x, t[2] + 0.268, 0.02), "satin", "#2f5f8a", 10, 0.003)
        p.box((0.02, 0.09, 0.142), (x, t[2] + 0.10, 0.02), "satin", "#e6ebec", 0, cut=0)
    carton(p, 0.92, t[2], 0.0, (0.42, 0.26, 0.36), -3)
    # Top: rope, blankets, a duffel, paint.
    for k in range(5):
        p.tube([(-0.96 + 0.13 * math.cos(TAU * i / 18), t[3] + 0.014 + k * 0.022, 0.02 + 0.13 * math.sin(TAU * i / 18)) for i in range(18)], 0.012, "weave", "#b7a27a", 6, closed=True)
    for k, cc in enumerate(["#4d5338", "#7a6a48", "#4d5338"]):
        p.puff((0.44, 0.065, 0.34), (-0.46, t[3] + 0.033 + k * 0.064, 0.0), "weave", cc, 0.028, 0.004)
    p.puff((0.62, 0.25, 0.30), (0.20, t[3] + 0.125, 0.0), "weave", "#2f3a45", 0.11, 0.0, seg=3)
    for x in (0.05, 0.35):
        p.box((0.032, 0.262, 0.312), (x, t[3] + 0.126, 0), "weave", "#1c2229", 0.09, seg=2, cut=0)
    for k, cc in enumerate(["#2f4536", "#e8e2d2", "#8d2f28"]):
        x = 0.68 + k * 0.185
        p.cyl(0.082, 0.185, (x, t[3] + 0.0925, 0.02), "metal", "#9a9da1", 16, 0.004)
        p.cyl(0.083, 0.07, (x, t[3] + 0.08, 0.02), "satin", cc, 16, 0)
        p.cyl(0.085, 0.008, (x, t[3] + 0.186, 0.02), "metal", "#9a9da1", 16, 0.002)
    p.solid((w, 0.40, d), (0, 0.24, 0), "sheet_metal")
    for y in levels[1:]:
        p.solid((w, 0.05, d), (0, y - 0.01, 0), "sheet_metal")
        p.solid((w - 0.1, 0.24, d - 0.12), (0, y + 0.135, 0), "wood")
    p.solid((w, h, 0.03), (0, h / 2, -d / 2 + 0.015), "sheet_metal")


@piece()
def water_heater(p):
    p.cyl(0.27, 1.36, (0, 0.78, 0), "satin", "#d9d6cc", 24, 0.020)
    p.cyl(0.275, 0.012, (0, 0.34, 0), "satin", "#9a978d", 24, 0)
    p.cyl(0.275, 0.012, (0, 1.18, 0), "satin", "#9a978d", 24, 0)
    for k in range(3):
        a = TAU * k / 3 + 0.5
        p.cyl(0.020, 0.10, (0.20 * math.cos(a), 0.05, 0.20 * math.sin(a)), "metal", IRON, 8, 0)
    p.box((0.16, 0.22, 0.05), (0, 0.24, 0.262), "satin", "#3a3c3e", 0.006)
    p.cyl(0.026, 0.02, (0.03, 0.27, 0.297), "satin", "#b3261e", 10, 0.004, rot=(90, 0, 0))
    p.box((0.22, 0.30, 0.004), (0, 0.80, 0.270), "satin", "#d8b24a", 0, cut=0)
    p.pic("paper", 0.17, 0.20, (0, 0.80, 0.2728))
    p.cyl(0.050, 0.98, (0, 1.95, 0), "metal", "#9a9da1", 12, 0)
    p.lathe([(0.13, 0), (0.055, 0.10)], (0, 1.46, 0), "metal", "#9a9da1", 14)
    for s, cc in ((-1, "#b06a3a"), (1, "#b06a3a")):
        p.tube([(s * 0.16, 1.46, 0), (s * 0.16, 1.80, 0), (s * 0.16, 2.43, 0)], 0.011, "metal", cc, 7)
        p.cyl(0.018, 0.03, (s * 0.16, 1.50, 0), "metal", BRASS, 8, 0.004)
    p.cyl(0.010, 0.55, (0.22, 1.0, 0.14), "metal", "#b06a3a", 6, 0)
    p.solid((0.52, 1.46, 0.52), (0, 0.73, 0), "sheet_metal")


@piece(wall=True)
def washer_dryer(p):
    """The two white machines side by side, a basket of washing, soap."""
    for s, kind in ((-1, "w"), (1, "d")):
        x = s * 0.35
        p.box((0.68, 0.88, 0.64), (x, 0.47, 0), "satin", "#e4e2da", 0.014, seg=2)
        p.box((0.62, 0.03, 0.56), (x, 0.015, 0), "paint", "#1c1c1c", 0, skip="-y")
        p.box((0.68, 0.17, 0.10), (x, 0.985, -0.27), "satin", "#e4e2da", 0.014, seg=2)
        p.box((0.60, 0.10, 0.004), (x, 0.99, -0.2185), "satin", "#8d9094", 0, cut=0)
        p.cyl(0.030, 0.03, (x + 0.17, 0.99, -0.203), "metal", CHROME, 14, 0.006, rot=(90, 0, 0))
        for k in range(3):
            p.cyl(0.013, 0.02, (x - 0.20 + k * 0.07, 0.99, -0.208), "satin", BLACK, 10, 0.004, rot=(90, 0, 0))
        if kind == "w":
            p.box((0.58, 0.012, 0.46), (x, 0.913, 0.05), "satin", "#efede6", 0.005)
            p.box((0.12, 0.012, 0.02), (x, 0.918, 0.285), "satin", "#b9b7ae", 0.004, cut=0)
        else:
            p.box((0.46, 0.42, 0.014), (x, 0.52, 0.325), "satin", "#efede6", 0.010, seg=2)
            p.box((0.10, 0.03, 0.02), (x - 0.16, 0.52, 0.338), "satin", "#b9b7ae", 0.006, cut=0)
    with p.at((0.36, 0.912, 0.06), (0, 5, 0)):
        p.lathe([(0, 0), (0.17, 0), (0.215, 0.22), (0.225, 0.22), (0.205, 0.02), (0, 0.01)][:4] + [(0.205, 0.21), (0.16, 0.05), (0, 0.05)], (0, 0, 0), "weave", "#b98f5b", 18, squash=0.72)
        p.puff((0.28, 0.12, 0.18), (-0.03, 0.18, 0.01), "weave", "#d8d3c4", 0.05, 0.01, rot=(0, 20, 6))
        p.puff((0.22, 0.11, 0.16), (0.07, 0.20, -0.02), "plaid_red", None, 0.05, 0.01, rot=(0, -18, -8))
    p.box((0.16, 0.24, 0.09), (-0.52, 1.03, -0.05), "satin", "#c9612a", 0.006, rot=(0, 12, 0), cut=0)
    p.solid((1.40, 0.92, 0.66), (0, 0.46, 0), "appliance")


@piece()
def ammo_stack(p):
    """Crates and cans by the wall."""
    crate(p, -0.04, 0.0, 0.0, (0.74, 0.30, 0.42), 2)
    crate(p, 0.02, 0.306, -0.01, (0.70, 0.28, 0.40), -5)
    ammo_can(p, -0.16, 0.592, 0.02, 10)
    ammo_can(p, 0.18, 0.592, -0.02, -14, 1.0, "#3f3a33", False)
    ammo_can(p, 0.58, 0.0, 0.05, 80)
    p.solid((0.78, 0.59, 0.44), (0, 0.295, 0), "wood_crate")
    p.solid((0.32, 0.20, 0.32), (0.58, 0.10, 0.05), "sheet_metal")


@piece(contact=True)
def punching_bag(p):
    """A heavy bag on a chain from the joists (2.44 m up)."""
    p.cyl(0.165, 1.00, (0, 1.16, 0), "leather", "#b4533c", 18, 0.030)
    for y in (0.76, 1.56):
        p.cyl(0.168, 0.05, (0, y, 0), "satin", BLACK, 18, 0.004)
    p.cyl(0.1685, 0.13, (0, 1.20, 0), "satin", "#a9a9a5", 18, 0.002)
    for k in range(4):
        a = TAU * k / 4 + 0.4
        p.tube([(0.15 * math.cos(a), 1.655, 0.15 * math.sin(a)), (0, 1.98, 0)], 0.006, "metal", STEEL, 5)
    for k in range(9):
        p.box((0.020, 0.050, 0.008), (0, 2.01 + k * 0.045, 0), "metal", STEEL, 0.003, rot=(0, 90 * (k % 2), 0), cut=0)
    p.box((0.12, 0.012, 0.12), (0, 2.432, 0), "metal", IRON, 0.002, cut=0)
    p.solid((0.30, 1.00, 0.30), (0, 1.16, 0), "upholstery")


@piece()
def weight_bench(p):
    """A flat bench, a loaded bar on its uprights. The head end is -z."""
    for z in (-0.35, 0.42):
        p.box((0.40, 0.045, 0.05), (0, 0.0225, z), "satin", "#2b2d2f", 0.006, cut=0)
        p.box((0.05, 0.36, 0.05), (0, 0.22, z), "satin", "#2b2d2f", 0.006, cut=0)
    p.box((0.05, 0.05, 0.92), (0, 0.375, 0.02), "satin", "#2b2d2f", 0.006)
    p.puff((0.29, 0.085, 1.16), (0, 0.442, 0.06), "leather", "#5a5552", 0.030, 0.006, vary=0)
    for s in (-1, 1):
        p.box((0.05, 1.02, 0.05), (s * 0.46, 0.51, -0.42), "satin", "#2b2d2f", 0.006)
        p.box((0.06, 0.045, 0.50), (s * 0.46, 0.0225, -0.38), "satin", "#2b2d2f", 0.006)
        p.box((0.05, 0.05, 0.10), (s * 0.46, 1.00, -0.375), "satin", "#2b2d2f", 0.006, cut=0)
        p.box((0.05, 0.075, 0.018), (s * 0.46, 1.035, -0.335), "satin", "#2b2d2f", 0.004, cut=0)
    p.box((0.92, 0.05, 0.05), (0, 0.24, -0.42), "satin", "#2b2d2f", 0.006)
    p.cyl(0.014, 1.96, (0, 1.042, -0.375), "metal", CHROME, 10, 0.003, rot=(0, 0, 90))
    for s in (-1, 1):
        for k, (r, t) in enumerate([(0.215, 0.040), (0.215, 0.040), (0.155, 0.030)]):
            x = s * (0.70 + k * 0.045)
            p.lathe([(0.03, -t / 2), (r - 0.03, -t / 2 + 0.008), (r - 0.022, -t / 2), (r - 0.004, -t / 2), (r, -t / 2 + 0.005), (r, t / 2 - 0.005), (r - 0.004, t / 2), (r - 0.022, t / 2),
                     (r - 0.03, t / 2 - 0.008), (0.03, t / 2)], (x, 1.042, -0.375), "satin", "#26282a", 22, rot=(0, 0, 90))
        p.cyl(0.028, 0.03, (s * 0.835, 1.042, -0.375), "metal", STEEL, 10, 0.004, rot=(0, 0, 90))
    p.solid((0.32, 0.48, 1.16), (0, 0.24, 0.06), "upholstery")
    p.solid((1.76, 0.42, 0.42), (0, 1.02, -0.375), "steel")


@piece(contact=False)
def rubber_mat(p):
    p.box((2.4, 0.012, 1.9), (0, 0.006, 0), "paint", "#232426", 0.004, cut=0.6, skip="-y", vary=0)


@piece()
def gear_table(p):
    """The table in the middle of the armoury: a map, boxes of rounds, magazines, a field lamp."""
    w, d, h = 1.65, 0.86, 0.90
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.075, h - 0.05, 0.075), (sx * (w / 2 - 0.09), (h - 0.05) / 2, sz * (d / 2 - 0.09)), "satin", "#33383a", 0.006)
        p.box((0.045, 0.06, d - 0.24), (sx * (w / 2 - 0.09), h - 0.085, 0), "satin", "#33383a", 0.004)
        p.box((0.045, 0.06, d - 0.24), (sx * (w / 2 - 0.09), 0.20, 0), "satin", "#33383a", 0.004)
    for sz in (-1, 1):
        p.box((w - 0.24, 0.06, 0.045), (0, h - 0.085, sz * (d / 2 - 0.09)), "satin", "#33383a", 0.004)
        p.box((w - 0.24, 0.06, 0.045), (0, 0.20, sz * (d / 2 - 0.09)), "satin", "#33383a", 0.004)
    p.box((w, 0.050, d), (0, h - 0.025, 0), "butcher", None, 0.007, grain=0)
    p.box((w - 0.14, 0.022, d - 0.14), (0, 0.240, 0), PINE, "#b8935f", 0.003, grain=0)
    crate(p, -0.38, 0.251, 0.0, (0.60, 0.28, 0.40), 3)
    carton(p, 0.20, 0.251, 0.02, (0.38, 0.27, 0.36), -6)
    ammo_can(p, 0.55, 0.251, 0.0, 86)
    t = h
    p.box((0.70, 0.0015, 0.54), (-0.22, t + 0.001, 0.02), "paint", "#e8e6dc", 0, rot=(0, 5, 0), cut=0, skip="-y")
    p.pic("topo2", 0.68, 0.52, (-0.22, t + 0.0026, 0.02), (-90, 5, 0))
    for (x, z) in [(-0.50, -0.20), (0.08, -0.19)]:
        p.cyl(0.024, 0.030, (x, t + 0.015, z), "metal", BRASS, 12, 0.004)
    p.tube([(-0.30, t + 0.008, 0.10), (-0.17, t + 0.008, 0.14)], 0.004, "satin", "#b3261e", 6)
    for k, (x, z, cc, r) in enumerate([(0.34, -0.27, "#8d2f28", 4), (0.34, -0.17, "#8d2f28", -3), (0.345, -0.22, "#8d2f28", 2), (0.50, -0.25, "#2f5f8a", 8), (0.50, -0.15, "#c9a227", -5)]):
        y = t + 0.022 + (0.044 if k == 2 else 0)
        p.box((0.125, 0.043, 0.080), (x, y, z), "satin", cc, 0.003, rot=(0, r, 0), cut=0)
        p.box((0.126, 0.018, 0.081), (x, y - 0.004, z), "satin", "#e8e2d2", 0, rot=(0, r, 0), cut=0)
    for k in range(4):                                          # rifle magazines, laid out
        with p.at((0.30 + k * 0.085, t, 0.13), (0, p.r.uniform(-5, 5), 0)):
            p.box((0.062, 0.022, 0.10), (0, 0.011, -0.045), "satin", "#2a2b2d", 0.003, cut=0)
            p.box((0.062, 0.022, 0.085), (0.007, 0.011, 0.040), "satin", "#2a2b2d", 0.003, rot=(0, 10, 0), cut=0)
    for k in range(11):                                         # loose rounds
        a = p.r.uniform(0, 180)
        with p.at((0.63 + p.r.uniform(-0.09, 0.08), t + 0.005, 0.02 + p.r.uniform(-0.07, 0.07)), (0, a, 0)):
            p.cyl(0.0048, 0.040, (0, 0, 0), "metal", BRASS, 7, 0.0008, rot=(90, 0, 0))
            p.lathe([(0.0032, 0), (0.0028, 0.010), (0, 0.020)], (0, 0, 0.020), "metal", "#b06a3a", 6, rot=(90, 0, 0))
    with p.at((-0.68, t, 0.24), (0, 30, 0)):                      # shooting glasses
        for s in (-1, 1):
            p.box((0.060, 0.038, 0.003), (s * 0.034, 0.024, 0), "satin", "#8a6b1e", 0.001, rot=(0, s * -8, 0), cut=0)
            p.tube([(s * 0.066, 0.036, 0), (s * 0.070, 0.032, -0.07), (s * 0.064, 0.014, -0.115)], 0.0025, "satin", BLACK, 5)
        p.tube([(-0.066, 0.043, 0), (0.066, 0.043, 0)], 0.003, "satin", BLACK, 5)
    p.solid((w, 0.06, d), (0, h - 0.03, 0), "wood")
    p.solid((w - 0.10, 0.34, d - 0.12), (0, 0.36, 0), "wood")
    p.solid((w - 0.10, 0.18, d - 0.12), (0, 0.10, 0), "wood")


@piece(contact=False, floor=False)
def shop_light(p):
    """A twin-tube shop light hanging on chains. Origin at the ceiling; it hangs 0.24 down."""
    for x in (-0.46, 0.46):
        for k in range(5):
            p.box((0.012, 0.034, 0.004), (x, -0.018 - k * 0.030, 0), "metal", STEEL, 0.001, rot=(0, 90 * (k % 2), 0), cut=0)
    p.box((1.24, 0.045, 0.090), (0, -0.190, 0), "satin", "#d8d6ce", 0.006)
    for s in (-1, 1):
        p.beam((-0.62, -0.208, s * 0.042), (0.62, -0.208, s * 0.042), 0.004, 0.004, "satin", "#d8d6ce", 0)
        p.box((1.24, 0.004, 0.115), (0, -0.222, s * 0.092), "satin", "#e4e2da", 0, rot=(s * 26, 0, 0), cut=0.4)
        p.box((0.03, 0.05, 0.13), (s * 0.605, -0.232, 0), "satin", "#d8d6ce", 0.004, cut=0)


@piece(contact=False, floor=False)
def shop_light__lamp(p):
    for s in (-1, 1):
        p.cyl(0.019, 1.18, (0, -0.236, s * 0.036), "glow", "#fff6e2", 10, 0, rot=(0, 0, 90), vary=0)


# ================================================================ outside

@piece()
def adirondack(p):
    """A slatted porch chair, forest green paint worn at the edges."""
    c = "#4c6a58"
    m = "satin"
    for s in (-1, 1):
        x = s * 0.27
        p.beam((x, 0.02, -0.46), (x, 0.36, 0.34), 0.115, 0.024, m, c, 0.005)
        p.box((0.024, 0.54, 0.105), (s * 0.295, 0.27, 0.30), m, c, 0.005, grain=1)
        p.prism([(-0.40, 0), (0.20, 0), (0.42, 0.0), (0.42, 0.022), (-0.40, 0.022)], 0.14, (s * 0.335, 0.545, 0.0), m, c, 0.007, rot=(0, -90, 0))
        p.beam((s * 0.335, 0.545, -0.36), (s * 0.27, 0.30, -0.16), 0.06, 0.024, m, c, 0.004)
        p.prism([(0, 0), (0.07, 0.13), (0, 0.13)], 0.022, (s * 0.31, 0.412, 0.352), m, c, 0.003, rot=(0, -90, 0))
    for k in range(6):
        t = k / 5
        p.box((0.56, 0.020, 0.082), (0, 0.372 - 0.165 * t, 0.310 - 0.42 * t), m, c, 0.005, rot=(-22, 0, 0), grain=0)
    for k in range(7):
        x = -0.228 + k * 0.076
        ln = 0.80 + 0.10 * math.cos((k - 3) / 3 * 1.35)
        with p.at((x, 0.17, -0.135), (-24, 0, (k - 3) * -1.6)):
            p.prism([(-0.034, 0), (0.034, 0), (0.034, ln - 0.03), (0.02, ln), (-0.02, ln), (-0.034, ln - 0.03)], 0.018, (0, 0, 0), m, c, 0.004)
    p.beam((-0.30, 0.50, -0.315), (0.30, 0.50, -0.315), 0.055, 0.022, m, c, 0.004)
    p.puff((0.46, 0.06, 0.38), (0, 0.352, 0.09), "plaid_red", None, 0.028, 0.012, rot=(-22, 0, 0))
    p.solid((0.62, 0.40, 0.70), (0, 0.20, 0), "wood")
    p.solid((0.60, 0.56, 0.10), (0, 0.68, -0.34), "wood")
    for s in (-1, 1):
        p.solid((0.13, 0.03, 0.80), (s * 0.335, 0.555, 0.0), "wood")


@piece()
def stump_table(p):
    p.cyl(0.21, 0.43, (0, 0.215, 0), "bark", None, 14, 0, r2=0.195, ends="ends")
    p.cyl(0.198, 0.006, (0, 0.431, 0), "bark", "#9d8a78", 14, 0, ends="ends")
    mug(p, 0.05, 0.436, 0.06, "#3d5663", 30)
    p.solid((0.38, 0.43, 0.38), (0, 0.215, 0), "wood")


@piece(wall=True)
def firewood(p):
    """Split wood stacked against the wall between two posts."""
    w = 1.70
    for s in (-1, 1):
        for z in (-0.13, 0.13):
            p.box((0.06, 1.06, 0.06), (s * (w / 2 + 0.03), 0.53, z), PINE, "#b09370", 0.005, grain=1)
    for z in (-0.12, 0.12):
        p.box((w + 0.12, 0.05, 0.07), (0, 0.025, z), PINE, "#b09370", 0.005, grain=0)
    y = 0.105
    row = 0
    while y < 0.98:
        n = 15 - row % 2
        for k in range(n):
            r = p.r.uniform(0.048, 0.057)
            x = (k - (n - 1) / 2) * (w - 0.10) / 14 + p.r.uniform(-0.006, 0.006)
            split_log(p, x, y, p.r.uniform(-0.015, 0.02), r, 0.40, (90, 0, p.r.uniform(0, 360)), p.r.choice([5, 6, 7]))
        y += 0.098
        row += 1
    p.core((1.9, 1.2, 0.25), (0, 0.45, -0.085))              # only the ends and the outside show
    p.solid((w + 0.1, 1.02, 0.42), (0, 0.51, 0), "wood")


@piece(contact=False, floor=False, wall=True)
def lantern_wall(p):
    """An iron porch lantern. Origin at its plate, back on z 0."""
    p.box((0.09, 0.20, 0.016), (0, 0, 0.008), "metal", IRON, 0.005, cut=0)
    p.tube([(0, 0.05, 0.012), (0, 0.11, 0.07), (0, 0.10, 0.13), (0, 0.055, 0.14)], 0.008, "metal", IRON, 7, smooth=3)
    p.lathe([(0.082, 0.0), (0.030, 0.055), (0.012, 0.062), (0, 0.075)], (0, -0.02, 0.14), "metal", IRON, 4, sharp=20, rot=(0, 45, 0))
    p.box((0.106, 0.012, 0.106), (0, -0.205, 0.14), "metal", IRON, 0.003, cut=0)
    for sx in (-1, 1):
        for sz in (-1, 1):
            p.box((0.009, 0.19, 0.009), (sx * 0.048, -0.11, 0.14 + sz * 0.048), "metal", IRON, 0, cut=0)


@piece(contact=False, floor=False)
def lantern_wall__lamp(p):
    p.box((0.080, 0.165, 0.080), (0, -0.115, 0.14), "glow", "#ffcf8a", 0.004, cut=0, vary=0)


@piece()
def shooting_bench(p):
    """The firing line's bench: thick planks, sandbags, a spotting scope, a box of rounds. 0.875 m high."""
    w, d, h = 2.40, 0.72, 0.875
    c = "#a8906c"
    for k in range(4):
        p.box((w, 0.050, d / 4 - 0.006), (0, h - 0.025, (k - 1.5) * d / 4), PINE, c, 0.005, grain=0, vary=0.12)
    for s in (-1, 1):
        for z in (-1, 1):
            p.beam((s * 1.02, 0, z * 0.32), (s * 1.02, h - 0.05, z * 0.18), 0.09, 0.06, PINE, "#93795a", 0.006)
        p.box((0.05, 0.09, 0.50), (s * 1.02, h - 0.10, 0), PINE, "#93795a", 0.005)
        p.box((0.05, 0.09, 0.56), (s * 1.02, 0.28, 0), PINE, "#93795a", 0.005)
    p.box((2.08, 0.09, 0.045), (0, 0.28, 0), PINE, "#93795a", 0.005)
    for x, y, r in [(-0.62, h + 0.050, 6), (-0.36, h + 0.050, -5), (-0.49, h + 0.140, 2)]:
        p.puff((0.27, 0.105, 0.19), (x, y, -0.16), "weave", "#a89468", 0.045, 0.010, rot=(0, r, 0))
    ammo_can(p, 0.84, h, -0.02, -12)
    with p.at((0.30, h, -0.12), (0, 180, 0)):                    # looking down range
        for k in range(3):
            a = TAU * k / 3 + 0.5
            p.tube([(0, 0.13, 0), (0.10 * math.cos(a), 0.0, 0.10 * math.sin(a))], 0.006, "satin", BLACK, 6)
        p.cyl(0.020, 0.03, (0, 0.14, 0), "satin", BLACK, 10, 0.004)
        with p.at((0, 0.185, 0), (90, 0, 0)):
            p.lathe([(0, -0.15), (0.018, -0.15), (0.020, -0.10), (0.026, -0.08), (0.030, 0.04), (0.038, 0.08), (0.042, 0.17), (0.036, 0.17), (0, 0.165)], (0, 0, 0), "satin", "#3a4232", 14)
    p.solid((w, 0.05, d), (0, h - 0.025, 0), "wood")
    for s in (-1, 1):
        p.solid((0.10, h - 0.05, 0.60), (s * 1.02, (h - 0.05) / 2, 0), "wood")


@piece()
def shooting_stool(p):
    p.cyl(0.17, 0.045, (0, 0.555, 0), PINE, "#a8906c", 18, 0.008)
    for k in range(3):
        a = TAU * k / 3 + 0.3
        p.tube([(0.10 * math.cos(a), 0.535, 0.10 * math.sin(a)), (0.19 * math.cos(a), 0.0, 0.19 * math.sin(a))], [0.018, 0.015], PINE, "#93795a", 8)
    p.tube([(0.150 * math.cos(TAU * k / 16), 0.20, 0.150 * math.sin(TAU * k / 16)) for k in range(16)], 0.007, "metal", IRON, 5, closed=True)
    p.solid((0.30, 0.57, 0.30), (0, 0.285, 0), "wood")


# ================================================================ out

def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    rows, total = [], 0
    for name, fn, kw in PIECES:
        if ONLY and name not in ONLY:
            continue
        p = Piece(name, **kw)
        fn(p)
        ob, tris, lo, hi = p.finish()
        total += tris
        mats = sorted({m.name for m in ob.data.materials})
        print("  %-22s %5d tris  %.2f x %.2f x %.2f  %s" % (name, tris, hi.x - lo.x, hi.y - lo.y, hi.z - lo.z, " ".join(mats)))
        rows.append((name, p.solids, [round(v, 3) for v in (*lo, *(hi - lo))]))
    print("%d pieces, %d tris" % (len(rows), total))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cabin_furniture.glb" if not ONLY else "only.glb"), export_format="GLB", export_yup=True, export_apply=False,
                              export_materials="EXPORT", export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True, export_tangents=False,
                              export_animations=False, export_skins=False, export_morph=False)
    if ONLY:
        return
    v3 = lambda t: "Vector3(%g, %g, %g)" % tuple(t)      # noqa: E731
    with open(os.path.join(ROOT, "scripts", "levels", "cabin_pieces.gd"), "w") as f:
        f.write("class_name CabinPieces\n## Written by tools/blender/cabin_furniture_build.py: don't edit by hand.\n"
                "## Each piece's bounds and its colliders: [size, centre, ballistic material].\n\nconst PIECES := {\n")
        for name, solids, b in rows:
            f.write('\t"%s": {aabb = AABB(%s, %s), solids = [%s]},\n' % (
                name, v3(b[:3]), v3(b[3:]), ", ".join('[%s, %s, "%s"]' % (v3(s), v3(a), m) for s, a, m, _r in solids)))
        f.write("}\n")


if __name__ == "__main__":
    main()
