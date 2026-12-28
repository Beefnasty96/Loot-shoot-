"""Builds the KRISS Vector submachine gun (.45 ACP, the first pattern): the tall angular
housing with the rail along the top and the low barrel in line with your hand, the
Super V mechanism's housing dropping down ahead of the trigger, the magazine well
(Glock 21 magazines) between them, the flashlight tube over the muzzle, the folding
cocking lever on the left, flip-up sights and the side-folding skeleton stock (folded
along the right side, and out). Its magazines: the 13-round Glock 21 one and the same
with the 25-round extension.

KRISS's figures: 24.3 in (617 mm) with the stock out, 16 in (406 mm) folded, 5.5 in
(140 mm) barrel, about 6 lb empty, some 1,200 rounds a minute.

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
MUZZLE_Y = 140.0
REC_Y0, REC_Y1 = MUZZLE_Y - 406.0, 126.0      # -266: the hinge at the back
BUTT_OUT = MUZZLE_Y - 617.0
HW = 21.0
RAIL_Z = 58.0
SIGHT_Z = 76.0
FRONT_Y, PEEP_Y = 108.0, -246.0
GRIP_RAKE = 18.0
MAG_RAKE = 20.0


def build():
    m = K.mats()
    poly, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- upper: the flat-topped housing; lower: the Super V housing ahead of the well.
    upper = K.slab("Upper", [(REC_Y0, 6.0), (-170.0, -14.0), (REC_Y1 - 6.0, -14.0), (REC_Y1, -8.0), (REC_Y1, RAIL_Z - 12.0), (REC_Y1 - 10.0, RAIL_Z - 6.0),
                             (REC_Y0 + 6.0, RAIL_Z - 6.0), (REC_Y0, RAIL_Z - 14.0)], HW, poly, bev=2.0)
    K.cut(upper, K.box("Port", HW - 3.0, HW + 1.0, -44.0, 2.0, -6.0, 12.0, dark))
    # From the front: the chin under the barrel, the magazine well, then the bulge the bolt
    # drops into (the Super V), just ahead of the trigger guard.
    chin = K.slab("Chin", [(-12.0, -14.0), (REC_Y1 - 6.0, -14.0), (REC_Y1 - 6.0, -30.0), (40.0, -48.0), (-12.0, -64.0)], HW - 1.5, poly, bev=2.0)
    well = K.slab("MagWell", [(-62.0, -14.0), (-12.0, -14.0), (-12.0, -64.0), (-34.0, -70.0), (-72.0, -62.0)], HW - 3.0, poly, bev=1.5)
    lower = K.slab("SuperV", [(-118.0, -14.0), (-62.0, -14.0), (-72.0, -62.0), (-80.0, -90.0), (-104.0, -92.0), (-118.0, -70.0)], HW - 1.5, poly, bev=2.0)
    light = K.tube("LightTube", 12.5, 10.5, REC_Y1 - 30.0, REC_Y1 + 4.0, poly, z=26.0, seg=16)
    light_in = K.cyl("LightDark", 10.6, REC_Y1 - 2.0, REC_Y1 + 0.5, dark, z=26.0, verts=16)
    top = K.rail("TopRail", REC_Y0 + 6.0, REC_Y1 - 8.0, RAIL_Z - 6.0, ano)
    under = K.rail("UnderRail", 74.0, REC_Y1 - 8.0, -30.0, ano, hw=9.0, h=5.0, down=True)
    fs_base = K.block("FrontBase", -8.0, 8.0, FRONT_Y - 12.0, FRONT_Y + 8.0, RAIL_Z, RAIL_Z + 6.0, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, RAIL_Z + 6.0, SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=SIGHT_Z + 3.0)
    rs_base = K.block("RearBase", -8.0, 8.0, PEEP_Y - 8.0, PEEP_Y + 12.0, RAIL_Z, RAIL_Z + 6.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.6, r_out=5.0, base_z=RAIL_Z + 6.0, hw=4.0, depth=2.4)
    pins = [K.pin_x("Pin%d" % i, y, z, 3.0, -HW - 0.4, HW + 0.4, steel) for i, (y, z) in enumerate([(-90.0, -6.0), (60.0, -8.0), (-230.0, 14.0), (100.0, 20.0)])]
    receiver = K.join([upper, chin, lower, well, light, light_in, top, under, fs_base, fs, rs_base, rs] + pins, "Receiver")

    barrel = K.barrel("Barrel", [(REC_Y1 - 4.0, REC_Y1 + 3.0, 10.0), (REC_Y1 + 3.0, MUZZLE_Y, 8.0)], steel, dark, 5.7)
    bolt = K.block("Bolt", -HW + 4.0, HW - 1.8, -46.0, 2.0, -7.0, 13.0, m["bright"], bev=0.5)
    ch = K.block("ChargingHandle", -HW - 4.0, -HW + 0.5, 40.0, 78.0, 18.0, 26.0, poly, bev=1.2)
    K.pivot(ch, (-HW, 44.0, 22.0))

    # ---------------- grip (its web level with the bore), guard, controls.
    front_top = (-176.0, -18.0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 92.0, 46.0, 15.0, poly, rx=6.0, rz=4.0, heel=4.0)
    tang = K.slab("GripTang", [(REC_Y0 + 2.0, 6.0), (-172.0, -10.0), (-172.0, -22.0), (REC_Y0 + 6.0, -6.0)], 13.0, poly, bev=1.5)
    guard = K.guard([(-118.0, -44.0), (-124.0, -60.0), (-134.0, -64.0), (-170.0, -62.0), (-180.0, -46.0)], 5.5, poly, thick=3.4)
    grip = K.join([grip, tang, guard], "Grip")
    trig = K.trigger((-146.0, -22.0), poly, length=22.0, hw=3.4)
    sel = K.join([K.block("Sel%d" % sx, sx * (HW - 4.0), sx * (HW - 0.5), -184.0, -166.0, -6.0, -1.0, poly, bev=0.8) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, -180.0, -3.5))

    # ---------------- magazines: Glock 21 (13), and with the extension (25).
    a = math.radians(MAG_RAKE)
    top_at = (-18.0, -10.0)
    mag13 = K.box_mag("Mag13", top_at, 64.0, 36.0, 11.0, poly, poly, rake_deg=-MAG_RAKE, plate=6.0)
    mag25 = K.box_mag("Mag25", top_at, 150.0, 36.0, 11.0, poly, poly, rake_deg=-MAG_RAKE, plate=5.0)
    mag = K.empty("Magazine", (0.0, 0.0, 0.0))
    K.child(mag13, mag)
    K.child(mag25, mag)

    # ---------------- stock: a skeleton on a hinge at the back, folded along the right side.
    def stock(name, pts_fn):
        frame_ = [K.flat(K.sweep(name + "Top", pts_fn([(0.0, 20.0), (-130.0, 20.0), (-211.0, 8.0)]), 9.0, 7.0, poly)),
                  K.flat(K.sweep(name + "Low", pts_fn([(0.0, -4.0), (-120.0, -16.0), (-211.0, -66.0)]), 9.0, 7.0, poly)),
                  K.flat(K.sweep(name + "Butt", pts_fn([(-209.0, 14.0), (-209.0, -72.0)]), 22.0, 9.0, m["rubber"]))]
        return K.join(frame_, name)
    out = stock("StockOut", lambda pts: [(REC_Y0 + y, z) for y, z in pts])
    folded = stock("StockFolded", lambda pts: [(REC_Y0 - y, z) for y, z in pts])
    for v in folded.data.vertices:
        v.co.x += (HW + 6.0) * K.S
    hinge = K.pin_z("StockHinge", HW - 4.0, REC_Y0 - 1.0, 5.0, -8.0, 26.0, poly)
    receiver = K.join([receiver, hinge], "Receiver")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, -18.0, 4.0))
    tf = (-140.0, -38.0)
    mid = (top_at[0] - 18.0 + math.sin(-a) * 0.0, top_at[1])
    return K.base_dims(MUZZLE_Y, REC_Y0, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=5.5, length_out_mm=617.0,
                       knob=[-(HW + 2.0) * K.S, 60.0 * K.S, 22.0 * K.S], rail_top_z_m=RAIL_Z * K.S, mag_rake_deg=MAG_RAKE,
                       **K.hold(frame, 30.0, (16.0, 76.0), 20.0, -28.0, tf, mid)), mag25


if __name__ == "__main__":
    K.reset()
    dims, mag25 = build()
    K.export(ASSET_DIR, "vector", dims, mag=("mag_g21_25", mag25))
