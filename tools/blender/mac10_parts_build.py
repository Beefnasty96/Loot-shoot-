"""Builds the MAC-10's swappable parts (one .glb each), in the gun's own space
(mac10_build.py: millimetres -> metres, +Y = muzzle, +Z = up, bolt face at Y = 0).

Usage:  python3 mac10_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb:

  supp_mac10   the long Sionics-style can: 54 mm across, 291 mm long, screwed onto the
               barrel's thread. Modelled from its back face (it sits at the muzzle slot's
               `at`, the start of the thread), a Nomex-style sleeve over most of it.
  strap_mac10  the nylon strap: a loop of webbing from the hook under the front plate
               down and back to the front of the trigger guard - the support hand
               holds the gun by it.
  rail_mac10   a see-through clamp-on mount: plates on the receiver's sides, a bridge
               over the cocking knob's path and a Picatinny rail on top 50 mm over the
               bore. The iron sight line (35 mm) passes under it.
"""
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import bevel, box, cyl, disk, join, material, reset, sweep  # noqa: E402
from mp5_build import ring_y  # noqa: E402
from mac10_build import P, Py, Pz, REC_HW, REC_TOP, THREAD_Y0  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)

SUPP_LEN, SUPP_R = 291.0, 27.0
RAIL_TOP = 50.0            # the mount's rail top over the bore: the optic slot's `at` height
RAIL_Y0, RAIL_Y1 = -44.0, 70.0
OPTIC_Y = 12.0             # optic slot: about the middle of the rail
STRAP_Y = 66.0             # where the strap hangs lowest (the left hand's grip)
STRAP_Z = -74.0


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    tris = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("part", name, tris, "tris")


def mats():
    return dict(
        steel=material("MacGray", (0.085, 0.087, 0.09), rough=0.6, metal=0.4),
        can=material("CanBlack", (0.05, 0.05, 0.055), rough=0.7, metal=0.3),
        sleeve=material("Sleeve", (0.13, 0.12, 0.09), rough=0.95, metal=0.0),
        nylon=material("Nylon", (0.035, 0.035, 0.035), rough=0.9, metal=0.0),
        dark=material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2),
    )


def suppressor():
    reset()
    m = mats()
    L, R = SUPP_LEN, SUPP_R
    collar = cyl("Collar", 13.0, 0.0, 14.0, m["can"], verts=16)                  # threads on here
    shoulder = ring_y("Shoulder", R, 12.0, 14.0, 20.0, 0.0, m["can"], seg=24)
    body = cyl("Body", R, 20.0, L - 6.0, m["can"], verts=24)
    sleeve = cyl("Sleeve", R + 1.4, 34.0, L - 26.0, m["sleeve"], verts=24)
    bands = [ring_y("Band%d" % k, R + 2.0, R + 1.0, y, y + 4.0, 0.0, m["can"], seg=24) for k, y in enumerate((32.0, L - 28.0))]
    cap = ring_y("Cap", R, 6.5, L - 6.0, L, 0.0, m["can"], seg=24)
    bore = disk("Bore", 6.6, L - 4.0, m["dark"], verts=12)
    back = disk("Back", 13.0, 0.0, m["dark"], verts=16)
    export("supp_mac10", [join([collar, shoulder, body, sleeve, cap, bore, back] + bands, "Suppressor")])


def strap():
    reset()
    m = mats()
    # Webbing 25 mm wide: off the hook under the front plate, sagging into a loop, back up
    # to a steel loop on the front of the trigger guard.
    path = [P(304.0, 107.0), (Py(304.0) - 4.0, -50.0), (STRAP_Y + 18.0, STRAP_Z + 4.0), (STRAP_Y + 6.0, STRAP_Z),
            (STRAP_Y - 8.0, STRAP_Z), (STRAP_Y - 20.0, STRAP_Z + 3.0), (Py(231.0), -52.0), P(229.0, 100.0)]
    band = sweep("Strap", path, 25.0, 2.2, m["nylon"])
    clip = box("Clip", -7.0, 7.0, Py(304.0) - 3.0, Py(304.0) + 3.0, Pz(110.0), Pz(104.0), m["steel"])
    loop = box("GuardLoop", -6.0, 6.0, Py(229.0) - 2.0, Py(229.0) + 2.0, Pz(104.0), Pz(98.0), m["steel"])
    buckle = box("Buckle", -14.0, 14.0, STRAP_Y + 22.0, STRAP_Y + 27.0, STRAP_Z + 3.0, STRAP_Z + 9.0, m["steel"])
    bevel(buckle, 1.0, 1)
    export("strap_mac10", [join([band, clip, loop, buckle], "Strap")])


def rail_mount():
    reset()
    m = mats()
    top = REC_TOP
    objs = []
    # Side plates on the upper receiver (screwed through its sides), clear of the port's
    # front edge on the right.
    for s, sg in (("L", -1.0), ("R", 1.0)):
        x0, x1 = sorted((sg * (REC_HW + 0.2), sg * (REC_HW + 3.0)))
        y0 = RAIL_Y0 if sg < 0 else 2.0
        objs.append(box("Plate" + s, x0, x1, y0, RAIL_Y1, 4.0, top + 2.0, m["steel"]))
        # The bridge's side walls up to the deck: outside the sight line's cone.
        w0, w1 = sorted((sg * 10.5, sg * (REC_HW + 3.0)))
        objs.append(box("Wall" + s, w0, w1, y0, RAIL_Y1, top + 2.0, RAIL_TOP - 6.0, m["steel"]))
        for k in range(2):
            yy = y0 + 12.0 + k * (RAIL_Y1 - y0 - 24.0)
            objs.append(cyl("Screw%s%d" % (s, k), 3.0, 0.0, 1.2, m["dark"], verts=10))
            objs[-1].rotation_euler = (0.0, 0.0, -1.5708 * sg)
            objs[-1].location = (sg * (REC_HW + 3.0) * 0.001, yy * 0.001, (top - 10.0) * 0.001)
    # Picatinny rail: a 15.6 mm spine and the 21.2 mm crown in 5 mm teeth at 10 mm pitch.
    objs.append(box("RailBase", -REC_HW - 3.0, REC_HW + 3.0, RAIL_Y0, RAIL_Y1, RAIL_TOP - 6.0, RAIL_TOP - 3.0, m["steel"]))
    objs.append(box("RailSpine", -7.8, 7.8, RAIL_Y0, RAIL_Y1, RAIL_TOP - 3.0, RAIL_TOP, m["steel"]))
    y = RAIL_Y0 + 2.5
    k = 0
    while y + 5.0 <= RAIL_Y1:
        objs.append(box("Tooth%d" % k, -10.6, 10.6, y, y + 5.0, RAIL_TOP - 3.0, RAIL_TOP, m["steel"]))
        y += 10.0
        k += 1
    export("rail_mac10", [join(objs, "RailMount")])


if __name__ == "__main__":
    suppressor()
    strap()
    rail_mount()
    print("supp at", THREAD_Y0)
