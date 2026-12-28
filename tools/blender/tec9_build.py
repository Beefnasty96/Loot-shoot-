"""Builds the Intratec TEC-9 (9x19mm): the steel tube receiver with the ventilated
barrel shroud screwed on its front, the bolt's cocking knob on the left, the moulded
polymer frame with its grip at the back and the magazine well ahead of the trigger
guard, the fixed sights and the 32-round magazine. No stock.

Intratec's figures: 12.5 in (317 mm) overall, 5 in (127 mm) barrel, about 3 lb empty.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/tec9_build.py <dir>
Writes <dir>/tec9.glb, tec9_mag.glb and tec9_dims.json.

Game nodes: Receiver (tube, shroud, sights), Barrel, Bolt (with the cocking knob), Frame,
Trigger, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 127.0
REAR_Y = MUZZLE_Y - 317.0          # -190
TUBE_R, SHROUD_R = 17.0, 14.5
SHROUD_Y0, SHROUD_Y1 = 14.0, 116.0
SIGHT_Z = 27.0
FRONT_Y, NOTCH_Y = 4.0, -176.0
GRIP_RAKE = 16.0
BOLT_TRAVEL = 55.0


def build():
    m = K.mats()
    park, dark, poly, steel = m["parked"], m["dark"], m["polymer"], m["gunmetal"]

    # ---------------- receiver tube and the shroud with its rows of holes.
    tube = K.cyl("Tube", TUBE_R, REAR_Y + 4.0, SHROUD_Y0 + 2.0, park, verts=20)
    cap = K.cyl("EndCap", TUBE_R + 1.0, REAR_Y, REAR_Y + 8.0, park, verts=20)
    K.cut(tube, K.box("Port", 6.0, TUBE_R + 2.0, -44.0, -6.0, -2.0, 12.0, dark))
    K.cut(tube, K.box("KnobSlot", -TUBE_R - 2.0, -TUBE_R + 4.0, -92.0, -22.0, 3.0, 9.0, dark))
    shroud = K.tube("Shroud", SHROUD_R, SHROUD_R - 2.2, SHROUD_Y0, SHROUD_Y1, park, seg=18)
    for row, ang in enumerate((0.0, 60.0, 120.0)):
        for k in range(5):
            y = SHROUD_Y0 + 14.0 + k * 19.0 + (9.5 if row else 0.0)
            if y > SHROUD_Y1 - 8.0:
                continue
            h = K.pin_x("ShroudHole%d_%d" % (row, k), y, 0.0, 4.6, -SHROUD_R - 2.0, SHROUD_R + 2.0, dark, verts=10)
            h.rotation_euler = (0.0, math.radians(ang), 0.0)
            bpy.context.view_layer.update()
            K.cut(shroud, h)
    collar = K.cyl("ShroudCollar", TUBE_R - 1.0, SHROUD_Y0 - 2.0, SHROUD_Y0 + 6.0, park, verts=20)
    fs = K.post_sight("FrontSight", FRONT_Y, TUBE_R - 1.0, SIGHT_Z, park, hw=1.3, depth=4.0, ears=6.0, ear_h=SIGHT_Z + 3.0)
    rs = K.notch_sight("RearSight", NOTCH_Y, TUBE_R - 1.0, SIGHT_Z, park, hw=7.0, notch=1.7, notch_d=3.0, depth=4.0)
    loop = K.tube("SlingLoop", 6.0, 4.0, REAR_Y + 10.0, REAR_Y + 13.0, steel, z=-4.0, x=-TUBE_R - 4.0, seg=10)
    receiver = K.join([tube, cap, shroud, collar, fs, rs, loop], "Receiver")

    barrel = K.barrel("Barrel", [(0.0, SHROUD_Y1 + 2.0, 7.6), (SHROUD_Y1 + 2.0, MUZZLE_Y, 8.4)], steel, dark, 4.6)

    # ---------------- bolt in the port, its knob out of the left side.
    bolt = K.cyl("BoltBody", TUBE_R - 2.6, -46.0, -4.0, m["bright"], verts=14)
    knob = K.cyl_x("BoltKnob", 5.0, -TUBE_R - 14.0, -TUBE_R + 2.0, -30.0, 6.0, poly, seg=10)
    bolt = K.join([bolt, knob], "Bolt")

    # ---------------- polymer frame: one moulding under the tube with the grip and the well.
    a = math.radians(GRIP_RAKE)
    d = (-math.sin(a), -math.cos(a))
    n = (-math.cos(a), math.sin(a))
    ft = (-112.0, -42.0)
    L, D = 82.0, 46.0

    def gp(t, s_):
        return (ft[0] + d[0] * t + n[0] * s_, ft[1] + d[1] * t + n[1] * s_)
    outline = [(REAR_Y + 6.0, -10.0), (10.0, -10.0), (10.0, -34.0), (-12.0, -66.0), (-56.0, -66.0), (-60.0, -42.0), (-104.0, -42.0), ft,
               gp(L, 0.0), gp(L + 2.0, D), gp(40.0, D + 2.0), gp(8.0, D - 2.0), (REAR_Y + 6.0, -30.0)]
    body = K.soft("FrameBody", outline[::-1], 14.0, poly, rx=3.0, rz=2.2)
    guard = K.guard([(-60.0, -44.0), (-62.0, -72.0), (-70.0, -78.0), (-100.0, -78.0), (-110.0, -68.0)], 5.0, poly, thick=3.2)
    catch = K.block("MagCatch", -3.5, 3.5, -64.0, -57.0, -76.0, -62.0, poly, bev=0.8)
    pins = [K.pin_x("FramePin%d" % i, y, z, 2.4, -14.4, 14.4, steel) for i, (y, z) in enumerate([(0.0, -22.0), (-150.0, -20.0)])]
    frame = K.join([body, guard, catch] + pins, "Frame")
    trig = K.trigger((-80.0, -44.0), steel, length=21.0, hw=3.0)

    mag = K.box_mag("Magazine", (-16.0, -14.0), 196.0, 34.0, 10.5, steel, park, rake_deg=0.0, ribs=1, plate=3.5)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (TUBE_R + 6.0, -24.0, 6.0))
    tf = (-75.0, -58.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=5.0, bolt_travel_mm=BOLT_TRAVEL,
                       knob=[-(TUBE_R + 8.0) * K.S, -30.0 * K.S, 6.0 * K.S],
                       **K.hold({"front_top": [ft[0] - d[0] * 20.0, ft[1] - d[1] * 20.0], "angle": GRIP_RAKE, "depth": D}, 28.0,
                                (-52.0, -18.0), 20.0, -40.0, tf, (-33.0, -14.0)),
                       vfg={"y": -33.0, "z_top": -62.0, "len": 110.0, "r": 15.0, "rake": 0.0}), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "tec9", dims, mag=("tec9_mag", mag))
