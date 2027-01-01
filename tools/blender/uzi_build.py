"""Builds the IMI Uzi (9x19mm, open bolt): the long pressed-steel receiver with the
grooves along its sides and the cocking knob on top, the round-eared sight housings
front and back, the barrel and its knurled nut, the ribbed handguard, the grip frame with
the grip safety (the magazine goes up through the grip), the 32-round magazine and the
folding steel stock (folded under the receiver, and out).

Traced from the owner's poster (2369.jpg, the big right-side view, the muzzle on the
right): P(x, y) = ((x - 277) * 1.27, (162 - y) * 1.27) mm, the bore at photo y 162. The
scale makes receiver and barrel 470 mm (IMI's length with the stock folded). The stock in
that picture is shortened, so the stock here is laid out to IMI's 650 mm instead.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/uzi_build.py <dir>
Writes <dir>/uzi.glb, uzi_mag.glb and uzi_dims.json.

Game nodes: Receiver (with the sights), Barrel, Bolt (shown in the ejection port, with
the cocking knob), Handguard, Grip, Trigger, Selector, Magazine, StockFolded, StockOut.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.27, 277.0, 162.0


def P(x, y):
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(482.0)               # 260
REC_Y0, REC_Y1 = PY(112.0), PY(400.0)
REC_Z0, REC_Z1 = PZ(181.0), PZ(131.0)
HW = 21.0
SIGHT_Z = PZ(113.0)
FRONT_Y, PEEP_Y = PY(383.0), PY(132.0)
BUTT_OUT = MUZZLE_Y - 650.0
BOLT_TRAVEL = 70.0


def build():
    m = K.mats()
    park, dark, poly_m, steel = m["parked"], m["dark"], m["polymer"], m["gunmetal"]

    # ---------------- receiver: the pressed box, the top cover, grooves, the two sight housings.
    rec = K.slab("RecBody", poly([(112, 133), (400, 133), (400, 178), (290, 181), (112, 181)]), HW, park, bev=1.5)
    cover = K.slab("TopCover", poly([(150, 127), (365, 127), (365, 134), (150, 134)]), HW - 1.5, park, bev=1.0)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 1.0, PY(212), PY(252), PZ(158), PZ(134), dark))
    grooves = []
    for sx in (-1, 1):
        for y in (150.0, 160.0):
            for (xa, xb) in ((150, 206), (256, 284)):
                grooves.append(K.box("Groove", sx * (HW - 0.4), sx * (HW + 0.3), PY(xa), PY(xb), PZ(y + 1.6), PZ(y - 1.6), dark))
    plate = K.slab("SidePlate", poly([(203, 170), (262, 170), (262, 186), (203, 186)]), HW + 0.8, park, bev=0.8)
    backplate = K.slab("BackPlate", poly([(109, 131), (114, 131), (114, 183), (109, 183)]), HW + 0.6, park, bev=0.8)

    def ear_pair(name, cx, base_y, top_y, r_px):
        """A sight housing: two round-topped ears."""
        pts = [(cx - r_px, base_y), (cx - r_px, top_y + r_px * 0.8), (cx - r_px * 0.6, top_y + 2), (cx, top_y), (cx + r_px * 0.6, top_y + 2),
               (cx + r_px, top_y + r_px * 0.8), (cx + r_px, base_y)]
        return [K.slab("%s%d" % (name, sx), poly(pts), 1.6, park, bev=0.5, x=sx * 9.5) for sx in (-1, 1)]
    rear_ears = ear_pair("RearEar", 132.0, 133.0, 103.0, 18.0)
    front_ears = ear_pair("FrontEar", 383.0, 141.0, 106.0, 16.0)
    front_base = K.slab("FrontBase", poly([(366, 133), (400, 133), (400, 145), (366, 145)]), 11.0, park, bev=0.8)
    peep = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, park, r_in=1.6, r_out=4.6, base_z=REC_Z1 - 1.0, hw=3.0, depth=2.4)
    post = K.post_sight("FrontSight", FRONT_Y, PZ(145.0), SIGHT_Z, park, hw=1.1, depth=3.0)
    pins = [K.pin_x("RecPin%d" % i, PY(x), PZ(y), 2.2, -HW - 0.5, HW + 0.5, steel) for i, (x, y) in enumerate([(193, 187), (157, 177), (290, 172)])]
    receiver = K.join([rec, cover, plate, backplate, front_base, peep, post] + rear_ears + front_ears + grooves + pins, "Receiver")

    # ---------------- barrel and its knurled nut.
    nut = K.hex_y("BarrelNut", 17.5, PY(400.0), PY(431.0), park, n=14)
    collar = K.cyl("NutCollar", 15.0, PY(396.0), PY(402.0), park, verts=14)
    barrel = K.barrel("BarrelTube", [(PY(390.0), PY(434.0), 11.0), (PY(434.0), MUZZLE_Y, 9.0)], steel, dark, 4.6)
    barrel = K.join([barrel, nut, collar], "Barrel")

    # ---------------- bolt (seen through the port) and the cocking knob on the top cover.
    bolt = K.block("BoltBody", -HW + 4.5, HW - 2.0, PY(210), PY(254), PZ(159), PZ(133), m["bright"], bev=0.6)
    knob = K.cyl("Knob", 9.5, 0.0, 12.0, poly_m, verts=12)
    for v in knob.data.vertices:                 # stand the round knob up on the cover
        y, z = v.co.y, v.co.z
        v.co.y, v.co.z = z + PY(319.0) * K.S, y + PZ(127.0) * K.S
    K.cut(knob, K.box("KnobNotch", -2.6, 2.6, PY(308), PY(330), PZ(122.0), PZ(108.0), dark))     # the sight line runs through it
    stem = K.box("KnobStem", -2.4, 2.4, PY(315), PY(323), PZ(134.0), PZ(126.0), steel)
    bolt = K.join([bolt, knob, stem], "Bolt")

    # ---------------- handguard: two ribbed halves along the front of the receiver's sides and underneath.
    hg = K.soft("HandguardBody", poly([(290, 153), (398, 153), (398, 186), (392, 190), (294, 190), (290, 186)]), HW + 3.5, poly_m, rx=4.0, rz=3.0)
    ribs = [K.box("HgGroove%d_%d" % (sx, k), sx * (HW + 2.9), sx * (HW + 3.8), PY(295.0 + k * 5.0), PY(296.6 + k * 5.0), PZ(187.0), PZ(156.0), dark)
            for sx in (-1, 1) for k in range(20)]
    handguard = K.join([hg] + ribs, "Handguard")

    # ---------------- grip frame: the housing, guard, grip with its ribs and the grip safety.
    housing = K.slab("TriggerHousing", poly([(165, 180), (290, 180), (288, 192), (237, 194), (182, 194), (165, 188)]), 14.0, park, bev=1.0)
    grip = K.soft("GripBody", poly([(183, 192), (237, 192), (238, 250), (240, 286), (240, 293), (180, 293), (180, 286), (183, 250)]), 16.5, poly_m,
                  rx=5.0, rz=3.5)
    gribs = [K.box("GripRib%d_%d" % (sx, k), sx * 16.2, sx * 17.1, PY(190), PY(232), PZ(232.0 + k * 6.0 + 2.0), PZ(232.0 + k * 6.0), dark)
             for sx in (-1, 1) for k in range(9)]
    safety = K.slab("GripSafety", poly([(172, 204), (183, 204), (183, 238), (174, 236)]), 5.0, park, bev=0.8)
    guard = K.guard(K.smooth_path(poly([(284, 192), (283, 214), (276, 226), (262, 229), (246, 227), (238, 218)]), 2), 5.5, park, thick=2.6)
    catch = K.block("MagCatch", -3.0, 3.0, PY(238), PY(243), PZ(292), PZ(272), park, bev=0.6)
    grip = K.join([housing, grip, safety, guard, catch] + gribs, "Grip")
    trig = K.slab("Trigger", poly([(254, 193), (261, 193), (260, 204), (264, 214), (268, 219), (265, 221), (258, 216), (255, 205)]), 3.2, park, bev=0.6)
    K.pivot(trig, (0.0, PY(257.0), PZ(193.0)))
    sel = K.block("Selector", -HW - 3.0, -HW + 0.2, PY(195), PY(212), PZ(190), PZ(183), poly_m, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (-HW - 1.0, PY(203.0), PZ(186.5)))

    # ---------------- magazine: 32 rounds, straight, up through the grip.
    mag = K.box_mag("Magazine", (PY(237.0) - 1.5, PZ(170.0)), PZ(170.0) - PZ(383.0) - 3.5, 45.0, 10.5, steel, park, ribs=1, plate=3.5)

    # ---------------- stock: two pairs of steel struts and the butt plate; folded it is stacked under the receiver.
    hinge = P(128.0, 176.0)

    def strut(name, path, x_off):
        obs = []
        for sx in (-1, 1):
            ob = K.flat(K.sweep("%s%d" % (name, sx), path, 3.0, 10.0, park))
            for v in ob.data.vertices:
                v.co.x += sx * x_off * K.S
            obs.append(ob)
        return obs
    hpin = lambda n: K.pin_x(n, hinge[0], hinge[1], 6.5, -17.5, 17.5, park)           # noqa: E731
    mid = (BUTT_OUT + 95.0, -8.0)
    out = strut("OutA", [hinge, ((hinge[0] + mid[0]) / 2.0, -16.0), mid], 14.0) + strut("OutB", [mid, (BUTT_OUT + 8.0, -2.0)], 11.0)
    butt = K.slab("OutButt", [(BUTT_OUT, 14.0), (BUTT_OUT + 9.0, 16.0), (BUTT_OUT + 12.0, -40.0), (BUTT_OUT + 26.0, -118.0), (BUTT_OUT + 16.0, -122.0),
                              (BUTT_OUT + 2.0, -60.0)], 16.0, park, bev=2.0)
    joint = K.pin_x("OutJoint", mid[0], mid[1], 5.5, -15.5, 15.5, park)
    stock_out = K.join(out + [butt, joint, hpin("OutHinge")], "StockOut")
    z1, z2 = REC_Z0 - 9.0, REC_Z0 - 17.0
    fold = strut("FoldA", [hinge, (PY(140.0), z1), (PY(196.0), z1)], 14.0) + strut("FoldB", [(PY(196.0), z2), (PY(130.0), z2)], 11.0)
    fbutt = K.slab("FoldButt", [(PY(116.0), z2 + 5.0), (PY(125.0), z2 + 5.0), (PY(128.0), z2 - 40.0), (PY(134.0), z2 - 72.0), (PY(126.0), z2 - 74.0),
                                (PY(118.0), z2 - 40.0)], 16.0, park, bev=2.0)
    stock_folded = K.join(fold + [fbutt, hpin("FoldHinge")], "StockFolded")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(232.0), PZ(146.0)))
    tf = P(263.0, 210.0)
    frame = {"front_top": [PY(237.0), PZ(192.0) + 20.0], "angle": 2.0, "depth": 56.0 * SCALE * 0.78}
    return K.base_dims(MUZZLE_Y, REC_Y0 - 4.0, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=10.2, length_out_mm=650.0,
                       bolt_travel_mm=BOLT_TRAVEL, knob=[0.0, PY(319.0) * K.S, PZ(120.0) * K.S],
                       **K.hold(frame, 33.0, (PY(305.0), PY(385.0)), 24.0, PZ(170.0), tf, (PY(218.0), PZ(170.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "uzi", dims, mag=("uzi_mag", mag))
