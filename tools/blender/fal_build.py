"""Builds the FN FAL (7.62x51mm NATO, select fire, 20-round box magazine) traced from the
user's photo (the gun's RIGHT side, muzzle to the right, 588 x 330) and their sight picture.

Scale: 1.81 mm a photo pixel, from FN's figures: 517 mm from the butt plate to the breech
face (1,090 mm overall less the 533 mm barrel and the flash hider). The breech face is 25 mm
behind the magazine's front (photo x 293); the bore is the photo's row 130.5. The photo's
barrel is a short one (a 16 in SA58); the barrel here is FN's standard 21 in, so it runs on
past the gas block and the front sight, which stay where the photo has them.

Parts: the receiver (flat sides, the top's corners rounded off, the ejection port on the
right with the bolt carrier in it, the non-reciprocating charging handle on the left, the
selector and the takedown latch), the receiver's front with the barrel shank; the long
polymer handguard with its three vent slots each side; the gas block with the regulator and
the front sight (a post between two ears); the rear aperture between its ears on the back
of the receiver; the trigger guard, trigger and the paddle magazine catch; the pistol grip;
the fixed stock with its butt plate and sling swivels (and one under the gas block); the
20-round steel magazine (its own file too, for the item); the FAL flash hider is its own
part (fh_fal.glb, modelled from the thread shoulder).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/fal_build.py <repo_root>
Writes assets/weapons/fal/fal.glb, fal_mag.glb, fal_dims.json and assets/weapons/parts/fh_fal.glb.

Game nodes: Receiver, Handguard, Barrel, Grip, TriggerGroup, Trigger, Selector,
ChargingHandle, Bolt, Stock, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cyl, from_data, join, material, prism_yz, reset, ring_loft, superellipse, sweep  # noqa: E402
from m1911_build import cut, prism_xz  # noqa: E402  (cut: the cut faces take the cutter's material)
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "fal")
K = 1.81                      # mm per photo pixel
X0, Z0 = 293.0, 130.5         # the breech face and the bore row
BARREL = 21.0 * 25.4          # the crown
THREAD = 15.0                 # the flash hider's thread ahead of the shoulder
FH_LEN = 72.0                 # the flash hider, from the shoulder
SIGHT_Z = 46.0                # the aperture's centre and the post's tip over the bore
REC_HW = 16.0                 # the receiver's half width (1.25 in)
TRAVEL = 100.0                # the carrier's stroke
EYE_BACK = 80.0               # eye behind the aperture (the sight picture: the front sight's ears fill 0.7 of the hole)
HOLE_R = 1.5                  # the aperture


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def P(x, y):
    return (Py(x), Pz(y))


def poly(pts):
    return [P(x, y) for x, y in pts]


def interp(table, x):
    if x <= table[0][0]:
        return table[0][1]
    for (xa, va), (xb, vb) in zip(table, table[1:]):
        if xa <= x <= xb:
            t = (x - xa) / (xb - xa) if xb > xa else 0.0
            return va + (vb - va) * t
    return table[-1][1]


def loft_y(name, stations, mat, p=2.6, n=20):
    """Lofted along Y through [(y, top z, bottom z, half width)] in mm."""
    rings = []
    for y, zt, zb, hw in sorted(stations):
        rings.append([(sx, y, sz) for sx, sz in superellipse(hw, (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)])
    return ring_loft(name, rings, mat)


def revolve(name, prof, mat, n=16, x=0.0, z=0.0):
    rings = []
    for y, r in prof:
        rr = max(r, 0.05)
        rings.append([(x + rr * math.cos(2 * math.pi * i / n), y, z + rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


def ring_xz(name, cy, cz, r_in, r_out, y0, y1, mat, n=20, cx=0.0):
    """An annulus in the XZ plane (you look through it along Y), from y0 to y1."""
    vs = []
    for y in (y0, y1):
        vs += [(cx + r_out * math.cos(2 * math.pi * i / n), y, cz + r_out * math.sin(2 * math.pi * i / n)) for i in range(n)]
        vs += [(cx + r_in * math.cos(2 * math.pi * i / n), y, cz + r_in * math.sin(2 * math.pi * i / n)) for i in range(n)]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces += [[i, j, n + j, n + i], [2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i][::-1],
                  [i, j, 2 * n + j, 2 * n + i][::-1], [n + i, n + j, 3 * n + j, 3 * n + i]]
    return from_data(name, vs, faces, mat)


def bake(ob):
    """Put an object's transform into its mesh (a join keeps the first object's transform)."""
    bpy.context.view_layer.update()
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix()
    return ob


def cyl_x(name, r, x0, x1, y, z, mat, verts=12):
    c = cyl(name, r, 0.0, x1 - x0, mat, verts=verts)
    c.rotation_euler = (0.0, 0.0, -math.pi / 2)
    c.location = (x0 * S, y * S, z * S)
    return bake(c)


def swivel(name, y, z, mat, x=0.0):
    """A sling swivel hanging under the gun (a ring in the y-z plane with its stud)."""
    n = 12
    vs, faces = [], []
    R, r = 4.6, 1.2
    for i in range(n):
        a = 2 * math.pi * i / n
        for j in range(6):
            b = 2 * math.pi * j / 6
            rr = R + r * math.cos(b)
            vs.append((x + r * math.sin(b), y + rr * math.cos(a), z - R - 2.0 + rr * math.sin(a)))
    for i in range(n):
        for j in range(6):
            a0, a1 = i * 6 + j, i * 6 + (j + 1) % 6
            b0, b1 = ((i + 1) % n) * 6 + j, ((i + 1) % n) * 6 + (j + 1) % 6
            faces.append([a0, a1, b1, b0])
    ring = from_data(name, vs, faces, mat)
    stud = box(name + "Stud", -2.5, 2.5, y - 2.5, y + 2.5, z - 2.5, z + 0.5, mat)
    return [ring, stud]


# ---------------------------------------------------------------- the magazine
MAG_OUT = [(307.0, 135.0), (306.5, 219.0), (305.0, 221.0), (264.5, 222.5), (262.5, 220.5), (262.0, 135.0)]
MAG_HW = 13.0


def magazine(steel, dark):
    """The 20-round steel box: straight, two pressed side panels, the floor plate. Its top
    (the feed lips) sits 8 mm under the bore, inside the receiver."""
    body = prism_yz("MagBody", poly(MAG_OUT), -MAG_HW, MAG_HW, steel)
    bevel(body, 1.2, 1)
    panels = [prism_yz("MagPanel%d" % sx, poly([(302.0, 150.0), (267.0, 150.0), (267.0, 212.0), (302.0, 212.0)]),
                       min(sx * (MAG_HW - 0.2), sx * (MAG_HW + 0.9)), max(sx * (MAG_HW - 0.2), sx * (MAG_HW + 0.9)), steel) for sx in (-1, 1)]
    for pn in panels:
        bevel(pn, 0.6, 1)
    plate = prism_yz("MagFloor", poly([(308.5, 217.5), (308.0, 222.0), (264.0, 224.5), (261.0, 223.0), (261.0, 219.5)]),
                     -MAG_HW - 1.0, MAG_HW + 1.0, dark)
    bevel(plate, 0.6, 1)
    lips = box("MagLips", -7.0, 7.0, Py(301.0), Py(268.0), Pz(135.0) - 2.0, Pz(135.0) + 1.5, dark)
    return flat(join([body, plate, lips] + panels, "Magazine"))


# ---------------------------------------------------------------- the flash hider (its own part)
def flash_hider(dark):
    """The FAL's long flash hider: a collar, then a tube with slots round its front half."""
    tube = revolve("FHTube", [(0.0, 7.6), (6.0, 7.6), (6.5, 10.2), (FH_LEN - 1.5, 10.2), (FH_LEN, 9.4)], dark, n=18)
    bore = revolve("FHBore", [(FH_LEN - 4.0, 6.4), (FH_LEN + 0.05, 6.4)], material("FHInside", (0.01, 0.01, 0.01), rough=0.9, metal=0.0), n=12)
    for k in range(8):
        a = 2 * math.pi * (k + 0.5) / 8
        s = box("FHSlot%d" % k, -1.1, 1.1, FH_LEN - 26.0, FH_LEN - 4.0, 7.5, 12.0, dark)
        s.rotation_euler = (0.0, a, 0.0)
        cut(tube, bake(s))
    return flat(join([tube, bore], "FlashHider"))


def build():
    black = material("FalBlack", (0.03, 0.03, 0.033), rough=0.55, metal=0.45)       # parkerised steel
    poly_mat = material("FalPolymer", (0.025, 0.025, 0.027), rough=0.8, metal=0.0)   # handguard, grip, stock
    dark = material("FalDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)
    inside = material("FalInside", (0.008, 0.008, 0.009), rough=0.8, metal=0.2)
    steel = material("FalSteel", (0.07, 0.07, 0.075), rough=0.45, metal=0.65)

    REC_TOP = Pz(113.5)

    # ---------------- receiver: flat sides, the top's corners rounded off (two facets), the
    # magazine well and the lower's front; the ejection port on the right.
    side = poly([(163.0, 116.0), (168.0, 113.5), (310.0, 113.5), (310.0, 149.0), (252.0, 149.0), (247.0, 150.5), (190.0, 152.0),
                 (165.0, 150.0), (160.0, 147.0), (160.0, 118.0)])
    rec = prism_yz("RecBody", side, -REC_HW, REC_HW, black)
    for sx in (-1, 1):
        cut(rec, prism_xz("RecTop%d" % sx, [(sx * (REC_HW + 0.05), REC_TOP - 7.0), (sx * (REC_HW - 2.0), REC_TOP - 2.6), (sx * (REC_HW - 5.5), REC_TOP + 0.02),
                                            (sx * 30.0, REC_TOP + 5.0), (sx * 30.0, REC_TOP - 7.0)], Py(150.0), Py(320.0), black))
    port_y0, port_y1 = Py(265.0), Py(307.0)
    cut(rec, box("PortCut", REC_HW - 6.0, REC_HW + 3.0, port_y0, port_y1, Pz(130.0), Pz(119.0), inside))
    port_back = box("PortBack", REC_HW - 6.5, REC_HW - 5.5, port_y0, port_y1, Pz(130.5), Pz(118.5), inside)
    cut(rec, box("WellCut", -MAG_HW - 0.4, MAG_HW + 0.4, Py(261.5), Py(307.5), Pz(152.0), Pz(141.0), inside))
    # The cover's raised edge, the takedown latch (left, at the back) and pins.
    latch = prism_yz("TakedownLatch", poly([(163.0, 131.0), (176.0, 131.0), (178.0, 135.0), (176.0, 139.0), (163.0, 139.0)]),
                     -REC_HW - 2.2, -REC_HW + 0.3, black)
    pins = [cyl_x("Pin%d%d" % (k, sx), 2.0, min(sx * REC_HW, sx * (REC_HW + 0.7)), max(sx * REC_HW, sx * (REC_HW + 0.7)), Py(x), Pz(y), black, verts=10)
            for k, (x, y) in enumerate(((174.0, 146.0), (252.0, 141.0), (300.0, 141.0))) for sx in (-1, 1)]
    # The receiver's front with the barrel shank and the gas cylinder over it.
    front = loft_y("RecFront", [(Py(309.0), Pz(111.5), Pz(140.0), 14.0), (Py(320.0), Pz(111.0), Pz(140.0), 13.5),
                                (Py(325.0), Pz(113.0), Pz(138.0), 12.0), (Py(334.0), Pz(113.0), Pz(138.0), 12.0)], black, p=3.5)
    # The rear sight: a base on the back of the receiver, ears each side and the aperture
    # on its slide between them (the sight picture).
    REAR_Y = Py(175.5)
    rbase = box("RearBase", -8.0, 8.0, REAR_Y - 10.0, REAR_Y + 12.0, REC_TOP - 0.5, REC_TOP + 3.5, black)
    bevel(rbase, 0.8, 1)
    ears = [prism_yz("RearEar%d" % sx, [(REAR_Y - 6.0, REC_TOP + 3.0), (REAR_Y + 9.0, REC_TOP + 3.0), (REAR_Y + 2.5, SIGHT_Z + 2.4),
                                        (REAR_Y - 2.0, SIGHT_Z + 2.4)], min(sx * 3.5, sx * 6.0), max(sx * 3.5, sx * 6.0), black) for sx in (-1, 1)]
    slide = box("ApertureSlide", -3.5, 3.5, REAR_Y - 1.5, REAR_Y + 1.5, REC_TOP + 3.0, SIGHT_Z - 1.75, black)
    ring = ring_xz("ApertureRing", REAR_Y, SIGHT_Z, HOLE_R, 2.4, REAR_Y - 1.0, REAR_Y + 1.0, black, n=16)
    receiver = flat(join([rec, port_back, latch, front, rbase, slide, ring] + ears + pins, "Receiver"))

    # ---------------- charging handle (left, at the front of the receiver: it stays put
    # when the gun fires; it comes back when you charge it).
    ch = join([box("CHStem", -REC_HW - 6.0, -REC_HW + 1.0, Py(293.0), Py(299.0), Pz(124.0), Pz(120.0), black),
               box("CHKnob", -REC_HW - 9.0, -REC_HW - 4.0, Py(286.0), Py(301.0), Pz(126.0), Pz(118.0), black)], "ChargingHandle")
    bevel(ch, 0.8, 1)
    flat(ch)

    # ---------------- handguard: polymer, rounded, three vent slots each side.
    hg = loft_y("HandguardBody", [(Py(333.0), Pz(112.0), Pz(141.5), 19.0), (Py(338.0), Pz(111.7), Pz(142.0), 20.0),
                                  (Py(465.0), Pz(111.7), Pz(142.0), 20.0), (Py(470.0), Pz(112.5), Pz(141.0), 19.0)], poly_mat, p=3.2, n=24)
    for x0, x1 in ((395.0, 410.0), (418.0, 431.0), (441.0, 455.0)):
        for sx in (-1, 1):
            cut(hg, prism_yz("Vent%d%d" % (int(x0), sx), poly([(x0, 121.5), (x1, 121.5), (x1 + 1.5, 123.0), (x1, 124.5), (x0, 124.5), (x0 - 1.5, 123.0)]),
                             min(sx * 3.0, sx * 24.0), max(sx * 3.0, sx * 24.0), inside))   # right through: you see daylight
    handguard = flat(join([hg], "Handguard"))

    # ---------------- barrel, gas block with the regulator and the front sight (a post
    # between two ears), the swivel under it.
    tube = revolve("BarrelTube", [(Py(330.0), 11.0), (Py(470.0), 11.0), (Py(470.0) + 1.0, 9.0), (BARREL - THREAD, 9.0),
                                  (BARREL - THREAD + 0.1, 7.2), (BARREL, 7.2)], steel, n=18)
    gas = prism_xz("GasBlock", [(-12.0, -6.0), (12.0, -6.0), (12.0, Pz(115.0)), (8.0, Pz(110.0)), (-8.0, Pz(110.0)), (-12.0, Pz(115.0))],
                   Py(470.0), Py(498.0), black)
    bevel(gas, 1.2, 1)
    plug = revolve("GasPlug", [(Py(498.0), 8.0), (Py(501.5), 8.0), (Py(502.0), 6.0)], black, n=14, z=Pz(119.0))
    FRONT_Y = Py(488.5)
    fbase = box("FrontBase", -9.0, 9.0, FRONT_Y - 7.0, FRONT_Y + 7.0, Pz(110.5), Pz(108.0), black)
    fears = [prism_yz("FrontEar%d" % sx, [(FRONT_Y - 6.0, Pz(109.0)), (FRONT_Y + 6.0, Pz(109.0)), (FRONT_Y + 3.0, SIGHT_Z + 3.0),
                                          (FRONT_Y - 3.0, SIGHT_Z + 3.0)], min(sx * 6.0, sx * 8.5), max(sx * 6.0, sx * 8.5), black) for sx in (-1, 1)]
    post = box("FrontPost", -1.1, 1.1, FRONT_Y - 1.5, FRONT_Y + 1.5, Pz(109.0), SIGHT_Z, black)
    barrel = flat(join([tube, gas, plug, fbase, post] + fears + swivel("FrontSwivel", Py(510.0), Pz(133.0), black), "Barrel"))

    # ---------------- pistol grip, trigger guard, trigger, magazine catch, selector.
    grip = prism_yz("GripBody", poly([(217.0, 151.0), (217.5, 165.0), (207.5, 180.0), (199.0, 199.0), (196.0, 206.0), (190.0, 208.5),
                                      (166.0, 201.0), (160.5, 197.0), (161.0, 190.0), (177.5, 162.5), (187.5, 152.0)]), -14.0, 14.0, poly_mat)
    bevel(grip, 2.6, 2)
    grip = flat(join([grip], "Grip"))
    guard = sweep("Guard", poly([(245.0, 150.0), (246.5, 160.0), (243.0, 169.0), (234.0, 175.0), (224.0, 173.5), (218.5, 165.0), (218.5, 151.0)]),
                  9.0, 2.6, black)
    catch = prism_yz("MagCatch", poly([(256.0, 148.0), (257.0, 160.0), (255.0, 168.0), (250.5, 167.5), (252.0, 160.0), (251.0, 148.0)]), -6.0, 6.0, black)
    bevel(catch, 0.6, 1)
    tgroup = flat(join([guard, catch], "TriggerGroup"))
    trigger = sweep("Trigger", poly([(229.5, 150.5), (231.5, 157.5), (229.5, 164.0), (225.5, 168.0)]), 5.0, 3.0, black)
    pivot(trigger, (0.0, Py(229.5), Pz(151.0)))
    flat(trigger)
    sel_c = (Py(186.0), Pz(141.0))
    hub = cyl_x("SelHub", 5.0, -REC_HW - 2.4, -REC_HW, sel_c[0], sel_c[1], black)
    lever = box("SelLever", -REC_HW - 3.0, -REC_HW - 1.0, sel_c[0], sel_c[0] + 16.0, sel_c[1] - 2.4, sel_c[1] + 2.4, black)
    selector = flat(join([hub, lever], "Selector"))
    pivot(selector, (0.0, sel_c[0], sel_c[1]))

    # ---------------- the bolt carrier in the port.
    carrier = box("Carrier", REC_HW - 10.0, REC_HW - 6.5, port_y0 + 2.0, port_y1 - 2.0, Pz(129.5), Pz(119.5), steel)
    lug = box("CarrierLug", REC_HW - 7.0, REC_HW - 6.0, port_y1 - 14.0, port_y1 - 4.0, Pz(127.0), Pz(122.0), steel)
    bolt = flat(join([carrier, lug], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- the fixed stock, its butt plate and swivel.
    top = [(20.0, 129.0), (50.0, 130.0), (100.0, 127.0), (150.0, 122.0), (160.0, 117.0), (164.0, 116.0)]
    bot = [(22.0, 198.0), (50.0, 190.0), (100.0, 170.0), (150.0, 150.0), (160.0, 147.0), (164.0, 146.0)]
    xs = [20.0, 30.0, 50.0, 75.0, 100.0, 125.0, 150.0, 160.0, 164.0]
    sbody = loft_y("StockBody", [(Py(x), Pz(interp(top, x)), Pz(interp(bot, x)), 19.0 - (x - 20.0) * 0.03) for x in xs], poly_mat, p=3.6, n=24)
    plate = prism_yz("ButtPlate", poly([(20.5, 128.0), (11.0, 128.5), (8.5, 140.0), (9.5, 165.0), (13.0, 185.0), (17.0, 196.0), (22.5, 199.0)]),
                     -19.5, 19.5, dark)
    bevel(plate, 1.4, 2)
    stock = flat(join([sbody, plate] + swivel("StockSwivel", Py(55.0), Pz(191.0), black), "Stock"))

    mag = magazine(steel, dark)

    empty("Muzzle", (0.0, BARREL, 0.0))
    empty("EjectionPort", (REC_HW + 2.0, (port_y0 + port_y1) / 2.0, Pz(124.5)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(217.0, 151.0)
    dims = {
        "barrel_in": BARREL / 25.4,
        "overall_length_in": (BARREL + FH_LEN - THREAD - Py(8.5)) / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "eye_m": [0.0, (REAR_Y - EYE_BACK) * S, SIGHT_Z * S],
        "muzzle_y": BARREL * S,
        "thread_shoulder_y": (BARREL - THREAD) * S,
        "travel_m": TRAVEL * S,
        "rec_top_m": REC_TOP * S,
        "rail_top_m": Pz(111.7) * S,
        # The support hand holds the handguard's middle (its sides 40 mm apart).
        "handguard_y": [Py(380.0) * S, Py(440.0) * S],
        "forend_center_z_m": ((Pz(111.7) + Pz(142.0)) / 2.0) * S,
        "grip_width_m": 0.028,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 30.0, "depth": 46.0},
        "selector": [0.0, sel_c[0] * S, sel_c[1] * S],
        "trigger_face": [Py(231.5) * S, Pz(158.0) * S],
        "magazine_top": [0.0, Py(284.5) * S, Pz(135.0) * S],
    }
    return dims, mag


if __name__ == "__main__":
    reset()
    os.makedirs(OUT, exist_ok=True)
    dims, mag = build()
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
            print(f"  {ob.name:<16} {len(ob.data.loop_triangles):>5}")
    print(f"FN FAL: {tris} tris")
    with open(os.path.join(OUT, "fal_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "fal.glb"), export_format="GLB", export_apply=True, export_yup=True)
    # The magazine on its own, centred, for the item.
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min(v.co[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in mag.data.vertices) for i in range(3)]
    for v in mag.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "fal_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    # The flash hider on its own, from its thread shoulder.
    reset()
    flash_hider(material("FalBlack", (0.03, 0.03, 0.033), rough=0.55, metal=0.45))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "parts", "fh_fal.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    print("wrote fal.glb, fal_mag.glb, fh_fal.glb", json.dumps(dims))
