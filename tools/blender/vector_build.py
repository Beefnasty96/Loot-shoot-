"""Builds the KRISS Vector submachine gun (.45 ACP): the angular housing with the rail
along the top and the low barrel in line with your hand, the big Super V housing dropping
down ahead of the trigger with the magazine (Glock 21) coming out of its bottom, raked
back, the two openings behind it (the trigger in the upper one, the guard below), the
grip, the large ejection port, the cocking lever on the left, flip-up sights and the
side-folding skeleton stock (folded along the right side, and out). Its magazines: the
13-round Glock 21 one and the same with the 25-round extension.

Traced from the owner's right-side photo (2396.jpg, stock out, the muzzle on the right):
P(x, y) = ((x - 403) * 1.399, (139 - y) * 1.399) mm, the bore at photo y 139. The scale
makes it KRISS's 617 mm (24.3 in) with the stock out and the 5.5 in barrel. The photo has
its sights folded flat; here they stand up.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/vector_build.py <dir>
Writes <dir>/vector.glb, mag_g21_25.glb and vector_dims.json.

Game nodes: Receiver (rail, sights), Barrel, Bolt (in the ejection port), ChargingHandle,
Grip, Trigger, Selector, Magazine (Mag13, Mag25), StockFolded, StockOut. Markers: Muzzle,
EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.399, 403.0, 139.0


def P(x, y):
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(503.0)               # 140
HINGE_X = 219.0                    # photo x of the stock's hinge
REC_Y0 = PY(HINGE_X)
HW = 21.0
RAIL_Z = PZ(100.0)
SIGHT_Z = RAIL_Z + 24.0
FRONT_Y, PEEP_Y = PY(447.0), PY(250.0)
MAG_RAKE = 20.0


def build():
    m = K.mats()
    poly_m, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- the housing: upper, the Super V's drop, the bar under the guard; two openings cut through.
    body = [(230, 100), (478, 100), (478, 158), (415, 158), (405, 161), (398, 176), (386, 205), (378, 220), (340, 224), (291, 224), (266, 214), (256, 208.5),
            (254.5, 198), (264.5, 150), (262, 124), (230, 122)]
    rec = K.prism_yz("Housing", poly(body), -HW, HW, poly_m)
    K.cut(rec, K.prism_yz("TriggerWindow", poly([(276, 127), (305, 127), (313, 137.5), (306, 149.5), (274, 149.5)]), -HW - 4.0, HW + 4.0, poly_m))
    K.cut(rec, K.prism_yz("GuardOpening", poly([(269.5, 155), (308.5, 155), (301, 180), (297, 191), (283, 207.5), (270, 211.5), (261.5, 206), (261, 192)]), -HW - 4.0, HW + 4.0, poly_m))
    K.cut(rec, K.box("Port", 4.0, HW + 2.0, PY(373), PY(402), PZ(135), PZ(105), poly_m))
    K.bevel(rec, 1.8, 2)
    panel = []
    for sx in (-1, 1):
        panel.append(K.slab("SidePanel%d" % sx, poly([(322, 150), (368, 150), (380, 160), (384, 172), (376, 203), (366, 212), (318, 212), (305, 200), (316, 165)]), 0.7, poly_m,
                            bev=0.0, x=sx * (HW + 0.3)))
        panel.append(K.slab("PanelSlot%d" % sx, poly([(308, 179), (318, 176), (320, 198), (310, 201)]), 0.4, dark, bev=0.0, x=sx * (HW + 1.1)))
        panel.append(K.slab("BoltRelease%d" % sx, poly([(385, 160), (398, 162), (396, 176), (386, 174)]), 1.2, steel, bev=0.4, x=sx * (HW + 0.8)))
        panel.append(K.slab("Lever%d" % sx, poly([(338, 104), (357, 103), (358, 110), (340, 112)]), 1.2, poly_m, bev=0.4, x=sx * (HW + 0.8)))
    nose = K.slab("NoseRail", poly([(415, 145), (478, 145), (478, 159), (415, 159)]), HW - 3.0, ano, bev=1.0)
    K.slots_x(nose, [(PY(450), PY(472), PZ(141.5), PZ(138.0))], HW, dark)
    top = K.rail("TopRail", PY(216), PY(477), RAIL_Z - 0.5, ano, h=4.5)
    fs_base = K.slab("FrontBase", poly([(432, 98.5), (462, 98.5), (462, 91.5), (459, 89.5), (435, 89.5), (432, 91.5)]), 8.5, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, PZ(91.0), SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=SIGHT_Z + 3.0)
    rs_base = K.slab("RearBase", poly([(236, 98.5), (264, 98.5), (264, 91.5), (261, 89.5), (239, 89.5), (236, 91.5)]), 8.5, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.6, r_out=5.0, base_z=PZ(91.0), hw=4.0, depth=2.4)
    pins = [K.pin_x("Pin%d" % i, PY(x), PZ(y), 3.2, -HW - 0.5, HW + 0.5, steel) for i, (x, y) in enumerate([(323, 113), (352, 107), (425, 113), (408, 143),
                                                                                                           (352, 165), (345, 204), (288, 208), (335, 208), (470, 141)])]
    hinge = K.pin_z("StockHinge", HW - 4.0, REC_Y0, 6.0, PZ(122), PZ(100), poly_m)
    hinge_block = K.slab("HingeBlock", poly([(214, 100), (232, 100), (232, 121), (214, 121)]), HW - 4.0, poly_m, bev=1.5)
    receiver = K.join([rec, nose, top, fs_base, fs, rs_base, rs, hinge, hinge_block] + panel + pins, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(470), PY(492), 8.6), (PY(492), MUZZLE_Y, 11.0)], steel, dark, 5.7)
    bolt = K.block("Bolt", -HW + 4.0, HW - 2.0, PY(370), PY(404), PZ(136), PZ(104), steel, bev=0.5)
    ch = K.slab("ChargingHandle", poly([(395, 118), (440, 118), (440, 126), (395, 126)]), 2.2, poly_m, bev=1.0, x=-HW - 2.0)
    K.pivot(ch, (-HW, PY(398.0), PZ(122.0)))

    # ---------------- grip, trigger, selector.
    g = [(243, 119), (243, 119), (265, 119), (265, 121), (268, 150), (262.5, 170), (258.5, 192), (259.5, 208), (259.5, 208), (224, 199.5), (224, 199.5), (222, 192),
         (229, 177), (239, 156), (244.5, 142), (244, 126)]
    grip = K.soft("GripBody", K.curve(poly(g), 3), 15.0, poly_m, rx=6.0, rz=2.2, seg=3, keep=lambda p, q: False)
    gpanel = [K.slab("GripPanel%d" % sx, poly([(238, 150), (262, 156), (258, 196), (230, 190)]), 0.5, dark, bev=0.0, x=sx * 15.1) for sx in (-1, 1)]
    grip = K.join([grip] + gpanel, "Grip")
    trig = K.slab("Trigger", K.curve(poly([(281, 127), (281, 127), (287.5, 127), (287.5, 127), (289, 137), (293, 145.5), (290.5, 147.5), (290.5, 147.5), (284.5, 140)]), 3), 3.4, poly_m, bev=0.5)
    K.pivot(trig, (0.0, PY(282.0), PZ(128.0)))
    sel = K.join([K.slab("Sel%d" % sx, poly([(246, 110), (262, 108), (263, 113), (247, 116)]), 1.5, poly_m, bev=0.6, x=sx * (HW + 1.2)) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, PY(248.0), PZ(113.0)))

    # ---------------- magazines: Glock 21 (13), and with the extension (25): out of the Super V's bottom, raked back.
    top_at = (PY(394.0), PZ(178.0))
    depth = 36.0 * SCALE * 0.97
    mag13 = K.box_mag("Mag13", top_at, (PZ(178.0) - PZ(238.0)) / math.cos(math.radians(MAG_RAKE)), depth, 11.0, poly_m, poly_m, rake_deg=-MAG_RAKE, plate=6.0)
    mag25 = K.box_mag("Mag25", top_at, (PZ(178.0) - PZ(306.0)) / math.cos(math.radians(MAG_RAKE)), depth, 11.0, poly_m, poly_m, rake_deg=-MAG_RAKE, plate=5.0)
    mag = K.empty("Magazine", (0.0, 0.0, 0.0))
    K.child(mag13, mag)
    K.child(mag25, mag)

    # ---------------- stock: the skeleton on its hinge; folded it lies along the right side.
    def stock(name, fx, x_off):
        def bar(nm, pts, w, t, mat=poly_m):
            ob = K.flat(K.sweep(name + nm, [(PY(fx(x)), PZ(y)) for x, y in pts], w, t, mat))
            for v in ob.data.vertices:
                v.co.x += x_off * K.S
            return ob
        obs = [bar("Top", [(219, 105.0), (116, 105.0)], 12.0, 27.0), bar("Neck", [(121, 108), (107, 126), (97, 141)], 9.6, 19.0),
               bar("Bar", [(100, 141.5), (68, 141.5)], 9.8, 14.0), bar("Brace", [(113, 122), (98, 163), (84, 205)], 9.2, 17.0),
               bar("Butt", [(69, 137), (67, 160), (69, 185), (72, 211)], 24.0, 16.0, m["rubber"]), bar("Foot", [(66, 209), (86, 209)], 9.4, 9.0)]
        return K.join(obs, name)
    out = stock("StockOut", lambda x: x, 0.0)
    folded = stock("StockFolded", lambda x: 2.0 * HINGE_X - x, HW + 7.0)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(387.0), PZ(120.0)))
    tf = P(289.0, 141.0)
    strap = P(267.0, 152.0)
    frame = {"front_top": [strap[0], strap[1] + 20.0], "angle": 6.0, "depth": 46.0}
    return K.base_dims(MUZZLE_Y, PY(213.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=5.5, length_out_mm=MUZZLE_Y - PY(62.0),
                       knob=[-(HW + 2.0) * K.S, PY(418.0) * K.S, PZ(122.0) * K.S], rail_top_z_m=(RAIL_Z + 4.0) * K.S, mag_rake_deg=MAG_RAKE,
                       **K.hold(frame, 30.0, (PY(420.0), PY(472.0)), 22.0, PZ(130.0), tf, (top_at[0] - depth / 2.0, top_at[1]))), mag25


if __name__ == "__main__":
    K.reset()
    dims, mag25 = build()
    K.export(ASSET_DIR, "vector", dims, mag=("mag_g21_25", mag25))
