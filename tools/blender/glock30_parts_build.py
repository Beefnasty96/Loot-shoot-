"""Builds the Glock 30's swappable parts (one .glb each), in the gun's own space
(glock30_build.py: millimetres -> metres, +Y = muzzle, +Z = up, breech face at Y = 0).
Both ride the slide (their slots have parent = "Slide", whose origin is at 0).

Usage:  python3 glock30_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb:

  barrel_g30_threaded  a 4.4 in barrel: the same hood and tube, 15 mm longer, the last
                       13 mm cut with the .578-28 thread the .45 can screws onto.
  plate_g30_rmr        the adapter plate that goes in the optic cut in place of the cover
                       plate, with the pistol red dot's footprint (rds_pistol, built by
                       optics_build.py) on top.
"""
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import bevel, box, cyl, join, material, reset, smooth  # noqa: E402
from glock30_build import MUZZLE_Y, SLIDE_TOP  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)

THREADED_MUZZLE = MUZZLE_Y + 15.0       # 110.6 mm: 4.35 in
THREAD_Y0 = THREADED_MUZZLE - 13.0
PLATE_TOP = SLIDE_TOP - 0.1             # the plate's top: where the dot sits (the optic slot's `at` height)
CUT_Y0, CUT_Y1 = -54.0, -21.0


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


def threaded_barrel():
    reset()
    steel = material("BarrelSteel", (0.1, 0.1, 0.105), rough=0.45, metal=0.7)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    hood = box("Hood", -7.6, 7.6, 0.0, 41.0, -7.0, SLIDE_TOP - 1.3, steel)
    bevel(hood, 1.0, 1)
    lug = box("Lug", -6.0, 6.0, 4.0, 22.0, -15.0, -7.0, steel)
    tube = cyl("Tube", 7.5, 38.0, THREAD_Y0, steel, verts=20)
    thread = cyl("Thread", 6.9, THREAD_Y0, THREADED_MUZZLE, steel, verts=20)
    ridges = [cyl("Ridge%d" % k, 7.35, THREAD_Y0 + 0.8 + k * 1.8, THREAD_Y0 + 1.7 + k * 1.8, steel, verts=20) for k in range(7)]
    bore = cyl("Bore", 5.7, THREADED_MUZZLE - 3.0, THREADED_MUZZLE + 0.1, dark, verts=14)
    ob = join([hood, lug, tube, thread, bore] + ridges, "ThreadedBarrel")
    smooth(ob, 40.0)
    export("barrel_g30_threaded", [ob])


def rmr_plate():
    reset()
    steel = material("GlockSlide", (0.035, 0.036, 0.04), rough=0.55, metal=0.5)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    plate = box("Plate", -10.0, 10.0, CUT_Y0, CUT_Y1, SLIDE_TOP - 2.1, PLATE_TOP, steel)
    bevel(plate, 0.6, 1)
    # The dot's recoil bosses and two screw heads at the plate's ends.
    bosses = [cyl("Boss%d" % k, 1.6, 0.0, 1.2, steel, verts=8) for k in range(2)]
    for k, b in enumerate(bosses):
        b.rotation_euler = (1.5708, 0.0, 0.0)
        b.location = (0.0, ((CUT_Y0 + CUT_Y1) / 2.0 + (-15.0 if k == 0 else 15.0)) * 0.001, PLATE_TOP * 0.001)
    screws = [box("Screw%d" % k, -1.6, 1.6, y - 1.6, y + 1.6, PLATE_TOP - 0.2, PLATE_TOP + 0.1, dark) for k, y in enumerate((CUT_Y0 + 2.5, CUT_Y1 - 2.5))]
    ob = join([plate] + bosses + screws, "AdapterPlate")
    export("plate_g30_rmr", [ob])


if __name__ == "__main__":
    threaded_barrel()
    rmr_plate()
    print("thread at", THREAD_Y0, "muzzle", THREADED_MUZZLE, "plate top", PLATE_TOP)
