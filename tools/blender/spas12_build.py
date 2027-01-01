"""Builds the Franchi SPAS-12 (12 gauge, pump or gas-operated at the flick of a button
under the forend): the alloy receiver with the stock's hinge at its back, the slotted heat
shield over the barrel, the magazine tube and its cap, the ribbed forend with the swell
under its front, the pistol grip, the blade front sight and the folding stock: one wide
pressed arm with a row of holes and the butt plate with its hook (folded over the top, and
out).

Traced from the owner's right-side photo (2373.jpg, stock folded, the muzzle on the
right): P(x, y) = ((x - 192) * 1.577, (250.8 - y) * 1.577) mm, the bore at photo y 250.8. The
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
SCALE, X0, Y0 = 1.577, 192.0, 250.8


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
TUBE_Z, TUBE_R = PZ(270.5), 13.0
SIGHT_Z = PZ(230.0)
FRONT_Y, PEEP_Y = PY(498.0), PY(120.0)
TRAVEL = 90.0
GRIP_RAKE = 24.0


def build():
    m = K.mats()
    ano, dark, poly_m, park, steel = m["anodized"], m["dark"], m["polymer"], m["parked"], m["gunmetal"]

    # ---------------- receiver, the trigger plate under it, the slotted block ahead of it.
    rec = K.prism_yz("RecBody", poly([(31, 262), (33, 250), (43, 242), (60, 240), (205, 240), (205, 273), (62, 273), (40, 270)]), -HW, HW, ano)
    K.cut(rec, K.box("Port", HW - 5.0, HW + 2.0, PY(118), PY(190), PZ(263), PZ(250), ano))
    K.bevel(rec, 1.6, 1)
    lower = K.prism_yz("TriggerPlate", poly([(78, 270), (205, 270), (205, 284), (150, 284.5), (86, 288), (78, 282)]), -15.0, 15.0, park)
    K.cut(lower, K.box("LoadingPort", -10.0, 10.0, PY(118), PY(200), PZ(290), PZ(279), dark))
    K.bevel(lower, 0.8, 1)
    latch = K.block("CarrierLatch", -6.0, 6.0, PY(158), PY(176), PZ(292), PZ(283), park, bev=0.8)
    safety = K.block("SafetyLever", 13.0, 17.0, PY(130), PY(146), PZ(291), PZ(285), park, bev=0.8)
    block_f = K.slab("FrontBlock", poly([(205, 240), (262, 240), (262, 287), (205, 287)]), HW + 1.0, park, bev=1.2)
    K.slots_x(block_f, [(PY(215), PY(235), PZ(250), PZ(246.5)), (PY(240), PY(260), PZ(250), PZ(246.5)), (PY(227), PY(246), PZ(270), PZ(266.5)),
                        (PY(215), PY(258), PZ(278), PZ(274)), (PY(227), PY(246), PZ(284.5), PZ(281))], HW + 2.0, dark)
    hinge = K.pin_x("StockHinge", PY(49), PZ(254), 18.0, -HW - 2.0, HW + 2.0, park, 16)
    hinge_in = K.pin_x("HingeBolt", PY(49), PZ(254), 7.0, -HW - 3.0, HW + 3.0, steel, 10)
    rs = K.peep_sight("RearSight", PEEP_Y, SIGHT_Z, ano, r_in=2.6, r_out=5.6, base_z=PZ(241), hw=4.0, depth=3.0)
    rs_base = K.slab("RearBase", poly([(112, 236.5), (128, 236.5), (128, 241), (112, 241)]), 8.0, ano, bev=0.6)
    pins = [K.pin_x("RecPin%d" % i, PY(x), PZ(y), 2.6, -15.6, 15.6, steel) for i, (x, y) in enumerate([(88, 277), (122, 277), (200, 275)])]
    receiver = K.join([rec, lower, latch, safety, block_f, hinge, hinge_in, rs, rs_base] + pins, "Receiver")

    # ---------------- barrel, the slotted heat shield, magazine tube.
    tube_b = K.barrel("BarrelTube", [(PY(195), PY(505), 11.0), (PY(505), MUZZLE_Y, 12.8)], steel, dark, 9.2)
    mag_tube = K.cyl("MagTube", TUBE_R, PY(195), PY(533), ano, z=TUBE_Z, verts=18)
    tube_end = K.cyl("TubeEnd", TUBE_R - 3.0, PY(532), PY(533.3), dark, z=TUBE_Z, verts=14)
    caps = [K.cyl("TubeNut%d" % i, TUBE_R + r, PY(xa), PY(xb), park, z=TUBE_Z, verts=18)
            for i, (xa, xb, r) in enumerate([(430, 436, 2.2), (438, 446, 3.4), (448, 456, 3.4), (458, 463, 2.2)])]
    shield = K.slab("HeatShield", poly([(262, 238), (421, 238), (428, 243), (428, 253.5), (262, 253.5)]), 17.5, park, bev=1.5)
    K.cut(shield, K.cyl("ShieldBore", 12.0, PY(258), PY(432), dark, verts=14))
    K.slots_x(shield, [(PY(270 + k * 26.0), PY(290 + k * 26.0), PZ(249.6), PZ(246.2)) for k in range(6)], 21.0, dark)
    fs = K.slab("FrontSight", poly([(492, 245), (494, 230), (503, 230), (505, 245)]), 2.2, park, bev=0.0)
    fs_base = K.cyl("SightBand", 12.4, PY(490), PY(507), park, verts=16)
    barrel = K.join([tube_b, mag_tube, tube_end, shield, fs, fs_base] + caps, "Barrel")

    bolt = K.block("BoltBody", -HW + 5.0, HW - 3.0, PY(120), PY(188), PZ(262.5), PZ(250.5), steel, bev=0.5)
    handle = K.block("BoltHandle", HW - 4.0, HW + 9.0, PY(177), PY(184), PZ(260.5), PZ(255), park, bev=1.0)
    bolt = K.join([bolt, handle], "Bolt")

    # ---------------- forend: ribbed, with the swell under its front.
    fe_pts = [(264, 253), (264, 253), (425, 253), (437, 263), (437, 263), (438, 289), (438, 289), (420, 294), (400, 296.5), (362, 297), (345, 293.5), (334, 291),
              (334, 291), (264, 291), (264, 291)]
    fe = K.soft("ForendBody", K.curve(poly(fe_pts), 3), 25.0, poly_m, rx=11.0, rz=4.0, seg=4, keep=K.vertical)
    ribs = [K.block("ForendRib%d_%d" % (sx, k), sx * 24.2, sx * 25.8, PY(272 + k * 10.0), PY(277 + k * 10.0), PZ(286), PZ(259), poly_m, bev=0.7)
            for sx in (-1, 1) for k in range(16)]
    button = K.block("ModeButton", -6.0, 6.0, PY(270), PY(282), PZ(294), PZ(290), park, bev=0.8)
    forend = K.join([fe, button] + ribs, "Forend")

    # ---------------- grip (with its finger grooves), guard, trigger.
    g = [(33, 264), (33, 264), (40, 284), (43, 300), (38, 318), (27, 340), (21, 352), (21, 352), (54, 357), (54, 357), (60, 345), (66, 325), (71, 311), (78, 300),
         (84, 288), (84, 288), (62, 270), (62, 270)]
    grip = K.soft("GripBody", K.curve(poly(g), 3), 15.5, poly_m, rx=7.0, rz=2.5, seg=3, keep=lambda p, q: False)
    grooves = [K.slab("GripGroove%d_%d" % (sx, i), poly([(44 - i * 3.6, 316 + i * 8), (63 - i * 2.4, 319 + i * 8), (62.5 - i * 2.4, 321.5 + i * 8), (43.5 - i * 3.6, 318.5 + i * 8)]),
                      0.5, dark, bev=0.0, x=sx * 15.2) for sx in (-1, 1) for i in range(4)]
    guard = K.guard(K.smooth_path(poly([(116, 286), (115.5, 296), (110, 304), (100, 307.5), (92, 304), (86, 293)]), 3), 5.5, ano, thick=2.8)
    grip = K.join([grip, guard] + grooves, "Grip")
    trig = K.slab("Trigger", K.curve(poly([(88, 287), (88, 287), (94, 287), (94, 287), (93.5, 295), (95.5, 301), (93, 302.5), (93, 302.5), (89.5, 296)]), 3), 3.2, park, bev=0.5)
    K.pivot(trig, (0.0, PY(91.0), PZ(287.0)))
    sel = K.block("Selector", -HW - 2.4, -HW + 0.2, PY(118), PY(128), PZ(283), PZ(277), park, bev=0.8)
    sel.name = "Selector"
    K.pivot(sel, (-HW - 1.0, PY(123.0), PZ(280.0)))

    # ---------------- stock: the tapering arm, its flat with four holes, the butt plate.
    # Traced folded (hinge at photo 52, 254; the arm 248 px = 391 mm long there). Swung out
    # the same arm is drawn ARM long, so the gun's length with the stock out stays right.
    hy, hz = PY(49.0), PZ(254.0)
    LF = 251.0 * SCALE
    BUTT_OUT = hy - ARM * math.cos(math.radians(ARM_DROP)) - 4.0
    ARM_PTS = [(0, -9), (51, 2), (101, 14), (109, 20), (251, 20), (251, 45), (111, 44), (101, 42), (51, 26), (11, 14), (-7, 8)]

    def arm(name, ang_deg, L):
        """The stock about its hinge: ang 0 lies forward along the gun, 180 points back."""
        a = math.radians(ang_deg)
        ca, sa = math.cos(a), math.sin(a)
        k = L / LF

        def T(up, vp):                                 # photo px from the hinge: along the arm, across it (up when folded)
            u, v = up * SCALE * k, vp * SCALE
            return (hy + u * ca - v * sa, hz + u * sa + v * ca)
        # Two side plates with a flange over the top and one underneath: the sight line runs
        # down the open channel between them when the stock is folded over the receiver.
        parts = []
        for sx in (-1, 1):
            plate = K.prism_yz("%sArm%d" % (name, sx), [T(*q) for q in ARM_PTS], sx * 11.0 - 1.3, sx * 11.0 + 1.3, park)
            for i in range(4):
                u, v = T(116.0 + i * 18.0, 32.0)
                K.cut(plate, K.pin_x("ArmHole%d_%d" % (sx, i), u, v, 8.0, sx * 11.0 - 4.0, sx * 11.0 + 4.0, park, 12))
            K.bevel(plate, 0.6, 1)
            parts.append(plate)
        parts.append(K.slab(name + "Top", [T(109, 42), T(203, 42), T(203, 45.5), T(109, 45.5)], 12.3, park, bev=0.6))
        parts.append(K.slab(name + "Bottom", [T(109, 19.5), T(203, 19.5), T(203, 22), T(109, 22)], 12.3, park, bev=0.6))
        return parts, T
    obs, T = arm("StockFolded", 0.0, LF)
    cheek = [T(201, 17), T(252, 17), T(256, 21), T(256, 43), T(252, 47), T(201, 47)]
    fbutt = [K.slab("FoldButt%d" % sx, cheek, 2.5, park, bev=1.0, x=sx * 14.5) for sx in (-1, 1)]     # the butt plate folded along the arm: open down the middle
    fbutt.append(K.slab("FoldButtTop", [T(201, 43.5), T(252, 43.5), T(255, 47), T(201, 47)], 17.0, park, bev=1.0))
    rivets = []
    for i, (u, v) in enumerate([(208, 41), (208, 32), (222, 33)]):
        ry, rz_ = T(u, v)
        rivets.append(K.pin_x("ButtRivet%d" % i, ry, rz_, 2.2, -17.6, 17.6, steel, 8))
    stock_folded = K.join(obs + fbutt + rivets, "StockFolded")
    obs, T = arm("StockOut", 180.0 + ARM_DROP, ARM + (20.0 * SCALE * math.sin(math.radians(ARM_DROP)) - 14.0) / math.cos(math.radians(ARM_DROP)))      # so the arm ends on the butt plate
    by, bz = T(251, 32)
    butt = K.slab("OutButt", [(BUTT_OUT, bz + 46.0), (BUTT_OUT + 4.0, bz + 50.0), (BUTT_OUT + 16.0, bz + 50.0), (BUTT_OUT + 16.0, bz - 46.0), (BUTT_OUT + 4.0, bz - 46.0),
                              (BUTT_OUT, bz - 42.0)], 17.0, park, bev=1.5)
    hook = K.flat(K.sweep("OutHook", [(BUTT_OUT + 6.0, bz - 44.0), (BUTT_OUT + 10.0, bz - 62.0), (BUTT_OUT + 30.0, bz - 70.0), (BUTT_OUT + 48.0, bz - 62.0)], 22.0, 4.0, park))
    stock_out = K.join(obs + [butt, hook], "StockOut")

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), (HW + 6.0, PY(155.0), PZ(256.0)))
    tf = P(94.0, 296.0)
    dims = K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, PEEP_Y, SIGHT_Z), barrel_in=21.5, length_out_mm=MUZZLE_Y - BUTT_OUT)
    ft = P(82.0, 292.0)
    dims.update({
        "wrist_front_top": [ft[0] * K.S, ft[1] * K.S], "wrist_angle_deg": GRIP_RAKE, "wrist_depth_m": 0.05,
        "wrist_width_m": 0.031, "trigger_face": [tf[0] * K.S, tf[1] * K.S], "forend_y": [PY(268) * K.S, PY(434) * K.S],
        "forend_center_z": PZ(273.0) * K.S, "forend_radius_m": 0.027, "forend_travel_m": TRAVEL * K.S, "tube_z_m": TUBE_Z * K.S,
    })
    return dims


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "spas12", dims)
