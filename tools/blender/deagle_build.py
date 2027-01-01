"""Builds the Desert Eagle Mark XIX in .50 AE (6 in barrel, brushed stainless, the
pattern with the muzzle brake and the rails): the fixed barrel with its four brake ports
either side, the Picatinny rail along the top and the chamber block behind it, the slide
(a block at the back with slanted serrations and the safety, two tall arms forward along
the barrel's flanks), the frame with the accessory rail under it, the squared trigger
guard and the beavertail, the rubber grip, the spur hammer and a single-stack 7-round
magazine.

Traced from the owner's left-side photo (2340.jpg, 225 px across, the muzzle on the
left): P(x, y) = ((127 - x) * 1.216, (67 - y) * 1.216) mm, the breech face at photo
x 127 and the bore at y 67. That makes it 272 mm overall with 216 mm (8.5 in) between
the sights; Magnum Research's figures are 10.75 in (273 mm) and 8.5 in.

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
SCALE, X0, Y0 = 1.216, 127.0, 67.0


def P(x, y):
    """Photo pixel -> (y, z) mm."""
    return ((X0 - x) * SCALE, (Y0 - y) * SCALE)


def PY(x):
    return (X0 - x) * SCALE


def PZ(y):
    return (Y0 - y) * SCALE


def poly(pts):
    return [P(x, y) for x, y in pts]


MUZZLE_Y = PY(1.0)
REAR_Y = PY(224.5)
SIGHT_Z = PZ(48.8)
FRONT_Y, NOTCH_Y = PY(7.0), PY(186.0)
HW = 16.0                          # half the slide's width (1.25 in across)
STRAP = 6.5                        # the front strap's rake, degrees


def build():
    m = K.mats()
    ss, dark, rubber, steel, black = m["stainless"], m["dark"], m["rubber"], m["gunmetal"], m["black"]

    # ---------------- barrel: flat-topped with sloped flanks, the deep nose ahead of the
    # slide with the brake's ports, the rail on top, the chamber block behind it.
    top, step, nose_bot = PZ(57.5), PZ(70.5), PZ(90.0)

    def section(z_top, z_bot, half, flat):
        return [(-half, z_bot), (half, z_bot), (half, z_top - 7.0), (flat, z_top), (-flat, z_top), (-half, z_top - 7.0)]
    body = K.flat(K.prism_xz("BarrelBody", section(top, PZ(71.5), HW - 0.3, 8.5), 0.0, PY(25.0), ss))
    nose = K.flat(K.prism_xz("BarrelNose", section(top, nose_bot, HW, 8.5), PY(25.0), MUZZLE_Y, ss))
    K.cut(nose, K.slab("NoseCut", poly([(-2.0, 66.0), (1.0, 66.0), (5.5, 91.0), (-2.0, 91.0)]), HW + 2.0, ss, bev=0.0))     # its face leans back toward the bottom
    K.bevel(nose, 1.0, 1)
    for i, x in enumerate((3.4, 8.0, 12.6, 17.2)):          # the brake: four slots a side, through the top flanks
        K.cut(nose, K.box("BrakePort%d" % i, -HW - 1.0, HW + 1.0, PY(x + 1.3), PY(x - 1.3), PZ(66.0), top + 1.0, dark))
    core = K.cyl("BrakeCore", 8.0, PY(20.0), MUZZLE_Y - 1.0, dark, verts=12)
    chamber = K.flat(K.prism_xz("ChamberBlock", section(PZ(54.8), PZ(71.8), HW - 0.1, 9.5), PY(130.0), PY(102.0), ss))      # full width, so barrel and slide meet with no gap
    rail = K.rail("TopRail", PY(100.0), PY(14.0), top - 0.5, ss, hw=10.4, h=2.9)
    bore = K.cyl("Bore", 6.4, MUZZLE_Y - 8.0, MUZZLE_Y + 0.15, dark, verts=12)
    gas = K.cyl("GasPort", 3.0, MUZZLE_Y - 9.0, MUZZLE_Y - 3.4, dark, z=PZ(83.0), verts=10)
    fs = K.slab("FrontSight", poly([(2.0, 57.5), (3.5, 52.0), (6.3, 48.8), (7.8, 48.8), (11.5, 57.5)]), 1.7, black, bev=0.0)
    barrel = K.join([body, nose, core, chamber, rail, bore, gas, fs], "Barrel")

    # ---------------- slide: the block behind the breech, two tall arms along the barrel.
    back = K.slab("SlideBack", poly([(130.0, 52.6), (160.0, 52.6), (172.0, 55.4), (193.5, 58.0), (198.0, 72.0), (202.0, 88.5), (130.0, 88.5)]), HW, ss, bev=1.3, seg=2)
    # The ejection port, up the right side and over the top, as two inset-looking dark plates.
    port = K.join([K.box("PortTop", 3.0, HW - 1.5, PY(157.0), PY(135.0), PZ(52.6) - 0.5, PZ(52.6) + 0.12, dark),
                   K.box("PortSide", HW - 0.5, HW + 0.12, PY(157.0), PY(135.0), PZ(66.0), PZ(54.4), dark)], "Port")
    arms = [K.slab("SlideArm%d" % sx, poly([(25.0, 71.0), (131.0, 71.0), (131.0, 88.5), (25.0, 88.5)]), 2.6, ss, bev=0.7, x=sx * (HW - 2.6))
            for sx in (-1, 1)]
    left_wall = K.slab("SlideWall", poly([(100.0, 63.0), (131.0, 63.0), (131.0, 72.0), (106.0, 72.0)]), 2.6, ss, bev=0.6, x=-(HW - 2.6))
    serr = []
    for sx in (-1, 1):
        for i in range(14):
            x = 135.5 + i * 4.3
            serr.append(K.prism_yz("Serr%d_%d" % (sx, i), poly([(x, 63.0), (x + 1.3, 63.0), (x + 8.1, 87.0), (x + 6.8, 87.0)]),
                                   sx * (HW - 0.5), sx * (HW + 0.25), steel))
    safety = [K.slab("Safety%d" % sx, poly([(164.0, 64.0), (170.0, 60.5), (187.0, 61.0), (190.5, 67.0), (187.0, 74.0), (172.0, 75.0), (165.5, 70.0)]),
                     1.5, black, bev=0.8, x=sx * (HW + 1.3)) for sx in (-1, 1)]
    bolt = K.box("BoltFace", HW - 0.5, HW + 0.22, PY(154.0), PY(138.0), PZ(64.5), PZ(57.0), steel)
    rs = K.slab("RearBase", poly([(172.5, 57.0), (176.0, 51.5), (183.0, 48.8), (187.5, 48.8), (187.5, 58.5)]), 8.0, black, bev=0.5)
    K.cut(rs, K.box("Notch", -1.7, 1.7, PY(190.0), PY(170.0), SIGHT_Z - 3.2, SIGHT_Z + 1.0, dark))
    slide = K.join([back, left_wall, port, bolt, rs] + arms + serr + safety, "Slide")

    # ---------------- frame: dust cover, the rail under it, squared guard, beavertail,
    # the grip's frame (the rubber goes over its sides).
    outline = [(12.0, 88.5), (203.0, 88.5), (204.0, 99.0), (193.0, 110.0),
               (191.0, 120.0), (194.0, 130.0), (202.5, 142.0), (209.0, 156.0), (210.5, 166.0), (153.0, 166.0), (148.8, 119.0), (147.8, 97.5), (104.0, 97.5),
               (101.0, 91.5), (12.0, 91.5)]
    frame = K.slab("FrameBody", poly(outline)[::-1], 14.5, ss, bev=1.1, seg=2)
    tang = K.slab("Beavertail", poly([(196.0, 88.5), (204.0, 86.0), (215.0, 87.6), (224.5, 91.5), (223.5, 95.0), (212.0, 96.0), (204.5, 100.0), (196.0, 100.0)]),
                  8.5, ss, bev=2.2, seg=2)
    under = K.rail("UnderRail", PY(101.0), PY(16.0), PZ(91.0), black, hw=10.4, h=8.2, down=True)
    guard = K.guard(K.smooth_path(poly([(106.6, 94.0), (107.4, 108.0), (108.4, 115.5), (110.8, 118.8), (114.5, 119.8), (138.0, 119.8), (143.5, 118.2), (150.0, 112.5)]), 3),
                    6.5, ss, thick=4.2)
    grip_pts = [(150.5, 97.0), (150.5, 97.0), (153.0, 120.0), (157.5, 150.0), (160.5, 164.0), (160.5, 164.0), (208.5, 164.0), (208.5, 164.0), (210.0, 157.0),
                (205.5, 141.0), (198.5, 126.0), (193.0, 113.0), (189.5, 103.0), (184.0, 93.0), (184.0, 93.0), (150.5, 93.0)]
    grips = K.soft("Grip", K.curve(poly(grip_pts), 3)[::-1], 17.2, rubber, rx=6.0, rz=3.0, seg=3)
    medal = [K.pin_x("Medallion%d" % sx, PY(177.0), PZ(131.0), 6.0, min(sx * 16.6, sx * 17.5), max(sx * 16.6, sx * 17.5), black, 14) for sx in (-1, 1)]
    medal += [K.pin_x("GripScrew%d" % sx, PY(198.5), PZ(147.0), 2.0, min(sx * 15.0, sx * 17.0), max(sx * 15.0, sx * 17.0), black, 8) for sx in (-1, 1)]
    floor = K.slab("GripFloor", poly([(152.0, 164.5), (211.0, 164.5), (210.5, 170.0), (149.5, 170.0)]), 15.5, ss, bev=1.0)
    pins = [K.pin_x("Pin%d" % i, PY(x), PZ(y), r, -15.0, 15.0, black) for i, (x, y, r) in enumerate([(109.0, 89.5, 2.4), (111.0, 100.0, 2.8), (148.5, 114.0, 2.6)])]
    stop = K.slab("SlideStop", poly([(109.0, 86.5), (124.0, 86.0), (124.0, 88.5), (109.0, 91.0)]), 1.2, steel, bev=0.4, x=-15.2)
    release = K.pin_x("MagRelease", PY(151.0), PZ(103.0), 3.2, -16.6, -13.0, black)
    frame = K.join([frame, tang, under, guard, grips, floor, stop, release] + pins + medal, "Frame")

    # ---------------- hammer (spur), trigger, magazine.
    hammer = K.slab("Hammer", K.curve(poly([(195.5, 88.0), (195.5, 88.0), (196.5, 76.0), (200.0, 66.5), (205.5, 60.0), (210.5, 58.0), (210.5, 58.0), (211.5, 62.0), (206.5, 68.5), (204.5, 78.0), (205.0, 88.0), (205.0, 88.0)]), 3), 4.0, black, bev=0.5)
    K.pivot(hammer, (0.0, PY(201.5), PZ(86.0)))
    trig = K.slab("Trigger", K.curve(poly([(138.5, 96.0), (138.5, 96.0), (145.0, 96.0), (145.0, 96.0), (144.5, 104.0), (141.5, 111.5), (136.5, 116.5), (133.5, 115.5), (133.5, 115.5), (137.0, 110.0), (138.5, 103.0)]), 3), 3.6, black, bev=0.5)
    K.pivot(trig, (0.0, PY(141.0), PZ(97.0)))
    a = math.radians(STRAP)
    mag_front = PY(157.0)
    mag_top_z = PZ(93.0)
    mag_bot_z = PZ(175.5)
    mag = K.box_mag("Magazine", (mag_front, mag_top_z), (mag_top_z - (mag_bot_z + 5.5)) / math.cos(a), 44.0, 8.6, steel, black, rake_deg=-STRAP, plate=5.5)

    K.markers(barrel, (0.0, MUZZLE_Y, 0.0), (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), (HW + 8.0, PY(145.0), PZ(58.0)))
    d = (-math.sin(a), -math.cos(a))
    j = P(150.0, 118.0)                 # where the guard meets the front strap
    f0 = (j[0] - d[0] * 21.0, j[1] - d[1] * 21.0)
    tf = P(135.5, 108.0)
    return K.base_dims(MUZZLE_Y, REAR_Y, (0.0, FRONT_Y, SIGHT_Z), (0.0, NOTCH_Y, SIGHT_Z), barrel_in=6.0, height_mm=SIGHT_Z - mag_bot_z,
                       grip_angle_deg=STRAP, front_top_mm=list(f0), grip_depth_mm=56.0, trigger_face=[tf[0] * K.S, tf[1] * K.S],
                       arms_shift=[0.0, tf[0] + 2.5, tf[1] + 39.0], magazine_top=[0.0, (mag_front - 22.0) * K.S, mag_top_z * K.S]), mag


if __name__ == "__main__":
    K.reset()
    dims, mag = build()
    K.export(ASSET_DIR, "deagle", dims, mag=("deagle_mag", mag))
