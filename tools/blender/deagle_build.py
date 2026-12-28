"""Builds the Desert Eagle Mark XIX in .50 AE (6 in barrel, black): the fixed barrel with
its flat-topped triangular section, the rib and scope grooves on top and the gas block
under the muzzle, the slide (a block at the back, two arms forward along the barrel's
flanks) with its serrations and safety, the big frame with the squared trigger guard,
rubber grip, ring hammer and a single-stack 7-round magazine.

Magnum Research's figures: 10.75 in (273 mm) overall, 6.25 in (159 mm) high, 1.25 in
(32 mm) across the slide, 6 in barrel, 8.5 in between the sights, about 4 lb 6 oz empty.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/deagle_build.py <dir>
Writes <dir>/deagle.glb, deagle_mag.glb and deagle_dims.json.

Game nodes: Frame, Barrel (fixed, with the front sight), Slide (with the rear sight),
Hammer, Trigger, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import fun_kit as K  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
MUZZLE_Y = 152.4
REAR_Y = MUZZLE_Y - 273.0          # -120.6: the back of the beavertail
SIGHT_Z = 21.5
FRONT_Y, NOTCH_Y = 133.0, -83.0    # 8.5 in apart
BOTTOM_Z = SIGHT_Z - 159.0         # the magazine's floor plate
HW = 16.0                          # half the slide's width
GRIP_ANGLE = 13.0


def build():
    m = K.mats()
    dark, rubber, steel = m["dark"], m["rubber"], m["gunmetal"]
    # Its own name for the black, so the gold finish (WeaponDB.FINISHES repaints "steel") takes on all of it.
    black = K.material("DeagleSteel", (0.028, 0.029, 0.032), rough=0.52, metal=0.45)

    # ---------------- barrel: flat-topped triangle in section, the rib on top, the gas
    # block's deeper nose ahead of the slide.
    def section(top, bottom, half):
        return [(-half, bottom), (half, bottom), (half, -1.0), (6.5, top), (-6.5, top), (-half, -1.0)]
    body = K.flat(K.prism_xz("BarrelBody", section(16.5, -3.0, 10.5), 0.0, MUZZLE_Y, black))
    nose = K.flat(K.prism_xz("BarrelNose", section(16.5, -24.0, HW), 106.0, MUZZLE_Y, black))
    K.bevel(nose, 1.2, 1)
    ramp = K.slab("NoseRamp", [(96.0, -3.0), (106.0, -3.0), (106.0, -24.0)], 10.5, black, bev=0.0)
    rib = K.block("Rib", -5.5, 5.5, 4.0, 124.0, 16.5, 18.0, black, bev=0.4)
    grooves = [K.box("Groove%d" % i, -5.6, 5.6, 14.0 + i * 12.0, 17.0 + i * 12.0, 17.2, 18.1, dark) for i in range(9)]
    bore = K.cyl("Bore", 6.4, MUZZLE_Y - 8.0, MUZZLE_Y + 0.15, dark, verts=12)
    gas = K.cyl("GasPort", 3.2, MUZZLE_Y - 5.0, MUZZLE_Y + 0.15, dark, z=-16.5, verts=10)
    fs = K.slab("FrontSight", [(FRONT_Y - 9.0, 16.5), (FRONT_Y + 3.0, 16.5), (FRONT_Y + 3.0, SIGHT_Z), (FRONT_Y - 1.0, SIGHT_Z)], 1.6, black, bev=0.0)
    barrel = K.join([body, nose, ramp, rib, bore, gas, fs] + grooves, "Barrel")

    # ---------------- slide: the block behind the breech, two arms along the barrel.
    back = K.slab("SlideBack", [(-108.0, -11.0), (-2.0, -11.0), (-2.0, 12.0), (-8.0, 16.0), (-100.0, 16.0), (-108.0, 11.0)], HW, black, bev=1.0)
    arms = [K.block("SlideArm%d" % sx, sx * 10.8, sx * HW, -4.0, 104.0, -11.0, -1.5, black, bev=0.7) for sx in (-1, 1)]
    serr = [K.box("Serr%d_%d" % (sx, i), sx * (HW - 0.5), sx * (HW + 0.25), -101.0 + i * 4.2, -99.0 + i * 4.2, -8.0, 13.0, dark)
            for sx in (-1, 1) for i in range(9)]
    safety = [K.slab("Safety%d" % sx, [(-97.0, 3.0), (-78.0, 1.0), (-76.0, 4.0), (-95.0, 8.0)], 1.6, black, bev=0.5, x=sx * (HW + 1.2))
              for sx in (-1, 1)]
    K.cut(back, K.box("Port", -7.0, HW + 1.0, -32.0, 0.0, 3.0, 18.0, dark))      # open over the breech and out the right side
    bolt = K.block("BoltFace", -6.5, HW - 2.5, -31.0, -4.0, -8.0, 2.5, steel, bev=0.5)
    rs = K.notch_sight("RearSight", NOTCH_Y, 16.0, SIGHT_Z, black, hw=8.0, notch=1.7, notch_d=3.0, depth=7.0)
    slide = K.join([back] + arms + serr + safety + [bolt, rs], "Slide")

    # ---------------- frame: dust cover, squared guard, the grip's frame, beavertail.
    a = math.radians(GRIP_ANGLE)
    d = (-math.sin(a), -math.cos(a))
    n = (-math.cos(a), math.sin(a))
    strap_top = (-6.0, -34.0)                    # where the guard meets the front strap
    depth, length = 58.0, 101.0

    def gp(t, s_):
        return (strap_top[0] + d[0] * t + n[0] * s_, strap_top[1] + d[1] * t + n[1] * s_)
    top = [(REAR_Y, -17.0), (-112.0, -11.0), (100.0, -11.0), (104.0, -14.0), (104.0, -24.0), (62.0, -27.0), (58.0, -34.0)]
    frame = K.slab("FrameBody", top + [strap_top, gp(length, 0.0), gp(length, depth), gp(30.0, depth + 2.0), gp(6.0, depth), (-116.0, -24.0)],
                   13.5, black, bev=0.9)
    guard = K.guard([(58.0, -32.0), (60.0, -62.0), (56.0, -66.0), (4.0, -66.0), (-4.0, -60.0), (-6.0, -36.0)], 6.5, black, thick=5.0)
    grips = K.soft("Grip", [gp(4.0, 4.0), gp(length - 3.0, 1.0), gp(length - 3.0, depth + 1.0), gp(34.0, depth + 3.5), gp(4.0, depth - 2.0)],
                   16.8, rubber, rx=7.0, rz=4.0)
    pins = [K.pin_x("Pin%d" % i, y, z, 2.0, -13.9, 13.9, steel) for i, (y, z) in enumerate([(30.0, -18.0), (-70.0, -18.0), (70.0, -18.0)])]
    stop = K.slab("SlideStop", [(8.0, -15.0), (40.0, -15.0), (40.0, -19.0), (8.0, -20.0)], 1.2, black, bev=0.4, x=-14.6)
    release = K.pin_x("MagRelease", -9.0, -40.0, 3.4, -15.4, -12.0, black)
    frame = K.join([frame, guard, grips, stop, release] + pins, "Frame")

    # ---------------- hammer (ring spur), trigger, magazine.
    hammer = K.slab("Hammer", [(-112.0, -20.0), (-106.0, -20.0), (-106.0, 4.0), (-110.0, 9.0), (-117.0, 7.0), (-118.0, 1.0), (-113.0, -4.0)], 4.0,
                    black, bev=0.7)
    K.holes_x(hammer, [(-112.5, 2.5)], 2.6, 6.0, dark)
    K.pivot(hammer, (0.0, -109.0, -18.0))
    trig = K.trigger((22.0, -27.0), black, length=24.0, hw=3.6, sweep_fwd=6.0)
    mag_front = gp(-14.0, 7.0)[0]
    mag_top = (mag_front - 22.0, -20.0)
    mag = K.box_mag("Magazine", (mag_front, -20.0), (-20.0 - (BOTTOM_Z + 6.0)) / math.cos(a), 44.0, 8.6, steel, black,
                    rake_deg=-GRIP_ANGLE, plate=6.0)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (HW + 8.0, -16.0, 10.0))
    j = strap_top
    f0 = (j[0] - d[0] * 21.0, j[1] - d[1] * 21.0)
    tf = (28.0, -45.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=6.0, height_mm=SIGHT_Z - BOTTOM_Z,
                       grip_angle_deg=GRIP_ANGLE, front_top_mm=list(f0), grip_depth_mm=depth, trigger_face=[tf[0] * K.S, tf[1] * K.S],
                       arms_shift=[0.0, tf[0] + 2.5, tf[1] + 39.0], magazine_top=[0.0, mag_top[0] * K.S, mag_top[1] * K.S]), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "deagle", dims, mag=("deagle_mag", mag))
