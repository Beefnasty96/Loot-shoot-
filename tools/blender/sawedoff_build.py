"""Builds a sawed-off side-by-side shotgun (12 gauge): two 12.5 in barrels with the rib
between them and a bead at each end, a boxlock action with its top lever and two
triggers in a round guard, the long walnut forend, and what's left of the stock: a curved
hand's worth of walnut cut off behind the wrist, black tape round the cut end.

Traced from the owner's left-side photo (2388.jpg, the muzzle on the left):
P(x, y) = ((333 - x) * 1.012, (141 - y) * 1.012) mm, the breech at photo x 333 and the
barrels' axis at y 141. That makes it 495 mm (19.5 in) overall. The tape is from the
owner's other photo (2387.jpg).

Units are mm; +Y is the muzzle, +Z up, +X right, the barrels either side of the Y axis,
the breech face at Y = 0. Run: python3 -I tools/blender/sawedoff_build.py <dir>
Writes <dir>/sawedoff.glb and sawedoff_dims.json.

Game nodes: Frame (action, grip, rear trigger), Crane (the hinge pin: the barrels turn
down about it) holding Barrel (with the Muzzle and the sights' markers), ForendWood and
Cylinder (Case0, Case1: the shells in the chambers), Lever, Trigger, EjectionPort.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.012, 333.0, 141.0


def P(x, y):
    return ((X0 - x) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (X0 - x) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(17.0)                # 320 mm: 12.5 in barrels
REAR_Y = PY(506.0)
BX, BR = 9.8, 9.8                  # each barrel's offset and radius
HINGE = P(246.0, 184.0)            # (y, z)
SIGHT_Z = PZ(127.5)
HW = 19.5


def build():
    m = K.mats()
    blued, dark, steel = m["blued"], m["dark"], m["gunmetal"]
    wood = K.material("WalnutStock", (0.36, 0.15, 0.06), rough=0.5, metal=0.0)
    tape = K.material("Rubber", (0.02, 0.02, 0.02), rough=0.9, metal=0.0)
    red = K.material("HullRed", (0.5, 0.05, 0.04), rough=0.6, metal=0.0)

    # ---------------- action: the boxlock with its fences, the guard, the rear trigger.
    action = K.slab("Action", poly([(232, 152), (310, 152), (318, 136), (337, 135), (337, 192), (232, 188)]), HW, blued, bev=2.0, seg=2)
    K.cut(action, K.box("BarrelSeat", -HW - 1.0, HW + 1.0, 0.0, PY(228.0), PZ(152.5), PZ(120.0), dark))
    studs = [K.pin_x("Stud%d" % sx, PY(316), PZ(146), 3.4, min(sx * (HW - 1.0), sx * (HW + 1.6)), max(sx * (HW - 1.0), sx * (HW + 1.6)), steel, 10) for sx in (-1, 1)]
    panel = [K.slab("SidePanel%d" % sx, poly([(246, 158), (300, 158), (306, 170), (300, 183), (246, 182)]), 0.5, steel, bev=0.0, x=sx * (HW + 0.2)) for sx in (-1, 1)]
    guard = K.guard(K.smooth_path(poly([(336, 196), (333, 212), (342, 225), (360, 228), (378, 224), (386, 210), (384, 198)]), 3), 4.0, blued, thick=2.2)
    tang = K.slab("GuardTang", poly([(383, 197), (402, 201), (402, 204), (383, 201)]), 4.0, blued, bev=0.5)
    rear_trig = K.slab("RearTrigger", poly([(362, 193), (367, 193), (366, 205), (369, 216), (366, 217), (362, 206)]), 1.8, blued, bev=0.4, x=-3.0)
    grip = K.soft("GripWood", poly([(336, 137), (350, 143), (375, 148), (400, 160), (440, 180), (470, 209), (503, 240), (506, 244), (490, 256), (470, 258),
                                    (452, 236), (430, 215), (405, 203), (390, 200), (360, 193), (336, 192)]), 17.5, wood, rx=9.0, rz=2.5, keep=lambda p, q: False)
    band = K.soft("Tape", poly([(458, 195), (488, 224), (467, 253), (441, 224)]), 18.3, tape, rx=9.5, rz=2.5, keep=lambda p, q: False)
    pin = K.pin_x("HingePin", HINGE[0], HINGE[1], 4.5, -HW - 0.6, HW + 0.6, steel, verts=12)
    frame = K.join([action, guard, tang, rear_trig, grip, band, pin] + studs + panel, "Frame")

    lever = K.slab("Lever", poly([(322, 134), (345, 136), (362, 139), (372, 141), (373, 147), (364, 147), (345, 141), (322, 138)]), 3.6, blued, bev=1.0)
    K.pivot(lever, (0.0, PY(330.0), PZ(136.0)))

    # ---------------- barrels (they hinge down), rib, beads, the forend.
    tubes, bores = [], []
    for sx in (-1, 1):
        tubes.append(K.cyl("Tube%d" % sx, BR, 0.0, MUZZLE_Y, blued, x=sx * BX, verts=16))
        bores.append(K.cyl("Bore%d" % sx, BR - 1.5, MUZZLE_Y - 10.0, MUZZLE_Y + 0.15, dark, x=sx * BX, verts=12))
        bores.append(K.cyl("Chamber%d" % sx, BR - 1.2, -0.15, 6.0, dark, x=sx * BX, verts=12))
    rib = K.slab("Rib", poly([(18, 133.5), (333, 133.5), (333, 138), (18, 138)]), 3.4, blued, bev=0.4)
    under = K.slab("UnderRib", poly([(18, 145), (333, 145), (333, 150.5), (18, 150.5)]), 3.6, blued, bev=0.4)
    lug = K.slab("Lug", poly([(232, 150), (328, 150), (328, 178), (252, 186), (236, 186)]), 6.5, steel, bev=0.8)
    beads = [K.slab("Bead%d" % i, poly([(x - 2.5, 133.5), (x - 1.5, 127.5), (x + 1.5, 127.5), (x + 2.5, 133.5)]), 1.6, steel, bev=0.0) for i, x in enumerate((33.0, 300.0))]
    barrel = K.join(tubes + bores + [rib, under, lug] + beads, "Barrel")
    forend = K.soft("ForendWood", poly([(57, 152), (232, 152), (232, 187), (150, 180), (72, 170), (58, 160)]), 18.5, wood, rx=9.0, rz=3.0, keep=K.vertical)
    crane = K.empty("Crane", (0.0, HINGE[0], HINGE[1]))
    for ob in (barrel, forend):
        K.child(ob, crane)
    shells = K.empty("Cylinder", (0.0, 0.0, 0.0))
    K.child(shells, crane)
    for k, sx in enumerate((1, -1)):               # right barrel first (the front trigger)
        head = K.cyl("Head%d" % k, BR - 0.8, -1.8, 9.0, m["brass"], x=sx * BX, verts=14)
        hull = K.cyl("Hull%d" % k, BR - 1.3, 9.0, 60.0, red, x=sx * BX, verts=14)
        primer = K.cyl("Primer%d" % k, 2.4, -2.0, -1.7, m["bright"], x=sx * BX, verts=8)
        case = K.join([head, hull, primer], "Case%d" % k)
        K.child(case, shells)

    trig = K.slab("Trigger", poly([(348, 193), (353, 193), (352, 206), (346, 219), (343, 218), (347, 206)]), 1.8, blued, bev=0.4, x=3.0)
    K.pivot(trig, (3.0, PY(350.0), PZ(193.0)))

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, PY(33.0), SIGHT_Z), (0.0, PY(300.0), SIGHT_Z), (0.0, -30.0, 30.0))
    tf = P(345.0, 208.0)
    ft = P(396.0, 202.0)
    dims = K.base_dims(MUZZLE_Y, REAR_Y, (0.0, PY(33.0), SIGHT_Z), (0.0, PY(300.0), SIGHT_Z), barrel_in=12.5, hinge=[0.0, HINGE[0] * K.S, HINGE[1] * K.S])
    dims.update({
        "wrist_front_top": [ft[0] * K.S, ft[1] * K.S], "wrist_angle_deg": 50.0, "wrist_depth_m": 0.042, "wrist_width_m": 0.035,
        "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [PY(215.0) * K.S, PY(75.0) * K.S], "forend_center_z": PZ(160.0) * K.S,
        "forend_radius_m": 0.02, "forend_travel_m": 0.0,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "sawedoff", dims)
