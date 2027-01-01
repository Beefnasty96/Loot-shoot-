"""Builds the FN P90 (5.7x28mm bullpup): the moulded body with its two openings (the
trigger in the front one, your firing hand's thumb through the rear one, a lip under the
muzzle to stop your other hand sliding forward), the 50-round translucent magazine lying
flat along the top, the sight housing on its front block and two rear struts with the
ring sight in it, the cocking handles either side, the selector under the trigger and the
flash hider. Empties drop out of the chute behind the grip.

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


MUZZLE_Y = PY(37.0)
BUTT_Y = PY(543.0)
SIGHT_Z = PZ(76.0)
SIGHT_Y0, SIGHT_Y1 = PY(200.0), PY(112.0)        # the tube's back and front
HW = 26.0


def build():
    m = K.mats()
    poly_m, dark, steel, rubber = m["polymer"], m["dark"], m["gunmetal"], m["rubber"]
    smoke = K.material("MagSmoke", (0.1, 0.085, 0.06), rough=0.35, metal=0.0)

    # ---------------- body: the wide upper, the narrower lower with its two openings, the stock.
    upper = K.soft("Upper", poly([(90, 127), (122, 125), (292, 125), (300, 103), (540, 103), (540, 153), (90, 153)]), HW, poly_m, rx=6.0, rz=2.5)
    front = K.slab("FrontBlock", poly([(88, 100), (122, 100), (122, 128), (88, 128)]), 15.0, poly_m, bev=2.0)
    low = [(90, 150), (420, 150), (420, 221), (345, 231), (264, 235), (240, 226), (232, 206), (208, 208), (207, 238), (150, 238), (136, 218), (133, 196),
           (126, 183), (104, 184), (103, 203), (92, 204)]
    lower = K.soft("Lower", poly(low), 17.5, poly_m, rx=6.0, rz=2.5)
    K.cut(lower, K.slab("FrontHole", poly([(160, 180), (163, 170), (170, 163), (182, 160), (205, 162), (215, 166), (222, 174), (222, 190), (212, 198), (196, 200), (180, 201), (168, 196), (162, 189)]), 30.0, dark, bev=0.0))
    K.cut(lower, K.slab("RearHole", poly([(271, 175), (275, 166), (285, 160), (326, 160), (336, 164), (341, 172), (342, 192), (338, 201), (330, 206), (312, 207), (298, 202), (283, 194), (273, 185)]), 30.0, dark,
                        bev=0.0))
    K.cut(lower, K.box("Chute", -9.0, 9.0, PY(285), PY(255), PZ(242), PZ(226), dark))
    stock = K.soft("StockLower", poly([(400, 150), (540, 150), (540, 218), (536, 222), (420, 222), (400, 214)]), HW - 1.0, poly_m, rx=6.0, rz=2.5)
    butt = K.soft("ButtPad", poly([(536, 103), (542, 103), (544, 110), (545, 216), (543, 222), (536, 222)]), HW - 1.0, rubber, rx=5.0, rz=2.0)
    latch = K.slab("MagLatch", poly([(388, 108), (420, 108), (420, 127), (388, 127)]), HW - 6.0, poly_m, bev=1.5)
    screws = [K.pin_x("Screw%d" % i, PY(x), PZ(y), 2.4, -18.0, 18.0, steel) for i, (x, y) in enumerate([(110, 166), (157, 167), (254, 166), (198, 221), (295, 215),
                                                                                                       (355, 220)])]
    sling = K.slab("SlingSlot", poly([(497, 211), (522, 211), (522, 214), (497, 214)]), HW - 0.5, dark, bev=0.0)
    receiver = K.join([upper, front, lower, stock, butt, latch, sling] + screws, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(92), PY(80), 7.5)], steel, dark, 2.9)
    hider = K.hex_y("FlashHider", 8.4, PY(84), MUZZLE_Y, steel, n=8)
    K.cut(hider, K.cyl("HiderBore", 4.2, MUZZLE_Y - 16.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(PY(56), PY(44), -2.0, 2.0)], 12.0, dark)
    rings = [K.cyl("HiderRing%d" % i, 9.4, PY(x + 3), PY(x), steel, verts=10) for i, x in enumerate((64.0, 74.0))]
    barrel = K.join([barrel, hider] + rings, "Barrel")

    bolt = K.block("Bolt", -8.0, 8.0, PY(284), PY(256), PZ(238), PZ(224), m["bright"], bev=0.5)
    ch = K.join([K.block("Ch%d" % sx, sx * (HW - 1.0), sx * (HW + 5.0), PY(138), PY(122), PZ(146), PZ(134), poly_m, bev=1.5) for sx in (-1, 1)], "ChargingHandle")
    K.pivot(ch, (0.0, PY(130.0), PZ(140.0)))

    # ---------------- the sight housing: bored through so you look down the ring sight.
    housing = K.slab("SightHousing", poly([(88, 64), (110, 60), (240, 58), (247, 68), (205, 92), (120, 98), (88, 100)]), 15.0, poly_m, bev=2.0)
    K.cut(housing, K.cyl("SightBore", 12.0, PY(252), PY(84), dark, z=SIGHT_Z, verts=18))
    struts = [K.slab("RearStrut%d" % sx, poly([(228, 82), (247, 68), (262, 96), (300, 128), (262, 128), (240, 96)]), 1.6, poly_m, bev=0.5, x=sx * 14.0) for sx in (-1, 1)]
    optic = K.join([housing] + struts, "Optic")
    glass = K.material("Glass", (0.25, 0.32, 0.36), rough=0.05, metal=0.0)
    bsdf = next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = 0.12
    if hasattr(glass, "surface_render_method"):
        glass.surface_render_method = "BLENDED"
    seg = 18
    ym = (SIGHT_Y0 + SIGHT_Y1) / 2.0
    lens = K.from_data("Lens", [(11.9 * math.cos(2 * math.pi * i / seg), ym, SIGHT_Z + 11.9 * math.sin(2 * math.pi * i / seg)) for i in range(seg)],
                       [list(range(seg))], glass)
    K.child(lens, optic)

    trig = K.slab("Trigger", poly([(211, 172), (217, 172), (216, 186), (219, 194), (215, 196), (210, 187)]), 4.0, poly_m, bev=0.6)
    K.pivot(trig, (0.0, PY(214.0), PZ(172.0)))
    sel = K.slab("Selector", poly([(196, 190), (212, 190), (212, 196), (196, 196)]), 8.0, steel, bev=1.0)
    sel.name = "Selector"
    K.pivot(sel, (0.0, PY(204.0), PZ(193.0)))

    # ---------------- magazine: flat along the top, see-through.
    mag_body = K.soft("MagBody", poly([(127, 106), (388, 106), (388, 125), (127, 125)]), HW - 2.0, smoke, rx=5.0, rz=3.0)
    mag_end = K.slab("MagEnd", poly([(122, 104), (132, 104), (132, 126), (122, 126)]), HW - 2.5, poly_m, bev=1.5)
    mag = K.join([mag_body, mag_end], "Magazine")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), (0.0, PY(270.0), PZ(244.0)))
    tf = P(218.0, 186.0)
    strap = P(226.0, 180.0)
    frame = {"front_top": [strap[0] + 4.3, strap[1] + 20.0], "angle": 18.0, "depth": 40.0}
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, SIGHT_Y1, SIGHT_Z), (0.0, SIGHT_Y0, SIGHT_Z), barrel_in=10.4, height_mm=PZ(58.0) - PZ(240.0),
                       knob=[-(HW + 2.0) * K.S, PY(130.0) * K.S, PZ(140.0) * K.S], optic_at=[0.0, SIGHT_Z * K.S, -SIGHT_Y0 * K.S],
                       vfg={"y": PY(152.0), "z_top": PZ(168.0), "len": 62.0, "r": 11.0, "rake": 0.0},
                       **K.hold(frame, 30.0, (PY(170.0), PY(136.0)), 24.0, PZ(200.0), tf, (PY(260.0), PZ(106.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "p90", dims, mag=("p90_mag", mag))
