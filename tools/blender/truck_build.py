"""Builds the pickup truck parked at the cabin and at the strip mall (the drive between
them): an early-2000s full-size, extended cab, long bed, no brand. Angular: flat panels,
chamfered edges. Sized like the real thing: 5.6 m long, 2.0 m wide, 1.85 m tall,
3.5 m wheelbase, 31 in tyres.

Usage:  python3 truck_build.py <repo_root>
Writes assets/vehicles/truck/truck.glb (+Y = front in Blender: the game sees -Z
forward; the origin is on the ground under the middle of the wheelbase).
"""
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, smooth  # noqa: E402
from m1911_build import prism_xz  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "vehicles", "truck")

M = 1000.0          # the helpers work in mm
HW = 1000.0         # body half width
WB = 3500.0         # wheelbase
FRONT_AX, REAR_AX = WB / 2.0, -WB / 2.0
TYRE_R, TYRE_W = 395.0, 270.0
TRACK = 1700.0


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def wheel(name, y, sx, tyre, rim, hub):
    """A tyre centred on the track, the rim and hub on its outer face."""
    xc = sx * TRACK / 2.0
    t = cyl(name + "Tyre", TYRE_R, 0.0, TYRE_W, tyre, verts=20)
    t.rotation_euler = (0.0, 0.0, -math.pi / 2)
    t.location = ((xc - TYRE_W / 2.0) * S, y * S, TYRE_R * S)
    face = xc + sx * TYRE_W / 2.0
    r = cyl(name + "Rim", 225.0, 0.0, 10.0, rim, verts=16)
    r.rotation_euler = (0.0, 0.0, -math.pi / 2 * sx)
    r.location = ((face - sx * 4.0) * S, y * S, TYRE_R * S)
    h = cyl(name + "Hub", 70.0, 0.0, 30.0, hub, verts=10)
    h.rotation_euler = (0.0, 0.0, -math.pi / 2 * sx)
    h.location = ((face - sx * 2.0) * S, y * S, TYRE_R * S)
    for o in (t, r, h):
        smooth(o, 40.0)
    return [t, r, h]


def build():
    paint = material("TruckPaint", (0.16, 0.05, 0.05), rough=0.45, metal=0.3)        # faded maroon
    trim = material("TruckTrim", (0.08, 0.08, 0.085), rough=0.7, metal=0.1)          # black plastic
    chrome = material("Chrome", (0.75, 0.75, 0.77), rough=0.2, metal=0.95)
    glass = material("TruckGlass", (0.04, 0.05, 0.06), rough=0.08, metal=0.5)
    tyre = material("Tyre", (0.03, 0.03, 0.03), rough=0.9, metal=0.0)
    rim = material("Rim", (0.55, 0.56, 0.58), rough=0.35, metal=0.85)
    lamp = material("Headlamp", (0.85, 0.85, 0.8), rough=0.1, metal=0.2)
    tail = material("TailLamp", (0.6, 0.05, 0.04), rough=0.2, metal=0.1)
    under = material("Underside", (0.04, 0.04, 0.04), rough=0.9, metal=0.1)

    objs = []
    # ---- front end: fenders and hood, one profile across the width, the grille face.
    fy0, fy1 = 1250.0, 2680.0
    nose = prism_yz("FrontBody", [(fy0, 560.0), (fy1 - 40.0, 560.0), (fy1, 640.0), (fy1, 1040.0), (fy1 - 120.0, 1110.0),
                                  (fy0, 1140.0)], -HW, HW, paint)
    bevel(nose, 25.0, 1)
    # Hood crease: a shallow raised centre.
    hood = prism_yz("HoodBulge", [(fy0 + 30.0, 1135.0), (fy1 - 150.0, 1105.0), (fy1 - 150.0, 1125.0), (fy0 + 30.0, 1155.0)],
                    -420.0, 420.0, paint)
    # ---- cab: extended cab, the windshield raked back, the roof, the back wall.
    cy0, cy1 = -800.0, fy0
    cab_low = prism_yz("CabLower", [(cy0, 560.0), (cy1, 560.0), (cy1, 1140.0), (cy0, 1140.0)], -HW, HW, paint)
    bevel(cab_low, 25.0, 1)
    green = prism_yz("CabUpper", [(cy0 + 40.0, 1140.0), (cy1, 1140.0), (cy1 - 620.0, 1830.0), (cy0 + 140.0, 1850.0), (cy0 + 40.0, 1780.0)],
                     -HW + 70.0, HW - 70.0, paint)
    bevel(green, 30.0, 1)
    # Glass: windshield, side windows (front door and the small rear one), back light.
    wind = prism_yz("Windshield", [(cy1 - 30.0, 1170.0), (cy1 + 8.0, 1150.0), (cy1 - 600.0, 1830.0), (cy1 - 640.0, 1815.0)],
                    -HW + 120.0, HW - 120.0, glass)
    sides = []
    for sx in (-1, 1):
        x0, x1 = sorted((sx * (HW - 72.0), sx * (HW - 64.0)))
        sides.append(prism_yz("SideGlass%d" % sx, [(cy1 - 80.0, 1185.0), (cy1 - 620.0, 1790.0), (cy0 + 820.0, 1800.0), (cy0 + 820.0, 1185.0)],
                              x0, x1, glass))
        sides.append(prism_yz("RearGlass%d" % sx, [(cy0 + 760.0, 1185.0), (cy0 + 760.0, 1795.0), (cy0 + 200.0, 1805.0), (cy0 + 140.0, 1185.0)],
                              x0, x1, glass))
    back = box("BackLight", -HW + 260.0, HW - 260.0, cy0 + 32.0, cy0 + 42.0, 1300.0, 1720.0, glass)
    # Door seams and handles.
    seams = []
    for sx in (-1, 1):
        x0, x1 = sorted((sx * HW, sx * (HW + 2.0)))
        for y in (cy1 - 30.0, cy0 + 800.0, cy0 + 30.0):
            seams.append(box("Seam%d%d" % (sx, int(y)), x0, x1, y - 4.0, y + 4.0, 600.0, 1140.0, trim))
        hx0, hx1 = sorted((sx * HW, sx * (HW + 18.0)))
        seams.append(box("Handle%d" % sx, hx0, hx1, cy0 + 860.0, cy0 + 1000.0, 1040.0, 1075.0, trim))
        mx0, mx1 = sorted((sx * HW, sx * (HW + 200.0)))
        seams.append(box("Mirror%d" % sx, mx0, mx1, cy1 - 160.0, cy1 - 80.0, 1180.0, 1380.0, trim))
    # ---- bed: walls, floor, wheel wells, tailgate.
    by0, by1 = -2780.0, cy0 - 30.0
    bed_out = prism_yz("BedSides", [(by0, 600.0), (by1, 600.0), (by1, 1130.0), (by0, 1130.0)], -HW, HW, paint)
    cut(bed_out, box("BedHollow", -HW + 60.0, HW - 60.0, by0 + 60.0, by1 - 60.0, 760.0, 1300.0, paint))
    bevel(bed_out, 15.0, 1)
    bed_floor = box("BedFloor", -HW + 60.0, HW - 60.0, by0 + 60.0, by1 - 60.0, 740.0, 765.0, trim)
    wells = [box("Well%d" % sx, sx * (HW - 60.0), sx * (HW - 330.0), REAR_AX - 480.0, REAR_AX + 480.0, 760.0, 960.0, trim) for sx in (-1, 1)]
    rails = [box("BedCap%d" % sx, sx * HW, sx * (HW - 70.0), by0, by1, 1130.0, 1150.0, trim) for sx in (-1, 1)]
    gate_seam = box("GateSeam", -HW, HW, by0 + 50.0, by0 + 58.0, 600.0, 1132.0, trim)
    gate_handle = box("GateHandle", -110.0, 110.0, by0 - 8.0, by0, 1040.0, 1080.0, trim)
    # ---- wheel arches: cut from the body, a black flare round each.
    body = [nose, cab_low, bed_out]
    for ay in (FRONT_AX, REAR_AX):
        for b in body:
            arch = cyl("Arch", TYRE_R + 55.0, 0.0, 2.0 * HW + 200.0, paint, verts=20)
            arch.rotation_euler = (0.0, 0.0, -math.pi / 2)
            arch.location = ((-HW - 100.0) * S, ay * S, TYRE_R * S)
            cut(b, arch)
    # ---- front: grille, headlamps, bumper; back: tail lamps, bumper; the frame under.
    grille = box("Grille", -560.0, 560.0, fy1 - 10.0, fy1 + 12.0, 700.0, 1000.0, trim)
    bars = [box("GrilleBar%d" % k, -560.0, 560.0, fy1 + 10.0, fy1 + 22.0, 730.0 + k * 70.0, 745.0 + k * 70.0, chrome) for k in range(4)]
    surround = box("GrilleSurround", -590.0, 590.0, fy1, fy1 + 18.0, 990.0, 1025.0, chrome)
    lamps = [box("Headlamp%d" % sx, sx * 600.0, sx * 930.0, fy1 - 20.0, fy1 + 10.0, 840.0, 1010.0, lamp) for sx in (-1, 1)]
    signals = [box("Signal%d" % sx, sx * 600.0, sx * 930.0, fy1 - 20.0, fy1 + 10.0, 760.0, 830.0,
                   material("Amber", (0.8, 0.45, 0.05), rough=0.2)) for sx in (-1, 1)]
    fbump = prism_yz("FrontBumper", [(fy1 - 40.0, 380.0), (fy1 + 120.0, 400.0), (fy1 + 150.0, 520.0), (fy1 + 120.0, 650.0), (fy1 - 40.0, 650.0)],
                     -HW - 20.0, HW + 20.0, chrome)
    bevel(fbump, 20.0, 1)
    rbump = prism_yz("RearBumper", [(by0 + 40.0, 420.0), (by0 - 150.0, 430.0), (by0 - 160.0, 600.0), (by0 + 40.0, 600.0)], -HW, HW, chrome)
    tails = [box("Tail%d" % sx, sx * HW, sx * (HW - 140.0), by0 - 6.0, by0 + 40.0, 760.0, 1100.0, tail) for sx in (-1, 1)]
    plate = box("Plate", -160.0, 160.0, by0 - 10.0, by0 - 2.0, 650.0, 810.0, material("Plate", (0.85, 0.85, 0.8), rough=0.5))
    frame = box("Frame", -520.0, 520.0, by0 + 100.0, fy1 - 100.0, 330.0, 560.0, under)
    steps = [box("Step%d" % sx, sx * (HW - 40.0), sx * (HW + 70.0), cy0 + 100.0, cy1 - 150.0, 525.0, 565.0, trim) for sx in (-1, 1)]
    objs += [nose, hood, cab_low, green, wind, back, bed_out, bed_floor, gate_seam, gate_handle, grille, surround, fbump, rbump, plate,
             frame] + sides + seams + wells + rails + bars + lamps + signals + tails + steps
    for ay in (FRONT_AX, REAR_AX):
        for sx in (-1, 1):
            objs += wheel("Wheel%d%d" % (int(ay), sx), ay, sx, tyre, rim, chrome)
    for o in objs:
        if o.data.polygons and o.name.startswith(("Wheel",)) is False and "Tyre" not in o.name and "Rim" not in o.name and "Hub" not in o.name:
            flat(o)
    return join(objs, "Truck")


if __name__ == "__main__":
    reset()
    t = build()
    os.makedirs(OUT, exist_ok=True)
    t.data.calc_loop_triangles()
    print("truck tris", len(t.data.loop_triangles))
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "truck.glb"), export_format="GLB", export_apply=True, export_yup=True)
