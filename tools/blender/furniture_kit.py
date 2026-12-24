"""The modelling kit behind cabin_furniture_build.py: shapes that go into a Piece, and
the finishing that every piece gets.

Pieces are written in the game's axes, in metres: x along the wall the piece stands
against, y up, z out into the room (its back is toward -z), the origin on the floor in
the middle of its footprint. CabinKit (scripts/levels/cabin_kit.gd) places them, gives
the materials their textures by name, and merges them.

How they get their look:
- Every edge is chamfered and shaded with area-weighted normals, so flat faces stay flat
  and the chamfers catch the light.
- UVs are in real sizes (TILE), the grain running along each board, each board
  starting somewhere else in the texture.
- Vertex colour = the part's own tint x baked ambient occlusion, so a few shared
  materials cover everything (paint, satin and metal have no texture at all).
- "contact" is a patch of floor round each piece darkened by what stands on it: the game's
  room lights cast no shadows, and this is what makes things sit on the floor.
- A piece called X__lamp is X's glowing part: a LightFixture you can shoot out.
"""
import math
import random
from contextlib import contextmanager

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
import bmesh
from mathutils import Euler, Matrix, Vector
from mathutils.bvhtree import BVHTree

## Metres one repeat of each texture covers (the others map 0-1, or have no texture).
TILE = {"wood_walnut": 0.9, "wood_oak": 0.9, "wood_pine": 0.9, "leather": 0.5, "weave": 0.24, "plaid_red": 0.34, "plaid_green": 0.42,
        "butcher": 0.7, "granite": 0.6, "stone": 0.8, "bark": 0.5, "pegboard": 0.1016,
        # Parts of the house set whose material is picked per house (HouseFurniture): wood, cabinets, cloth, brick.
        "wood1": 0.9, "wood2": 0.9, "cab": 0.9, "fab": 0.4, "fab2": 0.4, "sheet": 0.4, "brick": 0.8}

## Same table as tools/textures/make_cabin_textures.py: px in the 1024 px "print" atlas.
ATLAS = {
    "map": (0, 0, 512, 384), "lake": (512, 0, 256, 192), "dusk": (768, 0, 256, 192), "pines": (512, 192, 192, 256),
    "clock": (704, 192, 128, 128), "ends": (832, 192, 128, 128), "calendar": (704, 320, 128, 176), "note": (832, 320, 96, 128),
    "ammo": (0, 384, 256, 128), "crate": (256, 384, 256, 128), "locker": (0, 512, 256, 96), "med": (256, 512, 128, 128),
    "screen": (0, 640, 256, 192), "photo1": (384, 512, 128, 96), "photo2": (512, 512, 128, 96), "photo3": (640, 512, 128, 96),
    "dial": (768, 512, 128, 128), "target": (256, 640, 192, 256), "white": (1000, 1000, 24, 24), "paper": (896, 512, 128, 128),
    "topo2": (448, 640, 256, 256), "gauge": (704, 640, 128, 64), "spines": (704, 704, 256, 128), "ops": (0, 832, 256, 160),
}

## The houses' atlas (tools/textures/make_house_textures.py has the same table).
HOUSE_ATLAS = {
    "pic0": (0, 0, 240, 192), "pic1": (240, 0, 240, 192), "pic2": (480, 0, 240, 192), "pic3": (720, 0, 240, 192),
    "pic4": (0, 192, 240, 192), "pic5": (240, 192, 240, 192), "pic6": (480, 192, 240, 192), "pic7": (720, 192, 240, 192),
    "post0": (0, 384, 160, 232), "post1": (160, 384, 160, 232), "post2": (320, 384, 160, 232), "post3": (480, 384, 160, 232), "post4": (640, 384, 160, 232), "post5": (800, 384, 160, 232),
    "draw0": (0, 616, 128, 100), "draw1": (128, 616, 128, 100), "list": (256, 616, 80, 100), "magnet": (336, 616, 100, 100), "cereal0": (436, 616, 90, 128), "cereal1": (526, 616, 90, 128),
    "soap": (616, 616, 90, 128), "clockd": (706, 616, 128, 128), "sheetm": (834, 616, 128, 100), "plate": (834, 716, 128, 64), "mag0": (0, 716, 96, 128), "mag1": (96, 716, 96, 128),
    "vhs": (192, 744, 256, 96), "gauge2": (448, 744, 160, 64), "burner": (608, 744, 96, 96), "keysd": (0, 850, 512, 60), "label": (704, 780, 128, 64), "swatch": (960, 0, 64, 64), "gbook": (832, 780, 128, 96),
}

TAU = math.tau


def hx(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255.0 for i in (0, 2, 4))


def tint(c):
    if c is None:
        return (1.0, 1.0, 1.0)
    return hx(c) if isinstance(c, str) else ((c, c, c) if isinstance(c, (int, float)) else c)


# Colours used all over.
IRON, STEEL, BRASS, CHROME = "#2b2a2a", "#8f9296", "#b08d4a", "#c9ccd0"
BLACK, CREAM, OLIVE = "#1b1b1d", "#e6dcc4", "#4d5338"
GREEN = "#43553f"                 # the kitchen's cabinets


class Piece:
    """One piece of furniture: parts are added to flat lists, finished by finish()."""

    def __init__(self, name, floor=True, wall=False, contact=True, ao=0.55, depth=None):
        self.name, self.floor, self.wall, self.contact, self.ao_reach, self.depth = name, floor, wall, contact, ao, depth
        self.V, self.F, self.M, self.UV, self.C, self.S = [], [], [], [], [], []
        self.solids = []
        self.cores = []                              # boxes that hide whatever's inside them
        self.mx = [Matrix.Identity(4)]
        self.r = random.Random(name)

    # ---------------------------------------------------------- placing

    @contextmanager
    def at(self, pos=(0, 0, 0), rot=(0, 0, 0), scale=1.0):
        m = Matrix.Translation(Vector(pos)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4() @ Matrix.Scale(scale, 4)
        self.mx.append(self.mx[-1] @ m)
        yield self
        self.mx.pop()

    def solid(self, size, at, mat="wood", rot_y=0.0):
        self.solids.append((tuple(round(v, 3) for v in size), tuple(round(v, 3) for v in at), mat, rot_y))

    def core(self, size, at):
        """Faces wholly inside this box are dropped by finish(): it's solid."""
        self.cores.append((Vector(at) - Vector(size) / 2, Vector(at) + Vector(size) / 2))

    def _prune(self):
        """Drop faces nobody can see: on the floor, flat on the wall, buried in a core."""
        back = min(v.z for v in self.V) if self.V else 0.0
        keep = []
        for k, f in enumerate(self.F):
            vs = [self.V[i] for i in f]
            if self.floor and all(v.y < 0.0015 for v in vs):
                continue
            if self.wall and self.floor and all(v.z < back + 0.0015 for v in vs):
                continue
            if any(all(a.x < v.x < b.x and a.y < v.y < b.y and a.z < v.z < b.z for v in vs) for a, b in self.cores):
                continue
            keep.append(k)
        for name in ("F", "M", "UV", "C", "S"):
            old = getattr(self, name)
            setattr(self, name, [old[k] for k in keep])
        used = sorted({i for f in self.F for i in f})
        new = {i: n for n, i in enumerate(used)}
        self.V = [self.V[i] for i in used]
        self.F = [[new[i] for i in f] for f in self.F]

    def emit(self, bm, mat, col, at=(0, 0, 0), rot=(0, 0, 0), grain=None, sharp=50.0, uv=None, vary=0.07):
        """Take a bmesh in the part's own space: UVs from there, then place it."""
        bm.normal_update()
        m = self.mx[-1] @ Matrix.Translation(Vector(at)) @ Euler([math.radians(a) for a in rot], "XYZ").to_matrix().to_4x4()
        c = tint(col)
        if vary and mat not in ("print", "hprint", "glow"):
            k = 1.0 + self.r.uniform(-vary, vary)
            c = tuple(min(1.0, v * k) for v in c)
        tile = TILE.get(mat, 1.0)
        ou, ov = self.r.random() * 7.0, self.r.random() * 7.0
        if grain is None:
            ext = [max(abs(v.co[i]) for v in bm.verts) if bm.verts else 0 for i in range(3)]
            grain = max(range(3), key=lambda i: ext[i])
        base = len(self.V)
        bm.verts.index_update()
        co = [v.co.copy() for v in bm.verts]
        self.V.extend(m @ v for v in co)
        for f in bm.faces:
            idx = [v.index for v in f.verts]
            self.F.append([base + i for i in idx])
            self.M.append(mat)
            self.C.append(c)
            self.S.append(sharp)
            if uv:
                self.UV.append([uv(co[i], f.normal) for i in idx])
            else:
                n = f.normal
                ax = max(range(3), key=lambda i: abs(n[i]))
                rest = [i for i in range(3) if i != ax]
                u, v = (grain, [i for i in rest if i != grain][0]) if grain in rest else (rest[0], rest[1])
                self.UV.append([(co[i][u] / tile + ou, co[i][v] / tile + ov) for i in idx])
        bm.free()

    # ---------------------------------------------------------- shapes

    def box(self, size, at, mat, col=None, bev=0.004, rot=(0, 0, 0), seg=1, grain=None, cut=0.42, skip="", taper=None, **kw):
        """A chamfered box, cut into a grid where it's big (so the occlusion has somewhere to go).
        skip: faces left out ("-y" the underside...). taper: (x, z) scale of the top."""
        sx, sy, sz = size
        bm = bmesh.new()
        n = [max(1, int(math.ceil(s / cut))) if cut else 1 for s in size]
        pts = {}

        def vert(i, j, k):
            key = (i, j, k)
            if key not in pts:
                pts[key] = bm.verts.new(((i / n[0] - 0.5) * sx, (j / n[1] - 0.5) * sy, (k / n[2] - 0.5) * sz))
            return pts[key]
        for k in (0, n[2]):
            for i in range(n[0]):
                for j in range(n[1]):
                    q = [vert(i, j, k), vert(i + 1, j, k), vert(i + 1, j + 1, k), vert(i, j + 1, k)]
                    bm.faces.new(q if k else q[::-1])
        for i in (0, n[0]):
            for j in range(n[1]):
                for k in range(n[2]):
                    q = [vert(i, j, k), vert(i, j + 1, k), vert(i, j + 1, k + 1), vert(i, j, k + 1)]
                    bm.faces.new(q if i else q[::-1])
        for j in (0, n[1]):
            for i in range(n[0]):
                for k in range(n[2]):
                    q = [vert(i, j, k), vert(i, j, k + 1), vert(i + 1, j, k + 1), vert(i + 1, j, k)]
                    bm.faces.new(q if j else q[::-1])
        bm.normal_update()
        if bev > 0:
            bev = min(bev, 0.45 * min(size))
            edges = [e for e in bm.edges if e.calc_face_angle(0.0) > 1.0]
            bmesh.ops.bevel(bm, geom=edges, offset=bev, offset_type="OFFSET", segments=seg, profile=0.5, affect="EDGES", clamp_overlap=True)
        if skip:
            bm.normal_update()
            dead = []
            for f in bm.faces:
                for s in skip.split():
                    ax = "xyz".index(s[1])
                    if f.normal[ax] * (1 if s[0] == "+" else -1) > 0.95:
                        dead.append(f)
                        break
            bmesh.ops.delete(bm, geom=dead, context="FACES")
        if taper:
            for v in bm.verts:
                t = v.co.y / sy + 0.5
                v.co.x *= 1 + (taper[0] - 1) * t
                v.co.z *= 1 + (taper[1] - 1) * t
        self.emit(bm, mat, col, at, rot, grain, **kw)

    def beam(self, a, b, w, t, mat, col=None, bev=0.004, roll=0.0, **kw):
        """A board from a to b, w wide and t thick."""
        a, b = Vector(a), Vector(b)
        d = b - a
        up = Vector((0, 1, 0)) if abs(d.normalized().y) < 0.95 else Vector((0, 0, 1))
        x = d.normalized()
        z = x.cross(up).normalized()
        y = z.cross(x)
        m = Matrix((x, y, z)).transposed() @ Matrix.Rotation(math.radians(roll), 3, "X")
        self.mx.append(self.mx[-1] @ Matrix.Translation((a + b) / 2) @ m.to_4x4())
        self.box((d.length, w, t), (0, 0, 0), mat, col, bev, grain=0, **kw)
        self.mx.pop()

    def lathe(self, prof, at, mat, col=None, n=14, rot=(0, 0, 0), sharp=40.0, squash=1.0, **kw):
        """A turned shape: (radius, height) from the bottom up."""
        bm = bmesh.new()
        rings = []
        for (r, y) in prof:
            if r < 1e-4:
                rings.append([bm.verts.new((0, y, 0))])
            else:
                rings.append([bm.verts.new((r * math.cos(TAU * i / n), y, r * squash * math.sin(TAU * i / n))) for i in range(n)])
        for a, b in zip(rings, rings[1:]):
            for i in range(n):
                j = (i + 1) % n
                if len(a) == 1 and len(b) == 1:
                    continue
                if len(a) == 1:
                    bm.faces.new((a[0], b[i], b[j]))
                elif len(b) == 1:
                    bm.faces.new((a[i], b[0], a[j]))
                else:
                    bm.faces.new((a[i], b[i], b[j], a[j]))
        tile = TILE.get(mat, 1.0)
        rm = max(r for r, _ in prof)
        ou = self.r.random() * 5

        def uv(c, nrm):
            if abs(nrm.y) > 0.8:
                return (c.x / tile + ou, c.z / tile)
            a = (math.atan2(c.z, c.x) / TAU) % 1.0
            am = (math.atan2(nrm.z, nrm.x) / TAU) % 1.0
            if a - am > 0.5:
                a -= 1
            elif am - a > 0.5:
                a += 1
            return (c.y / tile + ou, a * TAU * rm / tile)
        self.emit(bm, mat, col, at, rot, sharp=sharp, uv=uv, **kw)

    def cyl(self, r, h, at, mat, col=None, n=12, bev=0.004, r2=None, rot=(0, 0, 0), ends=None, **kw):
        """A cylinder centred on `at` (y axis unless turned). ends: an atlas picture for its two ends (sawn logs)."""
        r2 = r if r2 is None else r2
        b = min(bev, r * 0.4, h * 0.4)
        prof = [(r, -h / 2), (r2, h / 2)] if b <= 0 else [(r - b, -h / 2), (r, -h / 2 + b), (r2, h / 2 - b), (r2 - b, h / 2)]
        if not ends:
            prof = [(0, -h / 2)] + prof + [(0, h / 2)]
        self.lathe(prof, at, mat, col, n, rot, **kw)
        if ends:
            x, y, w, hh = ATLAS[ends]
            for s in (-1, 1):
                bm = bmesh.new()
                rr = (r if s < 0 else r2) - max(b, 0)
                vs = [bm.verts.new((rr * math.cos(TAU * i / n), s * h / 2, rr * math.sin(TAU * i / n))) for i in range(n)]
                bm.faces.new(vs if s < 0 else vs[::-1])
                a0 = self.r.random() * TAU

                def uv(c, _n, rr=rr, a0=a0):
                    cx, cz = c.x * math.cos(a0) - c.z * math.sin(a0), c.x * math.sin(a0) + c.z * math.cos(a0)
                    return ((x + w * (0.5 + 0.48 * cx / rr)) / 1024.0, 1.0 - (y + hh * (0.5 + 0.48 * cz / rr)) / 1024.0)
                self.emit(bm, "print", 0.92, at, rot, uv=uv)

    def tube(self, pts, r, mat, col=None, n=8, smooth=0, closed=False, cap=True, **kw):
        """A round bar along points; r a radius or one per point; smooth: Catmull-Rom steps between points."""
        P = [Vector(p) for p in pts]
        R = list(r) if isinstance(r, (list, tuple)) else [r] * len(P)
        if smooth:
            Q, S = [], []
            m = len(P)
            for i in range(m if closed else m - 1):
                p0, p1, p2, p3 = (P[(i - 1) % m], P[i], P[(i + 1) % m], P[(i + 2) % m]) if closed else (P[max(i - 1, 0)], P[i], P[i + 1], P[min(i + 2, m - 1)])
                for k in range(smooth):
                    t = k / smooth
                    Q.append(0.5 * ((2 * p1) + (p2 - p0) * t + (2 * p0 - 5 * p1 + 4 * p2 - p3) * t * t + (3 * p1 - p0 - 3 * p2 + p3) * t ** 3))
                    S.append(R[i] + (R[(i + 1) % m] - R[i]) * t)
            if not closed:
                Q.append(P[-1])
                S.append(R[-1])
            P, R = Q, S
        bm = bmesh.new()
        m = len(P)
        prev = None
        rings, lens, run = [], [], 0.0
        for i in range(m):
            a = P[(i - 1) % m] if (closed or i > 0) else P[i]
            b = P[(i + 1) % m] if (closed or i < m - 1) else P[i]
            d = (b - a).normalized()
            if prev is None:
                ref = Vector((0, 1, 0)) if abs(d.y) < 0.9 else Vector((1, 0, 0))
                u = d.cross(ref).normalized()
            else:
                u = (prev - d * prev.dot(d)).normalized()
            prev = u
            v = d.cross(u)
            rings.append([bm.verts.new(P[i] + (u * math.cos(TAU * k / n) + v * math.sin(TAU * k / n)) * R[i]) for k in range(n)])
            if i:
                run += (P[i] - P[i - 1]).length
            lens.append(run)
        pairs = list(zip(range(m - 1), range(1, m))) + ([(m - 1, 0)] if closed else [])
        for a, b in pairs:
            for k in range(n):
                j = (k + 1) % n
                bm.faces.new((rings[a][k], rings[a][j], rings[b][j], rings[b][k]))
        if cap and not closed:
            bm.faces.new(rings[0][::-1])
            bm.faces.new(rings[-1])
        self.emit(bm, mat, col, sharp=60.0, **kw)

    def puff(self, size, at, mat, col=None, r=0.05, crown=0.02, rot=(0, 0, 0), seg=2, div=3, uv=None, sag=0.0, **kw):
        """A cushion: a rounded box whose faces swell by `crown`; sag: its top dips in the middle."""
        h = [s / 2 for s in size]
        r = min(r, 0.98 * min(h))
        lines = []
        for a in range(3):
            inner = h[a] - r
            c = [-h[a] + r * (1 - math.cos(math.pi / 2 * k / seg)) for k in range(seg)]
            m = max(1, min(div, int(round(2 * inner / 0.12)) or 1))
            c += [-inner + 2 * inner * k / m for k in range(m + 1)]
            c += [h[a] - r * (1 - math.cos(math.pi / 2 * (seg - 1 - k) / seg)) for k in range(seg)]
            lines.append(c)
        bm = bmesh.new()
        pts = {}

        def vert(i, j, k):
            key = (i, j, k)
            if key not in pts:
                p = Vector((lines[0][i], lines[1][j], lines[2][k]))
                q = Vector([max(-(h[a] - r), min(h[a] - r, p[a])) for a in range(3)])
                d = p - q
                if d.length > 1e-6:
                    p = q + d.normalized() * r
                u = [p[a] / h[a] for a in range(3)]
                for a in range(3):
                    b, c = [x for x in range(3) if x != a]
                    p[a] += math.copysign(crown, u[a]) * abs(u[a]) ** 3 * max(0.0, 1 - u[b] ** 2) * max(0.0, 1 - u[c] ** 2)
                if sag and u[1] > 0:
                    p.y -= sag * u[1] * max(0, 1 - u[0] ** 2) * max(0, 1 - u[2] ** 2)
                pts[key] = bm.verts.new(p)
            return pts[key]
        N = [len(x) - 1 for x in lines]
        for k in (0, N[2]):
            for i in range(N[0]):
                for j in range(N[1]):
                    q = [vert(i, j, k), vert(i + 1, j, k), vert(i + 1, j + 1, k), vert(i, j + 1, k)]
                    bm.faces.new(q if k else q[::-1])
        for i in (0, N[0]):
            for j in range(N[1]):
                for k in range(N[2]):
                    q = [vert(i, j, k), vert(i, j + 1, k), vert(i, j + 1, k + 1), vert(i, j, k + 1)]
                    bm.faces.new(q if i else q[::-1])
        for j in (0, N[1]):
            for i in range(N[0]):
                for k in range(N[2]):
                    q = [vert(i, j, k), vert(i, j, k + 1), vert(i + 1, j, k + 1), vert(i + 1, j, k)]
                    bm.faces.new(q if j else q[::-1])
        self.emit(bm, mat, col, at, rot, grain=0, sharp=180.0, uv=uv, **kw)

    def prism(self, pts, t, at, mat, col=None, bev=0.004, rot=(0, 0, 0), **kw):
        """An outline in x-y (anticlockwise), t thick along z, centred on `at`."""
        bm = bmesh.new()
        a = [bm.verts.new((x, y, -t / 2)) for x, y in pts]
        b = [bm.verts.new((x, y, t / 2)) for x, y in pts]
        bm.faces.new(a[::-1])
        bm.faces.new(b)
        n = len(pts)
        for i in range(n):
            j = (i + 1) % n
            bm.faces.new((a[i], a[j], b[j], b[i]))
        bm.normal_update()
        if bev > 0:
            rim = [e for e in bm.edges if e.calc_face_angle(0.0) > 0.6]
            bmesh.ops.bevel(bm, geom=rim, offset=min(bev, t * 0.45), offset_type="OFFSET", segments=1, profile=0.5, affect="EDGES", clamp_overlap=True)
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        self.emit(bm, mat, col, at, rot, **kw)

    def frustum(self, a, b, mat, col=None, **kw):
        """A solid between two level rectangles: each (x0, x1, z0, z1, y), a below b."""
        bm = bmesh.new()
        v = [[bm.verts.new(c) for c in ((x0, y, z0), (x0, y, z1), (x1, y, z1), (x1, y, z0))] for x0, x1, z0, z1, y in (a, b)]
        bm.faces.new(v[0][::-1])
        bm.faces.new(v[1])
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((v[0][i], v[0][j], v[1][j], v[1][i]))
        self.emit(bm, mat, col, sharp=20.0, **kw)

    def ball(self, r, at, mat, col=None, n=10, m=6, sy=1.0, **kw):
        self.lathe([(r * math.sin(math.pi * k / m), -r * sy * math.cos(math.pi * k / m)) for k in range(m + 1)], at, mat, col, n, sharp=180.0, **kw)

    def pic(self, name, w, h, at, rot=(0, 0, 0), mat="print", col=None, flip=False):
        """A flat picture out of the atlas, facing +z (or one whole texture if mat isn't "print")."""
        bm = bmesh.new()
        vs = [bm.verts.new(c) for c in [(-w / 2, -h / 2, 0), (w / 2, -h / 2, 0), (w / 2, h / 2, 0), (-w / 2, h / 2, 0)]]
        bm.faces.new(vs)
        if name in HOUSE_ATLAS:
            mat = "hprint"
        x, y, aw, ah = (HOUSE_ATLAS.get(name) or ATLAS[name]) if name else (0, 0, 1024, 1024)

        def uv(c, _n):
            u, v = c.x / w + 0.5, 0.5 - c.y / h
            return ((x + 1 + (aw - 2) * u) / 1024.0, 1.0 - (y + 1 + (ah - 2) * v) / 1024.0)
        self.emit(bm, mat, col, at, rot, uv=uv)

    # ---------------------------------------------------------- finish

    def finish(self):
        """Area-weighted normals, the occlusion, the contact patch; then a Blender object."""
        self._prune()
        V, F = self.V, self.F
        fn, fa, fc = [], [], []
        for f in F:
            n = Vector((0, 0, 0))
            for i in range(len(f)):
                a, b = V[f[i]], V[f[(i + 1) % len(f)]]
                n += a.cross(b)
            fa.append(n.length / 2)
            fn.append(n.normalized() if n.length > 1e-12 else Vector((0, 1, 0)))
            fc.append(sum((V[i] for i in f), Vector((0, 0, 0))) / len(f))
        near = [[] for _ in V]
        for k, f in enumerate(F):
            for i in f:
                near[i].append(k)
        loops = []                                   # per face, per corner: normal
        for k, f in enumerate(F):
            c = math.cos(math.radians(self.S[k])) if self.S[k] < 180 else -2.0
            out = []
            for i in f:
                n = Vector((0, 0, 0))
                for q in near[i]:
                    if fn[q].dot(fn[k]) >= c - 1e-6:
                        n += fn[q] * fa[q]
                out.append(n.normalized() if n.length > 1e-12 else fn[k])
            loops.append(out)
        # Occlusion: rays from every distinct corner, against the piece, the floor and its wall.
        verts, polys = list(V), [list(f) for k, f in enumerate(F) if self.M[k] != "glass"]
        lo = Vector([min(v[a] for v in V) for a in range(3)])
        hi = Vector([max(v[a] for v in V) for a in range(3)])
        solid = BVHTree.FromPolygons(verts, polys) if polys else None

        def plane(*c):
            b = len(verts)
            verts.extend(Vector(p) for p in c)
            polys.append([b, b + 1, b + 2, b + 3])
        if self.floor:
            plane((-9, 0, -9), (-9, 0, 9), (9, 0, 9), (9, 0, -9))
        if self.wall:
            z = lo.z - 0.001
            plane((-9, -9, z), (9, -9, z), (9, 9, z), (-9, 9, z))
        tree = BVHTree.FromPolygons(verts, polys) if polys else None
        dirs = []
        N = 40
        for i in range(N):                           # cosine-weighted, golden angle
            r = math.sqrt((i + 0.5) / N)
            a = i * 2.399963
            dirs.append((r * math.cos(a), r * math.sin(a), math.sqrt(max(0.0, 1 - r * r))))
        reach = self.ao_reach
        cache = {}
        groups = {}
        for k, f in enumerate(F):
            for i, n in zip(f, loops[k]):
                key = (i, round(n.x, 2), round(n.y, 2), round(n.z, 2))
                groups.setdefault(key, [n, []])[1].append(k)
        for key, (n, faces) in groups.items():
            c = sum((fc[k] for k in faces), Vector((0, 0, 0))) / len(faces)
            v = V[key[0]]
            d = c - v
            p = v + d * min(0.12, 0.012 / max(d.length, 1e-6)) + n * 0.003
            t = n.orthogonal().normalized()
            b = n.cross(t)
            hit, inside = 0.0, 0
            for (x, y, z) in dirs:
                way = t * x + b * y + n * z
                h = tree.ray_cast(p, way, reach) if tree else (None,)
                if h[0] is not None:
                    hit += (1.0 - h[3] / reach) ** 1.2
                    inside += h[1].dot(way) > 0.0
            # A corner inside another part (a panel's, under its trim) sees only backs: it's
            # black, and would smear that over the whole panel. It borrows its face's others.
            cache[key] = None if inside > N * 0.3 else max(0.0, 1.0 - 0.95 * hit / N)
        lent = {}
        for k, f in enumerate(F):
            ring = [((i, round(n.x, 2), round(n.y, 2), round(n.z, 2)), n.dot(fn[k])) for i, n in zip(f, loops[k])]
            got = [cache[c] for c, face_on in ring if cache[c] is not None and face_on > 0.9]
            for c, face_on in ring:
                if cache[c] is None and got and face_on > 0.9:
                    lent.setdefault(c, []).append(sum(got) / len(got))
        for c, v in lent.items():
            cache[c] = sum(v) / len(v)
        for c in cache:
            if cache[c] is None:
                cache[c] = 0.8
        cols = []
        for k, f in enumerate(F):
            row = []
            for i, n in zip(f, loops[k]):
                ao = cache[(i, round(n.x, 2), round(n.y, 2), round(n.z, 2))]
                ao = 1.0 if self.M[k] == "glow" else ao ** 0.75
                row.append(tuple(c * ao for c in self.C[k]) + (1.0,))
            cols.append(row)
        M = list(self.M)
        UV = list(self.UV)
        F = [list(f) for f in F]
        # The contact patch: how much of the sky above the floor the piece takes away.
        if self.contact and solid:
            low = [v for v in V if v.y < 0.6]
            if low:
                pad, step = 0.26, 0.085
                x0, x1 = min(v.x for v in low) - pad, max(v.x for v in low) + pad
                z0, z1 = min(v.z for v in low) - pad, max(v.z for v in low) + pad
                if self.wall:
                    z0 = lo.z + 0.002
                nx, nz = max(2, int((x1 - x0) / step)), max(2, int((z1 - z0) / step))
                grid = {}
                for i in range(nx + 1):
                    for j in range(nz + 1):
                        p = Vector((x0 + (x1 - x0) * i / nx, 0.002, z0 + (z1 - z0) * j / nz))
                        hit = 0.0
                        for (x, y, z) in dirs:
                            h = solid.ray_cast(p, Vector((x, z, y)), 0.75)
                            if h[0] is not None:
                                hit += (1.0 - h[3] / 0.75) ** 0.8
                        edge = min(i, nx - i, nz - j, 99 if self.wall else j)
                        grid[(i, j)] = (p, 0.0 if edge == 0 else min(1.0, hit / N * 1.15))
                ids = {}

                def vid(q):
                    if q not in ids:
                        ids[q] = len(V)
                        V.append(Vector((grid[q][0].x, 0.0, grid[q][0].z)))
                    return ids[q]
                up = Vector((0, 1, 0))
                for i in range(nx):
                    for j in range(nz):
                        q = [(i, j), (i, j + 1), (i + 1, j + 1), (i + 1, j)]
                        a = [grid[c][1] for c in q]
                        if max(a) < 0.03:
                            continue
                        F.append([vid(c) for c in q])
                        M.append("contact")
                        UV.append([(0, 0)] * 4)
                        loops.append([up] * 4)
                        cols.append([(v, v, v, 1.0) for v in a])
        me = bpy.data.meshes.new(self.name)
        # Game axes to Blender's (z up, -y toward the viewer): the exporter turns them back.
        me.from_pydata([(v.x, -v.z, v.y) for v in V], [], F)
        names = sorted(set(M))
        for nm in names:
            me.materials.append(material(nm))
        slot = {nm: i for i, nm in enumerate(names)}
        uvl = me.uv_layers.new(name="UVMap")
        cl = me.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
        normals = []
        for p in me.polygons:
            k = p.index
            p.material_index = slot[M[k]]
            p.use_smooth = True
            for c, li in enumerate(p.loop_indices):
                uvl.data[li].uv = UV[k][c]
                cl.data[li].color = cols[k][c]
                n = loops[k][c]
                normals.append((n.x, -n.z, n.y))
        me.normals_split_custom_set(normals)
        me.color_attributes.active_color = cl
        ob = bpy.data.objects.new(self.name, me)
        bpy.context.scene.collection.objects.link(ob)
        tris = sum(len(f) - 2 for f in F)
        return ob, tris, lo, hi


_MATS = {}


def material(name):
    if name not in _MATS:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        _MATS[name] = m
    return _MATS[name]


PIECES = []


def piece(**kw):
    """Decorator: the function builds the piece of its own name."""
    def wrap(fn):
        PIECES.append((fn.__name__, fn, kw))
        return fn
    return wrap
