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
FRONT_Y, PEEP_Y = PY(100.0), PY(335.0)
VFG_X = 92.0
MAG_RAKE = 6.0


def build():
    m = K.mats()
    poly_m, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- receiver: one moulding with the sloped nose and the lip under the muzzle.
    side = [(45, 112), (48, 95), (56, 74), (80, 61), (372, 61), (396, 68), (398, 133), (262, 133), (240, 128), (205, 123), (62, 122), (58, 137), (50, 134)]
    rec = K.slab("RecBody", poly(side), HW, poly_m, bev=2.0, seg=2)
    K.cut(rec, K.box("Port", HW - 3.0, HW + 1.0, PY(215), PY(175), PZ(108), PZ(94), dark))
    top = K.rail("TopRail", PY(368), PY(82), RAIL_Z - 0.5, ano, h=5.5)
    side_rails = [K.rail("SideRail%d" % sx, PY(178), PY(62), PZ(101.0), ano, hw=8.0, h=4.5, x=sx * HW, side=sx) for sx in (-1, 1)]
    vents = [K.box("Vent%d_%d" % (sx, k), sx * (HW - 0.4), sx * (HW + 0.3), PY(xb), PY(xa), PZ(73), PZ(69), dark) for sx in (-1, 1)
             for k, (xa, xb) in enumerate([(98, 110), (125, 143)])]
    fs_base = K.slab("FrontBase", poly([(88, 56), (112, 56), (112, 48), (88, 48)]), 8.0, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, PZ(49.0), SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=PZ(24.0))
    rs_base = K.slab("RearBase", poly([(323, 56), (347, 56), (347, 48), (323, 48)]), 8.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.5, r_out=5.0, base_z=PZ(49.0), hw=4.0, depth=2.4)
    pins = [K.pin_x("RecPin%d" % i, PY(x), PZ(y), 3.0, -HW - 0.5, HW + 0.5, steel) for i, (x, y) in enumerate([(73, 106), (157, 106), (375, 125), (376, 82)])]
    receiver = K.join([rec, top, fs_base, fs, rs_base, rs] + side_rails + vents + pins, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(52), PY(34), 7.0)], steel, dark, 2.4)
    hider = K.hex_y("FlashHider", 7.2, PY(40), MUZZLE_Y, steel, n=8)
    K.cut(hider, K.cyl("HiderBore", 3.6, MUZZLE_Y - 14.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(PY(22), PY(8), -1.6, 1.6)], 10.0, dark)
    barrel = K.join([barrel, hider], "Barrel")

    bolt = K.block("Bolt", -HW + 4.0, HW - 1.8, PY(217), PY(173), PZ(109), PZ(93), m["bright"], bev=0.5)
    ch = K.slab("ChargingHandle", poly([(394, 62), (406, 62), (406, 80), (394, 80)]), 15.0, poly_m, bev=1.5)
    K.pivot(ch, (0.0, PY(398.0), PZ(71.0)))

    # ---------------- lower: grip with its ribs, guard, foregrip (down), magazine release.
    g = [(243, 133), (299, 133), (301, 190), (298, 226), (236, 226), (240, 190)]
    grip = K.soft("GripBody", poly(g), 15.5, poly_m, rx=6.0, rz=2.5)
    gribs = [K.box("GripRib%d_%d" % (sx, k), sx * 15.2, sx * 16.0, PY(292), PY(250), PZ(152.0 + k * 6.0 + 2.0), PZ(152.0 + k * 6.0), dark)
             for sx in (-1, 1) for k in range(10)]
    guard = K.guard(K.smooth_path(poly([(183, 123), (188, 146), (196, 154), (236, 155), (243, 148)]), 2), 5.5, poly_m, thick=3.0)
    hinge = K.slab("VfgHinge", poly([(72, 122), (110, 122), (110, 136), (74, 136)]), 11.0, poly_m, bev=1.5)
    vfg = K.soft("Foregrip", poly([(76, 134), (108, 134), (108, 224), (76, 229)]), 12.5, poly_m, rx=6.0, rz=2.5)
    vribs = [K.box("VfgRib%d_%d" % (sx, k), sx * 12.2, sx * 13.0, PY(108), PY(94), PZ(192.0 + k * 5.0 + 2.5), PZ(192.0 + k * 5.0), dark) for sx in (-1, 1) for k in range(5)]
    release = K.slab("MagRelease", poly([(244, 150), (252, 150), (252, 156), (244, 156)]), HW - 4.0, poly_m, bev=0.6)
    grip = K.join([grip, guard, hinge, vfg, release] + gribs + vribs, "Grip")
    trig = K.slab("Trigger", poly([(222, 126), (228, 126), (226, 136), (219, 146), (215, 145), (220, 135)]), 3.4, poly_m, bev=0.6)
    K.pivot(trig, (0.0, PY(225.0), PZ(126.0)))
    sel = K.join([K.slab("Sel%d" % sx, poly([(246, 160), (262, 152), (265, 157), (249, 166)]), 1.5, poly_m, bev=0.6, x=sx * (HW + 1.2)) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, PY(248.0), PZ(163.0)))

    mag = K.box_mag("Magazine", (PY(243.0), PZ(140.0)), (PZ(140.0) - PZ(308.0)) / 0.9945, (286 - 243) * SCALE, 9.5, poly_m, poly_m, rake_deg=MAG_RAKE, plate=4.0)

    def stock(name, butt_y):
        rods = [K.block("%sRod%d" % (name, sx), sx * (HW - 5.0) - 3.0, sx * (HW - 5.0) + 3.0, butt_y + 8.0, REC_Y0 + 30.0, PZ(105), PZ(93), steel, bev=0.8)
                for sx in (-1, 1)]
        pts = [(butt_y, PZ(90.0)), (butt_y + 4.0, PZ(84.0)), (butt_y + 26.0, PZ(84.0)), (butt_y + 30.0, PZ(110.0)), (butt_y + 14.0, PZ(150.0)),
               (butt_y + 12.0, PZ(190.0)), (butt_y + 4.0, PZ(196.0)), (butt_y, PZ(190.0))]
        butt = K.soft(name + "Butt", pts[::-1], HW, poly_m, rx=5.0, rz=2.5)
        return K.join(rods + [butt], name)
    stock_in = stock("StockFolded", BUTT_IN)
    stock_out = stock("StockOut", BUTT_OUT)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(195.0), PZ(101.0)))
    tf = P(217.0, 140.0)
    strap = P(242.0, 150.0)
    frame = {"front_top": [strap[0], strap[1] + 20.0], "angle": 3.0, "depth": 56.0}
    return K.base_dims(MUZZLE_Y, BUTT_IN, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=7.1, length_out_mm=638.0,
                       knob=[0.0, PY(402.0) * K.S, PZ(71.0) * K.S], rail_top_z_m=(RAIL_Z + 5.0) * K.S,
                       vfg={"y": PY(VFG_X), "z_top": PZ(136.0), "len": 88.0, "r": 12.5, "rake": 0.0},
                       **K.hold(frame, 31.0, (PY(108.0), PY(76.0)), 22.0, PZ(100.0), tf, (PY(264.0), PZ(140.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "mp7", dims, mag=("mp7_mag", mag))
