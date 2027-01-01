"""Builds the Franchi SPAS-12 (12 gauge, pump or gas-operated at the flick of a button
under the forend): the alloy receiver with the stock's hinge at its back, the slotted heat
shield over the barrel, the magazine tube and its cap, the ribbed forend with the swell
under its front, the pistol grip, the blade front sight and the folding stock: one wide
pressed arm with a row of holes and the butt plate with its hook (folded over the top, and
out).

Traced from the owner's right-side photo (2373.jpg, stock folded, the muzzle on the
right): P(x, y) = ((x - 192) * 1.577, (248 - y) * 1.577) mm, the bore at photo y 248. The
scale makes it Franchi's 820 mm folded with the 21.5 in barrel. The picture is of a
shorter-barrelled gun stretched to that, so the stock arm (330 mm) is a compromise: a
little shorter than drawn when folded, and about 1,090 mm overall when out.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech at
Y = 0. Run: python3 -I tools/blender/spas12_build.py <dir>
Writes <dir>/spas12.glb and spas12_dims.json.

Game nodes: Receiver (with the rear sight), Barrel (heat shield, tube, front sight), Bolt
(in the ejection port), Forend (it slides back 90 mm), Grip, Trigger, Selector,
StockFolded, StockOut. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 1.577, 192.0, 248.0


def P(x, y):
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(538.0)               # 546
REAR_Y = MUZZLE_Y - 820.0
ARM = 330.0                        # the stock arm, hinge to butt
ARM_DROP = 32.0                    # degrees it slopes down when out
HW = 19.0
TUBE_Z, TUBE_R = PZ(270.0), 12.5
SIGHT_Z = PZ(229.0)
FRONT_Y, PEEP_Y = PY(493.0), PY(120.0)
TRAVEL = 90.0
GRIP_RAKE = 24.0


def build():
    m = K.mats()
    ano, dark, poly_m, park, steel = m["anodized"], m["dark"], m["polymer"], m["parked"], m["gunmetal"]

    # ---------------- receiver, with the lower block ahead of it that the forend runs back to.
    rec = K.slab("RecBody", poly([(30, 252), (40, 243), (60, 240), (197, 240), (197, 286), (82, 286), (60, 276), (34, 264)]), HW, ano, bev=2.0)
    K.cut(rec, K.box("Port", HW - 4.0, HW + 1.0, PY(133), PY(181), PZ(263), PZ(246), dark))
    K.cut(rec, K.box("LoadingPort", -11.0, 11.0, PY(110), PY(185), PZ(288), PZ(282), dark))
    block_f = K.slab("FrontBlock", poly([(197, 240), (252, 240), (252, 288), (197, 288)]), HW + 1.0, park, bev=1.2)
    K.slots_x(block_f, [(PY(205), PY(245), PZ(268), PZ(264)), (PY(205), PY(245), PZ(277), PZ(273))], HW + 2.0, dark)
    K.slots_x(block_f, [(PY(206 + k * 26.5), PY(226 + k * 26.5), PZ(250.5), PZ(246.5)) for k in range(0, 2)], 22.0, dark)
    lower = K.slab("TriggerPlate", poly([(80, 276), (165, 276), (165, 291), (112, 291), (82, 287)]), 10.0, park, bev=0.8)
    hinge = K.pin_x("StockHinge", PY(42), PZ(252), 14.0, -HW - 2.0, HW + 2.0, park, 14)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=2.6, r_out=5.6, base_z=PZ(241), hw=4.0, depth=3.0)
    rs_base = K.slab("RearBase", poly([(112, 236), (128, 236), (128, 241), (112, 241)]), 8.0, ano, bev=0.6)
    pins = [K.pin_x("RecPin%d" % i, PY(x), PZ(y), 2.4, -HW - 0.5, HW + 0.5, steel) for i, (x, y) in enumerate([(73, 277), (107, 277), (186, 277)])]
    receiver = K.join([rec, block_f, lower, hinge, rs, rs_base] + pins, "Receiver")

    # ---------------- barrel, the slotted heat shield, magazine tube.
    tube_b = K.barrel("BarrelTube", [(PY(195), PY(500), 11.5), (PY(500), MUZZLE_Y, 15.5)], steel, dark, 9.2)
    mag_tube = K.cyl("MagTube", TUBE_R, PY(195), PY(532), ano, z=TUBE_Z, verts=16)
    caps = [K.cyl("TubeNut%d" % i, TUBE_R + 2.8, PY(xa), PY(xb), park, z=TUBE_Z, verts=16) for i, (xa, xb) in enumerate([(430, 440), (444, 460)])]
    shield = K.slab("HeatShield", poly([(252, 240), (416, 240), (422, 246), (422, 258), (252, 258)]), 17.5, park, bev=1.5)
    K.cut(shield, K.cyl("ShieldBore", 12.5, PY(250), PY(424), dark, verts=14))
    K.slots_x(shield, [(PY(206 + k * 26.5), PY(226 + k * 26.5), PZ(250.5), PZ(246.5)) for k in range(2, 8)], 21.0, dark)
    fs = K.slab("FrontSight", poly([(485, 240), (488, 229), (498, 229), (501, 240)]), 2.0, park, bev=0.0)
    barrel = K.join([tube_b, mag_tube, shield, fs] + caps, "Barrel")

    bolt = K.block("Bolt", -HW + 5.0, HW - 2.2, PY(131), PY(183), PZ(264), PZ(245), m["bright"], bev=0.5)

    # ---------------- forend: ribbed, with the swell under its front.
    fe_pts = [(252, 258), (400, 256), (428, 268), (428, 290), (400, 297), (350, 297), (335, 289), (252, 289)]
    fe = K.soft("ForendBody", poly(fe_pts), 25.0, poly_m, rx=10.0, rz=8.0, keep=K.vertical)
    ribs = [K.block("ForendRib%d_%d" % (sx, k), sx * 24.4, sx * 26.0, PY(262 + k * 10.0), PY(267 + k * 10.0), PZ(284), PZ(262), poly_m, bev=0.8)
            for sx in (-1, 1) for k in range(16)]
    button = K.block("ModeButton", -6.0, 6.0, PY(262), PY(274), PZ(292), PZ(288), park, bev=0.8)
    forend = K.join([fe, button] + ribs, "Forend")

    # ---------------- grip (with its finger groove), guard, trigger, safety.
    g = [(60, 274), (86, 288), (72, 306), (66, 318), (56, 336), (52, 350), (46, 356), (22, 352), (18, 340), (28, 318), (40, 290), (46, 270)]
    grip = K.soft("GripBody", poly(g), 15.5, poly_m, rx=5.0, rz=2.5, keep=lambda p, q: False)
    guard = K.guard(K.smooth_path(poly([(112, 289), (110, 302), (100, 309), (90, 307), (82, 296)]), 2), 5.5, ano, thick=2.8)
    grip = K.join([grip, guard], "Grip")
    trig = K.slab("Trigger", poly([(93, 288), (99, 288), (97, 296), (99, 303), (96, 304), (92, 297)]), 3.2, park, bev=0.6)
    K.pivot(trig, (0.0, PY(96.0), PZ(288.0)))
    sel = K.block("Selector", -HW - 2.4, -HW + 0.2, PY(118), PY(128), PZ(283), PZ(277), park, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (-HW - 1.0, PY(123.0), PZ(280.0)))

    # ---------------- stock: the wide arm with its holes, the butt plate and hook.
    hy, hz = PY(42.0), PZ(252.0)
    L = ARM
    BUTT_OUT = hy - L * math.cos(math.radians(ARM_DROP)) - 4.0

    def arm(name, ang_deg):
        """The stock about its hinge: ang 0 lies forward along the gun, 180 points back."""
        a = math.radians(ang_deg)
        ca, sa = math.cos(a), math.sin(a)

        def T(u, v):                                   # u along the arm, v across it (up when folded)
            return (hy + u * ca - v * sa, hz + u * sa + v * ca)
        plate = K.slab(name + "Arm", [T(0.0, -9.0), T(40.0, -2.0), T(L * 0.55, 6.0), T(L - 6.0, 6.0), T(L - 6.0, 44.0), T(L * 0.5, 44.0),
                                      T(70.0, 30.0), T(0.0, 9.0)], 3.0, park, bev=1.0, x=0.0)
        for i in range(4):
            u, v = T(L * 0.5 + 10.0 + i * 22.0, 25.0)
            K.cut(plate, K.pin_x("ArmHole%d" % i, u, v, 8.0, -5.0, 5.0, park, 12))
        sides = [K.slab("%sLip%d" % (name, sx), [T(L * 0.5, 40.0), T(L - 6.0, 40.0), T(L - 6.0, 46.0), T(L * 0.5, 46.0)], 2.0, park, bev=0.6, x=sx * 15.0)
                 for sx in (-1, 1)]
        top = K.slab(name + "Top", [T(L * 0.5, 43.0), T(L - 6.0, 43.0), T(L - 6.0, 46.0), T(L * 0.5, 46.0)], 15.0, park, bev=0.6)
        return [plate, top] + sides, T
    obs, T = arm("StockFolded", 6.0)
    fbutt = K.slab("FoldButt", [T(L - 80.0, 44.0), T(L - 4.0, 44.0), T(L - 4.0, 53.0), T(L - 80.0, 53.0)], 17.0, park, bev=1.5)   # butt plate lying flat, hook tucked
    stock_folded = K.join(obs + [fbutt], "StockFolded")
    obs, T = arm("StockOut", 180.0 + ARM_DROP)
    bz = hz - L * math.sin(math.radians(ARM_DROP))
    butt = K.slab("OutButt", [(BUTT_OUT, bz + 60.0), (BUTT_OUT + 9.0, bz + 60.0), (BUTT_OUT + 9.0, bz - 48.0), (BUTT_OUT, bz - 48.0)], 17.0, park, bev=1.5)
    hook = K.flat(K.sweep("OutHook", [(BUTT_OUT + 4.0, bz - 46.0), (BUTT_OUT + 10.0, bz - 66.0), (BUTT_OUT + 34.0, bz - 74.0), (BUTT_OUT + 52.0, bz - 66.0)], 22.0, 4.0, park))
    stock_out = K.join(obs + [butt, hook], "StockOut")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(157.0), PZ(255.0)))
    tf = P(98.0, 298.0)
    dims = K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=21.5, length_out_mm=MUZZLE_Y - BUTT_OUT)
    ft = P(80.0, 296.0)
    dims.update({
        "wrist_front_top": [ft[0] * K.S, ft[1] * K.S], "wrist_angle_deg": GRIP_RAKE, "wrist_depth_m": 0.05,
        "wrist_width_m": 0.031, "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [PY(258) * K.S, PY(424) * K.S],
        "forend_center_z": PZ(272.0) * K.S, "forend_radius_m": 0.027, "forend_travel_m": TRAVEL * K.S, "tube_z_m": TUBE_Z * K.S,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "spas12", dims)
