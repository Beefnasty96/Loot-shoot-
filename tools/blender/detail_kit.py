"""Shared shapes for the gun build scripts' detail pass: rounded-edge prisms in place of
slab-sided ones, and the small parts the plainest guns were missing (pins, screws, studs).

A gun's side outline comes from its photo and stays exactly as it was: round_prism() keeps
the outline as the widest section and only pulls the edges in toward the two flat sides,
so lengths, heights and sight lines don't move. Faces stay flat-shaded like the rest of
the guns: three facets round an edge, angular but not a box.

Units are mm like the build scripts (+Y the muzzle, +Z up, +X right).
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m1911_build import from_data  # noqa: E402


def inset_outline(pts, dists):
    """A closed (y, z) outline with edge i (pts[i] -> pts[i + 1]) moved inward by dists[i].
    Each corner goes to where its two moved edges meet (a mitre, cut short on sharp
    corners). Same number of points as it was given, either winding.

    Two things keep a traced outline (many short edges) from folding over itself:
    a corner next to an edge that stays put never slides more than part-way along it,
    and along a run of moved edges each corner's move is blended with its neighbours'
    within reach, so a notch tighter than the inset closes up instead of crossing."""
    n = len(pts)
    area = sum(pts[i][0] * pts[(i + 1) % n][1] - pts[(i + 1) % n][0] * pts[i][1] for i in range(n))
    sgn = 1.0 if area > 0 else -1.0
    normals, lengths = [], []
    for i in range(n):
        (y0, z0), (y1, z1) = pts[i], pts[(i + 1) % n]
        ln = math.hypot(y1 - y0, z1 - z0) or 1.0
        lengths.append(ln)
        normals.append((-(z1 - z0) / ln * sgn, (y1 - y0) / ln * sgn))
    move = []
    for i in range(n):
        na, nb = normals[i - 1], normals[i]
        da, db = dists[i - 1], dists[i]
        det = na[0] * nb[1] - na[1] * nb[0]
        if abs(det) < 0.08:                       # nearly straight on: move with both
            oy, oz = (na[0] * da + nb[0] * db) / 2.0, (na[1] * da + nb[1] * db) / 2.0
        else:
            oy = (da * nb[1] - db * na[1]) / det
            oz = (na[0] * db - nb[0] * da) / det
        reach = math.hypot(oy, oz)
        limit = 2.5 * max(da, db, 1e-6)
        if reach > limit:
            oy, oz = oy * limit / reach, oz * limit / reach
        if (da <= 0.0) != (db <= 0.0):
            # Beside an edge that stays put: slide at most part-way along it.
            k = i - 1 if da <= 0.0 else i
            other = pts[i - 1] if da <= 0.0 else pts[(i + 1) % n]
            ey, ez = other[0] - pts[i][0], other[1] - pts[i][1]
            along = (oy * ey + oz * ez) / (lengths[k] * lengths[k])
            if along > 0.45:
                oy, oz = oy * 0.45 / along, oz * 0.45 / along
        move.append((oy, oz))
    out = []
    for i in range(n):
        da, db = dists[i - 1], dists[i]
        oy, oz = move[i]
        if da > 0.0 and db > 0.0:
            # Blend with the moved corners within reach either way round.
            reach = 1.2 * max(da, db)
            wy, wz, wt = oy, oz, 1.0
            for step in (1, -1):
                gone, k = 0.0, i
                while True:
                    gone += lengths[k if step == 1 else k - 1]
                    k = (k + step) % n
                    if gone >= reach or k == i or dists[k - 1] <= 0.0 or dists[k] <= 0.0:
                        break
                    w = 1.0 - gone / reach
                    wy, wz, wt = wy + move[k][0] * w, wz + move[k][1] * w, wt + w
            oy, oz = wy / wt, wz / wt
        out.append((pts[i][0] + oy, pts[i][1] + oz))
    return out


def round_prism(name, pts, x0, x1, mat, rx, rz, seg=3, keep=None, hw=None):
    """A side outline (y, z) extruded across X from x0 to x1 with its long edges rounded:
    over the outer `rx` mm of each side the outline shrinks by up to `rz` mm, along a
    quarter ellipse in `seg` facets. keep(p, q) -> True leaves that edge of the outline
    square (a butt end under its plate, wood meeting steel). hw(y) -> half width makes
    it a tapered body about x = 0 instead (x0 and x1 are then ignored)."""
    n = len(pts)
    square = [bool(keep and keep(pts[i], pts[(i + 1) % n])) for i in range(n)]
    if hw is None:
        mid, half = (x0 + x1) / 2.0, (x1 - x0) / 2.0

        def hw(_y):
            return half
    else:
        mid = 0.0
    rx = min(rx, min(hw(y) for y, _z in pts))
    steps = []                                   # (side, how far in from that side, outline)
    for j in range(seg + 1):
        t = math.pi / 2.0 * j / seg
        d = rz * (1.0 - math.sin(t))
        steps.append((-1.0, rx * (1.0 - math.cos(t)), inset_outline(pts, [0.0 if s else d for s in square])))
    mirrored = [(1.0, back, ring) for _side, back, ring in reversed(steps)]
    if min(hw(y) for y, _z in pts) - rx < 1e-4:
        mirrored = mirrored[1:]                  # the two middle rings would be the same one
    steps += mirrored
    # The width follows the outline's own points, so a taper stays straight between them.
    vs = [(mid + side * (hw(pts[k][0]) - back), y, z) for side, back, ring in steps for k, (y, z) in enumerate(ring)]
    faces = [list(range(n)), [(len(steps) - 1) * n + i for i in range(n)]]
    for j in range(len(steps) - 1):
        a, b = j * n, (j + 1) * n
        faces += [[a + i, a + (i + 1) % n, b + (i + 1) % n, b + i] for i in range(n)]
    return from_data(name, vs, faces, mat)


def pin_x(name, y, z, r, x0, x1, mat, verts=10):
    """A pin, screw head or stud: a cylinder across X."""
    ring = [(y + r * math.cos(2 * math.pi * i / verts), z + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    vs = [(x0, a, b) for a, b in ring] + [(x1, a, b) for a, b in ring]
    faces = [list(range(verts)), list(range(verts, 2 * verts))]
    faces += [[i, (i + 1) % verts, verts + (i + 1) % verts, verts + i] for i in range(verts)]
    return from_data(name, vs, faces, mat)


def pin_z(name, x, y, r, z0, z1, mat, verts=10):
    """A stud or screw standing up: a cylinder along Z."""
    ring = [(x + r * math.cos(2 * math.pi * i / verts), y + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    vs = [(a, b, z0) for a, b in ring] + [(a, b, z1) for a, b in ring]
    faces = [list(range(verts)), list(range(verts, 2 * verts))]
    faces += [[i, (i + 1) % verts, verts + (i + 1) % verts, verts + i] for i in range(verts)]
    return from_data(name, vs, faces, mat)


def vertical(p, q):
    """keep= for round_prism: edges that run more up than along (ends, not top or bottom)."""
    return abs(q[1] - p[1]) > abs(q[0] - p[0])
