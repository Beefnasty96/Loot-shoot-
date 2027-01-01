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
MAG_RAKE = 18.0


def build():
    m = K.mats()
    poly_m, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- the housing: upper, the Super V's drop, the bar under the guard; two openings cut through.
    body = [(230, 100), (477, 100), (478, 158), (415, 158), (405, 166), (396, 200), (388, 216), (378, 222), (290, 222), (282, 216), (262, 208), (258, 198),
            (268, 150), (240, 128), (230, 122)]
    rec = K.slab("Housing", poly(body), HW, poly_m, bev=2.0, seg=2)
    K.cut(rec, K.slab("TriggerWindow", poly([(277, 128), (310, 128), (316, 138), (310, 150), (285, 150)]), HW + 4.0, dark, bev=0.0))
    K.cut(rec, K.slab("GuardOpening", poly([(270, 156), (309, 156), (298, 195), (280, 212), (264, 204), (263, 192)]), HW + 4.0, dark, bev=0.0))
    K.cut(rec, K.box("Port", 4.0, HW + 1.0, PY(372), PY(402), PZ(136), PZ(105), dark))
    panel = [K.slab("SidePanel%d" % sx, poly([(325, 150), (372, 150), (385, 160), (380, 200), (368, 210), (318, 210), (312, 195)]), 0.6, poly_m, bev=0.0, x=sx * (HW + 0.3))
             for sx in (-1, 1)]
    nose = K.slab("NoseRail", poly([(415, 145), (478, 145), (478, 159), (415, 159)]), HW - 3.0, ano, bev=1.0)
    K.slots_x(nose, [(PY(450), PY(472), PZ(141.5), PZ(138.0))], HW, dark)
    top = K.rail("TopRail", PY(216), PY(477), RAIL_Z - 0.5, ano, h=4.5)
    fs_base = K.slab("FrontBase", poly([(432, 96), (462, 96), (462, 90), (432, 90)]), 8.0, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, PZ(91.0), SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=SIGHT_Z + 3.0)
    rs_base = K.slab("RearBase", poly([(238, 96), (262, 96), (262, 90), (238, 90)]), 8.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.6, r_out=5.0, base_z=PZ(91.0), hw=4.0, depth=2.4)
    pins = [K.pin_x("Pin%d" % i, PY(x), PZ(y), 3.2, -HW - 0.5, HW + 0.5, steel) for i, (x, y) in enumerate([(320, 112), (350, 107), (425, 110), (410, 141),
                                                                                                           (335, 165), (360, 205), (315, 207), (470, 141)])]
    hinge = K.pin_z("StockHinge", HW - 4.0, REC_Y0, 6.0, PZ(122), PZ(100), poly_m)
    hinge_block = K.slab("HingeBlock", poly([(214, 100), (232, 100), (232, 121), (214, 121)]), HW - 4.0, poly_m, bev=1.5)
    receiver = K.join([rec, nose, top, fs_base, fs, rs_base, rs, hinge, hinge_block] + panel + pins, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(470), PY(492), 8.6), (PY(492), MUZZLE_Y, 11.0)], steel, dark, 5.7)
    bolt = K.block("Bolt", -HW + 4.0, HW - 2.0, PY(370), PY(404), PZ(137), PZ(104), m["bright"], bev=0.5)
    ch = K.slab("ChargingHandle", poly([(395, 118), (440, 118), (440, 126), (395, 126)]), 2.2, poly_m, bev=1.0, x=-HW - 2.0)
    K.pivot(ch, (-HW, PY(398.0), PZ(122.0)))

    # ---------------- grip, trigger, selector.
    g = [(238, 122), (246, 128), (268, 150), (264, 190), (262, 208), (229, 199), (227, 192), (236, 152)]
    grip = K.soft("GripBody", poly(g), 15.0, poly_m, rx=6.0, rz=2.0, keep=lambda p, q: False)
    gpanel = [K.slab("GripPanel%d" % sx, poly([(238, 150), (262, 156), (258, 196), (230, 190)]), 0.5, dark, bev=0.0, x=sx * 15.1) for sx in (-1, 1)]
    grip = K.join([grip] + gpanel, "Grip")
    trig = K.slab("Trigger", poly([(279, 128), (285, 128), (288, 140), (292, 148), (288, 150), (282, 141)]), 3.4, poly_m, bev=0.6)
    K.pivot(trig, (0.0, PY(282.0), PZ(128.0)))
    sel = K.join([K.slab("Sel%d" % sx, poly([(246, 110), (262, 108), (263, 113), (247, 116)]), 1.5, poly_m, bev=0.6, x=sx * (HW + 1.2)) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, PY(248.0), PZ(113.0)))

    # ---------------- magazines: Glock 21 (13), and with the extension (25): out of the Super V's bottom, raked back.
    top_at = (PY(378.0) + 14.0, PZ(178.0))
    depth = 36.0 * SCALE * 0.8
    mag13 = K.box_mag("Mag13", top_at, (PZ(178.0) - PZ(238.0)) / 0.951, depth, 11.0, poly_m, poly_m, rake_deg=-MAG_RAKE, plate=6.0)
    mag25 = K.box_mag("Mag25", top_at, (PZ(178.0) - PZ(306.0)) / 0.951, depth, 11.0, poly_m, poly_m, rake_deg=-MAG_RAKE, plate=5.0)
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
        obs = [bar("Top", [(217, 111), (118, 111)], 12.0, 29.0), bar("Drop", [(124, 108), (103, 140), (66, 141)], 10.0, 13.0),
               bar("Brace", [(114, 120), (84, 196), (72, 206)], 10.0, 13.0), bar("Butt", [(66, 137), (68, 211)], 24.0, 12.0, m["rubber"])]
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
