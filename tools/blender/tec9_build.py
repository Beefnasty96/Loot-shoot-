"""Builds the Intratec TEC-9 (9x19mm): the steel tube receiver with the ventilated
shroud on its front (three rows of holes), the threaded muzzle, the round cocking knob on
the left, the moulded polymer frame with the magazine housing ahead of the thin trigger
guard and the checkered grip at the back, the sights at each end and the long 32-round
magazine. No stock.

Traced from the owner's left-side photo (2389.jpg, 255 px, the muzzle on the left):
P(x, y) = ((102 - x) * 1.326, (24 - y) * 1.326) mm, the bore at photo y 24. The scale
makes it Intratec's 317 mm (12.5 in) with the 5 in barrel. Details from 2390 and 2391.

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
SCALE, X0, Y0 = 1.326, 102.0, 24.0


def P(x, y):
    return ((X0 - x) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (X0 - x) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(6.0)                 # 127
REAR_Y = PY(245.0)
TUBE_R = 18.5
SIGHT_Z = PZ(4.5)
FRONT_Y, NOTCH_Y = PY(27.0), PY(226.0)
BOLT_TRAVEL = 55.0


def build():
    m = K.mats()
    park, dark, poly_m, steel = m["parked"], m["dark"], m["polymer"], m["gunmetal"]

    # ---------------- receiver tube and the shroud with its three rows of holes.
    tube = K.cyl("Tube", TUBE_R, PY(236), PY(80), park, verts=20)
    K.cut(tube, K.box("Port", 6.0, TUBE_R + 2.0, PY(150), PY(112), PZ(26), PZ(12), dark))
    K.cut(tube, K.box("KnobSlot", -TUBE_R - 2.0, -TUBE_R + 4.0, PY(178), PY(124), PZ(18), PZ(13), dark))
    shroud = K.tube("Shroud", TUBE_R, TUBE_R - 2.4, PY(80), PY(20), park, seg=20)
    for row, (ang, xs) in enumerate(((0.0, (27, 41, 55, 69)), (52.0, (34, 48, 62, 76)), (-52.0, (34, 48, 62, 76)))):
        for k, x in enumerate(xs):
            h = K.pin_x("ShroudHole%d_%d" % (row, k), PY(x), 0.0, 5.2, -TUBE_R - 3.0, TUBE_R + 3.0, dark, verts=10)
            h.rotation_euler = (0.0, math.radians(ang), 0.0)
            bpy.context.view_layer.update()
            K.cut(shroud, h)
    cap = K.cyl("ShroudCap", TUBE_R, PY(22), PY(20), park, verts=20)
    top = K.slab("TopCover", poly([(170, 8), (232, 8), (232, 12), (170, 12)]), 9.0, park, bev=0.6)
    fs = K.slab("FrontSight", poly([(23, 11), (25, 4.5), (29, 4.5), (31, 11)]), 1.4, park, bev=0.0)
    rs = K.notch_sight("RearSight", NOTCH_Y, PZ(9.0), SIGHT_Z, park, hw=6.0, notch=1.7, notch_d=2.6, depth=3.0)
    loop = K.guard(K.smooth_path(poly([(21, 9), (22, 3), (28, 0.5), (34, 3), (36, 9)]), 2), 3.0, steel, thick=1.3, name="SlingLoop")
    rear_cap = K.cyl("RearCap", 9.0, PY(247), PY(240), steel, z=PZ(29.0), verts=14)
    receiver = K.join([tube, shroud, cap, top, fs, rs, loop, rear_cap], "Receiver")

    barrel = K.barrel("BarrelTube", [(0.0, PY(20), 8.0), (PY(20), MUZZLE_Y, 7.4)], steel, dark, 4.6)
    threads = [K.cyl("Thread%d" % i, 8.2, PY(19.0 - i * 3.0), PY(17.5 - i * 3.0), steel, verts=12) for i in range(4)]
    barrel = K.join([barrel] + threads, "Barrel")

    # ---------------- bolt in the port, its round knob out of the left side.
    bolt = K.cyl("BoltBody", TUBE_R - 2.8, PY(152), PY(110), steel, verts=14)
    # The cocking handle comes out of the slot on the left, angled up: a stem and a ringed knob.
    KNOB_UP = 36.0
    parts = [K.cyl_x("KnobStem", 3.6, -TUBE_R - 8.0, -TUBE_R + 5.0, PY(126.5), 0.0, steel, seg=10),
             K.cyl_x("BoltKnob", 7.0, -TUBE_R - 21.0, -TUBE_R - 6.0, PY(126.5), 0.0, poly_m, seg=14)]
    parts += [K.cyl_x("KnobRing%d" % i, 7.6, -TUBE_R - 9.5 - i * 4.0, -TUBE_R - 8.0 - i * 4.0, PY(126.5), 0.0, poly_m, seg=14) for i in range(3)]
    knob = K.join(parts, "Knob")
    knob.rotation_euler = (0.0, math.radians(KNOB_UP), 0.0)
    bpy.context.view_layer.update()
    bpy.ops.object.select_all(action="DESELECT")
    knob.select_set(True)
    bpy.context.view_layer.objects.active = knob
    bpy.ops.object.transform_apply(location=False, rotation=True, scale=False)
    bolt = K.join([bolt, knob], "Bolt")

    # ---------------- polymer frame: one moulding under the tube, the magazine housing, guard bar, grip.
    body = K.slab("FrameBody", poly([(88, 30), (236, 30), (241.5, 24), (241.5, 37), (237, 43.5), (226, 48), (222, 50), (88, 50)]), 15.0, poly_m, bev=1.5)
    back = K.slab("FrameBack", poly([(226, 8), (236, 8), (240, 12), (243, 20), (243, 38), (238, 44.5), (226, 47)]), 16.5, poly_m, bev=2.5, seg=2)
    well = K.slab("MagHousing", poly([(93, 50), (145, 50), (145, 80), (149, 80), (149, 85), (103, 85), (103, 80), (106, 80), (106, 63)]), 13.5, poly_m, bev=1.0)
    gp = [(173, 50), (173, 50), (225, 50), (225, 50), (220.5, 58), (223, 68), (231, 82), (239.5, 100), (244.5, 116), (245, 122), (245, 122), (202, 127), (202, 127),
          (198.5, 112), (192.5, 95), (186.5, 75), (181, 62)]
    grip = K.soft("Grip", K.curve(poly(gp), 3), 15.0, poly_m, rx=6.5, rz=2.5, seg=3, keep=lambda p, q: False)
    checker = [K.slab("Checker%d" % sx, K.curve(poly([(200, 81), (200, 81), (216, 78), (223, 84), (231, 101), (235, 115), (235, 115), (212, 120), (212, 120), (205, 100)]), 2),
                      0.5, dark, bev=0.0, x=sx * 15.1) for sx in (-1, 1)]
    checker += [K.pin_x("GripLogo%d" % sx, PY(203), PZ(61), 5.5, min(sx * 14.4, sx * 15.5), max(sx * 14.4, sx * 15.5), park, 12) for sx in (-1, 1)]
    bar = K.slab("GuardBar", poly([(144, 71.5), (190, 71.5), (191, 75.5), (144, 75.5)]), 4.5, poly_m, bev=0.8)
    pins = [K.pin_x("FramePin%d" % i, PY(x), PZ(y), 2.4, -15.4, 15.4, steel) for i, (x, y) in enumerate([(95, 44), (230, 38), (143, 86)])]
    frame = K.join([body, back, well, grip, bar] + checker + pins, "Frame")
    trig = K.slab("Trigger", K.curve(poly([(163, 50), (163, 50), (169.5, 50), (169.5, 50), (169, 58), (165.5, 64.5), (157.5, 69.5), (156, 67.5), (156, 67.5), (162, 62), (164, 56)]), 3), 3.0, steel, bev=0.5)
    K.pivot(trig, (0.0, PY(166.0), PZ(50.0)))

    mag = K.box_mag("Magazine", (PY(110.0), PZ(40.0)), PZ(40.0) - PZ(204.0), 24.0 * SCALE, 10.5, steel, park, ribs=1, plate=3.5)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (TUBE_R + 6.0, PY(131.0), PZ(19.0)))
    tf = P(160.0, 62.0)
    strap = P(177.0, 56.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=5.0, bolt_travel_mm=BOLT_TRAVEL,
                       knob=[-(TUBE_R + 13.0) * math.cos(math.radians(36.0)) * K.S, PY(126.5) * K.S, (TUBE_R + 13.0) * math.sin(math.radians(36.0)) * K.S],
                       **K.hold({"front_top": [strap[0], strap[1] + 20.0], "angle": 20.0, "depth": 44.0}, 28.0,
                                (PY(134.0), PY(110.0)), 20.0, PZ(60.0), tf, (PY(122.0), PZ(40.0))),
                       vfg={"y": PY(122.0), "z_top": PZ(88.0), "len": 110.0, "r": 15.0, "rake": 0.0}), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "tec9", dims, mag=("tec9_mag", mag))
