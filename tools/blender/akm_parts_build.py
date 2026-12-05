"""Builds the AKM's swappable parts (one .glb each), in the gun's own space
(akm_build.py: millimetres -> metres, +Y = muzzle, +Z = up, bolt face at Y = 0).

Usage:  python3 akm_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb:

  supp_762     a 7.62x39 can, 190 mm long and 46 mm across, on the 14x1 left-hand thread
               in place of the slant brake. Modelled from its back face (the muzzle slot's
               `at`, the thread's start at the front sight base).
  mount_ak     a side-rail optic mount: it clamps on the dovetail rail down the left of
               the receiver and holds a Picatinny rail over the top cover, 44 mm above
               the bore. Angular: flat plates, chamfered edges.
"""
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import bevel, box, cyl, join, material, reset, smooth  # noqa: E402
from m1911_build import prism_xz  # noqa: E402
from mp5_build import ring_y  # noqa: E402
from akm_build import Py, REC_HW, REC_TOP  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)

SUPP_LEN, SUPP_R = 190.0, 23.0
RAIL_TOP = 44.0               # the mount's rail top over the bore: the optic slot's `at` height
RAIL_Y0, RAIL_Y1 = Py(188.0), Py(252.0)
SIDE_RAIL_Y0, SIDE_RAIL_Y1 = Py(190.0), Py(250.0)


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    tris = 0
    for o in objs:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    print("part", name, tris, "tris")


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def suppressor():
    reset()
    can = material("CanBlack", (0.045, 0.045, 0.05), rough=0.65, metal=0.35)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    L, R = SUPP_LEN, SUPP_R
    mount = cyl("Mount", 13.0, 0.0, 16.0, can, verts=16)
    shoulder = ring_y("Shoulder", R, 12.0, 14.0, 22.0, 0.0, can, seg=20)
    body = cyl("Body", R, 22.0, L - 5.0, can, verts=20)
    grooves = [ring_y("Groove%d" % k, R + 0.6, R - 0.4, 40.0 + k * 40.0, 43.0 + k * 40.0, 0.0, can, seg=20) for k in range(3)]
    cap = ring_y("Cap", R, 5.5, L - 5.0, L, 0.0, can, seg=20)
    bore = cyl("Bore", 5.5, L - 3.0, L + 0.1, dark, verts=10)
    back = cyl("Back", 13.0, -0.1, 0.0, dark, verts=12)
    ob = join([mount, shoulder, body, cap, bore, back] + grooves, "Suppressor")
    smooth(ob, 40.0)
    export("supp_762", [ob])


def side_mount():
    reset()
    steel = material("MountSteel", (0.06, 0.062, 0.068), rough=0.5, metal=0.5)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    x_out = -REC_HW - 4.0
    # Clamp on the dovetail rail (left side), its lever.
    clamp = prism_xz("Clamp", [(x_out - 8.0, -2.0), (x_out, -2.0), (x_out + 1.5, 0.5), (x_out + 1.5, 13.5), (x_out, 16.0),
                               (x_out - 8.0, 16.0)], SIDE_RAIL_Y0, SIDE_RAIL_Y1, steel)
    bevel(clamp, 0.8, 1)
    lever = box("Lever", x_out - 11.0, x_out - 8.0, SIDE_RAIL_Y0 + 8.0, SIDE_RAIL_Y0 + 40.0, 2.0, 8.0, steel)
    bevel(lever, 0.6, 1)
    # The arm up the side and over the top cover, clear of it.
    arm = prism_xz("Arm", [(x_out - 8.0, 14.0), (x_out - 2.0, 14.0), (x_out - 2.0, RAIL_TOP - 9.0), (-6.0, RAIL_TOP - 9.0),
                           (-6.0, RAIL_TOP - 4.0), (x_out - 8.0, RAIL_TOP - 4.0)], SIDE_RAIL_Y0 + 6.0, SIDE_RAIL_Y1 - 6.0, steel)
    bevel(arm, 0.8, 1)
    deck = box("Deck", -11.5, 11.5, RAIL_Y0, RAIL_Y1, RAIL_TOP - 6.0, RAIL_TOP - 3.0, steel)
    bevel(deck, 0.6, 1)
    spine = box("RailSpine", -7.8, 7.8, RAIL_Y0, RAIL_Y1, RAIL_TOP - 3.0, RAIL_TOP, steel)
    teeth = []
    y, k = RAIL_Y0 + 2.5, 0
    while y + 5.0 <= RAIL_Y1:
        teeth.append(box("Tooth%d" % k, -10.6, 10.6, y, y + 5.0, RAIL_TOP - 3.0, RAIL_TOP, steel))
        y += 10.0
        k += 1
    screws = [cyl("Screw%d" % i, 2.2, 0.0, 0.6, dark, verts=8) for i in range(2)]
    for i, sc in enumerate(screws):
        sc.rotation_euler = (0.0, 0.0, 1.5708)
        sc.location = ((x_out - 8.0) * 0.001, (SIDE_RAIL_Y0 + 15.0 + i * 30.0) * 0.001, 7.0 * 0.001)
    ob = flat(join([clamp, lever, arm, deck, spine] + teeth + screws, "SideMount"))
    export("mount_ak", [ob])


if __name__ == "__main__":
    suppressor()
    side_mount()
    print("rail", RAIL_Y0, RAIL_Y1, "top", RAIL_TOP, "cover top", REC_TOP)
