"""Builds the factions' clothing and gear (gangsters, cowboys, ninjas) to fit the base body.
(Football players, pirates and the cartel: faction_gear_more.py, on the tools in here.)

Usage:  python3 faction_gear_build.py <body.blend> <gear_dir> [id ...]
Writes <gear_dir>/<id>/<id>.glb and <id>_detail.png, like gear_build.py (whose export and
weight conventions it shares). What's different here:

- Clothes are cut along planes (bisect), so hems, cuffs and lapels come out as clean
  straight edges instead of following the body's faces.
- An item is made of PARTS, each painted by its own function, so a buckle or a cartridge
  is a crisp piece of geometry in its own colour.
- The detail texture's three channels: R = shading and seams, G = second colour (accent),
  B = trim (GearItem.trim: brass, steel, pearl...). gear_build.py's older items keep B = R,
  and have no trim colour, so the shader ignores it there.
- Coats have real skirts (weighted between the hips and the thighs, so they swing with the
  legs), and straps are ribbons laid over the body's surface.

Body space: metres, +X the wearer's left, -Y forward, Z up, arms out (T-pose).
"""
import math
import os
import sys

import bpy  # must come first
import bmesh
import numpy as np
from mathutils import Vector
from mathutils.bvhtree import BVHTree
from mathutils.kdtree import KDTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_build as bb  # noqa: E402
import gear_build as gb  # noqa: E402  (export, bake_rest, smart_uv, select_only)

BODY = os.path.abspath(sys.argv[1])
OUT = os.path.abspath(sys.argv[2])

TORSO = ["torso", "hips"]
TOP = ["torso", "upper_arms", "forearms", "hips"]
LEGS = ["hips", "thighs", "shins", "torso"]
OUTER = TOP + ["neck"]          # jackets: up over the tops of the shoulders to NECK_Z
NECK_Z = 1.532
NECK_CUT = ((0, 0, NECK_Z), (0, 0, 1), lambda c: abs(c.x) < 0.15 and c.z > 1.45)

_seed = [100]
_painters = []          # one per material slot of the item being built


# ================================================================= painting

def noise(n, s=0.02):
    _seed[0] += 1
    return np.random.default_rng(_seed[0]).normal(0, s, n)


def shade(P, n, base=0.8, s=0.02):
    return base + 0.13 * (n[2] * 0.5 + 0.5) + noise(len(P), s)


def out(r, g=None, b=None):
    z = np.zeros(len(r), np.float32)
    return np.stack([np.clip(r, 0, 1), z if g is None else np.asarray(g, np.float32), z if b is None else np.asarray(b, np.float32)], 1)


def near(v, at, w):
    return np.abs(v - at) < w


def cloth(base=0.8, s=0.02):
    return lambda P, n: out(shade(P, n, base, s))


def accent(base=0.85, s=0.02):
    return lambda P, n: out(shade(P, n, base, s), np.ones(len(P)))


def trim(base=0.85, s=0.02):
    return lambda P, n: out(shade(P, n, base, s), None, np.ones(len(P)))


def leather(base=0.78):
    return lambda P, n: out(shade(P, n, base, 0.035))


def write_detail(ob, item_id, size):
    """Every triangle painted by its material's painter (rest-pose position, face normal)."""
    me = ob.data
    me.calc_loop_triangles()
    uvl = me.uv_layers.active.data
    img = np.zeros((size, size, 3), np.float32)
    cover = np.zeros((size, size), bool)
    for tri in me.loop_triangles:
        paint = _painters[tri.material_index]
        uv = np.array([[uvl[l].uv[0] * size, (1 - uvl[l].uv[1]) * size] for l in tri.loops])
        ps = np.array([tuple(me.vertices[i].co) for i in tri.vertices])
        x0, y0 = np.maximum(np.floor(uv.min(0)).astype(int) - 1, 0)
        x1, y1 = np.minimum(np.ceil(uv.max(0)).astype(int) + 1, size - 1)
        if x1 < x0 or y1 < y0:
            continue
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1) + 0.5, np.arange(y0, y1 + 1) + 0.5)
        px = np.stack([gx.ravel(), gy.ravel()], 1)
        a, b, c = uv
        v0, v1 = b - a, c - a
        den = v0[0] * v1[1] - v1[0] * v0[1]
        if abs(den) < 1e-9:
            continue
        d = px - a
        l1 = (d[:, 0] * v1[1] - v1[0] * d[:, 1]) / den
        l2 = (v0[0] * d[:, 1] - d[:, 0] * v0[1]) / den
        l0 = 1 - l1 - l2
        ok = (l0 >= -0.02) & (l1 >= -0.02) & (l2 >= -0.02)
        if not ok.any():
            continue
        P = l0[ok, None] * ps[0] + l1[ok, None] * ps[1] + l2[ok, None] * ps[2]
        ix, iy = (px[ok, 0] - 0.5).astype(int), (px[ok, 1] - 0.5).astype(int)
        img[iy, ix] = paint(P, np.array(tuple(tri.normal)))
        cover[iy, ix] = True
    for _ in range(4):          # bleed the edges outward so mipmaps don't show seams
        acc, cnt = np.zeros_like(img), np.zeros((size, size), np.float32)
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            sc = np.roll(np.roll(cover, dy, 0), dx, 1)
            acc += np.roll(np.roll(img, dy, 0), dx, 1) * sc[..., None]
            cnt += sc
        fill = ~cover & (cnt > 0)
        img[fill] = acc[fill] / cnt[fill, None]
        cover |= fill
    rgba = np.ones((size, size, 4), np.float32)
    rgba[..., :3] = img
    folder = os.path.join(OUT, item_id)
    os.makedirs(folder, exist_ok=True)
    bb.save_rgba(rgba, os.path.join(folder, f"{item_id}_detail.png"))


def slot_for(paint):
    """The material slot that paints with this function."""
    if paint not in _painters:
        _painters.append(paint)
    return _painters.index(paint)


# ================================================================= the body to dress

class Body:
    """The body's surface: nearest points, and bone weights to borrow."""

    def __init__(self, regions):
        self.verts, faces = [], []
        self.w = []
        for r in regions:
            o = bpy.data.objects[f"Body_{r}"]
            base = len(self.verts)
            names = {g.index: g.name for g in o.vertex_groups}
            for v in o.data.vertices:
                self.verts.append(o.matrix_world @ v.co)
                self.w.append({names[g.group]: g.weight for g in v.groups if g.weight > 0.01})
            faces += [[base + i for i in p.vertices] for p in o.data.polygons]
        self.bvh = BVHTree.FromPolygons(self.verts, faces)
        self.kd = KDTree(len(self.verts))
        for i, v in enumerate(self.verts):
            self.kd.insert(v, i)
        self.kd.balance()

    def weights(self, p, k=4):
        acc = {}
        tot = 0.0
        for _co, i, d in self.kd.find_n(p, k):
            f = 1.0 / (d + 0.01) ** 2
            tot += f
            for b, w in self.w[i].items():
                acc[b] = acc.get(b, 0.0) + w * f
        return {b: w / tot for b, w in acc.items()}

    def snap(self, p):
        co, no, _i, _d = self.bvh.find_nearest(p)
        return co, no

    def front(self, x, z):
        """The front of the body at (x, z)."""
        hit = self.bvh.ray_cast(Vector((x, -1.0, z)), Vector((0, 1, 0)))
        return hit[0] if hit[0] else self.snap(Vector((x, -0.1, z)))[0]

    def out_radius(self, a, z, cy):
        """How far the outline reaches from (0, cy) at height z in direction a (0 = front)."""
        d = Vector((math.sin(a), -math.cos(a), 0.0))
        hit = self.bvh.ray_cast(Vector((0, cy, z)) + d * 0.6, -d)
        return (Vector((hit[0].x, hit[0].y - cy, 0)).dot(d)) if hit[0] else 0.14


_bodies = {}


def body(regions):
    key = tuple(regions)
    if key not in _bodies:
        _bodies[key] = Body(regions)
    return _bodies[key]


# ================================================================= making parts

def _object(name, bm, paint, smooth=False):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    s = slot_for(paint)
    ob["slot"] = s
    for p in me.polygons:
        p.use_smooth = smooth
    return ob


def _weigh(ob, fn):
    """fn(position) -> {bone: weight}"""
    for v in ob.data.vertices:
        ws = fn(v.co)
        tot = sum(ws.values()) or 1.0
        for b, w in ws.items():
            g = ob.vertex_groups.get(b) or ob.vertex_groups.new(name=b)
            g.add([v.index], w / tot, "REPLACE")
    return ob


def shell(regions, inflate, paint, cuts=(), keep=None, shape=None):
    """The body's own surface, cut by planes and pushed out. cuts: (point, normal[, only(face centre)])
    planes the mesh is split along first; keep(centre): which faces stay; inflate: metres,
    or a function of (position, normal); shape(co): moves a vertex afterwards."""
    parts = []
    for r in regions:
        src = bpy.data.objects[f"Body_{r}"]
        dup = src.copy()
        dup.data = src.data.copy()
        bpy.context.scene.collection.objects.link(dup)
        parts.append(dup)
    gb.select_only(*parts)
    if len(parts) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    for cut in cuts:
        at, no = Vector(cut[0]), Vector(cut[1])
        only = cut[2] if len(cut) > 2 else None
        fs = [f for f in bm.faces if only is None or only(f.calc_center_median())]
        geom = list({e for f in fs for e in f.edges}) + list({v for f in fs for v in f.verts}) + fs
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-5, plane_co=at, plane_no=no)
    if keep:
        bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    bm.normal_update()
    bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
    moves = [(v, v.normal * (inflate(v.co, v.normal) if callable(inflate) else inflate)) for v in bm.verts]
    for v, d in moves:
        v.co += d
    if shape:
        for v in bm.verts:
            v.co = Vector(shape(v.co))
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob["slot"] = slot_for(paint)
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def tube(rings, paint, weigh, closed=True, caps=False):
    """Faces between rings of points (each ring the same length)."""
    bm = bmesh.new()
    vs = [[bm.verts.new(Vector(p)) for p in r] for r in rings]
    n = len(rings[0])
    for a, b in zip(vs, vs[1:]):
        for i in range(n if closed else n - 1):
            j = (i + 1) % n
            bm.faces.new([a[i], a[j], b[j], b[i]])
    if caps:
        bm.faces.new(vs[0][::-1])
        bm.faces.new(vs[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return _weigh(_object("tube", bm, paint), weigh)


def boxes(specs, paint, weigh, bevel=0.0, turn=None):
    """Boxes (x0, x1, y0, y1, z0, z1); turn(co): moves the corners afterwards."""
    bm = bmesh.new()
    for x0, x1, y0, y1, z0, z1 in specs:
        r = bmesh.ops.create_cube(bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
        if bevel:
            bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v in vs for v in e.verts)], offset=bevel, segments=1, affect="EDGES")
    if turn:
        for v in bm.verts:
            v.co = Vector(turn(v.co))
    return _weigh(_object("boxes", bm, paint), weigh)


def prism(at, axis, up, r, depth, sides, paint, weigh, taper=1.0, flat=1.0, back=True):
    """A little cylinder centred at `at` along `axis` (cartridges, buttons, rivets).
    back=False: no face on the far end, for one that sits on something."""
    bm = bmesh.new()
    a = Vector(axis).normalized()
    s = a.cross(Vector(up)).normalized()
    u = s.cross(a).normalized()
    ends = []
    for k, rr in ((-0.5, r), (0.5, r * taper)):
        ends.append([bm.verts.new(Vector(at) + a * (depth * k) + s * (math.cos(2 * math.pi * i / sides) * rr) + u * (math.sin(2 * math.pi * i / sides) * rr * flat)) for i in range(sides)])
    for i in range(sides):
        j = (i + 1) % sides
        bm.faces.new([ends[0][i], ends[0][j], ends[1][j], ends[1][i]])
    bm.faces.new(ends[1])
    if back:
        bm.faces.new(ends[0][::-1])
    bm.normal_update()
    if bm.faces[:] and bmesh_out(bm, Vector(at)) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return _weigh(_object("prism", bm, paint), weigh)


def bmesh_out(bm, centre):
    """Above 0 if the faces look away from the centre, on the whole."""
    return sum(f.normal.dot(f.calc_center_median() - centre) for f in bm.faces)


def disc(at, normal, r, thick, paint, weigh, sides=6):
    n = Vector(normal).normalized()
    up = Vector((0, 0, 1)) if abs(n.z) < 0.9 else Vector((0, 1, 0))
    return prism(Vector(at) + n * thick / 2, n, up, r, thick, sides, paint, weigh, 0.85, back=False)


def sheet(grid, paint, weigh, thick=0.0, toward=(0, -1, 0)):
    """A grid of points [row][col] as a sheet; thick: given a back and edges as well."""
    bm = bmesh.new()
    t = Vector(toward).normalized() * -thick
    front = [[bm.verts.new(Vector(p)) for p in row] for row in grid]
    rows, cols = len(grid), len(grid[0])
    for i in range(rows - 1):
        for j in range(cols - 1):
            bm.faces.new([front[i][j], front[i][j + 1], front[i + 1][j + 1], front[i + 1][j]])
    if thick:
        edge = [(0, j) for j in range(cols)] + [(i, cols - 1) for i in range(1, rows)] + [(rows - 1, j) for j in range(cols - 2, -1, -1)] + [(i, 0) for i in range(rows - 2, 0, -1)]
        rim = [bm.verts.new(front[i][j].co + t) for i, j in edge]
        for k in range(len(edge)):
            m = (k + 1) % len(edge)
            a, b = front[edge[k][0]][edge[k][1]], front[edge[m][0]][edge[m][1]]
            bm.faces.new([a, rim[k], rim[m], b])
    bm.normal_update()
    # Make sure the sheet itself faces `toward`.
    f0 = bm.faces[:] and next(iter(bm.faces))
    if f0 and f0.normal.dot(Vector(toward)) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    return _weigh(_object("sheet", bm, paint), weigh)


def ribbon(pts, width, off, paint, on, thick=0.004, closed=False, snap=True, steps=3, side=None, weigh=None):
    """A strap: a band `width` wide laid along the points, `off` outside the body `on`.
    side: which way the strap's width runs (default: square to its path on the surface)."""
    pts = [Vector(p) for p in pts]
    path = []
    n = len(pts)
    for i in range(n if closed else n - 1):
        a, b = pts[i], pts[(i + 1) % n]
        for k in range(steps):
            path.append(a.lerp(b, k / steps))
    if not closed:
        path.append(pts[-1])
    surf = []
    for p in path:
        if snap:
            co, no = on.snap(p)
            # blend the face's own normal with "away from the spine": low-poly normals jump
            away = Vector((p.x, p.y - 0.01, 0.0))
            no = (no * 0.6 + (away.normalized() if away.length > 0.02 else no) * 0.4 * (1.0 - min(1.0, abs(no.z)))).normalized()
            surf.append((co, no))
        else:
            away = Vector((p.x, p.y - 0.01, 0.0))
            surf.append((p, away.normalized() if away.length > 1e-4 else Vector((0, -1, 0))))
    m = len(surf)
    bm = bmesh.new()
    rings = []
    for i, (co, no) in enumerate(surf):
        prv = surf[(i - 1) % m][0] if (closed or i > 0) else co
        nxt = surf[(i + 1) % m][0] if (closed or i < m - 1) else co
        t = (nxt - prv).normalized()
        s = Vector(side).normalized() if side else no.cross(t).normalized()
        w = width(i / max(1, m - 1)) if callable(width) else width
        o = off(co) if callable(off) else off
        base = co + no * o
        rings.append([bm.verts.new(base + s * (w / 2) - no * 0.002), bm.verts.new(base + s * (w / 2) + no * thick),
                      bm.verts.new(base - s * (w / 2) + no * thick), bm.verts.new(base - s * (w / 2) - no * 0.002)])
    for i in range(m if closed else m - 1):
        a, b = rings[i], rings[(i + 1) % m]
        for k in range(3):
            bm.faces.new([a[k], a[k + 1], b[k + 1], b[k]])
    if not closed:
        bm.faces.new(rings[0])
        bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    ob = _object("ribbon", bm, paint)
    _weigh(ob, weigh or on.weights)
    ob["path"] = 1
    return ob, [(co + no * (off(co) if callable(off) else off), no) for co, no in surf]


def smoothstep(a, b, x):
    t = max(0.0, min(1.0, (x - a) / (b - a)))
    return t * t * (3 - 2 * t)


def skirt(z0, z1, pad, flare, paint, gaps=(), n=20, rows=4, leg=0.6, hem=None, cy=0.0, top_bones=None, side=0.0):
    """A coat's skirt: from the waist z0 down to z1. gaps: (angle deg, half width deg) left
    open (0 = front, 180 = back). Swings with the thighs (leg = how much, at the hem)."""
    on = body(["torso", "hips", "thighs"])
    # The widest the body gets below the waist, all round, smoothed.
    rad = []
    for i in range(72):
        a = 2 * math.pi * i / 72
        rad.append(max(on.out_radius(a, z, cy) for z in (z0, 0.98, 0.94, 0.9, 0.87)))
    rad = [sum(rad[(i + k) % 72] for k in range(-3, 4)) / 7 for i in range(72)]

    def radius(a):
        f = (a / (2 * math.pi) * 72) % 72
        i = int(f)
        return rad[i] * (1 - (f - i)) + rad[(i + 1) % 72] * (f - i)

    def top_radius(a):
        return max(on.out_radius(a, z0, cy), 0.09)

    segs = []
    if gaps:
        g = sorted((math.radians(x), math.radians(w)) for x, w in gaps)
        for i in range(len(g)):
            a0 = g[i][0] + g[i][1]
            nx = g[(i + 1) % len(g)]
            a1 = nx[0] - nx[1] + (2 * math.pi if i == len(g) - 1 else 0)
            segs.append((a0, a1))
    else:
        segs.append((0.0, 2 * math.pi))
    parts = []

    def weigh(p):
        t = (z0 - p.z) / (z0 - z1)
        # Down the sides the cloth rides on the thigh (or the leg comes through it); the
        # front and back edges hang between the two.
        k = min(1.0, leg + 0.4 * smoothstep(0.04, 0.17, abs(p.x))) * smoothstep(0.98, 0.8, p.z) * (1.0 - 0.35 * smoothstep(0.5, 0.25, p.z))
        s = smoothstep(-0.08, 0.08, p.x)
        ws = {"LeftUpperLeg": k * s, "RightUpperLeg": k * (1 - s)}
        rest = 1.0 - k
        if top_bones and t < 0.25:
            f = 1.0 - t / 0.25
            for b, w in on.weights(p).items():
                ws[b] = ws.get(b, 0.0) + rest * f * w
            rest *= 1.0 - f
        ws["Hips"] = ws.get("Hips", 0.0) + rest
        return ws
    for a0, a1 in segs:
        m = max(3, round(n * (a1 - a0) / (2 * math.pi)))
        rings = []
        for r in range(rows + 1):
            t = r / rows
            ring = []
            for i in range(m + 1):
                a = a0 + (a1 - a0) * i / m
                full = radius(a) + pad
                start = top_radius(a) + pad
                k = smoothstep(0.0, 0.45, t)
                R = start * (1 - k) + full * k + flare * t + side * abs(math.sin(a)) ** 3 * smoothstep(0.0, 0.12, t)
                z = z0 + (z1 - z0) * t + (hem(a) * t if hem else 0.0)
                # the edges of an opening hang a little further out than the rest
                ring.append((math.sin(a) * R, cy - math.cos(a) * R, z))
            rings.append(ring)
        if not gaps:
            rings = [r[:-1] for r in rings]
        parts.append(tube(rings, paint, weigh, closed=not gaps))
    return parts


def collar(z, r0, r1, height, paint, gap=28.0, n=10, lean=0.02, cy=0.012, on=None):
    """A stand or fold collar round the neck, open at the front by `gap` degrees each side."""
    on = on or body(["torso", "neck"])
    rings = []
    for zz, rr in ((z, r0), (z + height, r1), (z + height * 0.25, r1 + lean)):
        ring = []
        for i in range(n + 1):
            a = math.radians(gap + (360 - 2 * gap) * i / n)
            drop = 0.022 * (1 + math.cos(a)) / 2 + (-0.018) * (1 - math.cos(a)) / 2       # sits higher at the back
            ring.append((math.sin(a) * rr, cy - math.cos(a) * rr * 1.02, zz - drop))
        rings.append(ring)
    return tube(rings, paint, lambda p: {"UpperChest": 0.6, "Neck": 0.4}, closed=False)


def lapels(v_z, neck_x, neck_z, width, off, paint, notch=0.72, x0=0.008, on=None):
    """Both lapels: sheets folded back along a V opening from (x0, v_z) up to (neck_x, neck_z)."""
    on = on or body(["torso", "hips"])
    parts = []
    for s in (1, -1):
        rows = []
        ts = [0.0, 0.18, 0.4, notch, notch + 0.03, 1.0]
        ws = [0.12, 0.55, 0.85, 1.0, 0.62, 0.5]
        for t, w in zip(ts, ws):
            x = x0 + (neck_x - x0) * t
            z = v_z + (neck_z - v_z) * t
            row = []
            for k in (0.0, 0.5, 1.0):
                px, pz = x + width * w * k, z + (0.025 * k if abs(t - notch) < 0.001 else 0.0) - 0.012 * k * (1 - t)
                p = on.front(s * px, pz)
                nrm = Vector((s * 0.25, -1.0, 0.25 if pz > 1.44 else 0.0)).normalized()
                row.append(p + nrm * (off + 0.004 * (1 - abs(k - 0.4))))
            rows.append(row)
        parts.append(sheet(rows, paint, on.weights, 0.003, (0, -1, 0.1)))
    return parts


def v_cuts(x0, z0, x1, z1):
    """Planes for a V opening at the front, from (x0, z0) at the bottom to (x1, z1) at the neck."""
    d = Vector((x1 - x0, 0, z1 - z0)).normalized()
    front = lambda c: c.y < 0.0 and abs(c.x) < 0.2 and c.z > z0 - 0.1      # noqa: E731
    return [((s * x0, 0, z0), (d.z, 0, -s * d.x), front) for s in (1, -1)]


def in_v(c, x0, z0, x1, z1):
    if c.y > 0.0 or c.z < z0:
        return False
    return abs(c.x) < x0 + (x1 - x0) * (c.z - z0) / (z1 - z0)


def finish(item_id, parts, tex=256):
    """Join the parts, unwrap, paint, and return the object."""
    flat = []
    for p in parts:
        flat += p if isinstance(p, (list, tuple)) else [p]
    flat = [p for p in flat if isinstance(p, bpy.types.Object)]
    mats = []
    for i in range(len(_painters)):
        m = bpy.data.materials.new(f"{item_id}_{i}")
        mats.append(m)
    for ob in flat:
        ob.data.materials.clear()
        for m in mats:
            ob.data.materials.append(m)
        for p in ob.data.polygons:
            p.material_index = ob["slot"]
        ob.matrix_world.identity()
    gb.select_only(*flat)
    if len(flat) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = item_id
    gb.smart_uv(ob)
    write_detail(ob, item_id, tex)
    # One material in the game: the slots were only for painting.
    ob.data.materials.clear()
    ob.data.materials.append(gb.make_material(item_id))
    for p in ob.data.polygons:
        p.material_index = 0
    return ob


HEAD = lambda p: {"Head": 1.0}          # noqa: E731
CHEST = lambda p: {"Chest": 1.0}        # noqa: E731
UPPER = lambda p: {"UpperChest": 1.0}   # noqa: E731
HIPS = lambda p: {"Hips": 1.0}          # noqa: E731


def ring(n, rx, ry, cy, z, fn=None):
    """A ring of points round the head or neck; fn(angle) -> (radius factor, dz)."""
    pts = []
    for i in range(n):
        a = 2 * math.pi * i / n
        k, dz = fn(a) if fn else (1.0, 0.0)
        pts.append((math.sin(a) * rx * k, cy - math.cos(a) * ry * k, z + dz))
    return pts


# ================================================================= gangsters

def suit_paint(front_x=0.045, hem=0.86):
    """Suit cloth: the front edge, pocket flaps, shoulder and elbow seams."""
    def f(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.012)
        front = (y < -0.03) & (np.abs(x) < 0.2)
        r -= 0.2 * (front & near(x, -front_x, 0.003) & (z < 1.2))                         # the lapped edge
        r -= 0.2 * (front & near(np.abs(x), 0.115, 0.042) & near(z, 0.99, 0.003))          # pocket flaps
        r -= 0.12 * (front & near(np.abs(x), 0.115, 0.042) & near(z, 0.955, 0.003))
        r -= 0.2 * (front & near(x, 0.09, 0.03) & near(z, 1.335, 0.003))                   # breast pocket
        r -= 0.12 * (near(np.abs(x), 0.2, 0.004) & (z > 1.25))
        r -= 0.12 * ((y > 0.05) & (np.abs(x) < 0.003))                                      # back seam
        r -= 0.14 * near(np.abs(x), 0.632, 0.003)
        return out(r)
    return f


def build_suit_jacket():
    """Double-breasted, wide peak lapels, six buttons, a pocket square."""
    on = body(TORSO)
    V = (0.012, 1.205, 0.066, 1.515)
    main = suit_paint()
    parts = [shell(OUTER, lambda co, no: 0.017 + 0.006 * smoothstep(0.17, 0.25, abs(co.x)), main,
                   cuts=v_cuts(*V) + [NECK_CUT, ((0, 0, 0.885), (0, 0, 1)), ((0.645, 0, 0), (1, 0, 0)), ((-0.645, 0, 0), (1, 0, 0))],
                   keep=lambda c: 0.885 < c.z < NECK_Z and abs(c.x) < 0.645 and not in_v(c, *V))]
    parts += skirt(0.9, 0.80, 0.017, 0.016, main, gaps=((8, 2.0), (180, 2.0)), n=22, rows=2, leg=0.5, top_bones=True)
    parts += lapels(1.205, 0.066, 1.505, 0.062, 0.024, cloth(0.92, 0.01))
    parts.append(collar(1.512, 0.1, 0.082, 0.04, cloth(0.9, 0.01), gap=46.0))
    for s in (1, -1):
        for z, w in ((1.165, 0.052), (1.085, 0.045), (1.01, 0.045)):
            p = on.front(s * w, z)
            parts.append(disc(p + Vector((0, -0.019, 0)), (0, -1, 0), 0.0085, 0.004, trim(0.9), on.weights))
    p = on.front(0.088, 1.335)
    parts.append(sheet([[p + Vector((-0.022, -0.021, 0.0)), p + Vector((0.022, -0.021, 0.0))],
                        [p + Vector((-0.018, -0.023, 0.022)), p + Vector((0.004, -0.023, 0.03))]], accent(0.95, 0.005), on.weights))
    return finish("suit_jacket", parts, 512)


def paint_suit_pants(P, n):
    x, y, z = P.T
    r = shade(P, n, 0.83, 0.01)
    r -= 0.16 * ((y < -0.03) & near(np.abs(x), 0.115 + (0.9 - z) * 0.09, 0.003) & (z < 0.93))       # pressed crease
    r -= 0.2 * ((np.abs(x) < 0.004) & (z > 0.84) & (y < 0))
    r -= 0.14 * ((z < 0.125) & (z > 0.118))                                                          # turn-ups
    return out(r, z > 1.0)


def build_suit_pants():
    def loose(co, no):          # (at the waist they sit outside a shirt: it's tucked in)
        return 0.0125 + 0.0085 * smoothstep(0.75, 0.3, co.z)

    def straight(co):
        # Wide straight legs with turn-ups: the shin tapers less than the leg does.
        if co.z < 0.45:
            s = 1.0 if co.x > 0 else -1.0
            c = Vector((s * (0.15 + (0.5 - co.z) * 0.08), 0.005 + (0.45 - co.z) * 0.035, co.z))
            k = 1.0 + 0.22 * smoothstep(0.45, 0.12, co.z)
            return (c.x + (co.x - c.x) * k, c.y + (co.y - c.y) * k, co.z)
        return co
    hem = [((0, 0, 0.085), (0, 0, 1)), ((0, 0, 1.025), (0, 0, 1))]
    return finish("suit_pants", [shell(LEGS, lambda c, n: loose(c, n) if c.z < 0.75 else 0.0125, paint_suit_pants, cuts=hem,
                                       keep=lambda c: 0.085 < c.z < 1.025, shape=straight)], 512)


def build_waistcoat():
    on = body(TORSO)
    V = (0.008, 1.215, 0.075, 1.5)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.012)
        front = y < -0.03
        r -= 0.2 * (front & near(x, 0.0, 0.003) & (z < 1.22))
        r -= 0.18 * (front & near(np.abs(x), 0.09, 0.028) & near(z, 1.06, 0.003))
        r -= 0.14 * (front & near(np.abs(x), 0.09, 0.024) & near(z, 1.25, 0.003))
        r -= 0.12 * near(np.abs(x), 0.137, 0.004) * (z > 1.3)
        return out(r, y > 0.02)                                            # satin back
    pts = lambda c: 0.955 - 0.045 * max(0.0, 1 - abs(abs(c.x) - 0.045) / 0.05) if c.y < -0.03 else 0.965    # noqa: E731
    cuts = v_cuts(*V) + [((s * 0.138, 0, 0), (1, 0, 0), lambda c: c.z > 1.3) for s in (1, -1)] + [((0, 0, 0.962), (0, 0, 1))]
    parts = [shell(TORSO, 0.0145, paint, cuts=cuts,
                   keep=lambda c: c.z > 0.962 and not in_v(c, *V) and not (c.z > 1.3 and abs(c.x) > 0.138))]
    # The points below the last button.
    for s in (1, -1):
        row0 = [on.front(s * x, 0.972) + Vector((0, -0.0145, 0)) for x in (0.002, 0.045, 0.1)]
        row1 = [row0[0] + Vector((s * 0.018, 0, -0.012)), row0[1] + Vector((0, 0, -0.055)), row0[2] + Vector((0, 0, -0.006))]
        parts.append(sheet([row0, row1], paint, on.weights, 0.002))
    for i in range(5):
        z = 1.19 - i * 0.048
        parts.append(disc(on.front(0.012, z) + Vector((0, -0.015, 0)), (0, -1, 0), 0.0065, 0.003, trim(0.55), on.weights))
    # A watch chain from a buttonhole to the pocket.
    a, b = on.front(0.012, 1.095), on.front(0.09, 1.062)
    chain = [a + Vector((0, -0.019, 0)), a.lerp(b, 0.35) + Vector((0, -0.021, -0.028)), a.lerp(b, 0.7) + Vector((0, -0.021, -0.03)), b + Vector((0, -0.017, 0))]
    parts.append(ribbon(chain, 0.006, 0.0, trim(0.95), on, 0.003, snap=False, steps=2)[0])
    return finish("waistcoat", parts, 512)


def coat_paint(pockets=1.0, seam=0.2, hem=0.0, back_belt=0.0):
    def f(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.018)
        front = y < -0.03
        r -= 0.18 * (front & near(np.abs(x), 0.13, 0.05) & near(z, pockets, 0.004))
        r -= 0.12 * (front & near(np.abs(x), 0.13, 0.05) & near(z, pockets - 0.045, 0.003))
        r -= 0.12 * (near(np.abs(x), seam, 0.004) & (z > 1.25))
        r -= 0.14 * (near(np.abs(x), 0.6, 0.003))
        r -= 0.1 * ((y > 0.05) & (np.abs(x) < 0.003))
        if back_belt:
            r -= 0.16 * ((y > 0.0) & (near(z, back_belt + 0.025, 0.003) | near(z, back_belt - 0.025, 0.003)))
        r -= 0.08 * smoothstep_np(hem + 0.25, hem, z)                      # dirt and wear at the hem
        return out(r)
    return f


def smoothstep_np(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def build_overcoat():
    """Knee-length wool overcoat: broad collar and lapels, two rows of buttons, half belt at the back."""
    on = body(TORSO)
    V = (0.02, 1.27, 0.074, 1.515)
    main = coat_paint(0.98, 0.21, 0.5, 1.05)
    parts = [shell(OUTER, lambda co, no: 0.026 + 0.01 * smoothstep(0.17, 0.25, abs(co.x)), main,
                   cuts=v_cuts(*V) + [NECK_CUT, ((0, 0, 0.955), (0, 0, 1)), ((0.65, 0, 0), (1, 0, 0)), ((-0.65, 0, 0), (1, 0, 0))],
                   keep=lambda c: 0.955 < c.z < NECK_Z and abs(c.x) < 0.65 and not in_v(c, *V))]
    parts += skirt(0.97, 0.47, 0.026, 0.055, main, gaps=((12, 1.5), (180, 1.5)), n=24, rows=5, leg=0.62, top_bones=True)
    parts += lapels(1.27, 0.074, 1.51, 0.085, 0.036, cloth(0.9, 0.012), notch=0.66)
    parts.append(collar(1.5, 0.108, 0.092, 0.06, cloth(0.88, 0.012), gap=40.0, lean=0.035))
    for s in (1, -1):
        for z in (1.21, 1.11, 1.01):
            parts.append(disc(on.front(s * 0.055, z) + Vector((0, -0.027, 0)), (0, -1, 0), 0.0105, 0.005, trim(0.8), on.weights))
    return finish("overcoat", parts, 512)


def build_necktie():
    on = body(TORSO)
    parts = []
    y_off = 0.0135
    rows = []
    for z, w in ((1.468, 0.016), (1.41, 0.02), (1.362, 0.023), (1.322, 0.026), (1.23, 0.031), (1.138, 0.037), (1.08, 0.041)):
        c = on.front(0.0, z)
        rows.append([Vector((-w, on.front(-w, z).y - y_off, z)), Vector((0, c.y - y_off - 0.002, z)), Vector((w, on.front(w, z).y - y_off, z))])
    c = on.front(0, 1.042)
    rows.append([Vector((-0.004, c.y - y_off, 1.042)), Vector((0, c.y - y_off - 0.003, 1.04)), Vector((0.004, c.y - y_off, 1.042))])

    def paint(P, n):
        x, y, z = P.T
        return out(shade(P, n, 0.86, 0.01), np.abs(((x + z) * 26) % 1 - 0.5) < 0.09)       # rep stripes
    parts.append(sheet(rows, paint, on.weights, 0.003))
    k = on.front(0, 1.478)
    parts.append(boxes([(-0.019, 0.019, k.y - 0.03, k.y - 0.006, 1.462, 1.497)], cloth(0.8, 0.01), on.weights, 0.004,
                       lambda v: (v.x * (1.0 if v.z > 1.48 else 0.72), v.y, v.z)))
    return finish("necktie", parts)


def _loop(centre, u, v, ru, rv, n):
    """Points round an ellipse in the plane of u and v."""
    u, v, c = Vector(u).normalized(), Vector(v).normalized(), Vector(centre)
    return [c + u * (math.cos(2 * math.pi * i / n) * ru) + v * (math.sin(2 * math.pi * i / n) * rv) for i in range(n)]


def build_shoulder_holster():
    on = body(["torso"])
    lea = leather()
    parts = []
    off = 0.0165
    for s in (1, -1):
        parts.append(ribbon([(s * 0.1, 0.02, 1.53), (s * 0.115, -0.07, 1.45), (s * 0.125, -0.1, 1.38), (s * 0.15, -0.06, 1.3), (s * 0.165, 0.01, 1.28),
                             (s * 0.145, 0.09, 1.3), (s * 0.1, 0.14, 1.38), (s * 0.095, 0.09, 1.48)], 0.026, off, lea, on, closed=True, steps=2)[0])
    parts.append(ribbon([(0.1, 0.14, 1.39), (0.0, 0.15, 1.36), (-0.1, 0.14, 1.39)], 0.026, off + 0.001, lea, on, steps=2)[0])
    # The holster hangs under the left arm, muzzle back and down; two magazine pouches under the right.
    w = lambda p: {"Chest": 0.7, "UpperChest": 0.3}       # noqa: E731

    def tilt(v):
        c = Vector((0.18, 0.01, 1.22))
        d = v - c
        a = math.radians(28)
        return c + Vector((d.x, d.y * math.cos(a) - d.z * math.sin(a), d.y * math.sin(a) + d.z * math.cos(a)))
    parts.append(boxes([(0.163, 0.197, -0.075, 0.095, 1.185, 1.25), (0.163, 0.197, -0.095, -0.035, 1.12, 1.2)], lea, w, 0.006, tilt))
    parts.append(boxes([(0.166, 0.194, -0.115, -0.05, 1.075, 1.135)], accent(0.8), w, 0.005, tilt))           # the grip
    parts.append(boxes([(-0.196, -0.164, -0.05, -0.012, 1.14, 1.25), (-0.196, -0.164, -0.004, 0.034, 1.14, 1.25)], lea, w, 0.005))
    parts.append(boxes([(-0.2, -0.16, -0.053, -0.009, 1.215, 1.24), (-0.2, -0.16, -0.007, 0.037, 1.215, 1.24)], leather(0.65), w, 0.003))
    for y in (-0.031, 0.015):
        parts.append(disc((-0.2, y, 1.224), (-1, 0, 0), 0.006, 0.003, trim(0.95), w))
    return finish("shoulder_holster", parts)


def build_spats():
    """Oxfords with spats: the shoe is the main colour, the spat the second."""
    def shoe(P, n):
        x, y, z = P.T
        r = 0.86 + 0.12 * (n[2] * 0.5 + 0.5) + noise(len(P), 0.01)
        r -= 0.14 * near(y, -0.115, 0.003)                                   # toe cap
        r -= 0.35 * (z < 0.012)
        return out(r)

    def spat(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.9, 0.012)
        outer = np.abs(x) > 0.187
        r -= 0.2 * (outer & near(y, -0.012, 0.003))                          # the buttoned side
        return out(r, np.ones(len(P)))
    flat = lambda co: (co.x, co.y, -0.004 if co.z < 0.02 else co.z)      # noqa: E731
    parts = [shell(["feet"], 0.009, shoe, cuts=[((0, 0, 0.1), (0, 0, 1))], keep=lambda c: c.z < 0.1, shape=flat)]
    parts.append(shell(["feet", "shins"], 0.0155, spat, cuts=[((0, 0, 0.17), (0, 0, 1)), ((0, -0.085, 0.03), (0, 0.55, 1.0)), ((0, 0, 0.026), (0, 0, 1))],
                       keep=lambda c: 0.026 < c.z < 0.17 and (c.z - 0.03) + 0.55 * (c.y + 0.085) > 0.0))
    for s in (1, -1):
        for z in (0.055, 0.085, 0.115, 0.145):
            p, no = body(["feet", "shins"]).snap(Vector((s * 0.28, -0.012, z)))
            parts.append(disc(p + no * 0.0155, no, 0.005, 0.003, trim(0.3), lambda q, s=s: {("LeftFoot" if s > 0 else "RightFoot"): 1.0} if q.z < 0.1 else {("LeftLowerLeg" if s > 0 else "RightLowerLeg"): 1.0}, 5))
    parts.append(boxes([(s * 0.193 - 0.036, s * 0.193 + 0.036, 0.028, 0.085, -0.006, 0.012) for s in (1, -1)], cloth(0.35, 0.01),
                       lambda q: {("LeftFoot" if q.x > 0 else "RightFoot"): 1.0}))
    return finish("spats", parts)


def _hat(name, base, crown, brim, band, paints, n=16, top=None, extra=()):
    """A hat: base (rx, ry, z), crown rings [(kx, ky, z, fn)], brim (rx, ry, fn), a band."""
    cy = -0.04
    main, band_paint = paints
    rx, ry, z = base
    parts = []
    rings = [ring(n, rx, ry, cy, z)] + [ring(n, rx * kx, ry * ky, cy, zz, fn) for kx, ky, zz, fn in crown]
    parts.append(tube(rings, main, HEAD))
    # The top: closed with a fan so the crease keeps its shape.
    last = rings[-1]
    bm = bmesh.new()
    vs = [bm.verts.new(Vector(p)) for p in last]
    c = bm.verts.new(sum((Vector(p) for p in last), Vector()) / n + Vector((0, 0, top or 0.0)))
    for i in range(n):
        bm.faces.new([vs[i], vs[(i + 1) % n], c])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f.normal.z for f in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    parts.append(_weigh(_object("top", bm, main), HEAD))
    # The brim, with a thickness you can see from below.
    bx, by, bfn = brim
    mid = lambda a: (1.0, bfn(a)[1] * 0.35)        # noqa: E731
    parts.append(tube([ring(n, rx, ry, cy, z + 0.001), ring(n, (rx + bx) / 2, (ry + by) / 2, cy, z, mid), ring(n, bx, by, cy, z, bfn),
                       ring(n, bx - 0.002, by - 0.002, cy, z - 0.005, bfn), ring(n, rx, ry, cy, z - 0.006)], main, HEAD))
    if band:
        h, k = band
        parts.append(tube([ring(n, rx * 1.02, ry * 1.02, cy, z + 0.003), ring(n, rx * k * 1.02, ry * k * 1.02, cy, z + h)], band_paint, HEAD))
    parts += list(extra)
    return finish(name, parts)


def felt(P, n):
    return out(shade(P, n, 0.84, 0.025))


def build_fedora():
    def pinch(a):
        d = abs(math.atan2(math.sin(a), math.cos(a)))
        k = 1.0 - 0.24 * math.exp(-((d - math.radians(38)) / 0.3) ** 2)          # two dents either side of the front
        return (k, 0.012 * math.cos(a))

    def snap(a):
        return (1.0, -0.018 * max(0.0, math.cos(a)) ** 0.8 + 0.02 * max(0.0, -math.cos(a)) + 0.006 * abs(math.sin(a)))
    bow = boxes([(0.099, 0.106, -0.06, -0.02, 1.757, 1.785)], accent(0.7), HEAD, 0.002)
    return _hat("fedora", (0.101, 0.122, 1.752),
                [(0.98, 0.98, 1.787, None), (0.9, 0.95, 1.845, pinch), (0.84, 0.9, 1.868, pinch), (0.55, 0.74, 1.862, pinch)],
                (0.158, 0.18, snap), (0.032, 0.985), (felt, accent(0.8, 0.01)), top=-0.026, extra=[bow])


def build_flat_cap():
    """An eight-panel newsboy cap: full crown pulled forward over a short peak, a button on top."""
    n, cy = 16, -0.045

    def full(a):
        return (1.0 + 0.05 * abs(math.cos(4 * a)), 0.008 * math.cos(a))

    def paint(P, n_):
        x, y, z = P.T
        r = shade(P, n_, 0.82, 0.03)
        r -= 0.16 * (np.abs(np.sin(np.arctan2(y - cy, x) * 4)) < 0.07) * (z > 1.765)
        return out(r)
    rings = [ring(n, 0.099, 0.119, cy, 1.74), ring(n, 0.102, 0.122, cy, 1.762), ring(n, 0.128, 0.15, cy - 0.006, 1.782, full),
             ring(n, 0.118, 0.14, cy - 0.01, 1.812, full), ring(n, 0.07, 0.085, cy - 0.012, 1.836), ring(n, 0.012, 0.012, cy - 0.012, 1.842)]
    parts = [tube(rings, paint, HEAD, caps=False), disc((0, cy - 0.012, 1.84), (0, 0, 1), 0.014, 0.008, cloth(0.7), HEAD, 8)]
    rows = []
    for k, (r, z) in enumerate(((0.115, 1.752), (0.16, 1.742), (0.182, 1.73))):
        row = []
        for i in range(7):
            a = math.radians(-60 + 20 * i)
            row.append((math.sin(a) * (0.098 + k * 0.004), cy - math.cos(a) * r, z - 0.006 * abs(math.sin(a)) * k))
        rows.append(row)
    parts.append(sheet(rows, cloth(0.74, 0.03), HEAD, 0.006, (0, 0, 1)))
    return finish("flat_cap", parts)


def build_violin_case():
    """A violin case slung on the back, neck up: hard shell, brass catches, a handle."""
    out2d = []
    prof = [(-0.33, 0.0), (-0.33, 0.085), (-0.3, 0.115), (-0.22, 0.125), (-0.12, 0.105), (-0.04, 0.1), (0.06, 0.075), (0.2, 0.052), (0.31, 0.05), (0.33, 0.035), (0.33, 0.0)]
    for h, w in prof:
        out2d.append((w, h))
    outline = out2d + [(-w, h) for w, h in reversed(out2d[1:-1])]
    c = Vector((0.0, 0.0, 1.27))
    a = math.radians(24)

    def place(w, h, y):
        return Vector((w * math.cos(a) - h * math.sin(a), y, w * math.sin(a) + h * math.cos(a))) + Vector((c.x, 0, c.z))

    def shell_paint(P, n):
        r = shade(P, n, 0.82, 0.03)
        y = P[:, 1]
        return out(r - 0.35 * near(y, 0.245, 0.003))                                # the seam where it opens
    y0, y1 = 0.195, 0.295
    rows = []
    for y, k in ((y0, 0.9), (y0 + 0.01, 1.0), ((y0 + y1) / 2, 1.0), (y1 - 0.012, 1.0), (y1, 0.9)):
        rows.append([place(w * k, h * (0.985 if k < 1 else 1.0), y) for w, h in outline])
    parts = [tube(rows, shell_paint, UPPER, caps=True)]
    for h, w in ((-0.2, 0.123), (0.12, 0.066)):
        for sg in (1, -1):
            p = place(sg * w, h, 0.245)
            parts.append(prism(p, place(1, 0, 0) - place(0, 0, 0), (0, 1, 0), 0.016, 0.012, 4, trim(0.95), UPPER))
    # Handle on the side, and a strap over the right shoulder to the left hip.
    h0, h1 = place(0.098, -0.1, 0.245), place(0.08, 0.02, 0.245)
    d = (place(1, 0, 0) - place(0, 0, 0)) * 0.04
    parts.append(ribbon([h0, h0 + d, h1 + d, h1], 0.02, 0.0, accent(0.6), None, 0.006, snap=False, steps=1, side=(0, 1, 0), weigh=UPPER)[0])
    on = body(["torso"])
    strap = [(-0.12, 0.17, 1.46), (-0.115, 0.05, 1.53), (-0.1, -0.06, 1.48), (-0.03, -0.13, 1.35), (0.07, -0.125, 1.2), (0.14, -0.06, 1.09), (0.15, 0.06, 1.07), (0.1, 0.16, 1.08)]
    parts.append(ribbon(strap, 0.03, 0.034, accent(0.75), on, 0.004, steps=2, weigh=UPPER)[0])
    return finish("violin_case", parts)


def build_bulletproof_vest():
    """The 1920s kind: canvas panels with steel leaves sewn in, buckled at the shoulders and sides."""
    on = body(["torso"])

    def canvas(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.025)
        r -= 0.05 * (np.abs((x * 350 + z * 350) % 2 - 1) < 0.35)
        return out(r)
    parts = []
    for s, y_at, zt in ((-1, -0.04, 1.475), (1, 0.043, 1.465)):
        def at(x, z, s=s, y_at=y_at):
            hit = on.bvh.ray_cast(Vector((x, s * 1.0, z)), Vector((0, -s, 0)))
            yy = max(0.105, hit[0].y * s) if hit[0] else 0.12
            return Vector((x, s * (yy * 0.55 + 0.128 * 0.45), z))
        # One panel, with rows of plates standing proud of it.
        zs = [1.105, 1.2, 1.29, 1.38, zt]
        xs = [-0.168, -0.085, 0.0, 0.085, 0.168]
        grid = []
        for i, z in enumerate(zs):
            row = []
            for x in xs:
                xx = x * (0.72 if i == 4 else 1.0)
                zz = z - (0.05 if (i == 4 and abs(x) < 0.01) else 0.0)
                row.append(at(xx, zz) + Vector((0, y_at * (0.1 if abs(x) > 0.14 else 1.0), 0)))
            grid.append(row)
        parts.append(sheet(grid, canvas, CHEST, 0.018, (0, s, 0)))
        for i in range(3):
            for j in range(4):
                q = [grid[i][j], grid[i][j + 1], grid[i + 1][j + 1], grid[i + 1][j]]
                c = sum(q, Vector()) / 4
                nrm = (q[1] - q[0]).cross(q[3] - q[0]).normalized()
                if nrm.y * s < 0:
                    nrm = -nrm
                leaf = [c + (v - c) * 0.86 + nrm * 0.007 for v in q]
                parts.append(sheet([[leaf[0], leaf[1]], [leaf[3], leaf[2]]], canvas, CHEST, 0.008, nrm))
                for dz in (0.02, -0.02):
                    parts.append(sheet([[c + nrm * 0.0085 + Vector((-0.005, 0, dz - 0.005)), c + nrm * 0.0085 + Vector((0.005, 0, dz - 0.005))],
                                        [c + nrm * 0.0085 + Vector((-0.005, 0, dz + 0.005)), c + nrm * 0.0085 + Vector((0.005, 0, dz + 0.005))]], trim(0.7), CHEST, 0.0, nrm))
    lea = accent(0.75, 0.03)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.09, -0.11, 1.44), (s * 0.1, -0.05, 1.5), (s * 0.105, 0.03, 1.53), (s * 0.095, 0.12, 1.45)], 0.034, 0.03, lea, on, 0.005, steps=2)[0])
        for z in (1.15, 1.24):
            strap, path = ribbon([(s * 0.12, -0.1, z), (s * 0.16, 0.0, z), (s * 0.12, 0.1, z)], 0.026, 0.028, lea, on, 0.004, steps=3, side=(0, 0, 1))
            parts.append(strap)
            p = path[len(path) // 2][0]
            parts.append(boxes([(p.x + s * 0.004 - 0.004, p.x + s * 0.004 + 0.004, p.y - 0.016, p.y + 0.016, z - 0.017, z + 0.017)], trim(0.9), CHEST))
    return finish("bulletproof_vest", parts, 512)


# ================================================================= cowboys

def build_outlaw_hat():
    def tele(a):
        return (1.0, 0.0)

    def curl(a):
        return (1.0, 0.03 * abs(math.sin(a)) ** 3 - 0.008 * math.cos(a))
    return _hat("outlaw_hat", (0.102, 0.123, 1.755),
                [(0.98, 0.98, 1.79, None), (0.93, 0.94, 1.862, tele), (0.88, 0.89, 1.872, tele), (0.76, 0.78, 1.864, tele)],
                (0.2, 0.212, curl), (0.026, 0.985), (felt, accent(0.8, 0.02)), n=18, top=-0.004,
                extra=[disc((math.sin(a) * 0.105, -0.04 - math.cos(a) * 0.126, 1.769), (math.sin(a), -math.cos(a), 0), 0.009, 0.004, trim(0.95), HEAD, 6)
                       for a in [2 * math.pi * k / 8 for k in range(8)]])


def build_western_shirt():
    on = body(TORSO)

    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.83, 0.018)
        front = y < 0.0
        r -= 0.18 * (front & near(x, 0.0, 0.003))
        r -= 0.1 * near(ax, 0.2, 0.004)
        yoke_f = front & (z > 1.375 - 0.05 * np.clip(1 - np.abs(ax - 0.085) / 0.06, 0, 1)) & (ax < 0.2)
        yoke_b = ~front & (z > 1.36 - 0.06 * np.clip(1 - ax / 0.1, 0, 1)) & (ax < 0.2)
        edge = near(z, 1.375 - 0.05 * np.clip(1 - np.abs(ax - 0.085) / 0.06, 0, 1), 0.004) & front & (ax < 0.2)
        r -= 0.2 * edge
        return out(r, yoke_f | yoke_b | (ax > 0.6))
    parts = [shell(TOP, 0.0095, paint, cuts=[((0, 0, 0.88), (0, 0, 1)), ((0.655, 0, 0), (1, 0, 0)), ((-0.655, 0, 0), (1, 0, 0))],
                   keep=lambda c: c.z > 0.88 and abs(c.x) < 0.655)]
    parts.append(collar(1.488, 0.09, 0.078, 0.04, accent(0.85, 0.012), gap=20.0, lean=0.026))
    for i in range(7):
        z = 1.45 - i * 0.075
        parts.append(disc(on.front(0.0, z) + Vector((0, -0.01, 0)), (0, -1, 0.0), 0.0055, 0.003, trim(0.95), on.weights, 5))
    for s in (1, -1):
        parts.append(disc(on.front(s * 0.085, 1.318) + Vector((0, -0.01, 0)), (0, -1, 0), 0.0055, 0.003, trim(0.95), on.weights, 5))
    return finish("western_shirt", parts, 512)


def build_leather_vest():
    def gap(z):
        return 0.038 + 0.032 * max(0.0, (z - 1.1) / 0.4)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.78, 0.04)
        front = y < -0.02
        g = 0.038 + 0.032 * np.clip((z - 1.1) / 0.4, 0, None)
        r -= 0.2 * (front & near(np.abs(x), 0.1, 0.03) & near(z, 1.08, 0.003))
        r -= 0.2 * (front & near(np.abs(x), 0.095, 0.025) & near(z, 1.3, 0.003))
        r -= 0.14 * ((y > 0.05) & near(z, 1.36 - 0.05 * np.clip(1 - np.abs(x) / 0.1, 0, 1), 0.003))
        stitch = (front & near(np.abs(x), g + 0.012, 0.002)) | near(z, 0.972, 0.002)
        return out(r, stitch)
    d = Vector((0.032, 0, 0.4)).normalized()
    cuts = [((s * 0.038, 0, 1.1), (d.z, 0, -s * d.x), lambda c: c.y < 0.0) for s in (1, -1)] \
        + [((s * 0.14, 0, 0), (1, 0, 0), lambda c: c.z > 1.29) for s in (1, -1)] + [((0, 0, 0.96), (0, 0, 1))]
    parts = [shell(TORSO, 0.0155, paint, cuts=cuts,
                   keep=lambda c: c.z > 0.96 and not (c.y < 0.0 and abs(c.x) < gap(c.z) - 0.0005) and not (c.z > 1.29 and abs(c.x) > 0.14))]
    on = body(TORSO)
    for s in (1, -1):
        parts.append(disc(on.front(s * 0.085, 1.205) + Vector((0, -0.017, 0)), (0, -1, 0), 0.013, 0.004, trim(0.92), on.weights, 8))
    return finish("leather_vest", parts)


def build_duster():
    """Shin-length canvas duster: caped shoulders, wide collar, split up the back for the saddle."""
    g0 = 0.032

    def gap(z):
        return g0 + 0.045 * max(0.0, (z - 1.25) / 0.25)
    main = coat_paint(0.96, 0.21, 0.3)
    d = Vector((0.045, 0, 0.25)).normalized()
    cuts = [((s * g0, 0, 0), (1, 0, 0), lambda c: c.y < 0.0 and c.z < 1.25) for s in (1, -1)] \
        + [((s * g0, 0, 1.25), (d.z, 0, -s * d.x), lambda c: c.y < 0.0 and c.z > 1.2) for s in (1, -1)] \
        + [NECK_CUT, ((0, 0, 0.955), (0, 0, 1)), ((0.665, 0, 0), (1, 0, 0)), ((-0.665, 0, 0), (1, 0, 0)), ((0, 0, 1.25), (0, 0, 1), lambda c: c.y < 0)]
    # (fuller at the waist: a gun belt goes under it)
    parts = [shell(OUTER, lambda co, no: 0.025 + 0.012 * smoothstep(0.17, 0.25, abs(co.x)) + 0.011 * smoothstep(1.12, 0.98, co.z), main, cuts=cuts,
                   keep=lambda c: 0.955 < c.z < NECK_Z and abs(c.x) < 0.665 and not (c.y < 0 and abs(c.x) < gap(c.z) - 0.0005))]
    parts += skirt(0.97, 0.27, 0.036, 0.075, main, gaps=((0, 11.0), (180, 1.5)), n=24, rows=7, leg=0.62, top_bones=True, side=0.05)
    # The cape over the shoulders: another layer to mid upper arm.
    capec = [((s * 0.36, 0, 0), (1, 0, 0)) for s in (1, -1)] + [((0, 0, 1.32), (0, 0, 1), lambda c: abs(c.x) < 0.22)] \
        + [((s * 0.055, 0, 0), (1, 0, 0), lambda c: c.y < 0) for s in (1, -1)]

    def cape(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.86, 0.018)
        r -= 0.2 * (near(np.abs(x), 0.352, 0.003) | (near(z, 1.328, 0.003) & (np.abs(x) < 0.2)))
        return out(r)
    parts.append(shell(["torso", "upper_arms"], lambda co, no: 0.034 + 0.014 * smoothstep(0.17, 0.3, abs(co.x)), cape, cuts=capec,
                       keep=lambda c: abs(c.x) < 0.36 and (c.z > 1.32 or abs(c.x) > 0.2) and not (c.y < 0 and abs(c.x) < 0.055)))
    parts.append(collar(1.505, 0.112, 0.094, 0.065, accent(0.85, 0.03), gap=38.0, lean=0.04))
    on = body(TORSO)
    for z in (1.22, 1.13):
        parts.append(disc(on.front(0.05, z) + Vector((0, -0.026, 0)), (0, -1, 0), 0.009, 0.004, trim(0.8), on.weights))
    return finish("duster", parts, 512)


def build_poncho():
    """A wool serape: over the shoulders and upper arms, a point front and back."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.84, 0.03)
        r -= 0.06 * (np.abs((z * 260) % 2 - 1) < 0.3)
        t = np.maximum(np.abs(x) - 0.2, 0) + (1.5 - z)
        return out(r)

    def drape(co):
        # The sleeves are just the cloth hanging off the arms: widen them.
        ax = abs(co.x)
        if ax > 0.2:
            k = 1.0 + 0.62 * (ax - 0.2) / 0.225
            c = Vector((co.x, 0.0, 1.425))
            return (co.x, c.y + (co.y - c.y) * k, c.z + (co.z - c.z) * k)
        return co
    parts = [shell(["torso", "upper_arms", "hips", "neck"], 0.03, paint,
                   cuts=[NECK_CUT, ((0, 0, 1.12), (0, 0, 1)), ((0.425, 0, 0), (1, 0, 0)), ((-0.425, 0, 0), (1, 0, 0))],
                   keep=lambda c: 1.12 < c.z < NECK_Z and abs(c.x) < 0.425, shape=drape)]
    on = body(["torso", "hips"])

    def hem(a):
        return -0.17 * abs(math.cos(a)) ** 1.6 + 0.05
    # Below the chest: a free-hanging bell.
    n, rows = 24, 4
    rings = []
    for r in range(rows + 1):
        t = r / rows
        ringp = []
        for i in range(n):
            a = 2 * math.pi * i / n
            R = on.out_radius(a, 1.125, 0.0) + 0.03
            wide = 0.19 + 0.05 * abs(math.sin(a))
            RR = R * (1 - smoothstep(0, 0.8, t)) + max(R, wide) * smoothstep(0, 0.8, t) + 0.02 * t + 0.008 * math.cos(6 * a) * t
            ringp.append((math.sin(a) * RR, -math.cos(a) * RR, 1.13 + (0.93 - 1.13) * t + hem(a) * t))
        rings.append(ringp)
    parts.append(tube(rings, paint, lambda p: {"Spine": 0.35 + 0.65 * smoothstep(0.8, 1.12, p.z) * 0.5, "Hips": 0.6 * (1 - smoothstep(0.8, 1.12, p.z)), "Chest": 0.6 * smoothstep(0.95, 1.13, p.z)}))
    # Fringe along the hem.
    fr = []
    for i in range(n):
        p = Vector(rings[-1][i])
        q = Vector(rings[-1][(i + 1) % n])
        for k in (0.0, 0.5):
            a_, b_ = p.lerp(q, k + 0.05), p.lerp(q, k + 0.45)
            fr.append((a_, b_, (a_ + b_) / 2 + Vector((0, 0, -0.03))))
    bm = bmesh.new()
    for tri in fr:
        bm.faces.new([bm.verts.new(v) for v in tri])
    parts.append(_weigh(_object("fringe", bm, accent(0.85, 0.03)), lambda p: {"Spine": 0.4, "Hips": 0.6}))
    bm = bmesh.new()
    for s in (1, -1):
        for i in range(22):
            a, b = 2 * math.pi * i / 22, 2 * math.pi * (i + 0.8) / 22
            m = (a + b) / 2
            q = [Vector((s * x, math.sin(t) * r, 1.425 + math.cos(t) * r)) for x, t, r in ((0.42, a, 0.14), (0.42, b, 0.14), (0.45, m, 0.145))]
            bm.faces.new([bm.verts.new(v) for v in q])
    parts.append(_weigh(_object("fringe", bm, accent(0.85, 0.03)), lambda p: {("LeftUpperArm" if p.x > 0 else "RightUpperArm"): 1.0}))
    parts.append(collar(1.5, 0.112, 0.1, 0.03, accent(0.8, 0.03), gap=16.0, lean=0.012))
    return finish("poncho", parts, 512)


def build_chaps():
    """Jeans (the second colour) under leather chaps: flared, laced down the outside with a fringe."""
    def denim(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.84, 0.03)
        r -= 0.06 * (np.abs((x * 400 - z * 400) % 2 - 1) < 0.35)
        r -= 0.18 * ((np.abs(x) < 0.004) & (z > 0.84))
        return out(r, np.ones(len(P)))

    def hide(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.78, 0.045)
        r -= 0.18 * near(y, 0.03, 0.003)
        return out(r)
    parts = [shell(LEGS, 0.008, denim, cuts=[((0, 0, 0.1), (0, 0, 1)), ((0, 0, 1.03), (0, 0, 1))], keep=lambda c: 0.1 < c.z < 1.03)]

    def leg_x(z):
        return 0.095 + (0.93 - z) * 0.128 if z > 0.5 else 0.15 + (0.5 - z) * 0.084

    def flare(co):
        s = 1.0 if co.x > 0 else -1.0
        cx = s * leg_x(co.z)
        k = 1.0 + 0.4 * smoothstep(0.42, 0.12, co.z)
        return (cx + (co.x - cx) * k, co.y * k, co.z)

    def keep(c):
        ax = abs(c.x)
        if not 0.1 < c.z < 0.93:
            return False
        inner = ax < leg_x(c.z) - 0.02
        if c.z > 0.8 and ax < 0.075 + (c.z - 0.8) * 0.5:
            return False                                            # cut away at the front
        return c.y < 0.035 and not (inner and c.y > -0.02) or (ax > leg_x(c.z) and c.y < 0.09)
    cuts = [((0, 0, 0.1), (0, 0, 1)), ((0, 0, 0.93), (0, 0, 1)), ((0, 0.035, 0), (0, 1, 0))] \
        + [((s * 0.075, 0, 0.8), (1, 0, -s * 0.5), lambda c: c.y < 0 and c.z > 0.7) for s in (1, -1)]
    parts.append(shell(["hips", "thighs", "shins"], 0.021, hide, cuts=cuts, keep=keep, shape=flare))
    # The fringe down the outside.
    on = body(["hips", "thighs", "shins"])
    bm = bmesh.new()
    for s in (1, -1):
        z = 0.88
        while z > 0.14:
            hit = on.bvh.ray_cast(Vector((s * 0.6, 0.02, z)), Vector((-s, 0, 0)))
            if hit[0]:
                fx = flare(hit[0] + Vector((s * 0.022, 0, 0)))
                p = Vector((fx[0], 0.02, z))
                bm.faces.new([bm.verts.new(p + Vector((0, 0, 0.012))), bm.verts.new(p + Vector((0, 0, -0.012))), bm.verts.new(p + Vector((s * 0.038, 0.012, -0.03)))])
            z -= 0.026
    parts.append(_weigh(_object("fringe", bm, leather(0.7)), on.weights))
    belt = body(["hips", "torso"])
    pts = [(math.sin(a) * 0.2, -math.cos(a) * 0.14, 0.945) for a in [2 * math.pi * i / 16 for i in range(16)]]
    parts.append(ribbon(pts, 0.03, 0.016, leather(0.68), belt, 0.004, closed=True, steps=1, side=(0, 0, 1), weigh=HIPS)[0])
    b = belt.front(0, 0.945)
    parts.append(boxes([(-0.022, 0.022, b.y - 0.028, b.y - 0.018, 0.925, 0.965)], trim(0.92), HIPS, 0.003))
    return finish("chaps", parts, 512)


def _belt_path(z, tilt, n=24, regions=("hips", "torso")):
    return [(math.sin(a) * 0.3, -math.cos(a) * 0.25, z + tilt * math.sin(a)) for a in [2 * math.pi * i / n for i in range(n)]]


def build_gun_belt():
    """Slung low to the right: a holster each side, cartridges in loops round the back."""
    on = body(["hips", "torso", "thighs"])
    lea = leather()
    off = 0.0185
    parts = []
    band, path = ribbon(_belt_path(0.93, 0.025), 0.05, off, lea, on, 0.004, closed=True, steps=1, side=(0, 0, 1), weigh=HIPS)
    parts.append(band)
    m = len(path)
    # Cartridges: from the left hip round the back to the right, brass case and a dark nose.
    for i in range(m):
        for k in (0.0, 0.34, 0.67):
            p, no = path[i]
            q, no2 = path[(i + 1) % m]
            at = p.lerp(q, k)
            nn = no.lerp(no2, k).normalized()
            ang = math.degrees(math.atan2(at.x, -at.y)) % 360
            if not (118 < ang < 242):
                continue
            c = at + nn * 0.0065
            parts.append(prism(c + Vector((0, 0, 0.004)), (0, 0, 1), nn, 0.0062, 0.04, 4, trim(0.92), HIPS, back=False))
    b = on.front(0, 0.93)
    parts.append(boxes([(-0.03, 0.03, b.y - off - 0.013, b.y - off - 0.003, 0.902, 0.958)], trim(0.95), HIPS, 0.004))
    parts.append(boxes([(-0.017, 0.017, b.y - off - 0.016, b.y - off - 0.012, 0.915, 0.945)], leather(0.55), HIPS))
    for s in (1, -1):
        w = lambda p, s=s: {"Hips": 0.45, ("LeftUpperLeg" if s > 0 else "RightUpperLeg"): 0.55}      # noqa: E731
        hit = on.bvh.ray_cast(Vector((s * 0.6, -0.01, 0.86)), Vector((-s, 0, 0)))
        x = abs(hit[0].x) + 0.03 if hit[0] else 0.23
        zt = 0.93 + 0.025 * s

        def lean(v, s=s, x=x, zt=zt):
            t = (zt - v.z) / 0.25
            return (v.x + s * 0.02 * t, v.y * (1 - 0.35 * max(0.0, t)) + 0.015 * t, v.z)
        parts.append(boxes([(s * x - 0.021, s * x + 0.021, -0.05, 0.035, zt - 0.24, zt - 0.02)], lea, w, 0.008, lean))
        parts.append(boxes([(s * x - 0.024, s * x + 0.024, -0.053, 0.038, zt - 0.12, zt - 0.1)], leather(0.6), w, 0.003, lean))
        parts.append(boxes([(s * (x + 0.002) - 0.013, s * (x + 0.002) + 0.013, 0.012, 0.05, zt - 0.03, zt + 0.035)], accent(0.8), w, 0.006))       # a grip
    return finish("gun_belt", parts)


def build_bandolier():
    """Across the chest from the right shoulder to the left hip, full of shotgun shells."""
    on = body(["torso"])
    lea = leather()
    pts = [(-0.115, 0.03, 1.55), (-0.1, -0.05, 1.5), (-0.07, -0.13, 1.42), (-0.01, -0.15, 1.32), (0.06, -0.14, 1.21), (0.12, -0.09, 1.12), (0.155, 0.0, 1.07),
           (0.12, 0.09, 1.1), (0.05, 0.12, 1.2), (-0.03, 0.14, 1.32), (-0.09, 0.15, 1.42), (-0.11, 0.1, 1.5)]
    off = 0.037
    band, path = ribbon(pts, 0.05, off, lea, on, 0.005, closed=True, steps=2)
    parts = [band]
    m = len(path)
    for i in range(m):
        p, no = path[i]
        q, no2 = path[(i + 1) % m]
        t = (q - p).normalized()
        for k in (0.0, 0.5):
            at = p.lerp(q, k)
            if at.y > -0.06 or at.z > 1.5 or at.z < 1.1:
                continue
            nn = no.lerp(no2, k).normalized()
            across = nn.cross(t).normalized()
            if across.z < 0:
                across = -across
            c = at + nn * 0.014
            parts.append(prism(c + across * 0.006, across, nn, 0.0095, 0.05, 5, accent(0.9, 0.01), on.weights, back=False))
            parts.append(prism(c - across * 0.024, across, nn, 0.0102, 0.012, 5, trim(0.95), on.weights))
    return finish("bandolier", parts)


def build_neckerchief():
    on = body(["torso", "neck"])

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.86, 0.02)
        dots = (np.abs((x * 45) % 1 - 0.5) < 0.12) & (np.abs((z * 45) % 1 - 0.5) < 0.12)
        return out(r, dots)
    w = lambda p: {"Neck": smoothstep(1.46, 1.53, p.z) * 0.6, "UpperChest": 1.0 - 0.6 * smoothstep(1.46, 1.53, p.z)}       # noqa: E731
    parts = []
    n = 14
    rings = []
    for r, z in ((0.078, 1.535), (0.097, 1.545), (0.112, 1.51), (0.1, 1.485)):
        rings.append([(math.sin(2 * math.pi * i / n) * r, 0.01 - math.cos(2 * math.pi * i / n) * r * 1.02,
                       z - 0.02 * (1 + math.cos(2 * math.pi * i / n)) / 2 + 0.018 * (1 - math.cos(2 * math.pi * i / n)) / 2) for i in range(n)])
    parts.append(tube(rings, paint, w))
    # The point hanging on the chest.
    rows = []
    for t in (0.0, 0.35, 0.7, 1.0):
        z = 1.49 - 0.13 * t
        hw = 0.095 * (1 - t) + 0.004
        rows.append([on.front(x, z) + Vector((0, -0.034 + 0.008 * t, 0)) for x in (-hw, -hw / 2, 0.0, hw / 2, hw)])
    parts.append(sheet(rows, paint, on.weights, 0.004))
    return finish("neckerchief", parts)


def build_spurred_boots():
    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.8, 0.035)
        c = 0.187 + (z - 0.1) * -0.08
        st = (z > 0.16) & (np.abs(np.abs(ax - c) - 0.022 - 0.012 * np.sin(z * 70.0)) < 0.0025)
        st = st | ((z < 0.08) & (y < -0.07) & near(np.abs(ax - 0.19), 0.02, 0.002))
        r -= 0.3 * (z < 0.012)
        return out(r, st | (z > 0.375))

    def shape(co):
        z = -0.002 if co.z < 0.02 else co.z
        y = co.y - (0.02 if co.y < -0.13 and co.z < 0.06 else 0.0)              # a pointed toe
        x = co.x
        if co.y < -0.13:
            s = 1.0 if x > 0 else -1.0
            x = s * 0.192 + (x - s * 0.192) * 0.62
        return (x, y, z)
    on = body(["feet", "shins"])
    dip = [((0, -0.03, 0.36), (0, 0.35, 1.0))]
    parts = [shell(["feet", "shins"], lambda co, no: 0.012 + 0.012 * smoothstep(0.2, 0.38, co.z), paint, cuts=dip,
                   keep=lambda c: (c.z - 0.36) + 0.35 * (c.y + 0.03) < 0.0, shape=shape)]
    foot = lambda q: {("LeftFoot" if q.x > 0 else "RightFoot"): 1.0}      # noqa: E731
    parts.append(boxes([(s * 0.193 - 0.032, s * 0.193 + 0.032, 0.03, 0.088, -0.006, 0.016) for s in (1, -1)], cloth(0.32, 0.01), foot,
                       turn=lambda v: (v.x, v.y - (0.008 if v.z < 0 else 0.0), v.z)))
    # Spurs: a steel heel band, a shank and a rowel.
    for s in (1, -1):
        cx = s * 0.193
        band = [(cx + math.sin(a) * 0.056, 0.03 + math.cos(a) * 0.062, 0.062) for a in [math.radians(-100 + 25 * k) for k in range(9)]]
        parts.append(ribbon(band, 0.012, 0.0, trim(0.9), None, 0.004, snap=False, steps=1, side=(0, 0, 1), weigh=foot)[0])
        parts.append(boxes([(cx - 0.004, cx + 0.004, 0.09, 0.122, 0.058, 0.068)], trim(0.85), foot))
        star = bmesh.new()
        ctr = Vector((cx, 0.128, 0.064))
        vs = []
        for k in range(16):
            rr = 0.022 if k % 2 == 0 else 0.011
            a = 2 * math.pi * k / 16
            vs.append(star.verts.new(ctr + Vector((0, math.cos(a) * rr, math.sin(a) * rr))))
        for off in (0.003, -0.003):
            c = star.verts.new(ctr + Vector((off, 0, 0)))
            for k in range(16):
                star.faces.new([vs[k], vs[(k + 1) % 16], c])
        bmesh.ops.recalc_face_normals(star, faces=star.faces)
        parts.append(_weigh(_object("rowel", star, trim(0.95)), foot))
    return finish("spurred_boots", parts, 512)


def build_saddlebags():
    """Two leather bags on a yoke across the back, a rolled blanket on top."""
    lea = leather()
    parts = []
    specs, flaps = [], []
    for s in (1, -1):
        x0, x1 = (0.015, 0.205) if s > 0 else (-0.205, -0.015)
        specs.append((x0, x1, 0.165, 0.265, 0.98, 1.2))
        flaps.append((x0 - 0.004, x1 + 0.004, 0.162, 0.272, 1.115, 1.215))
    parts.append(boxes(specs, lea, UPPER, 0.018))
    parts.append(boxes(flaps, leather(0.7), UPPER, 0.012))
    parts.append(boxes([(-0.13, 0.13, 0.158, 0.178, 1.18, 1.38)], lea, UPPER, 0.006))
    for s in (1, -1):
        for x in (0.065, 0.155):
            parts.append(boxes([(s * x - 0.008, s * x + 0.008, 0.268, 0.278, 1.06, 1.17)], accent(0.8), UPPER))
            parts.append(boxes([(s * x - 0.012, s * x + 0.012, 0.274, 0.283, 1.085, 1.107)], trim(0.95), UPPER))
    # The bedroll.
    parts.append(prism((0, 0.235, 1.43), (1, 0, 0), (0, 0, 1), 0.062, 0.42, 10, accent(0.95, 0.03), UPPER))
    for x in (-0.12, 0.12):
        parts.append(prism((x, 0.235, 1.43), (1, 0, 0), (0, 0, 1), 0.066, 0.022, 10, lea, UPPER))
    on = body(["torso"])
    for s in (1, -1):
        st = [(s * 0.1, 0.16, 1.4), (s * 0.105, 0.09, 1.5), (s * 0.105, 0.0, 1.54), (s * 0.1, -0.07, 1.48), (s * 0.105, -0.12, 1.36), (s * 0.13, -0.08, 1.2), (s * 0.15, 0.02, 1.12), (s * 0.12, 0.12, 1.1)]
        parts.append(ribbon(st, 0.032, 0.034, lea, on, 0.005, steps=2, weigh=UPPER)[0])
    return finish("saddlebags", parts)


def _plate(on, s, xs, zs, bulge, base, neck, paint, thick=0.012, flute=0.0):
    """A curved breast or back plate: grid over the chest, neck: how far the collar dips."""
    grid = []
    for i, z in enumerate(zs):
        row = []
        tz = i / (len(zs) - 1)
        for x in xs:
            k = x / max(xs)
            narrow = 1.0 - 0.25 * smoothstep(0.72, 1.0, tz) - 0.04 * smoothstep(0.25, 0.0, tz)
            zz = z - neck * (1 - min(1.0, abs(k) / 0.6) ** 2) * (1.0 if i == len(zs) - 1 else 0.0)
            y = base + bulge * (1 - abs(k) ** 2.6) * (0.75 + 0.25 * math.sin(math.pi * min(1.0, 0.25 + tz * 0.75))) + flute * (1.0 if abs(k) < 0.01 else 0.0)
            row.append(Vector((x * narrow, s * y, zz)))
        grid.append(row)
    return grid, sheet(grid, paint, CHEST, thick, (0, s, 0))


def build_iron_breastplate():
    """Boiler plate, cut and hammered: rivets, dents, leather straps."""
    on = body(["torso"])

    def iron(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.72, 0.03)
        rng = np.random.default_rng(7)
        for _ in range(26):                                                  # scale and rust blotches
            c = np.array([rng.uniform(-0.15, 0.15), rng.uniform(1.1, 1.5)])
            rr = rng.uniform(0.008, 0.03)
            r -= 0.1 * np.exp(-(((x - c[0]) ** 2 + (z - c[1]) ** 2) / rr ** 2)) * (y * rng.choice([-1, 1]) > 0)
        for cx, cz in ((0.052, 1.36), (-0.07, 1.27), (0.02, 1.19)):            # bullets it has stopped
            d = np.hypot(x - cx, z - cz)
            r += (0.22 * (d < 0.011) - 0.2 * near(d, 0.013, 0.003)) * (y < 0)
        r -= 0.14 * (near(np.abs(x), 0.155, 0.003) | near(z, 1.118, 0.003))
        return out(r)
    parts = []
    xs = [-0.178, -0.135, -0.07, 0.0, 0.07, 0.135, 0.178]
    for s, base in ((-1, 0.095), (1, 0.115)):
        grid, ob = _plate(on, s, xs, [1.1, 1.19, 1.3, 1.4, 1.485], 0.088, base, 0.055, iron)
        parts.append(ob)
        for i in range(5):
            for j in (0, 6):
                p = grid[i][j]
                parts.append(disc(p + Vector((0.012 if j == 0 else -0.012, s * 0.001, 0.012 if i == 0 else (-0.012 if i == 4 else 0))), (0, s, 0), 0.0065, 0.005, trim(0.8), CHEST, 6))
    lea = accent(0.75, 0.035)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.095, -0.158, 1.47), (s * 0.1, -0.06, 1.53), (s * 0.105, 0.04, 1.555), (s * 0.095, 0.172, 1.47)], 0.036, 0.0, lea, on, 0.006, snap=False, steps=2, side=(1, 0, 0), weigh=UPPER)[0])
        for z in (1.16, 1.27):
            parts.append(ribbon([(s * 0.16, -0.125, z), (s * 0.192, -0.05, z), (s * 0.194, 0.05, z), (s * 0.16, 0.14, z)], 0.028, 0.0, lea, on, 0.005, snap=False, steps=2, side=(0, 0, 1), weigh=CHEST)[0])
            parts.append(boxes([(s * 0.194 - 0.004, s * 0.194 + 0.004, -0.025, 0.012, z - 0.018, z + 0.018)], trim(0.95), CHEST))
    return finish("iron_breastplate", parts, 512)


# ================================================================= ninjas

def wraps(period=0.03, base=0.8):
    """Cloth wound round a limb: slanting laps."""
    def f(P, n):
        x, y, z = P.T
        r = shade(P, n, base, 0.02)
        arm = np.abs(x) > 0.42
        t = np.where(arm, np.abs(x) + y * 0.35, z + y * 0.35)
        k = (t / period) % 1
        return out(r - 0.3 * (k < 0.09) - 0.08 * k)
    return f


def build_ninja_hood():
    """The cowl: over the head and down on to the shoulders, a band round the brow tied behind."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.02)
        r -= 0.1 * (np.abs(((z + np.abs(x) * 0.5) * 22) % 1 - 0.5) < 0.06)             # folds
        return out(r)
    face = lambda c: c.y < -0.045 and 1.585 < c.z < 1.742 and abs(c.x) < 0.09       # noqa: E731
    fr = lambda c: c.y < -0.01                                                       # noqa: E731
    parts = [shell(["head", "neck"], lambda co, no: 0.0125 + 0.012 * smoothstep(1.73, 1.8, co.z), paint,
                   cuts=[((0, 0, 1.742), (0, 0, 1), fr), ((0, 0, 1.585), (0, 0, 1), fr), ((0, -0.045, 0), (0, 1, 0))], keep=lambda c: not face(c) and c.z > 1.5)]
    n = 16
    rings = []
    for r, ry, z in ((0.084, 0.098, 1.62), (0.1, 0.112, 1.575), (0.118, 0.118, 1.53), (0.15, 0.14, 1.505), (0.172, 0.158, 1.478)):
        rings.append([(math.sin(2 * math.pi * i / n) * r, 0.0 - math.cos(2 * math.pi * i / n) * ry - (0.02 if z > 1.6 else 0.0),
                       z + 0.03 * (1 - math.cos(2 * math.pi * i / n)) / 2 * (0.4 if z < 1.52 else 0.8) - 0.022 * (1 + math.cos(2 * math.pi * i / n)) / 2 + 0.006 * math.cos(5 * i)) for i in range(n)])
    parts.append(tube(rings, paint, lambda p: {"Head": 0.7 * smoothstep(1.53, 1.62, p.z), "Neck": 0.3, "UpperChest": 1.0 - 0.9 * smoothstep(1.49, 1.58, p.z)}))
    band = accent(0.85, 0.015)
    parts.append(tube([ring(n, 0.094, 0.118, -0.043, 1.746), ring(n, 0.0965, 0.121, -0.043, 1.763), ring(n, 0.094, 0.118, -0.043, 1.78)], band, HEAD))
    parts.append(boxes([(-0.016, 0.016, 0.068, 0.092, 1.748, 1.78)], band, HEAD, 0.005))
    for s in (1, -1):
        parts.append(sheet([[(s * 0.004, 0.09, 1.772), (s * 0.024, 0.088, 1.758)], [(s * 0.035, 0.115, 1.7), (s * 0.06, 0.108, 1.697)], [(s * 0.04, 0.122, 1.61), (s * 0.072, 0.118, 1.62)]], band, HEAD, 0.002, (0, 1, 0)))
    return finish("ninja_hood", parts)


def build_ninja_mask():
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.02)
        r -= 0.14 * (np.abs(((z - np.abs(x) * 0.3) * 38) % 1 - 0.5) < 0.09)
        return out(r)
    fr = lambda c: c.y < 0.03         # noqa: E731
    top = 1.683
    parts = [shell(["head", "neck"], 0.0105, paint, cuts=[((0, 0, top), (0, 0, 1), fr), ((0, 0.005, 0), (0, 1, 0))], keep=lambda c: 1.5 < c.z < top and c.y < 0.005)]
    # The turned edge across the nose.
    on = body(["head"])
    pts = [(math.sin(a) * 0.12, -0.04 - math.cos(a) * 0.16, top - 0.004) for a in [math.radians(-74 + 18.5 * k) for k in range(9)]]
    parts.append(ribbon(pts, 0.012, 0.011, cloth(0.9), on, 0.003, steps=1, side=(0, 0, 1), weigh=HEAD)[0])
    return finish("ninja_mask", parts)


def build_war_mask():
    """A lacquered half mask: snarling mouth, tusks, a moustache of dark hair, throat lames."""
    lac = lambda P, n: out(0.82 + 0.16 * (n[2] * 0.5 + 0.5) + noise(len(P), 0.012))      # noqa: E731
    parts = []
    prof = [  # z, half width, front y, side y
        (1.692, 0.088, -0.166, -0.05), (1.668, 0.091, -0.186, -0.05), (1.645, 0.09, -0.176, -0.05), (1.62, 0.083, -0.172, -0.046), (1.592, 0.068, -0.176, -0.05), (1.566, 0.045, -0.158, -0.05)]
    rows = []
    for z, hw, fy, sy in prof:
        row = []
        for k in (-1, -0.75, -0.4, 0, 0.4, 0.75, 1):
            y = sy + (fy - sy) * (1 - abs(k) ** 3.0)
            row.append((hw * k, y, z + (0.016 * abs(k) ** 2 if z > 1.66 else 0.0)))
        rows.append(row)
    parts.append(sheet(rows, lac, HEAD, 0.006))
    parts.append(boxes([(-0.034, 0.034, -0.186, -0.168, 1.612, 1.632)], cloth(0.18, 0.01), HEAD, 0.004))        # the mouth
    parts.append(boxes([(x - 0.005, x + 0.005, -0.189, -0.18, 1.62, 1.633) for x in (-0.024, -0.012, 0.0, 0.012, 0.024)], trim(0.95), HEAD))
    for s in (1, -1):
        parts.append(prism((s * 0.03, -0.189, 1.634), (s * 0.15, -0.1, 1), (0, 1, 0), 0.0055, 0.034, 4, trim(1.0), HEAD, 0.15))
        parts.append(sheet([[(s * 0.006, -0.194, 1.654), (s * 0.03, -0.188, 1.656), (s * 0.062, -0.165, 1.646)], [(s * 0.006, -0.196, 1.644), (s * 0.034, -0.19, 1.64), (s * 0.075, -0.158, 1.618)]], accent(0.5, 0.05), HEAD, 0.004))
        parts.append(ribbon([(s * 0.082, -0.06, 1.66), (s * 0.095, 0.0, 1.69), (s * 0.07, 0.055, 1.71), (0.0, 0.078, 1.715)], 0.012, 0.0, accent(0.8), None, 0.003, snap=False, steps=1, side=(0, 0, 1), weigh=HEAD)[0])
    # Three lames over the throat.
    for i in range(3):
        z = 1.565 - i * 0.022
        r = 0.088 + i * 0.012
        rows = []
        for dz, dr in ((0.012, -0.004), (-0.014, 0.006)):
            rows.append([(math.sin(a) * (r + dr), -0.02 - math.cos(a) * (r + dr) * 1.12, z + dz) for a in [math.radians(-70 + 140 / 6 * k) for k in range(7)]])
        parts.append(sheet(rows, lac, lambda p: {"Head": 0.45, "Neck": 0.55}, 0.004))
    return finish("war_mask", parts)


def _crossed(P, off=0.0):
    """How far a point on the chest is from the wrapped collar's line (left over right)."""
    x, z = P[:, 0], P[:, 2]
    return x, z


def build_ninja_jacket():
    on = body(TORSO)

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.68, 0.022)
        ax = np.abs(x)
        r -= 0.1 * near(ax, 0.2, 0.004)
        r -= 0.05 * (np.abs(((z * 1.0 + ax * 0.2) * 300) % 2 - 1) < 0.3)
        under = (y < 0.0) & (z > 1.24) & (ax < (z - 1.24) * 0.27)                 # the dark undershirt in the V
        return out(np.where(under, shade(P, n, 0.75, 0.02), r), under)

    def loose(co, no):
        return 0.012 + 0.012 * smoothstep(0.17, 0.26, abs(co.x))

    def baggy(co):
        ax = abs(co.x)
        k = 1.0 + 0.3 * smoothstep(0.44, 0.56, ax) * (1 - smoothstep(0.58, 0.64, ax))
        return (co.x, co.y * k, 1.415 + (co.z - 1.415) * k) if ax > 0.44 else co
    parts = [shell(TOP, loose, paint, cuts=[((0, 0, 0.95), (0, 0, 1)), ((0.62, 0, 0), (1, 0, 0)), ((-0.62, 0, 0), (1, 0, 0)), ((0.53, 0, 0), (1, 0, 0)), ((-0.53, 0, 0), (1, 0, 0))],
                   keep=lambda c: c.z > 0.95 and abs(c.x) < 0.62, shape=baggy)]
    parts += skirt(0.965, 0.79, 0.013, 0.03, paint, gaps=((-28, 1.2), (90, 2.0), (270, 2.0)), n=20, rows=3, leg=0.65, top_bones=True)
    edge = trim(0.92, 0.01)
    # The collar bands: the right one goes under, the left one crosses over it to the right hip.
    r_band = [(-0.066, 0.03, 1.545), (-0.072, -0.05, 1.5), (-0.055, -0.13, 1.42), (-0.02, -0.14, 1.3), (0.015, -0.14, 1.22)]
    l_band = [(0.066, 0.03, 1.545), (0.072, -0.05, 1.5), (0.055, -0.13, 1.42), (0.02, -0.14, 1.3), (-0.025, -0.145, 1.17), (-0.085, -0.12, 1.03), (-0.105, -0.12, 0.97)]
    parts.append(ribbon(r_band, 0.036, 0.014, edge, on, 0.006, steps=2)[0])
    parts.append(ribbon(l_band, 0.036, 0.018, edge, on, 0.006, steps=2)[0])
    parts.append(ribbon([(0.068, 0.03, 1.545), (0.05, 0.085, 1.55), (0.0, 0.1, 1.555), (-0.05, 0.085, 1.55), (-0.068, 0.03, 1.545)], 0.032, 0.012, edge, body(["torso", "neck"]), 0.004, steps=2)[0])
    return finish("ninja_jacket", parts, 512)


def build_ninja_pants():
    """Loose to the knee, then bound tight round the shin with wraps (the second colour)."""
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.8, 0.022)
        r -= 0.1 * (np.abs((x * 24 + y * 10) % 1 - 0.5) < 0.05) * (z < 0.85)                     # folds
        k = ((z + y * 0.35) / 0.032) % 1
        low = z < 0.415
        r = np.where(low, shade(P, n, 0.86, 0.015) - 0.3 * (k < 0.1) - 0.08 * k, r)
        return out(r, low)

    def shape(co):
        s = 1.0 if co.x > 0 else -1.0
        cx = s * (0.095 + (0.93 - co.z) * 0.128) if co.z > 0.5 else s * (0.15 + (0.5 - co.z) * 0.084)
        k = 1.0 + 0.3 * smoothstep(0.86, 0.66, co.z) * smoothstep(0.4, 0.47, co.z)
        if k <= 1.001:
            return co
        return (cx + (co.x - cx) * k, co.y * k, co.z - 0.02 * (k - 1) / 0.3)
    cuts = [((0, 0, z), (0, 0, 1)) for z in (0.1, 0.4, 0.43, 0.6, 1.03)]
    return finish("ninja_pants", [shell(LEGS, 0.0095, paint, cuts=cuts, keep=lambda c: 0.1 < c.z < 1.03, shape=shape)], 512)


def build_tabi():
    """Split-toed boots with a soft sole."""
    split = 0.178

    def paint(P, n):
        x, y, z = P.T
        ax = np.abs(x)
        r = shade(P, n, 0.8, 0.02)
        r -= 0.45 * (near(ax, split, 0.0035) & (y < -0.095))
        r -= 0.16 * (near(y, 0.03, 0.002) & (z > 0.05))
        return out(r, z < 0.014)

    def shape(co):
        x, y, z = co
        ax = abs(x)
        if y < -0.1 and z < 0.075 and abs(ax - split) < 0.004:
            y += 0.045
            z = max(z - 0.004, -0.003)
        return (x, y, -0.003 if z < 0.018 else z)
    fr = lambda c: c.y < -0.08        # noqa: E731
    cuts = [((s * (split + d), 0, 0), (1, 0, 0), fr) for s in (1, -1) for d in (0.0, 0.011, -0.011)] + [((0, 0, 0.175), (0, 0, 1))]
    return finish("tabi", [shell(["feet", "shins"], 0.0085, paint, cuts=cuts, keep=lambda c: c.z < 0.175, shape=shape)])


def build_arm_wraps():
    """Forearms bound to the knuckles, a hard plate over the back of the hand; the fingers are free."""
    parts = [shell(["forearms", "hands"], 0.0075, wraps(0.028), cuts=[((s * x, 0, 0), (1, 0, 0)) for s in (1, -1) for x in (0.5, 0.775)],
                   keep=lambda c: 0.5 < abs(c.x) < 0.775 and not (abs(c.x) > 0.7 and c.y < -0.055))]
    hand = lambda q: {("LeftHand" if q.x > 0 else "RightHand"): 1.0}      # noqa: E731
    arm = lambda q: {("LeftLowerArm" if q.x > 0 else "RightLowerArm"): 1.0}      # noqa: E731
    for s in (1, -1):
        parts.append(boxes([(s * 0.748 - 0.035, s * 0.748 + 0.035, -0.042, 0.03, 1.428, 1.438)], accent(0.85, 0.02), hand, 0.004))
        for k in range(3):
            y = -0.026 + 0.026 * k
            parts.append(boxes([(s * 0.585 - 0.06, s * 0.585 + 0.06, y - 0.008, y + 0.008, 1.466 - 0.004 * abs(k - 1), 1.474 - 0.004 * abs(k - 1))], trim(0.8), arm, 0.0,
                               lambda v, s=s: (v.x, v.y, v.z - 0.018 * (abs(v.x) - 0.525) / 0.12)))
    return finish("arm_wraps", parts)


def build_utility_sash():
    """A wide sash, knotted at the left hip, with three pouches and a row of throwing spikes."""
    on = body(["hips", "torso"])

    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.82, 0.02)
        return out(r - 0.16 * (np.abs(((z + x * 0.08) * 62) % 1 - 0.5) < 0.1))
    off = 0.026
    pts = [(math.sin(a) * 0.3, -math.cos(a) * 0.25, 0.995) for a in [2 * math.pi * i / 20 for i in range(20)]]
    band, path = ribbon(pts, 0.082, off, paint, on, 0.006, closed=True, steps=1, side=(0, 0, 1), weigh=lambda p: {"Hips": 0.6, "Spine": 0.4})
    parts = [band]
    w = lambda p: {"Hips": 0.7, "Spine": 0.3}        # noqa: E731

    def at(deg):
        a = math.radians(deg)
        return min(path, key=lambda q: abs((math.atan2(q[0].x, -q[0].y) - a + math.pi) % (2 * math.pi) - math.pi))
    p, no = at(35)
    parts.append(boxes([(p.x - 0.024, p.x + 0.024, p.y - 0.03, p.y - 0.004, 0.975, 1.02)], cloth(0.78), w, 0.008))
    for dx, l in ((0.004, 0.24), (0.034, 0.19)):
        parts.append(sheet([[(p.x + dx - 0.018, p.y - 0.018, 0.985), (p.x + dx + 0.016, p.y - 0.018, 0.985)],
                            [(p.x + dx - 0.02, p.y - 0.03, 0.985 - l * 0.5), (p.x + dx + 0.02, p.y - 0.028, 0.985 - l * 0.5)],
                            [(p.x + dx - 0.022, p.y - 0.034, 0.985 - l), (p.x + dx + 0.024, p.y - 0.032, 0.99 - l)]], cloth(0.88), lambda q: {"Hips": 0.5, "LeftUpperLeg": 0.5} if q.z < 0.95 else {"Hips": 1.0}, 0.003))
    for deg in (100, 250, 285):
        p, no = at(deg)
        t = no.cross(Vector((0, 0, 1))).normalized()

        def turn(v, p=p, no=no, t=t):
            return p + t * v.x + no * v.y + Vector((0, 0, v.z))
        parts.append(boxes([(-0.032, 0.032, 0.006, 0.042, -0.055, 0.045)], accent(0.85), w, 0.006, turn))
        parts.append(boxes([(-0.034, 0.034, 0.005, 0.046, 0.012, 0.048)], accent(0.7), w, 0.005, turn))
    for i, deg in enumerate((-52, -43, -34)):
        p, no = at(deg)
        c = p + no * 0.012
        parts.append(prism(c + Vector((0, 0, -0.035)), (0.0, 0, -1), no, 0.009, 0.075, 4, trim(0.95), w, 0.1, 0.5))
        parts.append(prism(c + Vector((0, 0, 0.028)), (0, 0, 1), no, 0.005, 0.055, 5, accent(0.6), w))
        parts.append(prism(c + Vector((0, 0, 0.062)), no, (0, 0, 1), 0.01, 0.005, 6, trim(0.9), w))
    return finish("utility_sash", parts)


def build_ninja_sword():
    """A straight sword in its scabbard across the back, hilt over the right shoulder, and a cloth bundle."""
    a = math.radians(-33)                       # leaning over the right shoulder (-X)
    c = Vector((-0.02, 0.205, 1.3))
    ax = Vector((math.sin(a), 0, math.cos(a)))
    sd = Vector((math.cos(a), 0, -math.sin(a)))

    def bar(l0, l1, w, d, paint, bev=0.0, taper=1.0):
        return boxes([(-w, w, -d, d, l0, l1)], paint, UPPER, bev, lambda v: c + sd * (v.x * (taper if v.z > (l0 + l1) / 2 else 1.0)) + Vector((0, v.y, 0)) + ax * v.z)

    def hilt(P, n):
        t = (P - np.array(tuple(c))) @ np.array(tuple(ax))
        s = (P - np.array(tuple(c))) @ np.array(tuple(sd))
        u, v = (t / 0.03) % 1 - 0.5, s / 0.034
        gap = np.abs(u) + np.abs(v) < 0.42                                    # diamonds between the wraps
        return out(shade(P, n, 0.86, 0.015) * np.where(gap, 0.55, 1.0), ~gap)
    lac = lambda P, n: out(0.8 + 0.16 * (n[2] * 0.5 + 0.5) + noise(len(P), 0.01))     # noqa: E731
    parts = [bar(-0.42, 0.22, 0.019, 0.0125, lac, 0.005), bar(-0.44, -0.4, 0.021, 0.0145, trim(0.8), 0.003), bar(0.2, 0.222, 0.021, 0.0145, trim(0.8)),
             bar(0.222, 0.23, 0.037, 0.034, trim(0.7), 0.004), bar(0.23, 0.47, 0.016, 0.0125, hilt, 0.004), bar(0.465, 0.485, 0.018, 0.0145, trim(0.75), 0.003)]
    # The cord: over the right shoulder, across the chest, under the left arm; knotted on the scabbard.
    on = body(["torso"])
    cord = [(-0.125, 0.16, 1.44), (-0.118, 0.06, 1.53), (-0.1, -0.06, 1.49), (-0.03, -0.13, 1.36), (0.07, -0.125, 1.22), (0.145, -0.05, 1.12), (0.15, 0.06, 1.1), (0.1, 0.16, 1.12)]
    for d in (0.0, 0.017):
        parts.append(ribbon([(x + d * 0.4, y, z + d) for x, y, z in cord], 0.011, 0.034, accent(0.8), on, 0.006, steps=2, weigh=UPPER)[0])
    parts.append(bar(0.1, 0.135, 0.023, 0.0165, accent(0.75), 0.003))
    parts.append(bar(-0.2, -0.165, 0.023, 0.0165, accent(0.75), 0.003))

    # The bundle, tied up in cloth, low on the back.
    def cloth_b(P, n):
        x, y, z = P.T
        return out(shade(P, n, 0.7, 0.025) - 0.1 * (np.abs(((x + z) * 30) % 1 - 0.5) < 0.05))
    parts.append(boxes([(-0.11, 0.11, 0.165, 0.265, 0.98, 1.12)], cloth_b, UPPER, 0.035))
    parts.append(boxes([(-0.022, 0.022, 0.25, 0.285, 1.035, 1.075)], cloth(0.85), UPPER, 0.01))
    for s in (1, -1):
        parts.append(sheet([[(s * 0.01, 0.275, 1.065), (s * 0.014, 0.275, 1.045)], [(s * 0.065, 0.272, 1.095), (s * 0.075, 0.272, 1.05)]], cloth(0.85), UPPER, 0.004, (0, 1, 0)))
    return finish("ninja_sword", parts)


def build_lacquered_cuirass():
    """Bands of lacquered steel laced with cord, hinged at the sides, a gilt crest."""
    on = body(["torso"])

    def lac(P, n):
        x, y, z = P.T
        r = 0.78 + 0.2 * (n[2] * 0.5 + 0.5) + noise(len(P), 0.012)
        a = np.arctan2(x, -y)
        lace = (np.abs((a * 9.0) % 1 - 0.5) < 0.09) & (np.abs(((z - 1.09) / 0.055) % 1 - 0.0) < 0.42) & (z < 1.36)
        return out(r, lace)
    parts = []
    n = 16
    wt = lambda p: {"Chest": 0.75, "Spine": 0.25} if p.z < 1.2 else {"Chest": 1.0}       # noqa: E731
    # Horizontal bands, each a little proud of the one above.
    zs = [1.09, 1.145, 1.2, 1.255, 1.31]
    for i, z in enumerate(zs):
        rings = []
        for dz, dr in ((0.06, 0.0), (0.004, 0.007), (0.0, 0.002)):
            pts = []
            for k in range(n):
                a = 2 * math.pi * k / n
                rx, ry = 0.177 + 0.005 * i, 0.171 + 0.004 * i
                pts.append((math.sin(a) * (rx + dr), -0.004 - math.cos(a) * (ry + dr), z + dz))
            rings.append(pts)
        parts.append(tube(rings, lac, wt))
    # The chest and back plates above them.
    for s, base in ((-1, 0.158), (1, 0.17)):
        grid, ob = _plate(on, s, [-0.165, -0.12, -0.06, 0.0, 0.06, 0.12, 0.165], [1.36, 1.41, 1.45, 1.49], 0.062, base - 0.036, 0.045, lac, 0.01)
        parts.append(ob)
        rim = [grid[-1][j] + Vector((0, s * 0.002, 0.003)) for j in range(7)]
        parts.append(ribbon(rim, 0.011, 0.0, trim(0.9), None, 0.004, snap=False, steps=1, side=(0, 0, 1), weigh=CHEST)[0])
    # The crest: a gilt disc with a ring.
    y = -0.158 - 0.024
    parts.append(disc((0, y + 0.002, 1.392), (0, -1, 0), 0.03, 0.006, trim(0.95), CHEST, 12))
    parts.append(disc((0, y - 0.003, 1.392), (0, -1, 0), 0.014, 0.004, lac, CHEST, 8))
    cord = accent(0.85)
    for s in (1, -1):
        parts.append(ribbon([(s * 0.1, -0.155, 1.475), (s * 0.105, -0.06, 1.535), (s * 0.11, 0.04, 1.555), (s * 0.1, 0.168, 1.475)], 0.044, 0.0, lac, on, 0.008, snap=False, steps=2, side=(1, 0, 0), weigh=UPPER)[0])
        parts.append(boxes([(s * 0.1 - 0.01, s * 0.1 + 0.01, -0.182, -0.166, 1.455, 1.49)], cord, UPPER, 0.004))
        for d in (0.0, 0.012):
            parts.append(sheet([[(s * 0.1 - 0.005 + d, -0.18, 1.46), (s * 0.1 + 0.004 + d, -0.18, 1.46)], [(s * 0.1 - 0.008 + d * 1.6, -0.186, 1.4), (s * 0.1 + 0.003 + d * 1.6, -0.186, 1.4)]], cord, CHEST, 0.003))
        # Cords tying the side shut.
        for z in (1.12, 1.23, 1.33):
            parts.append(disc((s * 0.186 + s * 0.005 * ((z - 1.09) / 0.055), 0.01, z), (s, 0, 0), 0.011, 0.008, cord, CHEST, 6))
    # The skirt of small plates (kusazuri): five hanging from the bottom band.
    for deg in (-56, -20, 20, 56, 180):
        a = math.radians(deg)
        for i in range(2):
            rows = []
            for dz, dr in ((0.0, 0.0), (-0.052, 0.01)):
                rows.append([(math.sin(a + d) * (0.188 + 0.012 * i + dr), -0.004 - math.cos(a + d) * (0.182 + 0.012 * i + dr), 1.082 - 0.052 * i + dz) for d in (-0.27, 0.0, 0.27)])
            parts.append(sheet(rows, lac, lambda p, a=a: {"Hips": 0.7, "Spine": 0.3}, 0.004, (math.sin(a), -math.cos(a), 0)))
    return finish("lacquered_cuirass", parts, 512)


# id: (builder, skinned?)
ITEMS = {
    # gangsters
    "fedora": (build_fedora, False), "flat_cap": (build_flat_cap, False), "suit_jacket": (build_suit_jacket, True),
    "suit_pants": (build_suit_pants, True), "waistcoat": (build_waistcoat, True), "overcoat": (build_overcoat, True),
    "necktie": (build_necktie, True), "shoulder_holster": (build_shoulder_holster, True), "spats": (build_spats, True),
    "violin_case": (build_violin_case, False), "bulletproof_vest": (build_bulletproof_vest, True),
    # cowboys
    "outlaw_hat": (build_outlaw_hat, False), "western_shirt": (build_western_shirt, True), "leather_vest": (build_leather_vest, True),
    "duster": (build_duster, True), "poncho": (build_poncho, True), "chaps": (build_chaps, True), "gun_belt": (build_gun_belt, True),
    "bandolier": (build_bandolier, True), "neckerchief": (build_neckerchief, True), "spurred_boots": (build_spurred_boots, True),
    "saddlebags": (build_saddlebags, False), "iron_breastplate": (build_iron_breastplate, True),
    # ninjas
    "ninja_hood": (build_ninja_hood, True), "ninja_mask": (build_ninja_mask, True), "war_mask": (build_war_mask, True),
    "ninja_jacket": (build_ninja_jacket, True), "ninja_pants": (build_ninja_pants, True), "tabi": (build_tabi, True),
    "arm_wraps": (build_arm_wraps, True), "utility_sash": (build_utility_sash, True), "ninja_sword": (build_ninja_sword, False),
    "lacquered_cuirass": (build_lacquered_cuirass, True),
}


def run(items, seed0=0):
    """Build the items asked for on the command line (or all of them)."""
    bpy.ops.wm.open_mainfile(filepath=BODY)
    rig = bpy.data.objects["HumanRig"]
    only = sys.argv[3:]
    total = 0
    for i, (item_id, (builder, skinned)) in enumerate(items.items()):
        if only and item_id not in only:
            continue
        _painters.clear()
        _seed[0] = seed0 + 1000 * (i + 1)
        ob = builder()
        if skinned:
            for m in list(ob.modifiers):
                ob.modifiers.remove(m)
            ob.parent = rig
            ob.matrix_parent_inverse.identity()
            ob.modifiers.new("Armature", "ARMATURE").object = rig
            gb.export([ob, rig], item_id, True)
        else:
            ob.vertex_groups.clear()
            gb.export([ob], item_id, False)
        tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
        total += tris
        print(f"{item_id:<18} {'skinned' if skinned else 'rigid  '} {tris:>5} tris")
        bpy.data.objects.remove(ob)
    print(f"{total} tris in all")


if __name__ == "__main__":
    run(ITEMS)
