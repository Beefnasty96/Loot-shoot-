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

Budget: ~2,600 triangles (16-sided barrel and tube, 12-sided forend, 14-sided stock sections only at the traced points).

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
from m1911_build import S, box, from_data, link, material, prism_yz, reset  # noqa: E402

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


def build():
    anod = material("Anodized", (0.055, 0.057, 0.062), rough=0.5, metal=0.35)
    blued = material("Blued", (0.075, 0.08, 0.095), rough=0.32, metal=0.65)
    poly = material("Synthetic", (0.045, 0.045, 0.047), rough=0.82, metal=0.0)
    steel = material("BoltSteel", (0.6, 0.6, 0.62), rough=0.3, metal=0.85)
    brass = material("Bead", (0.85, 0.66, 0.28), rough=0.3, metal=0.9)
    rubber = material("Rubber", (0.03, 0.03, 0.032), rough=0.95, metal=0.0)
    dark = material("Inside", (0.02, 0.02, 0.022), rough=0.7, metal=0.2)

    # ---------------- receiver: a milled aluminium box, ejection port right, loading port under.
    rec = prism_yz("Receiver", [(REC_FRONT, REC_BOT), (REC_FRONT, REC_TOP - 3), (REC_FRONT - 5, REC_TOP),
                                (REC_REAR + 32, REC_TOP), (REC_REAR, REC_TOP - 10), (REC_REAR, REC_BOT)],
                   -REC_HW, REC_HW, anod)
    bevel(rec, 2.5)
    cut(rec, box("cutter", 6.0, 30.0, -80.0, -6.0, -9.0, 13.0, dark))         # ejection port
    cut(rec, box("cutter", -11.5, 11.5, -100.0, -2.0, -60.0, -30.0, dark))    # loading port
    # Groove down the top (the sighting plane).
    groove = box("Groove", -3.0, 3.0, REC_REAR + 34, REC_FRONT - 6, REC_TOP - 0.6, REC_TOP - 0.05, dark)
    rec = join([rec, groove], "Receiver")
    # Elevator (lifter) seen through the loading port.
    elev = box("Elevator", -11.8, 11.8, -92.0, -10.0, -33.0, -31.0, steel)   # wall to wall in the port
    rec = join([rec, elev], "Receiver")

    # ---------------- bolt (rides with the forend; visible through the port).
    bolt = box("Bolt", -10.5, 10.5, -64.0, 0.0, -9.5, 11.5, steel)
    bevel(bolt, 1.0, 1)
    ext = box("Extractor", 10.0, 11.5, -20.0, -2.0, 2.0, 7.0, steel)
    bolt = join([bolt, ext], "Bolt")

    # ---------------- barrel with its bead, the ring clamping it to the tube.
    barrel = cyl("Barrel", BARREL_R, REC_FRONT - 6.0, BARREL_END, blued)
    bore = disk("Bore", 9.25, BARREL_END + 0.3, dark, verts=12)     # the dark muzzle, a flat disc
    bead = bpy.ops.mesh.primitive_uv_sphere_add(radius=1.8 * S, segments=6, ring_count=4,
                                                location=(0, (BARREL_END - 8.0) * S, (BARREL_R + 1.2) * S))
    bead = bpy.context.active_object
    bead.name = "BeadSphere"
    bead.data.materials.append(brass)
    ring_b = cyl("RingB", BARREL_R + 2.2, 398.0, 412.0, blued, verts=10)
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

    # ---------------- trigger group: the housing under the rear of the receiver and a moulded
    # guard, traced from the photo: the rear drops nearly straight into a round corner, a flat
    # bottom 1.4 in below the receiver, and the front slants back down to a tighter corner.
    yr = photo(346, 0)[0] + 2.5                 # centreline of the rear,
    zb = photo(0, 180.5)[1] + 2.5               # the bottom,
    yf = photo(392, 0)[0] - 2.5                 # and the front at the top
    path = [(yr, REC_BOT - 1.0), (yr, zb + 10.0)] + arc_pts((yr + 10.0, zb + 10.0), 10.0, 180.0, 270.0) + \
           arc_pts((-118.0, zb + 6.0), 6.0, 270.0, 341.0) + [(yf, REC_BOT - 1.0)]
    gy0 = path[0][0]
    housing = box("Housing", -8.5, 8.5, REC_REAR + 2.0, photo(400, 0)[0], REC_BOT - 4.0, REC_BOT + 1.0, poly)
    bevel(housing, 2.0, 1)
    loop = sweep("GuardLoop", path, 7.0, 5.0, poly)
    guard = join([housing, loop], "TriggerGuard")
    blade = []
    for i in range(6):
        a = math.radians(-35 + i * 16)
        zc = -46.0 - i * 3.6
        yc = TRIGGER_Y + 3.0 + math.sin(a) * 5.0
        blade.append(box("Blade%d" % i, -2.8, 2.8, yc - 2.2, yc + 2.2, zc - 2.2, zc + 2.2, steel))
    trigger = join(blade, "Trigger")
    # Tang safety on top at the rear, action release lever behind the guard (left).
    safety = box("Safety", -5.0, 5.0, REC_REAR + 18.0, REC_REAR + 30.0, REC_TOP - 1.0, REC_TOP + 3.0, poly)
    bevel(safety, 1.0, 1)
    release = box("Release", -10.5, -7.0, gy0 - 10.0, gy0 - 2.0, -50.0, -43.0, steel)
    rec = join([rec, release], "Receiver")

    # ---------------- stock: the standard synthetic one, its outline traced point by point from
    # the photo (photo() converts). The top falls away from the tang to a low point at the
    # wrist, rises a touch at the comb nose and runs back with a little drop to the heel.
    # Underneath: the wrist runs back from the guard, drops steeply into a semi-pistol-grip
    # hook, comes up into a shallow notch, then a long straight line down to the toe. A
    # thick rubber pad. Built as rounded sections, slim at the wrist.
    pad_y = BUTT_Y + 24.0
    top = [(gy0 - 2.0, REC_TOP - 10), (REC_REAR - 2.0, REC_TOP - 10)] + [photo(x, y) for x, y in (
        (320, 111), (310, 118), (300, 122), (290, 127), (280, 132), (270, 138), (260, 142), (250, 141),
        (240, 137), (230, 137), (220, 138), (200, 140), (160, 143), (120, 145), (80, 149))] + [(pad_y, photo(52, 151)[1])]
    bot = [(gy0 - 2.0, REC_BOT - 1.0)] + [photo(x, y) for x, y in (
        (320, 155), (310, 158), (300, 162), (290, 169), (285, 174), (280, 180), (275, 190), (270, 203),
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

    empty("Muzzle", (0, BARREL_END + 1.0, 0))
    empty("EjectionPort", (REC_HW + 2.0, -42.0, 3.0))
    empty("SightFront", (0, BARREL_END - 8.0, BARREL_R + 3.0))
    empty("SightRear", (0, REC_REAR + 34.0, REC_TOP))

    # Wrist (grip) frame for the arms: front strap from its top behind the guard, down and back.
    ang = 62.0
    dims = {
        "barrel_in": (BARREL_END) / IN,
        "overall_length_in": (BARREL_END + 1.0 - BUTT_Y) / IN,
        "length_of_pull_in": (TRIGGER_Y - BUTT_Y) / IN,
        "receiver_width_in": 2 * REC_HW / IN,
        "sight_front": [0.0, (BARREL_END - 8.0) * S, (BARREL_R + 3.0) * S],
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
