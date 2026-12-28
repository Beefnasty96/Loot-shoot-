"""Builds the Smith & Wesson Model 29 (.44 Magnum, 6.5 in barrel, blued): the N frame
with its cylinder window and top strap, the tapered barrel with the rib on top, the
shrouded ejector rod under it and the red-ramp front sight, the six-shot cylinder on its
crane (it swings out to the left), a round in every chamber, the wide target hammer and
trigger, the black adjustable rear sight and the big walnut target grips. Also a
speedloader (six rounds round a knob).

S&W's figures: 6.5 in barrel, about 12 in (305 mm) overall, 48 oz, a 1.71 in cylinder.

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
CYL_L, CYL_R, CHAMBER_AT = 43.5, 21.7, 15.2
CYL_Z = -CHAMBER_AT                 # the top chamber lines up with the bore
BARREL_Y0 = CYL_L + 1.0
MUZZLE_Y = BARREL_Y0 + 6.5 * 25.4   # 209.6
REAR_Y = MUZZLE_Y - 305.0           # the heel of the grips
SIGHT_Z = 19.0
FRONT_Y, NOTCH_Y = MUZZLE_Y - 12.0, -20.0
HINGE = (-9.0, -39.5)               # (x, z): the crane swings out to the left about this
HW = 9.6                            # half the frame's width
RAKE = 22.0


def rounds(prefix, m, y0=0.0, cz=CYL_Z):
    return [K.cartridge("%s%d" % (prefix, k), 5.8, 32.6, 8.0, m["brass"], m["copper"], x=x, z=z, y0=y0, rim_r=6.5)
            for k, (x, z) in enumerate(K.wheel(6, CHAMBER_AT, cz))]


def build():
    m = K.mats()
    blued, dark, wood, black = m["blued"], m["dark"], m["walnut"], m["black"]

    # ---------------- frame: one outline with the cylinder's window cut out of it.
    a = math.radians(RAKE)
    d = (-math.sin(a), -math.cos(a))
    outline = [(-24.0, 13.0), (50.0, 13.0), (52.0, 10.0), (52.0, -24.0), (46.0, -43.0), (-2.0, -45.0), (-8.0, -50.0), (-34.0, -116.0),
               (-70.0, -106.0), (-50.0, -40.0), (-44.0, -16.0), (-36.0, -2.0), (-28.0, 8.0)]
    frame = K.slab("FrameBody", outline[::-1], HW, blued, bev=1.2)
    K.cut(frame, K.box("Window", -HW - 1.0, HW + 1.0, 0.4, CYL_L + 0.6, CYL_Z - CYL_R - 0.8, CYL_Z + CYL_R + 0.8, blued))
    shield = K.cyl("Shield", CYL_R - 0.6, -7.0, 0.3, blued, z=CYL_Z, verts=22)
    K.cut(shield, K.box("ShieldCut", -30.0, 30.0, -8.0, 1.0, 13.0, 40.0, blued))
    guard = K.guard([(44.0, -42.0), (42.0, -62.0), (34.0, -72.0), (14.0, -74.0), (0.0, -68.0), (-7.0, -50.0)], 6.2, blued, thick=3.6)
    latch = K.slab("Latch", [(-22.0, -8.0), (-8.0, -8.0), (-7.0, -15.0), (-22.0, -16.0)], 1.6, blued, bev=0.6, x=-HW - 1.3)
    plate = [K.pin_x("Screw%d" % i, y, z, 1.9, HW - 0.2, HW + 0.5, dark) for i, (y, z) in enumerate([(-30.0, -24.0), (20.0, -40.0), (-10.0, -34.0)])]
    rs_body = K.block("RearLeaf", -4.2, 4.2, NOTCH_Y - 1.0, 22.0, 12.6, 14.6, black, bev=0.4)
    rs = K.notch_sight("RearSight", NOTCH_Y, 13.0, SIGHT_Z, black, hw=7.2, notch=1.6, notch_d=2.4, depth=3.0)
    grips = K.soft("Grips", [(-4.0, -47.0), (-13.0, -70.0), (-24.0, -100.0), (-34.0, -126.0), (-62.0, -124.0), (REAR_Y, -112.0), (-84.0, -82.0),
                             (-64.0, -44.0), (-52.0, -26.0), (-42.0, -24.0), (-30.0, -40.0)][::-1], 16.0, wood, rx=9.0, rz=5.0)
    medal = [K.pin_x("Medal%d" % sx, -50.0, -50.0, 5.0, sx * 15.2, sx * 16.3, m["bright"], verts=14) for sx in (-1, 1)]
    frame = K.join([frame, shield, guard, latch, rs_body, rs, grips] + plate + medal, "Frame")

    # ---------------- barrel: tapered, ribbed, with the ejector rod's shroud under it.
    tube = K.cone("BarrelTube", 10.4, BARREL_Y0, 8.6, MUZZLE_Y, blued, verts=18)
    bore = K.cyl("Bore", 5.45, MUZZLE_Y - 8.0, MUZZLE_Y + 0.15, dark, verts=10)
    rib = K.slab("Rib", [(BARREL_Y0, 8.0), (MUZZLE_Y, 6.0), (MUZZLE_Y, 10.5), (BARREL_Y0, 13.0)], 3.6, blued, bev=0.5)
    shroud = K.slab("Shroud", [(BARREL_Y0, -6.0), (BARREL_Y0 + 66.0, -5.0), (BARREL_Y0 + 60.0, -19.0), (BARREL_Y0 + 6.0, -21.5), (BARREL_Y0, -21.5)][::-1],
                    5.6, blued, bev=1.6)
    ramp = K.slab("FrontRamp", [(FRONT_Y - 30.0, 10.5), (FRONT_Y + 10.0, 10.0), (FRONT_Y + 10.0, 12.5), (FRONT_Y - 4.0, 13.5)][::-1], 3.4, blued, bev=0.0)
    blade = K.slab("FrontBlade", [(FRONT_Y - 14.0, 12.5), (FRONT_Y + 6.0, 12.5), (FRONT_Y + 6.0, 14.5), (FRONT_Y + 1.5, SIGHT_Z), (FRONT_Y - 1.5, SIGHT_Z)][::-1],
                   1.5, blued, bev=0.0)
    red = K.material("SightRed", (0.75, 0.08, 0.04), rough=0.5, metal=0.0)
    insert = K.slab("RedInsert", [(FRONT_Y - 8.0, 14.4), (FRONT_Y - 1.6, 18.6), (FRONT_Y - 1.5, 15.0)][::-1], 1.6, red, bev=0.0)
    barrel = K.join([tube, bore, rib, shroud, ramp, blade, insert], "Barrel")

    # ---------------- crane and cylinder.
    cylb = K.cyl("CylBody", CYL_R, 0.0, CYL_L, blued, z=CYL_Z, verts=30)
    for k, (x, z) in enumerate(K.wheel(6, CHAMBER_AT, CYL_Z)):
        K.cut(cylb, K.cyl("Chamber%d" % k, 6.0, -1.0, CYL_L + 1.0, dark, z=z, x=x, verts=12))
    for k, (x, z) in enumerate(K.wheel(6, CYL_R + 2.6, CYL_Z, start=math.pi / 2.0 + math.pi / 6.0)):
        K.cut(cylb, K.cyl("Flute%d" % k, 5.2, 9.0, CYL_L + 1.0, blued, z=z, x=x, verts=12))
    K.bevel(cylb, 0.9, 1)
    K.smooth(cylb, 30.0)
    cases = rounds("Case", m)
    yoke = K.block("Yoke", -4.5, 4.5, CYL_L + 0.6, CYL_L + 5.6, HINGE[1] - 3.2, CYL_Z + 3.0, blued, bev=0.8)
    arm = K.block("YokeArm", HINGE[0] - 3.0, 3.0, CYL_L + 0.6, CYL_L + 5.6, HINGE[1] - 3.2, HINGE[1] + 3.2, blued, bev=0.8)
    hinge = K.cyl("Hinge", 3.2, CYL_L + 0.6, CYL_L + 7.0, blued, z=HINGE[1], x=HINGE[0], verts=12)
    rod = K.cyl("EjectorRod", 2.5, CYL_L + 0.6, CYL_L + 58.0, m["bright"], z=CYL_Z, verts=10)
    knob = K.cyl("RodHead", 3.4, CYL_L + 54.0, CYL_L + 60.0, blued, z=CYL_Z, verts=12)
    crane_arm = K.join([yoke, arm, hinge, rod, knob], "CraneArm")
    crane = K.empty("Crane", (HINGE[0], 0.0, HINGE[1]))
    K.child(crane_arm, crane)
    cyl_node = K.empty("Cylinder", (0.0, 0.0, CYL_Z))
    K.child(cyl_node, crane)
    cylb.name = "CylinderBody"
    K.child(cylb, cyl_node)
    for c in cases:
        K.child(c, cyl_node)

    # ---------------- hammer (wide target spur) and trigger.
    hammer = K.slab("HammerBody", [(-30.0, -18.0), (-22.0, -18.0), (-22.0, 6.0), (-27.0, 9.0), (-34.0, 2.0)], 3.4, blued, bev=0.6)
    spur = K.slab("HammerSpur", [(-34.0, 3.0), (-28.0, 8.5), (-40.0, 12.5), (-46.0, 9.5), (-44.0, 7.0)], 6.4, blued, bev=1.2)
    hammer = K.join([hammer, spur], "Hammer")
    K.pivot(hammer, (0.0, -26.0, -16.0))
    trig = K.trigger((13.0, -43.0), blued, length=24.0, hw=4.4, sweep_fwd=7.0)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (-CYL_R - 6.0, CYL_L * 0.5, CYL_Z))
    j = (-13.5, -68.0)                # the front strap just under the guard
    f0 = (j[0] - d[0] * 21.0, j[1] - d[1] * 21.0)
    tf = (19.0, -61.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=6.5, grip_angle_deg=RAKE,
                       front_top_mm=list(f0), grip_depth_mm=56.0, trigger_face=[tf[0] * K.S, tf[1] * K.S],
                       arms_shift=[0.0, tf[0] + 2.5, tf[1] + 39.0],
                       cylinder={"axis_z_mm": CYL_Z, "length_mm": CYL_L, "radius_mm": CYL_R, "hinge_mm": list(HINGE)})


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
