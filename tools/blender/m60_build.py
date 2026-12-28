"""Builds the M60 machine gun (7.62 NATO, belt-fed, open bolt): the stamped receiver,
the feed cover and tray with the belt lying in it, the 100-round bandolier hanging on
the left, the heavy barrel with its gas cylinder, front sight and slotted flash hider,
the bipod folded back, the ribbed forearm, the pistol grip and trigger housing, the
cocking handle on the right, the folding leaf rear sight and the stock with its
shoulder rest.

The Army's figures: 43.5 in (1,105 mm) overall, 22 in (560 mm) barrel, 23 lb (10.5 kg),
about 550 rounds a minute.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/m60_build.py <dir>
Writes <dir>/m60.glb, m60_belt.glb and m60_dims.json.

Game nodes: Receiver (cover, sights, stock), Barrel (gas cylinder, bipod, front sight),
Bolt (with the cocking handle), Handguard, Grip, Trigger, Magazine (the bandolier and
the belt). Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 560.0
BUTT_Y = MUZZLE_Y - 1105.0         # -545
REC_Y0, REC_Y1 = -292.0, 44.0
REC_Z0, REC_Z1 = -32.0, 22.0
HW = 22.0
GAS_Z = -27.0
SIGHT_Z = 50.0
FRONT_Y, LEAF_Y = 506.0, -128.0
GRIP_RAKE = 15.0
BOLT_TRAVEL = 120.0


def build():
    m = K.mats()
    park, dark, poly, steel, rubber = m["parked"], m["dark"], m["polymer"], m["gunmetal"], m["rubber"]
    canvas = K.material("Canvas", (0.16, 0.17, 0.09), rough=0.95, metal=0.0)

    # ---------------- receiver, feed cover, rear sight, stock.
    rec = K.block("RecBody", -HW, HW, REC_Y0, REC_Y1, REC_Z0, REC_Z1, park, bev=1.8)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 1.0, -70.0, -6.0, -22.0, -4.0, dark))
    K.cut(rec, K.box("HandleSlot", HW - 2.0, HW + 1.0, -200.0, -76.0, -14.0, -8.0, dark))
    cover = K.slab("FeedCover", [(-116.0, REC_Z1), (34.0, REC_Z1), (34.0, REC_Z1 + 12.0), (20.0, REC_Z1 + 18.0), (-100.0, REC_Z1 + 18.0), (-116.0, REC_Z1 + 8.0)],
                   HW + 3.0, park, bev=2.5)
    tray = K.block("FeedTray", -HW - 12.0, HW + 4.0, -52.0, -2.0, REC_Z1 - 3.0, REC_Z1 + 1.0, park, bev=0.6)
    latch = K.block("CoverLatch", -HW - 4.5, HW + 4.5, -118.0, -106.0, REC_Z1 + 1.0, REC_Z1 + 8.0, park, bev=1.2)
    leaf = K.notch_sight("RearSight", LEAF_Y, REC_Z1, SIGHT_Z, park, hw=6.0, notch=1.5, notch_d=2.6, depth=2.4)
    leaf_base = K.block("LeafBase", -9.0, 9.0, LEAF_Y - 8.0, LEAF_Y + 26.0, REC_Z1, REC_Z1 + 4.0, park, bev=0.8)
    stock = K.soft("Stock", [(BUTT_Y + 8.0, -84.0), (-420.0, -84.0), (REC_Y0, REC_Z0 - 6.0), (REC_Y0, REC_Z1 + 2.0), (BUTT_Y + 8.0, REC_Z1 + 4.0)], HW + 1.0, rubber,
                   rx=9.0, rz=7.0, keep=K.vertical)
    plate = K.block("ButtPlate", -HW, HW, BUTT_Y, BUTT_Y + 10.0, -86.0, REC_Z1 + 6.0, park, bev=2.0)
    rest = K.flat(K.sweep("ShoulderRest", [(BUTT_Y + 6.0, REC_Z1 + 6.0), (BUTT_Y + 70.0, REC_Z1 + 9.0)], 30.0, 3.0, park))
    trunnion = K.block("Trunnion", -HW - 1.0, HW + 1.0, REC_Y1 - 22.0, REC_Y1 + 6.0, REC_Z0 - 2.0, REC_Z1 - 2.0, park, bev=1.5)
    receiver = K.join([rec, cover, tray, latch, leaf, leaf_base, stock, plate, rest, trunnion], "Receiver")

    # ---------------- barrel, gas cylinder, front sight, flash hider, bipod (folded back).
    tube = K.barrel("BarrelTube", [(REC_Y1, 120.0, 15.0), (120.0, 500.0, 12.0), (500.0, MUZZLE_Y - 50.0, 10.0)], steel, dark, 4.0)
    hider = K.hex_y("FlashHider", 12.5, MUZZLE_Y - 52.0, MUZZLE_Y, steel, n=10)
    K.cut(hider, K.cyl("HiderBore", 6.0, MUZZLE_Y - 40.0, MUZZLE_Y + 1.0, dark, verts=8))
    K.slots_x(hider, [(MUZZLE_Y - 40.0, MUZZLE_Y - 8.0, -2.2, 2.2)], 20.0, dark)
    gas = K.cyl("GasCylinder", 11.5, 150.0, 404.0, park, z=GAS_Z, verts=14)
    gas_plug = K.hex_y("GasPlug", 10.0, 404.0, 418.0, park, z=GAS_Z, n=6)
    gas_block = K.slab("GasBlock", [(372.0, GAS_Z - 12.0), (402.0, GAS_Z - 12.0), (402.0, 13.0), (372.0, 13.0)], 13.0, park, bev=2.0)
    fs = K.slab("FrontSight", [(FRONT_Y - 14.0, 8.0), (FRONT_Y + 8.0, 8.0), (FRONT_Y + 3.0, SIGHT_Z), (FRONT_Y - 1.0, SIGHT_Z)], 1.6, park, bev=0.0)
    fs_base = K.block("FrontBase", -8.0, 8.0, FRONT_Y - 16.0, FRONT_Y + 10.0, -12.0, 14.0, park, bev=1.5)
    handle = K.flat(K.sweep("CarryHandle", [(122.0, 14.0), (128.0, 40.0), (178.0, 40.0), (184.0, 20.0)], 12.0, 6.0, park))
    legs = []
    for sx in (-1, 1):
        legs.append(K.block("BipodLeg%d" % sx, sx * 17.0, sx * 23.0, 176.0, 420.0, GAS_Z - 22.0, GAS_Z - 15.0, park, bev=1.5))
        legs.append(K.block("BipodFoot%d" % sx, sx * 14.0, sx * 26.0, 166.0, 180.0, GAS_Z - 26.0, GAS_Z - 12.0, park, bev=1.5))
    yoke = K.block("BipodYoke", -24.0, 24.0, 420.0, 436.0, GAS_Z - 24.0, 14.0, park, bev=2.0)
    barrel = K.join([tube, hider, gas, gas_plug, gas_block, fs_base, fs, handle, yoke] + legs, "Barrel")

    bolt = K.block("BoltBody", -HW + 5.0, HW - 2.2, -72.0, -4.0, -23.0, -3.0, m["bright"], bev=0.5)
    knob = K.block("CockingHandle", HW - 1.0, HW + 16.0, -90.0, -78.0, -16.0, -6.0, park, bev=1.5)
    bolt = K.join([bolt, knob], "Bolt")

    # ---------------- forearm: ribbed, over the back of the gas cylinder.
    hg = K.soft("HandguardBody", [(REC_Y1 + 8.0, GAS_Z - 24.0), (214.0, GAS_Z - 22.0), (232.0, GAS_Z - 10.0), (232.0, -6.0), (REC_Y1 + 8.0, -6.0)], 25.0, poly,
                rx=10.0, rz=8.0, keep=K.vertical)
    ribs = [K.block("HgRib%d_%d" % (sx, k), sx * 24.4, sx * 26.2, REC_Y1 + 22.0 + k * 20.0, REC_Y1 + 32.0 + k * 20.0, GAS_Z - 16.0, -10.0, poly, bev=0.8)
            for sx in (-1, 1) for k in range(8)]
    handguard = K.join([hg] + ribs, "Handguard")

    front_top = (-128.0, REC_Z0 - 12.0)
    grip, frame = K.grip("GripBody", front_top, GRIP_RAKE, 96.0, 44.0, 15.0, poly, rx=6.0, rz=4.5, heel=3.0)
    housing = K.slab("TriggerHousing", [(-196.0, REC_Z0), (-60.0, REC_Z0), (-70.0, REC_Z0 - 13.0), (-190.0, REC_Z0 - 13.0)], 12.0, park, bev=1.5)
    guard = K.guard([(-74.0, REC_Z0 - 12.0), (-76.0, REC_Z0 - 38.0), (-86.0, REC_Z0 - 44.0), (-122.0, REC_Z0 - 44.0), (-132.0, REC_Z0 - 34.0)], 5.5, park, thick=3.2)
    grip = K.join([grip, housing, guard], "Grip")
    trig = K.trigger((-102.0, REC_Z0 - 12.0), park, length=22.0, hw=3.4)

    # ---------------- the bandolier on the left and the belt up into the tray.
    bx0, bx1 = -HW - 64.0, -HW - 8.0
    bag = K.soft("Bandolier", [(-96.0, -128.0), (-6.0, -128.0), (-6.0, -14.0), (-96.0, -14.0)], (bx1 - bx0) / 2.0, canvas, rx=7.0, rz=5.0, x=(bx0 + bx1) / 2.0)
    hanger = K.block("BagHanger", bx0 + 10.0, -HW + 2.0, -70.0, -30.0, -16.0, -8.0, park, bev=1.0)
    belt = []
    for k in range(9):
        x = -HW - 30.0 + k * 7.0
        z = REC_Z1 + 3.0 if k >= 4 else REC_Z1 + 3.0 - (4 - k) * (4 - k) * 2.6
        belt.append(K.cartridge("BeltRound%d" % k, 6.0, 51.0, 20.0, m["brass"], m["copper"], x=x, z=z, y0=-52.0, neck=(38.0, 4.3), verts=8))
        belt.append(K.block("Link%d" % k, x - 3.4, x + 3.4, -36.0, -20.0, z + 3.0, z + 6.6, m["black"], bev=0.5))
    mag = K.join([bag, hanger] + belt, "Magazine")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, LEAF_Y, SIGHT_Z), (HW + 6.0, -36.0, -14.0))
    tf = (-97.0, REC_Z0 - 28.0)
    return K.base_dims(MUZZLE_Y, BUTT_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, LEAF_Y, SIGHT_Z), barrel_in=22.0, bolt_travel_mm=BOLT_TRAVEL,
                       knob=[(HW + 8.0) * K.S, -84.0 * K.S, -11.0 * K.S],
                       **K.hold(frame, 30.0, (REC_Y1 + 40.0, 200.0), 24.0, GAS_Z - 1.0, tf, (bx0 + 28.0, -14.0))), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "m60", dims, mag=("m60_belt", mag))
