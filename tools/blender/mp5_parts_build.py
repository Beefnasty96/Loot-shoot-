"""Builds the MP5A4's swappable parts (one .glb each), in the gun's own space
(mp5_build.py: millimetres -> metres, +Y = muzzle, +Z = up, bolt face at Y = 0).

Usage:  python3 mp5_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb:

  supp_mp5             3-lug quick-detach can, 40 mm across, 200 mm long. Modelled from its
                       back face (it slides over the barrel's lugs, just ahead of the front
                       sight block), so it sits at the muzzle slot's `at`.
  stock_mp5_a3         A3 retractable stock: an end cap on the receiver, two steel struts
                       along its upper sides, a curved butt plate (shown extended).
  claw_mp5             see-through claw mount: feet on the receiver's notches, claws on its
                       sides, a bridge with a Picatinny rail on top 62 mm over the bore. The
                       iron sight line (46.7 mm) passes under the rail between the side walls.
  handguard_mp5_light  wide handguard with a light built into its nose (SureFire-style),
                       pressure pads either side where the thumb and fingers sit.
"""
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import bevel, box, cyl, disk, join, material, reset, ring_loft, superellipse, tapered_prism  # noqa: E402
from mp5_build import REC_HW, SIGHT_Z, P, Py, Pz, ring_y  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)

SUPP_AT = 192.0          # can's back face (mm ahead of the bolt face): the muzzle slot's `at`
SUPP_LEN = 200.0
RAIL_TOP = 62.0          # claw mount's rail top over the bore: the optic slot's `at` height
RAIL_Y0, RAIL_Y1 = -130.0, -10.0
OPTIC_Y = -70.0          # optic slot: the middle of the rail
LIGHT_Z, LIGHT_R = -23.0, 11.0
LIGHT_FRONT = 186.0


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
        steel=material("HKBlack", (0.045, 0.046, 0.05), rough=0.55, metal=0.45),
        can=material("CanBlack", (0.06, 0.06, 0.065), rough=0.7, metal=0.3),
        poly=material("Polymer", (0.035, 0.035, 0.037), rough=0.8, metal=0.0),
        rubber=material("Rubber", (0.025, 0.025, 0.027), rough=0.95, metal=0.0),
        dark=material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2),
        lens=material("Lens", (0.85, 0.88, 0.8), rough=0.05, metal=0.0),
    )


# ------------------------------------------------------------------ suppressor

def suppressor():
    reset()
    m = mats()
    L = SUPP_LEN
    collar = cyl("Collar", 15.5, 0.0, 22.0, m["steel"], verts=14)          # the 3-lug latch housing
    latch = box("Latch", -3.0, 3.0, 4.0, 20.0, 14.5, 18.5, m["steel"])
    step = ring_y("Step", 20.0, 15.0, 22.0, 26.0, 0.0, m["can"], seg=18)
    tube = cyl("Tube", 20.0, 26.0, L - 4.0, m["can"], verts=18)
    cap = ring_y("Cap", 20.0, 5.5, L - 4.0, L, 0.0, m["can"], seg=18)
    bore = disk("Bore", 5.6, L - 3.0, m["dark"], verts=10)
    back = disk("Back", 15.5, 0.0, m["dark"], verts=14)
    s = join([collar, latch, step, tube, cap, bore, back], "Suppressor")
    export("supp_mp5", [s])


# ------------------------------------------------------------------ A3 stock

def stock_a3():
    reset()
    m = mats()
    # End cap over the back of the receiver (where the fixed stock's nose was).
    cap = tapered_prism("EndCap", [P(327.0, 110.5), P(352.0, 112.0), P(352.0, 162.0), P(329.0, 168.0)],
                        lambda y: REC_HW + 1.0, m["poly"])
    bevel(cap, 2.0, 1)
    # Two struts along the upper sides, from the cap back to the butt plate.
    sy0, sy1 = Py(345.0), Py(520.0)
    sz = Pz(121.0)
    struts = [cyl("Strut%s" % s, 4.0, sy1, sy0, m["steel"], x=x, z=sz, verts=8) for s, x in (("L", -12.5), ("R", 12.5))]
    guides = [box("Guide%s" % s, x - 5.0, x + 5.0, Py(352.0), Py(345.0), sz - 5.0, sz + 5.0, m["steel"]) for s, x in (("L", -12.5), ("R", 12.5))]
    yoke = box("Yoke", -17.0, 17.0, Py(526.0), Py(510.0), sz - 7.0, sz + 7.0, m["steel"])
    bevel(yoke, 1.5, 1)
    # Curved butt plate: tall, rubber faced, hooked at the toe.
    plate = tapered_prism("ButtPlate", [P(522.0, 124.0), P(531.0, 127.0), P(534.0, 170.0), P(531.0, 214.0),
                                        P(521.0, 211.0), P(525.0, 170.0)], lambda y: 18.5, m["rubber"])
    bevel(plate, 2.0, 1)
    export("stock_mp5_a3", [join([cap] + struts + guides + [yoke, plate], "StockA3")])


# ------------------------------------------------------------------ claw mount

def claw_mount():
    reset()
    m = mats()
    top = Pz(111.5)                      # receiver top
    objs = []
    for tag, y0, y1 in (("F", RAIL_Y1 - 20.0, RAIL_Y1), ("R", RAIL_Y0, RAIL_Y0 + 20.0)):
        objs.append(box("Foot" + tag, -15.0, 15.0, y0, y1, top, top + 3.5, m["steel"]))
        for s, sg in (("L", -1.0), ("R", 1.0)):
            x0, x1 = sorted((sg * (REC_HW + 0.2), sg * (REC_HW + 3.0)))
            objs.append(box("Claw" + tag + s, x0, x1, y0 + 3.0, y1 - 3.0, top - 7.0, top + 3.5, m["steel"]))
    # Side walls of the bridge: outside the sight line's cone (|x| > 8 mm).
    for s, x0, x1 in (("L", -15.0, -10.5), ("R", 10.5, 15.0)):
        w = box("Wall" + s, x0, x1, RAIL_Y0, RAIL_Y1, top + 3.5, RAIL_TOP - 6.0, m["steel"])
        objs.append(w)
    lever = box("Lever", -(REC_HW + 6.5), -(REC_HW + 3.0), RAIL_Y0 + 4.0, RAIL_Y0 + 40.0, top - 4.0, top + 2.0, m["steel"])
    objs.append(lever)
    # Picatinny rail: a 15.6 mm spine and the 21.2 mm crown in 5 mm teeth at 10 mm pitch.
    objs.append(box("RailBase", -10.6, 10.6, RAIL_Y0, RAIL_Y1, RAIL_TOP - 6.0, RAIL_TOP - 3.0, m["steel"]))
    objs.append(box("RailSpine", -7.8, 7.8, RAIL_Y0, RAIL_Y1, RAIL_TOP - 3.0, RAIL_TOP, m["steel"]))
    y = RAIL_Y0 + 2.5
    k = 0
    while y + 5.0 <= RAIL_Y1:
        objs.append(box("Tooth%d" % k, -10.6, 10.6, y, y + 5.0, RAIL_TOP - 3.0, RAIL_TOP, m["steel"]))
        y += 10.0
        k += 1
    export("claw_mp5", [join(objs, "ClawMount")])


# ------------------------------------------------------------------ light handguard

def handguard_light():
    reset()
    m = mats()
    stations = []
    hy0, hy1 = Py(178.0), Py(56.0)
    for k in range(6):
        t = k / 5.0
        y = hy0 + (hy1 - hy0) * t
        top = Pz(122.0)
        bot = Pz(168.0) + (Pz(160.0) - Pz(168.0)) * t
        hw = 25.5 - 1.5 * t
        k0 = 0.93 if k in (0, 5) else 1.0
        sec = superellipse(hw * k0, (top - bot) / 2.0 * k0, (top + bot) / 2.0, p=3.2, n=16)
        stations.append([(x, y, z) for x, z in sec])
    body = ring_loft("HandguardLight", stations, m["poly"])
    # The lamp: a head under the barrel, out past the front sight block's foot.
    neck = box("Neck", -11.0, 11.0, Py(60.0), LIGHT_FRONT - 10.0, LIGHT_Z - 9.0, LIGHT_Z + 6.0, m["poly"])
    head = cyl("Head", LIGHT_R, Py(60.0), LIGHT_FRONT - 2.0, m["poly"], z=LIGHT_Z, verts=14)
    bezel = ring_y("Bezel", LIGHT_R + 1.5, LIGHT_R - 2.0, LIGHT_FRONT - 10.0, LIGHT_FRONT, LIGHT_Z, m["steel"], seg=14)
    lens = disk("Lens", LIGHT_R - 2.0, LIGHT_FRONT - 1.5, m["lens"], z=LIGHT_Z, verts=14)
    pads = [box("Pad%s" % s, x0, x1, Py(150.0), Py(110.0), Pz(150.0), Pz(132.0), m["rubber"])
            for s, x0, x1 in (("L", -26.5, -24.0), ("R", 24.0, 26.5))]
    export("handguard_mp5_light", [join([body, neck, head, bezel, lens] + pads, "HandguardLight")])


if __name__ == "__main__":
    suppressor()
    stock_a3()
    claw_mount()
    handguard_light()
    print("wrote supp_mp5, stock_mp5_a3, claw_mp5, handguard_mp5_light to", OUT,
          "| supp at %.3f m, rail top %.3f m, optic at z %.3f m, beam at (0, %.3f, %.3f)"
          % (SUPP_AT / 1000.0, RAIL_TOP / 1000.0, -OPTIC_Y / 1000.0, LIGHT_Z / 1000.0, -LIGHT_FRONT / 1000.0))
