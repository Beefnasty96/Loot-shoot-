"""Builds the IMI Uzi (9x19mm, open bolt): the long stamped receiver with its ribbed
sides and the cocking knob in the slot on top, the barrel and its big retaining nut, the
ribbed plastic handguard, the pistol grip with the grip safety (the magazine goes up
through it), the sights between their ears, the 32-round magazine and the folding steel
stock (folded under the receiver, and out).

IMI's figures: 470 mm with the stock folded, 650 mm with it out, 260 mm (10.2 in)
barrel, 3.5 kg empty, 600 rounds a minute.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/uzi_build.py <dir>
Writes <dir>/uzi.glb, uzi_mag.glb and uzi_dims.json.

Game nodes: Receiver (with the sights), Barrel, Bolt (shown in the ejection port, with
the cocking knob), Handguard, Grip, Trigger, Selector, Magazine, StockFolded, StockOut.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 260.0
REC_Y0, REC_Y1 = -205.0, 160.0
REC_Z0, REC_Z1 = -22.0, 30.0
HW = 20.0
SIGHT_Z = 44.0
FRONT_Y, PEEP_Y = 138.0, -171.0        # 309 mm apart
GRIP_RAKE = 7.0
BOLT_TRAVEL = 70.0


def build():
    m = K.mats()
    park, dark, poly, steel = m["parked"], m["dark"], m["polymer"], m["gunmetal"]

    # ---------------- receiver: a pressed box, three ribs down each side, the top cover.
    rec = K.block("RecBody", -HW, HW, REC_Y0, REC_Y1, REC_Z0, REC_Z1 - 3.0, park, bev=1.5)
    cover = K.block("TopCover", -HW + 1.0, HW - 1.0, REC_Y0 + 8.0, REC_Y1 - 30.0, REC_Z1 - 4.0, REC_Z1, park, bev=1.0)
    K.cut(cover, K.box("KnobSlot", -3.0, 3.0, -60.0, 60.0, REC_Z1 - 2.0, REC_Z1 + 1.0, dark))
    ribs = [K.block("Rib%d_%d" % (sx, k), sx * HW - 0.3 * sx, sx * (HW + 1.6), REC_Y0 + 20.0, 20.0, 4.0 + k * 8.0, 8.0 + k * 8.0, park, bev=0.6)
            for sx in (-1, 1) for k in range(3)]
    K.cut(rec, K.box("Port", HW - 3.0, HW + 1.0, -32.0, 14.0, 2.0, 22.0, dark))
    backplate = K.block("BackPlate", -HW - 0.6, HW + 0.6, REC_Y0 - 3.0, REC_Y0 + 2.0, REC_Z0 - 1.0, REC_Z1 - 2.0, park, bev=0.8)
    trunnion = K.block("Trunnion", -HW - 0.8, HW + 0.8, REC_Y1 - 26.0, REC_Y1, REC_Z0, REC_Z1 - 14.0, park, bev=1.0)
    # Sights: a post and a flip aperture, each between two ears.
    fs = K.post_sight("FrontSight", FRONT_Y, REC_Z1 - 4.0, SIGHT_Z, park, hw=1.1, depth=3.0, ears=8.0, ear_h=SIGHT_Z + 4.0)
    rs_ears = K.post_sight("RearEars", PEEP_Y, REC_Z1 - 4.0, REC_Z1 - 2.0, park, hw=0.5, depth=4.0, ears=9.0, ear_h=SIGHT_Z + 5.0)
    peep = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, park, r_in=1.6, r_out=4.6, base_z=REC_Z1 - 4.0, hw=3.0, depth=2.4)
    sling = K.tube("SlingLoop", 6.5, 4.5, REC_Y1 - 44.0, REC_Y1 - 41.0, steel, z=REC_Z1 - 22.0, x=-HW - 5.0, seg=10)
    receiver = K.join([rec, cover, backplate, trunnion, fs, rs_ears, peep, sling] + ribs, "Receiver")

    # ---------------- barrel and its nut.
    nut = K.hex_y("BarrelNut", 17.0, REC_Y1, REC_Y1 + 17.0, park, n=12)
    barrel = K.barrel("BarrelTube", [(REC_Y1 - 6.0, REC_Y1 + 22.0, 10.5), (REC_Y1 + 22.0, MUZZLE_Y, 8.0)], steel, dark, 4.6)
    barrel = K.join([barrel, nut], "Barrel")

    # ---------------- bolt (seen through the port) and the cocking knob that rides the top slot.
    bolt = K.block("BoltBody", -HW + 3.5, HW - 1.6, -34.0, 14.0, 1.0, 23.0, m["bright"], bev=0.6)
    knob = K.block("Knob", -9.0, 9.0, 22.0, 38.0, REC_Z1, REC_Z1 + 10.0, poly, bev=1.6)
    K.cut(knob, K.box("KnobNotch", -2.6, 2.6, 20.0, 40.0, REC_Z1 + 3.0, REC_Z1 + 11.0, dark))   # the sight line runs through it
    stem = K.box("KnobStem", -2.4, 2.4, 26.0, 34.0, REC_Z1 - 4.0, REC_Z1 + 1.0, steel)
    bolt = K.join([bolt, knob, stem], "Bolt")

    # ---------------- handguard: two ribbed plastic halves under the front of the receiver.
    hg = K.soft("HandguardBody", [(40.0, REC_Z0 - 12.0), (132.0, REC_Z0 - 12.0), (136.0, REC_Z0 - 6.0), (136.0, 2.0), (36.0, 2.0), (36.0, REC_Z0 - 6.0)],
                HW + 3.0, poly, rx=4.0, rz=3.0)
    grooves = [K.box("HgGroove%d_%d" % (sx, k), sx * (HW + 2.4), sx * (HW + 3.3), 44.0 + k * 11.0, 46.5 + k * 11.0, REC_Z0 - 9.0, -1.0, dark)
               for sx in (-1, 1) for k in range(8)]
    handguard = K.join([hg] + grooves, "Handguard")

    # ---------------- grip frame: guard, grip with its safety, the magazine catch.
    front_top = (-6.0, REC_Z0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 102.0, 44.0, 15.5, poly, rx=5.0, rz=3.5)
    safety = K.slab("GripSafety", [(-53.0, REC_Z0 - 22.0), (-49.0, REC_Z0 - 20.0), (-56.0, REC_Z0 - 78.0), (-61.0, REC_Z0 - 78.0)], 5.0, park, bev=0.8)
    housing = K.block("TriggerHousing", -13.0, 13.0, -58.0, 44.0, REC_Z0 - 9.0, REC_Z0 + 1.0, park, bev=0.8)
    guard = K.guard([(40.0, REC_Z0 - 8.0), (38.0, REC_Z0 - 34.0), (30.0, REC_Z0 - 40.0), (2.0, REC_Z0 - 40.0), (-7.0, REC_Z0 - 30.0)], 5.5, park, thick=2.8)
    catch = K.block("MagCatch", -17.5, -15.0, -22.0, -10.0, REC_Z0 - 100.0, REC_Z0 - 88.0, park, bev=0.6)
    grip = K.join([grip, safety, housing, guard, catch], "Grip")
    trig = K.trigger((16.0, REC_Z0 - 9.0), park, length=22.0, hw=3.2)
    sel = K.block("Selector", -HW - 3.2, -HW + 0.2, -30.0, -14.0, REC_Z0 - 8.0, REC_Z0 - 2.0, poly, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (-HW - 1.0, -22.0, REC_Z0 - 5.0))

    # ---------------- magazine: 32 rounds, straight, up through the grip.
    mag = K.box_mag("Magazine", (-10.0, REC_Z0 + 8.0), 236.0, 33.0, 10.5, steel, park, rake_deg=-GRIP_RAKE, ribs=1, plate=3.5)

    # ---------------- stock: steel strap arms, folded under the receiver and swung out.
    def stock(name, path, plate_at, plate_up):
        arms = [K.flat(K.sweep("%sArm%d" % (name, sx), [(y, z) for y, z in path], 3.0, 9.0, park)) for sx in (-1, 1)]
        for sx, ob in zip((-1, 1), arms):
            for v in ob.data.vertices:
                v.co.x += sx * 13.0 * K.S
        (py, pz) = plate_at
        butt = K.block(name + "Butt", -15.0, 15.0, py - 4.0, py + 4.0, pz, pz + plate_up, park, bev=1.5)
        hinge = K.pin_x(name + "Hinge", path[0][0], path[0][1], 5.0, -16.5, 16.5, park)
        return K.join(arms + [butt, hinge], name)
    hinge = (REC_Y0 + 6.0, REC_Z0 - 4.0)
    folded = stock("StockFolded", [hinge, (-120.0, REC_Z0 - 14.0), (-70.0, REC_Z0 - 14.0), (-130.0, REC_Z0 - 22.0), (-196.0, REC_Z0 - 22.0)],
                   (-200.0, REC_Z0 - 30.0), 24.0)
    out = stock("StockOut", [hinge, (-250.0, REC_Z0 - 8.0), (-300.0, -4.0), (MUZZLE_Y - 650.0 + 6.0, -4.0)], (MUZZLE_Y - 650.0 + 4.0, -62.0), 86.0)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, -8.0, 12.0))
    tf = (21.0, REC_Z0 - 22.0)
    return K.base_dims(MUZZLE_Y, REC_Y0 - 5.0, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=10.2, length_out_mm=650.0,
                       bolt_travel_mm=BOLT_TRAVEL, knob=[0.0, 30.0 * K.S, (REC_Z1 + 5.0) * K.S],
                       **K.hold(frame, 31.0, (60.0, 128.0), 22.0, REC_Z0 + 7.0, tf, (-26.0, REC_Z0 + 8.0))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "uzi", dims, mag=("uzi_mag", mag))
