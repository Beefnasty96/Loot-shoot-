"""Builds the Mossberg 500 (12 gauge pump, 18.5 in cylinder-bore barrel, bead sight,
standard synthetic stock, 5 + 1).

Usage:  python3 m500_build.py <asset_dir>
Writes <asset_dir>/m500.blend, m500.glb and m500_dims.json (wrist, trigger and forend
geometry for arms_build.py shotgun, and the sight line for WeaponDB's aim pose).

Real size (Mossberg's figures for the 18.5 in 6-shot): barrel 18.5 in from the bolt
face to the muzzle, length of pull 13.875 in (trigger to butt), overall ~39 in,
receiver 9 in long and 1.25 in wide, magazine tube 1 in across under the barrel,
ribbed forend riding on twin action bars with a 3.5 in stroke.

Conventions as in m1911_build.py: millimetres -> metres, +Y = muzzle, +Z = up,
+X = right, bore on the Y axis, bolt face at Y = 0. glTF export turns this into
Godot's -Z forward.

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
REC_FRONT, REC_REAR = 25.0, -205.0
REC_TOP, REC_BOT, REC_HW = 21.0, -40.0, 16.0
FOREND_Y = (118.0, 340.0)   # at rest; the stroke takes it back 90 mm
FOREND_Z, FOREND_A, FOREND_B = -31.0, 25.0, 20.0
TRIGGER_Y = -160.0
BUTT_Y = TRIGGER_Y - 13.875 * IN   # -512


def cyl(name, r, y0, y1, mat, x=0.0, z=0.0, verts=24):
    """Cylinder along Y."""
    pts = [(x + r * math.cos(2 * math.pi * i / verts), z + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    n = len(pts)
    vs = [(px, y0, pz) for px, pz in pts] + [(px, y1, pz) for px, pz in pts]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob)
    return ob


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
    elev = box("Elevator", -9.0, 9.0, -92.0, -10.0, -33.0, -31.0, steel)
    rec = join([rec, elev], "Receiver")

    # ---------------- bolt (rides with the forend; visible through the port).
    bolt = box("Bolt", -10.5, 10.5, -64.0, 0.0, -9.5, 11.5, steel)
    bevel(bolt, 1.0, 1)
    ext = box("Extractor", 10.0, 11.5, -20.0, -2.0, 2.0, 7.0, steel)
    bolt = join([bolt, ext], "Bolt")

    # ---------------- barrel with its bead, the ring clamping it to the tube.
    barrel = cyl("Barrel", BARREL_R, REC_FRONT - 6.0, BARREL_END, blued)
    crown = cyl("Crown", BARREL_R - 1.0, BARREL_END, BARREL_END + 0.8, blued)
    bore = cyl("Bore", 9.25, BARREL_END + 0.81, BARREL_END + 0.9, dark)
    bead = bpy.ops.mesh.primitive_uv_sphere_add(radius=1.8 * S, segments=10, ring_count=6,
                                                location=(0, (BARREL_END - 8.0) * S, (BARREL_R + 1.2) * S))
    bead = bpy.context.active_object
    bead.name = "BeadSphere"
    bead.data.materials.append(brass)
    ring_b = cyl("RingB", BARREL_R + 2.2, 398.0, 412.0, blued)
    ring_t = cyl("RingT", TUBE_R + 2.2, 398.0, 412.0, blued, z=TUBE_Z)
    web = box("RingWeb", -6.0, 6.0, 398.0, 412.0, TUBE_Z, -4.0, blued)
    barrel = join([barrel, crown, bore, bead, ring_b, ring_t, web], "Barrel")

    # ---------------- magazine tube and its cap (sling stud under it).
    tube = cyl("MagTube", TUBE_R, REC_FRONT - 4.0, 405.0, blued, z=TUBE_Z)
    cap = cyl("Cap", TUBE_R + 1.0, 405.0, 432.0, blued, z=TUBE_Z)
    capnose = cyl("CapNose", TUBE_R - 2.0, 432.0, 437.0, blued, z=TUBE_Z)
    stud = box("Stud", -2.5, 2.5, 414.0, 422.0, TUBE_Z - TUBE_R - 7.0, TUBE_Z - TUBE_R + 1.0, steel)
    tube = join([tube, cap, capnose, stud], "MagTube")

    # ---------------- forend: ribbed synthetic round the tube, on twin action bars.
    sec = superellipse(FOREND_A, FOREND_B, FOREND_Z)
    y0, y1 = FOREND_Y
    st = [(y0, 0.86), (y0 + 6, 0.97)]
    ribs = 9
    span0, span1 = y0 + 30.0, y1 - 30.0
    for i in range(ribs * 2 + 1):
        y = span0 + (span1 - span0) * i / (ribs * 2)
        st.append((y - 2.5, 1.0 if i % 2 == 0 else 0.94))
        st.append((y + 2.5, 1.0 if i % 2 == 0 else 0.94))
    st += [(y1 - 6, 0.97), (y1, 0.88)]
    forend = loft("Forend", sec, st, poly, cz=FOREND_Z)
    bars = [box("Bar%d" % i, s * 12.5 - 1.5, s * 12.5 + 1.5, REC_FRONT - 8.0, y0 + 4.0, TUBE_Z - 3.0, TUBE_Z + 5.0, steel)
            for i, s in enumerate((-1, 1))]
    forend = join([forend] + bars, "Forend")

    # ---------------- trigger group: polymer guard under the rear of the receiver, the blade.
    gy0, gy1 = TRIGGER_Y - 38.0, TRIGGER_Y + 42.0
    guard = [box("GuardFront", -6.0, 6.0, gy1 - 7.0, gy1, -66.0, REC_BOT + 1.0, poly),
             box("GuardBottom", -6.0, 6.0, gy0, gy1, -71.0, -64.0, poly),
             box("GuardRear", -6.0, 6.0, gy0, gy0 + 9.0, -66.0, REC_BOT + 1.0, poly),
             box("GuardTop", -8.0, 8.0, gy0, gy1, REC_BOT - 2.0, REC_BOT + 1.0, poly)]
    for g in guard:
        bevel(g, 1.5, 1)
    guard = join(guard, "TriggerGuard")
    blade = []
    for i in range(4):
        a = math.radians(-20 + i * 14)
        zc = -44.0 - i * 4.5
        yc = TRIGGER_Y + 4.0 + math.sin(a) * 6.0 - i * 1.0
        blade.append(box("Blade%d" % i, -3.0, 3.0, yc - 2.0, yc + 2.0, zc - 2.8, zc + 2.8, steel))
    trigger = join(blade, "Trigger")
    # Tang safety on top at the rear, action release lever behind the guard (left).
    safety = box("Safety", -5.0, 5.0, REC_REAR + 18.0, REC_REAR + 30.0, REC_TOP - 1.0, REC_TOP + 3.0, poly)
    bevel(safety, 1.0, 1)
    release = box("Release", -10.0, -6.0, gy0 - 2.0, gy0 + 8.0, -50.0, -42.0, steel)
    rec = join([rec, release], "Receiver")

    # ---------------- stock: standard synthetic, drop at comb ~1.5 in, at heel ~2.5 in.
    pad_y = BUTT_Y + 22.0
    prof = [(REC_REAR + 2, REC_TOP - 10), (REC_REAR - 40, 2.0), (REC_REAR - 110, -12.0), (pad_y, -37.0),
            (pad_y, -164.0), (-445.0, -144.0), (-380.0, -116.0), (-320.0, -93.0), (-272.0, -74.0),
            (-238.0, -59.0), (-214.0, -47.0), (REC_REAR + 2, REC_BOT + 1)]
    hw = lambda y: 15.5 if y > -215 else min(21.0, 15.5 + (-215 - y) * 0.022)  # noqa: E731
    stock = tapered_prism("Stock", prof, hw, poly)
    bevel(stock, 4.0, 2, 25.0)
    pad_prof = [(pad_y + 1, -36.0), (BUTT_Y, -38.0), (BUTT_Y + 6, -168.0), (pad_y + 1, -165.0)]
    pad = tapered_prism("Pad", pad_prof, lambda y: 21.5, rubber)
    bevel(pad, 3.0, 2, 25.0)

    empty("Muzzle", (0, BARREL_END + 1.0, 0))
    empty("EjectionPort", (REC_HW + 2.0, -42.0, 3.0))
    empty("SightFront", (0, BARREL_END - 8.0, BARREL_R + 3.0))
    empty("SightRear", (0, REC_REAR + 34.0, REC_TOP))

    # Wrist (grip) frame for the arms: front strap from its top behind the guard, down and back.
    ang = 60.0
    dims = {
        "barrel_in": (BARREL_END) / IN,
        "overall_length_in": (BARREL_END + 1.0 - BUTT_Y) / IN,
        "length_of_pull_in": (TRIGGER_Y - BUTT_Y) / IN,
        "receiver_width_in": 2 * REC_HW / IN,
        "sight_front": [0.0, (BARREL_END - 8.0) * S, (BARREL_R + 3.0) * S],
        "sight_rear": [0.0, (REC_REAR + 34.0) * S, REC_TOP * S],
        "wrist_front_top": [-205.0 * S, -43.0 * S],
        "wrist_angle_deg": ang,
        "wrist_depth_m": 46.0 * S,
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
