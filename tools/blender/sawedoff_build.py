"""Builds a sawed-off side-by-side shotgun (12 gauge): two 12.5 in barrels with the rib
between them and a bead at each end, a boxlock action with its top lever and two
triggers in a round guard, the long walnut forend, and what's left of the stock: a curved
hand's worth of walnut cut off behind the wrist.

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
BX, BR = 12.0, 12.2                  # each barrel's offset and radius
HINGE = P(246.0, 184.0)            # (y, z)
SIGHT_Z = PZ(127.5)
HW = 24.5
BZ = -2.4                          # the tubes sit a little below the trace origin


def build():
    m = K.mats()
    blued, dark, steel = m["blued"], m["dark"], m["gunmetal"]
    wood = K.material("WalnutStock", (0.36, 0.15, 0.06), rough=0.5, metal=0.0)
    red = K.material("HullRed", (0.5, 0.05, 0.04), rough=0.6, metal=0.0)

    # ---------------- action: the boxlock with its fences, the guard, the rear trigger.
    action = K.slab("Action", poly([(232, 154), (308, 154), (312, 140), (318, 132.5), (326, 132), (333, 135), (337, 140), (337, 192), (300, 191), (232, 189)]),
                    HW, blued, bev=2.2, seg=2)
    K.cut(action, K.box("BarrelSeat", -HW - 1.0, HW + 1.0, 0.0, PY(228.0), PZ(154.5), PZ(120.0), dark))
    # The fences: a rounded ball each side where the barrels meet the standing breech.
    studs = [K.ball("Fence%d" % sx, 8.5, (sx * (HW - 7.0), PY(316), PZ(146)), blued) for sx in (-1, 1)] if hasattr(K, "ball") else \
            [K.pin_x("Stud%d" % sx, PY(316), PZ(146), 6.0, min(sx * (HW - 1.0), sx * (HW + 1.2)), max(sx * (HW - 1.0), sx * (HW + 1.2)), blued, 12) for sx in (-1, 1)]
    panel = []
    for sx in (-1, 1):
        panel.append(K.slab("SidePanel%d" % sx, poly([(244, 160), (296, 160), (304, 172), (296, 184), (244, 183)]), 0.5, steel, bev=0.0, x=sx * (HW + 0.2)))
        panel.append(K.slab("PanelDiamond%d" % sx, poly([(258, 172), (272, 165), (286, 172), (272, 179)]), 0.5, blued, bev=0.0, x=sx * (HW + 0.5)))
        panel += [K.pin_x("ActionPin%d_%d" % (sx, i), PY(x), PZ(y), 1.8, min(sx * (HW - 0.5), sx * (HW + 0.7)), max(sx * (HW - 0.5), sx * (HW + 0.7)), steel, 8)
                  for i, (x, y) in enumerate([(322, 162), (326, 184), (240, 176)])]
    guard = K.guard(K.smooth_path(poly([(338, 194), (334, 205), (336, 216), (344, 224), (358, 228), (374, 228), (385, 223), (390.5, 213), (392, 203), (396, 200)]), 3),
                    5.0, blued, thick=2.6)
    tang = K.slab("GuardTang", poly([(390, 199), (408, 202), (408, 205.5), (390, 203)]), 5.0, blued, bev=0.5)
    rear_trig = K.slab("RearTrigger", K.curve(poly([(366, 194), (366, 194), (371, 194), (371, 194), (371, 206), (374, 216), (373, 224), (373, 224), (369, 216), (366.5, 206)]), 3),
                       1.9, blued, bev=0.3, x=-3.4)
    g = [(336, 138), (336, 138), (352, 143), (374, 149.5), (400, 158), (422, 165), (442, 174), (462, 186), (480, 201), (494, 217), (504, 233), (508, 242),
         (504, 251), (490, 258), (474, 262), (474, 262), (466, 256), (458, 241), (446, 225), (432, 214), (416, 208), (398, 204), (370, 197), (336, 193), (336, 193)]
    grip = K.soft("GripWood", K.curve(poly(g), 3), 19.5, wood, rx=12.0, rz=2.5, seg=4, keep=lambda p, q: False)
    # Black tape round the cut end, as in the owner's other photo (2387.jpg).
    tape = K.material("Rubber", (0.02, 0.02, 0.02), rough=0.9, metal=0.0)
    band = K.soft("Tape", K.curve(poly([(466, 187), (466, 187), (482, 200), (496, 216), (496, 216), (474, 258), (474, 258), (466, 254), (457, 238), (448, 226), (448, 226)]), 2),
                  20.3, tape, rx=12.5, rz=2.6, seg=4, keep=lambda p, q: False)
    pin = K.pin_x("HingePin", HINGE[0], HINGE[1], 4.5, -HW - 0.6, HW + 0.6, steel, verts=12)
    frame = K.join([action, guard, tang, rear_trig, grip, band, pin] + studs + panel, "Frame")

    lever = K.slab("Lever", K.curve(poly([(324, 131.5), (324, 131.5), (345, 134), (362, 137.5), (370, 137), (376, 136.5), (381, 140), (381, 145), (377, 148.5), (371, 148), (366, 144), (345, 139.5), (324, 136), (324, 136)]), 3), 4.2, blued, bev=0.8)
    K.pivot(lever, (0.0, PY(330.0), PZ(136.0)))

    # ---------------- barrels (they hinge down), rib, beads, the forend.
    tubes, bores = [], []
    for sx in (-1, 1):
        tubes.append(K.cyl("Tube%d" % sx, BR, 0.0, MUZZLE_Y, blued, x=sx * BX, z=BZ, verts=18))
        bores.append(K.cyl("Bore%d" % sx, BR - 2.0, MUZZLE_Y - 10.0, MUZZLE_Y + 0.15, dark, x=sx * BX, z=BZ, verts=12))
        bores.append(K.cyl("Chamber%d" % sx, BR - 1.6, -0.15, 6.0, dark, x=sx * BX, z=BZ, verts=12))
    rib = K.slab("Rib", poly([(18, 131.0), (318, 131.0), (318, 138), (18, 138)]), 3.6, blued, bev=0.4)
    under = K.slab("UnderRib", poly([(18, 147), (318, 147), (318, 153.5), (18, 153.5)]), 3.8, blued, bev=0.4)
    lug = K.slab("Lug", poly([(232, 150), (318, 150), (318, 178), (252, 186), (236, 186)]), 6.5, steel, bev=0.8)
    beads = [K.slab("Bead%d" % i, poly([(x - 2.5, 131.5), (x - 1.5, 127.5), (x + 1.5, 127.5), (x + 2.5, 131.5)]), 1.6, steel, bev=0.0) for i, x in enumerate((33.0, 300.0))]
    barrel = K.join(tubes + bores + [rib, under, lug] + beads, "Barrel")
    forend = K.soft("ForendWood", K.curve(poly([(232, 155), (232, 155), (232, 190), (232, 190), (150, 184.5), (90, 179), (70, 175), (60, 169), (56, 161), (58, 155), (58, 155)]), 3), 23.5, wood, rx=14.0, rz=3.0, seg=4, keep=lambda p, q: False)
    crane = K.empty("Crane", (0.0, HINGE[0], HINGE[1]))
    for ob in (barrel, forend):
        K.child(ob, crane)
    shells = K.empty("Cylinder", (0.0, 0.0, 0.0))
    K.child(shells, crane)
    for k, sx in enumerate((1, -1)):               # right barrel first (the front trigger)
        head = K.cyl("Head%d" % k, BR - 2.2, 0.2, 9.0, m["brass"], x=sx * BX, z=BZ, verts=14)
        hull = K.cyl("Hull%d" % k, BR - 2.6, 9.0, 60.0, red, x=sx * BX, z=BZ, verts=14)
        primer = K.cyl("Primer%d" % k, 2.4, 0.05, 0.2, m["bright"], x=sx * BX, z=BZ, verts=8)
        case = K.join([head, hull, primer], "Case%d" % k)
        K.child(case, shells)

    trig = K.slab("Trigger", K.curve(poly([(352, 194), (352, 194), (357, 194), (357, 194), (356, 206), (352, 215), (346, 222), (344, 220), (344, 220), (349, 213), (352, 205)]), 3), 1.9, blued, bev=0.3, x=3.4)
    K.pivot(trig, (3.4, PY(354.0), PZ(194.0)))

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, PY(33.0), SIGHT_Z), (0.0, PY(300.0), SIGHT_Z), (0.0, -30.0, 30.0))
    tf = P(345.0, 208.0)
    ft = P(396.0, 202.0)
    dims = K.base_dims(MUZZLE_Y, REAR_Y, (0.0, PY(33.0), SIGHT_Z), (0.0, PY(300.0), SIGHT_Z), barrel_in=12.5, hinge=[0.0, HINGE[0] * K.S, HINGE[1] * K.S])
    dims.update({
        "wrist_front_top": [ft[0] * K.S, ft[1] * K.S], "wrist_angle_deg": 50.0, "wrist_depth_m": 0.042, "wrist_width_m": 0.039,
        "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [PY(215.0) * K.S, PY(75.0) * K.S], "forend_center_z": PZ(160.0) * K.S,
        "forend_radius_m": 0.024, "forend_travel_m": 0.0,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "sawedoff", dims)
