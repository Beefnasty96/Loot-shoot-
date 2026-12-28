"""Builds the AKM (7.62x39mm) with wood furniture: stamped receiver with the ribbed top
cover, tangent rear sight, wood upper and lower handguards, the gas tube and block, the
front sight tower, the slant brake, the 30-round steel magazine, the wood pistol grip and
fixed stock with its steel butt plate.

Usage:  python3 akm_build.py <asset_dir>
Writes <asset_dir>/akm.glb, akm_mag.glb (the magazine on its own, centred, for the item)
and akm_dims.json (sight line, grip and handguard for `arms_build.py <dir> akm`).

Traced from the user's right-side photo (muzzle right, 514 px wide). The published
figures fix the scale and the sights: 880 mm overall, from the back of the butt plate
(x 32) to the end of the brake (x 485.5), is 1.945 mm a pixel; the 415 mm barrel puts
the bolt face at x 268.5, the bore at y 185. The sight line is 48.5 mm over the bore
and the sight radius 378 mm.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, bolt face
at Y = 0; exported Y-up so Godot sees -Z forward. Angular shapes: flat sides with
chamfered edges, flat shading on the steel.

Game nodes: Receiver, TopCover, RearSight, FrontSight, Barrel (with the gas block and
tube), Handguard (upper and lower), Stock, Grip, TriggerGroup (guard and mag catch),
Trigger, Selector (the safety lever on the right, pivots at its back end), Bolt (the
carrier with the charging handle, seen in the port), Brake (the slant brake on the
thread), Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, smooth, sweep, tapered_prism  # noqa: E402
from m1911_build import prism_xz  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PX = 1.945                     # mm per photo pixel
X_BOLT, Y_BORE = 268.5, 185.0


def P(x, y):
    """Photo pixel -> (forward mm, up mm). The photo's muzzle points right."""
    return ((x - X_BOLT) * PX, (Y_BORE - y) * PX)


def Py(x):
    return (x - X_BOLT) * PX


def Pz(y):
    return (Y_BORE - y) * PX


MUZZLE_Y = 415.0               # the barrel's end (inside the brake)
BRAKE_Y0, BRAKE_Y1 = Py(478.0), Py(485.5)
SIGHT_Z = 48.5
FRONT_Y = Py(473.5)
REAR_Y = FRONT_Y - 378.0
REC_HW = 15.0
REC_TOP, REC_BOT = Pz(167.0), Pz(202.5)
COVER_LOW = Pz(178.0)          # the top cover's lower edge, down the sides
REC_REAR, REC_FRONT = Py(158.0), Py(296.0)
TRAVEL = 105.0                 # the carrier's stroke
NOTCH_HW = 1.2
POST_HW = 1.0
GAS_Z, GAS_R = Pz(172.0), 9.3


def flat(ob):
    for poly in ob.data.polygons:
        poly.use_smooth = False
    return ob


def resample(pts, n):
    """n points evenly along a polyline (photo pixels)."""
    import numpy as np
    a = np.array(pts, float)
    seg = np.hypot(*np.diff(a, axis=0).T)
    s = np.concatenate([[0.0], np.cumsum(seg)])
    t = np.linspace(0.0, s[-1], n)
    return list(zip(np.interp(t, s, a[:, 0]), np.interp(t, s, a[:, 1])))


# The magazine's edges, traced (photo pixels), top to bottom.
MAG_FRONT = [(266.0, 201.0), (267.0, 207.0), (270.0, 218.0), (273.0, 224.0), (276.0, 230.0), (279.0, 235.0), (282.0, 239.0),
             (285.0, 243.0), (288.0, 246.0), (291.0, 250.0), (294.0, 253.0), (297.0, 255.0), (300.0, 258.0), (303.0, 260.0),
             (306.0, 263.0), (309.5, 265.5)]
MAG_REAR = [(236.0, 202.0), (237.0, 217.0), (240.0, 226.0), (243.0, 234.0), (246.0, 240.0), (249.0, 246.0), (252.0, 251.0),
            (255.0, 256.0), (258.0, 260.0), (261.0, 264.0), (264.0, 267.0), (267.0, 270.0), (270.0, 274.0), (273.0, 276.0),
            (276.0, 279.0), (279.0, 281.0), (282.0, 284.0), (285.0, 286.0), (288.0, 288.0), (291.0, 290.0), (294.0, 291.0)]


def magazine(steel, dark):
    """The 30-round steel magazine, its curve from the photo; three pressed ribs a side,
    a floor plate."""
    n = 18
    fr = resample(MAG_FRONT, n)
    rr = resample(MAG_REAR, n)
    outline = [P(*p) for p in fr] + [P(*p) for p in rr[::-1]]
    body = prism_yz("MagBody", outline, -13.0, 13.0, steel)
    bevel(body, 1.5, 1)
    ribs = []
    for k, f in enumerate((0.28, 0.5, 0.72)):
        lo = [P(fr[i][0] * (1 - f + 0.035) + rr[i][0] * (f - 0.035), fr[i][1] * (1 - f + 0.035) + rr[i][1] * (f - 0.035)) for i in range(2, n - 1)]
        hi = [P(fr[i][0] * (1 - f - 0.035) + rr[i][0] * (f + 0.035), fr[i][1] * (1 - f - 0.035) + rr[i][1] * (f + 0.035)) for i in range(2, n - 1)]
        for sx in (-1, 1):
            ribs.append(prism_yz("Rib%d%d" % (k, sx), lo + hi[::-1], sx * 12.8, sx * 14.0, steel))
    # Floor plate across the bottom, a little proud of the body.
    fb, rb = P(*MAG_FRONT[-1]), P(*MAG_REAR[-1])
    dy, dz = fb[0] - rb[0], fb[1] - rb[1]
    L = math.hypot(dy, dz)
    uy, uz = dy / L, dz / L
    ny, nz = uz, -uy                                   # outward (down/back)
    plate = prism_yz("MagPlate", [(rb[0] - uy * 2, rb[1] - uz * 2), (fb[0] + uy * 2, fb[1] + uz * 2),
                                  (fb[0] + uy * 2 + ny * 3.5, fb[1] + uz * 2 + nz * 3.5), (rb[0] - uy * 2 + ny * 3.5, rb[1] - uz * 2 + nz * 3.5)],
                     -14.5, 14.5, steel)
    bevel(plate, 1.0, 1)
    lips = prism_yz("MagLips", [P(239.0, 199.0), P(263.0, 199.0), P(263.0, 202.0), P(239.0, 202.0)], -9.0, 9.0, dark)
    return flat(join([body, plate, lips] + ribs, "Magazine"))


def build():
    steel = material("AkSteel", (0.05, 0.052, 0.058), rough=0.5, metal=0.55)        # blued / painted black
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    wood = material("AkWood", (0.33, 0.15, 0.06), rough=0.55, metal=0.0)            # laminated birch, reddish
    bright = material("CarrierSteel", (0.16, 0.16, 0.17), rough=0.4, metal=0.75)

    # ---------------- receiver: the stamped box (flat sides, its bottom edge chamfered),
    # the front trunnion, the ejection port on the right, rivets.
    rsec = [(-REC_HW, COVER_LOW + 1.0), (REC_HW, COVER_LOW + 1.0), (REC_HW, REC_BOT + 2.0), (REC_HW - 2.0, REC_BOT),
            (-REC_HW + 2.0, REC_BOT), (-REC_HW, REC_BOT + 2.0)]
    rec = prism_xz("RecBody", rsec, REC_REAR, Py(284.0), steel)
    port_y0, port_y1 = Py(240.0), Py(281.0)
    cut(rec, box("PortCut", REC_HW - 5.0, REC_HW + 3.0, port_y0, port_y1, Pz(196.0), COVER_LOW + 3.0, steel))
    port_back = box("PortBack", REC_HW - 5.5, REC_HW - 4.5, port_y0, port_y1, Pz(197.0), COVER_LOW, dark)
    trun = prism_xz("Trunnion", [(-REC_HW - 0.3, Pz(170.0)), (REC_HW + 0.3, Pz(170.0)), (REC_HW + 0.3, REC_BOT + 6.0),
                                 (REC_HW - 2.5, REC_BOT + 2.0), (-REC_HW + 2.5, REC_BOT + 2.0), (-REC_HW - 0.3, REC_BOT + 6.0)],
                    Py(282.0), REC_FRONT, steel)
    # The rear trunnion block the stock's tang goes into, and the magazine well's opening.
    rear = box("RearTrunnion", -REC_HW - 0.3, REC_HW + 0.3, REC_REAR - 2.0, REC_REAR + 14.0, Pz(205.0), COVER_LOW + 1.0, steel)
    bevel(rear, 1.0, 1)
    rivets = []
    for k, (x, y) in enumerate(((165.0, 196.0), (172.0, 196.0), (232.0, 199.0), (262.0, 199.0), (288.0, 197.0), (288.0, 189.0),
                                (291.0, 193.0))):
        for sx in (-1, 1):
            rv = cyl("Rivet%d%d" % (k, sx), 1.6, 0.0, 0.6, steel, verts=8)
            rv.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            rv.location = (sx * (REC_HW + (0.3 if x > 282 else 0.0)) * S, Py(x) * S, Pz(y) * S)
            rivets.append(rv)
    # The magazine well dimple over the magazine (both sides).
    dimples = [box("Dimple%d" % sx, sx * (REC_HW - 0.4), sx * (REC_HW + 0.5), Py(243.0), Py(258.0), Pz(201.0), Pz(197.0), steel) for sx in (-1, 1)]
    # The optic dovetail rail down the left side (the side mount clamps on it).
    side_rail = prism_xz("SideRail", [(-REC_HW + 0.2, 0.0), (-REC_HW - 2.0, 0.0), (-REC_HW - 3.2, 1.5), (-REC_HW - 3.2, 12.5),
                                      (-REC_HW - 2.0, 14.0), (-REC_HW + 0.2, 14.0)], Py(190.0), Py(250.0), steel)
    receiver = flat(join([rec, port_back, trun, rear, side_rail] + rivets + dimples, "Receiver"))

    # ---------------- top cover: the stamped cover from the rear sight back, a flat
    # topped arch with chamfered shoulders, its ribs, the recoil spring button at the back.
    csec = [(-REC_HW - 0.6, COVER_LOW), (REC_HW + 0.6, COVER_LOW), (REC_HW + 0.6, REC_TOP - 9.0), (REC_HW - 4.5, REC_TOP - 1.5),
            (REC_HW - 8.0, REC_TOP), (-REC_HW + 8.0, REC_TOP), (-REC_HW + 4.5, REC_TOP - 1.5), (-REC_HW - 0.6, REC_TOP - 9.0)]
    cover = prism_xz("CoverBody", csec, Py(160.0), Py(280.0), steel)
    cut(cover, prism_yz("CoverRearRound", [(Py(156.0), REC_TOP + 2.0), (Py(166.0), REC_TOP + 2.0), (Py(158.0), REC_TOP - 6.0),
                                           (Py(156.0), REC_TOP - 6.0)], -20.0, 20.0, steel))
    ribs = [box("CoverRib%d" % k, -5.0, 5.0, Py(180.0 + k * 26.0), Py(183.0 + k * 26.0), REC_TOP - 0.2, REC_TOP + 0.9, steel) for k in range(4)]
    button = cyl("SpringButton", 4.0, Py(158.0), Py(161.0), steel, z=REC_TOP - 8.0, verts=12)
    top_cover = flat(join([cover, button] + ribs, "TopCover"))

    # ---------------- rear sight: the block on the trunnion, the leaf (hinged at the
    # front) with its slider and the U notch at the back, 378 mm from the front post.
    rsb = prism_yz("RearBlock", [P(279.0, 168.0), P(296.0, 168.0), P(296.0, 163.5), P(284.0, 166.0)], -12.0, 12.0, steel)
    rsb_body = box("RearBlockBody", -12.0, 12.0, Py(279.0), Py(296.0), Pz(178.0), Pz(167.5), steel)
    leaf = prism_yz("Leaf", [(REAR_Y - 2.0, Pz(167.0)), (Py(296.0), Pz(167.0)), (Py(296.0), Pz(165.0)), (REAR_Y + 8.0, SIGHT_Z + 1.0),
                             (REAR_Y - 2.0, SIGHT_Z + 3.0)], -8.0, 8.0, steel)
    cut(leaf, box("Notch", -NOTCH_HW, NOTCH_HW, REAR_Y - 6.0, REAR_Y + 6.0, SIGHT_Z, SIGHT_Z + 6.0, steel))
    slider = box("Slider", -9.5, 9.5, REAR_Y + 10.0, REAR_Y + 22.0, Pz(166.0), SIGHT_Z - 4.5, steel)
    bevel(slider, 0.6, 1)
    rear_sight = flat(join([rsb, rsb_body, leaf, slider], "RearSight"))

    # ---------------- barrel, gas block, gas tube.
    tube = cyl("BarrelTube", 7.6, REC_FRONT - 2.0, MUZZLE_Y, steel, verts=18)
    bore = cyl("Bore", 3.9, MUZZLE_Y - 2.0, MUZZLE_Y + 0.1, dark, verts=10)
    gas_tube = cyl("GasTube", GAS_R, Py(365.0), Py(413.0), steel, z=GAS_Z, verts=14)
    block = prism_yz("GasBlock", [P(409.0, 166.5), P(414.0, 167.5), P(418.0, 172.0), P(422.0, 180.0), P(423.5, 185.0), P(422.0, 190.0),
                                  P(417.0, 194.0), P(412.0, 194.0), P(409.0, 190.0)], -11.0, 11.0, steel)
    bevel(block, 1.2, 1)
    rod = cyl("CleaningRod", 3.0, Py(372.0), Py(463.0), steel, z=Pz(191.5), verts=8)
    rod_tip = cyl("RodTip", 3.8, Py(458.0), Py(463.0), steel, z=Pz(191.5), verts=8)
    barrel = join([tube, bore, gas_tube, block, rod, rod_tip], "Barrel")
    smooth(barrel, 40.0)

    # ---------------- front sight: the base clamped on the barrel, its tower of two ears
    # round the post (the ears' hole under it), the post's tip on the sight line.
    base = prism_yz("FsBase", [P(461.0, 177.0), P(478.0, 177.0), P(478.0, 191.0), P(474.0, 193.5), P(463.0, 193.5), P(461.0, 190.0)],
                    -10.0, 10.0, steel)
    bevel(base, 1.0, 1)
    ears = []
    for sx in (-1, 1):
        x0, x1 = sorted((sx * 6.8, sx * 9.0))
        ear = prism_yz("Ear%d" % sx, [P(466.5, 177.0), P(467.5, 157.5), P(476.5, 157.5), P(477.5, 177.0)], x0, x1, steel)
        ears.append(ear)
    bridge = box("EarBridge", -9.0, 9.0, Py(466.5), Py(477.5), Pz(177.0), Pz(173.5), steel)
    post = box("Post", -POST_HW, POST_HW, FRONT_Y - 1.2, FRONT_Y + 1.2, Pz(174.0), SIGHT_Z, steel)
    post_base = cyl("PostDrum", 3.2, FRONT_Y - 3.0, FRONT_Y + 3.0, steel, z=Pz(174.0) + 1.0, verts=12)
    front_sight = flat(join([base, bridge, post, post_base] + ears, "FrontSight"))

    # ---------------- slant brake on the thread (the left side of its nose cut away).
    brake = cyl("BrakeBody", 9.3, BRAKE_Y0 - 1.0, BRAKE_Y1, steel, verts=16)
    cut(brake, prism_yz("Slant", [(BRAKE_Y1 - 9.0, 12.0), (BRAKE_Y1 + 2.0, 12.0), (BRAKE_Y1 + 2.0, -3.0)], -14.0, 2.0, steel))
    cut(brake, cyl("BrakeBore", 4.6, BRAKE_Y0, BRAKE_Y1 + 2.0, steel, verts=12))
    brake = join([brake], "Brake")
    smooth(brake, 40.0)

    # ---------------- handguards: the wood lower one round the barrel (flat sides,
    # chamfered bottom edges), the upper one over the gas tube.
    lower = prism_yz("LowerHg", [P(297.0, 179.5), P(366.0, 179.5), P(372.0, 181.0), P(377.0, 184.0), P(378.5, 189.0), P(375.0, 193.0),
                                 P(369.0, 196.0), P(303.0, 198.0), P(297.0, 198.0)], -18.5, 18.5, wood)
    for sx in (-1, 1):
        cut(lower, prism_xz("LowerCh%d" % sx, [(sx * 19.0, Pz(198.0) - 1.0), (sx * 19.0, Pz(198.0) + 7.0), (sx * 13.0, Pz(198.0) - 1.0)],
                            Py(290.0), Py(380.0), wood))
    # The finger grooves along its sides.
    for sx in (-1, 1):
        cut(lower, box("LowerGroove%d" % sx, sx * 17.6, sx * 19.5, Py(312.0), Py(362.0), Pz(191.0), Pz(188.0), wood))
    retainer = box("HgRetainer", -16.5, 16.5, Py(293.0), Py(297.5), Pz(199.0), Pz(178.0), steel)
    upper = prism_yz("UpperHg", [P(322.0, 177.0), P(322.0, 165.5), P(330.0, 163.5), P(364.0, 164.5), P(369.0, 166.5), P(371.0, 172.0),
                                 P(371.5, 177.0)], -14.0, 14.0, wood)
    for sx in (-1, 1):
        cut(upper, prism_xz("UpperCh%d" % sx, [(sx * 14.5, Pz(163.5) + 1.0), (sx * 14.5, Pz(163.5) - 7.0), (sx * 8.0, Pz(163.5) + 1.0)],
                            Py(318.0), Py(375.0), wood))
    gas_lock = box("GasLock", 6.0, 16.0, Py(316.0), Py(322.0), Pz(176.0), Pz(167.0), steel)
    # The gas tube's bare steel back end, from the rear sight block to the upper handguard
    # (it locks into the block; without it there was an open gap here).
    tube_rear = cyl("GasTubeRear", GAS_R - 1.3, Py(294.5), Py(324.0), steel, z=GAS_Z, verts=14)
    handguard = flat(join([lower, retainer, upper, gas_lock, tube_rear], "Handguard"))

    # ---------------- stock: the traced outline (the hump of the comb), a little wider
    # at the butt, the steel butt plate.
    top = [(158.0, 181.5), (152.0, 184.0), (146.0, 185.0), (140.0, 186.0), (128.0, 188.0), (118.0, 189.0), (112.0, 187.5), (106.0, 186.2),
           (98.0, 186.0), (86.0, 187.0), (74.0, 189.0), (62.0, 190.0), (50.0, 192.0), (38.5, 193.5)]
    bottom = [(38.5, 245.5), (44.0, 245.0), (56.0, 242.0), (68.0, 238.0), (80.0, 233.0), (92.0, 229.0), (104.0, 225.0), (116.0, 220.0),
              (128.0, 216.0), (140.0, 212.0), (152.0, 208.0), (158.0, 206.0)]
    outline = [P(*p) for p in top + bottom]
    # Rounded along the comb and the belly (detail_kit.round_prism); the ends stay square.
    from detail_kit import round_prism, vertical
    stock = round_prism("StockBody", outline, None, None, wood, 9.0, 5.0, keep=vertical,
                        hw=lambda y: 15.0 + (Py(158.0) - y) / (Py(158.0) - Py(38.5)) * 5.0)
    plate = round_prism("ButtPlate", [P(38.5, 193.5), P(32.0, 193.5), P(38.5, 246.0), P(40.5, 246.0), P(40.5, 244.0)],
                        -20.5, 20.5, steel, 9.0, 5.0, keep=vertical)
    tang = box("Tang", -9.0, 9.0, Py(150.0), REC_REAR + 2.0, Pz(196.0), Pz(186.0), steel)
    stock = flat(join([stock, plate, tang], "Stock"))

    # ---------------- pistol grip: wood, its traced outline, its edges rounded.
    gpts = [(168.0, 207.0), (189.5, 207.0), (190.0, 214.0), (188.0, 222.0), (185.0, 229.0), (182.0, 238.0), (179.0, 247.0),
            (176.0, 256.0), (173.0, 259.5), (162.0, 259.0), (157.0, 255.0), (155.5, 248.0), (158.0, 237.0), (162.0, 228.0),
            (165.0, 218.0), (167.0, 210.0)]
    grip = round_prism("GripBody", [P(*p) for p in gpts], -14.0, 14.0, wood, 7.0, 4.0)
    grooves = [box("GripGroove%d%d" % (k, sx), sx * 13.6, sx * 14.6, Py(162.0 + k * 4.0) - 0.8, Py(162.0 + k * 4.0) + 0.8,
                   Pz(250.0), Pz(214.0), wood) for k in range(4) for sx in (-1, 1)]
    for g in grooves:
        cut(grip, g)
    grip = flat(join([grip], "Grip"))

    # ---------------- trigger guard (a stamped strip), the magazine catch paddle.
    guard = sweep("Guard", [P(190.5, 203.0), P(190.5, 217.0), P(193.0, 220.5), P(219.0, 220.5), P(222.0, 218.0), P(223.0, 203.0)],
                  10.0, 3.2, steel)
    catch = prism_yz("MagCatch", [P(225.0, 202.5), P(231.0, 202.5), P(230.5, 215.0), P(232.0, 222.0), P(226.5, 222.0), P(225.5, 213.0)],
                     -5.0, 5.0, steel)
    tgroup = flat(join([guard, catch], "TriggerGroup"))
    trigger = sweep("Trigger", [P(198.0, 202.0), P(197.0, 209.0), P(198.5, 214.0), P(202.5, 217.5)], 5.0, 3.0, steel)
    pivot(trigger, (0.0, Py(198.0), Pz(203.0)))

    # ---------------- safety lever (right side): pivots at its back end, runs forward
    # over the carrier's slot, the thumb tab at the front.
    sp = (REC_HW + 0.5, Py(186.0), Pz(187.0))
    lever = prism_yz("SafetyLever", [P(184.0, 185.0), P(200.0, 184.0), P(236.0, 181.5), P(240.0, 182.0), P(241.0, 188.5), P(236.5, 189.5),
                                     P(200.0, 190.0), P(184.0, 190.0)], sp[0], sp[0] + 1.6, steel)
    hub = cyl("SafetyHub", 5.5, 0.0, 2.2, steel, verts=12)
    hub.rotation_euler = (0.0, 0.0, -math.pi / 2)
    hub.location = (sp[0] * S, sp[1] * S, sp[2] * S)
    selector = flat(join([lever, hub], "Selector"))
    pivot(selector, sp)

    # ---------------- carrier: its flank in the port, the charging handle at the front
    # right (stroke 105 mm). Modelled forward (closed).
    flank = box("CarrierFlank", REC_HW - 4.4, REC_HW - 2.5, port_y0 + 2.0, port_y1 - 1.0, Pz(195.0), COVER_LOW - 1.5, bright)
    bolt_face = box("BoltFace", -REC_HW + 4.0, REC_HW - 4.4, port_y1 - 10.0, port_y1 - 1.0, Pz(195.0), Pz(186.0), bright)
    handle_arm = box("HandleArm", REC_HW - 1.0, REC_HW + 8.0, Py(279.0), Py(284.5), Pz(182.0), Pz(178.5), bright)
    knob = cyl("HandleKnob", 4.5, 0.0, 9.0, bright, verts=12)
    knob.rotation_euler = (0.0, 0.0, -math.pi / 2)
    knob.location = ((REC_HW + 6.0) * S, Py(281.5) * S, Pz(180.0) * S)
    bolt = flat(join([flank, bolt_face, handle_arm, knob], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    mag = magazine(steel, dark)

    empty("Muzzle", (0.0, BRAKE_Y1, 0.0))
    empty("EjectionPort", (REC_HW + 2.0, (port_y0 + port_y1) / 2.0, Pz(190.0)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(189.5, 207.0)
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_mm": BRAKE_Y1 - Py(32.0),
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "thread_y": BRAKE_Y0 * S,
        "muzzle_y": MUZZLE_Y * S,
        "brake_y": BRAKE_Y1 * S,
        "travel_m": TRAVEL * S,
        "rec_top_m": REC_TOP * S,
        "rail_y": [Py(190.0) * S, Py(250.0) * S],
        # Support hand: the lower handguard (flat sides 37 mm apart, centred 7 mm under the bore).
        "handguard_y": [Py(306.0) * S, Py(362.0) * S],
        "rail_top_m": 0.0195,
        "forend_center_z_m": -0.0068,
        "grip_width_m": 0.028,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 17.0, "depth": 42.0},
        "selector": [0.0, Py(176.0) * S, Pz(198.0) * S],
        "trigger_face": [Py(197.5) * S, Pz(211.0) * S],
        "magazine_top": [0.0, Py(251.0) * S, Pz(202.0) * S],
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
    print(f"AKM: {tris} tris")
    with open(os.path.join(ASSET_DIR, "akm_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "akm.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    for v in mag.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "akm_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote akm.glb, akm_mag.glb", json.dumps(dims))
