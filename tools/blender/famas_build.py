"""Builds the FAMAS F1 (5.56 NATO bullpup, "le Clairon"): the long carrying handle
arching over the whole receiver with the sights inside it, the cocking handle under
the arch, the plastic handguard with the two bipod legs folded back along it, the
pistol grip and guard, the straight 25-round magazine behind the grip, the stock with
its cheek piece and rubber pad, and the barrel with its grenade rings and flash hider.

GIAT's figures: 757 mm overall, 488 mm (19.2 in) barrel, 3.61 kg empty, 900-1,000
rounds a minute, single shots, 3-round bursts or automatic.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/famas_build.py <dir>
Writes <dir>/famas.glb, famas_mag.glb and famas_dims.json.

Game nodes: Receiver (handle, sights, stock), Barrel, Bolt (in the ejection port),
ChargingHandle, Handguard (with the bipod), Grip, Trigger, Selector, Magazine. Markers:
Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 488.0
BUTT_Y = MUZZLE_Y - 757.0          # -269
HG_Y0, HG_Y1 = 112.0, 262.0
REC_TOP = 28.0
SIGHT_Z = 56.0
FRONT_Y, PEEP_Y = 244.0, -52.0     # 296 mm apart
HANDLE_Z0, HANDLE_Z1 = 68.0, 80.0
HW = 21.0
GRIP_RAKE = 15.0


def build():
    m = K.mats()
    poly, dark, steel, park, rubber = m["polymer"], m["dark"], m["gunmetal"], m["parked"], m["rubber"]

    # ---------------- receiver and stock.
    rec = K.slab("RecBody", [(-84.0, -30.0), (HG_Y0, -30.0), (HG_Y0, REC_TOP), (-84.0, REC_TOP)], HW - 2.0, park, bev=1.5)
    K.cut(rec, K.box("Port", HW - 5.0, HW + 1.0, -44.0, 6.0, -4.0, 14.0, dark))
    stock = K.soft("Stock", [(BUTT_Y + 10.0, -78.0), (-150.0, -78.0), (-84.0, -44.0), (-84.0, REC_TOP + 2.0), (BUTT_Y + 10.0, REC_TOP + 2.0)], HW, poly,
                   rx=7.0, rz=5.0, keep=K.vertical)
    cheek = K.soft("Cheek", [(-230.0, REC_TOP), (-100.0, REC_TOP), (-108.0, REC_TOP + 9.0), (-222.0, REC_TOP + 9.0)], 13.0, poly, rx=5.0, rz=4.0)
    pad = K.soft("ButtPad", [(BUTT_Y, -78.0), (BUTT_Y + 12.0, -80.0), (BUTT_Y + 12.0, REC_TOP + 4.0), (BUTT_Y, REC_TOP)], HW + 0.5, rubber, rx=5.0, rz=3.0)
    well = K.slab("MagWell", [(-80.0, -30.0), (-12.0, -30.0), (-12.0, -52.0), (-80.0, -52.0)], 14.5, park, bev=1.0)
    # The carrying handle: two pillars and the long bar, a trough along its top.
    handle = K.slab("Handle", [(-86.0, REC_TOP), (-30.0, REC_TOP), (-20.0, HANDLE_Z0), (214.0, HANDLE_Z0), (230.0, REC_TOP), (HG_Y1, REC_TOP),
                               (HG_Y1 - 4.0, 44.0), (224.0, HANDLE_Z1), (-34.0, HANDLE_Z1), (-80.0, 50.0)], 9.0, park, bev=1.5)
    K.cut(handle, K.box("Trough", -4.0, 4.0, -30.0, 220.0, HANDLE_Z1 - 5.0, HANDLE_Z1 + 1.0, dark))
    K.cut(handle, K.box("RearWindow", -7.2, 7.2, -90.0, -14.0, REC_TOP + 5.0, HANDLE_Z0 - 1.0, dark))
    K.cut(handle, K.box("FrontWindow", -7.2, 7.2, 206.0, 266.0, REC_TOP + 5.0, HANDLE_Z0 - 1.0, dark))
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, park, r_in=1.6, r_out=4.0, depth=2.4, base_z=REC_TOP + 4.0, hw=1.6)
    fs = K.post_sight("FrontSight", FRONT_Y, REC_TOP + 10.0, SIGHT_Z, park, hw=1.0, depth=2.6)
    receiver = K.join([rec, stock, cheek, pad, well, handle, rs, fs], "Receiver")

    barrel = K.barrel("BarrelTube", [(HG_Y1 - 10.0, 392.0, 9.2), (392.0, 440.0, 11.0), (440.0, MUZZLE_Y - 34.0, 9.2)], steel, dark, 2.9)
    rings = [K.cyl("GrenadeRing%d" % i, 11.6, 396.0 + i * 9.0, 399.0 + i * 9.0, steel, verts=14) for i in range(5)]
    hider = K.hex_y("FlashHider", 11.0, MUZZLE_Y - 36.0, MUZZLE_Y, steel, n=10)
    K.cut(hider, K.cyl("HiderBore", 5.0, MUZZLE_Y - 20.0, MUZZLE_Y + 1.0, dark, verts=8))
    barrel = K.join([barrel, hider] + rings, "Barrel")

    bolt = K.block("Bolt", -HW + 6.0, HW - 3.8, -46.0, 6.0, -5.0, 15.0, m["bright"], bev=0.5)
    ch = K.slab("ChargingHandle", [(86.0, REC_TOP), (104.0, REC_TOP), (100.0, REC_TOP + 20.0), (84.0, REC_TOP + 24.0), (80.0, REC_TOP + 18.0)], 5.0, poly, bev=1.5)
    K.pivot(ch, (0.0, 92.0, REC_TOP))

    # ---------------- handguard and the bipod legs folded back along it.
    hg = K.soft("HandguardBody", [(HG_Y0, -34.0), (HG_Y1 - 14.0, -30.0), (HG_Y1, -18.0), (HG_Y1, REC_TOP - 2.0), (HG_Y0, REC_TOP - 2.0)], HW + 1.0, poly,
                rx=8.0, rz=6.0, keep=K.vertical)
    legs = []
    for sx in (-1, 1):
        leg = K.block("BipodLeg%d" % sx, sx * (HW + 1.5), sx * (HW + 6.5), HG_Y0 - 84.0, HG_Y1 - 6.0, 15.0, 21.0, park, bev=1.5)
        foot = K.block("BipodFoot%d" % sx, sx * (HW + 1.0), sx * (HW + 7.5), HG_Y0 - 92.0, HG_Y0 - 82.0, 12.0, 24.0, park, bev=1.5)
        legs += [leg, foot]
    yoke = K.block("BipodYoke", -HW - 6.5, HW + 6.5, HG_Y1 - 12.0, HG_Y1 - 2.0, 12.0, 24.0, park, bev=1.5)
    handguard = K.join([hg, yoke] + legs, "Handguard")

    front_top = (92.0, -30.0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 88.0, 40.0, 14.0, poly, rx=6.0, rz=4.0, heel=3.0)
    guard = K.guard([(HG_Y0 + 44.0, -32.0), (HG_Y0 + 40.0, -56.0), (HG_Y0 + 30.0, -62.0), (96.0, -62.0), (88.0, -50.0)], 5.0, park, thick=3.0)
    grip = K.join([grip, guard], "Grip")
    trig = K.trigger((118.0, -32.0), park, length=22.0, hw=3.2)
    sel = K.block("Selector", -3.0, 3.0, 132.0, 140.0, -46.0, -32.0, park, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (0.0, 136.0, -32.0))

    mag = K.box_mag("Magazine", (-18.0, -24.0), 138.0, 58.0, 11.0, park, park, rake_deg=0.0, ribs=2, plate=3.5)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, -18.0, 6.0))
    tf = (123.0, -46.0)
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=19.2, height_mm=261.0,
                       knob=[0.0, 92.0 * K.S, (REC_TOP + 20.0) * K.S],
                       **K.hold(frame, 28.0, (HG_Y0 + 50.0, HG_Y1 - 30.0), 25.0, -3.0, tf, (-47.0, -24.0))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "famas", dims, mag=("famas_mag", mag))
