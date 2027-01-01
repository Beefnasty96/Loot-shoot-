"""Builds the HK MP7A1 (4.6x30mm): the polymer receiver with its sloped nose and the
full-length rail on top, flip-up sights, the short barrel and its flash hider, the side
rails, the pistol grip the magazine goes up through, the folding foregrip (down), the
rotary selector, the charging handle at the back, the 40-round magazine and the sliding
stock (in, and out).

Traced from the owner's left-side photo (2382.jpg, stock out, the muzzle on the left):
P(x, y) = ((179 - x) * 1.02, (103 - y) * 1.02) mm, the bore at photo y 103. The scale
makes it HK's 415 mm with the stock in; the stock out is set to HK's 638 mm.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/mp7_build.py <dir>
Writes <dir>/mp7.glb, mp7_mag.glb and mp7_dims.json.

Game nodes: Receiver (rail, sights), Barrel, Bolt (in the ejection port), ChargingHandle,
Grip (with the foregrip), Trigger, Selector, Magazine, StockFolded (in), StockOut.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.02, 179.0, 103.0


def P(x, y):
    return ((X0 - x) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (X0 - x) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(3.0)                 # 180
BUTT_IN, BUTT_OUT = MUZZLE_Y - 415.0, MUZZLE_Y - 638.0
REC_Y0 = PY(398.0)
HW = 21.0
RAIL_Z = PZ(61.0)
SIGHT_Z = PZ(31.0)
FRONT_Y, PEEP_Y = PY(108.0), PY(342.0)
VFG_X = 92.0
MAG_RAKE = 13.0


def build():
    m = K.mats()
    poly_m, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- receiver: one moulding with the sloped nose and the lip under the muzzle.
    side = [(45, 120), (47, 100), (50, 84), (55, 77), (62, 70), (75, 62.5), (88, 60), (370, 60), (385, 65), (392, 75), (392, 133), (262, 133), (240, 128), (205, 123),
            (168, 122), (62, 122), (58, 134), (52, 135), (47, 131)]
    rec = K.prism_yz("RecBody", poly(side), -HW, HW, poly_m)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 2.0, PY(215), PY(175), PZ(108), PZ(94), poly_m))
    K.slots_x(rec, [(PY(110), PY(97), PZ(72.5), PZ(68)), (PY(142), PY(123), PZ(72.5), PZ(68))], HW + 2.0, dark)       # the cooling slots go right through
    K.bevel(rec, 2.0, 2)
    shell = K.slab("LowerShell", poly([(59, 92), (226, 92), (232, 100), (243, 124), (205, 123), (62, 122)]), HW + 0.8, poly_m, bev=0.8)
    marks = []
    for sx in (-1, 1):
        for i, (xa, xb, ya, yb) in enumerate([(95, 118, 82, 89.5), (80, 93, 104, 110), (103, 115, 104, 110), (100, 108, 113, 118)]):
            d = 0.0 if i == 0 else 0.8
            marks.append(K.box("Slot%d_%d" % (sx, i), min(sx * (HW - 0.5 + d), sx * (HW + 0.25 + d)), max(sx * (HW - 0.5 + d), sx * (HW + 0.25 + d)), PY(xb), PY(xa), PZ(yb), PZ(ya), dark))
    top = K.rail("TopRail", PY(372), PY(86), RAIL_Z - 0.5, ano, h=5.5)
    side_rails = [K.rail("SideRail%d" % sx, PY(168), PY(120), PZ(84.0), ano, hw=6.0, h=4.0, x=sx * HW, side=sx) for sx in (-1, 1)]
    fs_base = K.slab("FrontBase", poly([(90, 58), (135, 58), (135, 46), (131, 44), (94, 44), (90, 46)]), 9.0, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, PZ(45.0), SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=PZ(25.0))
    rs_base = K.slab("RearBase", poly([(325, 58), (368, 58), (368, 46), (364, 44), (329, 44), (325, 46)]), 9.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.5, r_out=5.0, base_z=PZ(45.0), hw=4.0, depth=2.4)
    screws = [K.pin_x("SightScrew%d" % i, PY(x), PZ(51.0), 2.6, -9.6, 9.6, steel, 8) for i, x in enumerate((113, 346))]
    pins = [K.pin_x("RecPin%d" % i, PY(x), PZ(y), r, -HW - 1.3, HW + 1.3, steel, 10) for i, (x, y, r) in enumerate([(72, 106, 3.6), (157, 106, 4.6), (376, 125, 3.6), (376, 82, 3.0)])]
    rear_plate = K.block("RearPlate", -14.0, 14.0, PY(400), PY(390), PZ(118), PZ(98), poly_m, bev=1.2)
    receiver = K.join([rec, shell, top, fs_base, fs, rs_base, rs, rear_plate] + side_rails + marks + screws + pins, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(52), PY(34), 7.0)], steel, dark, 2.4)
    hider = K.hex_y("FlashHider", 7.2, PY(48), MUZZLE_Y, steel, n=10)
    K.cut(hider, K.cyl("HiderBore", 3.6, MUZZLE_Y - 14.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(PY(20), PY(8), -1.6, 1.6)], 10.0, dark)
    rings = [K.cyl("HiderRing%d" % i, 8.2, PY(x + 2.5), PY(x), steel, verts=12) for i, x in enumerate((28, 36, 44))]
    barrel = K.join([barrel, hider] + rings, "Barrel")

    bolt = K.block("Bolt", -HW + 4.0, HW - 2.6, PY(217), PY(173), PZ(109), PZ(93), steel, bev=0.5)
    ch = K.slab("ChargingHandle", poly([(392, 60), (402, 60), (403, 63), (403, 76), (402, 79), (392, 79)]), 16.0, poly_m, bev=1.5)
    K.pivot(ch, (0.0, PY(398.0), PZ(70.0)))

    # ---------------- lower: grip with its ribs, guard, foregrip (down), magazine release.
    g = [(242, 116), (242, 116), (304, 116), (304, 116), (302, 133), (294, 147), (294, 190), (294.5, 214), (298, 224), (298, 224), (232, 224), (232, 224), (240, 212), (242.5, 190)]
    grip = K.soft("GripBody", K.curve(poly(g), 3), 15.5, poly_m, rx=6.0, rz=2.5, seg=3)
    gribs = [K.box("GripRib%d_%d" % (sx, k), sx * 15.2, sx * 16.0, PY(289), PY(248), PZ(152.0 + k * 6.0 + 2.0), PZ(152.0 + k * 6.0), dark)
             for sx in (-1, 1) for k in range(10)]
    guard = K.guard(K.smooth_path(poly([(183, 122), (185.5, 140), (191, 151), (200, 155.5), (234, 155.5), (243, 149)]), 3), 5.5, poly_m, thick=3.0)
    knuckle = K.pin_x("VfgHinge", PY(92), PZ(134), 13.0, -13.3, 13.3, poly_m, 14)
    hinge = K.slab("VfgMount", poly([(74, 120), (110, 120), (110, 130), (74, 130)]), 11.0, poly_m, bev=1.0)
    vfg = K.soft("Foregrip", K.curve(poly([(77, 134), (77, 134), (107, 134), (107, 134), (108.5, 180), (108, 224), (108, 224), (76, 229), (76, 229), (75, 180)]), 2), 12.5, poly_m,
                 rx=6.0, rz=2.5, seg=3)
    vribs = [K.box("VfgRib%d_%d" % (sx, k), sx * 12.2, sx * 13.0, PY(106), PY(92), PZ(192.0 + k * 5.0 + 2.5), PZ(192.0 + k * 5.0), dark) for sx in (-1, 1) for k in range(5)]
    release = K.slab("MagRelease", poly([(244, 150), (252, 150), (252, 156), (244, 156)]), HW - 4.0, poly_m, bev=0.6)
    grip = K.join([grip, guard, knuckle, hinge, vfg, release] + gribs + vribs, "Grip")
    trig = K.slab("Trigger", K.curve(poly([(221, 125), (221, 125), (228, 125), (228, 125), (226, 136), (220, 144), (214, 147.5), (212.5, 145.5), (212.5, 145.5), (218, 141), (221, 134)]), 3),
                  3.4, poly_m, bev=0.5)
    K.pivot(trig, (0.0, PY(225.0), PZ(126.0)))
    sel = K.join([K.slab("Sel%d" % sx, poly([(238, 121), (257, 101), (262, 105), (244, 126)]), 1.6, poly_m, bev=0.6, x=sx * (HW + 1.4)) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, PY(241.0), PZ(123.0)))

    ca = math.cos(math.radians(MAG_RAKE))
    mag = K.box_mag("Magazine", (PY(247.5), PZ(185.0)), (PZ(185.0) - PZ(308.0)) / ca, 45.0 * SCALE, 9.5, poly_m, poly_m, rake_deg=MAG_RAKE, plate=4.0)

    def stock(name, butt_y):
        rods = [K.block("%sRod%d" % (name, sx), sx * (HW - 5.0) - 3.0, sx * (HW - 5.0) + 3.0, butt_y + 20.0, REC_Y0 + 30.0, PZ(99), PZ(87), steel, bev=0.8)
                for sx in (-1, 1)]
        px = [(588, 82), (585, 78), (560, 78), (556, 84), (556, 112), (562, 121), (566, 150), (566, 190), (570, 195), (585, 195), (588, 190)]
        pts = [(butt_y + (588.0 - x) * SCALE, PZ(y)) for x, y in px]
        butt = K.soft(name + "Butt", pts, HW, poly_m, rx=6.0, rz=2.5, seg=3)
        holes = [K.pin_x("%sHole%d" % (name, i), butt_y + 13.0 * SCALE, PZ(y), 2.4, -HW + 1.8, HW - 1.8, dark, 8) for i, y in enumerate((176, 186))]
        return K.join(rods + [butt] + holes, name)
    stock_in = stock("StockFolded", BUTT_IN)
    stock_out = stock("StockOut", BUTT_OUT)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(195.0), PZ(101.0)))
    tf = P(216.0, 141.0)
    strap = P(242.0, 150.0)
    frame = {"front_top": [strap[0], strap[1] + 20.0], "angle": 3.0, "depth": 56.0}
    return K.base_dims(MUZZLE_Y, BUTT_IN, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=7.1, length_out_mm=638.0,
                       knob=[0.0, PY(402.0) * K.S, PZ(71.0) * K.S], rail_top_z_m=(RAIL_Z + 5.0) * K.S,
                       vfg={"y": PY(VFG_X), "z_top": PZ(138.0), "len": 86.0, "r": 12.5, "rake": 0.0},
                       **K.hold(frame, 31.0, (PY(108.0), PY(76.0)), 22.0, PZ(100.0), tf, (PY(266.0), PZ(185.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "mp7", dims, mag=("mp7_mag", mag))
