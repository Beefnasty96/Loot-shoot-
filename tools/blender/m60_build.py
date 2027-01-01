"""Builds the M60 machine gun (7.62 NATO, belt-fed, open bolt): the stamped receiver with
the humped feed cover, the tall leaf rear sight, the 100-round bandolier hanging on the
left with the belt up into the tray, the barrel with its gas cylinder, triangular front
sight and flash hider, the bipod (folded back under the barrel), the long forearm, the
pistol grip and trigger housing, the cocking handle on the right and the stock with its
shoulder rest.

Traced from the owner's right-side photo (2376.jpg, the muzzle on the right; the gun is
only 374 px long in it): P(x, y) = ((x - 287.5) * 2.955, (145 - y) * 2.955) mm, the bore
at photo y 145. The scale makes it the Army's 1,105 mm (43.5 in) with the 560 mm (22 in)
barrel. The photo has the bipod down; here it is folded.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/m60_build.py <dir>
Writes <dir>/m60.glb, m60_belt.glb and m60_dims.json.

Game nodes: Receiver (cover, sights, stock), Barrel (gas cylinder, bipod, front sight),
Bolt (with the cocking handle), Handguard, Grip, Trigger, Magazine (the bandolier and
the belt). Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 2.955, 287.5, 145.0


def P(x, y):
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(477.0)               # 560
BUTT_Y = PY(103.0)
HW = 22.0
GAS_Z = PZ(156.0)
SIGHT_Z = PZ(119.0)
FRONT_Y, LEAF_Y = PY(438.0), PY(258.5)
BOLT_TRAVEL = 120.0


def build():
    m = K.mats()
    park, dark, poly_m, steel, rubber = m["parked"], m["dark"], m["polymer"], m["gunmetal"], m["rubber"]
    canvas = K.material("Canvas", (0.16, 0.17, 0.09), rough=0.95, metal=0.0)

    # ---------------- receiver, the humped feed cover, rear sight, stock.
    rec = K.slab("RecBody", poly([(165, 136), (190, 134.8), (200, 134), (262, 134), (262, 162), (165, 162)]), HW, park, bev=1.8)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 1.0, PY(232), PY(256), PZ(157), PZ(148), dark))
    K.cut(rec, K.box("HandleSlot", HW - 2.0, HW + 1.0, PY(190), PY(232), PZ(153.5), PZ(151.5), dark))
    cover = K.slab("FeedCover", K.curve(poly([(197, 136.5), (197, 136.5), (200, 133), (206, 130), (216, 128), (230, 127.2), (246, 127.8), (256, 130.5), (262, 134.5), (262, 136.5), (262, 136.5)]), 3), HW + 3.0, park, bev=1.2)
    tray = K.slab("FeedTray", poly([(232, 134.5), (256, 134.5), (256, 136.5), (232, 136.5)]), HW + 8.0, park, bev=0.5, x=-4.0)
    latch = K.slab("CoverLatch", poly([(203, 131.5), (208, 131.5), (208, 136), (203, 136)]), HW + 4.5, park, bev=1.2)
    # Rear sight: a block with a protective ear each side; you look over the block, between the ears.
    leaf = K.block("RearSight", -12.0, 12.0, LEAF_Y - 2.2, LEAF_Y + 2.2, PZ(133.0), SIGHT_Z - 4.5, park, bev=0.6)
    staff = [K.flat(K.prism_xz("SightEar%d" % sx, [(sx * 8.0, PZ(133.0)), (sx * 17.0, PZ(133.0)), (sx * 15.5, SIGHT_Z + 15.0), (sx * 12.5, SIGHT_Z + 20.0), (sx * 9.5, SIGHT_Z + 20.0), (sx * 8.0, SIGHT_Z + 15.0)][::sx],
                                    LEAF_Y - 3.0, LEAF_Y + 3.0, park)) for sx in (-1, 1)]
    staff.append(K.block("SightKnob", 16.5, 22.0, LEAF_Y - 3.5, LEAF_Y + 3.5, SIGHT_Z - 14.0, SIGHT_Z - 7.0, steel, bev=1.2))
    staff.append(K.slab("CoverPlate", poly([(207, 127.6), (252, 125.4), (252, 129.5), (207, 131.5)]), 15.0, park, bev=1.0))
    staff.append(K.slab("CoverLabel", poly([(214, 126.9), (240, 125.6), (240, 126.6), (214, 127.9)]), 9.0, steel, bev=0.0))
    staff.append(K.block("CoverCatch", -10.0, 10.0, PY(197), PY(207), PZ(134.0), PZ(126.8), park, bev=1.4))
    leaf_base = K.slab("LeafBase", poly([(255, 130.5), (263, 130.5), (263, 134), (255, 134)]), 9.0, park, bev=0.8)
    stock = K.soft("Stock", K.curve(poly([(106, 130.5), (106, 130.5), (135, 135.5), (166, 136.5), (166, 136.5), (166, 163), (166, 163), (158, 166), (150, 169), (135, 178.5), (121, 184.5), (107, 185.5), (107, 185.5)]), 3), HW + 1.0, rubber, rx=9.0, rz=3.0, seg=3, keep=K.vertical)
    plate = K.slab("ButtPlate", poly([(103, 129.5), (107, 129.5), (107, 185.5), (103, 183.5)]), HW, park, bev=2.0)
    rest = K.flat(K.sweep("ShoulderRest", [P(105, 130), P(110, 127), P(122, 128.5)], 30.0, 3.0, park))
    band = K.slab("StockBand", poly([(160, 135), (168, 135), (168, 164.5), (160, 166.5)]), HW + 1.8, park, bev=1.0)
    trunnion = K.slab("Trunnion", poly([(256, 137), (268, 137), (268, 163), (256, 163)]), HW + 1.0, park, bev=1.5)
    receiver = K.join([rec, cover, tray, latch, leaf, leaf_base, stock, plate, rest, band, trunnion] + staff, "Receiver")

    # ---------------- barrel, gas cylinder, front sight, flash hider, carrying handle, bipod (folded back).
    tube = K.barrel("BarrelTube", [(PY(262), PY(356), 15.0), (PY(356), PY(440), 12.5), (PY(440), MUZZLE_Y - 50.0, 10.5)], steel, dark, 4.0)
    hider = K.hex_y("FlashHider", 12.5, MUZZLE_Y - 52.0, MUZZLE_Y, steel, n=10)
    K.cut(hider, K.cyl("HiderBore", 6.0, MUZZLE_Y - 40.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(MUZZLE_Y - 40.0, MUZZLE_Y - 8.0, -2.2, 2.2)], 20.0, dark)
    gas = K.cyl("GasCylinder", 11.0, PY(330), PY(415), park, z=GAS_Z, verts=14)
    gas_plug = K.hex_y("GasPlug", 9.5, PY(415), PY(420), park, z=GAS_Z, n=6)
    gas_block = K.slab("GasBlock", poly([(386, 140), (394, 140), (394, 162), (386, 162)]), 12.5, park, bev=2.0)
    # Front sight: a blade up to a round hood, the post standing in the middle of the ring.
    fs = K.join([K.slab("FrontBlade", poly([(433.5, 141), (436.3, 124.6), (439.7, 124.6), (442.5, 141)]), 2.2, park, bev=0.0),
                 K.ring_y("FrontHood", 16.0, 13.2, FRONT_Y - 3.0, FRONT_Y + 3.0, SIGHT_Z, park, seg=18),
                 K.box("FrontPost", -1.8, 1.8, FRONT_Y - 1.2, FRONT_Y + 1.2, SIGHT_Z - 14.0, SIGHT_Z, park)], "FrontSight")
    fs_base = K.slab("FrontBase", poly([(433, 140), (443, 140), (443, 151), (433, 151)]), 9.0, park, bev=1.5)
    handle = K.flat(K.sweep("CarryHandle", [P(280, 139), P(284, 133.5), P(346, 133.5), P(350, 139)], 12.0, 5.0, park))
    heat = K.slab("BarrelCover", poly([(268, 138), (278, 138), (279.5, 135), (290, 135), (291.5, 138), (354, 139), (357, 144), (357, 152), (268, 152)]), 19.0, park, bev=2.0)
    hribs = [K.box("CoverSlot%d_%d" % (sx, k), sx * 18.6, sx * 19.4, PY(276 + k * 7.0), PY(279.5 + k * 7.0), PZ(150), PZ(141), dark) for sx in (-1, 1) for k in range(11)]
    legs = []
    for sx in (-1, 1):
        legs.append(K.slab("BipodLeg%d" % sx, poly([(362, 162), (437, 159), (437, 163), (362, 166)]), 3.0, park, bev=1.0, x=sx * 19.0))
        legs.append(K.slab("BipodFoot%d" % sx, poly([(358, 160), (363, 160), (363, 168), (358, 168)]), 6.0, park, bev=1.0, x=sx * 19.0))
    yoke = K.slab("BipodYoke", poly([(434, 150), (441, 150), (441, 164), (434, 164)]), 23.0, park, bev=2.0)
    barrel = K.join([tube, hider, gas, gas_plug, gas_block, fs_base, fs, handle, heat, yoke] + legs + hribs, "Barrel")

    bolt = K.block("BoltBody", -HW + 5.0, HW - 2.2, PY(230), PY(258), PZ(158), PZ(147), steel, bev=0.5)
    knob = K.block("CockingHandle", HW - 1.0, HW + 16.0, PY(226), PY(231), PZ(155), PZ(150), park, bev=1.5)
    bolt = K.join([bolt, knob], "Bolt")

    # ---------------- forearm: long, ribbed, under the barrel cover.
    hg = K.soft("HandguardBody", poly([(262, 152), (354, 152), (357, 157), (356.5, 164), (351, 168), (262, 168)]), 24.0, poly_m, rx=12.0, rz=3.0, seg=3, keep=K.vertical)
    ribs = [K.block("HgRib%d_%d" % (sx, k), sx * 23.4, sx * 25.0, PY(268 + k * 8.0), PY(271.5 + k * 8.0), PZ(166), PZ(154), poly_m, bev=0.8)
            for sx in (-1, 1) for k in range(11)]
    handguard = K.join([hg] + ribs, "Handguard")

    grip = K.soft("GripBody", K.curve(poly([(212, 163), (212, 163), (234.5, 165), (234.5, 165), (229, 180), (223.5, 196), (221, 198.5), (221, 198.5), (208, 197.5), (205.5, 192), (210, 180)]), 3), 15.0, poly_m,
                  rx=6.0, rz=2.5, seg=3, keep=lambda p, q: False)
    housing = K.slab("TriggerHousing", poly([(202, 161), (252, 161), (250, 168), (204, 168)]), 12.0, park, bev=1.5)
    guard = K.guard(K.smooth_path(poly([(251, 167), (251.5, 176), (247, 181), (238, 181.5), (231, 177)]), 3), 5.5, park, thick=3.0)
    grip = K.join([grip, housing, guard], "Grip")
    trig = K.slab("Trigger", K.curve(poly([(237, 167), (237, 167), (240.3, 167), (240.3, 167), (239.8, 172), (241.8, 176.5), (240.3, 178), (240.3, 178), (237.3, 173)]), 3), 3.4, park, bev=0.4)
    K.pivot(trig, (0.0, PY(238.5), PZ(167.0)))

    # ---------------- the bandolier on the left and the belt up into the tray.
    bx0, bx1 = -HW - 62.0, -HW - 6.0
    bag = K.soft("Bandolier", poly([(226, 152), (258, 152), (258, 190), (226, 190)]), (bx1 - bx0) / 2.0, canvas, rx=7.0, rz=5.0, x=(bx0 + bx1) / 2.0)
    hanger = K.slab("BagHanger", poly([(236, 149), (250, 149), (250, 153), (236, 153)]), (bx1 - bx0) / 2.0 - 6.0, park, bev=1.0, x=(bx0 + bx1) / 2.0 + 8.0)
    belt = []
    zt = PZ(134.5)
    for k in range(9):
        x = -HW - 34.0 + k * 7.0
        z = zt + 6.0 if k >= 5 else zt + 6.0 - (5 - k) * (5 - k) * 2.4
        belt.append(K.cartridge("BeltRound%d" % k, 6.0, 51.0, 20.0, m["brass"], m["copper"], x=x, z=z, y0=PY(233.5), neck=(38.0, 4.3), verts=8))
        belt.append(K.block("Link%d" % k, x - 3.4, x + 3.4, PY(238), PY(244), z + 3.0, z + 6.6, m["black"], bev=0.5))
    mag = K.join([bag, hanger] + belt, "Magazine")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, LEAF_Y, SIGHT_Z), (HW + 6.0, PY(244.0), PZ(153.0)))
    tf = P(241.0, 174.0)
    frame = {"front_top": [PY(232.0), PZ(166.0) + 20.0], "angle": 17.0, "depth": 46.0}
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, LEAF_Y, SIGHT_Z), barrel_in=22.0, bolt_travel_mm=BOLT_TRAVEL,
                       knob=[(HW + 8.0) * K.S, PY(228.0) * K.S, PZ(152.5) * K.S],
                       **K.hold(frame, 30.0, (PY(285.0), PY(345.0)), 24.0, PZ(160.0), tf, (bx0 + 28.0, PZ(152.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "m60", dims, mag=("m60_belt", mag))
