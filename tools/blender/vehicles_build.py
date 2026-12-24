"""Builds the parked cars: seven bodies from the 1990s, no brands, made like the pickup you
drive (truck_build.py): flat panels, chamfered edges, dark glass, black trim.

Usage:  python3 tools/blender/vehicles_build.py <repo_root>
Writes  assets/vehicles/cars/cars.glb     two meshes a car: "sedan" and, for far off, "sedan_far"
        scripts/levels/vehicle_shapes.gd  each car's size and collision hulls

Game axes, metres: x right, y up, nose toward +z, origin on the ground in the middle.
One material (shaders/vehicle.gdshader) draws everything, so a row of the same car is one
draw call. What a part is made of is in its vertices:
  colour   the part's own colour (sRGB), with the dark of the underside worked in
  uv.x     1 where the car's paint goes (scripts/levels/vehicles.gd picks it), else 0
  uv.y     how much of the sky it shows: glass 1, chrome 0.8, paint 0.3
"""
import math
import os
import sys

import bpy
import bmesh
from mathutils import Vector

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "vehicles", "cars")
TAU = math.tau

# (colour, paint, sky)
PAINT = ("#ffffff", 1.0, 0.30)
SHADE = ("#c9c9c9", 1.0, 0.20)
TRIM = ("#26272a", 0.0, 0.05)
BLACK = ("#0c0c0d", 0.0, 0.0)
GAP = ("#141416", 0.0, 0.0)
GLASS = ("#1d2529", 0.0, 1.0)
CHROME = ("#a3a6ab", 0.0, 0.8)
TYRE = ("#1a1a1b", 0.0, 0.0)
STEEL = ("#8f9296", 0.0, 0.4)
LAMP = ("#dcdcd2", 0.0, 0.5)
AMBER = ("#c97a22", 0.0, 0.2)
RED = ("#8e1f1a", 0.0, 0.2)
WHITE = ("#d8d6cc", 0.0, 0.2)
WOOD = ("#7d5636", 0.0, 0.05)
ASH = ("#c2a273", 0.0, 0.05)


def lerp(a, b, t):
    return a + (b - a) * t


def rgb(h):
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (1, 3, 5))


class Car:
    def __init__(self, hi):
        self.hi = hi
        self.faces = []            # (points, material, smooth normals or None)

    # ---- raw parts
    def quad(self, pts, mat, out, normals=None):
        """A flat piece facing roughly `out`."""
        pts = [Vector(p) for p in pts]
        n = Vector((0, 0, 0))
        for i in range(len(pts)):
            n += pts[i].cross(pts[(i + 1) % len(pts)])
        if n.dot(Vector(out)) < 0:
            pts.reverse()
            if normals:
                normals = normals[::-1]
        self.faces.append((pts, mat, normals))

    def closed(self, verts, faces, mats, skip=()):
        """A closed part: works out which way its faces point."""
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in verts]
        lay = bm.faces.layers.int.new("m")
        for i, f in enumerate(faces):
            try:
                bf = bm.faces.new([vs[k] for k in f])
            except ValueError:
                continue
            bf[lay] = i
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        for f in bm.faces:
            if f[lay] not in skip:
                self.faces.append(([v.co.copy() for v in f.verts], mats[f[lay]] if isinstance(mats, list) else mats, None))
        bm.free()

    def box(self, size, at, mat, ch=0.0, rot=0.0):
        """Chamfered along its edges if ch > 0 (up close only). rot: about y, degrees."""
        w, h, d = (s / 2.0 for s in size)
        self.slab([(-w, -d), (w, -d), (w, d), (-w, d)], -h, h, mat, ch, at, rot)

    def slab(self, poly, y0, y1, mat, ch=0.0, at=(0, 0, 0), rot=0.0):
        """A plan outline [(x, z)...] stood up from y0 to y1, its top and bottom edges chamfered."""
        c = Vector((sum(p[0] for p in poly) / len(poly), sum(p[1] for p in poly) / len(poly)))
        ch = ch if self.hi else 0.0
        ex = max(abs(p[0] - c.x) for p in poly)
        ez = max(abs(p[1] - c.y) for p in poly)

        def ring(y, k):
            return [(c.x + (x - c.x) * (1 - k / max(ex, k * 1.01, 1e-6)), y, c.y + (z - c.y) * (1 - k / max(ez, k * 1.01, 1e-6))) for x, z in poly]
        rings = [ring(y0, 0), ring(y1, 0)] if ch <= 0 else [ring(y0, ch), ring(y0 + ch, 0), ring(y1 - ch, 0), ring(y1, ch)]
        a = math.radians(rot)
        n = len(poly)
        verts = []
        for r in rings:
            for x, y, z in r:
                verts.append((at[0] + x * math.cos(a) + z * math.sin(a), at[1] + y, at[2] - x * math.sin(a) + z * math.cos(a)))
        faces = [list(range(n)), list(range((len(rings) - 1) * n, len(rings) * n))]
        for r in range(len(rings) - 1):
            for i in range(n):
                j = (i + 1) % n
                faces.append([r * n + i, r * n + j, (r + 1) * n + j, (r + 1) * n + i])
        self.closed(verts, faces, mat)

    def both(self, fn):
        for s in (-1, 1):
            fn(s)

    # ---- the body: cross-sections along the car, wheel arches cut out of it
    def body(self, stations, arches, mats, bed=None):
        """stations: [(z, [(x, y) from the bottom's middle round to the top's middle])]."""
        m = len(stations[0][1])
        ring = lambda pts: [(x, y) for x, y in pts] + [(-x, y) for x, y in reversed(pts[1:-1])]      # noqa: E731
        k = 2 * m - 2
        verts, faces, fm = [], [], []
        for z, pts in stations:
            verts += [(x, y, z) for x, y in ring(pts)]
        for s in range(len(stations) - 1):
            for i in range(k):
                j = (i + 1) % k
                strip = i if i < m - 1 else k - 1 - i
                faces.append([s * k + i, s * k + j, (s + 1) * k + j, (s + 1) * k + i])
                fm.append(mats[strip])
        # The ends, in level bands so they can follow the section.
        for s in (0, len(stations) - 1):
            for q in range(m - 1):
                a, b = q, q + 1
                ra, rb = (k - a) % k, (k - b) % k
                f = [s * k + a, s * k + b] + ([s * k + rb] if rb != b else []) + ([s * k + ra] if ra != a else [])
                faces.append(f)
                fm.append(mats[q] if q else mats[1])
        names = []
        for x in fm + [BLACK, TRIM]:
            if x not in names:
                names.append(x)
        ob = self._ob(verts, faces, [names.index(x) for x in fm], names)
        if arches:
            for z, r, y in arches:
                n = 16 if self.hi else 8
                pts = [(r * math.cos(TAU * (i + 0.5) / n), y + r * math.sin(TAU * (i + 0.5) / n)) for i in range(n)]
                for sx in (-1, 1):
                    x0, x1 = sx * 0.55, sx * 1.3
                    v = [(x0, b, z + a) for a, b in pts] + [(x1, b, z + a) for a, b in pts]
                    f = [list(range(n)), list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
                    self._cut(ob, self._ob(v, f, [names.index(BLACK)] * len(f), names))
        if bed:
            (x, y0, z0, z1) = bed
            v = [(sx * x, yy, zz) for yy in (y0, 3.0) for sx, zz in ((-1, z0), (1, z0), (1, z1), (-1, z1))]
            f = [[0, 1, 2, 3], [4, 5, 6, 7]] + [[i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i] for i in range(4)]
            self._cut(ob, self._ob(v, f, [names.index(TRIM)] * 6, names))
        for p in ob.data.polygons:
            self.faces.append(([Vector(ob.data.vertices[i].co) for i in p.vertices], names[p.material_index], None))
        bpy.data.objects.remove(ob)

    @staticmethod
    def _ob(verts, faces, mi, names):
        bm = bmesh.new()
        vs = [bm.verts.new(v) for v in verts]
        for f, i in zip(faces, mi):
            try:
                bm.faces.new([vs[q] for q in f]).material_index = i
            except ValueError:
                pass
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-5)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        me = bpy.data.meshes.new("t")
        bm.to_mesh(me)
        bm.free()
        for n in names:
            me.materials.append(bpy.data.materials.get(str(n)) or bpy.data.materials.new(str(n)))
        ob = bpy.data.objects.new("t", me)
        bpy.context.scene.collection.objects.link(ob)
        return ob

    @staticmethod
    def _cut(ob, tool):
        md = ob.modifiers.new("cut", "BOOLEAN")
        md.operation = "DIFFERENCE"
        md.solver = "EXACT"
        md.object = tool
        dg = bpy.context.evaluated_depsgraph_get()
        me = bpy.data.meshes.new_from_object(ob.evaluated_get(dg))
        ob.modifiers.clear()
        ob.data = me
        bpy.data.objects.remove(tool)

    # ---- pieces laid on a face: glass, lamps, seams
    def plate(self, q, mat, off=0.004, out=None, rim=None):
        """A panel on the quad q (4 corners in order), stood off it; rim: a dark border that wide."""
        q = [Vector(p) for p in q]
        n = (q[1] - q[0]).cross(q[3] - q[0])
        if n.length < 1e-9:
            n = (q[2] - q[1]).cross(q[3] - q[1])
        n.normalize()
        if n.dot(Vector(out)) < 0:
            n = -n
        if rim and self.hi:
            c = sum(q, Vector((0, 0, 0))) / 4.0
            big = [p + (p - c).normalized() * rim for p in q]
            self.quad([p + n * off * 0.5 for p in big], BLACK, n)
        self.quad([p + n * off for p in q], mat, n)

    # ---- wheels
    def wheel(self, x, z, r, w, style):
        sx = 1 if x > 0 else -1
        n = 16 if self.hi else 8
        c = Vector((x, r, z))

        def ring(rad, dx):
            return [c + Vector((sx * dx, rad * math.sin(TAU * i / n), rad * math.cos(TAU * i / n))) for i in range(n)]
        out = Vector((sx, 0, 0))
        prof = [(r * 0.90, -w / 2), (r, -w * 0.36), (r, w * 0.36), (r * 0.90, w / 2), (r * 0.66, w / 2 - 0.004)] if self.hi else [(r, -w / 2), (r, w / 2), (r * 0.66, w / 2)]
        rings = [ring(a, b) for a, b in prof]
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                mid = (a[i] + a[j]) / 2 - c
                self.quad([a[i], a[j], b[j], b[i]], TYRE, Vector((0, mid.y, mid.z)).normalized() + out * 0.6)
        if not self.hi:
            self.quad(ring(r * 0.66, w / 2 - 0.01), STEEL, out)
            return
        rim, rin = ring(r * 0.66, w / 2 - 0.004), ring(r * 0.60, w / 2 - 0.022)
        for i in range(n):
            j = (i + 1) % n
            mid = c - (rim[i] + rim[j]) / 2
            self.quad([rim[i], rim[j], rin[j], rin[i]], CHROME if style != "steel" else STEEL, out + mid)
        self.quad(ring(r * 0.60, w / 2 - 0.022), GAP if style == "spoke" else STEEL, out)
        face = w / 2 - 0.012

        def flat(pts, dx, mat):
            self.quad([c + Vector((sx * dx, b, a)) for a, b in pts], mat, out)
        if style == "spoke":
            for k in range(5):
                a = TAU * k / 5 + 0.3
                u, v = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a)))
                pts = [u * r * 0.10 - v * 0.034, u * r * 0.61 - v * 0.026, u * r * 0.61 + v * 0.026, u * r * 0.10 + v * 0.034]
                flat([(p.x, p.y) for p in pts], face, STEEL)
        else:
            for k in range(8):                                       # slots round a steel wheel or hubcap
                a = TAU * k / 8
                u, v = Vector((math.cos(a), math.sin(a))), Vector((-math.sin(a), math.cos(a)))
                pts = [u * r * 0.40 - v * 0.020, u * r * 0.53 - v * 0.028, u * r * 0.53 + v * 0.028, u * r * 0.40 + v * 0.020]
                flat([(p.x, p.y) for p in pts], w / 2 - 0.019, GAP)
        hub = [(r * 0.20 * math.cos(TAU * i / 8), r * 0.20 * math.sin(TAU * i / 8)) for i in range(8)]
        flat(hub, face + 0.006, CHROME if style == "cap" else STEEL)

    # ---- out
    def finish(self, name):
        V, F, C, U, N = [], [], [], [], []
        for pts, (col, paint, sky), _n in self.faces:
            nn = Vector((0, 0, 0))
            for i in range(len(pts)):
                nn += pts[i].cross(pts[(i + 1) % len(pts)])
            if nn.length < 1e-10:
                continue
            nn.normalize()
            base = rgb(col)
            f = []
            for p in pts:
                f.append(len(V))
                V.append((p.x, -p.z, p.y))
                t = min(1.0, max(0.0, (p.y - 0.12) / 0.55))
                k = lerp(0.52, 1.0, t * t * (3 - 2 * t))           # darker toward the ground
                if nn.y < -0.5:
                    k *= 0.45
                C.append((base[0] * k, base[1] * k, base[2] * k, 1.0))
                U.append((paint, 1.0 - sky))
                N.append((nn.x, -nn.z, nn.y))
            F.append(f)
        me = bpy.data.meshes.new(name)
        me.from_pydata(V, [], F)
        uv = me.uv_layers.new(name="UVMap")
        col = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        for l in me.loops:
            uv.data[l.index].uv = U[l.vertex_index]
            col.data[l.index].color = C[l.vertex_index]
        me.color_attributes.active_color = col
        mt = bpy.data.materials.get("vehicle") or bpy.data.materials.new("vehicle")
        me.materials.append(mt)
        me.normals_split_custom_set([N[l.vertex_index] for l in me.loops])
        ob = bpy.data.objects.new(name, me)
        bpy.context.scene.collection.objects.link(ob)
        me.calc_loop_triangles()
        return ob, len(me.loop_triangles)


# ================================================================ a car from its measurements

def build(name, k, hi):
    """k: the car's measurements (CARS below)."""
    c = Car(hi)
    L, hw, H = k["L"], k["W"] / 2.0, k["H"]
    zf, zr = L / 2.0, -L / 2.0
    yb, ym, belt = k["yb"], k["ym"], k["belt"]
    top = k["top"]                                  # [(z, height, how much of the width)]
    ws = k["shoulder"]                              # how far below the top edge the side ends

    def section(z, yt, f):
        w = hw * f
        ys = yt - ws
        mid = min(ym, ys - 0.05)
        return [(0, yb), (w * 0.84, yb), (w * 0.965, yb + 0.11), (w, mid), (w * 0.985, ys), (w * 0.93, yt), (0, yt + 0.012)]
    stations = [(z, section(z, yt, f)) for z, yt, f in top]
    clad = TRIM if k.get("clad") else PAINT
    ax_f, ax_r, R = k["front"], k["rear"], k["tyre"]
    bed = k.get("bed")
    c.body(stations, [(ax_f, R + 0.055, R), (ax_r, R + 0.055, R)], [BLACK, TRIM if k.get("clad") else SHADE, clad, PAINT, PAINT, PAINT],
           (hw - 0.09, bed["floor"], bed["z0"], bed["z1"]) if bed else None)

    def side_x(y):
        """The side's half width at height y, where it's full width."""
        s = section(0, belt, 1.0)
        for (x0, y0), (x1, y1) in zip(s[1:], s[2:]):
            if y0 <= y <= y1:
                return lerp(x0, x1, (y - y0) / max(y1 - y0, 1e-6))
        return hw
    ys = belt - ws
    levels = [yb + 0.11, min(ym, ys - 0.05), ys]

    def strip(z0, z1, mat, y0=None, y1=None, off=0.0025):
        """A band on both sides from z0 to z1, following the side's facets from y0 to y1."""
        lo, up = y0 or levels[0], y1 or levels[2]
        cuts = [lo] + [y for y in levels if lo + 0.01 < y < up - 0.01] + [up]
        for s in (-1, 1):
            for a, b in zip(cuts, cuts[1:]):
                xa, xb = side_x(a) + off, side_x(b) + off
                c.quad([(s * xa, a, z0), (s * xa, a, z1), (s * xb, b, z1), (s * xb, b, z0)], mat, (s, 0, 0))

    # ---- the cabin: painted, with the glass laid on it.
    g = k["glass"]                                  # back and front of its base, back and front of the roof
    zrb, zfb, zrt, zft = g["base"][0], g["base"][1], g["roof"][0], g["roof"][1]
    wb, wt = hw * g.get("wb", 0.90), hw * g.get("wt", 0.70)
    by = belt - 0.012
    e = 0.045 if hi else 0.0                        # the roof's chamfer
    base = [(-wb, by, zrb), (wb, by, zrb), (wb, by, zfb), (-wb, by, zfb)]
    edge = [(-wt, H - e, zrt), (wt, H - e, zrt), (wt, H - e, zft), (-wt, H - e, zft)]
    if hi:
        lid = [(-wt + 0.07, H, zrt + 0.07), (wt - 0.07, H, zrt + 0.07), (wt - 0.07, H, zft - 0.09), (-wt + 0.07, H, zft - 0.09)]
        c.closed(base + edge + lid, [[0, 1, 2, 3], [8, 9, 10, 11]] + [[r + i, r + (i + 1) % 4, r + 4 + (i + 1) % 4, r + 4 + i] for r in (0, 4) for i in range(4)],
                 PAINT, skip=(0,))
    else:
        c.closed(base + edge, [[0, 1, 2, 3], [4, 5, 6, 7]] + [[i, (i + 1) % 4, 4 + (i + 1) % 4, 4 + i] for i in range(4)], PAINT, skip=(0,))

    def on(q, u, v):
        return Vector(q[0]).lerp(Vector(q[1]), u).lerp(Vector(q[3]).lerp(Vector(q[2]), u), v)
    front, back = [base[3], base[2], edge[2], edge[3]], [base[0], base[1], edge[1], edge[0]]
    c.plate([on(front, u, v) for u, v in ((0.055, 0.03), (0.945, 0.03), (0.925, 0.96), (0.075, 0.96))], GLASS, out=(0, 0.3, 1), rim=0.016)
    v0 = g.get("back_low", 0.06)
    c.plate([on(back, u, v) for u, v in ((0.08, v0), (0.92, v0), (0.90, 0.92), (0.10, 0.92))], GLASS, out=(0, 0.3, -1), rim=0.016)
    for s in (-1, 1):
        for (b0, t0, b1, t1) in g["side"]:          # each window: its back edge and front edge, at the bottom and top
            def pt(zb, zt, v):
                return Vector((s * lerp(wb, wt, v), lerp(by, H - e, v), lerp(zb, zt, v)))
            c.plate([pt(b0, t0, 0.07), pt(b1, t1, 0.07), pt(b1, t1, 0.93), pt(b0, t0, 0.93)], GLASS, out=(s, 0.2, 0), rim=0.012)

    # ---- bumpers: a chunky bar wrapped round each end.
    bm_, bh = (TRIM if k.get("bumper", "trim") == "trim" else (CHROME if k["bumper"] == "chrome" else PAINT)), k.get("bumper_y", (0.34, 0.56))
    for s, z, f in ((1, zf, top[-1][2]), (-1, zr, top[0][2])):
        w0, w1 = hw * f * 0.97, hw * 1.012
        o = z + s * 0.055
        pts = [(-w1, z - s * 0.44), (-w1, z - s * 0.12), (-w0, o), (w0, o), (w1, z - s * 0.12), (w1, z - s * 0.44)]
        c.slab(pts, bh[0], bh[1], bm_, 0.022)
        if hi and bm_ is PAINT:                     # a black strip along a painted one
            my = (bh[0] + bh[1]) / 2 + 0.02
            pts = [(x * 1.004, zz + (s * 0.006 if abs(x) < w1 * 0.99 else 0)) for x, zz in pts]
            c.slab(pts, my - 0.028, my + 0.028, TRIM)
    # ---- the nose: lamps, signals, grille. ny0..ny1: the flat of it.
    ny0, ny1 = k["face"]
    fw = hw * top[-1][2]
    lw = k.get("lamp_w", 0.36)
    zc = top[-2][0]                                 # where the corner ends
    cw = hw * top[-2][2]
    for s in (-1, 1):
        c.box((lw, ny1 - ny0, 0.03), (s * (fw - 0.02 - lw / 2), (ny0 + ny1) / 2, zf + 0.004), LAMP, 0.008)
        if hi:
            c.box((lw - 0.03, 0.010, 0.036), (s * (fw - 0.02 - lw / 2), (ny0 + ny1) / 2, zf + 0.005), STEEL)
        a, b = Vector((s * (fw + 0.004), 0, zf + 0.010)), Vector((s * (cw + 0.006), 0, zc))
        b = a.lerp(b, 0.92)
        c.plate([a + Vector((0, ny0, 0)), b + Vector((0, ny0, 0)), b + Vector((0, ny1, 0)), a + Vector((0, ny1, 0))], AMBER, 0.006, (s, 0, 1))
    gw = 2 * (fw - 0.04 - lw) - 0.03
    c.box((gw, ny1 - ny0, 0.02), (0, (ny0 + ny1) / 2, zf + 0.002), GAP)
    if hi:
        bars = k.get("bars", 3)
        for i in range(bars):
            c.box((gw, 0.011, 0.024), (0, lerp(ny0, ny1, (i + 1) / (bars + 1)), zf + 0.006), CHROME if k.get("chrome", True) else TRIM)
        c.box((gw + 0.02, 0.020, 0.032), (0, ny1 + 0.006, zf + 0.002), CHROME if k.get("chrome", True) else TRIM, 0.004)
        c.box((0.9, 0.060, 0.03), (0, bh[0] + 0.035, zf + 0.045), GAP)
    # ---- the tail: lamps, plate.
    ty0, ty1 = k["tail"]
    rw = hw * top[0][2]
    zc2, cw2 = top[1][0], hw * top[1][2]
    tw = k.get("tail_w", 0.36)
    for s in (-1, 1):
        x0, x1 = s * (rw - tw), s * (rw - 0.005)
        c.box((abs(x1 - x0), ty1 - ty0, 0.03), ((x0 + x1) / 2, (ty0 + ty1) / 2, zr - 0.004), RED, 0.008)
        if hi:
            h3 = (ty1 - ty0) / 3
            if tw > 0.2:
                c.box((0.09, ty1 - ty0 - 0.02, 0.034), (s * (rw - tw + 0.06), (ty0 + ty1) / 2, zr - 0.006), WHITE)
                c.box((tw - 0.13, h3 - 0.01, 0.034), (s * (rw - 0.012 - (tw - 0.13) / 2), ty0 + h3 / 2 + 0.006, zr - 0.006), AMBER)
            else:
                c.box((tw - 0.02, h3, 0.034), (s * (rw - tw / 2), ty0 + h3 * 0.7, zr - 0.006), WHITE)
                c.box((tw - 0.02, h3 * 0.8, 0.034), (s * (rw - tw / 2), ty0 + h3 * 1.7, zr - 0.006), AMBER)
        a, b = Vector((s * (rw + 0.004), 0, zr - 0.010)), Vector((s * (cw2 + 0.006), 0, zc2))
        b = a.lerp(b, 0.85)
        c.plate([a + Vector((0, ty0, 0)), b + Vector((0, ty0, 0)), b + Vector((0, ty1, 0)), a + Vector((0, ty1, 0))], RED, 0.006, (s, 0, -1))
    py = k.get("plate_y", (ty0 + ty1) / 2)
    zp = zr - 0.016 if py > bh[1] else zr - 0.066
    if hi:
        c.box((0.38, 0.19, 0.02), (0, py, zp + 0.012), GAP)
        c.box((0.305, 0.152, 0.012), (0, py, zp), WHITE)
        c.box((0.26, 0.018, 0.014), (0, py + 0.056, zp), ("#3b5f94", 0.0, 0.0))
        for i in range(6):
            c.box((0.024, 0.066, 0.014), (-0.105 + i * 0.042 + (0.012 if i > 2 else -0.006), py - 0.012, zp), ("#2f4468", 0.0, 0.0))
        if k.get("front_plate"):
            c.box((0.305, 0.152, 0.012), (0, (bh[0] + bh[1]) / 2, zf + 0.064), WHITE)
            c.box((0.25, 0.066, 0.014), (0, (bh[0] + bh[1]) / 2 - 0.01, zf + 0.0645), ("#5a6c8c", 0.0, 0.0))
    # ---- wheels.
    tw_ = k.get("tyre_w", 0.20)
    for z in (ax_f, ax_r):
        for s in (-1, 1):
            c.wheel(s * (hw - 0.025 - tw_ / 2), z, R, tw_, k.get("wheel", "steel"))
    if k.get("wood"):                               # planked sides in an ash frame
        for z0, z1 in ((ax_r + R + 0.10, ax_f - R - 0.10), (zr + 0.30, ax_r - R - 0.09)):
            strip(z0, z1, WOOD, levels[0] + 0.07, levels[2] - 0.015)
            for y in (levels[0] + 0.07, levels[2] - 0.04):
                strip(z0, z1, ASH, y, y + 0.028, 0.006)
            for z in (z0, z1 - 0.03):
                strip(z, z + 0.03, ASH, levels[0] + 0.07, levels[2] - 0.015, 0.006)
        strip(ax_r - R - 0.09, ax_r + R + 0.10, WOOD, 2 * R + 0.075, levels[2] - 0.015)
        strip(ax_r - R - 0.09, ax_r + R + 0.10, ASH, levels[2] - 0.04, levels[2] - 0.012, 0.006)
    if not hi:
        return c
    # ---- up close only: door cuts, handles, mirrors, the strip along the side, the rest.
    if k.get("rub", True) and not k.get("wood"):
        y = min(ym, ys - 0.05)
        strip(ax_r + R + 0.09, ax_f - R - 0.09, TRIM, y - 0.028, y + 0.028, 0.010)
    for z in k["doors"]:
        strip(z - 0.004, z + 0.004, GAP, levels[0] + 0.02, belt - 0.02, 0.007 if k.get("wood") else 0.0030)
    strip(k["doors"][0], k["doors"][-1], GAP, levels[0] + 0.014, levels[0] + 0.022, 0.0035)
    for z in k["handles"]:
        y = ys - 0.045
        for s in (-1, 1):
            c.box((0.022, 0.030, 0.15), (s * (side_x(y) + 0.008), y, z), TRIM, 0.005)
    my, mz = belt + 0.075, k.get("mirror_z", zfb - 0.36)
    for s in (-1, 1):
        c.box((0.17, 0.115, 0.075), (s * (hw + 0.045), my, mz), TRIM if k.get("clad") or bm_ is not PAINT else PAINT, 0.018, rot=s * 8)
        c.box((0.14, 0.085, 0.006), (s * (hw + 0.045), my, mz - 0.040), STEEL, rot=s * 8)
    # Bonnet and boot shut lines.
    hood = [(z, yt, f) for z, yt, f in top if z >= zfb - 0.12]
    for s in (-1, 1):
        for (z0, y0, f0), (z1, y1, f1) in zip(hood, hood[1:-1] if len(hood) > 3 else hood[1:]):
            x0, x1 = s * hw * f0 * 0.86, s * hw * f1 * 0.84
            yy = lambda y, x, f: lerp(y + 0.012, y, abs(x) / (hw * f * 0.93)) + 0.003                                # noqa: E731
            c.quad([(x0 - 0.004, yy(y0, x0, f0), z0), (x0 + 0.004, yy(y0, x0, f0), z0), (x1 + 0.004, yy(y1, x1, f1), z1), (x1 - 0.004, yy(y1, x1, f1), z1)], GAP, (0, 1, 0))
    if k.get("boot"):
        for (z, yt, f) in k["boot"]:
            c.box((hw * f * 1.80, 0.006, 0.008), (0, yt + 0.006, z), GAP)
    # Wipers, aerial, exhaust.
    for x in (-0.42, 0.16):
        p0, p1 = on(front, 0.5 + x / (2 * wb), 0.02), on(front, 0.5 + (x + 0.36) / (2 * wb), 0.17)
        d = (p1 - p0).normalized() * 0.010
        n = Vector((0, 0.6, 0.8)) * 0.010
        t = d.cross(n).normalized() * 0.007
        c.quad([p0 + n - t, p1 + n - t, p1 + n + t, p0 + n + t], BLACK, (0, 0.6, 0.8))
    c.box((0.006, 0.40, 0.006), (-hw * 0.90, belt + 0.15, zfb + 0.34), BLACK)
    c.box((0.055, 0.055, 0.16), (-hw * 0.55, yb + 0.02, zr - 0.02), STEEL, 0.010)
    if k.get("rack"):
        for s in (-1, 1):
            c.box((0.028, 0.028, zft - zrt - 0.42), (s * (wt - 0.13), H + 0.045, (zft + zrt) / 2), TRIM, 0.006)
            for z in (zrt + 0.24, zft - 0.24):
                c.box((0.028, 0.045, 0.06), (s * (wt - 0.13), H + 0.018, z), TRIM)
        for z in (zrt + 0.42, zft - 0.42):
            c.box((2 * wt - 0.26, 0.018, 0.035), (0, H + 0.050, z), TRIM)
    if k.get("rail"):                               # a sliding door's track
        strip(k["rail"][0], k["rail"][1], GAP, ys - 0.012, ys + 0.004, 0.004)
    if k.get("spare"):
        y = 0.92
        n = 12
        for x0, r0, x1, r1, m in ((0.0, 0.31, 0.16, 0.31, TYRE), (0.16, 0.31, 0.18, 0.27, TYRE)):
            for i in range(n):
                a0, a1 = TAU * i / n, TAU * (i + 1) / n
                q = [Vector((0.12 + r * math.cos(a), y + r * math.sin(a), zr - 0.01 - x)) for a, r, x in ((a0, r0, x0), (a1, r0, x0), (a1, r1, x1), (a0, r1, x1))]
                c.quad(q, m, (math.cos((a0 + a1) / 2), math.sin((a0 + a1) / 2), -0.5))
        c.quad([(0.12 + 0.27 * math.cos(TAU * i / n), y + 0.27 * math.sin(TAU * i / n), zr - 0.19) for i in range(n)], PAINT, (0, 0, -1))
    if bed:
        c.box((2 * hw * 0.93, 0.030, 0.05), (0, belt + 0.006, bed["z0"] - 0.045), TRIM, 0.008)
        for s in (-1, 1):
            c.box((0.06, 0.026, bed["z1"] - bed["z0"]), (s * (hw * 0.93 - 0.03), belt + 0.006, (bed["z0"] + bed["z1"]) / 2), TRIM, 0.006)
            c.box((0.32, 0.17, 0.86), (s * (hw - 0.25), bed["floor"] + 0.085, ax_r), TRIM, 0.02)
        c.box((0.16, 0.035, 0.014), (0, belt - 0.09, zr - 0.008), GAP)
        for i in range(7):
            c.box((0.045, 0.010, bed["z1"] - bed["z0"] - 0.04), (-0.45 + i * 0.15, bed["floor"] + 0.005, (bed["z0"] + bed["z1"]) / 2), GAP)
    return c


# ================================================================ the seven

_WAGON = dict(
    L=4.78, W=1.78, H=1.47, yb=0.20, ym=0.57, belt=0.93, shoulder=0.075, tyre=0.315, front=1.44, rear=-1.32,
    top=[(-2.39, 0.90, 0.92), (-2.27, 0.93, 0.985), (-1.9, 0.93, 1.0), (1.02, 0.93, 1.0), (1.75, 0.86, 0.995), (2.27, 0.76, 0.97), (2.39, 0.715, 0.88)],
    glass=dict(base=(-2.33, 1.08), roof=(-2.02, 0.24), side=[(-2.16, -1.92, -1.24, -1.16), (-1.15, -1.08, -0.24, -0.24), (-0.15, -0.16, 0.84, 0.16)], back_low=0.05),
    face=(0.585, 0.700), tail=(0.62, 0.88), tail_w=0.17, plate_y=0.73, bumper="chrome", lamp_w=0.40, bars=4, wheel="cap",
    doors=(-1.10, -0.195, 0.88), handles=(-0.95, -0.03), rack=True)

CARS = {
    "sedan": dict(
        L=4.70, W=1.78, H=1.41, yb=0.20, ym=0.57, belt=0.93, shoulder=0.075, tyre=0.31, front=1.42, rear=-1.30,
        top=[(-2.35, 0.86, 0.89), (-2.22, 0.91, 0.975), (-1.62, 0.93, 1.0), (1.02, 0.93, 1.0), (1.72, 0.86, 0.995), (2.22, 0.76, 0.97), (2.35, 0.715, 0.87)],
        glass=dict(base=(-1.66, 1.10), roof=(-0.98, 0.24), side=[(-1.18, -0.86, -0.29, -0.29), (-0.20, -0.20, 0.86, 0.16)]),
        face=(0.585, 0.700), tail=(0.66, 0.83), tail_w=0.42, bumper="paint", lamp_w=0.36, wheel="spoke",
        doors=(-1.14, -0.245, 0.90), handles=(-0.98, -0.08), boot=[(-1.72, 0.93, 1.0)]),
    "hatch": dict(
        L=3.95, W=1.66, H=1.38, yb=0.20, ym=0.56, belt=0.92, shoulder=0.075, tyre=0.29, front=1.24, rear=-1.18, tyre_w=0.175,
        top=[(-1.975, 0.89, 0.90), (-1.86, 0.92, 0.98), (-1.5, 0.92, 1.0), (0.86, 0.92, 1.0), (1.42, 0.85, 0.995), (1.86, 0.76, 0.96), (1.975, 0.71, 0.86)],
        glass=dict(base=(-1.92, 0.94), roof=(-1.36, 0.10), side=[(-1.50, -1.20, -0.42, -0.42), (-0.32, -0.32, 0.72, 0.03)], back_low=0.05),
        face=(0.575, 0.695), tail=(0.62, 0.86), tail_w=0.20, plate_y=0.72, bumper="trim", chrome=False, lamp_w=0.30, bars=2, wheel="steel",
        doors=(-0.37, 0.76), handles=(-0.20,)),
    "wagon": dict(_WAGON, bumper="paint", wheel="spoke", bars=3),
    "woody": dict(_WAGON, wood=True),
    "minivan": dict(
        L=4.70, W=1.86, H=1.73, yb=0.21, ym=0.60, belt=1.02, shoulder=0.08, tyre=0.32, front=1.50, rear=-1.36,
        top=[(-2.35, 0.99, 0.93), (-2.24, 1.02, 0.99), (-1.8, 1.02, 1.0), (1.42, 1.02, 1.0), (1.86, 0.93, 0.99), (2.23, 0.81, 0.965), (2.35, 0.755, 0.87)],
        glass=dict(base=(-2.31, 1.52), roof=(-2.13, 0.60), side=[(-2.18, -2.04, -1.18, -1.14), (-1.08, -1.05, 0.06, 0.06), (0.15, 0.15, 1.27, 0.50)], wb=0.92, wt=0.76),
        face=(0.605, 0.735), tail=(0.66, 0.98), tail_w=0.17, plate_y=0.76, bumper="paint", lamp_w=0.36, bars=2, wheel="cap",
        doors=(-1.08, 0.105, 1.28), handles=(-0.02, 0.26), rail=(-2.10, -1.10), rack=True, mirror_z=1.06),
    "suv": dict(
        L=4.32, W=1.78, H=1.68, yb=0.36, ym=0.70, belt=1.06, shoulder=0.07, tyre=0.365, front=1.30, rear=-1.22, tyre_w=0.235, clad=True,
        top=[(-2.16, 1.04, 0.95), (-2.08, 1.06, 0.995), (-1.7, 1.06, 1.0), (0.86, 1.06, 1.0), (1.5, 1.03, 1.0), (2.08, 0.99, 0.985), (2.16, 0.955, 0.93)],
        glass=dict(base=(-2.12, 0.90), roof=(-1.98, 0.42), side=[(-2.0, -1.90, -1.14, -1.12), (-1.05, -1.03, -0.20, -0.20), (-0.11, -0.11, 0.70, 0.35)], wb=0.92, wt=0.80),
        face=(0.745, 0.905), tail=(0.74, 1.02), tail_w=0.15, plate_y=0.50, bumper="chrome", bumper_y=(0.42, 0.62), lamp_w=0.27, bars=6, wheel="steel",
        doors=(-1.00, -0.155, 0.76), handles=(-0.86, -0.01), rack=True, spare=True, mirror_z=0.60),
    "pickup": dict(
        L=4.78, W=1.74, H=1.60, yb=0.34, ym=0.66, belt=1.00, shoulder=0.07, tyre=0.345, front=1.50, rear=-1.38, tyre_w=0.215,
        top=[(-2.39, 0.985, 0.97), (-2.33, 1.00, 1.0), (-1.0, 1.00, 1.0), (0.80, 1.00, 1.0), (1.6, 0.96, 1.0), (2.29, 0.90, 0.98), (2.39, 0.86, 0.90)],
        glass=dict(base=(-0.62, 0.98), roof=(-0.52, 0.34), side=[(-0.44, -0.40, 0.80, 0.28)], wb=0.92, wt=0.78, back_low=0.10),
        bed=dict(floor=0.62, z0=-2.31, z1=-0.72),
        face=(0.685, 0.825), tail=(0.68, 0.95), tail_w=0.13, plate_y=0.50, bumper="chrome", bumper_y=(0.40, 0.58), lamp_w=0.27, bars=3, wheel="steel",
        doors=(-0.52, 0.84), handles=(-0.36,), mirror_z=0.66),
}


def hulls(k):
    """Convex collision shapes: the body, the cabin; a pickup's bed in pieces."""
    hw, H, belt = k["W"] / 2.0, k["H"], k["belt"]
    g, L = k["glass"], k["L"]
    bed = k.get("bed")
    lo = max(0.16, k["yb"] - 0.02)
    ends = 0.055                                     # the bumpers
    y0, y1 = k.get("bumper_y", (0.34, 0.56))

    def body(z0, z1, cap=None):
        pts = []
        for z, yt, f in k["top"]:
            if z0 - 1e-6 <= z <= z1 + 1e-6:
                yt = min(yt, cap or yt)
                for s in (-1, 1):
                    pts += [(s * hw * f, min(k["ym"], yt), z), (s * hw * f * 0.95, yt, z), (s * hw * f * 0.93, lo, z)]
        return pts
    bump = lambda s, f: [(q * hw * f * 0.97, y, s * (L / 2 + ends)) for q in (-1, 1) for y in (y0, y1)]          # noqa: E731
    wb, wt = hw * g.get("wb", 0.90), hw * g.get("wt", 0.70)
    cabin = [(s * wb, belt - 0.02, z) for s in (-1, 1) for z in g["base"]] + [(s * wt, H - 0.03, z) for s in (-1, 1) for z in g["roof"]] + \
            [(s * (wt - 0.07), H, z) for s in (-1, 1) for z in (g["roof"][0] + 0.07, g["roof"][1] - 0.09)]
    if not bed:
        out = [body(-9, 9) + bump(1, k["top"][-1][2]) + bump(-1, k["top"][0][2]), cabin]
        if k.get("spare"):
            out.append([(0.12 + 0.31 * math.cos(TAU * i / 8), 0.92 + 0.31 * math.sin(TAU * i / 8), z) for i in range(8) for z in (-L / 2, -L / 2 - 0.19)])
        return out
    fl, z0, z1 = bed["floor"], bed["z0"], bed["z1"]
    zr = -L / 2
    out = [[p for p in body(-9, 9, fl)] + bump(1, k["top"][-1][2]) + bump(-1, k["top"][0][2])]
    out.append([(s * hw, y, z) for s in (-1, 1) for y in (fl - 0.05, belt) for z in (z1, z1 + 0.05)] + [p for p in body(0, 9)])
    box = lambda x0, x1, za, zb: [(x, y, z) for x in (x0, x1) for y in (fl - 0.05, belt) for z in (za, zb)]       # noqa: E731
    out += [box(-hw, -hw + 0.09, zr, z1), box(hw - 0.09, hw, zr, z1), box(-hw, hw, zr, z0), cabin]
    out += [[(s * x, y, k["rear"] + z) for x in (hw - 0.09, hw - 0.41) for y in (fl - 0.05, fl + 0.17) for z in (-0.43, 0.43)] for s in (-1, 1)]
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    os.makedirs(OUT, exist_ok=True)
    obs, rows = [], []
    for name, k in CARS.items():
        a, ta = build(name, k, True).finish(name)
        b, tb = build(name, k, False).finish(name + "_far")
        obs += [a, b]
        print("  %-8s %5d tris, far %4d   %.2f x %.2f x %.2f" % (name, ta, tb, k["W"], k["H"], k["L"]))
        rows.append((name, k))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "cars.glb"), export_format="GLB", export_yup=True, export_materials="EXPORT",
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_normals=True, export_tangents=False,
                              export_animations=False, export_skins=False, export_morph=False)
    with open(os.path.join(ROOT, "scripts", "levels", "vehicle_shapes.gd"), "w") as f:
        f.write("class_name VehicleShapes\n## Written by tools/blender/vehicles_build.py: don't edit by hand.\n"
                "## size: width, height, length. hulls: the corners of each convex collision shape.\n\nconst CARS := {\n")
        for name, k in rows:
            f.write('\t"%s": {size = Vector3(%g, %g, %g), hulls = [\n' % (name, k["W"], k["H"], k["L"]))
            for h in hulls(k):
                f.write("\t\t[%s],\n" % ", ".join("Vector3(%g, %g, %g)" % tuple(round(v, 3) for v in p) for p in h))
            f.write("\t]},\n")
        f.write("}\n")


if __name__ == "__main__":
    main()
