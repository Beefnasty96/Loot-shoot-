"""Builds a sawed-off side-by-side shotgun (12 gauge): two 11 in barrels with the rib
between them and a brass bead, a boxlock action with its top lever and two triggers, a
short walnut forend, and what's left of the stock: a hand's worth of walnut cut off
behind the wrist.

No maker's figures: this one was cut down in somebody's garage. 11 in (280 mm) barrels,
19.5 in (495 mm) overall, about 5 lb.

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
MUZZLE_Y = 280.0
REAR_Y = MUZZLE_Y - 495.0          # -215
BX, BR = 11.6, 10.8                # each barrel's offset and radius
HINGE = (24.0, -17.0)              # (y, z)
SIGHT_Z = 15.0
HW = 23.0


def build():
    m = K.mats()
    blued, dark, wood, steel = m["blued"], m["dark"], m["walnut"], m["gunmetal"]
    red = K.material("HullRed", (0.5, 0.05, 0.04), rough=0.6, metal=0.0)

    # ---------------- action: the boxlock, the fences behind the breeches, the tang.
    action = K.slab("Action", [(-78.0, -26.0), (-6.0, -30.0), (HINGE[0] + 6.0, -26.0), (HINGE[0] + 6.0, -12.0), (0.0, -12.0), (0.0, 12.0), (-10.0, 13.0),
                               (-34.0, 8.0), (-78.0, 2.0)], HW, steel, bev=2.0)
    fences = [K.cyl("Fence%d" % sx, BR + 1.6, -12.0, 0.0, steel, x=sx * BX, verts=14) for sx in (-1, 1)]
    groove = K.box("SightGroove", -2.0, 2.0, -40.0, 0.5, 11.0, 14.0, dark)
    K.cut(action, groove)
    guard = K.guard([(-16.0, -29.0), (-18.0, -52.0), (-30.0, -60.0), (-64.0, -60.0), (-80.0, -44.0), (-84.0, -28.0)], 5.0, steel, thick=3.0)
    rear_trig = K.slab("RearTrigger", [(-58.0, -27.0), (-52.0, -27.0), (-52.0, -40.0), (-47.0, -52.0), (-51.0, -52.0), (-57.0, -40.0)], 2.4, blued, bev=0.5, x=-3.5)
    # The wrist and the stub of the stock.
    grip = K.soft("GripWood", [(-76.0, 4.0), (-110.0, -6.0), (-150.0, -30.0), (-188.0, -66.0), (REAR_Y, -100.0), (REAR_Y + 30.0, -122.0), (-150.0, -92.0),
                               (-108.0, -52.0), (-76.0, -28.0)], 19.0, wood, rx=11.0, rz=8.0, keep=K.vertical)
    frame = K.join([action, guard, rear_trig, grip] + fences, "Frame")

    lever = K.slab("Lever", [(-52.0, 3.0), (-8.0, 10.0), (-6.0, 15.0), (-20.0, 15.5), (-54.0, 8.0)], 3.4, blued, bev=1.0)
    K.pivot(lever, (0.0, -12.0, 12.0))

    # ---------------- barrels (they hinge down), rib, bead, the forend iron and wood.
    tubes, bores = [], []
    for sx in (-1, 1):
        tubes.append(K.cyl("Tube%d" % sx, BR, 0.0, MUZZLE_Y, blued, x=sx * BX, verts=16))
        bores.append(K.cyl("Bore%d" % sx, BR - 1.6, MUZZLE_Y - 10.0, MUZZLE_Y + 0.15, dark, x=sx * BX, verts=12))
        bores.append(K.cyl("Chamber%d" % sx, BR - 1.2, -0.15, 6.0, dark, x=sx * BX, verts=12))
    rib = K.slab("Rib", [(0.0, 6.0), (MUZZLE_Y - 2.0, 6.0), (MUZZLE_Y - 2.0, 11.5), (0.0, 12.5)], 3.6, blued, bev=0.5)
    under = K.slab("UnderRib", [(0.0, -12.0), (MUZZLE_Y - 2.0, -9.0), (MUZZLE_Y - 2.0, -5.0), (0.0, -5.0)], 4.0, blued, bev=0.5)
    lug = K.slab("Lug", [(4.0, -12.0), (HINGE[0] + 5.0, -12.0), (HINGE[0] + 5.0, -24.0), (8.0, -24.0)], 7.0, steel, bev=0.8)
    bead = K.cyl("Bead", 1.9, MUZZLE_Y - 14.0, MUZZLE_Y - 9.0, m["brass"], z=SIGHT_Z - 1.9, verts=10)
    barrel = K.join(tubes + bores + [rib, under, lug, bead], "Barrel")
    forend = K.soft("ForendWood", [(HINGE[0] + 8.0, -30.0), (176.0, -24.0), (190.0, -12.0), (190.0, -5.0), (HINGE[0] + 8.0, -5.0)], 22.0, wood,
                    rx=10.0, rz=8.0, keep=K.vertical)
    iron = K.pin_x("HingePin", HINGE[0], HINGE[1], 5.5, -HW - 0.6, HW + 0.6, steel, verts=12)
    crane = K.empty("Crane", (0.0, HINGE[0], HINGE[1]))
    for ob in (barrel, forend):
        K.child(ob, crane)
    shells = K.empty("Cylinder", (0.0, 0.0, 0.0))
    K.child(shells, crane)
    for k, sx in enumerate((1, -1)):               # right barrel first (the front trigger)
        head = K.cyl("Head%d" % k, BR - 0.6, -1.8, 9.0, m["brass"], x=sx * BX, verts=14)
        hull = K.cyl("Hull%d" % k, BR - 1.3, 9.0, 60.0, red, x=sx * BX, verts=14)
        primer = K.cyl("Primer%d" % k, 2.6, -2.0, -1.7, m["bright"], x=sx * BX, verts=8)
        case = K.join([head, hull, primer], "Case%d" % k)
        K.child(case, shells)
    frame = K.join([frame, iron], "Frame")

    trig = K.trigger((-36.0, -28.0), blued, length=24.0, hw=2.4, sweep_fwd=5.0)
    for v in trig.data.vertices:
        v.co.x += 3.5 * K.S

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, MUZZLE_Y - 12.0, SIGHT_Z), (0.0, -30.0, SIGHT_Z), (0.0, -30.0, 30.0))
    tf = (-31.0, -44.0)
    dims = K.base_dims(MUZZLE_Y, REAR_Y, (0.0, MUZZLE_Y - 12.0, SIGHT_Z), (0.0, -30.0, SIGHT_Z), barrel_in=11.0, hinge=[0.0, HINGE[0] * K.S, HINGE[1] * K.S])
    dims.update({
        "wrist_front_top": [-88.0 * K.S, -30.0 * K.S], "wrist_angle_deg": 46.0, "wrist_depth_m": 0.042, "wrist_width_m": 0.036,
        "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [(HINGE[0] + 14.0) * K.S, 184.0 * K.S], "forend_center_z": -8.0 * K.S,
        "forend_radius_m": 0.022, "forend_travel_m": 0.0,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "sawedoff", dims)
