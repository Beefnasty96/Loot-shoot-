"""The second set of faction gear: football players, pirates and the cartel.

Usage:  python3 faction_gear_more.py <body.blend> <gear_dir> [id ...]

Same tools, texture channels and body space as faction_gear_build.py (see the notes there):
R = shading, G = the second colour, B = the trim. Teams, logos and patches are invented.
"""
import math
import os
import sys

import bpy  # must come first
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import faction_gear_build as k  # noqa: E402
from faction_gear_build import (  # noqa: E402
    TORSO, TOP, LEGS, OUTER, NECK_Z, NECK_CUT, HEAD, CHEST, UPPER, HIPS, accent, bmesh_out, body, boxes, cloth, collar, disc,
    finish, in_v, lapels, leather, near, out, prism, ribbon, ring, shade, sheet, shell, skirt, smoothstep, smoothstep_np, trim,
    tube, v_cuts, _object, _weigh)

FOOT = lambda q: {("LeftFoot" if q.x > 0 else "RightFoot"): 1.0}           # noqa: E731
SHIN = lambda q: {("LeftLowerLeg" if q.x > 0 else "RightLowerLeg"): 1.0}   # noqa: E731


# ================================================================= a few more shapes

def wire(pts, r, paint, weigh, closed=False, sides=4):
    """A thin round bar along the points (facemasks, chains, a microphone boom)."""
    pts = [Vector(p) for p in pts]
    n = len(pts)
    bm = bmesh.new()
    rings = []
    up = Vector((0, 0, 1))
    for i, p in enumerate(pts):
        a = pts[(i - 1) % n] if (closed or i > 0) else p
        b = pts[(i + 1) % n] if (closed or i < n - 1) else p
        t = (b - a).normalized()
        ref = up if abs(t.z) < 0.9 else Vector((0, 1, 0))
        s = t.cross(ref).normalized()
        u = s.cross(t).normalized()
        rr = r(i / max(1, n - 1)) if callable(r) else r
        rings.append([bm.verts.new(p + (s * math.cos(2 * math.pi * j / sides + 0.785) + u * math.sin(2 * math.pi * j / sides + 0.785)) * rr) for j in range(sides)])
    for i in range(n if closed else n - 1):
        a, b = rings[i], rings[(i + 1) % n]
        for j in range(sides):
            m = (j + 1) % sides
            bm.faces.new([a[j], a[m], b[m], b[j]])
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _weigh(_object("wire", bm, paint), weigh)


def ball(c, rx, ry, rz, paint, weigh, rows=6, cols=10, keep=None, shape=None):
    """An ellipsoid; keep(face centre): which faces stay; shape(co): moves the points."""
    bm = bmesh.new()
    c = Vector(c)
    top = bm.verts.new(c + Vector((0, 0, rz)))
    bot = bm.verts.new(c - Vector((0, 0, rz)))
    grid = []
    for i in range(1, rows):
        t = math.pi * i / rows
        grid.append([bm.verts.new(c + Vector((math.sin(t) * math.sin(2 * math.pi * j / cols) * rx, -math.sin(t) * math.cos(2 * math.pi * j / cols) * ry, math.cos(t) * rz))) for j in range(cols)])
    for j in range(cols):
        m = (j + 1) % cols
        bm.faces.new([top, grid[0][j], grid[0][m]])
        bm.faces.new([bot, grid[-1][m], grid[-1][j]])
        for a, b in zip(grid, grid[1:]):
            bm.faces.new([a[j], b[j], b[m], a[m]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bmesh_out(bm, c) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    if shape:
        for v in bm.verts:
            v.co = Vector(shape(v.co))
    if keep:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    return _weigh(_object("ball", bm, paint), weigh)


def triangles(tris, paint, weigh):
    bm = bmesh.new()
    for t in tris:
        bm.faces.new([bm.verts.new(Vector(p)) for p in t])
    return _weigh(_object("tris", bm, paint), weigh)


def leg_x(z):
    """Where the middle of the (left) leg is at height z."""
    return 0.095 + (0.93 - z) * 0.128 if z > 0.5 else 0.15 + (0.5 - z) * 0.084


def around_leg(factor):
    """Scale the legs about their own middle by factor(co)."""
    def f(co):
        s = 1.0 if co.x > 0 else -1.0
        cx = s * leg_x(co.z)
        q = factor(co)
        return (cx + (co.x - cx) * q, co.y * q, co.z)
    return f


# ================================================================= football players

def build_football_helmet():
    """A hard shell with a stripe over the top, ear holes, a cage of bars and a chin strap."""
    c = Vector((0.0, -0.036, 1.728))
    rx, ry, rz = 0.119, 0.146, 0.139

    def paint(P, n):
        x, y, z = P.T
        r = 0.84 + 0.14 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.006)
        ear = np.hypot(y + 0.012, z - 1.688) < 0.016
        r = np.where(ear & (np.abs(x) > 0.09), 0.12, r)
        r -= 0.25 * ((np.abs(np.hypot(y + 0.012, z - 1.688) - 0.02) < 0.003) & (np.abs(x) > 0.09))
        for vx in (0.03, 0.05):                                              # air holes
            r -= 0.5 * ((np.hypot(np.abs(x) - vx, y + 0.09) < 0.005) & (z > 1.8))
        return out(r, (np.abs(x) < 0.0135) | (near(np.abs(x), 0.024, 0.003)))

    def shape(co):
        # Down over the ears and the back of the neck, forward along the jaw.
        x, y, z = co
        if z < 1.70:
            t = (1.70 - z) / 0.11
            y -= 0.012 * t * (1.0 if y < 0.03 else 0.0)
        return (x, y, max(z, 1.598))

    def keep(f):
        ang = abs(math.degrees(math.atan2(f.x, -(f.y - c.y))))
        if f.z < 1.601:
            return False
        if f.z < 1.768 and ang < 58:
            return False
        return not (f.z < 1.63 and 58 <= ang < 72)
    parts = [ball(c, rx, ry, rz, paint, HEAD, rows=10, cols=24, keep=keep, shape=shape)]
    # Lining you can see round the face opening.
    lin = [(math.sin(a) * (rx - 0.004), c.y - math.cos(a) * (ry - 0.004), 1.764) for a in [math.radians(-60 + 15 * i) for i in range(9)]]
    parts.append(ribbon(lin, 0.02, 0.0, cloth(0.35, 0.02), None, 0.012, snap=False, steps=1, side=(0, 0, 1), weigh=HEAD)[0])
    bar = trim(0.92, 0.01)

    def arc(z, depth, half, drop=0.0, n=9):
        pts = []
        for i in range(n):
            t = -1 + 2 * i / (n - 1)
            a = t * half
            pts.append((math.sin(math.radians(a)) * (rx + 0.006), c.y - math.cos(math.radians(a)) * (ry + depth * (1 - abs(t) ** 2.5)), z - drop * (1 - abs(t) ** 2)))
        return pts
    parts.append(wire(arc(1.664, 0.045, 64, 0.004), 0.0048, bar, HEAD))
    parts.append(wire(arc(1.638, 0.05, 66, 0.01), 0.0048, bar, HEAD))
    parts.append(wire(arc(1.618, 0.05, 68, 0.026), 0.0048, bar, HEAD))
    for s in (1, -1):
        a = math.radians(17 * s)
        top = Vector((math.sin(a) * (rx + 0.006), c.y - math.cos(a) * (ry + 0.044), 1.661))
        parts.append(wire([top, top + Vector((0, -0.004, -0.032)), top + Vector((0, 0.001, -0.066))], 0.0045, bar, HEAD))
        a = math.radians(57 * s)
        q = Vector((math.sin(a) * (rx + 0.008), c.y - math.cos(a) * (ry + 0.004), 1.752))
        a2 = math.radians(60 * s)
        q2 = Vector((math.sin(a2) * (rx + 0.008), c.y - math.cos(a2) * (ry + 0.012), 1.64))
        parts.append(wire([q, q2], 0.0048, bar, HEAD))
        # Chin strap
        parts.append(ribbon([(s * 0.112, -0.055, 1.625), (s * 0.075, -0.125, 1.588), (s * 0.025, -0.158, 1.572)], 0.017, 0.0, trim(1.0, 0.01), None, 0.004, snap=False, steps=1, side=(0, 0.3, 1), weigh=HEAD)[0])
        parts.append(disc((s * 0.116, -0.052, 1.627), (s, -0.3, 0), 0.008, 0.004, cloth(0.3), HEAD))
    parts.append(boxes([(-0.03, 0.03, -0.168, -0.15, 1.556, 1.588)], trim(1.0, 0.01), HEAD, 0.007))
    return finish("football_helmet", parts, 256)


def _pads(co):
    """How far shoulder pads lift a jersey here."""
    ax = abs(co.x)
    return 0.046 * smoothstep(0.045, 0.12, ax) * (1 - smoothstep(0.27, 0.35, ax)) * smoothstep(1.31, 1.42, co.z)


def build_football_jersey():
    """A tight jersey over shoulder pads. The number (chest and back) is drawn by the shader."""
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.84, 0.01)
        r -= 0.05 * (np.abs((x * 500) % 2 - 1) < 0.5) * (np.abs((z * 500) % 2 - 1) < 0.5)          # mesh
        front = y < 0.0
        neck = front & (z > 1.44 - 0.0) & (np.abs(ax - (z - 1.44) * 0.95) < 0.011) & (z < 1.53)
        r -= 0.12 * near(ax, 0.215, 0.003)
        stripes = near(ax, 0.306, 0.011) | near(ax, 0.336, 0.006)
        top = (n[2] > 0.5) & near(ax, 0.16, 0.012) & (z > 1.5)
        return out(r, stripes | neck | top)
    cuts = [NECK_CUT, ((0, 0, 0.985), (0, 0, 1))] + [((s * x, 0, 0), (1, 0, 0)) for s in (1, -1) for x in (0.12, 0.355)]
    parts = [shell(OUTER, lambda co, no: 0.0125 + _pads(co), paint, cuts=cuts, keep=lambda c: 0.985 < c.z < NECK_Z and abs(c.x) < 0.355)]
    parts.append(collar(1.516, 0.098, 0.086, 0.02, accent(0.85, 0.01), gap=20.0, lean=0.008))
    return finish("football_jersey", parts, 512)


def build_football_pants():
    """Tight knee pants with thigh, knee and hip pads under them, and striped socks (the second colour)."""
    def bump(co):
        ax = abs(co.x)
        q = 0.0
        if co.y < 0.01:
            q += 0.013 * smoothstep(0.1, 0.03, abs(co.z - 0.73)) + 0.014 * smoothstep(0.07, 0.02, abs(co.z - 0.52))
        q += 0.011 * smoothstep(0.06, 0.02, abs(co.z - 0.94)) * smoothstep(0.13, 0.17, ax)
        return q

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.86, 0.008)
        lx = 0.095 + np.clip(0.93 - z, 0, None) * 0.128
        for cz, h in ((0.73, 0.075), (0.52, 0.05)):                              # pad outlines
            e = np.maximum(np.abs(np.abs(x) - lx) / 0.052, np.abs(z - cz) / h)
            r -= 0.13 * ((np.abs(e - 1) < 0.06) & (y < -0.02))
        r -= 0.3 * ((np.abs(x) < 0.006) & (y < 0) & (z > 0.9) & (np.abs((z * 70) % 1 - 0.5) < 0.25))   # laces
        r -= 0.12 * near(z, 0.995, 0.003)
        side = (abs(n[0]) > 0.72) & (np.abs(y - 0.004) < 0.017) & (np.abs(x) > lx)
        return out(r, side)

    def sock(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.86, 0.012)
        r -= 0.05 * (np.abs((x * 260 + y * 260) % 2 - 1) < 0.4)
        band = near(z, 0.375, 0.012) | near(z, 0.335, 0.012)
        return out(r, ~band, band)
    legs = [((0, 0, 0.44), (0, 0, 1)), ((0, 0, 1.03), (0, 0, 1)), ((0, 0, 0.66), (0, 0, 1)), ((0, 0, 0.8), (0, 0, 1)), ((0, 0, 0.58), (0, 0, 1))]
    parts = [shell(LEGS, lambda co, no: 0.0135 + bump(co), paint, cuts=legs, keep=lambda c: 0.44 < c.z < 1.03),
             shell(["shins", "thighs"], 0.0095, sock, cuts=[((0, 0, 0.1), (0, 0, 1)), ((0, 0, 0.47), (0, 0, 1))], keep=lambda c: 0.1 < c.z < 0.47)]
    return finish("football_pants", parts, 512)


def build_cleats():
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.84, 0.01)
        slash = (np.abs(ax - 0.19) > 0.024) & (np.abs(((y + z * 0.8) / 0.03) % 1 - 0.5) < 0.16) & near(y, -0.02, 0.045) & (z > 0.03)
        r -= 0.25 * ((y < -0.03) & (np.abs(ax - 0.188) < 0.016) & (z > 0.05) & (np.abs((y * 60) % 1 - 0.5) < 0.18))
        return out(r, slash | (z < 0.012))
    flat = lambda co: (co.x, co.y, 0.004 if co.z < 0.02 else co.z)      # noqa: E731
    parts = [shell(["feet"], 0.0105, paint, cuts=[((0, 0, 0.108), (0, 0, 1))], keep=lambda c: c.z < 0.108, shape=flat)]
    for s in (1, -1):
        for x, y in ((0.165, -0.13), (0.215, -0.12), (0.17, -0.075), (0.222, -0.07), (0.172, 0.035), (0.215, 0.035)):
            parts.append(prism((s * x, y, -0.003), (0, 0, -1), (0, 1, 0), 0.0075, 0.014, 5, trim(0.9), FOOT, 0.6, back=False))
    return finish("cleats", parts)


def build_receiver_gloves():
    """Sticky-palmed gloves with a strap at the wrist."""
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.84, 0.012)
        palm = n[2] < -0.3
        lines = (np.abs((ax * 55 + y * 25) % 1 - 0.5) < 0.09) & (n[2] > 0.3) & (ax > 0.72) & (ax < 0.8)
        r -= 0.18 * near(ax, 0.69, 0.002)
        return out(r, palm | lines | near(ax, 0.675, 0.009))
    return finish("receiver_gloves", [shell(["hands", "forearms"], 0.0045, paint, cuts=[((s * 0.655, 0, 0), (1, 0, 0)) for s in (1, -1)], keep=lambda c: abs(c.x) > 0.655)])


def build_eye_black():
    """Two smears of grease paint, high on the cheeks."""
    on = body(["head"])
    parts = []
    for s in (1, -1):
        rows = []
        for z0, dz in ((1.688, 0.0), (1.672, 0.0)):
            row = []
            for i, x in enumerate((0.014, 0.03, 0.046, 0.06)):
                zz = z0 + 0.002 * i + (0.0035 if (i in (0, 3) and z0 < 1.68) else (-0.0035 if i in (0, 3) else 0.0))
                p = on.front(s * x, zz)
                _co, no = on.snap(p)
                row.append(p + no * 0.0022)
            rows.append(row)
        parts.append(sheet(rows, lambda P, n: out(0.85 + k.noise(len(P), 0.08)), HEAD))
    return finish("eye_black", parts, 64)


def build_hand_warmer():
    """A muff on a belt: the quarterback's, with room for a magazine."""
    on = body(["hips", "torso"])
    w = lambda p: {"Hips": 0.5, "Spine": 0.5}        # noqa: E731
    rows = []
    for i in range(9):
        t = -1 + 2 * i / 8
        x = t * 0.125
        fat = 1.0 - 0.28 * abs(t) ** 3
        y = -0.155 + 0.03 * t * t
        rows.append([(x, y - 0.018 - math.cos(a) * 0.036 * fat, 1.035 + math.sin(a) * 0.062 * fat) for a in [2 * math.pi * j / 10 for j in range(10)]])

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        r -= 0.14 * near(z, 1.06, 0.002) * (np.abs(x) < 0.07)
        return out(r, np.abs(np.abs(x) - 0.112) < 0.014)
    muff = tube(rows, paint, w)
    dark = [tube([rows[0], [(p[0] + 0.004, -0.155 + 0.03 - 0.018, 1.035) for p in rows[0]]], cloth(0.15), w),
            tube([rows[-1], [(p[0] - 0.004, -0.155 + 0.03 - 0.018, 1.035) for p in rows[-1]]], cloth(0.15), w)]
    pts = [(math.sin(a) * 0.3, -math.cos(a) * 0.25, 1.02) for a in [2 * math.pi * i / 16 for i in range(16)]]
    belt = ribbon(pts, 0.03, 0.017, accent(0.75), on, 0.004, closed=True, steps=1, side=(0, 0, 1), weigh=w)[0]
    # A play sheet tucked in at the hip.
    sheet_ = boxes([(-0.205, -0.196, -0.05, 0.03, 0.93, 1.03)], trim(0.95), w)
    return finish("hand_warmer", [muff, belt, sheet_] + dark)


def build_shoulder_pads():
    """The pads on the outside: chest and back plates laced up the middle, caps and flaps over the shoulders."""
    on = body(["torso"])

    def plastic(P, n):
        x, y, z = P.T
        r = 0.82 + 0.15 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.012)
        r -= 0.2 * (np.abs(x) < 0.0035) * (z < 1.46)
        return out(r)
    parts = []
    xs = [-0.185, -0.135, -0.07, 0.0, 0.07, 0.135, 0.185]
    for s, base in ((-1, 0.115), (1, 0.13)):
        _g, ob = k._plate(on, s, xs, [1.12, 1.2, 1.3, 1.4, 1.475], 0.092, base, 0.05, plastic)
        parts.append(ob)
        for z in (1.17, 1.24, 1.31, 1.38):                                 # laces
            y = s * (base + 0.092 * (0.75 + 0.25 * math.sin(math.pi * min(1.0, 0.25 + ((z - 1.12) / 0.355) * 0.75))) + 0.001)
            parts.append(boxes([(-0.02, 0.02, min(y, y + s * 0.004), max(y, y + s * 0.004), z - 0.004, z + 0.004)], trim(0.95), CHEST))
    # Caps: a dome over each shoulder, a flap over that, dark padding under the edge.
    for s in (1, -1):
        for x0, x1, lift, paint in ((0.085, 0.335, 0.0, plastic), (0.13, 0.27, 0.017, plastic), (0.09, 0.345, -0.013, accent(0.6))):
            grid = []
            for i in range(5):
                t = i / 4
                x = x0 + (x1 - x0) * t
                row = []
                for j in range(8):
                    a = math.radians(-104 + 208 * j / 7)
                    ry = 0.15 - 0.028 * t + lift
                    rz = 0.127 - 0.05 * t * t + lift
                    row.append((s * x, 0.012 + math.sin(a) * ry, 1.445 + math.cos(a) * rz - 0.02 * t))
                grid.append(row)
            parts.append(sheet(grid, paint, on.weights, 0.006, (0, 0, 1)))
        for y in (-0.105, 0.125):
            parts.append(disc((s * 0.2, 0.012 + (y - 0.012) * 1.29, 1.48), (0, -1 if y < 0 else 1, 0.35), 0.009, 0.004, trim(0.9), on.weights))
        for z in (1.16,):                                                    # the elastic under the arms
            parts.append(ribbon([(s * 0.165, -0.125, z), (s * 0.196, -0.05, z), (s * 0.196, 0.05, z), (s * 0.165, 0.145, z)], 0.03, 0.0, accent(0.75), on, 0.004, snap=False, steps=2, side=(0, 0, 1), weigh=CHEST)[0])
    return finish("shoulder_pads", parts, 512)


def build_varsity_jacket():
    """Wool body, leather sleeves (the second colour), striped knit at the hem, cuffs and collar, a big letter."""
    on = body(TORSO)

    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.8, 0.022)
        front = y < -0.02
        r -= 0.2 * (front & near(x, 0.0, 0.003))
        r -= 0.16 * (front & near(ax, 0.11 + (z - 1.02) * 0.3, 0.004) & near(z, 1.02, 0.055))
        knit = (z < 0.955) | (ax > 0.6)
        r -= 0.1 * knit * (np.abs(((np.where(ax > 0.6, y, x)) * 130) % 1 - 0.5) < 0.2)
        stripe = near(z, 0.925, 0.007) & (ax < 0.3) | near(ax, 0.622, 0.006)
        sleeve = (ax > 0.2) & (ax < 0.6)
        # A chenille B on the left breast.
        u, v = (x - 0.088) / 0.034, (z - 1.32) / 0.045
        solid = (np.abs(u) < 1) & (np.abs(v) < 1)
        hole = (np.abs(u - 0.08) < 0.4) & (np.abs(np.abs(v) - 0.47) < 0.25)
        notch = (u > 0.72) & ((np.abs(v) < 0.14) | (np.abs(v) > 0.84))
        b = front & solid & ~hole & ~notch
        r = np.where(b, 0.95 - 0.12 * (np.abs((x * 300 + z * 300) % 2 - 1) < 0.5), r)
        return out(r, sleeve & ~stripe, stripe | b)
    parts = [shell(OUTER, lambda co, no: 0.018 + 0.006 * smoothstep(0.17, 0.25, abs(co.x)) + 0.009 * smoothstep(1.06, 0.94, co.z), paint,
                   cuts=[NECK_CUT, ((0, 0, 0.9), (0, 0, 1)), ((0, 0, 0.955), (0, 0, 1))] + [((s * x, 0, 0), (1, 0, 0)) for s in (1, -1) for x in (0.2, 0.6, 0.645)],
                   keep=lambda c: 0.9 < c.z < NECK_Z and abs(c.x) < 0.645)]
    parts.append(collar(1.512, 0.102, 0.088, 0.035, trim(0.85, 0.02), gap=16.0, lean=0.004))
    for i in range(6):
        parts.append(disc(on.front(0.0, 1.43 - i * 0.082) + Vector((0, -0.0185, 0)), (0, -1, 0), 0.0075, 0.003, trim(0.9), on.weights))
    return finish("varsity_jacket", parts, 512)


def _duffel(paint, ends, z=1.2, r=0.1, half=0.25, tilt=16.0, n=12, open_top=False):
    """A duffel bag across the back."""
    a = math.radians(tilt)
    c = Vector((0.0, 0.265, z))
    ax = Vector((math.cos(a), 0, -math.sin(a)))
    up = Vector((math.sin(a), 0, math.cos(a)))
    rows = []
    for t in (-1.0, -0.94, -0.5, 0.0, 0.5, 0.94, 1.0):
        rr = r * (0.84 if abs(t) == 1.0 else (1.0 if abs(t) > 0.9 else 1.04))
        rows.append([c + ax * (t * half) + Vector((0, math.sin(q) * rr * 0.92, 0)) + up * (math.cos(q) * rr) for q in [2 * math.pi * j / n for j in range(n)]])
    bag = tube(rows, paint, UPPER, caps=True)
    return bag, c, ax, up


def build_team_duffel():
    """The equipment bag: a duffel with a ball strapped to it."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        t = x * math.cos(math.radians(16)) - (z - 1.2) * math.sin(math.radians(16))
        return out(r - 0.2 * near(np.abs(t), 0.236, 0.003), near(np.abs(t), 0.13, 0.013))
    bag, c, ax, up = _duffel(paint, None)
    parts = [bag]

    def pig(P, n):
        d = P - np.array(tuple(cb))
        t = d @ np.array(tuple(ax))
        r = shade(P, n, 0.8, 0.05)
        lace = (np.abs(d @ np.array(tuple(up))) < 0.006) & (np.abs(t) < 0.035) & (P[:, 1] > cb.y)
        cross = (np.abs((t * 85) % 1 - 0.5) < 0.2) & (np.abs(d @ np.array(tuple(up))) < 0.014) & (np.abs(t) < 0.035) & (P[:, 1] > cb.y)
        return out(r, np.ones(len(P)) * ~(near(np.abs(t), 0.085, 0.006) | lace | cross), near(np.abs(t), 0.085, 0.006) | lace | cross)
    cb = c + Vector((0, 0.075, 0)) + up * 0.09
    ob = ball((0, 0, 0), 0.062, 0.062, 0.062, pig, UPPER, rows=8, cols=10)
    for v in ob.data.vertices:                                                # a football: stretched, pointed ends
        t = v.co.x / 0.062
        rad = math.sqrt(max(0.0, 1 - abs(t) ** 1.7))
        w = Vector((0, v.co.y, v.co.z))
        w = w.normalized() * 0.062 * rad if w.length > 1e-6 else w
        v.co = cb + ax * (t * 0.135) + Vector((0, w.y, 0)) + up * w.z
    parts.append(ob)
    on = body(["torso"])
    parts.append(ribbon([(-0.13, 0.17, 1.42), (-0.12, 0.05, 1.53), (-0.1, -0.06, 1.48), (-0.02, -0.13, 1.34), (0.08, -0.12, 1.2), (0.15, -0.05, 1.12), (0.16, 0.08, 1.1), (0.13, 0.17, 1.12)],
                        0.034, 0.05, cloth(0.6), on, 0.004, steps=2, weigh=UPPER)[0])
    return finish("team_duffel", parts)


# ================================================================= pirates

def _cocked_hat(name, size, plume, badge):
    """A hat with its brim turned up on three sides, a point at the front. Gilt braid on the edge."""
    n, cy = 24, -0.04
    felt = k.felt

    def rim(a):
        q = abs(math.cos(1.5 * a))                                              # 1 at the three points
        return q
    base = ring(n, 0.102, 0.123, cy, 1.752)
    parts = [tube([base, ring(n, 0.1, 0.121, cy, 1.79), ring(n, 0.088, 0.108, cy, 1.832), ring(n, 0.05, 0.062, cy, 1.853)], felt, HEAD)]
    top = ring(n, 0.05, 0.062, cy, 1.853)
    parts.append(triangles([(top[i], top[(i + 1) % n], (0, cy, 1.858)) for i in range(n)], felt, HEAD))

    def brim(t, thick=0.0):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n
            q = rim(a) ** 1.4
            flat = 0.215 * size
            r1 = 0.128 + (flat - 0.128) * q
            z1 = (0.094 * size) * (1 - q) + 0.02 * q
            r0 = 0.103
            # out along the brim, then up the fold
            rr = r0 + (r1 - r0) * min(1.0, t * 1.5)
            zz = z1 * (max(0.0, t - 0.25) / 0.75) ** 1.1
            rr += thick
            pts.append((math.sin(a) * rr, cy - math.cos(a) * (rr * 1.12), 1.753 + zz))
        return pts
    parts.append(tube([brim(t) for t in (0.0, 0.33, 0.66, 1.0)], felt, HEAD))
    parts.append(tube([brim(t, 0.005) for t in (1.0, 0.66, 0.33, 0.0)], felt, HEAD))
    edge = [Vector(p) + Vector((0, 0, 0.002)) for p in brim(1.0, 0.0025)]
    parts.append(wire(edge, 0.005 * size, trim(0.95, 0.01), HEAD, closed=True, sides=3))
    if badge:                                                                    # skull and bones on the left front fold
        a = math.radians(-60)
        d = Vector((math.sin(a), -math.cos(a), 0.0))
        side = Vector((-d.y, d.x, 0.0))
        at = Vector((0, cy, 1.753)) + Vector((d.x, d.y * 1.12, 0)) * 0.142 + Vector((0, 0, 0.052 * size))
        bone = accent(0.98, 0.01)
        parts.append(disc(at + Vector((0, 0, 0.012)), d, 0.018, 0.004, bone, HEAD, 8))
        parts.append(boxes([(-0.009, 0.009, -0.002, 0.004, -0.016, 0.0)], bone, HEAD, 0.0, lambda v: at + side * v.x + d * v.y + Vector((0, 0, v.z))))
        for sg in (1, -1):
            parts.append(disc(at + side * (0.0065 * sg) + Vector((0, 0, 0.013)) + d * 0.0035, d, 0.0045, 0.002, cloth(0.15), HEAD, 5))
            c0 = at + Vector((0, 0, -0.012))
            parts.append(wire([c0 - side * 0.03 - Vector((0, 0, 0.012 * sg)), c0 + side * 0.03 + Vector((0, 0, 0.012 * sg))], 0.0032, bone, HEAD, sides=3))
    if plume:
        rows = []
        for i in range(8):
            t = i / 7
            c = Vector((0.115 - 0.02 * t, -0.05 + 0.31 * t, 1.80 + 0.13 * math.sin(math.pi * min(1.0, t * 0.75 + 0.1)) - 0.05 * t * t))
            w = 0.012 + 0.038 * math.sin(math.pi * min(1.0, t * 0.9 + 0.08))
            rows.append([c + Vector((-0.006, 0, -w)), c + Vector((0.01, 0, 0)), c + Vector((-0.006, 0, w))])

        def feather(P, n_):
            r = shade(P, n_, 0.9, 0.02) - 0.2 * (np.abs(((P[:, 1] + P[:, 2] * 0.6) * 90) % 1 - 0.5) < 0.12)
            return out(r, np.ones(len(P)))
        parts.append(sheet(rows, feather, HEAD, 0.003, (1, 0, 0)))
    return finish(name, parts, 256)


def build_tricorn():
    return _cocked_hat("tricorn", 0.94, False, False)


def build_captain_hat():
    return _cocked_hat("captain_hat", 1.12, True, True)


def build_head_scarf():
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.02)
        r -= 0.12 * (np.abs(((z * 1.0 - y * 0.7) * 30) % 1 - 0.5) < 0.06)
        dots = (np.abs(((x + y) * 38) % 1 - 0.5) < 0.13) & (np.abs(((z - y * 0.4) * 38) % 1 - 0.5) < 0.13)
        return out(r, dots)
    tilt = lambda c: (c.z - 1.742) + 0.2 * (c.y + 0.12) * 1.0        # noqa: E731   lower at the back
    parts = [shell(["head"], 0.0115, paint, cuts=[((0, -0.12, 1.742), (0, 0.2, 1))], keep=lambda c: tilt(c) > 0)]
    band = []
    for r in (0.0, 0.017, 0.032):
        band.append([(math.sin(a) * (0.094 + 0.003 * (r == 0.017)), -0.041 - math.cos(a) * 0.119, 1.752 + r - 0.2 * (-0.041 - math.cos(a) * 0.119 + 0.16)) for a in [2 * math.pi * i / 16 for i in range(16)]])
    parts.append(tube(band, cloth(0.92, 0.015), HEAD))
    parts.append(boxes([(-0.017, 0.017, 0.072, 0.1, 1.71, 1.742)], cloth(0.9), HEAD, 0.007))
    for s in (1, -1):
        parts.append(sheet([[(s * 0.004, 0.09, 1.73), (s * 0.026, 0.09, 1.716)], [(s * 0.04, 0.115, 1.665), (s * 0.075, 0.108, 1.668)], [(s * 0.045, 0.125, 1.585), (s * 0.095, 0.118, 1.6)]], paint, HEAD, 0.002, (0, 1, 0)))
    return finish("head_scarf", parts)


def build_eyepatch():
    on = body(["head"])
    parts = []
    rows = []
    for dz, half in ((0.02, 0.016), (0.006, 0.026), (-0.01, 0.022), (-0.023, 0.009)):
        row = []
        for t in (-1, 0, 1):
            x, z = -0.036 + half * t, 1.706 + dz
            p = on.front(x, z)
            row.append((x, p.y - 0.006 - 0.005 * (1 - abs(t)), z))
        rows.append(row)
    parts.append(sheet(rows, leather(0.8), HEAD, 0.003))
    path = [(-0.056, -0.13, 1.722), (-0.08, -0.06, 1.735), (-0.075, 0.03, 1.742), (0.0, 0.06, 1.75), (0.07, 0.03, 1.765), (0.078, -0.05, 1.768), (0.05, -0.12, 1.755), (0.0, -0.15, 1.738), (-0.022, -0.14, 1.727)]
    parts.append(ribbon(path, 0.007, 0.004, leather(0.7), on, 0.002, steps=2, weigh=HEAD)[0])
    return finish("eyepatch", parts, 128)


def _open_shirt_paint(P, n):
    x, y, z = P.T
    r = shade(P, n, 0.86, 0.02)
    ax = np.abs(x)
    r -= 0.09 * (np.abs(((np.where(ax > 0.2, y * 1.2, x)) * 26) % 1 - 0.5) < 0.05)             # gathers
    return out(r)


def build_pirate_shirt():
    """Full sleeves gathered at the cuff, laced at the throat and hanging open."""
    on = body(TORSO)
    V = (0.004, 1.275, 0.062, 1.505)

    def puffy(co):
        ax = abs(co.x)
        q = 1.0 + 0.42 * smoothstep(0.24, 0.5, ax) * (1 - smoothstep(0.585, 0.625, ax))
        if ax < 0.24:
            return co
        return (co.x, co.y * q, 1.415 + (co.z - 1.415) * q)
    cuts = v_cuts(*V) + [((0, 0, 0.9), (0, 0, 1))] + [((s * x, 0, 0), (1, 0, 0)) for s in (1, -1) for x in (0.36, 0.54, 0.6, 0.65)]
    parts = [shell(TOP, 0.0115, _open_shirt_paint, cuts=cuts, keep=lambda c: c.z > 0.9 and abs(c.x) < 0.65 and not in_v(c, *V), shape=puffy)]
    parts.append(collar(1.49, 0.092, 0.084, 0.034, cloth(0.92, 0.015), gap=36.0, lean=0.034))
    for i in range(3):                                                           # the lacing
        z = 1.33 + i * 0.048
        w = 0.004 + (0.062 - 0.004) * (z - 1.275) / 0.23
        a, b = on.front(w, z), on.front(-w, z + 0.03)
        for p, q in ((a, b), (Vector((-a.x, a.y, a.z)), Vector((-b.x, b.y, b.z)))):
            parts.append(wire([p + Vector((0, -0.013, 0)), (p + q) / 2 + Vector((0, -0.012, 0)), q + Vector((0, -0.013, 0))], 0.0022, trim(0.8), on.weights, sides=3))
    for s in (1, -1):                                                            # ruffles over the hands
        rows = []
        for x, r in ((0.645, 0.044), (0.668, 0.057), (0.688, 0.066)):
            rows.append([(s * x, math.sin(2 * math.pi * i / 14) * r * (1 + 0.1 * (i % 2)), 1.412 + math.cos(2 * math.pi * i / 14) * r * (1 + 0.1 * (i % 2)) * 0.85) for i in range(14)])
        parts.append(tube(rows, cloth(0.95, 0.015), body(["forearms", "hands"]).weights))
    return finish("pirate_shirt", parts, 512)


def build_sailor_vest():
    """A short open waistcoat with a row of brass buttons down each edge."""
    g = 0.05

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        front = y < -0.02
        return out(r - 0.14 * (front & near(np.abs(x), 0.1, 0.03) & near(z, 1.08, 0.003)),
                   (front & near(np.abs(x), g + 0.008, 0.007)) | near(z, 0.983, 0.007) | ((z > 1.3) & near(np.abs(x), 0.133, 0.006)))
    cuts = [((s * g, 0, 0), (1, 0, 0), lambda c: c.y < 0.0) for s in (1, -1)] + [((s * 0.14, 0, 0), (1, 0, 0), lambda c: c.z > 1.29) for s in (1, -1)] + [((0, 0, 0.972), (0, 0, 1))]
    parts = [shell(TORSO, 0.0175, paint, cuts=cuts, keep=lambda c: c.z > 0.972 and not (c.y < 0 and abs(c.x) < g - 0.0005) and not (c.z > 1.29 and abs(c.x) > 0.14))]
    on = body(TORSO)
    for s in (1, -1):
        for i in range(6):
            parts.append(disc(on.front(s * (g + 0.026), 1.4 - i * 0.075) + Vector((0, -0.018, 0)), (0, -1, 0), 0.0085, 0.004, trim(0.95), on.weights))
    return finish("sailor_vest", parts)


def build_sea_coat():
    """A long frock coat worn open: gold braid down the front and round the pockets, huge turned-back cuffs."""
    g0 = 0.06
    on = body(TORSO)

    def main(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.018)
        ax = np.abs(x)
        front = y < -0.02
        flap = front & (ax > 0.105) & (ax < 0.2) & near(z, 0.955, 0.028)
        r -= 0.1 * near(ax, 0.21, 0.004) * (z > 1.25)
        r -= 0.08 * smoothstep_np(0.72, 0.5, z)
        braid = (front & (z > 0.95) & near(ax, g0 + 0.009, 0.006)) | (front & near(z, 0.93, 0.004) & (ax > 0.105) & (ax < 0.2)) \
            | (flap & (near(ax, 0.108, 0.004) | near(ax, 0.197, 0.004)))
        return out(r, None, braid)

    def tail(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.018) - 0.08 * smoothstep_np(0.72, 0.5, z)
        a = np.degrees(np.abs(np.arctan2(x, -y)))
        return out(r, None, (near(a, 24.5, 1.6)) | near(z, 0.487, 0.006))

    def roomy(co):                                                               # full sleeves go under it
        q = 1.0 + 0.17 * smoothstep(0.26, 0.46, abs(co.x))
        return (co.x, co.y * q, 1.415 + (co.z - 1.415) * q) if abs(co.x) > 0.26 else co
    cuts = [((s * g0, 0, 0), (1, 0, 0), lambda c: c.y < 0.0) for s in (1, -1)] + [NECK_CUT, ((0, 0, 0.965), (0, 0, 1))] + [((s * 0.6, 0, 0), (1, 0, 0)) for s in (1, -1)]
    parts = [shell(OUTER, lambda co, no: 0.026 + 0.011 * smoothstep(0.17, 0.25, abs(co.x)) + 0.01 * smoothstep(1.12, 0.98, co.z), main, cuts=cuts,
                   keep=lambda c: 0.965 < c.z < NECK_Z and abs(c.x) < 0.6 and not (c.y < 0 and abs(c.x) < g0 - 0.0005), shape=roomy)]
    parts += skirt(0.98, 0.48, 0.036, 0.085, tail, gaps=((0, 22.0), (180, 1.5)), n=26, rows=6, leg=0.6, top_bones=True, side=0.035)
    # Cuffs: turned back nearly to the elbow, braided, three buttons.
    fw = body(["forearms"])
    for s in (1, -1):
        rows = []
        for x, r in ((0.6, 0.064), (0.602, 0.092), (0.535, 0.107), (0.505, 0.113), (0.505, 0.09)):
            rows.append([(s * x, math.sin(2 * math.pi * i / 12) * r, 1.415 + math.cos(2 * math.pi * i / 12) * r * 0.95) for i in range(12)])

        def cuff(P, n):
            ax = np.abs(P[:, 0])
            braid = near(ax, 0.512, 0.007) | near(ax, 0.598, 0.005)
            return out(shade(P, n, 0.86, 0.015), ~braid, braid)
        parts.append(tube(rows, cuff, fw.weights))
        for i in range(3):
            parts.append(disc((s * 0.555, -0.02 + 0.02 * i, 1.415 + 0.099), (0, 0, 1), 0.007, 0.004, trim(0.95), fw.weights))
    # Facings folded back down the front, a wide collar.
    for s in (1, -1):
        rows = []
        for z, w in ((0.99, 0.022), (1.1, 0.034), (1.22, 0.044), (1.34, 0.052), (1.44, 0.056), (1.5, 0.05)):
            row = []
            for t in (0.0, 0.5, 1.0):
                p = on.front(s * (g0 + w * t), z)
                row.append(p + Vector((s * 0.2, -1.0, 0.25 if z > 1.44 else 0.0)).normalized() * (0.0415 + 0.004 * (1 - abs(t - 0.4))))
            rows.append(row)
        parts.append(sheet(rows, accent(0.85, 0.012), on.weights, 0.003, (0, -1, 0.1)))
        for i in range(6):
            z = 1.4 - i * 0.075
            parts.append(disc(on.front(s * (g0 + 0.03), z) + Vector((0, -0.047, 0)), (0, -1, 0), 0.0085, 0.004, trim(0.95), on.weights))
    parts.append(collar(1.51, 0.112, 0.096, 0.055, accent(0.85, 0.015), gap=42.0, lean=0.035))
    return finish("sea_coat", parts, 512)


def build_breeches():
    """Baggy canvas to just below the knee, the ends in tatters."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.03)
        r -= 0.1 * (np.abs(((x * 1.0 + y * 0.5) * 24) % 1 - 0.5) < 0.05) * (z < 0.9)
        r -= 0.18 * ((np.abs(x) < 0.004) & (z > 0.84) & (y < 0))
        for cx, cz in ((0.14, 0.66), (-0.12, 0.74), (0.17, 0.52)):                   # patches
            e = np.maximum(np.abs(x - cx), np.abs(z - cz)) / 0.03
            r = np.where((e < 1) & (y < -0.02), r * 0.86, r)
            r -= 0.16 * ((np.abs(e - 1) < 0.1) & (y < -0.02) & (np.abs(((x + z) * 120) % 1 - 0.5) < 0.3))
        r -= 0.14 * smoothstep_np(0.5, 0.4, z)
        return out(r)
    shape = around_leg(lambda co: 1.0 + 0.34 * smoothstep(0.86, 0.6, co.z))
    cuts = [((0, 0, z), (0, 0, 1)) for z in (0.42, 0.62, 1.03)]
    parts = [shell(LEGS, 0.0105, paint, cuts=cuts, keep=lambda c: 0.42 < c.z < 1.03, shape=shape)]
    tat = []
    on = body(["shins", "thighs"])
    for s in (1, -1):
        cx = s * leg_x(0.42)
        for i in range(12):
            a, b = 2 * math.pi * i / 12, 2 * math.pi * (i + 0.9) / 12
            q = []
            for t in (a, b):
                hit = on.bvh.ray_cast(Vector((cx + math.sin(t) * 0.14, -math.cos(t) * 0.14, 0.425)), Vector((-math.sin(t), math.cos(t), 0)))
                p = hit[0] if hit[0] else Vector((cx + math.sin(t) * 0.06, -math.cos(t) * 0.06, 0.425))
                d = Vector((math.sin(t), -math.cos(t), 0)) * 0.0105
                q.append(Vector((cx + (p.x + d.x - cx) * 1.34, (p.y + d.y) * 1.34, 0.424)))
            m = (q[0] + q[1]) / 2 + Vector((0, 0, -0.025 - 0.02 * ((i * 7) % 3)))
            tat.append((q[0], q[1], m))
    parts.append(triangles(tat, cloth(0.66, 0.03), on.weights))
    return finish("breeches", parts, 512)


def build_bucket_boots():
    """Tall boots with the tops turned down, a strap and buckle over the foot."""
    lea = lambda P, n: out(shade(P, n, 0.78, 0.035) - 0.25 * (P[:, 2] < 0.012))         # noqa: E731
    shape = lambda co: (co.x, co.y, -0.002 if co.z < 0.02 else co.z)                      # noqa: E731
    parts = [shell(["feet", "shins"], lambda co, no: 0.012 + 0.014 * smoothstep(0.2, 0.42, co.z), lea, cuts=[((0, 0, 0.42), (0, 0, 1))], keep=lambda c: c.z < 0.42, shape=shape)]
    for s in (1, -1):
        cx = s * leg_x(0.43)
        rows = []
        for z, r, dr in ((0.4, 0.078, 0.0), (0.455, 0.1, 0.0), (0.45, 0.108, 0.0), (0.36, 0.118, 0.0), (0.345, 0.108, 0.0)):
            rows.append([(cx - s * (0.43 - z) * -0.084 + math.sin(2 * math.pi * i / 14) * r * 0.92, 0.012 - math.cos(2 * math.pi * i / 14) * r, z - 0.012 * math.cos(2 * math.pi * i / 14)) for i in range(14)])
        parts.append(tube(rows, accent(0.8, 0.03), SHIN))
        on = body(["feet", "shins"])
        strap, path = ribbon([(cx + s * 0.02 - 0.05, -0.02, 0.07), (cx + s * 0.02, -0.075, 0.09), (cx + s * 0.02 + 0.05, -0.02, 0.07)], 0.024, 0.014, leather(0.62), on, 0.004, steps=2, side=(0, 0.45, 0.9), weigh=FOOT)
        parts.append(strap)
        p, no = path[len(path) // 2]
        t = no.cross(Vector((1, 0, 0))).normalized()
        parts.append(boxes([(-0.018, 0.018, -0.002, 0.005, -0.017, 0.017)], trim(0.95), FOOT, 0.0, lambda v, p=p, no=no, t=t: p + Vector((v.x, 0, 0)) + no * (v.y + 0.004) + t * v.z))
        parts.append(boxes([(-0.01, 0.01, 0.005, 0.0065, -0.009, 0.009)], leather(0.5), FOOT, 0.0, lambda v, p=p, no=no, t=t: p + Vector((v.x, 0, 0)) + no * (v.y + 0.004) + t * v.z))
    parts.append(boxes([(s * 0.193 - 0.034, s * 0.193 + 0.034, 0.028, 0.088, -0.006, 0.014) for s in (1, -1)], cloth(0.32, 0.01), FOOT))
    return finish("bucket_boots", parts)


def build_buckle_shoes():
    """Black shoes with square brass buckles, and stockings (the second colour) to the knee."""
    def shoe(P, n):
        r = 0.82 + 0.14 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.015)
        return out(r - 0.35 * (P[:, 2] < 0.012))

    def hose(P, n):
        r = shade(P, n, 0.88, 0.015)
        return out(r - 0.07 * (np.abs((P[:, 2] * 210) % 2 - 1) < 0.3), np.ones(len(P)))
    flat = lambda co: (co.x, co.y, -0.004 if co.z < 0.02 else co.z)      # noqa: E731
    parts = [shell(["feet"], 0.0105, shoe, cuts=[((0, 0, 0.085), (0, 0, 1))], keep=lambda c: c.z < 0.085, shape=flat),
             shell(["feet", "shins"], 0.0055, hose, cuts=[((0, 0, 0.06), (0, 0, 1)), ((0, 0, 0.455), (0, 0, 1))], keep=lambda c: 0.06 < c.z < 0.455)]
    on = body(["feet"])
    for s in (1, -1):
        p, no = on.snap(Vector((s * 0.19, -0.09, 0.12)))
        t = no.cross(Vector((1, 0, 0))).normalized()
        put = lambda v, p=p, no=no, t=t: p + Vector((v.x, 0, 0)) + no * (v.y + 0.0105) + t * v.z       # noqa: E731
        parts.append(boxes([(-0.03, 0.03, 0.0, 0.006, -0.018, 0.018)], cloth(0.7, 0.02), FOOT, 0.003, put))
        parts.append(boxes([(-0.02, 0.02, 0.005, 0.01, -0.017, 0.017)], trim(0.95), FOOT, 0.0, put))
        parts.append(boxes([(-0.011, 0.011, 0.009, 0.0112, -0.009, 0.009)], cloth(0.3), FOOT, 0.0, put))
    parts.append(boxes([(s * 0.193 - 0.034, s * 0.193 + 0.034, 0.028, 0.085, -0.006, 0.014) for s in (1, -1)], cloth(0.35, 0.01), FOOT))
    return finish("buckle_shoes", parts)


def _flintlock(place, wood, metal, w):
    """A little flintlock pistol for show: place(x across, y out, z up) puts it on the body; muzzle down."""
    parts = [boxes([(-0.011, 0.011, 0.0, 0.02, -0.13, 0.02)], wood, w, 0.004, place),
             boxes([(-0.011, 0.011, 0.0, 0.02, 0.015, 0.075)], wood, w, 0.004, lambda v: place(Vector((v.x + (v.z - 0.015) * 0.55, v.y, v.z)))),
             boxes([(-0.007, 0.007, 0.012, 0.026, -0.155, 0.0)], metal, w, 0.0, place),
             boxes([(0.026, 0.05, -0.002, 0.022, 0.07, 0.083)], metal, w, 0.003, place),
             boxes([(-0.017, -0.009, 0.006, 0.018, 0.0, 0.03)], metal, w, 0.0, place)]
    return parts


def build_pirate_sash():
    """A long sash wound twice and knotted on the hip, a broad belt over it, two pistols stuck through."""
    on = body(["hips", "torso"])

    def paint(P, n):
        x, y, z = P.T
        return out(shade(P, n, 0.84, 0.02) - 0.16 * (np.abs(((z + x * 0.12) * 58) % 1 - 0.5) < 0.1))
    w = lambda p: {"Hips": 0.7, "Spine": 0.3}        # noqa: E731
    pts = [(math.sin(a) * 0.3, -math.cos(a) * 0.25, 1.0) for a in [2 * math.pi * i / 20 for i in range(20)]]
    band, path = ribbon(pts, 0.1, 0.02, paint, on, 0.006, closed=True, steps=1, side=(0, 0, 1), weigh=w)
    parts = [band]
    belt, bp = ribbon([(p[0], p[1], 0.985 + 0.012 * math.sin(math.atan2(p[0], -p[1]))) for p in pts], 0.04, 0.0275, accent(0.78, 0.03), on, 0.005, closed=True, steps=1, side=(0, 0, 1), weigh=w)
    parts.append(belt)
    b = on.front(0, 0.985)
    parts.append(boxes([(-0.034, 0.034, b.y - 0.041, b.y - 0.033, 0.953, 1.017)], trim(0.95), w, 0.004))
    parts.append(boxes([(-0.02, 0.02, b.y - 0.043, b.y - 0.04, 0.967, 1.003)], accent(0.6), w))

    def at(deg, src=path):
        a = math.radians(deg)
        return min(src, key=lambda q: abs((math.atan2(q[0].x, -q[0].y) - a + math.pi) % (2 * math.pi) - math.pi))
    p, no = at(-62)
    parts.append(boxes([(p.x - 0.026, p.x + 0.02, p.y - 0.03, p.y + 0.004, 0.985, 1.035)], cloth(0.86), w, 0.009))
    for dx, l in ((-0.022, 0.36), (0.012, 0.28)):
        q = p + Vector((dx, 0, 0))
        parts.append(sheet([[q + Vector((-0.02, -0.016, 0.0)), q + Vector((0.02, -0.02, 0.0))], [q + Vector((-0.035, -0.03, -l * 0.5)), q + Vector((0.018, -0.036, -l * 0.5))],
                            [q + Vector((-0.045, -0.034, -l)), q + Vector((0.02, -0.042, -l + 0.015))]], paint, lambda v: {"Hips": 0.45, "RightUpperLeg": 0.55} if v.z < 0.95 else {"Hips": 1.0}, 0.003))
        parts.append(triangles([(q + Vector((-0.045 + 0.013 * i, -0.036, -l + 0.003 * i)), q + Vector((-0.034 + 0.013 * i, -0.037, -l + 0.003 * i)), q + Vector((-0.04 + 0.013 * i, -0.037, -l - 0.03))) for i in range(5)],
                               trim(0.9), lambda v: {"Hips": 0.45, "RightUpperLeg": 0.55}))
    for deg, lean in ((28, 0.5), (52, 0.42)):
        p, no = at(deg)
        t = no.cross(Vector((0, 0, 1))).normalized()

        def place(v, p=p, no=no, t=t, lean=lean):
            u = Vector((v[0] * math.cos(lean) - v[2] * math.sin(lean), v[1], v[0] * math.sin(lean) + v[2] * math.cos(lean)))
            return p + t * -u.x + no * (u.y + 0.012) + Vector((0, 0, u.z + 0.03))
        parts += _flintlock(place, accent(0.95, 0.04), trim(0.85), w)
    return finish("pirate_sash", parts)


def build_cutlass_baldric():
    """A broad shoulder belt with a cutlass hanging at the left hip."""
    on = body(["torso"])
    lea = leather(0.78)
    pts = [(-0.115, 0.03, 1.55), (-0.1, -0.05, 1.5), (-0.07, -0.13, 1.42), (-0.01, -0.15, 1.32), (0.06, -0.14, 1.2), (0.125, -0.1, 1.08), (0.165, 0.0, 1.0),
           (0.125, 0.1, 1.05), (0.05, 0.12, 1.18), (-0.03, 0.14, 1.32), (-0.09, 0.15, 1.42), (-0.11, 0.1, 1.5)]
    band, path = ribbon(pts, 0.055, 0.04, lea, on, 0.005, closed=True, steps=2)
    parts = [band]
    p, no = path[5]
    s = no.cross((path[6][0] - path[4][0]).normalized()).normalized()
    t = (path[6][0] - path[4][0]).normalized()
    put = lambda v: p + s * v.x + no * v.y + t * v.z        # noqa: E731
    parts.append(boxes([(-0.034, 0.034, 0.004, 0.011, -0.026, 0.026)], trim(0.95), on.weights, 0.004, put))
    parts.append(boxes([(-0.02, 0.02, 0.01, 0.0125, -0.013, 0.013)], leather(0.55), on.weights, 0.0, put))
    # The cutlass: a broad curved scabbard back along the thigh, a shell guard and a grip.
    w = lambda q: {"Hips": 0.55, "LeftUpperLeg": 0.45}      # noqa: E731
    rows = []
    for i in range(7):
        u = i / 6
        c = Vector((0.262 + 0.02 * u, -0.05 + 0.33 * u + 0.05 * u * u, 0.955 - 0.42 * u + 0.05 * u * u))
        half = 0.026 * (1 - 0.2 * u) * (0.35 if i == 6 else 1.0)
        rows.append([c + Vector((-0.008, -half * 0.7, -half * 0.7)), c + Vector((0.008, -half * 0.7, -half * 0.7)), c + Vector((0.008, half * 0.7, half * 0.7)), c + Vector((-0.008, half * 0.7, half * 0.7))])
    parts.append(tube(rows[:-2], accent(0.8, 0.02), w, caps=True))
    parts.append(tube([[v + (v - sum(r, Vector()) / 4) * 0.12 for v in r] for r in rows[-3:]], trim(0.85), w, caps=True))
    top = Vector((0.262, -0.05, 0.955))
    d = Vector((0, -0.62, 0.78)).normalized()
    parts.append(prism(top + d * 0.055, d, (1, 0, 0), 0.013, 0.09, 6, accent(0.55, 0.03), w))
    parts.append(ball(top + d * 0.108, 0.015, 0.015, 0.015, trim(0.95), w, 4, 6))
    parts.append(disc(top + d * 0.006, d, 0.04, 0.007, trim(0.9), w, 8))
    bow = [top + d * 0.012 + Vector((0, -0.03, -0.026)), top + d * 0.05 + Vector((0, -0.042, -0.034)), top + d * 0.09 + Vector((0, -0.028, -0.022)), top + d * 0.108]
    parts.append(ribbon(bow, 0.02, 0.0, trim(0.92), None, 0.003, snap=False, steps=1, side=(1, 0, 0), weigh=w)[0])
    return finish("cutlass_baldric", parts)


def build_parrot():
    """A parrot, on the left shoulder."""
    c = Vector((0.17, 0.0, 1.6))
    lean = lambda v: c + Vector((v[0], v[1] + v[2] * 0.18, v[2]))        # noqa: E731

    def plumage(P, n):
        r = shade(P, n, 0.86, 0.03)
        return out(r - 0.14 * (np.abs(((P[:, 2] + np.abs(P[:, 0] - c.x) * 0.5) * 60) % 1 - 0.5) < 0.14))

    def wing(P, n):
        z = P[:, 2] - c.z
        r = shade(P, n, 0.9, 0.02) - 0.22 * (np.abs(((P[:, 1] + z * 0.35) * 75) % 1 - 0.5) < 0.12)
        return out(r, z < 0.03)
    parts = [ball((0, 0, 0), 0.036, 0.042, 0.066, plumage, UPPER, 7, 10), ball((0, 0, 0), 0.029, 0.033, 0.031, plumage, UPPER, 6, 10)]
    for v in parts[0].data.vertices:
        v.co = lean(v.co)
    for v in parts[1].data.vertices:
        v.co = lean(v.co + Vector((0, -0.016, 0.078)))
    face = lambda P, n: out(shade(P, n, 0.98, 0.01), None, np.zeros(len(P)))       # noqa: E731
    for s in (1, -1):
        rows = []
        for z, y0, y1, x in ((0.045, -0.022, 0.02, 0.034), (0.01, -0.03, 0.045, 0.043), (-0.035, -0.012, 0.062, 0.036), (-0.085, 0.022, 0.066, 0.02), (-0.115, 0.05, 0.062, 0.01)):
            rows.append([lean((s * x * 0.9, y0, z)), lean((s * x * 1.05, (y0 + y1) / 2, z)), lean((s * x * 0.8, y1, z))])
        parts.append(sheet(rows, wing, UPPER, 0.004, (s, 0, 0)))
        parts.append(disc(lean((s * 0.0255, -0.027, 0.083)), (s, -0.4, 0.1), 0.008, 0.002, trim(1.0), UPPER, 6))
        parts.append(disc(lean((s * 0.0272, -0.028, 0.083)), (s, -0.4, 0.1), 0.0042, 0.002, cloth(0.08, 0.0), UPPER, 5))
        parts.append(boxes([(s * 0.016 - 0.004, s * 0.016 + 0.004, -0.024, 0.016, -0.074, -0.064)], cloth(0.3), UPPER, 0.0, lambda v: c + v))
    # Hooked beak, tail feathers.
    beak = []
    for y, z, rr in ((-0.04, 0.083, 0.014), (-0.056, 0.081, 0.011), (-0.066, 0.07, 0.007), (-0.066, 0.056, 0.001)):
        beak.append([lean((math.cos(2 * math.pi * i / 6) * rr, y, z + math.sin(2 * math.pi * i / 6) * rr)) for i in range(6)])
    parts.append(tube(beak, trim(0.95, 0.01), UPPER))
    for dx, l in ((-0.01, 0.17), (0.0, 0.2), (0.01, 0.17)):
        parts.append(sheet([[c + Vector((dx - 0.009, 0.0, -0.05)), c + Vector((dx + 0.009, 0.0, -0.05))], [c + Vector((dx * 1.6 - 0.01, 0.035 + l * 0.3, -0.05 - l * 0.6)), c + Vector((dx * 1.6 + 0.01, 0.035 + l * 0.3, -0.05 - l * 0.6))],
                            [c + Vector((dx * 2 - 0.004, 0.035 + l * 0.42, -0.05 - l)), c + Vector((dx * 2 + 0.004, 0.035 + l * 0.42, -0.05 - l))]], accent(0.9, 0.03) if dx else plumage, UPPER, 0.003, (0, 1, 0)))
    return finish("parrot", parts)


def build_treasure_chest():
    """A small iron-bound chest roped to the back, too full to shut."""
    def wood(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.76, 0.045)
        return out(r - 0.25 * (np.abs(((z + (np.abs(n[2]) > 0.8) * y) * 21) % 1 - 0.5) < 0.05))
    x0, x1, y0, y1 = -0.19, 0.19, 0.17, 0.36
    parts = [boxes([(x0, x1, y0, y1, 1.0, 1.17)], wood, UPPER)]
    # The lid: half a barrel, hinged against the back and standing open a crack.
    ang = math.radians(-13)
    hinge = Vector((0, y0, 1.19))

    def lid(v):
        d = Vector(v) - hinge
        return hinge + Vector((d.x, d.y * math.cos(ang) + d.z * math.sin(ang), -d.y * math.sin(ang) + d.z * math.cos(ang)))
    cy, ry = (y0 + y1) / 2, (y1 - y0) / 2
    prof = [(cy - math.cos(a) * ry, 1.19 + math.sin(a) * 0.075) for a in [math.pi * i / 7 for i in range(8)]]
    parts.append(tube([[lid((x, y, z)) for y, z in prof] for x in (x0, x1)], wood, UPPER, caps=True))
    iron = trim(0.85, 0.03)
    for x in (-0.175, -0.06, 0.06, 0.175):
        parts.append(boxes([(x - 0.014, x + 0.014, y0 - 0.003, y1 + 0.004, 0.996, 1.172)], iron, UPPER))
        p2 = [(cy - math.cos(a) * (ry + 0.004), 1.19 + math.sin(a) * 0.079) for a in [math.pi * i / 7 for i in range(8)]]
        parts.append(tube([[lid((xx, y, z)) for y, z in p2] for xx in (x - 0.014, x + 0.014)], iron, UPPER, caps=True))
    parts.append(boxes([(-0.026, 0.026, y1, y1 + 0.014, 1.1, 1.165)], iron, UPPER, 0.004))
    parts.append(boxes([(-0.005, 0.005, y1 + 0.012, y1 + 0.016, 1.12, 1.145)], cloth(0.1, 0.0), UPPER))
    # Coins heaped in the gap.
    gold = accent(1.0, 0.05)
    rng = np.random.default_rng(3)
    for i in range(15):
        x = -0.165 + 0.33 * i / 14
        parts.append(disc((x, y1 - 0.025 - 0.03 * rng.random(), 1.172 + 0.012 * rng.random()), (rng.uniform(-0.5, 0.5), rng.uniform(0.0, 0.7), 1), 0.017, 0.006, gold, UPPER, 7))
    parts.append(boxes([(x0 + 0.02, x1 - 0.02, y0 + 0.02, y1 - 0.012, 1.15, 1.178)], gold, UPPER))
    # Rope over both shoulders.
    on = body(["torso"])
    for s in (1, -1):
        st = [(s * 0.1, 0.16, 1.36), (s * 0.105, 0.09, 1.5), (s * 0.105, 0.0, 1.54), (s * 0.1, -0.07, 1.48), (s * 0.105, -0.12, 1.36), (s * 0.13, -0.08, 1.2), (s * 0.15, 0.02, 1.12), (s * 0.12, 0.14, 1.08)]
        pts = []
        for a, b in zip(st, st[1:]):
            for q in (0.0, 0.5):
                co, no = on.snap(Vector(a).lerp(Vector(b), q))
                pts.append(co + no * 0.045)
        rope = lambda P, n: out(shade(P, n, 0.9, 0.03) - 0.25 * (np.abs(((P[:, 2] + P[:, 0] + P[:, 1]) * 70) % 1 - 0.5) < 0.16), None, None)      # noqa: E731
        parts.append(wire(pts, 0.0095, rope, UPPER, sides=5))
    return finish("treasure_chest", parts, 512)


def build_boarding_cuirass():
    """A polished breast and back with a sharp keel down the middle, gilt edges, plates over the hips."""
    on = body(["torso"])

    def steel(P, n):
        x, y, z = P.T
        r = 0.72 + 0.24 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.015)
        r -= 0.12 * ((np.abs(((z - np.abs(x) * 0.6) * 22) % 1 - 0.5) < 0.05) & (y < 0))
        return out(r)
    parts = []
    xs = [-0.178, -0.135, -0.07, 0.0, 0.07, 0.135, 0.178]
    for s, base in ((-1, 0.108), (1, 0.121)):
        grid, ob = k._plate(on, s, xs, [1.1, 1.19, 1.3, 1.4, 1.485], 0.086, base, 0.055, steel, flute=0.022 if s < 0 else 0.0)
        parts.append(ob)
        for row in (grid[0], grid[-1]):
            parts.append(ribbon([p + Vector((0, s * 0.002, 0)) for p in row], 0.014, 0.0, trim(0.92), None, 0.004, snap=False, steps=1, side=(0, 0, 1), weigh=CHEST)[0])
        for j in (0, 6):
            parts.append(ribbon([grid[i][j] + Vector((0, s * 0.003, 0)) for i in range(5)], 0.013, 0.0, trim(0.92), None, 0.004, snap=False, steps=1, side=(1, 0, 0), weigh=CHEST)[0])
    lea = accent(0.75, 0.03)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.1, -0.164, 1.47), (s * 0.105, -0.06, 1.541), (s * 0.108, 0.04, 1.562), (s * 0.1, 0.17, 1.47)], 0.042, 0.0, lea, on, 0.006, snap=False, steps=2, side=(1, 0, 0), weigh=UPPER)[0])
        for y, z in ((-0.115, 1.511), (-0.065, 1.539), (-0.02, 1.553)):
            parts.append(disc((s * 0.103, y, z + 0.006), (0, -0.4, 1), 0.012, 0.005, trim(0.95), UPPER, 6))
        for z in (1.17,):
            parts.append(ribbon([(s * 0.16, -0.125, z), (s * 0.192, -0.05, z), (s * 0.194, 0.05, z), (s * 0.16, 0.14, z)], 0.032, 0.0, lea, on, 0.005, snap=False, steps=2, side=(0, 0, 1), weigh=CHEST)[0])
        # Tassets: three overlapping plates over the front of each hip.
        for i in range(3):
            rows = []
            for dz, dr in ((0.0, 0.0), (-0.05, 0.012)):
                rows.append([(s * math.sin(a) * (0.19 + 0.01 * i + dr), -math.cos(a) * (0.183 + 0.01 * i + dr), 1.095 - 0.044 * i + dz) for a in [math.radians(6 + 15 * j) for j in range(5)]])
            parts.append(sheet(rows, steel, lambda p, s=s: {"Hips": 0.7, ("LeftUpperLeg" if s > 0 else "RightUpperLeg"): 0.3}, 0.004, (s * 0.6, -0.8, 0)))
    return finish("boarding_cuirass", parts, 512)


# ================================================================= the cartel

def build_skull_balaclava():
    """A tight balaclava with a skull's jaw printed over the mouth."""
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = 0.8 + 0.12 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.02)
        front = y < -0.035
        jaw = front & (z < 1.678 - ax * 0.12) & (z > 1.562 + ax * 0.35) & (ax < 0.072)
        nose = (ax < 0.014 - np.abs(z - 1.662) * 0.55) & (z > 1.645) & (z < 1.684)
        cheek = (ax > 0.034 + np.abs(z - 1.652) * 0.4) & (ax < 0.056) & near(z, 1.65, 0.016)
        mouth = near(z, 1.619 + ax * 0.1, 0.0022)
        tooth = near(z, 1.619 + ax * 0.1, 0.017) & (ax < 0.05)
        gaps = tooth & (np.abs((ax * 105) % 1 - 0.5) > 0.4)
        chin = near(z, 1.58, 0.004) & (ax < 0.018)
        bone = jaw & ~nose & ~cheek & ~mouth & ~gaps & ~chin
        brow = front & (z > 1.752) & (z < 1.775) & near(ax, 0.036, 0.022) & (np.abs(((ax - 0.036) * 1.0) ** 2 / 0.0005 + (z - 1.752)) < 0.018) & False
        r = np.where(bone, 0.93 + k.noise(len(P), 0.05) - 0.18 * (np.hypot(ax - 0.05, z - 1.6) < 0.016), r)
        return out(r, bone | brow)
    window = lambda c: c.y < -0.08 and 1.682 < c.z < 1.742 and abs(c.x) < 0.075         # noqa: E731
    fr = lambda c: c.y < -0.05       # noqa: E731
    parts = [shell(["head", "neck"], 0.0065, paint, cuts=[((0, 0, 1.742), (0, 0, 1), fr), ((0, 0, 1.682), (0, 0, 1), fr), ((0, -0.08, 0), (0, 1, 0), lambda c: 1.66 < c.z < 1.76)],
                   keep=lambda c: c.z > 1.505 and not window(c))]
    return finish("skull_balaclava", parts, 512)


def build_aviators():
    parts = []
    drop = [(-0.026, 0.012), (-0.02, 0.018), (0.012, 0.018), (0.024, 0.012), (0.026, -0.002), (0.018, -0.018), (0.002, -0.026), (-0.016, -0.02), (-0.026, -0.004)]
    for s in (1, -1):
        cx, cz = s * 0.036, 1.704
        pts = [Vector((cx + s * x, -0.156 + 0.008 * max(0.0, (x + 0.01) / 0.036) ** 2, cz + z)) for x, z in drop]
        c = sum(pts, Vector()) / len(pts) + Vector((0, -0.003, 0))
        lens = lambda P, n: out(0.85 + 0.25 * smoothstep_np(1.72, 1.68, P[:, 2]) + 0.35 * near(P[:, 2] - np.abs(P[:, 0]) * 0.4, 1.7, 0.0035))        # noqa: E731
        parts.append(triangles([(pts[i], pts[(i + 1) % 9], c) if s < 0 else (pts[(i + 1) % 9], pts[i], c) for i in range(9)], lens, HEAD))
        parts.append(wire(pts, 0.0018, trim(0.98, 0.0), HEAD, closed=True, sides=3))
        parts.append(wire([(s * 0.062, -0.146, 1.712), (s * 0.084, -0.115, 1.714), (s * 0.085, -0.03, 1.712), (s * 0.083, -0.012, 1.695)], 0.002, trim(0.95, 0.0), HEAD, sides=3))
    for z in (1.716, 1.706):
        parts.append(wire([(-0.011, -0.157, z), (0, -0.162, z + 0.002), (0.011, -0.157, z)], 0.0018, trim(0.98, 0.0), HEAD, sides=3))
    return finish("aviators", parts, 128)


def build_silk_shirt():
    """Short-sleeved printed silk, untucked, open halfway down under a camp collar."""
    on = body(TORSO)
    V = (0.006, 1.235, 0.066, 1.505)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.88, 0.008)
        r -= 0.14 * ((y < 0) & near(x, -0.008, 0.002) & (z < 1.235))
        r -= 0.12 * near(np.abs(x), 0.363, 0.002)
        return out(r, near(np.abs(x), 0.371, 0.005) | near(z, 0.862, 0.005))
    loose = lambda co, no: 0.0125 + 0.008 * smoothstep(1.1, 0.88, co.z) + 0.008 * smoothstep(0.25, 0.37, abs(co.x))      # noqa: E731
    parts = [shell(["torso", "upper_arms", "hips"], loose, paint, cuts=v_cuts(*V) + [((0, 0, 0.92), (0, 0, 1))] + [((s * 0.376, 0, 0), (1, 0, 0)) for s in (1, -1)],
                   keep=lambda c: c.z > 0.92 and abs(c.x) < 0.376 and not in_v(c, *V))]
    parts += skirt(0.935, 0.855, 0.0215, 0.006, paint, gaps=((90, 1.5), (270, 1.5)), n=22, rows=2, leg=0.5, top_bones=True)
    parts += lapels(1.235, 0.066, 1.5, 0.05, 0.017, cloth(0.98, 0.006), notch=0.7)
    parts.append(collar(1.494, 0.096, 0.086, 0.036, cloth(0.96, 0.006), gap=44.0, lean=0.03))
    for i in range(4):
        parts.append(disc(on.front(0.004, 1.2 - i * 0.08) + Vector((0, -0.015, 0)), (0, -1, 0), 0.0055, 0.003, trim(0.95), on.weights, 5))
    return finish("silk_shirt", parts, 512)


def build_gold_chain():
    """Two gold chains, one with a medallion."""
    on = body(["torso", "neck"])
    parts = []
    for low, r, n in ((1.405, 0.0042, 26), (1.33, 0.0052, 30)):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n
            f = (1 + math.cos(a)) / 2                                         # 1 at the front
            x = math.sin(a) * (0.086 - 0.014 * f)
            z = 1.555 - (1.555 - low) * f ** 1.5
            y = 0.015 - math.cos(a) * 0.09
            co, no = on.snap(Vector((x, y - 0.03 * f, z)))
            pts.append(co + no * 0.0235)
        parts.append(wire(pts, lambda t, r=r, n=n: r * (1.0 if round(t * (n - 1)) % 2 else 0.62), trim(0.98, 0.02), on.weights, closed=True, sides=4))
    p = on.front(0, 1.318)
    parts.append(disc(p + Vector((0, -0.021, 0)), (0, -1, 0), 0.021, 0.006, trim(0.98, 0.02), on.weights, 12))
    parts.append(disc(p + Vector((0, -0.026, 0)), (0, -1, 0), 0.013, 0.003, trim(0.75, 0.02), on.weights, 6))
    return finish("gold_chain", parts, 128)


def build_comms_headset():
    """Ear cups on a band, a boom microphone, a cable down to a push-to-talk on the collar."""
    parts = []
    for s in (1, -1):
        parts.append(prism((s * 0.104, -0.026, 1.692), (s, 0, 0), (0, 0, 1), 0.04, 0.034, 8, cloth(0.8), HEAD, 0.84))
        parts.append(prism((s * 0.09, -0.026, 1.692), (s, 0, 0), (0, 0, 1), 0.043, 0.012, 8, accent(0.6), HEAD))
        parts.append(boxes([(s * 0.122 - 0.004, s * 0.122 + 0.004, -0.042, -0.01, 1.68, 1.704)], accent(0.85), HEAD, 0.003))
    band = [(math.cos(a) * 0.112, -0.026 + 0.01 * math.sin(a), 1.7 + math.sin(a) * 0.152) for a in [math.pi * i / 10 for i in range(11)]]
    parts.append(ribbon(band, 0.026, 0.0, cloth(0.7), None, 0.006, snap=False, steps=1, side=(0, 1, 0), weigh=HEAD)[0])
    parts.append(wire([(0.108, -0.045, 1.672), (0.1, -0.105, 1.64), (0.066, -0.158, 1.622), (0.036, -0.178, 1.62)], 0.0028, cloth(0.45), HEAD))
    parts.append(ball((0.028, -0.18, 1.62), 0.013, 0.008, 0.008, accent(0.5), HEAD, 4, 6))
    parts.append(wire([(-0.112, 0.01, 1.66), (-0.1, 0.04, 1.6), (-0.088, 0.03, 1.555)], 0.0026, cloth(0.4), HEAD, sides=3))
    return finish("comms_headset", parts, 128)


def build_assault_carrier():
    """A loaded plate carrier: rifle magazines in open-top pouches, a radio with its aerial up,
    a flap over the belt buckle, pads on the shoulders and pouches round the sides."""
    on = body(["torso"])

    def web(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.78, 0.022)
        rows = (np.abs(((z - 1.0) * 39.4) % 1 - 0.5) < 0.1) & (abs(n[1]) > 0.6)
        return out(r - 0.2 * rows)
    f, b = -0.142, 0.156
    parts = [boxes([(-0.145, 0.145, f - 0.045, f, 1.13, 1.49), (-0.145, 0.145, b, b + 0.045, 1.12, 1.485)], web, CHEST, 0.008,
                   lambda v: (v.x * (0.78 if v.z > 1.45 else 1.0), v.y, v.z))]
    # Cummerbund and shoulder straps.
    for s in (1, -1):
        parts.append(ribbon([(s * 0.12, -0.12, 1.19), (s * 0.17, 0.0, 1.19), (s * 0.12, 0.12, 1.19)], 0.1, 0.024, web, on, 0.008, steps=3, side=(0, 0, 1))[0])
        parts.append(ribbon([(s * 0.09, -0.125, 1.46), (s * 0.1, -0.06, 1.505), (s * 0.105, 0.02, 1.53), (s * 0.095, 0.11, 1.47)], 0.062, 0.028, accent(0.8, 0.025), on, 0.016, steps=2)[0])
        x = s * 0.2
        parts.append(boxes([(x - 0.022, x + 0.022, -0.06, 0.0, 1.14, 1.24), (x - 0.022, x + 0.022, 0.012, 0.07, 1.14, 1.24)], web, CHEST, 0.006))
    # Four curved rifle magazines standing in their pouches.
    for i, x in enumerate((-0.105, -0.035, 0.035, 0.105)):
        parts.append(boxes([(x - 0.031, x + 0.031, f - 0.082, f - 0.043, 1.12, 1.235)], web, CHEST, 0.005))
        rows = []
        for t in (0.0, 0.5, 1.0):
            z = 1.2 + 0.1 * t
            y = f - 0.06 - 0.016 * t * t
            rows.append([(x - 0.012, y - 0.026, z), (x + 0.012, y - 0.026, z), (x + 0.012, y + 0.022, z), (x - 0.012, y + 0.022, z)])
        ang = []
        for r in rows:                                                       # (edge on to the chest, like they're worn)
            cx, cy = x, (r[0][1] + r[2][1]) / 2
            ang.append([(cx + (q[1] - cy), cy + (q[0] - cx), q[2]) for q in r])
        parts.append(tube(ang, trim(0.75, 0.03), CHEST, caps=True))
    # Admin pouch, a patch, the radio.
    parts.append(boxes([(-0.03, 0.09, f - 0.066, f - 0.043, 1.335, 1.42)], web, CHEST, 0.005))
    parts.append(boxes([(0.0, 0.062, f - 0.069, f - 0.065, 1.36, 1.4)], accent(1.0, 0.03), CHEST))
    parts.append(boxes([(-0.128, -0.07, f - 0.08, f - 0.043, 1.3, 1.42)], accent(0.6, 0.02), CHEST, 0.006))
    parts.append(boxes([(-0.112, -0.086, f - 0.082, f - 0.078, 1.375, 1.405)], cloth(0.25, 0.01), CHEST))
    parts.append(wire([(-0.12, f - 0.06, 1.42), (-0.123, f - 0.058, 1.5), (-0.132, f - 0.05, 1.6)], lambda t: 0.005 - 0.0025 * t, accent(0.4), CHEST))
    # Flap over the belly.
    parts.append(boxes([(-0.095, 0.095, f - 0.036, f - 0.012, 0.965, 1.12)], web, lambda p: {"Spine": 0.7, "Hips": 0.3}, 0.008))
    # Drag handle and a hydration bulge behind.
    parts.append(boxes([(-0.09, 0.09, b + 0.043, b + 0.075, 1.17, 1.4)], web, CHEST, 0.014))
    parts.append(boxes([(-0.05, 0.05, b + 0.03, b + 0.062, 1.455, 1.475)], accent(0.8), CHEST, 0.004))
    return finish("assault_carrier", parts, 512)


def build_concealed_vest():
    """A thin carrier worn under the shirt: nothing to see but the edge of it at the neck."""
    V = (0.03, 1.40, 0.08, 1.5)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        r -= 0.16 * near(np.abs(x), 0.12, 0.006) + 0.12 * near(z, 1.135, 0.006)
        return out(r, near(z, 1.128, 0.006))
    side = lambda c: c.z > 1.3                                                # noqa: E731
    return finish("concealed_vest", [shell(TORSO, 0.0082, paint,
        cuts=v_cuts(*V) + [((0, 0, 1.12), (0, 0, 1)), ((0, 0, 1.3), (0, 0, 1))] + [((s * 0.125, 0, 0), (1, 0, 0), side) for s in (1, -1)],
        keep=lambda c: c.z > 1.12 and not (c.z > 1.3 and abs(c.x) > 0.125) and not in_v(c, *V))])


def build_thigh_rig():
    """A padded belt with a holster on the right thigh and two magazine pouches on the left."""
    on = body(["hips", "torso", "thighs"])

    def web(P, n):
        r = shade(P, n, 0.78, 0.02)
        return out(r - 0.18 * (np.abs((np.arctan2(P[:, 0], -P[:, 1]) * 7) % 1 - 0.5) < 0.07))
    pts = [(math.sin(a) * 0.3, -math.cos(a) * 0.25, 0.985) for a in [2 * math.pi * i / 20 for i in range(20)]]
    parts = [ribbon(pts, 0.055, 0.021, web, on, 0.009, closed=True, steps=1, side=(0, 0, 1), weigh=HIPS)[0]]
    b = on.front(0, 0.985)
    parts.append(boxes([(-0.026, 0.026, b.y - 0.044, b.y - 0.029, 0.96, 1.01)], trim(0.7), HIPS, 0.005))
    for s in (1, -1):
        side = "LeftUpperLeg" if s > 0 else "RightUpperLeg"
        w = lambda p, side=side: {side: 0.85, "Hips": 0.15}        # noqa: E731
        cx = s * leg_x(0.74)
        for z in (0.79, 0.69):
            loop = [(cx + math.sin(a) * 0.2, -math.cos(a) * 0.2, z) for a in [2 * math.pi * i / 12 for i in range(12)]]
            loop = [p for p in loop if (p[0] * s) > 0.035]
            parts.append(ribbon(loop if s > 0 else loop[::-1], 0.024, 0.0165, accent(0.7), on, 0.004, steps=1, side=(0, 0, 1), weigh=w)[0])
        hit = on.bvh.ray_cast(Vector((s * 0.6, -0.005, 0.74)), Vector((-s, 0, 0)))
        x = abs(hit[0].x) + 0.017 if hit[0] else 0.22
        parts.append(boxes([(s * x - 0.006 * s if s < 0 else s * x - 0.006, s * x + 0.006 if s > 0 else s * x + 0.006, -0.055, 0.055, 0.66, 0.86)], web, w, 0.0))
        parts.append(boxes([(s * (x + 0.01) - 0.008, s * (x + 0.01) + 0.008, -0.018, 0.018, 0.85, 0.975)], accent(0.7), lambda p, side=side: {side: 0.4, "Hips": 0.6}))
        xo = x + 0.024
        if s < 0:
            parts.append(boxes([(s * xo - 0.019, s * xo + 0.019, -0.04, 0.034, 0.665, 0.81)], cloth(0.62, 0.015), w, 0.008, lambda v: (v.x, v.y * (1.0 if v.z > 0.72 else 0.72) - (0.012 if v.z < 0.72 else 0.0), v.z)))
            parts.append(boxes([(s * xo - 0.014, s * xo + 0.014, -0.005, 0.038, 0.8, 0.885)], accent(0.45, 0.02), w, 0.006, lambda v: (v.x, v.y + (v.z - 0.8) * 0.3, v.z)))
            parts.append(boxes([(s * xo - 0.012, s * xo + 0.012, -0.045, 0.02, 0.805, 0.832)], accent(0.4, 0.02), w, 0.003))
        else:
            for y in (-0.024, 0.024):
                parts.append(boxes([(s * xo - 0.017, s * xo + 0.017, y - 0.02, y + 0.02, 0.68, 0.8)], web, w, 0.005))
                parts.append(boxes([(s * xo - 0.011, s * xo + 0.011, y - 0.015, y + 0.015, 0.79, 0.83)], trim(0.55), w, 0.002))
    return finish("thigh_rig", parts)


def build_trophy_belt():
    """Tooled leather with a dinner-plate buckle, a small holster behind the hip."""
    on = body(["hips", "torso"])

    def tooled(P, n):
        x, y, z = P.T
        a = np.arctan2(x, -y)
        r = shade(P, n, 0.78, 0.025)
        r -= 0.22 * (np.abs(np.abs(z - 0.99 - 0.008 * np.sin(a * 24)) - 0.004) < 0.0016)
        return out(r, near(np.abs(z - 0.99), 0.018, 0.0016))
    pts = [(math.sin(a) * 0.3, -math.cos(a) * 0.25, 0.99) for a in [2 * math.pi * i / 20 for i in range(20)]]
    parts = [ribbon(pts, 0.042, 0.0185, tooled, on, 0.004, closed=True, steps=1, side=(0, 0, 1), weigh=HIPS)[0]]
    b = on.front(0, 0.99)

    def oval(y, rx, rz):
        return [(math.cos(2 * math.pi * i / 16) * rx, y, 0.99 + math.sin(2 * math.pi * i / 16) * rz) for i in range(16)]
    y = b.y - 0.022
    gilt = lambda P, n: out(0.86 + 0.14 * (n[2] * 0.5 + 0.5) - 0.25 * near(np.hypot(P[:, 0] / 0.05, (P[:, 2] - 0.99) / 0.035), 0.82, 0.05), None, np.ones(len(P)))        # noqa: E731
    parts.append(tube([oval(y, 0.05, 0.035), oval(y - 0.007, 0.047, 0.032), oval(y - 0.009, 0.03, 0.02)], gilt, HIPS, caps=True))
    star = []
    for i in range(10):
        a0, a1 = 2 * math.pi * i / 10, 2 * math.pi * (i + 1) / 10
        r0, r1 = (0.017, 0.007) if i % 2 == 0 else (0.007, 0.017)
        star.append(((0, y - 0.0125, 0.99), (math.sin(a0) * r0, y - 0.0098, 0.99 + math.cos(a0) * r0), (math.sin(a1) * r1, y - 0.0098, 0.99 + math.cos(a1) * r1)))
    parts.append(triangles(star, cloth(0.5, 0.02), HIPS))
    hit = on.bvh.ray_cast(Vector((-0.6, 0.06, 0.95)), Vector((1, 0, 0)))
    x = (hit[0].x if hit[0] else -0.17) - 0.034
    parts.append(boxes([(x - 0.016, x + 0.016, 0.025, 0.085, 0.86, 1.0)], leather(0.7), HIPS, 0.007))
    parts.append(boxes([(x - 0.012, x + 0.012, 0.06, 0.1, 0.99, 1.045)], accent(0.85), HIPS, 0.006))
    return finish("trophy_belt", parts)


def build_ostrich_boots():
    """Short western boots in ostrich: quill bumps over the foot, a plain shaft, metal toe tips."""
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.82, 0.02)
        foot = z < 0.13
        g = np.hypot((((ax + (np.floor(y * 75) % 2) * 0.0067) * 75) % 1 - 0.5), ((y * 75) % 1 - 0.5))
        r = np.where(foot & (z > 0.02), r + 0.14 * (g < 0.2) - 0.2 * near(g, 0.27, 0.06), r)
        c = leg_x(0.2) + (0.2 - z) * 0.08
        st = (z > 0.16) & (np.abs(np.abs(ax - c) - 0.02 - 0.01 * np.sin(z * 80)) < 0.002)
        r -= 0.3 * (z < 0.012)
        return out(r, (~foot) & ~st, None)

    def shape(co):
        z = -0.002 if co.z < 0.02 else co.z
        x, y = co.x, co.y
        if y < -0.13:
            s = 1.0 if x > 0 else -1.0
            x = s * 0.192 + (x - s * 0.192) * 0.5
            y -= 0.03 if co.z < 0.06 else 0.0
        return (x, y, z)
    parts = [shell(["feet", "shins"], lambda co, no: 0.012 + 0.008 * smoothstep(0.15, 0.3, co.z), paint, cuts=[((0, 0, 0.13), (0, 0, 1)), ((0, -0.02, 0.31), (0, 0.3, 1.0))],
                   keep=lambda c: (c.z - 0.31) + 0.3 * (c.y + 0.02) < 0.0, shape=shape)]
    for s in (1, -1):
        parts.append(boxes([(s * 0.192 - 0.024, s * 0.192 + 0.024, -0.217, -0.186, -0.003, 0.028)], trim(0.95), FOOT, 0.004,
                           lambda v, s=s: (s * 0.192 + (v.x - s * 0.192) * (0.55 if v.y < -0.2 else 1.0), v.y, v.z * (0.75 if v.y < -0.2 else 1.0))))
    parts.append(boxes([(s * 0.193 - 0.031, s * 0.193 + 0.031, 0.032, 0.088, -0.006, 0.018) for s in (1, -1)], cloth(0.3, 0.01), FOOT, 0.0, lambda v: (v.x, v.y - (0.01 if v.z < 0 else 0.0), v.z)))
    return finish("ostrich_boots", parts, 512)


def build_money_bag():
    """A black duffel with the zip bust open over bricks of banknotes."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.78, 0.025)
        t = x * math.cos(math.radians(16)) - (z - 1.2) * math.sin(math.radians(16))
        return out(r - 0.18 * near(np.abs(t), 0.236, 0.003), None, near(np.abs(t), 0.13, 0.012) * 0.0)
    bag, c, ax, up = _duffel(paint, None, r=0.108)
    parts = [bag]
    band = cloth(0.42, 0.02)
    for sgn in (1, -1):
        ringp = []
        for w in (-0.013, 0.013):
            ringp.append([c + ax * (sgn * 0.13 + w) + Vector((0, math.sin(q) * 0.106, 0)) + up * (math.cos(q) * 0.115) for q in [2 * math.pi * j / 12 for j in range(12)]])
        parts.append(tube(ringp, band, UPPER))
    rng = np.random.default_rng(11)

    def bills(P, n):
        r = 0.86 + 0.1 * (n[2] * 0.5 + 0.5) + k.noise(len(P), 0.03)
        t = (P - np.array(tuple(c))) @ np.array(tuple(ax))
        edge = abs(n[1]) > 0.5
        r -= 0.12 * edge * (np.abs((P[:, 2] * 260) % 1 - 0.5) < 0.2)
        return out(r, np.ones(len(P)))
    for i in range(9):
        t = -0.095 + 0.19 * (i % 5) / 4 + rng.uniform(-0.008, 0.008)
        y = 0.03 if i >= 5 else -0.022
        lift = 0.098 + 0.014 * rng.random() - (0.012 if i >= 5 else 0.0)
        a = rng.uniform(-0.35, 0.35)
        ctr = c + ax * t + up * lift + Vector((0, y, 0))
        u = ax * math.cos(a) + Vector((0, 1, 0)) * math.sin(a)
        v2 = Vector((0, 1, 0)) * math.cos(a) - ax * math.sin(a)
        put = lambda v, ctr=ctr, u=u, v2=v2: ctr + u * v.x + v2 * v.y + up * v.z            # noqa: E731
        parts.append(boxes([(-0.037, 0.037, -0.017, 0.017, -0.012, 0.014)], bills, UPPER, 0.0, put))
        parts.append(boxes([(-0.007, 0.007, -0.0176, 0.0176, -0.0125, 0.0147)], trim(0.95, 0.01), UPPER, 0.0, put))
    on = body(["torso"])
    parts.append(ribbon([(-0.13, 0.17, 1.42), (-0.12, 0.05, 1.53), (-0.1, -0.06, 1.48), (-0.02, -0.13, 1.34), (0.08, -0.12, 1.2), (0.15, -0.05, 1.12), (0.16, 0.08, 1.1), (0.13, 0.17, 1.12)],
                        0.036, 0.055, band, on, 0.004, steps=2, weigh=UPPER)[0])
    return finish("money_bag", parts)


# id: (builder, skinned?)
ITEMS = {
    # football players
    "football_helmet": (build_football_helmet, False), "football_jersey": (build_football_jersey, True), "football_pants": (build_football_pants, True),
    "cleats": (build_cleats, True), "receiver_gloves": (build_receiver_gloves, True), "eye_black": (build_eye_black, True),
    "hand_warmer": (build_hand_warmer, True), "shoulder_pads": (build_shoulder_pads, True), "varsity_jacket": (build_varsity_jacket, True),
    "team_duffel": (build_team_duffel, False),
    # pirates
    "tricorn": (build_tricorn, False), "captain_hat": (build_captain_hat, False), "head_scarf": (build_head_scarf, True), "eyepatch": (build_eyepatch, True),
    "pirate_shirt": (build_pirate_shirt, True), "sailor_vest": (build_sailor_vest, True), "sea_coat": (build_sea_coat, True), "breeches": (build_breeches, True),
    "bucket_boots": (build_bucket_boots, True), "buckle_shoes": (build_buckle_shoes, True), "pirate_sash": (build_pirate_sash, True),
    "cutlass_baldric": (build_cutlass_baldric, True), "parrot": (build_parrot, False), "treasure_chest": (build_treasure_chest, False),
    "boarding_cuirass": (build_boarding_cuirass, True),
    # the cartel
    "skull_balaclava": (build_skull_balaclava, True), "aviators": (build_aviators, False), "silk_shirt": (build_silk_shirt, True), "gold_chain": (build_gold_chain, True),
    "comms_headset": (build_comms_headset, False), "assault_carrier": (build_assault_carrier, True), "concealed_vest": (build_concealed_vest, True), "thigh_rig": (build_thigh_rig, True),
    "trophy_belt": (build_trophy_belt, True), "ostrich_boots": (build_ostrich_boots, True), "money_bag": (build_money_bag, False),
}


if __name__ == "__main__":
    k.run(ITEMS, 100000)
