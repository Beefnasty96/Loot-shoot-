"""Makes clothes made from the body surface hang like cloth (no physics, just shape).

A garment starts as the body's own skin pushed out along the normals, so it shows
every muscle, the waist taper, the crotch and the knees. This module reshapes it:

- Cross-sections of the body (torso slices across z, each leg across z, each arm
  across x) are wrapped in their convex outline, so fabric bridges hollows (the
  spine, between the pecs, the small of the back, behind the knee).
- Cloth hangs: below the chest a shirt falls from the widest slice above it (with a
  slight taper), pant legs fall from the thigh and knee, sleeves from the shoulder.
- Every vertex only ever moves straight out from the limb's axis, by a rule that
  grows with the garment's own offset (`inflate`). Garments share the body's
  topology, so layers keep their order: pants < tucked shirt < belt < jacket.

Shirts tuck in at the waist (the drape fades out by z 1.05, under the pants and
belts); jackets and coats hang over the hips to their hems.
"""
import math

import bmesh
import bpy
import numpy as np
from mathutils import Vector

ZC = 1.32            # chest: the highest slice a shirt hangs from
ARM_X0 = 0.30        # sleeves hang from here outward (the shoulder seam)
CROTCH = (0.74, 0.84)
NA = 72              # angles per slice

# Which garments get which treatment.
INNER = {"tshirt", "longsleeve", "tank_top", "flannel", "buttonup", "combat_shirt",
         "polo", "sweater", "dress_shirt", "jersey"}
OUTER = {"jacket", "hoodie", "windbreaker", "puffer", "softshell", "work_jacket",
         "coveralls", "denim_jacket", "leather_jacket", "parka", "fleece", "bomber",
         "rain_jacket", "blazer", "hivis"}
LEGS = {"pants", "jeans", "shorts", "sweatpants", "combat_pants", "chinos",
        "dress_pants", "overalls", "coveralls"}
SLEEVES = (INNER | OUTER) - {"tank_top", "hivis"}
# Hems that gather tight (ribbed waistbands and cuffs): the drape fades out there.
CINCHED_HEM = {"bomber", "sweater", "jersey", "fleece", "hoodie"}
CUFFED_LEG = {"sweatpants", "combat_pants"}
# Collars stood up from the neck opening: (height, flare).
COLLARS = {
    "polo": (0.022, 0.006), "buttonup": (0.024, 0.006), "dress_shirt": (0.026, 0.004),
    "flannel": (0.022, 0.008), "combat_shirt": (0.02, 0.004),
    "work_jacket": (0.03, 0.012), "denim_jacket": (0.028, 0.012), "leather_jacket": (0.03, 0.014),
    "windbreaker": (0.035, 0.004), "softshell": (0.04, 0.004), "rain_jacket": (0.04, 0.006),
    "bomber": (0.025, 0.003), "fleece": (0.035, 0.004), "puffer": (0.045, 0.008),
    "coveralls": (0.025, 0.01), "jacket": (0.035, 0.006), "parka": (0.03, 0.006),
}
HEM_FOLD = 0.007
WAISTBAND = 0.015    # every pair of pants stands this far off round the top (over a tucked shirt)
OVER_HIPS = 0.012    # jackets stand this much further off round the hips (over belts)
CUMMERBUND = 0.034   # plate carrier side bands: over shirts and all but the puffiest coats     # every open edge is turned under this far, so cloth has thickness


def wants(item_id):
    return item_id in INNER or item_id in OUTER or item_id in LEGS


# ----------------------------------------------------------------- body sections

def _body_tris(names):
    tris = []
    for nm in names:
        o = bpy.data.objects.get("Body_" + nm)
        if o is None:
            continue
        mw = o.matrix_world
        vs = [mw @ v.co for v in o.data.vertices]
        for p in o.data.polygons:
            ids = list(p.vertices)
            for k in range(1, len(ids) - 1):
                tris.append([tuple(vs[ids[0]]), tuple(vs[ids[k]]), tuple(vs[ids[k + 1]])])
    return np.array(tris, dtype=np.float64)


def _section(tris, axis, value):
    """Points where triangle edges cross the plane coord[axis] == value."""
    pts = []
    for a, b in ((0, 1), (1, 2), (2, 0)):
        pa, pb = tris[:, a], tris[:, b]
        da, db = pa[:, axis] - value, pb[:, axis] - value
        m = (da * db) <= 0
        m &= np.abs(da - db) > 1e-9
        t = (da[m] / (da[m] - db[m]))[:, None]
        pts.append(pa[m] + (pb[m] - pa[m]) * t)
    return np.concatenate(pts) if pts else np.zeros((0, 3))


def _cross(a, b):
    return a[0] * b[1] - a[1] * b[0]


def _hull(p):
    """2D convex hull (monotone chain), counter-clockwise."""
    p = np.unique(np.round(p, 6), axis=0)
    if len(p) < 3:
        return p
    p = p[np.lexsort((p[:, 1], p[:, 0]))]

    def half(pts):
        h = []
        for q in pts:
            while len(h) >= 2 and _cross(h[-1] - h[-2], q - h[-2]) <= 0:
                h.pop()
            h.append(q)
        return h
    lo, up = half(p), half(p[::-1])
    return np.array(lo[:-1] + up[:-1])


def _ray(hull, c, dirs):
    """Distance from c to the hull outline along each unit direction."""
    out = np.zeros(len(dirs))
    if len(hull) < 3:
        return out
    a = hull - c
    b = np.roll(hull, -1, axis=0) - c
    e = b - a
    for i, d in enumerate(dirs):
        den = d[0] * e[:, 1] - d[1] * e[:, 0]
        ok = np.abs(den) > 1e-12
        t = (a[:, 0] * e[:, 1] - a[:, 1] * e[:, 0])[ok] / den[ok]
        s = (a[:, 0] * d[1] - a[:, 1] * d[0])[ok] / den[ok]
        hit = t[(s >= -1e-9) & (s <= 1 + 1e-9) & (t > 0)]
        out[i] = hit.max() if len(hit) else 0.0
    return out


class Field:
    """Hang radii R[slice, angle] around a centre line, for one body part."""

    def __init__(self, coords, centres, radii):
        self.c = np.asarray(coords)
        self.ctr = np.asarray(centres)
        self.R = np.asarray(radii)

    def at(self, s, ang):
        s = float(np.clip(s, self.c[0], self.c[-1]))
        f = (s - self.c[0]) / (self.c[1] - self.c[0])
        i = min(int(f), len(self.c) - 2)
        u = f - i
        a = (ang % (2 * math.pi)) / (2 * math.pi) * NA
        j = int(a) % NA
        w = a - int(a)
        j2 = (j + 1) % NA
        r0 = self.R[i, j] * (1 - w) + self.R[i, j2] * w
        r1 = self.R[i + 1, j] * (1 - w) + self.R[i + 1, j2] * w
        return r0 * (1 - u) + r1 * u, self.ctr[i] * (1 - u) + self.ctr[i + 1] * u


ANG = np.linspace(0, 2 * math.pi, NA, endpoint=False)
DIRS = np.stack([np.cos(ANG), np.sin(ANG)], 1)


def _hang(R, coords, window, taper, top_first):
    """Cloth falls from what's above: R[i] = max over the next `window` of slices
    toward the source end, minus `taper` per metre of fall."""
    out = R.copy()
    n = len(coords)
    step = abs(coords[1] - coords[0])
    k = int(round(window / step))
    for i in range(n):
        rng = range(i, min(n, i + k + 1)) if top_first else range(max(0, i - k), i + 1)
        for j in rng:
            out[i] = np.maximum(out[i], R[j] - taper * abs(coords[j] - coords[i]))
    return out


_CACHE = {}


def fields():
    if _CACHE:
        return _CACHE
    # Torso: slices across z, centred on x 0 and the torso's mean depth. Below the
    # hips the slice takes in both thighs, so a long coat bridges the legs.
    tt = _body_tris(["torso", "hips", "thighs"])
    zs = np.arange(0.66, ZC + 1e-6, 0.01)
    cy = 0.0
    ys = []
    for z in np.arange(0.95, 1.31, 0.02):
        p = _section(tt, 2, z)
        p = p[np.abs(p[:, 0]) < 0.2]
        if len(p):
            ys.append((p[:, 1].min() + p[:, 1].max()) / 2)
    cy = float(np.mean(ys)) if ys else 0.0
    R = np.zeros((len(zs), NA))
    for i, z in enumerate(zs):
        p = _section(tt, 2, z)
        p = p[np.abs(p[:, 0]) < 0.235][:, :2]
        R[i] = _ray(_hull(p), np.array([0.0, cy]), DIRS)
    # Shirts fall from the chest (up to 0.42 m of fall, 4 cm per metre of taper).
    # Cloth can't tuck straight in above a bulge either: within 5 cm above the hips (and
    # a straight belt round them) it stays out, coming in 10 cm per metre.
    hung = _hang(_hang(R, zs, 0.42, 0.04, True), zs, 0.05, 0.1, False)
    _CACHE["torso"] = Field(zs, [np.array([0.0, cy])] * len(zs), hung)
    _CACHE["hips"] = Field(zs, [np.array([0.0, cy])] * len(zs), R)          # no hang: pants' seat
    # Legs: per side, slices across z below the crotch, centred on each slice.
    lt = _body_tris(["thighs", "shins"])
    lz = np.arange(0.06, 0.86, 0.01)
    for side in (1, -1):
        R = np.zeros((len(lz), NA))
        ctr = []
        for i, z in enumerate(lz):
            p = _section(lt, 2, z)
            p = p[p[:, 0] * side > 0.005][:, :2]
            if len(p) < 3:
                ctr.append(ctr[-1] if ctr else np.array([0.12 * side, 0.0]))
                continue
            h = _hull(p)
            c = h.mean(axis=0)
            ctr.append(c)
            R[i] = _ray(h, c, DIRS)
        ctr = np.array(ctr)
        # Smooth the centre line so the leg tube runs straight.
        k = 6
        ctr = np.array([ctr[max(0, i - k):i + k + 1].mean(axis=0) for i in range(len(ctr))])
        R = np.zeros((len(lz), NA))
        for i, z in enumerate(lz):
            p = _section(lt, 2, z)
            p = p[p[:, 0] * side > 0.005][:, :2]
            if len(p) >= 3:
                R[i] = _ray(_hull(p), ctr[i], DIRS)
        # Pant legs fall straight from the knee: 0.45 m of fall, 1.5 cm per metre.
        _CACHE[("leg", side)] = Field(lz, ctr, _hang(R, lz, 0.45, 0.015, True))
    # Arms: per side, slices across x (the arms are out in the rest pose).
    at = _body_tris(["upper_arms", "forearms"])
    ax = np.arange(0.22, 0.72, 0.01)
    for side in (1, -1):
        ctr = []
        for x in ax:
            p = _section(at, 0, x * side)
            p = p[:, 1:]
            ctr.append(_hull(p).mean(axis=0) if len(p) >= 3 else (ctr[-1] if ctr else np.array([0.0, 1.42])))
        ctr = np.array(ctr)
        k = 5
        ctr = np.array([ctr[max(0, i - k):i + k + 1].mean(axis=0) for i in range(len(ctr))])
        R = np.zeros((len(ax), NA))
        for i, x in enumerate(ax):
            p = _section(at, 0, x * side)[:, 1:]
            if len(p) >= 3:
                R[i] = _ray(_hull(p), ctr[i], DIRS)
        src = R.copy()
        src[ax < ARM_X0] = 0                       # don't hang from the deltoid bulge
        hung = _hang(src, ax, 0.24, 0.06, False)
        _CACHE[("arm", side)] = Field(ax, ctr, np.maximum(R, hung))
    return _CACHE


# ----------------------------------------------------------------- shaping

def _smooth(e0, e1, t):
    t = min(1.0, max(0.0, (t - e0) / (e1 - e0)))
    return t * t * (3 - 2 * t)


def _facing(n2, p2, ctr):
    """How much a surface faces out from the axis (0: faces along it, like the
    underside of the crotch or a shoulder top; 1: faces straight out)."""
    d = p2 - ctr
    r = float(np.hypot(*d))
    if r < 1e-6:
        return 0.0
    return _smooth(0.15, 0.55, float(np.dot(n2, d / r)))


def _push(p2, ctr, field_r, pad):
    """Move a 2D point straight out from ctr until it's field_r + pad away."""
    d = p2 - ctr
    r = float(np.hypot(*d))
    if r < 1e-6:
        return p2
    want = field_r + pad
    return p2 if r >= want else ctr + d / r * want


def shape(bm, item_id, inflate, zlim, xlim):
    """Reshape a garment's bmesh in place (rest-pose world metres)."""
    F = fields()
    torso = item_id in INNER or item_id in OUTER
    legs = item_id in LEGS
    sleeves = item_id in SLEEVES
    hem = zlim[0]
    cuff_x = xlim[1] if xlim else 0.66
    bm.normal_update()
    for v in bm.verts:
        p = np.array(v.co, dtype=np.float64)
        n = np.array(v.normal, dtype=np.float64)
        q = p.copy()
        x, z = p[0], p[2]
        ax_ = abs(x)
        side = 1 if x >= 0 else -1
        # -- a tucked shirt-tail lies flat under the pants
        if item_id in INNER and z < 1.05:
            q -= n * (inflate - 0.002) * (1.0 - _smooth(1.0, 1.05, z))
        # -- torso
        if torso and z <= ZC + 0.02 and ax_ < 0.3:
            w = 1.0 - _smooth(ZC - 0.05, ZC + 0.02, z)
            w *= 1.0 - _smooth(0.2, 0.27, ax_) * _smooth(1.2, 1.26, z)   # under the arm: the sleeve's
            if item_id in INNER:
                w *= _smooth(1.04, 1.15, z)               # tucked into the pants
            if item_id in LEGS:
                w *= _smooth(0.95, 1.05, z)               # coveralls: the legs are legs
            elif item_id in CINCHED_HEM:
                w *= 0.35 + 0.65 * _smooth(hem, hem + 0.06, z)
            if w > 0:
                c = F["torso"].ctr[0]
                ang = math.atan2(q[1] - c[1], q[0] - c[0])
                r, c = F["torso"].at(z, ang)
                pad = inflate
                if item_id in OUTER:
                    pad += OVER_HIPS * (1.0 - _smooth(1.1, 1.2, z))
                t2 = _push(q[:2], c, r, pad)
                q[:2] = q[:2] + (t2 - q[:2]) * w * _facing(n[:2], q[:2], c)
        # -- pants: the seat (no hang) and the legs (hang)
        if legs and z <= 1.05:
            wl = 1.0 - _smooth(*CROTCH, z)
            if item_id in CUFFED_LEG:
                wl *= 0.25 + 0.75 * _smooth(hem, hem + 0.07, z)
            if wl > 0:
                Fl = F[("leg", side)]
                c = Fl.at(z, 0)[1]
                ang = math.atan2(q[1] - c[1], q[0] - c[0])
                r, c = Fl.at(z, ang)
                t2 = _push(q[:2], c, r, inflate)
                q[:2] = q[:2] + (t2 - q[:2]) * wl * _facing(n[:2], q[:2], c)
            ws = _smooth(CROTCH[0] - 0.02, CROTCH[1], z)
            if ws > 0:
                Fh = F["hips"]
                c = Fh.ctr[0]
                ang = math.atan2(q[1] - c[1], q[0] - c[0])
                r, _c = Fh.at(z, ang)
                pad = inflate + (max(inflate, WAISTBAND) - inflate) * _smooth(0.92, 0.98, z)
                t2 = _push(q[:2], c, r, pad)
                q[:2] = q[:2] + (t2 - q[:2]) * ws * _facing(n[:2], q[:2], c)
        # -- overalls' bib: over a shirt that hangs off the chest
        if item_id == "overalls" and z > 0.98:
            w = _smooth(0.98, 1.05, z)
            c = F["torso"].ctr[0]
            r, c = F["torso"].at(min(z, ZC), math.atan2(q[1] - c[1], q[0] - c[0]))
            t2 = _push(q[:2], c, r, inflate + 0.012)
            q[:2] = q[:2] + (t2 - q[:2]) * w * _facing(n[:2], q[:2], c)
        # -- sleeves
        if sleeves and ax_ > 0.2 and z > 1.25:
            w = _smooth(0.22, 0.3, ax_)
            if item_id in CINCHED_HEM or item_id in ("longsleeve", "combat_shirt", "softshell",
                                                      "windbreaker", "rain_jacket", "puffer", "parka"):
                w *= 0.3 + 0.7 * (1.0 - _smooth(cuff_x - 0.05, cuff_x - 0.01, ax_))
            if w > 0:
                Fa = F[("arm", side)]
                c = Fa.at(ax_, 0)[1]
                yz = q[1:]
                ang = math.atan2(yz[1] - c[1], yz[0] - c[0])
                r, c = Fa.at(ax_, ang)
                t2 = _push(yz, c, r, inflate)
                q[1:] = yz + (t2 - yz) * w * _facing(n[1:], yz, c)
        v.co = Vector(q)


def belt_radius(z0, z1, ang, hang):
    """Outline radius round the waist at angle `ang` (field convention: atan2(y - cy, x))
    over the belt's height: the body's outline, or with `hang` the outline a jacket
    hangs on (so a battle belt cinches over the coat)."""
    F = fields()["torso" if hang else "hips"]
    rs = [F.at(z, ang)[0] for z in np.linspace(z0, z1, 5)]
    return max(rs), F.ctr[0]


def cummerbund(bm):
    """Plate carrier side bands: hang them on the same torso outline as the shirts."""
    F = fields()["torso"]
    bm.normal_update()
    for v in bm.verts:
        if v.co.z > 1.3:
            continue
        q = np.array(v.co, dtype=np.float64)
        c = F.ctr[0]
        r, c = F.at(q[2], math.atan2(q[1] - c[1], q[0] - c[0]))
        t2 = _push(q[:2], c, r, CUMMERBUND)
        q[:2] = t2
        v.co = Vector(q)


TAIL = 0.95          # tucked shirts end here, 3 in inside the pants (under the thick waistband)


def hem(item_id, zlim):
    """Where a garment's bottom edge really is."""
    return max(zlim[0], TAIL) if item_id in INNER else zlim[0]


def cut(bm, item_id, zlim, xlim):
    """Cut the body copy along the garment's limit planes, so hems are straight
    lines, not the zigzag of whole faces."""
    zlim = (hem(item_id, zlim), zlim[1])
    eps = 1e-4
    planes = []
    if zlim[0] > -0.5:
        planes.append(((0, 0, zlim[0] - eps), (0, 0, -1)))
    if zlim[1] < 5:
        planes.append(((0, 0, zlim[1] + eps), (0, 0, 1)))
    if xlim is not None and xlim[1] < 5:
        for s in (1, -1):
            planes.append(((s * (xlim[1] + eps), 0, 0), (s, 0, 0)))
    for co, no in planes:
        geom = bm.verts[:] + bm.edges[:] + bm.faces[:]
        bmesh.ops.bisect_plane(bm, geom=geom, dist=1e-6, plane_co=co, plane_no=no, clear_outer=True)


def finish(bm, item_id, inflate):
    """Turn every open edge under, and stand a collar up where wanted."""
    bm.normal_update()
    # Collar first (it then gets its own folded edge).
    if item_id in COLLARS:
        h, flare = COLLARS[item_id]
        neck = [e for e in bm.edges if e.is_boundary and all(v.co.z > 1.44 and abs(v.co.x) < 0.14 for v in e.verts)]
        if neck:
            r = bmesh.ops.extrude_edge_only(bm, edges=neck)
            nv = [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]
            cy = sum(v.co.y for v in nv) / len(nv)
            for v in nv:
                d = Vector((v.co.x, v.co.y - cy, 0.0))
                d = d.normalized() if d.length > 1e-6 else Vector((0, 0, 0))
                v.co += Vector((0, 0, h)) + d * flare
    bm.normal_update()
    fold = [e for e in bm.edges if e.is_boundary]
    if fold:
        # Direction to fold each boundary vertex: into the body (minus its normal).
        nrm = {}
        for e in fold:
            for v in e.verts:
                nrm[v] = v.normal.copy()
        r = bmesh.ops.extrude_edge_only(bm, edges=fold)
        nv = [g for g in r["geom"] if isinstance(g, bmesh.types.BMVert)]
        # extrude_edge_only duplicates verts in order; match each new vert to the
        # nearest old boundary vert to borrow its normal.
        olds = list(nrm.keys())
        oc = np.array([tuple(v.co) for v in olds])
        for v in nv:
            i = int(np.argmin(((oc - np.array(tuple(v.co))) ** 2).sum(1)))
            v.co -= nrm[olds[i]] * HEM_FOLD
    bm.normal_update()


# ----------------------------------------------------------------- painted folds

def _lines(phase, width=0.16):
    """Soft thin bands where sin(phase) peaks (0 off the line, 1 on it)."""
    f = 0.5 + 0.5 * np.sin(phase)
    return np.clip((f - (1 - width)) / width, 0, 1)


def _band(t, a, b, soft=0.02):
    return np.clip((t - a) / soft, 0, 1) * np.clip((b - t) / soft, 0, 1)


def folds(P, item_id, hem):
    """A multiplier for the detail texture's shading: the creases cloth gets at the
    inside of the elbow, behind the knee, where pants stack on the shoe and where a
    tucked shirt blouses over the waistband. Painted, like knurling, not modelled."""
    x, y, z = P.T
    ax = np.abs(x)
    k = np.zeros(len(P))
    if item_id in SLEEVES:
        elbow = _band(ax, 0.40, 0.53) * (y < 0.01)
        k = np.maximum(k, 0.55 * elbow * _lines(ax * 150 + (z - 1.42) * 60))
        pit = _band(ax, 0.2, 0.3) * _band(z, 1.28, 1.4)
        k = np.maximum(k, 0.35 * pit * _lines(ax * 90 - z * 140))
    if item_id in LEGS:
        knee = _band(z, 0.42, 0.57) * (y > -0.01)
        k = np.maximum(k, 0.5 * knee * _lines(z * 170 + ax * 40))
        lap = _band(z, 0.74, 0.86) * (y < 0) * _band(ax, 0.02, 0.16)
        k = np.maximum(k, 0.35 * lap * _lines(ax * 110 + z * 80))
        if hem < 0.2:
            stack = _band(z, hem, hem + 0.11)
            ang = np.arctan2(y, x - np.sign(x) * 0.15)
            k = np.maximum(k, 0.45 * stack * _lines(z * 210 + np.sin(ang * 3) * 2.5))
    if item_id in INNER:
        blouse = _band(z, 1.03, 1.13, 0.03)
        ang = np.arctan2(y, x)
        k = np.maximum(k, 0.4 * blouse * _lines(ang * 16 + z * 20, 0.22))
    if item_id in OUTER:
        waist = _band(z, hem + 0.02, hem + 0.2, 0.04)
        ang = np.arctan2(y, x)
        k = np.maximum(k, 0.25 * waist * _lines(ang * 10 + z * 30, 0.2))
    return 1.0 - 0.3 * k
