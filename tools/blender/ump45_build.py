"""Builds the HK UMP45 (.45 ACP): the polymer receiver with its integral handguard,
the front sight's ears and post, the top Picatinny rail and the rear sight block with
its aperture, the bottom rail, the side-folding skeleton stock (out, and folded along the
right side), the pistol grip, the trigger guard, the 25-round magazine, the left-side
charging handle and the ambidextrous selector.

Usage:  python3 ump45_build.py <asset_dir>
Writes <asset_dir>/ump45.glb, ump45_mag.glb (the magazine on its own, centred) and
ump45_dims.json (sight line, grip, handguard and rails for `arms_build.py <dir> ump45`).

Traced from the user's side photo (1876.jpg, 588 px, muzzle LEFT: it's the gun's left
side, with the charging handle and selector). The published figures fix the scale: 690
mm overall with the stock out, from the thread's end (x 11) to the butt (x 578), is 1.217
mm a pixel; the 200 mm (7.9 in) barrel puts the bolt face at x 175, the bore at y 71.5.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, bolt face
at Y = 0; exported Y-up so Godot sees -Z forward. Angular: flat sides, chamfered edges,
flat shading (the user's preference).

Game nodes: Receiver (body, magazine well, rails), FrontSight, RearSight, Barrel,
Bolt (seen in the ejection port on the right), ChargingHandle (left, non-reciprocating),
TriggerGroup (guard, magazine release), Trigger, Selector (both sides), Grip, StockOut,
StockFolded, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, sweep, tapered_prism  # noqa: E402
from m1911_build import prism_xz  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PX = 1.217                     # mm per photo pixel
X_BOLT, Y_BORE = 175.0, 71.5


def P(x, y):
    """Photo pixel -> (forward mm, up mm). The photo's muzzle points left."""
    return ((X_BOLT - x) * PX, (Y_BORE - y) * PX)


def Py(x):
    return (X_BOLT - x) * PX


def Pz(y):
    return (Y_BORE - y) * PX


def Ps(pts):
    return [P(*p) for p in pts]


HW = 22.0                      # the receiver's half width (45 mm across the body)
MUZZLE_Y = Py(11.0)            # the end of the thread
THREAD_Y0 = Py(30.0)           # the thread's shoulder (the can screws on to here)
SIGHT_Z = Pz(20.5)
FRONT_Y = Py(55.5)
REAR_Y = Py(321.0)             # the aperture (the tab standing in the front of the rear sight block)
REC_TOP = Pz(36.5)
RAIL_TOP = Pz(28.5)
RAIL_Y = (Py(315.0), Py(182.0))
BRAIL_BOT = Pz(97.0)
BRAIL_Y = (Py(137.0), Py(55.0))
HINGE_X = 368.0                # the stock's hinge (photo x)
APERTURE_R = 2.7
POST_HW = 1.0
TRAVEL = 70.0


def flat(ob):
    for poly in ob.data.polygons:
        poly.use_smooth = False
    return ob


def chamfer_prism(name, pts, hw, ch, mat):
    """Side profile extruded ±hw with its long edges chamfered `ch` (an angular body)."""
    ob = prism_yz(name, pts, -hw, hw, mat)
    bevel(ob, ch, 1, 30.0)
    return ob


def picatinny(name, y0, y1, z_base, z_top, hw, mat, down=False):
    """A Picatinny rail between y0 and y1: the dovetail section, slots every 10 mm."""
    zb, zt = (z_base, z_top) if not down else (z_top, z_base)
    if not down:
        sec = [(-hw + 2.0, zb), (hw - 2.0, zb), (hw - 2.0, zb + 1.5), (hw, zb + 3.0), (hw, zt - 1.0), (hw - 1.0, zt),
               (-hw + 1.0, zt), (-hw, zt - 1.0), (-hw, zb + 3.0), (-hw + 2.0, zb + 1.5)]
    else:
        sec = [(-hw + 2.0, zb), (hw - 2.0, zb), (hw - 2.0, zb - 1.5), (hw, zb - 3.0), (hw, zt + 1.0), (hw - 1.0, zt),
               (-hw + 1.0, zt), (-hw, zt + 1.0), (-hw, zb - 3.0), (-hw + 2.0, zb - 1.5)]
    rail = prism_xz(name, sec, min(y0, y1), max(y0, y1), mat)
    y = min(y0, y1) + 6.0
    while y < max(y0, y1) - 4.0:
        if not down:
            cut(rail, box(name + "Slot", -hw - 1, hw + 1, y, y + 5.2, zt - 2.6, zt + 1.0, mat))
        else:
            cut(rail, box(name + "Slot", -hw - 1, hw + 1, y, y + 5.2, zt - 1.0, zt + 2.6, mat))
        y += 10.0
    return rail


def magazine(poly, dark):
    """The 25-round magazine: polymer, straight, raked forward; a ridge down each side,
    the floor plate."""
    out = Ps([(170.0, 104.0), (201.0, 104.0), (201.0, 132.0), (195.0, 148.0), (188.0, 164.0), (180.0, 180.0), (171.0, 196.0),
              (162.0, 212.0), (156.0, 220.0), (151.0, 228.0), (146.0, 236.0), (138.0, 237.0), (127.0, 229.0), (118.0, 221.0),
              (120.0, 212.0), (128.0, 204.0), (134.0, 196.0), (144.0, 180.0), (152.0, 164.0), (160.0, 148.0), (166.0, 132.0),
              (169.0, 120.0)])
    body = chamfer_prism("MagBody", out, 12.0, 1.4, poly)
    ridges = []
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 11.5, sx * 13.0))
        ridges.append(prism_yz("MagRidge%d" % sx, Ps([(182.0, 135.0), (186.0, 135.0), (152.0, 208.0), (148.0, 208.0)]), x0, x1, poly))
    plate = chamfer_prism("MagPlate", Ps([(156.0, 222.0), (159.0, 225.0), (148.0, 239.0), (138.0, 239.5), (124.0, 231.0), (126.0, 227.0),
                                          (138.0, 235.0), (146.0, 234.0)]), 13.5, 0.8, poly)
    lips = prism_yz("MagLips", Ps([(173.0, 101.0), (198.0, 101.0), (198.0, 104.0), (173.0, 104.0)]), -8.0, 8.0, dark)
    return flat(join([body, plate, lips] + ridges, "Magazine"))


def stock_parts(poly, rubber, steel, tag):
    """The skeleton stock as built straight out behind the receiver; returns its pieces."""
    outer = Ps([(HINGE_X + 9.5, 38.5), (382.0, 40.0), (391.0, 46.0), (406.0, 52.0), (416.0, 56.5), (557.0, 56.5), (557.0, 142.0),
                (545.0, 142.5), (412.0, 94.5), (400.0, 92.5), (HINGE_X + 9.5, 88.5)])
    st = prism_yz("StockFrame" + tag, outer, -11.0, 11.0, poly)
    cut(st, prism_yz("StockHole1" + tag, Ps([(439.0, 66.0), (462.0, 66.0), (467.0, 71.0), (467.0, 92.0), (462.0, 97.5), (443.0, 97.5),
                                               (437.0, 92.0), (434.0, 76.0)]), -14.0, 14.0, poly))
    cut(st, prism_yz("StockHole2" + tag, Ps([(484.0, 66.0), (552.0, 66.0), (556.0, 70.0), (556.0, 127.0), (551.0, 131.0), (546.0, 130.0),
                                               (524.0, 124.0), (507.0, 118.0), (491.0, 112.0), (485.0, 106.0), (481.0, 98.0), (481.0, 70.0)]),
                     -14.0, 14.0, poly))
    bevel(st, 1.6, 1, 30.0)
    butt = chamfer_prism("ButtPad" + tag, Ps([(555.0, 56.5), (573.0, 56.5), (578.0, 60.0), (578.5, 139.0), (575.0, 143.5), (555.0, 143.5)]),
                         16.0, 2.0, rubber)
    # The hinge knuckle at the front (on the right side, where it folds) and its latch.
    knuckle = cyl("Hinge" + tag, 6.0, Pz(86.0), Pz(40.0), steel, verts=10)
    knuckle.rotation_euler = (math.pi / 2, 0.0, 0.0)
    knuckle.location = ((HW - 2.0) * S, Py(HINGE_X + 11.0) * S, 0.0)
    latch = box("Latch" + tag, -9.0, 9.0, Py(392.0), Py(380.0), Pz(78.0), Pz(60.0), steel)
    return [st, butt, knuckle, latch]


def build():
    poly = material("UmpPolymer", (0.035, 0.037, 0.04), rough=0.62, metal=0.05)
    steel = material("UmpSteel", (0.045, 0.047, 0.05), rough=0.45, metal=0.6)
    dark = material("Inside", (0.012, 0.012, 0.014), rough=0.7, metal=0.2)
    rubber = material("UmpRubber", (0.025, 0.025, 0.027), rough=0.85, metal=0.0)
    bright = material("BoltSteel", (0.15, 0.15, 0.16), rough=0.4, metal=0.75)

    # ---------------- receiver: one moulding from the front sight back to the hinge, the
    # handguard part of it with a step under the front, the magazine well, the trigger
    # housing under the back; slots down the handguard's sides, the ejection port on the
    # right; the top and bottom rails.
    body = chamfer_prism("Body", Ps([(42.0, 36.5), (78.0, 36.5), (HINGE_X, 36.5), (HINGE_X + 9.0, 38.0), (HINGE_X + 9.0, 88.0),
                                     (HINGE_X, 90.0), (151.0, 90.0), (139.0, 90.0), (139.0, 92.0), (56.0, 92.0), (54.0, 107.0),
                                     (44.0, 107.0), (41.0, 98.0)]), HW, 3.0, poly)
    nose = chamfer_prism("Nose", Ps([(40.0, 38.0), (43.0, 35.0), (54.0, 35.0), (54.0, 108.0), (44.0, 108.0), (40.5, 100.0)]), HW + 1.0, 2.5, poly)
    lower = chamfer_prism("Lower", Ps([(200.0, 86.0), (HINGE_X, 86.0), (HINGE_X, 90.0), (357.0, 94.5), (336.0, 98.0), (327.0, 108.0),
                                       (290.0, 113.0), (237.0, 113.0), (234.0, 130.0), (204.0, 130.0), (200.0, 120.0)]), HW - 6.0, 2.0, poly)
    well = chamfer_prism("MagWell", Ps([(145.0, 86.0), (204.0, 86.0), (204.0, 128.0), (199.0, 131.0), (172.0, 125.0), (169.0, 112.0),
                                        (165.0, 99.0), (155.0, 94.0), (147.0, 91.0)]), HW - 5.0, 2.0, poly)
    for sx in (-1, 1):
        for (a, b2) in ((57.0, 88.0), (105.0, 137.0)):
            cut(body, box("Slot", sx * (HW + 2.0) - 4.0, sx * (HW + 2.0) + 4.0, Py(b2), Py(a), Pz(58.5), Pz(54.5), poly))
    port = (Py(219.0), Py(181.0))
    cut(body, box("PortCut", HW - 5.0, HW + 4.0, port[0], port[1], Pz(60.0), Pz(40.0), poly))
    port_back = box("PortBack", HW - 5.5, HW - 4.5, port[0], port[1], Pz(61.0), Pz(39.0), dark)
    top_rail = picatinny("TopRail", RAIL_Y[0], RAIL_Y[1], REC_TOP - 0.5, RAIL_TOP, 10.6, poly)
    bot_rail = picatinny("BottomRail", BRAIL_Y[0], BRAIL_Y[1], Pz(91.0) + 0.5, BRAIL_BOT, 10.6, poly, down=True)
    # Short side rails on the handguard's front (a light goes on the right one).
    side_rails = []
    for sx in (-1, 1):
        sr = picatinny("SideRail%d" % sx, Py(132.0), Py(92.0), 0.0, 3.5, 10.6, poly)
        sr.rotation_euler = (0.0, sx * math.pi / 2, 0.0)
        sr.location = (sx * HW * S, 0.0, Pz(70.0) * S)
        side_rails.append(sr)
    pins = []
    for k, (x, y) in enumerate(((205.0, 92.0), (260.0, 95.0), (338.0, 92.0), (360.0, 60.0))):
        pn = cyl("Pin%d" % k, 2.2, -HW + 4.0, HW - 4.0, steel, verts=8)
        pn.rotation_euler = (0.0, 0.0, math.pi / 2)
        pn.location = (0.0, Py(x) * S, Pz(y) * S)
        pins.append(pn)
    receiver = flat(join([body, nose, lower, well, port_back, top_rail, bot_rail] + side_rails + pins, "Receiver"))

    # ---------------- front sight: two ears either side, the post between them, its tip
    # on the sight line.
    ears = []
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 6.5, sx * 11.0))
        ear = prism_yz("Ear%d" % sx, Ps([(43.0, 37.0), (46.0, 25.0), (49.0, 15.0), (52.0, 11.0), (61.0, 11.0), (64.5, 16.0),
                                         (67.0, 26.0), (72.0, 32.0), (79.0, 37.0)]), x0, x1, poly)
        bevel(ear, 0.8, 1, 30.0)
        ears.append(ear)
    post = box("Post", -POST_HW, POST_HW, FRONT_Y - 1.3, FRONT_Y + 1.3, REC_TOP - 1.0, SIGHT_Z, steel)
    post_base = box("PostBase", -4.0, 4.0, FRONT_Y - 4.0, FRONT_Y + 4.0, REC_TOP - 1.0, REC_TOP + 4.0, steel)
    front_sight = flat(join(ears + [post, post_base], "FrontSight"))

    # ---------------- rear sight (HK's part, from the user's photos): a cast block, tall
    # and flat-topped at the front where the aperture stands in a slot, its top sloping
    # down the whole way back to the pivot boss at the rear (the pin through it), a
    # screw hole on the slope and a screw in a square recess on the right side. The
    # aperture: a small flat tab across the bore with rounded top corners and the hole
    # through it on the sight line.
    top = SIGHT_Z - APERTURE_R - 1.4
    ytop = Y_BORE - top / PX
    block = prism_yz("RsBlock", Ps([(316.0, 37.0), (316.0, ytop + 0.8), (317.0, ytop), (328.0, ytop), (358.0, 33.0),
                                    (362.0, 33.5), (362.0, 37.0)]), -10.5, 10.5, poly)
    bevel(block, 0.9, 1, 30.0)
    cut(block, box("RsSlot", -5.4, 5.4, Py(323.5), Py(318.5), top - 2.0, top + 2.0, poly))
    boss = cyl("RsPivot", 3.6, -10.5, 10.5, poly, verts=12)
    boss.rotation_euler = (0.0, 0.0, math.pi / 2)
    boss.location = (0.0, Py(361.5) * S, Pz(34.0) * S)
    pins = []
    for sx in (-1, 1):
        pn = cyl("RsPin%d" % sx, 1.5, 0.0, 0.4, dark, verts=8)
        pn.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        pn.location = (sx * 10.6 * S, Py(361.5) * S, Pz(34.0) * S)
        pins.append(pn)
    hole = cyl("RsScrewHole", 1.9, 0.0, 0.5, dark, verts=10)
    hole.rotation_euler = (-math.radians(90.0 - 21.0), 0.0, 0.0)
    hole.location = (0.0, Py(343.0) * S, (Pz(28.5) + 0.2) * S)
    recess = box("RsRecess", 10.3, 10.9, Py(326.0), Py(319.0), Pz(35.0), Pz(28.5), dark)
    screw = cyl("RsScrew", 2.1, 0.0, 0.7, steel, verts=8)
    screw.rotation_euler = (0.0, 0.0, -math.pi / 2)
    screw.location = (10.4 * S, Py(322.5) * S, Pz(31.8) * S)
    # The aperture tab, standing in the slot.
    y0, y1 = REAR_Y - 1.1, REAR_Y + 1.1
    hw, ht, rc = 4.6, SIGHT_Z + APERTURE_R + 2.4, 1.8
    tab = [(-hw, top - 1.8), (hw, top - 1.8), (hw, ht - rc)]
    for i in range(1, 5):
        a = math.pi / 2 * i / 4
        tab.append((hw - rc + rc * math.cos(a), ht - rc + rc * math.sin(a)))
    for i in range(0, 4):
        a = math.pi / 2 + math.pi / 2 * i / 4
        tab.append((-hw + rc + rc * math.cos(a), ht - rc + rc * math.sin(a)))
    tab.append((-hw, ht - rc))
    plate = prism_xz("RsTab", tab, y0, y1, steel)
    cut(plate, cyl("Aperture", APERTURE_R, y0 - 2.0, y1 + 2.0, steel, z=SIGHT_Z, verts=20))
    rear_sight = flat(join([block, boss, plate, hole, recess, screw] + pins, "RearSight"))

    # ---------------- barrel: inside the receiver; the thread and its collar out front.
    tube = cyl("BarrelTube", 8.5, 0.0, Py(40.0), steel, verts=14)
    collar = cyl("Collar", 10.5, Py(36.0), THREAD_Y0, steel, verts=6)       # hex
    thread = cyl("Thread", 8.0, THREAD_Y0 - 0.5, MUZZLE_Y, steel, verts=16)
    bore = cyl("Bore", 5.8, MUZZLE_Y - 2.0, MUZZLE_Y + 0.1, dark, verts=12)
    barrel = flat(join([tube, collar, thread, bore], "Barrel"))

    # ---------------- bolt: its flank in the port (modelled closed).
    flank = box("BoltFlank", HW - 7.5, HW - 5.5, port[0] + 2.0, port[1] - 1.0, Pz(58.0), Pz(42.0), bright)
    face = box("BoltFace", -HW + 7.0, HW - 7.5, port[1] - 9.0, port[1] - 1.0, Pz(57.0), Pz(46.0), bright)
    bolt = flat(join([flank, face], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- charging handle: the knob on the left of the handguard top, in its
    # slot (folds forward; non-reciprocating).
    ch_slot = box("ChSlot", -HW - 0.6, -HW + 1.5, Py(165.0), Py(62.0), Pz(48.5), Pz(44.0), dark)
    ch_stem = box("ChStem", -HW - 7.0, -HW + 0.5, Py(78.0), Py(66.0), Pz(48.0), Pz(44.5), steel)
    ch_knob = box("ChKnob", -HW - 9.0, -HW - 4.0, Py(79.0), Py(63.0), Pz(51.0), Pz(40.0), poly)
    bevel(ch_knob, 1.2, 1, 30.0)
    charging = flat(join([ch_stem, ch_knob], "ChargingHandle"))
    receiver = flat(join([receiver, ch_slot], "Receiver"))

    # ---------------- trigger guard (part of the trigger housing, a flat band), the
    # magazine release lever behind the well.
    guard = sweep("Guard", Ps([(236.5, 128.0), (238.5, 136.0), (244.0, 140.0), (284.0, 140.0), (290.0, 135.0), (293.0, 122.0)]), 14.0, 4.0, poly)
    release = prism_yz("MagRelease", Ps([(208.0, 126.0), (213.0, 126.0), (214.0, 140.0), (211.0, 142.0), (209.0, 139.0)]), -6.0, 6.0, poly)
    tgroup = flat(join([guard, release], "TriggerGroup"))
    trigger = sweep("Trigger", Ps([(281.0, 113.0), (280.5, 121.0), (279.0, 128.0), (276.0, 135.0)]), 6.0, 3.2, steel)
    pivot(trigger, (0.0, Py(281.0), Pz(114.0)))

    # ---------------- selector: a lever each side, on a shaft through the housing.
    sp = (0.0, Py(291.0), Pz(89.0))
    shaft = cyl("SelShaft", 4.0, -HW + 5.0, HW - 5.0, steel, verts=10)
    shaft.rotation_euler = (0.0, 0.0, math.pi / 2)
    shaft.location = (0.0, sp[1] * S, sp[2] * S)
    levers = []
    for sx in (-1, 1):
        hub = cyl("SelHub%d" % sx, 6.0, 0.0, 2.5, steel, verts=10)
        hub.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        hub.location = (sx * (HW - 6.0) * S, sp[1] * S, sp[2] * S)
        x0, x1 = sorted((sx * (HW - 6.0), sx * (HW - 3.5)))
        lev = prism_yz("SelLever%d" % sx, [(sp[1] + 3.0, sp[2] + 2.5), (sp[1] + 15.0, sp[2] + 3.5), (sp[1] + 16.0, sp[2] - 1.5),
                                            (sp[1] + 3.0, sp[2] - 2.5)], x0, x1, steel)
        levers += [lev, hub]
    selector = flat(join(levers + [shaft], "Selector"))
    pivot(selector, sp)

    # ---------------- pistol grip.
    grip = chamfer_prism("GripBody", Ps([(326.0, 108.0), (290.0, 113.0), (293.0, 122.0), (301.0, 140.0), (307.0, 152.0), (312.0, 164.0),
                                         (318.0, 176.0), (322.0, 188.0), (326.0, 192.0), (336.0, 191.0), (346.0, 183.0), (357.0, 175.0),
                                         (360.0, 170.0), (356.0, 164.0), (348.0, 152.0), (341.0, 140.0), (333.0, 128.0), (328.0, 118.0)]), 14.0, 2.5, poly)
    for k in range(5):
        for sx in (-1, 1):
            cut(grip, box("GripLine", sx * 13.8 - 1.0, sx * 13.8 + 1.0, Py(318.0 + k * 3.0) - 0.6, Py(318.0 + k * 3.0) + 0.6,
                          Pz(170.0), Pz(150.0), poly))
    grip = flat(join([grip], "Grip"))

    # ---------------- stock: out straight behind, and folded along the right side (turned
    # 180 degrees about a hinge off the receiver's right rear corner).
    out = stock_parts(poly, rubber, steel, "O")
    stock_o = flat(join(out, "StockOut"))
    fold = stock_parts(poly, rubber, steel, "F")
    stock_f = flat(join(fold, "StockFolded"))
    hy = Py(HINGE_X) * S
    hx = (HW + 12.5) / 2.0 * S
    for v in stock_f.data.vertices:
        x, y = v.co.x, v.co.y
        v.co.x = 2 * hx - x
        v.co.y = 2 * hy - y

    mag = magazine(poly, dark)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (HW + 2.0, (port[0] + port[1]) / 2.0, Pz(50.0)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(291.0, 114.0)
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_mm": MUZZLE_Y - Py(578.5),
        "folded_length_mm": MUZZLE_Y - Py(HINGE_X + 2.0),
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "sight_z_m": SIGHT_Z * S,
        "thread_y": THREAD_Y0 * S,
        "muzzle_y": MUZZLE_Y * S,
        "travel_m": TRAVEL * S,
        "rail_top_m_top": RAIL_TOP * S,
        "top_rail_y": [RAIL_Y[0] * S, RAIL_Y[1] * S],
        "bottom_rail_bot_m": BRAIL_BOT * S,
        "bottom_rail_y": [BRAIL_Y[0] * S, BRAIL_Y[1] * S],
        "side_rail_y": [Py(132.0) * S, Py(92.0) * S],
        "side_rail_z_m": Pz(70.0) * S,
        "half_width_m": HW * S,
        # Support hand: round the front of the handguard (flat sides 45 mm apart), over the
        # bottom rail.
        "handguard_y": [Py(130.0) * S, Py(95.0) * S],
        "rail_top_m": 0.027,
        "forend_center_z_m": -0.004,
        # The vertical foregrip's place on the bottom rail (photo x 76).
        "vfg_y_m": Py(76.0) * S,
        "grip_width_m": 0.028,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 23.0, "depth": 36.0},
        "selector": [0.0, sp[1] * S, sp[2] * S],
        "trigger_face": [Py(278.5) * S, Pz(124.0) * S],
        "magazine_top": [0.0, Py(186.0) * S, Pz(104.0) * S],
        "thumb_x_extra": 6.0,
    }
    return dims, mag


if __name__ == "__main__":
    reset()
    dims, mag = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"UMP45: {tris} tris")
    with open(os.path.join(ASSET_DIR, "ump45_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "ump45.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    for v in mag.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "ump45_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote ump45.glb, ump45_mag.glb", json.dumps(dims))
