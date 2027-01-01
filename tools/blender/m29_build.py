"""Builds the Smith & Wesson Model 29 (.44 Magnum, 6.5 in barrel, polished blue): the N
frame with its cylinder window and top strap, the barrel with the shrouded ejector rod
under its first third and the red-ramp front sight, the six-shot fluted cylinder on its
crane (it swings out to the left), a round in every chamber, the long hammer spur, the
trigger in its round guard, the black adjustable rear sight and the big target grips with
their checkered panels, medallions and screw. Also a speedloader.

Traced from the owner's right-side photo (2343.jpg, 554 px, the muzzle on the right):
P(x, y) = ((x - 172) * 0.5674, (170 - y) * 0.5674) mm, the case heads at photo x 172 and
the bore at y 170. The scale comes from the barrel (6.5 in from the cylinder's face at
x 255 to the muzzle at x 546); it makes the gun 307 mm overall, and S&W says 12 in.

Units are mm; +Y is the muzzle, +Z up, +X right, the case heads at Y = 0, the bore at
Z = 0. Run: python3 -I tools/blender/m29_build.py <dir>
Writes <dir>/m29.glb, speedloader_44.glb and m29_dims.json.

Game nodes: Frame, Barrel (with the Muzzle and the sights' markers), Crane (pivot on its
hinge) holding Cylinder (pivot on its axis) with Case0-5, Hammer, Trigger, EjectionPort.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
SCALE, X0, Y0 = 0.5674, 172.0, 170.0


def P(x, y):
    """Photo pixel -> (y, z) mm."""
    return ((x - X0) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (x - X0) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


CHAMBER_AT = 14.6
CYL_Z = PZ(196.5)                   # -15.0: the top chamber lines up with the bore
CYL_R = 21.2
CYL_Y0, CYL_Y1 = 0.8, PY(253.5)
BARREL_Y0 = PY(255.0)
MUZZLE_Y = PY(546.0)                # 6.5 in ahead of the cylinder's face
REAR_Y = PY(5.0)
SIGHT_Z = PZ(137.0)
FRONT_Y, NOTCH_Y = PY(528.0), PY(152.0)
HINGE = (-9.0, PZ(246.0))           # (x, z): the crane swings out to the left about this
HW = 9.8                            # half the frame's width
RAKE = 9.0                          # the grip's front edge, for the hand


def rounds(prefix, m, y0=0.0, cz=CYL_Z):
    return [K.cartridge("%s%d" % (prefix, k), 5.5, 32.6, 8.0, m["brass"], m["copper"], x=x, z=z, y0=y0, rim_r=6.2)
            for k, (x, z) in enumerate(K.wheel(6, CHAMBER_AT, cz))]


def build():
    m = K.mats()
    blued, dark, black, bright = m["blued"], m["dark"], m["black"], m["bright"]
    wood = K.material("WalnutStock", (0.3, 0.14, 0.05), rough=0.5, metal=0.0)
    brass = m["brass"]

    # ---------------- frame: one outline, the cylinder's window cut out of it.
    outline = [(149.5, 154.0), (152.0, 149.0), (292.0, 149.0), (292.0, 218.0), (289.0, 227.0), (286.0, 262.5), (160.0, 262.5), (160.0, 300.0), (122.0, 300.0),
               (96.0, 262.0), (78.0, 217.0), (100.0, 210.5), (118.0, 206.5), (130.0, 202.0), (138.5, 196.0), (144.0, 187.0), (147.5, 175.0), (149.0, 163.0)]
    frame = K.slab("FrameBody", poly(outline), HW, blued, bev=1.4, seg=2)
    K.cut(frame, K.box("Window", -HW - 1.0, HW + 1.0, CYL_Y0 - 0.5, CYL_Y1 + 0.7, CYL_Z - CYL_R - 0.4, CYL_Z + CYL_R + 0.4, blued))
    K.cut(frame, K.box("HammerSlot", -3.2, 3.2, PY(120.0), PY(152.0), PZ(200.0), PZ(140.0), dark))
    backing = K.box("WindowBacking", -0.6, 0.6, CYL_Y0 - 1.5, CYL_Y1 + 1.5, CYL_Z - CYL_R - 1.5, CYL_Z + CYL_R + 1.5, dark)     # no daylight round the cylinder
    shield = K.cyl("Shield", CYL_R - 0.4, PY(160.0), 0.4, blued, z=CYL_Z, verts=24)
    K.cut(shield, K.box("ShieldCut", -30.0, 30.0, PY(158.0), 1.0, PZ(150.0), 40.0, blued))
    guard = K.guard(K.smooth_path(poly([(244.0, 259.0), (240.5, 281.0), (233.0, 298.0), (219.0, 310.5), (197.0, 316.0), (175.0, 311.5), (162.0, 298.5),
                                         (159.5, 268.0)]), 3), 6.0, blued, thick=3.6)
    plate = [K.pin_x("Screw%d" % i, PY(x), PZ(y), 1.7, HW - 0.2, HW + 0.5, dark) for i, (x, y) in enumerate([(163.0, 163.0), (222.0, 248.0), (153.0, 262.0)])]
    latch = K.slab("Latch", poly([(128.0, 184.0), (152.0, 180.0), (155.0, 192.0), (130.0, 197.0)]), 1.6, blued, bev=0.6, x=-HW - 1.3)
    # Rear sight: the leaf let into the top strap, the blade and its screw at the back.
    leaf = K.block("RearLeaf", -4.0, 4.0, PY(150.0), PY(250.0), PZ(149.5), PZ(146.5), black, bev=0.4)
    rs = K.notch_sight("RearSight", NOTCH_Y, PZ(149.0), SIGHT_Z, black, hw=7.0, notch=1.6, notch_d=2.4, depth=3.4)
    rs_block = K.block("RearBlock", -6.0, 6.0, PY(148.5), PY(161.0), PZ(149.5), PZ(143.0), black, bev=0.6)
    # The target grips: wood right round the frame's butt, a checkered panel, medallion and screw each side.
    g = [(76.0, 228.0), (80.0, 218.0), (100.0, 212.5), (101.0, 250.0), (116.0, 256.0), (141.0, 263.5), (156.0, 277.0), (160.5, 292.0), (160.0, 300.5),
         (140.0, 305.5), (116.0, 315.0), (108.5, 330.0), (110.0, 395.0), (110.5, 418.5), (18.0, 418.5), (3.0, 412.0), (8.0, 395.0), (28.0, 350.0),
         (51.0, 300.0), (69.0, 255.0)]
    grips = K.soft("Grips", poly(g), 16.5, wood, rx=8.5, rz=5.0, keep=lambda p, q: False)
    checker = K.material("WalnutChecker", (0.2, 0.09, 0.03), rough=0.75, metal=0.0)
    panel = [(66.0, 300.0), (84.0, 300.0), (99.0, 312.0), (100.0, 345.0), (88.0, 390.0), (28.0, 390.0), (40.0, 350.0)]
    panels = [K.slab("Checker%d" % sx, poly(panel), 0.5, checker, bev=0.0, x=sx * 16.25) for sx in (-1, 1)]
    medal = [K.pin_x("Medal%d" % sx, PY(93.0), PZ(262.0), 5.0, min(sx * 15.6, sx * 16.6), max(sx * 15.6, sx * 16.6), brass, verts=14) for sx in (-1, 1)]
    gscrew = K.pin_x("GripScrew", PY(64.5), PZ(318.0), 2.6, -16.7, 16.7, brass, verts=10)
    frame = K.join([frame, backing, shield, guard, latch, leaf, rs, rs_block, grips, gscrew] + plate + panels + medal, "Frame")

    # ---------------- barrel: the tube, the rib's flat on top, the ejector rod's shroud, the ramp and blade.
    tube = K.cone("BarrelTube", 11.2, BARREL_Y0, 10.9, MUZZLE_Y, blued, z=-0.4, verts=20)
    bore = K.cyl("Bore", 5.45, MUZZLE_Y - 8.0, MUZZLE_Y + 0.15, dark, verts=10)
    rib = K.slab("Rib", poly([(250.0, 148.2), (292.0, 148.2), (543.0, 151.0), (543.0, 156.0), (250.0, 156.0)]), 4.2, blued, bev=0.5)
    lug = K.slab("BarrelLug", poly([(255.5, 150.2), (292.3, 150.2), (292.3, 190.0), (255.5, 190.0)]), HW + 0.3, blued, bev=1.2, seg=2)
    shroud = K.slab("Shroud", poly([(290.0, 184.0), (403.0, 186.0), (389.0, 213.0), (381.0, 216.5), (290.0, 216.5)]), 6.4, blued, bev=2.2, seg=2)
    ramp = K.slab("FrontRamp", poly([(478.0, 152.5), (506.0, 146.0), (543.0, 146.0), (543.5, 152.5)]), 3.6, blued, bev=0.0)
    blade = K.slab("FrontBlade", poly([(506.0, 146.5), (527.0, 137.0), (541.0, 133.5), (543.5, 135.0), (544.0, 146.5)]), 1.6, blued, bev=0.0)
    red = K.material("SightRed", (0.75, 0.08, 0.04), rough=0.5, metal=0.0)
    insert = K.slab("RedInsert", poly([(521.0, 140.0), (527.5, 137.2), (540.5, 134.0), (542.5, 140.0)]), 1.75, red, bev=0.0)
    barrel = K.join([tube, bore, rib, lug, shroud, ramp, blade, insert], "Barrel")

    # ---------------- crane and cylinder.
    cylb = K.cyl("CylBody", CYL_R, CYL_Y0, CYL_Y1, blued, z=CYL_Z, verts=30)
    for k, (x, z) in enumerate(K.wheel(6, CHAMBER_AT, CYL_Z)):
        K.cut(cylb, K.cyl("Chamber%d" % k, 5.7, -1.0, CYL_Y1 + 1.0, dark, z=z, x=x, verts=12))
    for k, (x, z) in enumerate(K.wheel(6, CYL_R + 2.8, CYL_Z, start=math.pi / 2.0 + math.pi / 6.0)):
        K.cut(cylb, K.cyl("Flute%d" % k, 5.6, PY(196.0), CYL_Y1 + 1.0, blued, z=z, x=x, verts=12))
    for k, (x, z) in enumerate(K.wheel(6, CYL_R, CYL_Z, start=math.pi / 2.0)):
        K.cut(cylb, K.cyl("Stop%d" % k, 1.3, PY(183.0), PY(190.0), dark, z=z, x=x, verts=6))
    K.bevel(cylb, 0.9, 1)
    K.smooth(cylb, 30.0)
    cases = rounds("Case", m)
    yoke = K.block("Yoke", -4.5, 4.5, CYL_Y1 + 0.4, CYL_Y1 + 5.4, HINGE[1] - 3.2, CYL_Z + 3.0, blued, bev=0.8)
    arm = K.block("YokeArm", HINGE[0] - 3.0, 3.0, CYL_Y1 + 0.4, CYL_Y1 + 5.4, HINGE[1] - 3.2, HINGE[1] + 3.2, blued, bev=0.8)
    hinge = K.cyl("Hinge", 3.2, CYL_Y1 + 0.4, CYL_Y1 + 7.0, blued, z=HINGE[1], x=HINGE[0], verts=12)
    rod = K.cyl("EjectorRod", 2.4, CYL_Y1 + 0.4, PY(378.0), bright, z=CYL_Z, verts=10)
    knob = K.cyl("RodHead", 3.3, PY(370.0), PY(381.0), blued, z=CYL_Z, verts=12)
    crane_arm = K.join([yoke, arm, hinge, rod, knob], "CraneArm")
    crane = K.empty("Crane", (HINGE[0], 0.0, HINGE[1]))
    K.child(crane_arm, crane)
    cyl_node = K.empty("Cylinder", (0.0, 0.0, CYL_Z))
    K.child(cyl_node, crane)
    cylb.name = "CylinderBody"
    K.child(cylb, cyl_node)
    for c in cases:
        K.child(c, cyl_node)

    # ---------------- hammer (the long checkered spur) and trigger.
    body = K.slab("HammerBody", poly([(129.0, 198.0), (131.0, 183.0), (140.0, 171.0), (149.0, 164.0), (151.0, 197.0)]), 2.9, blued, bev=0.6)
    spur = K.slab("HammerSpur", poly([(97.0, 168.0), (106.0, 166.5), (119.0, 169.0), (130.0, 176.0), (138.0, 186.0), (129.0, 196.0), (124.5, 184.0), (117.0, 176.5),
                                      (107.0, 172.5), (97.0, 172.5)]), 5.6, blued, bev=1.0)
    hammer = K.join([body, spur], "Hammer")
    K.pivot(hammer, (0.0, PY(142.0), PZ(202.0)))
    trig = K.slab("Trigger", poly([(185.0, 262.0), (195.5, 262.0), (196.5, 278.0), (201.5, 294.0), (208.5, 303.0), (204.5, 306.5), (195.0, 299.0), (188.0, 288.0),
                                   (183.5, 275.0)]), 4.4, blued, bev=0.9)
    K.pivot(trig, (0.0, PY(190.0), PZ(261.0)))

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (-CYL_R - 6.0, CYL_Y1 * 0.5, CYL_Z))
    a = math.radians(RAKE)
    d = (-math.sin(a), -math.cos(a))
    j = P(128.0, 315.0)                # the wood under the guard, where your second finger goes
    f0 = (j[0] - d[0] * 21.0, j[1] - d[1] * 21.0)
    tf = P(199.0, 286.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=6.5, grip_angle_deg=RAKE,
                       front_top_mm=list(f0), grip_depth_mm=52.0, trigger_face=[tf[0] * K.S, tf[1] * K.S],
                       arms_shift=[0.0, tf[0] + 2.5, tf[1] + 39.0],
                       cylinder={"axis_z_mm": CYL_Z, "length_mm": CYL_Y1 - CYL_Y0, "radius_mm": CYL_R, "hinge_mm": list(HINGE)})


def speedloader():
    K.reset()
    m = K.mats()
    blk = K.material("LoaderBlack", (0.04, 0.04, 0.045), rough=0.6, metal=0.2)
    body = K.cyl("LoaderBody", 21.0, -8.0, 0.0, blk, verts=24)
    knob = K.cyl("Knob", 6.5, -26.0, -8.0, blk, verts=16)
    K.bevel(knob, 1.5, 2)
    return K.join([body, knob] + rounds("SL", m, y0=-4.0, cz=0.0), "Speedloader")


if __name__ == "__main__":
    K.reset()
    dims = build()
    K.export(ASSET_DIR, "m29", dims)
    sl = speedloader()
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "speedloader_44.glb"), export_format="GLB", export_apply=True, export_yup=True)
