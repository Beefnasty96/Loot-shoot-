"""Builds the HK MP7A1 (4.6x30mm): the polymer receiver with the full-length rail on
top, flip-up sights, the short barrel and its flash hider, the pistol grip the magazine
goes up through, the folding foregrip (down), the ambidextrous selector, the charging
handle at the back, the 40-round magazine and the sliding stock (in, and out).

HK's figures: 415 mm with the stock in, 638 mm with it out, 180 mm (7.1 in) barrel,
1.9 kg empty, 950 rounds a minute.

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
MUZZLE_Y = 180.0
BUTT_IN, BUTT_OUT = MUZZLE_Y - 415.0, MUZZLE_Y - 638.0
REC_Y0, REC_Y1 = -214.0, 150.0
HW = 20.0
RAIL_Z = 32.0
SIGHT_Z = 50.0
FRONT_Y, PEEP_Y = 132.0, -200.0
GRIP_RAKE = 10.0
VFG_Y = 84.0


def build():
    m = K.mats()
    poly, dark, steel, ano = m["polymer"], m["dark"], m["gunmetal"], m["anodized"]

    # ---------------- receiver: one moulding, its nose stepped down round the barrel.
    side = [(REC_Y0, -16.0), (-64.0, -22.0), (116.0, -22.0), (REC_Y1, -14.0), (REC_Y1, 14.0), (120.0, RAIL_Z - 6.0), (REC_Y0, RAIL_Z - 6.0)]
    rec = K.slab("RecBody", side, HW, poly, bev=2.0)
    K.cut(rec, K.box("Port", HW - 3.0, HW + 1.0, -36.0, 6.0, 0.0, 14.0, dark))
    panels = [K.block("Panel%d" % sx, sx * HW - 0.2 * sx, sx * (HW + 1.2), -200.0, -70.0, -10.0, 18.0, poly, bev=1.0) for sx in (-1, 1)]
    top = K.rail("TopRail", REC_Y0 + 4.0, 146.0, RAIL_Z - 6.0, ano)
    side_rails = [K.rail("SideRail%d" % sx, 60.0, 130.0, 2.0, ano, hw=9.0, h=5.0, x=sx * HW, side=sx) for sx in (-1, 1)]
    fs_base = K.block("FrontBase", -8.0, 8.0, FRONT_Y - 14.0, FRONT_Y + 8.0, RAIL_Z, RAIL_Z + 6.0, ano, bev=0.8)
    fs = K.post_sight("FrontSight", FRONT_Y, RAIL_Z + 6.0, SIGHT_Z, ano, hw=1.0, depth=3.0, ears=6.0, ear_h=SIGHT_Z + 3.0)
    rs_base = K.block("RearBase", -8.0, 8.0, PEEP_Y - 8.0, PEEP_Y + 14.0, RAIL_Z, RAIL_Z + 6.0, ano, bev=0.8)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=1.5, r_out=5.0, base_z=RAIL_Z + 6.0, hw=4.0, depth=2.4)
    receiver = K.join([rec, top, fs_base, fs, rs_base, rs] + panels + side_rails, "Receiver")

    barrel = K.barrel("BarrelTube", [(REC_Y1 - 4.0, REC_Y1 + 8.0, 8.0), (REC_Y1 + 8.0, MUZZLE_Y - 20.0, 6.5)], steel, dark, 2.4)
    hider = K.hex_y("FlashHider", 8.6, MUZZLE_Y - 22.0, MUZZLE_Y, steel, n=8)
    K.cut(hider, K.cyl("HiderBore", 4.0, MUZZLE_Y - 14.0, MUZZLE_Y + 1.0, dark, verts=8))
    barrel = K.join([barrel, hider], "Barrel")

    bolt = K.block("Bolt", -HW + 4.0, HW - 1.8, -38.0, 6.0, -1.0, 15.0, m["bright"], bev=0.5)
    ch = K.block("ChargingHandle", -15.0, 15.0, REC_Y0 - 9.0, REC_Y0 + 4.0, 12.0, 20.0, poly, bev=1.5)
    K.pivot(ch, (0.0, REC_Y0, 16.0))

    # ---------------- lower: grip, guard, foregrip (down).
    front_top = (-12.0, -22.0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 92.0, 50.0, 15.0, poly, rx=6.0, rz=4.0, heel=3.0)
    guard = K.guard([(54.0, -22.0), (50.0, -52.0), (40.0, -58.0), (-4.0, -58.0), (-15.0, -46.0)], 5.5, poly, thick=3.4)
    hinge = K.block("VfgHinge", -11.0, 11.0, VFG_Y - 22.0, VFG_Y + 22.0, -34.0, -21.0, poly, bev=1.5)
    vfg = K.soft("Foregrip", [(VFG_Y - 13.0, -30.0), (VFG_Y + 13.0, -30.0), (VFG_Y + 11.0, -112.0), (VFG_Y - 11.0, -112.0)], 12.5, poly, rx=6.0, rz=4.5)
    release = K.block("MagRelease", -HW + 5.0, HW - 5.0, -6.0, 0.0, -30.0, -24.0, poly, bev=0.6)
    grip = K.join([grip, guard, hinge, vfg, release], "Grip")
    trig = K.trigger((14.0, -24.0), poly, length=22.0, hw=3.4)
    sel = K.join([K.block("Sel%d" % sx, sx * HW, sx * (HW + 2.6), -34.0, -14.0, -12.0, -7.0, poly, bev=0.8) for sx in (-1, 1)], "Selector")
    K.pivot(sel, (0.0, -30.0, -9.5))

    mag = K.box_mag("Magazine", (-17.0, -12.0), 186.0, 40.0, 9.0, poly, poly, rake_deg=-GRIP_RAKE, plate=4.0)

    def stock(name, butt_y):
        rods = [K.block("%sRod%d" % (name, sx), sx * (HW - 4.0) - 2.5, sx * (HW - 4.0) + 2.5, butt_y + 6.0, REC_Y0 + 30.0, -3.0, 3.0, steel, bev=0.6)
                for sx in (-1, 1)]
        butt = K.soft(name + "Butt", [(butt_y, -48.0), (butt_y + 12.0, -48.0), (butt_y + 12.0, 22.0), (butt_y, 22.0)], HW + 1.0, poly, rx=5.0, rz=3.0)
        return K.join(rods + [butt], name)
    stock_in = stock("StockFolded", BUTT_IN)
    stock_out = stock("StockOut", BUTT_OUT)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, -14.0, 8.0))
    tf = (19.0, -38.0)
    return K.base_dims(MUZZLE_Y, BUTT_IN, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=7.1, length_out_mm=638.0,
                       knob=[0.0, (REC_Y0 - 4.0) * K.S, 16.0 * K.S], rail_top_z_m=RAIL_Z * K.S,
                       vfg={"y": VFG_Y, "z_top": -34.0, "len": 78.0, "r": 12.5, "rake": 0.0},
                       **K.hold(frame, 30.0, (VFG_Y - 14.0, VFG_Y + 14.0), 22.0, -6.0, tf, (-37.0, -12.0))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "mp7", dims, mag=("mp7_mag", mag))
