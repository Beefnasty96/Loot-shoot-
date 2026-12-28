"""Builds the Benelli M4 Super 90 (12 gauge semi-auto, 18.5 in barrel, ghost-ring sights on a
Picatinny rail, pistol grip, telescoping stock, 7-shell magazine tube).

Usage:  python3 benelli_build.py <asset_dir>
Writes <asset_dir>/benelli.blend, benelli.glb and benelli_dims.json (wrist, trigger and forend
geometry for arms_build.py benelli, and the sight line for WeaponDB's aim pose).

Everything is traced from the user's side-on photo of an M4 with the stock extended: the
silhouette (receiver, rail, ghost ring, pistol grip, stock, forend, tube, front sight) was
extracted point by point (`ph()` converts photo pixels). The photo is 955 px from butt to
muzzle: Benelli's 1,010 mm overall (stock out) makes it 1.0576 mm a pixel, and the muzzle
at x = 957 puts the bolt face at x = 513.6 (18.5 in = 470 mm of barrel). The bore is on
row 110.

Conventions as in m500_build.py: millimetres -> metres, +Y = muzzle, +Z = up, +X = right,
bore on the Y axis, bolt face at Y = 0. glTF export turns this into Godot's -Z forward.

Game nodes: Receiver (with the rail and the ghost ring), Barrel (with the front sight),
MagTube, Forend, Bolt (runs back through the ejection port when it cycles), Trigger,
TriggerGuard, Grip, Safety, Stock, Pad. Markers: Muzzle, EjectionPort, SightFront (the top of
the post), SightRear (the middle of the ghost ring).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m1911_build import S, box, cyl_x, from_data, material, prism_yz, reset  # noqa: E402
from m500_build import (bevel, cut, cyl, disk, empty, join, loft, ring_loft, superellipse, sweep)  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
IN = 25.4

K = 1.0576                   # mm a pixel
X0, Z0 = 513.6, 110.0        # the bolt face and the bore, in photo pixels

BARREL_R = 10.0
BARREL_END = 470.0
TUBE_R, TUBE_Z = 12.7, -28.6
REC_HW = 19.5
REC_TOP = 14.6
REC_BOT = -47.6
RAIL_Y = (-126.5, 5.7)
RAIL_TOP = 24.3
RING_Z = 29.5                # the middle of the ghost ring
RING_Y = (-181.3, -178.8)    # its plate
POST_Z, POST_Y = 32.5, 424.5
FOREND_Y = (12.0, 215.0)
FOREND_Z, FOREND_A, FOREND_B = -24.5, 24.0, 25.9
TRIGGER_Y = -177.3
BUTT_Y = (2.0 - X0) * K      # -541 mm


def ph(x, y):
    """Photo pixel -> (y, z) in mm."""
    return ((x - X0) * K, (Z0 - y) * K)


def poly(pts):
    return [ph(x, y) for x, y in pts]


def cyl_axis(name, p0, p1, r, mat, verts=10, x=0.0):
    """A cylinder between two (y, z) points, round the X-sideways axis (so it can slope)."""
    a, b = Vector(p0), Vector(p1)
    t = (b - a).normalized()
    nrm = Vector((-t.y, t.x))
    vs, faces = [], []
    for c in (a, b):
        for i in range(verts):
            ang = 2 * math.pi * i / verts
            q = c + nrm * (r * math.sin(ang))
            vs.append((x + r * math.cos(ang), q.x, q.y))
    faces += [list(range(verts))[::-1], list(range(verts, 2 * verts))]
    faces += [[i, (i + 1) % verts, verts + (i + 1) % verts, verts + i] for i in range(verts)]
    return from_data(name, vs, faces, mat)


def ring_plate(name, ro, ri, y0, y1, zc, mat, verts=12):
    """A flat annulus facing along Y: the ghost ring itself."""
    vs = []
    for y in (y0, y1):
        for r in (ro, ri):
            vs += [(r * math.cos(2 * math.pi * i / verts), y, zc + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    n = verts
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i])                                                                 # back face (y0)
        faces.append([2 * n + i, 3 * n + i, 3 * n + j, 2 * n + j])                                         # front face (y1)
        faces.append([i, 2 * n + i, 2 * n + j, j])                                                         # outside
        faces.append([n + i, n + j, 3 * n + j, 3 * n + i])                                                 # the hole
    return from_data(name, vs, faces, mat)


def build():
    anod = material("Anodized", (0.05, 0.052, 0.057), rough=0.55, metal=0.3)
    blued = material("Blued", (0.07, 0.074, 0.088), rough=0.35, metal=0.6)
    poly_m = material("Polymer", (0.04, 0.04, 0.043), rough=0.8, metal=0.0)
    steel = material("BoltSteel", (0.6, 0.6, 0.62), rough=0.3, metal=0.85)
    rubber = material("Rubber", (0.028, 0.028, 0.03), rough=0.95, metal=0.0)
    dark = material("Inside", (0.02, 0.02, 0.022), rough=0.7, metal=0.2)

    # ---------------- receiver: a tall box, shoulders sloping back to the stock tube; ejection
    # port on the right (the bolt shows in it), loading port underneath.
    from detail_kit import pin_x, round_prism, vertical
    rec = round_prism("Receiver", poly([(281, 152), (281, 131), (284, 129), (290, 118), (312, 110), (335, 97), (338, 96.2),
                                        (524, 96.2), (524, 155), (300, 155)]), -REC_HW, REC_HW, anod, 6.0, 3.5, keep=vertical)
    cut(rec, box("cutter", 6.0, 26.0, -139.0, -4.0, -8.0, 10.5, dark))          # ejection port
    cut(rec, box("cutter", -9.5, 9.5, -105.0, -28.0, REC_BOT - 1.0, -38.0, dark))  # loading port
    # Picatinny rail: a base and cross bars every 10 mm.
    parts = [rec, box("RailBase", -10.5, 10.5, RAIL_Y[0], RAIL_Y[1], REC_TOP - 0.5, 19.6, anod)]
    y = RAIL_Y[0] + 2.0
    while y + 6.0 <= RAIL_Y[1] + 0.1:
        parts.append(box("Bar", -10.5, 10.5, y, y + 6.0, 19.6, RAIL_TOP, anod))
        y += 10.0
    # Ghost ring: two ears from the photo's outline with the ring between, on a base block.
    ear_pts = poly([(338, 98), (341, 86), (346, 78), (351, 76), (357, 76), (371, 85), (388, 86), (389, 98)])
    for x0, x1 in ((-9.0, -4.5), (4.5, 9.0)):
        parts.append(prism_yz("Ear", ear_pts, x0, x1, anod))
    parts.append(ring_plate("Ring", 6.9, 4.4, RING_Y[0], RING_Y[1], RING_Z, anod))
    parts.append(box("RingBase", -6.5, 6.5, RING_Y[0], RING_Y[1] + 18.0, REC_TOP - 0.5, RING_Z - 6.5, anod))
    # The bolt release button and the cartridge drop lever on the right, and the two
    # pins that hold the trigger group.
    parts.append(pin_x("BoltRelease", -26.0, -19.0, 4.2, REC_HW - 0.6, REC_HW + 1.7, steel, verts=10))
    parts.append(box("DropLever", REC_HW - 0.3, REC_HW + 1.5, -78.0, -62.0, REC_BOT + 2.5, REC_BOT + 7.5, anod))
    for px in (342.0, 391.0):
        parts.append(pin_x("GroupPin", ph(px, 0)[0], REC_BOT + 6.5, 2.2, -REC_HW - 0.5, REC_HW + 0.5, dark, verts=8))
    rec = join(parts, "Receiver")

    # ---------------- bolt (visible through the port; runs back when it cycles) and its handle.
    bolt = cyl("BoltBody", 7.3, -78.0, -4.0, steel, z=1.0, verts=12)
    nose = cyl("BoltNose", 6.0, -4.0, 0.0, steel, z=1.0, verts=12)
    stem = cyl_x("HandleStem", 3.6, 5.0, 19.0, -29.0, 1.0, steel, 8)
    knob = cyl_x("HandleKnob", 5.2, 19.0, 23.0, -29.0, 1.0, steel, 8)
    bolt = join([bolt, nose, stem, knob], "Bolt")

    # ---------------- barrel with its bore, front sight and the clamp to the tube.
    barrel = cyl("Barrel", BARREL_R, 6.0, BARREL_END, blued)
    bore = disk("Bore", 8.4, BARREL_END + 0.3, dark, verts=12)
    ears_f = poly([(906, 100), (908, 92), (912, 80), (919, 78), (926, 80), (930, 87), (935, 89), (943, 100)])
    parts = [barrel, bore, box("SightBase", -6.5, 6.5, 413.0, 455.0, 7.5, 13.0, blued)]
    for x0, x1 in ((-6.5, -4.0), (4.0, 6.5)):
        parts.append(prism_yz("FrontEar", ears_f, x0, x1, blued))
    parts.append(prism_yz("Post", [(418.0, 12.0), (422.0, POST_Z), (427.0, POST_Z), (431.0, 12.0)], -1.0, 1.0, blued))
    parts.append(cyl("ClampB", 11.8, 413.0, 456.0, blued, verts=12))
    parts.append(cyl("RingB", 11.8, 218.0, 244.0, blued, verts=10))
    barrel = join(parts, "Barrel")

    # ---------------- magazine tube: plain tube, a slightly fatter extension sleeve, the clamp ring
    # with the sling loop, and the cap.
    parts = [cyl("Tube", TUBE_R, 6.0, 430.0, blued, z=TUBE_Z),
             cyl("Sleeve", TUBE_R + 0.9, 288.0, 347.0, blued, z=TUBE_Z),
             cyl("RingT", 15.4, 218.0, 244.0, blued, z=TUBE_Z, verts=12),
             cyl("ClampT", 14.8, 428.0, 449.0, blued, z=TUBE_Z, verts=12),
             box("ClampWeb", -6.0, 6.0, 428.0, 449.0, TUBE_Z + 10.0, -8.0, blued),
             box("RingWeb", -6.0, 6.0, 218.0, 244.0, TUBE_Z + 10.0, -8.0, blued),
             box("Sling", -1.4, 1.4, 228.0, 244.0, TUBE_Z - 17.0, TUBE_Z - 13.0, steel),
             box("SlingSide", -1.4, 1.4, 240.0, 244.0, TUBE_Z - 30.0, TUBE_Z - 13.0, steel),
             cyl("Cap", 15.2, 449.0, 466.0, rubber, z=TUBE_Z, verts=14),
             cyl("CapNose", 12.0, 466.0, 470.0, rubber, z=TUBE_Z, verts=12)]
    tube = join(parts, "MagTube")

    # ---------------- forend: a blocky polymer shell round the tube and the lower half of the barrel.
    sec = superellipse(FOREND_A, FOREND_B, FOREND_Z, p=4.2, n=16)
    st = [(FOREND_Y[0], 0.9), (FOREND_Y[0] + 8, 0.98), (60.0, 1.0), (190.0, 1.0), (FOREND_Y[1] - 8, 0.97), (FOREND_Y[1], 0.9)]
    forend = loft("Forend", sec, st, poly_m, cz=FOREND_Z)

    # ---------------- trigger group: the housing under the receiver, a thick moulded guard and the
    # blade, all from the photo; the cross-bolt safety through the front of the housing.
    path = [ph(333, 157), ph(331, 168), ph(334, 175), ph(341, 178.5), ph(358, 179), ph(378, 175.5), ph(388, 168), ph(394, 158)]
    housing = box("Housing", -11.0, 11.0, ph(330, 0)[0], ph(398, 0)[0], -53.0, REC_BOT + 1.0, poly_m)
    bevel(housing, 1.5, 1)
    loop = sweep("GuardLoop", path, 9.0, 6.0, poly_m)
    guard = join([housing, loop], "TriggerGuard")
    blade = []
    for i in range(6):
        a = math.radians(-35 + i * 16)
        zc = -54.0 - i * 2.9
        yc = TRIGGER_Y + 3.0 + math.sin(a) * 5.0
        blade.append(box("Blade%d" % i, -2.8, 2.8, yc - 2.2, yc + 2.2, zc - 2.2, zc + 2.2, steel))
    trigger = join(blade, "Trigger")
    safety = cyl_x("Safety", 3.8, -REC_HW - 2.0, REC_HW + 2.0, ph(406, 0)[0], -41.0, steel, 8)

    # ---------------- pistol grip: the photo's outline, chamfered all round.
    grip = round_prism("Grip", poly([(335, 156), (326, 181), (301, 236), (300, 244), (307, 250), (307, 257), (259, 250), (250, 245),
                                  (249, 237), (277, 185), (277, 180), (271, 171), (266, 168), (262, 156)]), -16.0, 16.0, poly_m,
                       9.0, 5.0)

    # ---------------- stock: a tube sloping back from the receiver to the collar, the cheek riser
    # and the arm down to the butt frame (open window), and a rubber pad.
    stock_tube = cyl_axis("StockTube", ph(290, 136.9), ph(174, 168.2), 11.5, poly_m, verts=12)   # about as thick as the magazine tube
    arm = round_prism("Arm", poly([(190, 160), (187, 172), (185, 176), (158, 184), (67, 207), (60, 212), (56, 175), (75, 172), (130, 168)]),
                      -12.5, 12.5, poly_m, 5.0, 2.5)
    cheek = round_prism("Cheek", poly([(209, 120), (212, 127), (208, 131), (178, 151), (150, 170), (110, 181), (75, 178), (55, 160),
                                       (54, 138), (122, 131)]), -17.0, 17.0, poly_m, 9.0, 5.0)
    butt = round_prism("Butt", poly([(2, 146), (5, 143), (22, 140), (54, 140), (55, 137), (60, 212), (52, 224), (47, 242), (44, 246),
                                     (14, 258), (9, 258), (2, 162)]), -18.5, 18.5, poly_m, 8.0, 4.5, keep=vertical)
    cut(butt, box("window", -30.0, 30.0, ph(41, 0)[0], ph(50, 0)[0], ph(0, 186)[1], ph(0, 153)[1], dark))
    stock = join([stock_tube, arm, cheek, butt], "Stock")
    pad = round_prism("Pad", [(BUTT_Y - 1.0, -40.0), (BUTT_Y + 4.0, -40.0), (ph(9, 0)[0] + 4.0, -155.0), (ph(9, 0)[0] - 1.0, -156.5)],
                      -18.0, 18.0, rubber, 8.0, 4.5, keep=vertical)

    empty("Muzzle", (0, BARREL_END + 1.0, 0))
    empty("EjectionPort", (REC_HW + 2.0, -70.0, 1.0))
    empty("SightFront", (0, POST_Y, POST_Z))
    empty("SightRear", (0, RING_Y[0], RING_Z))

    # Wrist (grip) frame for the arms: the front strap's top behind the guard, down and back.
    ang = 24.4
    ft = ph(326, 181)
    # The eye: 3.3 in behind the ring, on the line through the ring's middle and the post's top.
    eye_y = RING_Y[0] - 85.0
    slope = (POST_Z - RING_Z) / (POST_Y - RING_Y[0])
    eye_z = RING_Z + slope * (eye_y - RING_Y[0])
    dims = {
        "barrel_in": BARREL_END / IN,
        "overall_length_in": (BARREL_END + 1.0 - BUTT_Y) / IN,
        "length_of_pull_in": (TRIGGER_Y - BUTT_Y) / IN,
        "receiver_width_in": 2 * REC_HW / IN,
        "sight_front": [0.0, POST_Y * S, POST_Z * S],
        "sight_rear": [0.0, RING_Y[0] * S, RING_Z * S],
        "aim": [0.0, -eye_z * S, eye_y * S],
        "rail_top_m": RAIL_TOP * S,
        "rail_y": [RAIL_Y[0] * S, RAIL_Y[1] * S],
        "wrist_front_top": [ft[0] * S, ft[1] * S],
        "wrist_angle_deg": ang,
        "wrist_depth_m": 45.0 * S,
        "wrist_width_m": 32.0 * S,
        "trigger_face": [(TRIGGER_Y - 3.0) * S, -58.0 * S],
        "safety": [0.0, ph(406, 0)[0] * S, -41.0 * S],
        "forend_y": [FOREND_Y[0] * S, FOREND_Y[1] * S],
        "forend_center_z": FOREND_Z * S,
        "forend_radius_m": (FOREND_A + FOREND_B) / 2.0 * S,
        "forend_travel_m": 0.0,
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
            print("  ", ob.name, len(ob.data.loop_triangles))
    print(f"Benelli M4: {tris} tris")
    with open(os.path.join(ASSET_DIR, "benelli_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    blend = os.path.join(ASSET_DIR, "benelli.blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "benelli.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    print("wrote", blend, "and benelli.glb", json.dumps(dims))
