"""Builds the MP40 (9x19mm, open bolt) traced from the user's side photo.

The photo shows the gun's LEFT side, stock folded under: muzzle at photo x 48, the back of
the stock hinge at x 1520 = 630 mm folded, so 0.4277 mm per pixel; 251 mm barrel puts
the breech face at x 634; the bore row is y 343.

Parts: the knurled muzzle nut, the hooded front post on its base, the barrel with the
barrel rest under it (the hook for firing from a vehicle's edge), the hex barrel nut,
the round receiver tube (bands, the bolt slot down the LEFT side with its safety notch,
the ejection port on the right) with the flip rear sight (100 m leaf up, 200 m leaf
folded) and the end cap; the ribbed magazine housing; the brown bakelite lower frame,
the black stock hinge plate with its sling slot, the bakelite pistol grip, the trigger
guard and trigger; the 32-round stick magazine; the folding stock, two arms and the
curved butt plate, both folded under (StockFolded) and out (StockOut, 833 mm overall).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/mp40_build.py <dir>
Writes <dir>/mp40.glb, mp40_mag.glb and mp40_dims.json.

Game nodes: Receiver, Barrel, Bolt (in the slot, with the charging knob: rests back,
open bolt), MagHousing, Grip, TriggerGuard, Trigger, StockFolded, StockOut, Magazine.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, apply, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset, ring_loft  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 630.0 / (1520.0 - 48.0)    # mm per photo pixel (folded length)
X0, Z0 = 634.0, 343.0          # the breech face and the bore row in the photo
MUZZLE_Y = (X0 - 48.0) * K     # 251 mm barrel
BOLT_TRAVEL = 95.0
SIGHT_Z = (Z0 - 275.0) * K     # the rear notch's top = the front post's top: the sight line


def Py(x):
    """Photo x -> forward mm (the photo's muzzle is on the left)."""
    return (X0 - x) * K


def Pz(y):
    return (Z0 - y) * K


def P(x, y):
    return (Py(x), Pz(y))


def poly(pts):
    """Photo points -> (y, z) mm, counter-clockwise for prism_yz whatever the photo's order."""
    out = [P(x, y) for x, y in pts]
    area = sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(out, out[1:] + out[:1]))
    return out if area > 0 else out[::-1]


def intersect(ob, other):
    """Keep only the part of ob inside other (other is removed)."""
    m = ob.modifiers.new("Keep", "BOOLEAN")
    m.operation = "INTERSECT"
    m.object = other
    m.solver = "EXACT"
    apply(ob)
    bpy.data.objects.remove(other, do_unlink=True)


def end_cap(name, r_tube, y0, y1, mat, n=32):
    """The receiver's end cap: a short step up from the tube, then a domed back (rounded
    edge, a slightly crowned face), turned like the real one."""
    prof = [(y0, r_tube + 0.6), (y0 - 1.5, r_tube + 3.2), (y1 + 12.0, r_tube + 3.2), (y1 + 7.0, r_tube + 2.4),
            (y1 + 3.5, r_tube + 0.2), (y1 + 1.4, r_tube - 4.5), (y1 + 0.4, r_tube - 10.0), (y1, 0.0)]
    rings = []
    for y, r in prof:
        rr = max(r, 0.4)
        rings.append([(rr * math.cos(2 * math.pi * i / n), y, rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


def x_section_prism(name, sec, y0, y1, mat):
    """An (x, z) cross-section extruded along Y from y0 to y1."""
    n = len(sec)
    vs = [(x, y0, z) for x, z in sec] + [(x, y1, z) for x, z in sec]
    faces = [list(range(n)), list(range(n, 2 * n))[::-1]]
    faces += [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)]
    return from_data(name, vs, faces, mat)


def tube_y(name, r, y0, y1, mat, z=0.0, x=0.0, verts=20):
    return cyl(name, r, min(y0, y1), max(y0, y1), mat, z=z, x=x, verts=verts)


def magazine(mat, plate_mat):
    """The 32-round stick: straight, 36 mm front to back, 24 wide, 250 mm long, two
    pressed ribs down each side, a folded floor plate. Its top is at z = 0."""
    length = 250.0
    y0, y1 = 0.0, 36.0
    body = box("MagBody", -12.0, 12.0, y0, y1, -length, 0.0, mat)
    bevel(body, 1.2, 1)
    ribs = [box("Rib%d_%d" % (sx, k), sx * 11.9, sx * 12.8, y0 + 9.0 + k * 12.0, y0 + 12.0 + k * 12.0, -length + 14.0, -12.0, mat)
            for sx in (-1, 1) for k in range(2)]
    plate = box("MagPlate", -12.8, 12.8, y0 - 1.2, y1 + 1.2, -length - 3.0, -length + 1.0, plate_mat)
    bevel(plate, 0.8, 1)
    lips = box("MagLips", -8.5, 8.5, y0 + 3.0, y1 - 3.0, -1.0, 2.5, plate_mat)
    return flat(join([body, plate, lips] + ribs, "Magazine"))


def stock(name, steel, black, out):
    """The folding stock: two arms from the hinge pivot and the curved butt plate.
    Folded: the arms lie forward under the frame, the plate flat under the magazine
    housing's back. Out: the arms run straight back, the plate stands at the end."""
    pv = P(1477.0, 440.0)                          # the hinge pivot (the big knurled knob)
    parts = []
    if not out:
        front = P(925.0, 457.0)
        for sx in (-1, 1):
            arm = _rod("Arm%d" % sx, (sx * 21.0, pv[0], pv[1]), (sx * 21.0, front[0], front[1]), 4.2, steel)
            parts.append(arm)
            parts.append(box("ArmFoot%d" % sx, sx * 21.0 - 2.5, sx * 21.0 + 2.5, Py(985.0), Py(915.0), Pz(497.0), Pz(450.0), steel))
        plate = prism_yz("ButtPlate", poly([(787, 500), (800, 492), (850, 487), (1000, 490), (1080, 498), (1080, 514), (1000, 507),
                                           (850, 503), (806, 508), (790, 512)]), -24.0, 24.0, black)
        cross = box("Cross", -23.5, 23.5, Py(985.0), Py(935.0), Pz(500.0), Pz(487.0), steel)
        parts += [plate, cross]
    else:
        end_y = MUZZLE_Y - 833.0                   # 833 mm overall with the stock out
        for sx in (-1, 1):
            arm = _rod("Arm%d" % sx, (sx * 21.0, pv[0], pv[1]), (sx * 21.0, end_y + 14.0, -12.0), 4.2, steel)
            parts.append(arm)
        plate = prism_yz("ButtPlate", [(end_y + 16.0, 20.0), (end_y + 2.0, 16.0), (end_y - 1.0, -38.0), (end_y + 3.0, -98.0),
                                       (end_y + 17.0, -106.0), (end_y + 12.0, -95.0), (end_y + 9.0, -38.0), (end_y + 12.0, 10.0)],
                         -24.0, 24.0, black)
        cross = box("Cross", -23.5, 23.5, end_y + 8.0, end_y + 20.0, -18.0, -6.0, steel)
        parts += [plate, cross]
    ob = flat(join(parts, name))
    return ob


def _rod(name, a, b, r, mat):
    """A round rod from a to b (mm)."""
    d = [b[i] - a[i] for i in range(3)]
    length = math.sqrt(sum(c * c for c in d))
    rod = cyl(name, r, 0.0, length, mat, verts=10)
    yaw = math.atan2(-d[0], d[1])
    pitch = math.atan2(d[2], math.sqrt(d[0] ** 2 + d[1] ** 2))
    rod.rotation_euler = (pitch, 0.0, yaw)
    rod.location = tuple(c * S for c in a)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    rod.select_set(True)
    bpy.context.view_layer.objects.active = rod
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    return rod


def build():
    steel = material("MP40Steel", (0.07, 0.072, 0.078), rough=0.45, metal=0.7)
    black = material("MP40Black", (0.025, 0.026, 0.028), rough=0.55, metal=0.5)
    bake = material("MP40Bakelite", (0.2, 0.095, 0.055), rough=0.55, metal=0.05)
    dark = material("MP40Dark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)

    # ---------------- receiver tube: bands at the front, behind the housing and the end cap;
    # the bolt slot down the left with the safety notch at its back; the ejection port on
    # the right above the housing; the flip rear sight on top.
    TUBE_R = (390.0 - 295.0) / 2.0 * K
    tube = tube_y("Tube", TUBE_R, Py(583.0), Py(1440.0), steel, verts=22)
    bands = [tube_y("BandFront", TUBE_R + 1.2, Py(563.0), Py(583.0), steel, verts=22),
             tube_y("BandMid", TUBE_R + 0.8, Py(640.0), Py(660.0), steel, verts=22),
             end_cap("EndCap", TUBE_R, Py(1333.0), Py(1447.0), steel)]
    cut(tube, box("BoltSlot", -TUBE_R - 4.0, -TUBE_R + 9.0, Py(1147.0), Py(907.0), Pz(352.0), Pz(335.0), steel))
    cut(tube, box("SafetyNotch", -TUBE_R - 4.0, -TUBE_R + 8.0, Py(1162.0), Py(1140.0), Pz(352.0), Pz(322.0), steel))
    cut(tube, box("Port", TUBE_R - 9.0, TUBE_R + 4.0, Py(760.0), Py(676.0), Pz(352.0), Pz(316.0), steel))
    for k in range(3):                                 # long shallow flutes along the front of the tube
        z = Pz(305.0 + k * 16.0)
        cut(tube, box("Flute%d" % k, -TUBE_R - 3.0, -TUBE_R + 0.9, Py(860.0), Py(665.0), z - 1.2, z + 1.2, steel))
    # The rear sight: base plate on the tube, the 100 m leaf standing with its notch, the
    # 200 m leaf folded down in front of it.
    top = TUBE_R
    rbase = box("RearBase", -7.5, 7.5, Py(1127.0), Py(1045.0), top - 2.0, Pz(290.0), black)
    bevel(rbase, 0.8, 1)
    leaf = box("RearLeaf", -6.0, 6.0, Py(1080.0), Py(1072.0), Pz(292.0), SIGHT_Z, black)
    cut(leaf, box("Notch", -1.3, 1.3, Py(1090.0), Py(1060.0), SIGHT_Z - 2.2, SIGHT_Z + 3.0, black))
    leaf2 = box("RearLeaf2", -5.5, 5.5, Py(1106.0), Py(1082.0), Pz(292.0), Pz(285.0), black)
    hinge_pin = cyl("LeafPin", 2.2, -7.5, 7.5, steel, verts=8)
    hinge_pin.rotation_euler = (0.0, 0.0, math.pi / 2)
    hinge_pin.location = (0.0, Py(1081.0) * S, Pz(289.0) * S)
    # The lower frame: steel ahead of the bakelite (with the takedown knob), the bakelite housing.
    steel_lower = prism_yz("LowerSteel", poly([(777, 386), (850, 362), (850, 478), (800, 482), (777, 478)]), -16.0, 16.0, steel)
    knob = cyl("TakedownKnob", 7.0, 0.0, 3.0, black, verts=14)
    knob.rotation_euler = (0.0, 0.0, math.pi / 2)
    knob.location = (-16.0 * S, Py(800.0) * S, Pz(420.0) * S)
    lower = prism_yz("Bakelite", poly([(846, 358), (1438, 356), (1444, 400), (1440, 482), (1350, 488), (1213, 491), (1100, 493),
                                       (870, 484), (848, 474)]), -18.0, 18.0, bake)
    bevel(lower, 4.0, 2)
    # The raised panel on its side with the screws.
    panel = prism_yz("Panel", poly([(875, 362), (1430, 362), (1430, 410), (900, 410)]), -19.2, 19.2, bake)
    bevel(panel, 1.6, 2)
    screws = []
    for sx in (-1, 1):
        for xs, ys in ((900, 425), (1352, 404)):
            sc = cyl("Screw%d_%d" % (sx, xs), 2.6, 0.0, 1.2, steel, verts=8)
            sc.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            sc.location = (sx * 17.6 * S, Py(xs) * S, Pz(ys) * S)
            screws.append(sc)
    # The black hinge plate behind the frame, round at the back, with the sling slot and
    # the big knurled pivot knob each side.
    # The stock hinge block behind the frame: a narrow rounded rib on top (what you see
    # behind the end cap when you aim), flaring out at the pivot to carry the stock, rounded
    # underneath; the side outline from the photo.
    sec = []
    for x, z in [(0.0, 26.0), (2.6, 25.2), (4.4, 22.8), (5.2, 18.5), (5.2, -11.0), (8.0, -16.0), (13.0, -20.5), (15.5, -24.0),
                 (15.5, -55.0), (14.0, -60.0), (10.0, -63.0), (0.0, -64.0)]:
        sec.append((x, z))
    sec = sec + [(-x, z) for x, z in reversed(sec[1:-1])]
    hplate = x_section_prism("HingePlate", sec[::-1], Py(1430.0), Py(1526.0), black)
    intersect(hplate, prism_yz("HingeSide", poly([(1430, 300), (1470, 302), (1500, 330), (1514, 360), (1520, 392), (1520, 461),
                                                   (1512, 476), (1500, 482), (1450, 488), (1430, 484)]), -30.0, 30.0, black))
    bevel(hplate, 1.6, 2)
    cut(hplate, prism_yz("SlingSlot", poly([(1474, 340), (1482, 336), (1510, 384), (1502, 390)]), -20.0, 20.0, black))
    pv = P(1477.0, 440.0)
    pivots = []
    for sx in (-1, 1):
        pk = cyl("PivotKnob%d" % sx, 11.0, 0.0, 5.0, steel, verts=16)
        pk.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        pk.location = (sx * 16.0 * S, pv[0] * S, pv[1] * S)
        pivots.append(pk)
    bpy.context.view_layer.update()
    receiver = flat(join([tube] + bands + [rbase, leaf, leaf2, hinge_pin, steel_lower, knob, lower, panel, hplate] + screws + pivots,
                         "Receiver"))

    # ---------------- the magazine housing: ribbed, flared at the bottom.
    hous = prism_yz("Housing", poly([(667, 386), (777, 386), (777, 500), (783, 520), (653, 520), (657, 498), (667, 492)]),
                    -16.0, 16.0, black)
    bevel(hous, 1.2, 1)
    for k, ys in enumerate((402, 428, 454, 480, 506)):
        for sx in (-1, 1):
            cut(hous, box("Rib%d_%d" % (k, sx), sx * 15.0, sx * 17.0, Py(747.0), Py(687.0), Pz(ys + 3.5), Pz(ys - 3.5), black))
    housing = flat(join([hous], "MagHousing"))

    # ---------------- barrel: the hex nut, the barrel, the thicker front with the hooded
    # front post, the knurled muzzle nut, the barrel rest underneath.
    nut = tube_y("BarrelNut", 21.0, Py(490.0), Py(563.0), steel, verts=6)
    nut.rotation_euler = (0.0, math.pi / 6.0, 0.0)          # a flat on top
    bpy.context.view_layer.update()
    bar = tube_y("BarrelMain", 10.0, Py(233.0), Py(490.0), steel, verts=16)
    front = tube_y("BarrelFront", 10.6, Py(93.0), Py(233.0), steel, verts=16)
    mnut = tube_y("MuzzleNut", 10.2, Py(93.0), MUZZLE_Y, black, verts=18)
    bore = disk("Bore", 4.5, MUZZLE_Y + 0.05, dark, verts=12)
    fbase = box("FrontBase", -5.0, 5.0, Py(142.0), Py(96.0), 8.0, Pz(296.0), steel)
    hood_c = Pz(283.0)
    # The hood: a short tube along the bore round the post (you look through it).
    hood_o = tube_y("HoodOuter", 9.4, Py(137.0), Py(97.0), steel, z=hood_c, verts=18)
    cut(hood_o, tube_y("HoodInner", 7.4, Py(140.0), Py(94.0), steel, z=hood_c, verts=18))
    post = box("FrontPost", -1.0, 1.0, Py(120.0), Py(114.0), Pz(296.0), SIGHT_Z, steel)
    rest = prism_yz("BarrelRest", poly([(128, 362), (495, 362), (495, 377), (255, 377), (246, 392), (233, 408), (222, 404),
                                        (200, 386), (160, 375), (130, 371)]), -3.5, 3.5, black)
    bpy.context.view_layer.update()
    barrel = flat(join([nut, bar, front, mnut, bore, fbase, hood_o, post, rest], "Barrel"))

    # ---------------- pistol grip (bakelite), grooved sides.
    grip_pts = poly([(1352, 486), (1466, 486), (1466, 535), (1480, 557), (1500, 586), (1520, 614), (1540, 643), (1550, 668),
                     (1548, 695), (1530, 705), (1500, 715), (1475, 723), (1460, 718), (1455, 705), (1440, 680), (1420, 649),
                     (1400, 620), (1380, 591), (1360, 564), (1350, 535)])
    gb = prism_yz("GripBody", grip_pts, -15.0, 15.0, bake)
    bevel(gb, 4.0, 2)
    for k in range(9):                      # the moulded grooves across the side panels
        t = 0.12 + k * 0.09
        a = (1395 + 70 * t, 560 + 150 * t)
        for sx in (-1, 1):
            cut(gb, prism_yz("Groove%d_%d" % (k, sx), poly([(a[0] - 18, a[1] - 3), (a[0] + 42, a[1] - 3), (a[0] + 42, a[1] + 1),
                                                            (a[0] - 18, a[1] + 1)]), sx * 14.0 - 2.0, sx * 14.0 + 2.0, bake))
    grip = flat(join([gb], "Grip"))

    # ---------------- trigger guard (a rounded loop) and trigger.
    g_out = prism_yz("GuardOuter", poly([(1225, 488), (1347, 488), (1347, 545), (1330, 566), (1242, 566), (1225, 548)]), -3.8, 3.8, black)
    cut(g_out, prism_yz("GuardHole", poly([(1240, 482), (1332, 482), (1332, 540), (1318, 552), (1254, 552), (1240, 540)]), -6.0, 6.0, black))
    trigger_guard = flat(join([g_out], "TriggerGuard"))
    trig = prism_yz("Trigger", poly([(1286, 486), (1297, 486), (1306, 505), (1310, 530), (1304, 544), (1298, 541), (1300, 521),
                                     (1292, 502)]), -2.8, 2.8, steel)
    pivot(trig, (0.0, Py(1291.0), Pz(488.0)))

    # ---------------- bolt: in the tube, modelled forward (the game rests it back), the
    # charging knob out through the slot on the left.
    bolt_body = tube_y("BoltBody", TUBE_R - 2.6, Py(640.0), Py(1010.0), steel, verts=16)
    kn = P(887.0, 341.0)
    stem = cyl("KnobStem", 4.0, 0.0, 14.0, steel, verts=10)
    stem.rotation_euler = (0.0, 0.0, math.pi / 2)            # along -X
    stem.location = (-(TUBE_R - 6.0) * S, kn[0] * S, kn[1] * S)
    head = cyl("KnobHead", 8.0, 0.0, 7.0, steel, verts=14)
    head.rotation_euler = (0.0, 0.0, math.pi / 2)
    head.location = (-(TUBE_R + 6.0) * S, kn[0] * S, kn[1] * S)
    bpy.context.view_layer.update()
    bolt = flat(join([bolt_body, stem, head], "Bolt"))

    # ---------------- magazine in the gun; the stock both ways.
    mag_top_z = Pz(392.0)
    mag = magazine(steel, dark)
    mag.location = (0.0, Py(765.0) * S, mag_top_z * S)
    stock_f = stock("StockFolded", steel, black, False)
    stock_o = stock("StockOut", steel, black, True)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (TUBE_R + 1.0, Py(718.0), Pz(334.0)))
    empty("SightFront", (0.0, Py(117.0), SIGHT_Z))
    empty("SightRear", (0.0, Py(1076.0), SIGHT_Z))

    gf = P(1352.0, 490.0)                       # the front strap of the grip, where it meets the frame
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(1520.0)) / 25.4,
        "overall_length_out_in": 833.0 / 25.4,
        "sight_front": [0.0, Py(117.0) * S, SIGHT_Z * S],
        "sight_rear": [0.0, Py(1076.0) * S, SIGHT_Z * S],
        "sight_radius_mm": Py(117.0) - Py(1076.0),
        "bolt_travel_m": BOLT_TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "rec_top_m": TUBE_R * S,
        "rec_front_y": Py(583.0) * S,
        "knob": [-(TUBE_R + 9.0) * S, kn[0] * S, kn[1] * S],
        # The support hand holds the magazine housing (flat sides 32 mm apart), as most did.
        "handguard_y": [Py(670.0) * S, Py(775.0) * S],
        "rail_top_m": 0.02,
        "forend_center_z_m": Pz(455.0) * S,
        "grip_width_m": 0.03,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 33.0, "depth": 46.0},
        "selector": [0.0, Py(1300.0) * S, Pz(470.0) * S],
        "trigger_face": [Py(1306.0) * S, Pz(512.0) * S],
        "magazine_top": [0.0, (Py(765.0) + 18.0) * S, mag_top_z * S],
        "thumb_x_extra": 5.0,
    }
    return dims, mag, trig, bolt


if __name__ == "__main__":
    reset()
    dims, mag, trig, bolt = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"MP40: {tris} tris")
    with open(os.path.join(ASSET_DIR, "mp40_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)

    def center(ob):
        lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
        for v in ob.data.vertices:
            for i in range(3):
                v.co[i] -= (lo[i] + hi[i]) / 2.0
        ob.location = (0.0, 0.0, 0.0)

    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mp40.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    center(mag)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mp40_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote mp40.glb, mp40_mag.glb", json.dumps(dims))
