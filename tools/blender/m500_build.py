"""Builds the Mossberg 500 (12 gauge pump, 18.5 in cylinder-bore barrel, bead sight,
standard synthetic stock, 5 + 1).

Usage:  python3 m500_build.py <asset_dir>
Writes <asset_dir>/m500.blend, m500.glb and m500_dims.json (wrist, trigger and forend
geometry for arms_build.py shotgun, and the sight line for WeaponDB's aim pose).

Real size (Mossberg's figures for the 18.5 in 6-shot): barrel 18.5 in from the bolt
face to the muzzle, overall 39.5 in (the stock's outline and the trigger guard are traced
from a photo of a standard-stock 500, which puts the butt 15 in behind the trigger),
receiver 9 in long and 1.25 in wide, magazine tube 1 in across under the barrel,
ribbed forend riding on twin action bars with a 3.5 in stroke.

Conventions as in m1911_build.py: millimetres -> metres, +Y = muzzle, +Z = up,
+X = right, bore on the Y axis, bolt face at Y = 0. glTF export turns this into
Godot's -Z forward.

Budget: ~3,700 triangles, 1,300 of them the traced receiver, guard and trigger (16-sided barrel and tube, 12-sided forend, 14-sided stock sections only at the traced points).

Game nodes: Receiver, Barrel, MagTube, Forend (with the action bars; slides back
`travel` m when pumped), Bolt (seen through the ejection port, rides with the forend),
Trigger, TriggerGuard, Safety, Stock, Pad. Markers: Muzzle, EjectionPort, SightFront
(top of the bead), SightRear (top of the receiver at its rear).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m1911_build import S, box, from_data, link, material, prism_xz, prism_yz, reset  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
IN = 25.4

BARREL_R = 10.7         # 0.84 in barrel
BARREL_END = 18.5 * IN  # 470 mm: muzzle
TUBE_R = 12.7           # 1.0 in magazine tube
TUBE_Z = -27.0
REC_FRONT, REC_REAR = 25.0, -168.0
REC_TOP, REC_BOT, REC_HW = 21.0, -40.0, 16.0
FOREND_Y = (118.0, 340.0)   # at rest; the stroke takes it back 90 mm
FOREND_Z, FOREND_A, FOREND_B = -31.0, 25.0, 20.0
TRIGGER_Y = -146.0
BUTT_Y = -533.0                    # from the photo (overall 39.5 in, as Mossberg lists)


def cyl(name, r, y0, y1, mat, x=0.0, z=0.0, verts=16):
    """Cylinder along Y."""
    pts = [(x + r * math.cos(2 * math.pi * i / verts), z + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    n = len(pts)
    vs = [(px, y0, pz) for px, pz in pts] + [(px, y1, pz) for px, pz in pts]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob)
    return ob


def disk(name, r, y, mat, x=0.0, z=0.0, verts=16):
    """A flat disc facing +Y."""
    vs = [(x + r * math.cos(2 * math.pi * i / verts), y, z + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    return from_data(name, vs, [list(range(verts))[::-1]], mat)


def smooth(ob, angle=40.0):
    for p in ob.data.polygons:
        p.use_smooth = True
    if hasattr(ob.data, "set_sharp_from_angle"):
        ob.data.set_sharp_from_angle(angle=math.radians(angle))


def bevel(ob, width, segments=2, angle=35.0):
    m = ob.modifiers.new("Bevel", "BEVEL")
    m.width = width * S
    m.segments = segments
    m.limit_method = "ANGLE"
    m.angle_limit = math.radians(angle)
    apply(ob)


def apply(ob):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    bpy.context.view_layer.objects.active = ob
    ob.select_set(True)
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


def cut(ob, cutter):
    m = ob.modifiers.new("Cut", "BOOLEAN")
    m.operation = "DIFFERENCE"
    m.object = cutter
    m.solver = "EXACT"
    apply(ob)
    bpy.data.objects.remove(cutter)


def join(obs, name):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.join()
    obs[0].name = name
    return obs[0]


def empty(name, loc):
    e = link(bpy.data.objects.new(name, None))
    e.location = Vector(loc) * S
    e.empty_display_size = 0.01
    return e


def tapered_prism(name, pts, hw, mat):
    """Side profile (y, z) extruded across X, half width hw(y)."""
    n = len(pts)
    vs = [(-hw(y), y, z) for y, z in pts] + [(hw(y), y, z) for y, z in pts]
    faces = [list(range(n)), list(range(n, 2 * n))[::-1]]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return from_data(name, vs, faces, mat)


def superellipse(a, b, zc, p=2.6, n=28):
    out = []
    for i in range(n):
        t = 2 * math.pi * i / n
        c, s = math.cos(t), math.sin(t)
        out.append((a * math.copysign(abs(c) ** (2 / p), c), zc + b * math.copysign(abs(s) ** (2 / p), s)))
    return out


def loft(name, section, stations, mat, cx=0.0, cz=0.0):
    """Rings of `section` (x, z) at (y, scale) stations, scaled about (cx, cz); capped."""
    n = len(section)
    vs, faces = [], []
    for y, k in stations:
        vs += [(cx + (x - cx) * k, y, cz + (z - cz) * k) for x, z in section]
    for j in range(len(stations) - 1):
        a, b = j * n, (j + 1) * n
        faces += [[a + i, a + (i + 1) % n, b + (i + 1) % n, b + i] for i in range(n)]
    faces.append(list(range(n))[::-1])
    last = (len(stations) - 1) * n
    faces.append([last + i for i in range(n)])
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 30.0)
    return ob


# The reference photo of a standard-stock 500 (user-supplied, 900 px wide): 1.2 mm a pixel,
# the bolt face at x = 476 (the front of the ejection port), the receiver top at y = 102.
def photo(x, y):
    return ((x - 476.0) * 1.2, REC_TOP - (y - 102.0) * 1.2)


def arc_pts(c, r, a0, a1, n=4):
    """Points round c = (y, z), angles in degrees measured from +y toward +z."""
    return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(n + 1)]


def interp(line, y):
    """z on a polyline of (y, z) points (y falling) at y."""
    for (ya, za), (yb, zb) in zip(line, line[1:]):
        if ya >= y >= yb:
            t = 0.0 if ya == yb else (ya - y) / (ya - yb)
            return za + (zb - za) * t
    return line[-1][1] if y < line[-1][0] else line[0][1]


def arc(cy, cz, r, a0, a1, n=8):
    """Points round (cy, cz) from angle a0 to a1 (degrees, in the y-z plane)."""
    return [(cy + r * math.cos(math.radians(a0 + (a1 - a0) * i / n)), cz + r * math.sin(math.radians(a0 + (a1 - a0) * i / n)))
            for i in range(1, n + 1)]


def sweep(name, path, width, thick, mat):
    """A flat band (width across X, thickness in the y-z plane) along a y-z path."""
    vs, faces = [], []
    n = len(path)
    for i, (y, z) in enumerate(path):
        ya, za = path[max(0, i - 1)]
        yb, zb = path[min(n - 1, i + 1)]
        t = Vector((yb - ya, zb - za)).normalized()
        nrm = Vector((-t.y, t.x)) * (thick / 2.0)
        for sx, sn in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append((sx * width / 2.0, y + nrm.x * sn, z + nrm.y * sn))
    for i in range(n - 1):
        a, b = i * 4, (i + 1) * 4
        faces += [[a + k, a + (k + 1) % 4, b + (k + 1) % 4, b + k] for k in range(4)]
    faces += [[0, 1, 2, 3][::-1], [(n - 1) * 4 + k for k in range(4)]]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 50.0)
    return ob


def ring_loft(name, rings, mat):
    """Join rings of equal vertex count into a capped, smooth body."""
    n = len(rings[0])
    vs = [v for r in rings for v in r]
    faces = []
    for j in range(len(rings) - 1):
        a, b = j * n, (j + 1) * n
        faces += [[a + i, b + i, b + (i + 1) % n, a + (i + 1) % n] for i in range(n)]
    faces.append(list(range(n)))
    last = (len(rings) - 1) * n
    faces.append([last + i for i in range(n)][::-1])
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 35.0)
    return ob


def rec_section(zt, zb, hw, rise, p=2.5, n=12, r=3.0):
    """The receiver across: a broad crown with rounded shoulders, flat sides, rounded below."""
    zs = zt - rise
    pts = []
    for i in range(n + 1):
        c, s_ = math.cos(math.pi * i / n), math.sin(math.pi * i / n)
        pts.append((hw * math.copysign(abs(c) ** (2 / p), c), zs + rise * max(0.0, s_) ** (2 / p)))
    for cx, a0 in ((-hw + r, math.pi), (hw - r, 1.5 * math.pi)):
        pts += [(cx + r * math.cos(a0 + math.pi / 4 * i), zb + r + r * math.sin(a0 + math.pi / 4 * i)) for i in range(3)]
    return pts


def flat_faces(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def stud_z(name, r, y, z0, z1, mat, n=8):
    """A short upright cylinder (a screw head on top)."""
    ring = [(r * math.cos(2 * math.pi * i / n), y + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
    vs = [(a, b, z0) for a, b in ring] + [(a, b, z1) for a, b in ring]
    return from_data(name, vs, [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)], mat)


# The barrel's chamber end: (y, radius, centre height). As big as the receiver where they
# meet and level with its top, then tapering the same above and below to the plain barrel:
# the whole barrel lies BORE_Z above the axis the gun is measured from, as in the photo.
BORE_Z = 4.5
SWELL = [(19.0, 15.9, BORE_Z), (30.0, 15.7, BORE_Z), (50.0, 14.5, BORE_Z), (80.0, 12.8, BORE_Z), (120.0, 11.4, BORE_Z), (170.0, BARREL_R, BORE_Z)]


def barrel_at(y):
    """Radius and centre height of the barrel at y."""
    for (ya, ra, ca), (yb, rb, cb) in zip(SWELL, SWELL[1:]):
        if y <= yb:
            t = max(0.0, (y - ya) / (yb - ya))
            return ra + (rb - ra) * t, ca + (cb - ca) * t
    return SWELL[-1][1:]


def barrel_body(name, end, mat, n=20):
    rings = [[(r * math.cos(2 * math.pi * i / n), y, c + r * math.sin(2 * math.pi * i / n)) for i in range(n)]
             for y, r, c in SWELL + [(end, BARREL_R, BORE_Z)]]
    return ring_loft(name, rings, mat)


def build():
    anod = material("Anodized", (0.055, 0.057, 0.062), rough=0.5, metal=0.35)
    blued = material("Blued", (0.075, 0.08, 0.095), rough=0.32, metal=0.65)
    poly = material("Synthetic", (0.045, 0.045, 0.047), rough=0.82, metal=0.0)
    steel = material("BoltSteel", (0.6, 0.6, 0.62), rough=0.3, metal=0.85)
    brass = material("Bead", (0.85, 0.66, 0.28), rough=0.3, metal=0.9)
    rubber = material("Rubber", (0.03, 0.03, 0.032), rough=0.95, metal=0.0)
    dark = material("Inside", (0.02, 0.02, 0.022), rough=0.7, metal=0.2)

    # ---------------- receiver, traced: rounded shoulders along the whole top, the back
    # curving down to the wrist in one long sweep, the lower body a little narrower than the
    # upper with a seam between them.
    top = [(317.0, 115.2), (321.0, 113.2), (326.0, 111.2), (332.0, 109.2), (338.0, 107.4), (344.0, 105.9), (351.0, 104.4),
           (359.0, 103.2), (368.0, 102.4), (379.0, 102.0), (492.0, 102.0), (493.6, 102.7)]
    rings = []
    for k, (x, row) in enumerate(top):
        y, zt = photo(x, row)
        hw_r = REC_HW - 0.9 * max(0.0, (345.0 - x) / 28.0) - (0.7 if k == len(top) - 1 else 0.0)
        rings.append([(sx, y, sz) for sx, sz in rec_section(zt, photo(x, 148.4)[1], hw_r, 11.0)])
    rec = ring_loft("RecBody", rings, anod)
    lower = prism_yz("RecLower", [photo(*q) for q in ((408, 146), (493.2, 146), (493.2, 152.6), (491.5, 154), (477, 154), (475.5, 153.4),
                                                      (413, 153.4), (408, 152.4))], -REC_HW + 1.5, REC_HW - 1.5, anod)
    bevel(lower, 1.6, 1)
    # The ejection port, round-cornered, its top in the curve of the shoulder; the loading port.
    port = prism_yz("cutter", [photo(*q) for q in ((411.6, 112), (412.6, 108.8), (414.8, 106.4), (418, 105.2), (471.5, 105.2), (474.4, 106.2),
                                                   (476, 108.8), (476, 121.5), (475, 124), (472.5, 125.2), (417.5, 125.2), (414, 123.2), (411.6, 120))],
                    -9.0, 30.0, dark)
    cut(rec, port)
    for ob in (rec, lower):
        cut(ob, box("cutter", -11.5, 11.5, -78.0, -2.0, -60.0, -31.0, dark))
    elev = box("Elevator", -11.8, 11.8, -76.0, -4.0, -34.0, -32.0, steel)     # the lifter, wall to wall in the loading port
    lug = prism_yz("BarrelLug", [photo(*q) for q in ((459.5, 106.2), (469, 106.2), (469, 108.6), (459.5, 108.6))], 2.0, 9.5, steel)
    bits = [lower, elev, lug]
    # The cross pins (both sides), and the plug screws along the top for a sight base.
    for k, (x, row, r, m) in enumerate(((352.0, 121.0, 2.9, steel), (341.0, 137.0, 2.0, dark), (424.0, 139.0, 2.1, steel))):
        y, z = photo(x, row)
        for side in (-1, 1):
            a, b = sorted((side * (REC_HW - 2.0), side * (REC_HW + 0.25)))
            bits.append(flat_faces(prism_yz("Pin%d%d" % (k, side), [(y + r * math.cos(math.pi * i / 5), z + r * math.sin(math.pi * i / 5))
                                                                     for i in range(10)], a, b, m)))
    for k, y in enumerate((-104.0, -88.0, -24.0, -8.0)):
        bits.append(stud_z("Plug%d" % k, 2.3, y, REC_TOP - 1.0, REC_TOP + 0.12, dark))
    rec = join([rec] + bits, "Receiver")
    smooth(rec, 34.0)

    # ---------------- bolt (rides with the forend): bright, it fills the port below a dark gap.
    zb0, zb1 = photo(0, 126)[1], photo(0, 110)[1]
    sec_b = [(-12.5, zb0), (12.5, zb0), (12.5, zb1 - 5.0), (11.0, zb1 - 1.5), (7.5, zb1), (-7.5, zb1), (-11.0, zb1 - 1.5), (-12.5, zb1 - 5.0)]
    bolt = prism_xz("Bolt", sec_b, photo(411, 0)[0], -0.3, steel)
    slot = prism_yz("ExtractorSlot", [photo(*q) for q in ((458, 114.8), (475.5, 114.8), (475.5, 116.6), (458, 116.6))], 11.5, 12.62, dark)
    y, z = photo(443, 110.6)
    notch = prism_yz("BoltPin", [(y + 2.0 * math.cos(math.pi * i / 4), z + 2.0 * math.sin(math.pi * i / 4)) for i in range(8)], 6.0, 12.1, dark)
    bolt = join([bolt, slot, notch], "Bolt")
    flat_faces(bolt)

    # ---------------- barrel with its bead, the ring clamping it to the tube.
    barrel = barrel_body("Barrel", BARREL_END, blued)
    bore = disk("Bore", 9.25, BARREL_END + 0.3, dark, z=BORE_Z, verts=12)     # the dark muzzle, a flat disc
    bead = bpy.ops.mesh.primitive_uv_sphere_add(radius=1.8 * S, segments=6, ring_count=4,
                                                location=(0, (BARREL_END - 8.0) * S, (BORE_Z + BARREL_R + 1.2) * S))
    bead = bpy.context.active_object
    bead.name = "BeadSphere"
    bead.data.materials.append(brass)
    ring_b = cyl("RingB", BARREL_R + 2.2, 398.0, 412.0, blued, z=BORE_Z, verts=10)
    ring_t = cyl("RingT", TUBE_R + 2.2, 398.0, 412.0, blued, z=TUBE_Z, verts=10)
    web = box("RingWeb", -6.0, 6.0, 398.0, 412.0, TUBE_Z, -4.0, blued)
    barrel = join([barrel, bore, bead, ring_b, ring_t, web], "Barrel")

    # ---------------- magazine tube and its cap (sling stud under it).
    tube = cyl("MagTube", TUBE_R, REC_FRONT - 4.0, 405.0, blued, z=TUBE_Z)
    cap = cyl("Cap", TUBE_R + 1.0, 405.0, 432.0, blued, z=TUBE_Z)
    capnose = cyl("CapNose", TUBE_R - 2.0, 432.0, 437.0, blued, z=TUBE_Z)
    stud = box("Stud", -2.5, 2.5, 414.0, 422.0, TUBE_Z - TUBE_R - 7.0, TUBE_Z - TUBE_R + 1.0, steel)
    tube = join([tube, cap, capnose, stud], "MagTube")

    # ---------------- forend: ribbed synthetic round the tube, on twin action bars.
    sec = superellipse(FOREND_A, FOREND_B, FOREND_Z, n=12)
    y0, y1 = FOREND_Y
    st = [(y0, 0.86), (y0 + 6, 0.97)]
    ribs = 8
    span0, span1 = y0 + 30.0, y1 - 30.0
    for i in range(ribs * 2 + 1):
        y = span0 + (span1 - span0) * i / (ribs * 2)
        st.append((y - 2.5, 1.0 if i % 2 == 0 else 0.9))
        st.append((y + 2.5, 1.0 if i % 2 == 0 else 0.9))
    st += [(y1 - 6, 0.97), (y1, 0.88)]
    forend = loft("Forend", sec, st, poly, cz=FOREND_Z)
    bars = [box("Bar%d" % i, s * 12.5 - 1.5, s * 12.5 + 1.5, REC_FRONT - 8.0, y0 + 4.0, TUBE_Z - 3.0, TUBE_Z + 5.0, steel)
            for i, s in enumerate((-1, 1))]
    forend = join([forend] + bars, "Forend")

    # ---------------- trigger group, traced: the moulded housing under the rear of the
    # receiver, tapering into the loading port, and the oval guard flaring into its front.
    gy0 = photo(346, 0)[0] + 2.5                 # the guard's rear (the hands are placed from it)
    housing = prism_yz("Housing", [photo(*q) for q in ((318, 147), (412.5, 147), (412.5, 151.2), (406, 153.6), (400, 155), (318, 155))], -13.5, 13.5, poly)
    bevel(housing, 2.2, 2)
    loop = prism_yz("GuardLoop", [photo(*q) for q in (
        (337, 153), (341.2, 157), (343, 162), (342.9, 168), (344, 172.5), (346.6, 176.6), (350, 179.6), (354, 181.3), (358, 181.8),
        (378, 181.8), (382, 180.8), (386, 177.8), (389, 173.4), (390.7, 168), (392, 164), (395, 160), (400, 156.2), (406, 153))], -4.6, 4.6, poly)
    cut(loop, prism_yz("cutter", [photo(*q) for q in (
        (351.5, 150), (351.5, 155.2), (347.8, 159.6), (345.9, 164.5), (346.1, 169), (348.6, 174), (352.6, 177.5), (357, 178.9),
        (379, 178.9), (383.8, 177), (387.3, 173), (388.9, 168), (388.5, 163), (386.2, 158.2), (382.5, 155.2), (382.5, 150))], -20.0, 20.0, poly))
    bevel(loop, 0.9, 1)
    guard = join([housing, loop], "TriggerGuard")
    smooth(guard, 34.0)
    # The trigger: one curved blade.
    trigger = prism_yz("Trigger", [photo(*q) for q in (
        (361, 153.5), (357, 157), (354.2, 161.5), (353.2, 166.5), (354.2, 171.5), (356.4, 174.8), (358.6, 176.5), (356.6, 177),
        (353, 173.6), (350.8, 169), (350.3, 164), (351.2, 158.5), (353, 153.5))], -3.2, 3.2, blued)
    bevel(trigger, 0.7, 1)
    smooth(trigger, 34.0)
    # The tang safety: a ribbed thumb slide lying on the curve at the back. The action
    # release lever behind the guard (left).
    safety = prism_yz("Safety", [photo(*q) for q in ((318.5, 115.5), (320, 112.4), (326, 108.6), (332, 106.3), (337, 105.8), (341, 106.3), (341.5, 109))],
                      -5.5, 5.5, poly)
    bevel(safety, 0.9, 1)
    release = prism_yz("Release", [photo(*q) for q in ((335, 153), (342, 153), (342, 157), (339, 158.6), (336.5, 157.8))], -10.0, -5.5, steel)
    bevel(release, 0.7, 1)
    rec = join([rec, release], "Receiver")

    # ---------------- stock: the standard synthetic one, its outline traced point by point from
    # the photo (photo() converts). The top falls away from the tang to a low point at the
    # wrist, rises a touch at the comb nose and runs back with a little drop to the heel.
    # Underneath: the wrist runs back from the guard, drops steeply into a semi-pistol-grip
    # hook, comes up into a shallow notch, then a long straight line down to the toe. A
    # thick rubber pad. Built as rounded sections, slim at the wrist.
    pad_y = BUTT_Y + 24.0
    top = [photo(x, y) for x, y in (
        (323, 115.6), (316.4, 116.6), (310, 118.8), (300, 122.4), (290, 127), (280, 132), (270, 138), (260, 142), (250, 141),
        (240, 137), (230, 137), (220, 138), (200, 140), (160, 143), (120, 145), (80, 149))] + [(pad_y, photo(52, 151)[1])]
    bot = [photo(x, y) for x, y in (
        (323, 154.4), (316.4, 155.3), (310, 158), (300, 162), (290, 169), (285, 174), (280, 180), (275, 190), (270, 203),
        (265, 207), (260, 206), (250, 204), (240, 202), (230, 198), (220, 197), (210, 201), (200, 205),
        (180, 213), (160, 221), (140, 229), (120, 237), (100, 245), (80, 253), (60, 262))] + [(pad_y, photo(52, 264)[1])]

    def hw(y):
        if y > -200.0:
            return 15.0
        if y > -290.0:
            return 15.0 + (-200.0 - y) * 0.01      # the wrist: about 1.25 in
        return min(21.0, 15.9 + (-290.0 - y) * 0.024)

    # Sections at the traced points (merged where closer than 9 mm): enough to hold every
    # curve of the outline without spending triangles on the straight runs.
    ys = []
    for y in sorted({y for y, _ in top} | {y for y, _ in bot}, reverse=True):
        if y >= pad_y and (not ys or ys[-1] - y >= 10.0 or y == pad_y):
            ys.append(y)
    rings = []
    for y in ys:
        zt, zb = interp(top, y), interp(bot, y)
        rings.append([(x, y, z) for x, z in superellipse(hw(y), (zt - zb) / 2.0, (zt + zb) / 2.0, p=3.2, n=14)])
    stock = ring_loft("Stock", rings, poly)
    pr = []
    for k, y in enumerate((pad_y + 0.5, pad_y - 4.0, BUTT_Y + 4.0, BUTT_Y)):
        zt, zb = photo(52, 151)[1] - k * 0.6, photo(52, 264)[1] - k * 1.2
        shrink = 0.0 if k < 3 else 3.0
        pr.append([(x, y, z) for x, z in superellipse(21.5 - shrink, (zt - zb) / 2.0 - shrink, (zt + zb) / 2.0, p=3.2, n=14)])
    pad = ring_loft("Pad", pr, rubber)

    empty("Muzzle", (0, BARREL_END + 1.0, BORE_Z))
    empty("EjectionPort", (REC_HW + 2.0, -42.0, 3.0))
    empty("SightFront", (0, BARREL_END - 8.0, BORE_Z + BARREL_R + 3.0))
    empty("SightRear", (0, REC_REAR + 34.0, REC_TOP))

    # Wrist (grip) frame for the arms: front strap from its top behind the guard, down and back.
    ang = 62.0
    dims = {
        "barrel_in": (BARREL_END) / IN,
        "overall_length_in": (BARREL_END + 1.0 - BUTT_Y) / IN,
        "length_of_pull_in": (TRIGGER_Y - BUTT_Y) / IN,
        "receiver_width_in": 2 * REC_HW / IN,
        "sight_front": [0.0, (BARREL_END - 8.0) * S, (BORE_Z + BARREL_R + 3.0) * S],
        "sight_rear": [0.0, (REC_REAR + 34.0) * S, REC_TOP * S],
        "wrist_front_top": [(gy0 - 6.0) * S, -45.0 * S],
        "wrist_angle_deg": ang,
        "wrist_depth_m": 38.0 * S,   # the hand sits on the right side: keep its back below the comb
        "wrist_width_m": 31.0 * S,
        "trigger_face": [(TRIGGER_Y - 3.0) * S, -52.0 * S],
        "safety": [0.0, (REC_REAR + 24.0) * S, (REC_TOP + 3.0) * S],
        "forend_y": [FOREND_Y[0] * S, FOREND_Y[1] * S],
        "forend_center_z": FOREND_Z * S,
        "forend_radius_m": (FOREND_A + FOREND_B) / 2.0 * S,
        "forend_travel_m": 90.0 * S,
    }
    return dims


if __name__ == "__main__":
    reset()
    dims = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Mossberg 500: {tris} tris")
    with open(os.path.join(ASSET_DIR, "m500_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    blend = os.path.join(ASSET_DIR, "m500.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m500.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    print("wrote", blend, "and m500.glb", json.dumps(dims))
