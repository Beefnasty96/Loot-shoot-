"""WWII gear: the Germans (field grey; plain uniforms, no insignia) and the US Army (olive drab).

Usage:  python3 ww2_gear_build.py <body.blend> <gear_dir> [id ...]

Same tools, texture channels and body space as faction_gear_build.py: R = shading, G = the
second colour (GearItem.accent), B = the trim (GearItem.trim). Body space: metres, +X the
wearer's left, -Y forward, Z up, T-pose.

Armour: the German breastplate is the Sappenpanzer kind (overlapping steel lames, painted
field grey, hung on leather straps); the American vest is the M12 kind (olive canvas with
steel plates sewn inside, quilted where they sit). Both take the game's 10 x 12 in plates.
"""
import math
import os
import sys

import bpy  # noqa: F401  (must come first)
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import faction_gear_build as k  # noqa: E402
from faction_gear_build import (  # noqa: E402
    TORSO, TOP, LEGS, OUTER, NECK_CUT, HEAD, CHEST, UPPER, HIPS, accent, body, boxes, cloth, collar, disc,
    finish, leather, near, out, prism, ribbon, ring, shade, sheet, shell, skirt, smoothstep, smoothstep_np, trim,
    tube, _object, _weigh, _plate, coat_paint)
from faction_gear_more import ball, wire  # noqa: E402

FOOT = lambda q: {("LeftFoot" if q.x > 0 else "RightFoot"): 1.0}           # noqa: E731


def _fan(last, centre, paint, weigh, up=True):
    """Close a ring with a fan to a centre point."""
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in last]
    c = bm.verts.new(Vector(centre))
    n = len(vs)
    for i in range(n):
        bm.faces.new([vs[i], vs[(i + 1) % n], c])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if (sum(f.normal.z for f in bm.faces) < 0) == up:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return _weigh(_object("fan", bm, paint), weigh)


def steel_paint(base=0.78, chips=0.0, seed=3):
    """Painted steel: a slight orange-peel and, if chips, bare spots."""
    def f(P, n):
        x, y, z = P.T
        r = shade(P, n, base, 0.015)
        if chips:
            rng = np.random.default_rng(seed)
            for _ in range(40):
                c = np.array([rng.uniform(-0.2, 0.2), rng.uniform(-0.2, 0.2), rng.uniform(1.0, 1.85)])
                d = np.sqrt((x - c[0]) ** 2 + (y - c[1]) ** 2 + (z - c[2]) ** 2)
                r -= chips * (d < rng.uniform(0.003, 0.008))
        return out(r)
    return f


# ================================================================= helmets

def _skirted_helmet(item, C, R, top, bottom, flare, step, paint, extra=(), n=32):
    """A steel pot: an ellipsoid dome above `top`, then a skirt down to bottom(angle) that
    flares out by flare(angle). step: a little ridge just above the edge (the M35's)."""
    RX, RY, RZ = R
    parts = [ball(C, RX, RY, RZ, paint, HEAD, rows=12, cols=n, keep=lambda f: f.z > top)]
    kk = math.sqrt(max(0.0, 1.0 - ((top - C.z) / RZ) ** 2))
    rx, ry = RX * kk, RY * kk

    def rng_at(fz, fr):
        pts = []
        for i in range(n):
            a = 2 * math.pi * i / n
            zb = bottom(a)
            z = top + (zb - top) * fz
            f = 1.0 + flare(a) * fr
            pts.append((math.sin(a) * rx * f, C.y - math.cos(a) * ry * f, z))
        return pts
    rows = [rng_at(0.0, 0.0), rng_at(0.5, 0.12)]
    if step:
        rows += [rng_at(0.86, 0.35), rng_at(0.9, 0.55)]
    rows += [rng_at(1.0, 1.0)]
    parts.append(tube(rows, paint, HEAD))
    # The rolled edge (and the inside you see from below): the last ring tucked back in.
    inside = [(p[0] * 0.97, C.y + (p[1] - C.y) * 0.97, p[2] + 0.006) for p in rows[-1]]
    parts.append(tube([rows[-1], inside], accent(0.25, 0.01), HEAD))
    parts += list(extra)
    return finish(item, parts, 256)


def build_stahlhelm():
    """The M35: a deep dome, a short visor over the brow, flared down over the ears and the
    back of the neck, a vent lug each side."""
    C = Vector((0.0, -0.032, 1.738))
    R = (0.13, 0.152, 0.132)

    def bottom(a):
        d = abs(math.degrees(math.atan2(math.sin(a), math.cos(a))))
        return 1.724 - 0.062 * smoothstep(28, 95, d) - 0.03 * smoothstep(110, 175, d)

    def flare(a):
        d = abs(math.degrees(math.atan2(math.sin(a), math.cos(a))))
        return 0.08 + 0.1 * smoothstep(40, 100, d) + 0.04 * smoothstep(120, 180, d) - 0.03 * (d < 25)
    paint = steel_paint(0.8, 0.12)
    lugs = []
    for s in (1, -1):
        lugs.append(disc((s * 0.139, -0.03, 1.758), (s, 0, 0), 0.008, 0.004, trim(0.6), HEAD, 8))
    return _skirted_helmet("stahlhelm", C, R, 1.752, bottom, flare, True, paint, lugs)


def build_m1_helmet():
    """The M1 pot: round, with a narrow brim all round, a steel rim, netting over it and
    the chin strap hanging loose at the sides."""
    C = Vector((0.0, -0.034, 1.733))
    R = (0.132, 0.152, 0.134)

    def bottom(a):
        d = abs(math.degrees(math.atan2(math.sin(a), math.cos(a))))
        return 1.712 - 0.012 * smoothstep(60, 100, d) + 0.004 * smoothstep(130, 180, d)

    def flare(a):
        return 0.11

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        a = np.arctan2(x, -(y + 0.034))
        u = a * 10.0 / math.pi
        v = (z - 1.7) * 55.0
        net = (np.abs(((u + v) % 1.0) - 0.5) < 0.07) | (np.abs(((u - v) % 1.0) - 0.5) < 0.07)
        return out(r - 0.06 * net, net & (z > 1.716))
    rim = []
    for i in range(40):
        a = 2 * math.pi * i / 40
        kk = math.sqrt(max(0.0, 1.0 - ((1.712 - C.z) / R[2]) ** 2))
        rim.append((math.sin(a) * R[0] * kk * 1.11, C.y - math.cos(a) * R[1] * kk * 1.11, bottom(a)))
    extra = [wire(rim, 0.0035, trim(0.75), HEAD, closed=True)]
    for s in (1, -1):
        extra.append(boxes([(s * 0.126 - 0.004, s * 0.126 + 0.004, -0.05, -0.03, 1.62, 1.705)], accent(0.6, 0.02), HEAD, 0.001))
        extra.append(boxes([(s * 0.127 - 0.006, s * 0.127 + 0.006, -0.046, -0.034, 1.625, 1.638)], trim(0.7), HEAD))
    return _skirted_helmet("m1_helmet", C, R, 1.726, bottom, flare, False, paint, extra)


# ================================================================= caps

def build_field_cap():
    """The M43 cap: a soft crown, flaps turned up all round (two buttons at the front) and a long peak."""
    n, cy = 18, -0.04

    def paint(P, n_):
        x, y, z = P.T
        r = shade(P, n_, 0.82, 0.02)
        r -= 0.14 * near(z, 1.79, 0.002)
        return out(r)
    flap = lambda a: (1.0, -0.012 * max(0.0, math.cos(a)) ** 2)        # noqa: E731  (dips at the front)
    rings = [ring(n, 0.1, 0.12, cy, 1.738), ring(n, 0.105, 0.125, cy, 1.758), ring(n, 0.108, 0.128, cy, 1.792, flap),
             ring(n, 0.104, 0.124, cy, 1.8), ring(n, 0.1, 0.12, cy, 1.85), ring(n, 0.094, 0.112, cy, 1.862)]
    parts = [tube(rings, paint, HEAD), _fan(rings[-1], (0, cy, 1.866), paint, HEAD)]
    rows = []
    for kk, (r, z) in enumerate(((0.12, 1.746), (0.165, 1.738), (0.19, 1.728))):
        row = []
        for i in range(7):
            a = math.radians(-58 + 58 / 3 * i)
            row.append((math.sin(a) * (0.1 + kk * 0.003), cy - math.cos(a) * r, z - 0.006 * abs(math.sin(a)) * kk))
        rows.append(row)
    parts.append(sheet(rows, cloth(0.7, 0.02), HEAD, 0.005, (0, 0, 1)))
    for x in (-0.012, 0.012):
        parts.append(disc((x, cy - 0.129, 1.772), (0, -1, 0), 0.0055, 0.003, trim(0.6), HEAD, 8))
    return finish("field_cap", parts)


def build_officer_cap():
    """A peaked cap: a dark band, a crown that rises to a high front, a black visor and a
    silver chin cord. No badges."""
    n, cy = 20, -0.04

    def saddle(a):
        return (1.0, 0.035 * max(0.0, math.cos(a)) ** 1.5 - 0.004 * max(0.0, -math.cos(a)))
    band = accent(0.8, 0.01)
    crown = lambda P, n_: out(shade(P, n_, 0.84, 0.015) - 0.12 * near(P[:, 2], 1.79, 0.002))     # noqa: E731
    parts = [tube([ring(n, 0.101, 0.121, cy, 1.738), ring(n, 0.103, 0.123, cy, 1.784)], band, HEAD)]
    rings = [ring(n, 0.103, 0.123, cy, 1.784), ring(n, 0.122, 0.144, cy - 0.004, 1.8, saddle), ring(n, 0.138, 0.162, cy - 0.008, 1.826, saddle),
             ring(n, 0.13, 0.152, cy - 0.008, 1.836, saddle)]
    parts.append(tube(rings, crown, HEAD))
    parts.append(_fan(rings[-1], (0, cy - 0.008, 1.84), crown, HEAD))
    rows = []
    for kk, (r, z) in enumerate(((0.122, 1.74), (0.16, 1.728), (0.178, 1.714))):
        row = []
        for i in range(7):
            a = math.radians(-62 + 62 / 3 * i)
            row.append((math.sin(a) * (0.1 + kk * 0.004), cy - math.cos(a) * r, z - 0.004 * abs(math.sin(a)) * kk))
        rows.append(row)
    parts.append(sheet(rows, lambda P, n_: out(shade(P, n_, 0.16, 0.01)), HEAD, 0.004, (0, 0, 1)))
    cord = []
    for i in range(9):
        a = math.radians(-60 + 15 * i)
        cord.append((math.sin(a) * 0.106, cy - math.cos(a) * 0.126, 1.75))
    parts.append(wire(cord, 0.0028, trim(0.95), HEAD))
    for s in (1, -1):
        parts.append(disc((s * 0.092, cy - 0.074, 1.75), (s * 0.7, -0.7, 0), 0.005, 0.003, trim(0.9), HEAD, 8))
    return finish("officer_cap", parts)


def build_garrison_cap():
    """The overseas cap: folded flat, worn on top of the head, a curtain round the sides."""
    n, cy = 24, -0.035

    def wedge(a):
        return (1.0, 0.0)

    def paint(P, n_):
        x, y, z = P.T
        r = shade(P, n_, 0.82, 0.02)
        r -= 0.16 * near(z, 1.79, 0.002)
        r -= 0.12 * (np.abs(x) < 0.003)
        return out(r)
    rings = [ring(n, 0.097, 0.124, cy, 1.765), ring(n, 0.098, 0.127, cy, 1.79), ring(n, 0.06, 0.13, cy, 1.825),
             ring(n, 0.012, 0.128, cy, 1.846)]
    parts = [tube(rings, paint, HEAD), _fan(rings[-1], (0, cy, 1.847), paint, HEAD)]
    return finish("garrison_cap", parts)


# ================================================================= coats and jackets

def build_field_tunic():
    """The M36 field blouse: buttoned down the front, four pleated pockets with scalloped
    flaps, a dark collar, shoulder straps, a skirt to the hip."""
    on = body(TORSO)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.018)
        front = y < -0.03
        r -= 0.2 * (front & (np.abs(x) < 0.003) & (z < 1.5))                             # the button edge
        for cx, z0, z1 in ((0.095, 1.24, 1.37), (0.13, 0.8, 0.95)):                      # pockets and their pleats
            box = front & (np.abs(np.abs(x) - cx) < 0.055) & (z > z0) & (z < z1)
            edge = box & ((np.abs(np.abs(np.abs(x) - cx) - 0.055) < 0.004) | (np.abs(z - z0) < 0.003))
            pleat = box & (np.abs(np.abs(x) - cx) < 0.003)
            r -= 0.16 * edge + 0.1 * pleat
        r -= 0.12 * near(np.abs(x), 0.2, 0.004) * (z > 1.3)
        r -= 0.12 * ((y > 0.05) & (np.abs(x) < 0.003))
        r -= 0.14 * near(np.abs(x), 0.632, 0.003)
        return out(r)
    parts = [shell(OUTER, lambda co, no: 0.019 + 0.006 * smoothstep(0.17, 0.25, abs(co.x)), paint,
                   cuts=[NECK_CUT, ((0, 0, 0.9), (0, 0, 1)), ((0.645, 0, 0), (1, 0, 0)), ((-0.645, 0, 0), (1, 0, 0))],
                   keep=lambda c: 0.9 < c.z < k.NECK_Z and abs(c.x) < 0.645)]
    parts += skirt(0.915, 0.78, 0.02, 0.02, paint, gaps=((0, 1.5),), n=24, rows=2, leg=0.5, top_bones=True)
    parts.append(collar(1.505, 0.098, 0.088, 0.048, accent(0.8, 0.012), gap=10.0, lean=0.03))
    # Buttons, pocket flaps (scalloped: the middle dips), shoulder straps.
    for z in (1.45, 1.35, 1.25, 1.15, 1.05, 0.95):
        p = on.front(0.0, z) if z > 0.97 else on.front(0.0, 0.98) + Vector((0, -0.012, z - 0.98))
        parts.append(disc(p + Vector((0, -0.022, 0)), (0, -1, 0), 0.0075, 0.004, trim(0.75), on.weights))
    for s in (1, -1):
        for cx, zt, off in ((0.095, 1.385, 0.021), (0.13, 0.955, 0.028)):
            row0 = [on.front(s * (cx + d), zt) + Vector((0, -off - 0.006, 0)) for d in (-0.058, 0.0, 0.058)]
            row1 = [row0[0] + Vector((0, -0.002, -0.032)), row0[1] + Vector((0, -0.002, -0.046)), row0[2] + Vector((0, -0.002, -0.032))]
            parts.append(sheet([row0, row1], paint, on.weights, 0.003))
            parts.append(disc(row1[1] + Vector((0, -0.004, 0.012)), (0, -1, 0), 0.006, 0.003, trim(0.75), on.weights))
        co, no = on.snap(Vector((s * 0.15, 0.0, 1.6)))
        top = co + no * 0.022
        parts.append(boxes([(top.x - s * 0.07 - 0.0001 if s > 0 else top.x, top.x if s > 0 else top.x - s * 0.07, top.y - 0.022, top.y + 0.022, top.z - 0.004, top.z + 0.004)],
                           accent(0.75, 0.01), on.weights, 0.002,
                           turn=lambda v, s=s, top=top: (v.x, v.y, v.z - 0.18 * abs(v.x - top.x))))
    return finish("field_tunic", parts, 512)


def build_greatcoat():
    """A double-breasted wool greatcoat to mid-calf: a big dark collar, two rows of six
    buttons, slash pockets with flaps, a half belt at the back."""
    on = body(TORSO)
    main = coat_paint(0.92, 0.21, 0.35, 1.04)
    parts = [shell(OUTER, lambda co, no: 0.03 + 0.01 * smoothstep(0.17, 0.25, abs(co.x)), main,
                   cuts=[NECK_CUT, ((0, 0, 0.955), (0, 0, 1)), ((0.65, 0, 0), (1, 0, 0)), ((-0.65, 0, 0), (1, 0, 0))],
                   keep=lambda c: 0.955 < c.z < k.NECK_Z and abs(c.x) < 0.65)]
    parts += skirt(0.97, 0.33, 0.03, 0.085, main, gaps=((10, 1.5), (180, 2.0)), n=26, rows=6, leg=0.62, top_bones=True)
    parts.append(collar(1.49, 0.112, 0.118, 0.085, accent(0.8, 0.012), gap=22.0, lean=0.05))
    for s in (1, -1):
        for z in (1.36, 1.27, 1.18, 1.09, 1.0):
            parts.append(disc(on.front(s * 0.062, z) + Vector((0, -0.031, 0)), (0, -1, 0), 0.0095, 0.005, trim(0.7), on.weights))
        # The half belt across the back.
    parts.append(boxes([(-0.11, 0.11, 0.0, 0.0, 1.02, 1.06)], main, CHEST, 0.004,
                       turn=lambda v: (v.x, on.out_radius(math.pi, 1.04, 0.0) + 0.034 + 0.008 * (v.y > 0), v.z)))
    for x in (-0.09, 0.09):
        parts.append(disc((x, on.out_radius(math.pi, 1.04, 0.0) + 0.046, 1.04), (0, 1, 0), 0.008, 0.004, trim(0.7), CHEST))
    return finish("greatcoat", parts, 512)


def build_m41_jacket():
    """The M41 field jacket: light olive poplin, a zip under a buttoned flap, slanted hand
    pockets, shoulder straps, tabs at the waist, a fold-down collar."""
    on = body(TORSO)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.84, 0.02)
        front = y < -0.03
        for s in (1, -1):
            slant = front & (np.abs((s * x - 0.12) - (z - 1.0) * 0.35) < 0.003) & (z > 0.95) & (z < 1.1)
            r -= 0.2 * slant
        r -= 0.12 * ((y > 0.04) & near(z, 1.4, 0.003))                                     # the back yoke
        r -= 0.12 * near(np.abs(x), 0.2, 0.004) * (z > 1.3)
        r -= 0.14 * near(np.abs(x), 0.632, 0.003)
        r -= 0.1 * near(z, 0.935, 0.006)                                                    # the waistband
        return out(r)
    parts = [shell(OUTER, lambda co, no: 0.022 + 0.008 * smoothstep(0.17, 0.25, abs(co.x)) + 0.006 * smoothstep(1.05, 0.95, co.z) * (abs(co.x) < 0.3), paint,
                   cuts=[NECK_CUT, ((0, 0, 0.91), (0, 0, 1)), ((0.645, 0, 0), (1, 0, 0)), ((-0.645, 0, 0), (1, 0, 0))],
                   keep=lambda c: 0.91 < c.z < k.NECK_Z and abs(c.x) < 0.645)]
    parts.append(collar(1.5, 0.104, 0.118, 0.055, cloth(0.86, 0.015), gap=26.0, lean=0.045))
    # The flap down the front, buttoned.
    flap = []
    for z in (0.915, 1.0, 1.1, 1.2, 1.3, 1.4, 1.48):
        flap.append([on.front(x, z) + Vector((0, -0.027, 0)) for x in (-0.006, 0.012, 0.03)])
    parts.append(sheet(flap, paint, on.weights, 0.003))
    for z in (1.43, 1.3, 1.17, 1.04):
        parts.append(disc(on.front(0.012, z) + Vector((0, -0.032, 0)), (0, -1, 0), 0.0065, 0.003, trim(0.4), on.weights))
    for s in (1, -1):
        co, no = on.snap(Vector((s * 0.15, 0.0, 1.6)))
        top = co + no * 0.025
        x0, x1 = sorted((top.x, top.x + s * 0.07))
        parts.append(boxes([(x0, x1, top.y - 0.02, top.y + 0.02, top.z - 0.004, top.z + 0.003)], paint, on.weights, 0.002,
                           turn=lambda v, top=top: (v.x, v.y, v.z - 0.18 * abs(v.x - top.x))))
        tab = on.front(s * 0.19, 0.94)
        parts.append(boxes([(tab.x - 0.02, tab.x + 0.02, tab.y - 0.034, tab.y - 0.028, 0.928, 0.95)], paint, on.weights, 0.002))
    return finish("m41_jacket", parts, 512)


# ================================================================= trousers and boots

def build_field_trousers():
    """Wool field trousers: roomy in the seat and thigh, narrowing to the ankle to go into
    boots or leggings. Slant pockets, a watch pocket, suspender buttons."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.016)
        r -= 0.18 * ((np.abs(x) < 0.004) & (z > 0.84) & (y < 0))                          # fly
        for s in (1, -1):
            r -= 0.18 * ((y < -0.02) & (np.abs(s * x - 0.15 - (z - 0.98) * 0.6) < 0.003) & (z > 0.86) & (z < 1.0))
        r -= 0.1 * ((y < -0.04) & near(np.abs(x), 0.115 + (0.9 - z) * 0.08, 0.003) & (z < 0.85) & (z > 0.4))      # crease
        r -= 0.12 * near(z, 1.005, 0.004)
        return out(r)

    def loose(co, no):
        z = co.z
        return 0.012 + 0.008 * smoothstep(0.98, 0.78, z) * smoothstep(0.42, 0.6, z) - 0.004 * smoothstep(0.4, 0.2, z)

    def blouse(co):
        # A little fullness at the thigh, gathered in below the knee.
        if 0.45 < co.z < 0.85:
            s = 1.0 if co.x > 0 else -1.0
            cx = s * 0.105
            kk = 1.0 + 0.05 * math.sin(math.pi * (co.z - 0.45) / 0.4)
            return (cx + (co.x - cx) * kk, co.y * kk, co.z)
        return co
    hem = [((0, 0, 0.09), (0, 0, 1)), ((0, 0, 1.03), (0, 0, 1))]
    parts = [shell(LEGS, loose, paint, cuts=hem, keep=lambda c: 0.09 < c.z < 1.03, shape=blouse)]
    on = body(["hips", "torso"])
    for s in (1, -1):
        for x in (0.07, 0.16):
            p = on.front(s * x, 1.015)
            parts.append(disc(p + Vector((0, -0.016, 0)), (0, -1, 0), 0.005, 0.003, trim(0.6), HIPS, 6))
    return finish("field_trousers", parts, 512)


def build_jackboots():
    """Marching boots: tall straight shafts to just under the knee, creased at the ankle,
    hobnailed soles."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.74, 0.03)
        r -= 0.16 * ((z > 0.13) & (z < 0.24) & (np.abs(np.sin(z * 120.0)) < 0.25))         # creases round the ankle
        r -= 0.3 * (z < 0.012)
        return out(r)

    def shape(co):
        z = -0.002 if co.z < 0.02 else co.z
        if co.z > 0.2:                                                                       # straight shafts
            s = 1.0 if co.x > 0 else -1.0
            c = Vector((s * 0.16, 0.012, co.z))
            d = Vector((co.x - c.x, co.y - c.y, 0))
            rr = max(d.length, 0.058 + 0.004 * (co.z - 0.2) / 0.22)
            if d.length > 1e-5:
                d = d.normalized() * rr
            return (c.x + d.x, c.y + d.y, z)
        return (co.x, co.y, z)
    parts = [shell(["feet", "shins"], lambda co, no: 0.013 + 0.01 * smoothstep(0.15, 0.4, co.z), paint, cuts=[((0, 0, 0.43), (0, 0, 1))],
                   keep=lambda c: c.z < 0.43, shape=shape)]
    parts.append(boxes([(s * 0.193 - 0.036, s * 0.193 + 0.036, 0.03, 0.092, -0.008, 0.02) for s in (1, -1)], cloth(0.3, 0.01), FOOT,
                       turn=lambda v: (v.x, v.y - (0.008 if v.z < 0 else 0.0), v.z)))
    return finish("jackboots", parts, 512)


def build_leggings():
    """Brown service shoes and canvas leggings laced up the outside to mid-calf."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.78, 0.025)
        canvas = z > 0.105
        r -= 0.12 * (canvas & (np.abs(((z * 160) % 1) - 0.5) < 0.12) & (np.abs(x) > 0.2))
        r -= 0.25 * near(z, 0.105, 0.004)
        r -= 0.3 * (z < 0.012)
        return out(r, canvas)

    def shape(co):
        z = -0.002 if co.z < 0.02 else co.z
        return (co.x, co.y, z)
    parts = [shell(["feet", "shins"], lambda co, no: 0.011 + 0.008 * smoothstep(0.1, 0.36, co.z), paint, cuts=[((0, 0, 0.37), (0, 0, 1))],
                   keep=lambda c: c.z < 0.37, shape=shape)]
    on = body(["shins"])
    for s in (1, -1):
        for z in (0.15, 0.2, 0.25, 0.3, 0.345):
            hit = on.bvh.ray_cast(Vector((s * 0.6, 0.0, z)), Vector((-s, 0, 0)))
            if hit[0]:
                p = hit[0] + Vector((s * 0.02, 0, 0))
                parts.append(disc(p, (s, 0, 0), 0.004, 0.003, trim(0.5), on.weights, 6))
    parts.append(boxes([(s * 0.193 - 0.034, s * 0.193 + 0.034, 0.03, 0.09, -0.006, 0.016) for s in (1, -1)], cloth(0.35, 0.01), FOOT,
                       turn=lambda v: (v.x, v.y - (0.008 if v.z < 0 else 0.0), v.z)))
    return finish("leggings", parts, 512)


# ================================================================= belts and kit

def _belt(z, off, paint, on):
    band, path = ribbon(k._belt_path(z, 0.0), 0.046, off, paint, on, 0.004, closed=True, steps=1, side=(0, 0, 1), weigh=HIPS)
    return band, path


def _at_angle(path, deg):
    """The belt path point nearest an angle round the body (0 = front, + = wearer's left)."""
    best = None
    for p, no in path:
        a = math.degrees(math.atan2(p.x, -p.y))
        d = abs((a - deg + 180) % 360 - 180)
        if best is None or d < best[0]:
            best = (d, p, no)
    return best[1], best[2]


def _pouch(at, no, w, h, d, paint, flap_paint, weigh, cells=1, drop=0.0):
    """A pouch on a belt at `at` facing `no`: cells side by side, each with a flap."""
    side = Vector((0, 0, 1)).cross(no).normalized()
    parts = []
    for c in range(cells):
        cx = (c - (cells - 1) / 2) * w
        ctr = at + side * cx + no * (d / 2 + 0.002) + Vector((0, 0, -drop))

        def turn(q, ctr=ctr):
            return ctr + side * q.x + no * q.y + Vector((0, 0, q.z))
        parts.append(boxes([(-w / 2 + 0.002, w / 2 - 0.002, -d / 2, d / 2, -h / 2, h / 2)], paint, weigh, 0.004, turn=lambda v, turn=turn: turn(Vector(v))))
        parts.append(boxes([(-w / 2 + 0.001, w / 2 - 0.001, -d / 2 - 0.002, d / 2 + 0.003, h / 2 - 0.028, h / 2 + 0.004)], flap_paint, weigh, 0.003,
                           turn=lambda v, turn=turn: turn(Vector(v))))
    return parts


def _y_straps(paint, on, front_x=0.09, off=0.03):
    parts = []
    for s in (1, -1):
        pts = [(s * front_x, -0.15, 1.02), (s * 0.1, -0.13, 1.2), (s * 0.11, -0.09, 1.42), (s * 0.11, 0.0, 1.535), (s * 0.08, 0.1, 1.45), (s * 0.03, 0.14, 1.25), (0.0, 0.15, 1.04)]
        parts.append(ribbon(pts, 0.026, off, paint, on, 0.004, steps=3)[0])
    return parts


def _canteen(at, no, body_paint, cup_paint, weigh, r=0.045, h=0.15):
    side = Vector((0, 0, 1)).cross(no).normalized()
    c = at + no * (r * 0.75 + 0.006) + Vector((0, 0, -h * 0.35))
    parts = [prism(c, (0, 0, 1), no, r, h, 10, body_paint, weigh, flat=0.55)]
    parts.append(prism(c + Vector((0, 0, h / 2 + 0.008)), (0, 0, 1), no, 0.012, 0.018, 6, cup_paint, weigh))
    return parts


def build_k98_belt():
    """A rifleman's kit: a belt with a plain steel buckle, two triple ammunition pouches,
    Y-straps, a bread bag and canteen behind the right hip, the gas-mask canister behind,
    and the spade and bayonet on the left."""
    on = body(["hips", "torso"])
    lea = leather(0.62)
    canvas = accent(0.8, 0.02)
    metal = trim(0.7)
    off = 0.034
    band, path = _belt(0.99, off, lea, on)
    parts = [band]
    b, nb = _at_angle(path, 0)
    parts.append(boxes([(-0.03, 0.03, 0, 0.006, -0.024, 0.024)], metal, HIPS, 0.003, turn=lambda v: (b.x + v.x, b.y - 0.006 - v.y, b.z + v.z)))
    for deg in (28, -28):
        p, no = _at_angle(path, deg)
        parts += _pouch(p, no, 0.04, 0.07, 0.03, lea, leather(0.55), HIPS, cells=3, drop=0.008)
    parts += _y_straps(lea, on, 0.1, 0.034)
    p, no = _at_angle(path, -125)
    parts.append(boxes([(-0.08, 0.08, 0, 0.05, -0.15, 0.0)], canvas, HIPS, 0.012,
                       turn=lambda v, p=p, no=no: p + Vector((0, 0, 0.0)) + Vector((0, 0, 1)).cross(no).normalized() * v[0] + no * (v[1] + 0.004) + Vector((0, 0, v[2] + 0.01))))
    p, no = _at_angle(path, -160)
    parts += _canteen(p + no * 0.05, no, accent(0.55, 0.03), metal, HIPS)
    # The gas-mask can: a fluted cylinder slung across the small of the back.
    p, no = _at_angle(path, 170)
    can = p + no * 0.065 + Vector((0, 0, -0.06))
    parts.append(prism(can, (0.94, 0, -0.34), no, 0.05, 0.26, 12, lambda P, n_: out(shade(P, n_, 0.8, 0.01) - 0.12 * (np.abs(np.sin(P[:, 0] * 160)) < 0.2), np.ones(len(P))), HIPS))
    parts.append(disc(can + Vector((0.94, 0, -0.34)) * 0.131, (0.94, 0, -0.34), 0.05, 0.008, metal, HIPS, 12))
    # The spade in its carrier and the bayonet on the left hip.
    p, no = _at_angle(path, 115)
    side = Vector((0, 0, 1)).cross(no).normalized()
    parts.append(boxes([(-0.055, 0.055, 0, 0.02, -0.2, -0.02)], lea, HIPS, 0.012,
                       turn=lambda v, p=p, no=no, side=side: p + side * v[0] + no * (v[1] + 0.006) + Vector((0, 0, v[2]))))
    parts.append(prism(p + no * 0.016 + Vector((0, 0, 0.06)), (0, 0, 1), no, 0.013, 0.16, 6, accent(0.6, 0.03), HIPS))
    p, no = _at_angle(path, 90)
    parts.append(boxes([(-0.012, 0.012, 0, 0.016, -0.3, 0.0)], lambda P, n_: out(shade(P, n_, 0.35, 0.01)), HIPS, 0.004,
                       turn=lambda v, p=p, no=no: p + Vector((0, 0, 1)).cross(no).normalized() * v[0] + no * (v[1] + 0.012) + Vector((0, 0, v[2] + 0.02))))
    return finish("k98_belt", parts, 512)


def build_mp40_belt():
    """A belt and Y-straps with the long canvas pouches for MP40 magazines, three to a side,
    angled in at the front, a canteen and a bread bag behind."""
    on = body(["hips", "torso"])
    canvas = cloth(0.82, 0.025)
    lea = accent(0.6, 0.02)
    off = 0.034
    band, path = _belt(0.99, off, lea, on)
    parts = [band]
    b, nb = _at_angle(path, 0)
    parts.append(boxes([(-0.03, 0.03, 0, 0.006, -0.024, 0.024)], trim(0.7), HIPS, 0.003, turn=lambda v: (b.x + v.x, b.y - 0.006 - v.y, b.z + v.z)))
    for s, deg in ((1, 35), (-1, -35)):
        p, no = _at_angle(path, deg)
        side = Vector((0, 0, 1)).cross(no).normalized()
        for c in range(3):
            cx = (c - 1) * 0.034
            ctr = p + side * cx + no * 0.018 + Vector((0, 0, -0.085))

            def turn(v, ctr=ctr, side=side, no=no, s=s):
                q = Vector(v)
                tilt = s * 0.25 * q.z
                return ctr + side * (q.x + tilt) + no * q.y + Vector((0, 0, q.z))
            parts.append(boxes([(-0.015, 0.015, -0.014, 0.014, -0.1, 0.1)], canvas, HIPS, 0.004, turn=turn))
            parts.append(boxes([(-0.016, 0.016, -0.016, 0.016, 0.07, 0.105)], lea, HIPS, 0.003, turn=turn))
    parts += _y_straps(lea, on, 0.11, 0.034)
    p, no = _at_angle(path, -150)
    parts += _canteen(p + no * 0.05, no, accent(0.45, 0.03), trim(0.7), HIPS)
    p, no = _at_angle(path, 160)
    parts.append(boxes([(-0.08, 0.08, 0, 0.05, -0.15, 0.0)], canvas, HIPS, 0.012,
                       turn=lambda v, p=p, no=no: p + Vector((0, 0, 1)).cross(no).normalized() * v[0] + no * (v[1] + 0.004) + Vector((0, 0, v[2] + 0.01))))
    return finish("mp40_belt", parts, 512)


def build_cartridge_belt():
    """The M1923 cartridge belt: ten pockets of Garand clips with lift-the-dot snaps,
    suspenders over the shoulders, a canteen on the right hip and a first aid pouch."""
    on = body(["hips", "torso"])
    web = cloth(0.82, 0.02)
    snap = trim(0.75)
    off = 0.032
    band, path = _belt(0.98, off, web, on)
    parts = [band]
    b, nb = _at_angle(path, 0)
    parts.append(boxes([(-0.026, 0.026, 0, 0.006, -0.022, 0.022)], snap, HIPS, 0.002, turn=lambda v: (b.x + v.x, b.y - 0.006 - v.y, b.z + v.z)))
    for deg in (24, 47, 70, 93, 116, -24, -47, -70, -93, -116):
        p, no = _at_angle(path, deg)
        parts += _pouch(p, no, 0.05, 0.06, 0.026, web, cloth(0.74, 0.02), HIPS)
        parts.append(disc(p + no * 0.032 + Vector((0, 0, 0.012)), no, 0.005, 0.003, snap, HIPS, 6))
    for s in (1, -1):
        pts = [(s * 0.1, -0.15, 1.0), (s * 0.1, -0.13, 1.2), (s * 0.11, -0.09, 1.42), (s * 0.11, 0.0, 1.535), (s * 0.1, 0.1, 1.45), (s * 0.1, 0.14, 1.25), (s * 0.1, 0.15, 1.02)]
        parts.append(ribbon(pts, 0.03, off, web, on, 0.004, steps=3)[0])
    p, no = _at_angle(path, -150)
    parts += _canteen(p + no * 0.05, no, accent(0.7, 0.03), snap, HIPS)
    p, no = _at_angle(path, 150)
    parts += _pouch(p + no * 0.004, no, 0.07, 0.07, 0.035, accent(0.75, 0.02), accent(0.68, 0.02), HIPS)
    return finish("cartridge_belt", parts, 512)


# ================================================================= packs

def build_tornister():
    """The M39 pack: a box with a cowhide flap, the mess tin strapped on, a rolled greatcoat
    in a horseshoe round the top, leather straps over the shoulders."""
    lea = leather(0.6)
    hide = lambda P, n_: out(shade(P, n_, 0.8, 0.06) - 0.18 * (np.sin(P[:, 0] * 40) * np.sin(P[:, 2] * 33) > 0.55), np.ones(len(P)))   # noqa: E731
    parts = [boxes([(-0.14, 0.14, 0.15, 0.25, 1.1, 1.36)], cloth(0.8, 0.02), UPPER, 0.016)]
    parts.append(boxes([(-0.142, 0.142, 0.246, 0.256, 1.14, 1.362)], hide, UPPER, 0.01))
    parts.append(boxes([(-0.05, 0.05, 0.254, 0.29, 1.17, 1.3)], trim(0.7), UPPER, 0.018))                 # the mess tin
    for x in (-0.1, 0.1):
        parts.append(boxes([(x - 0.012, x + 0.012, 0.255, 0.262, 1.1, 1.33)], lea, UPPER))
    roll = []
    for i in range(13):
        a = math.radians(-100 + 200 * i / 12)
        roll.append((math.sin(a) * 0.17, 0.2, 1.36 + math.cos(a) * 0.09 - 0.05))
    parts.append(wire(roll, 0.035, cloth(0.66, 0.03), UPPER, sides=8))
    on = body(["torso"])
    for s in (1, -1):
        st = [(s * 0.1, 0.16, 1.36), (s * 0.105, 0.09, 1.5), (s * 0.105, 0.0, 1.54), (s * 0.1, -0.07, 1.48), (s * 0.105, -0.12, 1.36), (s * 0.13, -0.08, 1.15), (s * 0.13, 0.1, 1.12)]
        parts.append(ribbon(st, 0.026, 0.036, lea, on, 0.004, steps=2, weigh=UPPER)[0])
    return finish("tornister", parts)


def build_musette_bag():
    """The M1936 musette bag high on the back, an entrenching tool strapped under it."""
    web = cloth(0.82, 0.02)
    parts = [boxes([(-0.13, 0.13, 0.15, 0.24, 1.18, 1.44)], web, UPPER, 0.02)]
    parts.append(boxes([(-0.132, 0.132, 0.236, 0.248, 1.26, 1.445)], cloth(0.74, 0.02), UPPER, 0.012))
    for x in (-0.07, 0.07):
        parts.append(boxes([(x - 0.012, x + 0.012, 0.246, 0.252, 1.2, 1.32)], accent(0.7, 0.02), UPPER))
        parts.append(boxes([(x - 0.015, x + 0.015, 0.248, 0.256, 1.21, 1.23)], trim(0.7), UPPER))
    # The e-tool: a covered blade and the handle below.
    parts.append(boxes([(-0.075, 0.075, 0.16, 0.2, 1.0, 1.17)], accent(0.65, 0.02), UPPER, 0.014))
    parts.append(prism((0, 0.18, 0.93), (0, 0, 1), (0, 1, 0), 0.016, 0.14, 6, lambda P, n_: out(shade(P, n_, 0.6, 0.03)), UPPER))
    on = body(["torso"])
    for s in (1, -1):
        st = [(s * 0.1, 0.16, 1.42), (s * 0.105, 0.09, 1.5), (s * 0.105, 0.0, 1.54), (s * 0.1, -0.07, 1.48), (s * 0.105, -0.12, 1.36), (s * 0.13, -0.08, 1.15), (s * 0.13, 0.1, 1.15)]
        parts.append(ribbon(st, 0.03, 0.04, web, on, 0.004, steps=2, weigh=UPPER)[0])
    return finish("musette_bag", parts)


# ================================================================= armour

def build_sappenpanzer():
    """Steel lames hung on leather straps: a breastplate with shoulder hooks and three
    overlapping plates below it, painted field grey; a single plate on the back."""
    on = body(["torso"])
    paint = steel_paint(0.78, 0.15, 11)
    parts = []
    xs = [-0.175, -0.13, -0.065, 0.0, 0.065, 0.13, 0.175]
    # The top plate, then the lames, each a little behind the one above's lower edge.
    grid, ob = _plate(on, -1, xs, [1.31, 1.37, 1.43, 1.49], 0.075, 0.115, 0.05, paint, 0.01)
    parts.append(ob)
    for i, (z0, z1) in enumerate(((1.215, 1.325), (1.12, 1.23), (1.03, 1.135))):
        g, ob = _plate(on, -1, [x * (1.0 - 0.04 * i) for x in xs], [z0, (z0 + z1) / 2, z1], 0.07 - 0.008 * i, 0.112 - 0.004 * i, 0.0, paint, 0.01)
        parts.append(ob)
        for x in (xs[0] * (1.0 - 0.04 * i) + 0.012, xs[-1] * (1.0 - 0.04 * i) - 0.012):
            parts.append(disc(Vector((x, g[1][0].y - 0.006, (z0 + z1) / 2)), (0, -1, 0), 0.0055, 0.004, trim(0.8), CHEST, 6))
    # Shoulder hooks over the top plate.
    for s in (1, -1):
        parts.append(boxes([(s * 0.11 - 0.014, s * 0.11 + 0.014, -0.17, -0.12, 1.47, 1.5)], paint, CHEST, 0.004))
    # The back plate.
    _g, ob = _plate(on, 1, [-0.15, -0.1, -0.05, 0.0, 0.05, 0.1, 0.15], [1.12, 1.22, 1.32, 1.42], 0.06, 0.125, 0.03, paint, 0.01)
    parts.append(ob)
    lea = accent(0.7, 0.03)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.11, -0.15, 1.48), (s * 0.11, -0.06, 1.535), (s * 0.11, 0.04, 1.55), (s * 0.1, 0.16, 1.43)], 0.032, 0.0, lea, on, 0.005, snap=False, steps=2, side=(1, 0, 0), weigh=UPPER)[0])
        for z in (1.17, 1.28):
            parts.append(ribbon([(s * 0.16, -0.13, z), (s * 0.19, -0.05, z), (s * 0.19, 0.05, z), (s * 0.15, 0.15, z)], 0.026, 0.0, lea, on, 0.005, snap=False, steps=2, side=(0, 0, 1), weigh=CHEST)[0])
            parts.append(boxes([(s * 0.19 - 0.004, s * 0.19 + 0.004, -0.02, 0.012, z - 0.016, z + 0.016)], trim(0.8), CHEST))
    return finish("sappenpanzer", parts, 512)


def build_flak_vest():
    """The M12 kind: olive canvas over overlapping steel plates (quilted where they sit), a
    bound edge, shoulder straps, a red quick-release tab and buckled sides."""
    on = body(["torso"])

    def canvas(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.02)
        quilt = (np.abs(((x + 0.2) / 0.075) % 1 - 0.5) > 0.45) | (np.abs(((z - 1.0) / 0.085) % 1 - 0.5) > 0.45)
        r -= 0.13 * quilt
        tab = (y < 0) & (np.abs(x - 0.09) < 0.012) & (z > 1.36) & (z < 1.44)
        return out(r, tab)
    parts = []
    for s, zt in ((-1, 1.48), (1, 1.47)):
        def at(x, z, s=s):
            hit = on.bvh.ray_cast(Vector((x, s * 1.0, z)), Vector((0, -s, 0)))
            yy = max(0.105, hit[0].y * s) if hit[0] else 0.12
            return Vector((x, s * (yy + 0.034), z))
        zs = [1.0, 1.1, 1.2, 1.3, 1.4, zt]
        xs = [-0.19, -0.12, -0.06, 0.0, 0.06, 0.12, 0.19]
        grid = []
        for i, z in enumerate(zs):
            row = []
            for x in xs:
                xx = x * (0.7 if i == len(zs) - 1 else 1.0)
                zz = z - (0.06 if (i == len(zs) - 1 and abs(x) < 0.07 and s < 0) else 0.0)
                row.append(at(xx, zz))
            grid.append(row)
        parts.append(sheet(grid, canvas, CHEST, 0.022, (0, s, 0)))
    web = accent(0.7, 0.02) if False else cloth(0.7, 0.02)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.1, -0.15, 1.45), (s * 0.105, -0.05, 1.52), (s * 0.11, 0.04, 1.54), (s * 0.1, 0.15, 1.45)], 0.05, 0.03, web, on, 0.008, steps=2)[0])
        for z in (1.08, 1.22):
            strap, path = ribbon([(s * 0.13, -0.12, z), (s * 0.18, 0.0, z), (s * 0.13, 0.12, z)], 0.03, 0.036, web, on, 0.004, steps=3, side=(0, 0, 1))
            parts.append(strap)
            p = path[len(path) // 2][0]
            parts.append(boxes([(p.x + s * 0.004 - 0.004, p.x + s * 0.004 + 0.004, p.y - 0.016, p.y + 0.016, z - 0.017, z + 0.017)], trim(0.7), CHEST))
    return finish("flak_vest", parts, 512)


# ================================================================= shared

def build_binoculars():
    """Field glasses on a neck strap, hanging on the chest."""
    on = body(["torso"])
    front = on.front(0.0, 1.27)
    y = front.y - 0.115
    parts = []
    for s in (1, -1):
        c = Vector((s * 0.034, y, 1.27))
        parts.append(prism(c, (0, 0, 1), (0, -1, 0), 0.024, 0.1, 10, lambda P, n_: out(shade(P, n_, 0.5, 0.02)), UPPER))
        parts.append(prism(c + Vector((0, 0, -0.06)), (0, 0, 1), (0, -1, 0), 0.027, 0.024, 10, lambda P, n_: out(shade(P, n_, 0.42, 0.02)), UPPER))
        parts.append(disc(c + Vector((0, 0, -0.073)), (0, 0, -1), 0.023, 0.002, trim(0.9), UPPER, 10))
        parts.append(prism(c + Vector((0, 0, 0.058)), (0, 0, 1), (0, -1, 0), 0.014, 0.018, 8, accent(0.3, 0.01), UPPER))
    parts.append(boxes([(-0.012, 0.012, y - 0.012, y + 0.012, 1.28, 1.32)], lambda P, n_: out(shade(P, n_, 0.45, 0.02)), UPPER, 0.003))
    strap = [(0.05, y + 0.005, 1.31), (0.08, y + 0.04, 1.42), (0.085, -0.06, 1.52), (0.07, 0.03, 1.56), (0.0, 0.07, 1.565),
             (-0.07, 0.03, 1.56), (-0.085, -0.06, 1.52), (-0.08, y + 0.04, 1.42), (-0.05, y + 0.005, 1.31)]
    parts.append(wire(strap, 0.004, accent(0.5, 0.02), UPPER))
    return finish("binoculars", parts)


ITEMS = {
    "stahlhelm": (build_stahlhelm, False),
    "field_cap": (build_field_cap, False),
    "officer_cap": (build_officer_cap, False),
    "field_tunic": (build_field_tunic, True),
    "greatcoat": (build_greatcoat, True),
    "field_trousers": (build_field_trousers, True),
    "jackboots": (build_jackboots, True),
    "k98_belt": (build_k98_belt, True),
    "mp40_belt": (build_mp40_belt, True),
    "tornister": (build_tornister, False),
    "sappenpanzer": (build_sappenpanzer, True),
    "m1_helmet": (build_m1_helmet, False),
    "garrison_cap": (build_garrison_cap, False),
    "m41_jacket": (build_m41_jacket, True),
    "leggings": (build_leggings, True),
    "cartridge_belt": (build_cartridge_belt, True),
    "musette_bag": (build_musette_bag, False),
    "flak_vest": (build_flak_vest, True),
    "binoculars": (build_binoculars, False),
}

if __name__ == "__main__":
    k.run(ITEMS, 7000)
