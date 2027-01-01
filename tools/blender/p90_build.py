"""Builds the FN P90 (5.7x28mm bullpup): the moulded body with its two openings (the
trigger at the back of the front one, your firing hand's thumb through the rear one, a
hooked lip under the muzzle to stop your other hand sliding forward), the 50-round
translucent magazine lying flat along the top, the sight housing on its front tower and
rear strut with the ring sight in it, the cocking handles either side, the selector under
the trigger and the pronged flash hider. Empties drop out of the chute behind the grip.

Traced from the owner's left-side photo (2380.jpg, the muzzle on the left):
P(x, y) = ((304 - x) * 0.984, (139 - y) * 0.984) mm, the bore at photo y 139. That makes
it FN's 500 mm overall with the 263 mm barrel. The photo's gun carries a rail block on
top of the housing; this one has the plain ring sight (as in 2378.jpg).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/p90_build.py <dir>
Writes <dir>/p90.glb, p90_mag.glb and p90_dims.json.

Game nodes: Receiver, Barrel, Bolt (in the chute underneath), ChargingHandle, Optic
(the ring sight: its own part, with the Lens the reticle is drawn on), Trigger, Selector,
Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 0.984, 304.0, 139.0


def P(x, y):
    return ((X0 - x) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (X0 - x) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


def cpoly(pts, n=3):
    """A smooth outline through photo points (repeat a point for a sharp corner)."""
    return K.curve(poly(pts), n)


MUZZLE_Y = PY(37.0)
BUTT_Y = PY(543.0)
SIGHT_Z = PZ(53.0)                               # above the front tower, which tops out at photo y 62
SIGHT_Y0, SIGHT_Y1 = PY(197.0), PY(112.0)        # the tube's back and front
SW = 13.0                                        # half the sight block's width
HW = 22.5                                        # half the body's width, slimmer than the maker's 55 mm at the owner's request
LW = 15.0                                        # half the grip section's width


def build():
    m = K.mats()
    poly_m, dark, steel, rubber = m["polymer"], m["dark"], m["gunmetal"], m["rubber"]
    smoke = K.material("MagSmoke", (0.1, 0.085, 0.06), rough=0.35, metal=0.0)

    # ---------------- the lower: hand stop, front grip, the web between the two openings, back to the stock.
    low = [(84, 150), (84, 150), (82, 165), (84, 176), (88, 202), (92, 206.5), (97, 206.5), (98, 191), (100, 182), (105, 177), (120, 177), (127, 184), (131.5, 201),
           (135, 221), (145, 236.5), (160, 243.5), (207.5, 244.5), (207.5, 244.5), (209.5, 240), (205.5, 215), (208.5, 208), (208.5, 208), (225, 208), (240, 217),
           (262, 234.5), (300, 242.5), (350, 237.5), (412, 225), (412, 225), (412, 150), (412, 150)]
    lower = K.soft("Lower", cpoly(low), LW, poly_m, rx=10.0, rz=2.5, seg=4)
    front_hole = [(158, 184), (161, 173), (168, 166), (178, 162), (189, 164), (197, 172), (199, 183), (196, 194), (189, 201), (178, 203), (167, 200), (160, 193)]
    rear_hole = [(271, 175), (275, 165), (284, 162), (284, 162), (324, 162), (332, 165), (338, 172), (340, 182), (338, 193), (332, 201), (320, 205.5), (305, 203),
                 (288, 196), (274, 187)]
    K.cut(lower, K.prism_yz("FrontHole", cpoly(front_hole, 2), -30.0, 30.0, dark))
    K.cut(lower, K.prism_yz("RearHole", cpoly(rear_hole, 2), -30.0, 30.0, dark))
    K.cut(lower, K.box("Chute", -9.0, 9.0, PY(262), PY(236), PZ(246), PZ(216), dark))
    # ---------------- the upper body and the stock (full width), the butt plate.
    upper = K.soft("Upper", poly([(83, 127), (222, 126), (222, 152), (83, 152)]), HW - 4.0, poly_m, rx=8.0, rz=2.5, seg=3, keep=K.vertical)
    stock_pts = [(222, 126), (222, 126), (392, 126), (392, 126), (392, 103), (392, 103), (534, 103), (534, 103), (534, 223), (534, 223), (412, 223), (412, 223),
                 (412, 160), (412, 160), (222, 160), (222, 160)]
    stock = K.soft("Stock", cpoly(stock_pts, 1), HW, poly_m, rx=12.0, rz=4.0, seg=4, keep=K.vertical)
    bed = K.slab("MagBed", poly([(122, 122), (392, 122), (392, 128), (122, 128)]), HW - 3.0, poly_m, bev=1.0)
    butt = K.soft("ButtPlate", poly([(532, 102.5), (541, 103.5), (542.5, 110), (542.5, 217), (541, 223), (532, 223.5)]), HW - 0.5, rubber, rx=12.0, rz=4.5, seg=4)
    latch = K.slab("MagLatch", poly([(365, 104), (392, 104), (392, 136), (388, 139), (368, 139), (365, 136)]), HW - 7.0, poly_m, bev=1.5)
    latch_in = K.slab("LatchCatch", poly([(394, 108), (414, 108), (414, 125), (394, 125)]), HW + 0.4, dark, bev=0.8)
    panel = []
    screws = [K.pin_x("Screw%d" % i, PY(x), PZ(y), 2.6, -w, w, steel, 8)
              for i, (x, y, w) in enumerate([(88, 168, LW + 0.4), (135, 168, LW + 0.4), (178, 223, LW + 0.4), (253, 168, LW + 0.4), (333, 220, LW + 0.4),
                                             (352, 168, LW + 0.4), (462, 123, HW + 0.4), (522, 130, HW + 0.4), (417, 200, HW + 0.4), (492, 207, HW + 0.4)])]
    sling = K.box("SlingSlot", -HW - 1.0, HW + 1.0, PY(520), PY(497), PZ(214), PZ(210), dark)
    K.cut(stock, sling)
    # The front tower the sight housing stands on, and the strut behind it.
    tower = K.slab("FrontTower", poly([(84, 100), (86, 66), (90, 62), (114, 62), (114, 128), (84, 128)]), SW, poly_m, bev=1.5)
    knob = [K.pin_x("TowerKnob%d" % sx, PY(104), PZ(74), 10.5, min(sx * (SW - 1.0), sx * (SW + 3.0)), max(sx * (SW - 1.0), sx * (SW + 3.0)), poly_m, 14) for sx in (-1, 1)]
    knob += [K.pin_x("KnobSlot%d" % sx, PY(104), PZ(74), 6.0, min(sx * (SW + 2.8), sx * (SW + 3.4)), max(sx * (SW + 2.8), sx * (SW + 3.4)), dark, 10) for sx in (-1, 1)]
    recess = K.slab("FrontRecess", poly([(87, 108), (110, 108), (110, 126), (87, 126)]), SW + 0.5, dark, bev=1.0)
    # The rear support bridges the magazine: a raked plate each side, joined over the top.
    sp = poly([(209, 89), (228, 64), (236, 64), (245, 80), (256, 100), (262, 120), (262, 136), (258, 141), (224, 141), (224, 105)])
    strut = [K.slab("RearStrut%d" % sx, sp, 2.2, poly_m, bev=0.8, x=sx * (HW - 3.0)) for sx in (-1, 1)]
    strut.append(K.slab("StrutTop", poly([(207, 88), (236, 84), (244, 80), (250, 90), (224, 105), (212, 94)]), HW - 3.0, poly_m, bev=1.0))
    receiver = K.join([lower, upper, stock, bed, butt, latch, latch_in, tower, recess] + strut + panel + screws + knob, "Receiver")

    # ---------------- barrel and the pronged flash hider.
    barrel = K.barrel("BarrelTube", [(PY(92), PY(74), 7.2)], steel, dark, 2.9)
    hider = K.hex_y("FlashHider", 10.5, PY(57), MUZZLE_Y, steel, n=8)
    K.cut(hider, K.cyl("HiderBore", 5.0, MUZZLE_Y - 14.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(PY(55), PY(44), -2.2, 2.2)], 14.0, dark)
    rings = [K.cyl("HiderRing%d" % i, r, PY(xb), PY(xa), steel, verts=10) for i, (xa, xb, r) in enumerate([(57, 62, 8.8), (62, 67, 7.0), (67, 73, 9.4), (73, 76, 7.8)])]
    barrel = K.join([barrel, hider] + rings, "Barrel")

    bolt = K.block("Bolt", -8.0, 8.0, PY(261), PY(237), PZ(220), PZ(208), m["bright"], bev=0.5)
    ch = []
    for sx in (-1, 1):
        ch.append(K.pin_x("ChRing%d" % sx, PY(120), PZ(143), 6.5, min(sx * (HW - 5.0), sx * (HW + 1.0)), max(sx * (HW - 5.0), sx * (HW + 1.0)), poly_m, 12))
        ch.append(K.slab("ChBar%d" % sx, poly([(126, 140), (222, 140), (222, 150), (126, 150)]), 1.2, steel, bev=0.4, x=sx * (HW - 3.6)))
    ch = K.join(ch, "ChargingHandle")
    K.pivot(ch, (0.0, PY(120.0), PZ(143.0)))

    # ---------------- the ring sight's housing: a hump, bored through so you look down it.
    # The sight block, as in the photo: a square-cornered box, a ribbed band along its lower
    # half, a wedge under it, and a rear frame with a window through it.
    housing = K.slab("SightHousing", poly([(110, 42), (197, 42), (197, 88), (117, 88), (110, 84)]), SW, poly_m, bev=1.2)
    band = K.slab("SightBand", poly([(117, 66), (160, 66), (205, 60), (205, 88), (117, 88)]), SW + 0.9, poly_m, bev=0.6)
    wedge = K.slab("SightWedge", poly([(114, 87), (205, 87), (205, 89), (150, 98), (122, 101), (114, 99)]), SW - 1.5, poly_m, bev=0.8)
    # The rear frame is two cheeks and a floor, so the sight looks out through a clear channel.
    fp = poly([(196, 58), (232, 59), (238, 68), (242, 86), (196, 90)])
    frame = []
    for sx in (-1, 1):
        cheek = K.slab("SightCheek%d" % sx, fp, 1.5, poly_m, bev=0.5, x=sx * (SW - 1.5))
        K.cut(cheek, K.prism_yz("FrameWindow%d" % sx, poly([(204, 75), (233, 75), (236, 84), (204, 84)]), -SW - 2.0, SW + 2.0, dark))
        frame.append(cheek)
    frame.append(K.slab("SightFloor", poly([(196, 84.5), (241, 84.5), (242, 86), (196, 90)]), SW - 1.5, poly_m, bev=0.5))
    K.cut(housing, K.cyl("SightBore", 8.5, PY(250), PY(105), dark, z=SIGHT_Z, verts=20))
    ribs = [K.box("SightRib%d_%d" % (i, sx), min(sx * (SW + 0.8), sx * (SW + 1.5)), max(sx * (SW + 0.8), sx * (SW + 1.5)), PY(142.0 + i * 5.0 + 2.2), PY(142.0 + i * 5.0),
                  PZ(86.0), PZ(69.0), poly_m) for i in range(6) for sx in (-1, 1)]
    bolts = [K.pin_x("HousingBolt%d" % i, PY(x), PZ(78.0), 4.2, -SW - 1.6, SW + 1.6, steel, 10) for i, x in enumerate((132, 192))]
    bolts += [K.pin_x("HousingBoltIn%d" % i, PY(x), PZ(78.0), 2.0, -SW - 1.9, SW + 1.9, dark, 8) for i, x in enumerate((132, 192))]
    hood = K.tube("SightRim", 9.8, 8.5, PY(199), PY(195), poly_m, z=SIGHT_Z, seg=20)
    optic = K.join([housing, band, wedge, hood] + frame + ribs + bolts, "Optic")
    glass = K.material("Glass", (0.25, 0.32, 0.36), rough=0.05, metal=0.0)
    bsdf = next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = 0.12
    if hasattr(glass, "surface_render_method"):
        glass.surface_render_method = "BLENDED"
    seg = 20
    ym = (SIGHT_Y0 + SIGHT_Y1) / 2.0
    lens = K.from_data("Lens", [(8.4 * math.cos(2 * math.pi * i / seg), ym, SIGHT_Z + 8.4 * math.sin(2 * math.pi * i / seg)) for i in range(seg)],
                       [list(range(seg))], glass)
    K.child(lens, optic)

    trig = K.slab("Trigger", cpoly([(203, 166), (208, 166), (208, 166), (208, 178), (211, 188), (208, 191), (204, 184), (202, 174)], 2), 4.0, poly_m, bev=0.8)
    K.pivot(trig, (0.0, PY(205.0), PZ(166.0)))
    sel = K.slab("Selector", poly([(194, 189), (218, 189), (218, 198), (194, 198)]), 9.0, steel, bev=1.5)
    sel.name = "Selector"
    K.pivot(sel, (0.0, PY(206.0), PZ(193.0)))

    # ---------------- magazine: flat along the top, see-through, the rounds showing through it.
    mag_body = K.slab("MagBody", poly([(127, 105), (390, 105), (390, 123), (127, 123)]), HW - 7.0, smoke, bev=2.0, seg=2)
    mag_cap = K.slab("MagCap", poly([(119, 103), (129, 103), (129, 125), (119, 125)]), HW - 7.5, poly_m, bev=1.5)
    spine = K.slab("MagSpine", poly([(129, 103.5), (390, 103.5), (390, 106), (129, 106)]), 5.0, poly_m, bev=0.5)
    rounds = [K.box("MagRound%d" % k, -HW + 6.9, HW - 6.9, PY(140.0 + k * 9.6 + 1.6), PY(140.0 + k * 9.6), PZ(120.5), PZ(108.5), steel) for k in range(26)]
    mag = K.join([mag_body, mag_cap, spine] + rounds, "Magazine")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), (0.0, PY(249.0), PZ(240.0)))
    tf = P(210.0, 180.0)
    strap = P(203.0, 200.0)
    frame = {"front_top": [strap[0] + 4.3, strap[1] + 38.0], "angle": 14.0, "depth": 44.0}
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), barrel_in=10.4, height_mm=PZ(52.0) - PZ(241.0),
                       knob=[-(HW + 2.0) * K.S, PY(120.0) * K.S, PZ(143.0) * K.S], optic_at=[0.0, SIGHT_Z * K.S, -SIGHT_Y0 * K.S],
                       vfg={"y": PY(146.0), "z_top": PZ(166.0), "len": 66.0, "r": 11.0, "rake": 0.0},
                       **K.hold(frame, 31.0, (PY(162.0), PY(130.0)), 24.0, PZ(200.0), tf, (PY(260.0), PZ(105.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "p90", dims, mag=("p90_mag", mag))
