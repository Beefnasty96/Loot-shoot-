"""Builds the FAMAS F1 (5.56 NATO bullpup, "le Clairon"): the tall boxy carrying handle
over the receiver with the sights inside it and the cocking handle under its arch, the
handguard with its wavy finger grooves and the bipod legs folded along it, the grip with
finger grooves and its guard, the straight 25-round magazine behind the grip, the stock
with its raised cheek piece and rubber pad, and the barrel with its grenade rings and
flash hider.

Traced from the owner's right-side photo (2395.jpg, the muzzle on the right):
P(x, y) = ((x - 211) * 1.305, (73 - y) * 1.305) mm, the bore at photo y 73. The scale
makes it GIAT's 757 mm overall with the 488 mm barrel.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/famas_build.py <dir>
Writes <dir>/famas.glb, famas_mag.glb and famas_dims.json.

Game nodes: Receiver (handle, sights, stock), Barrel, Bolt (in the ejection port),
ChargingHandle, Handguard (with the bipod), Grip, Trigger, Selector, Magazine. Markers:
Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.305, 211.0, 73.0


def P(x, y):
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(585.0)               # 488
BUTT_Y = PY(5.0)
SIGHT_Z = PZ(12.5)                # the sights sit in a trough along the top of the carrying handle
FRONT_Y, PEEP_Y = PY(463.0), PY(226.0)
HW = 21.0


def build():
    m = K.mats()
    poly_m, dark, steel, park, rubber = m["polymer"], m["dark"], m["gunmetal"], m["parked"], m["rubber"]

    # ---------------- stock, receiver and the lower body down to the grip's arch.
    stock = K.soft("Stock", poly([(16, 44), (78, 42), (90, 52), (212, 52), (212, 101), (133, 101), (130, 111), (62, 111), (44, 137), (16, 139)]), HW, poly_m,
                   rx=7.0, rz=2.5, keep=K.vertical)
    K.cut(stock, K.box("Port", HW - 6.0, HW + 2.0, PY(150), PY(196), PZ(72), PZ(58), dark))
    pad = K.soft("ButtPad", poly([(5, 50), (10, 44), (18, 44), (18, 139), (10, 139), (5, 130)]), HW + 0.5, rubber, rx=5.0, rz=2.5)
    # The dark lower section of the butt, with the block that carries the sling swivel.
    sole = K.soft("ButtSole", poly([(8, 121), (22, 120), (60, 108.5), (100, 108.5), (104, 118), (98, 132), (76, 133), (70, 126), (46, 135), (42, 139.5), (8, 139.5)]),
                  HW + 0.7, rubber, rx=6.0, rz=2.0, keep=K.vertical)
    wedge = K.slab("WellWedge", poly([(180, 98), (187, 98), (202, 126.5), (187, 129), (178, 112)]), 12.0, park, bev=1.0)
    cheek = K.slab("CheekCover", poly([(112, 48), (200, 48), (204, 56), (112, 56)]), HW + 0.8, dark, bev=1.0)
    rec = K.slab("RecBody", poly([(205, 52), (250, 52), (250, 90), (230, 88), (212, 94), (200, 100), (183, 104), (183, 60)]), HW - 1.0, park, bev=1.5)
    pivot = [K.pin_x("Pivot%d" % sx, PY(188), PZ(90), 9.0, min(sx * (HW - 1.0), sx * (HW + 1.6)), max(sx * (HW - 1.0), sx * (HW + 1.6)), steel, 14) for sx in (-1, 1)]
    well = K.slab("MagWell", poly([(133, 98), (186, 98), (186, 112), (133, 112)]), 14.5, park, bev=1.0)
    lower = K.slab("TriggerHousing", poly([(250, 78), (352, 78), (352, 96), (345, 103), (283, 103), (262, 100), (250, 90)]), 13.0, park, bev=1.2)
    # The carrying handle: a tall box section on two pillars, its side window, a channel for the sight line.
    handle = K.slab("Handle", poly([(212, 62), (213, 15), (222, 4), (240, 2), (462, 2), (472, 8), (477, 20), (477, 62)]), 11.5, park, bev=2.0, seg=2)
    K.cut(handle, K.slab("Window", poly([(243, 34), (250, 28), (442, 28), (450, 34), (450, 50), (243, 50)]), 16.0, park, bev=0.0))
    # Open along the top: a wall each side of the sight line, leaning outward toward the top.
    K.cut(handle, K.prism_xz("Trough", [(-7.2, PZ(19.5)), (7.2, PZ(19.5)), (10.2, PZ(-6.0)), (-10.2, PZ(-6.0))], PY(200), PY(490), park))
    discs = [K.pin_x("Drum%d_%d" % (sx, i), PY(228), PZ(y), 7.0, min(sx * 11.1, sx * 13.1), max(sx * 11.1, sx * 13.1), steel, 14) for sx in (-1, 1) for i, y in enumerate((29, 52))]
    discs += [K.pin_x("FrontDrum%d" % sx, PY(468), PZ(30), 5.0, min(sx * 11.1, sx * 12.7), max(sx * 11.1, sx * 12.7), steel, 12) for sx in (-1, 1)]
    # The rear sight, as on the rifle: a block across the trough with an arched top and the aperture through it.
    zs = SIGHT_Z - 1.0
    arch = [(7.0 * math.cos(math.radians(t)), zs + 7.0 * math.sin(math.radians(t))) for t in range(0, 181, 15)]
    rs = K.flat(K.prism_xz("RearSight", [(-7.0, PZ(20.0)), (7.0, PZ(20.0))] + arch, PY(222), PY(229), dark))
    K.cut(rs, K.cyl("Aperture", 3.7, PY(218), PY(234), dark, z=SIGHT_Z, verts=18))      # the large aperture: the front post stands up into the circle
    fs = K.post_sight("FrontSight", FRONT_Y, PZ(20.0), SIGHT_Z, dark, hw=1.5, depth=2.6)
    upper = K.slab("Upper", poly([(240, 50), (477, 50), (477, 68), (240, 68)]), 13.0, park, bev=1.5)
    receiver = K.join([stock, pad, sole, wedge, cheek, rec, well, lower, handle, rs, fs, upper] + pivot + discs, "Receiver")

    barrel = K.barrel("BarrelTube", [(PY(470), PY(482), 11.0), (PY(482), PY(548), 6.8)], steel, dark, 2.9)
    rings = [K.cyl("GrenadeRing%d" % i, 8.0, PY(487 + i * 7.5), PY(490.5 + i * 7.5), steel, verts=12) for i in range(8)]
    hider = K.hex_y("FlashHider", 10.5, PY(546), MUZZLE_Y, steel, n=10)
    K.cut(hider, K.cyl("HiderBore", 5.0, MUZZLE_Y - 20.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(PY(560), PY(580), -1.8, 1.8)], 14.0, dark)
    barrel = K.join([barrel, hider] + rings, "Barrel")

    bolt = K.block("Bolt", -HW + 6.0, HW - 4.5, PY(148), PY(198), PZ(73), PZ(57), steel, bev=0.5)
    ch = K.slab("ChargingHandle", poly([(338, 50), (340, 36), (346, 28), (353, 29), (350, 36), (352, 50)]), 4.5, park, bev=1.2)
    K.pivot(ch, (0.0, PY(345.0), PZ(50.0)))

    # ---------------- handguard with its finger waves, the bipod legs folded along it.
    # The handguard: a plain upper part, and under it the row of rounded finger lobes.
    hg = K.soft("HandguardBody", poly([(250, 66), (474, 66), (475, 82), (472, 88), (352, 88), (352, 78), (250, 78)]), HW, poly_m, rx=8.0, rz=2.0, keep=K.vertical)
    lobes = []
    for i, (c, w) in enumerate(((359.0, 8.5), (379.5, 11.5), (408.0, 11.5), (436.0, 11.5), (462.0, 10.0))):
        pts = [(c - w, 84), (c + w, 84), (c + w, 89), (c + w * 0.7, 94), (c + w * 0.3, 97), (c - w * 0.3, 97), (c - w * 0.7, 94), (c - w, 89)]
        lobes.append(K.soft("HandguardLobe%d" % i, poly(pts), HW - 0.3, poly_m, rx=8.0, rz=2.5, seg=3, keep=lambda p, q: False))
    legs = []
    for sx in (-1, 1):
        legs.append(K.slab("BipodLeg%d" % sx, poly([(262, 56), (452, 56), (452, 63), (262, 63)]), 2.6, park, bev=1.0, x=sx * (HW - 4.5)))
        legs.append(K.slab("BipodFoot%d" % sx, poly([(256, 54), (264, 54), (264, 65), (256, 65)]), 3.4, park, bev=1.0, x=sx * (HW - 4.5)))
    yoke = K.slab("BipodYoke", poly([(448, 52), (458, 52), (458, 66), (448, 66)]), HW - 1.5, park, bev=1.5)
    stud = K.pin_x("HandguardStud", PY(384), PZ(84), 4.0, -HW - 1.0, HW + 1.0, steel, 10)
    handguard = K.join([hg, yoke, stud] + lobes + legs, "Handguard")

    g = [(248, 96), (248, 96), (281, 98), (281, 98), (277, 118), (272, 140), (270, 156), (264, 179), (264, 179), (248, 176), (231, 170), (231, 170), (231, 152), (239, 130)]
    grip = K.soft("GripBody", K.curve(poly(g), 3), 14.0, poly_m, rx=6.0, rz=2.0, seg=3, keep=lambda p, q: False)
    guard = K.guard(K.smooth_path(poly([(338, 100), (337, 117), (328, 126.5), (306, 128), (293, 121), (287.5, 102)]), 3), 5.0, park, thick=2.8)
    grip = K.join([grip, guard], "Grip")
    trig = K.slab("Trigger", K.curve(poly([(301, 101), (301, 101), (307.5, 101), (307.5, 101), (306, 110), (308, 118), (306.5, 122.5), (304, 121.5), (304, 121.5), (301.5, 112)]), 3), 3.2, park, bev=0.5)
    K.pivot(trig, (0.0, PY(303.0), PZ(103.0)))
    sel = K.slab("Selector", poly([(321, 103), (327, 103), (330, 113), (326, 114)]), 3.0, park, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (0.0, PY(324.0), PZ(103.0)))

    mag = K.box_mag("Magazine", (PY(183.0), PZ(90.0)), PZ(90.0) - PZ(198.0) - 3.5, 46.0 * SCALE, 11.0, park, park, rake_deg=-2.0, ribs=2, plate=3.5)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(173.0), PZ(65.0)))
    tf = P(305.0, 114.0)
    strap = P(278.0, 104.0)
    frame = {"front_top": [strap[0], strap[1] + 20.0], "angle": 14.0, "depth": 40.0}
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=19.2, height_mm=PZ(2.0) - PZ(198.0),
                       knob=[0.0, PY(346.0) * K.S, PZ(34.0) * K.S],
                       **K.hold(frame, 28.0, (PY(372.0), PY(450.0)), 21.0, PZ(80.0), tf, (PY(160.0), PZ(90.0)))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "famas", dims, mag=("famas_mag", mag))
