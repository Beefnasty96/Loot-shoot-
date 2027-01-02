"""Builds the Winchester Model 1897 12 gauge pump (the "trench gun" and the plain riot
gun) traced from the user's photo: the trench gun's RIGHT side, muzzle to the right,
447 x 447 with the gun across it.

Scale: 2.385 mm a photo pixel (997 mm, 39.25 in overall: 418 pixels from the butt to
the muzzle). The breech face is at the barrel's joint with the receiver (photo x 218),
the bore on the photo's row 191. Barrel 508 mm (20 in).

Parts: the receiver (its top round, in line with the barrel, the sides flat below; the long
ejection port cut into the curve on the right; a hump at the back, open for the bolt: an 1897's bolt runs back out of the receiver over the wrist), the exposed
hammer, the trigger and its guard; the barrel, the magazine band, the magazine tube
under the barrel and its cap; the slide handle (the "corncob", grooved walnut) on the
tube and its action bar back to the receiver (Forend: it slides back when you pump, with
the bolt); the straight walnut stock with its swell under the wrist and the butt plate;
a bead on a short blade at the muzzle. The trench gun adds the ventilated heat shield
over the barrel and the bayonet adapter (band, sling swivel, lug and muzzle ring).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/m1897_build.py <repo_root>
Writes assets/weapons/m1897/m1897_trench.glb, m1897_riot.glb and m1897_dims.json.

Game nodes: Receiver, Barrel, MagTube, Forend (slide handle and action bar), Bolt,
Hammer (its origin on its pivot), Trigger, TriggerGuard, Stock; trench only: HeatShield,
Bayonet. Markers: Muzzle, EjectionPort, SightFront (the bead's top), SightRear (the
receiver's top at its rear).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, cyl, from_data, join, material, reset, ring_loft, smooth, superellipse, sweep  # noqa: E402
from m1911_build import box, cut, cyl_x, prism_xz, prism_yz  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "m1897")
K = 2.385                     # mm per photo pixel
X0, Z0 = 218.0, 191.0         # the breech face and the bore row
BARREL = 508.0
BARREL_R = 11.0              # at the muzzle; the chamber end is thicker (barrel_r)
BREECH_R = 12.6
TUBE_R = 11.5
REC_HW = 15.5                 # the receiver's half width
TRAVEL = 90.0                 # the slide's (and the bolt's) stroke


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def poly(pts):
    return [(Py(x), Pz(y)) for x, y in pts]


SIGHT_REAR_Z = Pz(184.0) + 2.2         # you look just over the receiver, so the bead stands clear of it
TUBE_Z = -(BARREL_R + TUBE_R - 0.3)   # the tube right under the barrel, touching it (photo row ~200)


def barrel_r(y):
    """The barrel's radius: thick over the chamber, tapering to the muzzle size by 150 mm."""
    if y <= 62.0:
        return BREECH_R
    if y >= 150.0:
        return BARREL_R
    return BREECH_R + (BARREL_R - BREECH_R) * (y - 62.0) / 88.0


def loop_band(name, cy, cz, ry, rz, width, thick, mat, n=28):
    """A closed oval band in the y-z plane (a ring seen side on), width across X."""
    vs, faces = [], []
    for i in range(n):
        t = 2.0 * math.pi * i / n
        c, s_ = math.cos(t), math.sin(t)
        for sx, d in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            vs.append((sx * width / 2.0, cy + (ry + d * thick / 2.0) * c, cz + (rz + d * thick / 2.0) * s_))
    for i in range(n):
        a, b = i * 4, ((i + 1) % n) * 4
        faces += [[a + k, a + (k + 1) % 4, b + (k + 1) % 4, b + k] for k in range(4)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 40.0)
    return ob


def bake(ob):
    bpy.context.view_layer.update()
    ob.data.transform(ob.matrix_world)
    ob.matrix_world = Matrix()
    return ob


def cyl_at(name, r, y0, y1, z, mat, verts=16, x=0.0):
    c = cyl(name, r, y0, y1, mat, verts=verts)
    c.location = (x * S, 0.0, z * S)
    return bake(c)


def radial(name, r, ang_deg, y, mat, length=40.0):
    """A hole cutter: a cylinder from the bore outwards at an angle round Y (90 = up)."""
    c = cyl(name, r, 0.0, length, mat, verts=8)
    c.rotation_euler = (0.0, 0.0, 0.0)
    bake(c)
    # The cylinder runs along +Y: turn it to point out along (cos a, 0, sin a).
    a = math.radians(ang_deg)
    rot = Matrix.Rotation(math.radians(90.0), 4, "X")             # +Y -> +Z
    rot = Matrix.Rotation(math.pi / 2 - a, 4, "Y") @ rot          # tip it over towards +X by (90 - a)
    c.data.transform(rot)
    c.data.transform(Matrix.Translation((0.0, y * S, 0.0)))
    return c


def loft_y(name, stations, mat, p=2.6, n=20):
    rings = []
    for y, zt, zb, hw in sorted(stations):
        rings.append([(sx, y, sz) for sx, sz in superellipse(hw, (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)])
    return ring_loft(name, rings, mat)


def interp(table, x):
    table = sorted(table)
    if x <= table[0][0]:
        return table[0][1]
    for (xa, va), (xb, vb) in zip(table, table[1:]):
        if xa <= x <= xb:
            return va + (vb - va) * ((x - xa) / (xb - xa) if xb > xa else 0.0)
    return table[-1][1]


def rec_section(zt, zb, hw, rise, r=5.5, n=12):
    """The receiver across: an arch of height `rise` over flat sides, rounded below."""
    zs = zt - rise
    pts = [(hw * math.cos(math.pi * i / n), zs + rise * math.sin(math.pi * i / n)) for i in range(n + 1)]
    for cx, a0 in ((-hw + r, math.pi), (hw - r, 1.5 * math.pi)):
        pts += [(cx + r * math.cos(a0 + math.pi / 2 * i / 3), zb + r + r * math.sin(a0 + math.pi / 2 * i / 3)) for i in range(4)]
    return pts


def arch(hw, zb, zt, n=10):
    """A flat-bottomed outline with a round top (the bolt, and the way it runs in)."""
    rise = min(hw * 0.95, zt - zb - 1.0)
    return [(-hw, zb), (hw, zb)] + [(hw * math.cos(math.pi * i / n), zt - rise + rise * math.sin(math.pi * i / n)) for i in range(n + 1)]


def screw(name, side, x, y, z, r, mat, slot):
    """A screw head a hair proud of the side, with its slot (none: a plain button)."""
    a, b = sorted((side * (x - 1.5), side * (x + 0.45)))
    obs = [cyl_x(name, r, a, b, y, z, mat)]
    if slot:
        a, b = sorted((side * (x + 0.1), side * (x + 0.5)))
        obs.append(box(name + "Slot", a, b, y - r * 0.8, y + r * 0.8, z - 0.35, z + 0.35, slot))
    return obs


def build(trench=True):
    reset()
    blued = material("M97Blued", (0.075, 0.08, 0.09), rough=0.38, metal=0.8)
    worn = material("M97Worn", (0.16, 0.17, 0.18), rough=0.45, metal=0.75)
    case_c = material("M97Case", (0.085, 0.083, 0.092), rough=0.42, metal=0.8)       # the case-hardened receiver, darkened with age
    walnut = material("M97Walnut", (0.27, 0.12, 0.07), rough=0.55, metal=0.0)
    slide_w = material("M97Slide", (0.42, 0.2, 0.1), rough=0.5, metal=0.0)
    dark = material("M97Dark", (0.03, 0.03, 0.035), rough=0.6, metal=0.3)
    brass = material("M97Bead", (0.75, 0.62, 0.32), rough=0.3, metal=0.9)
    shield_m = material("M97Shield", (0.1, 0.105, 0.1), rough=0.55, metal=0.6)

    # ---------------- the receiver: a round top as wide as the barrel's ring, flat sides
    # below it, a hump rolling down to the wrist at the back (see rec_section)
    top = [(161.0, 195.4), (164.5, 193.9), (168.0, 192.2), (171.0, 190.6), (174.0, 188.6), (176.5, 187.0), (179.0, 185.5),
           (181.5, 184.5), (184.5, 184.0), (219.0, 184.0)]
    bot = [(161.0, 210.6), (164.5, 210.9), (168.0, 210.7), (174.0, 209.9), (181.5, 208.8), (190.0, 208.2), (219.0, 207.8)]
    rings = []
    for x, row in top:
        k = min(1.0, (x - 161.0) / 20.0)
        rings.append([(sx, Py(x), sz) for sx, sz in rec_section(Pz(row), Pz(interp(bot, x)), 14.5 + (REC_HW - 14.5) * k, 9.0 + 5.7 * k)])
    rec = ring_loft("RecBody", rings, case_c)
    # The front ring (the takedown collar), a little proud of the body all round.
    rings = [[(sx, Py(x), sz) for sx, sz in rec_section(Pz(184.0) + d, Pz(207.9) - d * 1.6, REC_HW + d, 14.7 + d, 8.5)]
             for x, d in ((216.6, 0.0), (216.9, 0.55), (223.9, 0.55), (224.3, 0.0))]
    collar = ring_loft("RecCollar", rings, case_c)
    # Hollow inside: the bolt runs in the round top and out of the back over the hammer, the
    # carrier lies under it. The port is cut high into the curve on the right, its back
    # lower corner swept up, as in the photo.
    cut(rec, prism_xz("BoltWay", arch(8.8, -4.6, 12.6), Py(150.0), Py(215.9), dark))
    cut(rec, box("CarrierWell", -9.5, 9.5, Py(184.5), Py(215.9), -12.0, -4.0, dark))
    port = prism_yz("PortCut", poly([(215.6, 186.4), (215.6, 195.5), (190.5, 195.5), (188.0, 194.9), (186.2, 193.6), (185.0, 191.6),
                                     (184.5, 189.0), (184.5, 186.4)]), 4.0, REC_HW + 4.0, dark)
    cut(rec, port)
    cut(rec, box("HammerSlot", -4.2, 4.2, Py(165.5), Py(180.0), Pz(199.0), Pz(183.0), dark))
    # The carrier's floor plate shows underneath.
    cut(rec, box("CarrierSeam", -8.6, 8.6, Py(185.0), Py(214.5), Pz(208.6) - 3.0, Pz(207.6), dark))
    carrier = box("Carrier", -9.3, 10.6, Py(184.8), Py(215.6), -11.8, -5.2, worn)
    bevel(carrier, 1.2, 1)
    floor = box("CarrierFloor", -8.0, 8.0, Py(185.5), Py(214.0), Pz(207.6) - 0.2, Pz(207.0) + 2.0, case_c)
    # Screws and pins: the carrier's pivot and the trigger plate's on both sides, the
    # ejector's on the left, the bolt release button on the right.
    studs = []
    for side in (-1, 1):
        for k, (x, row, r) in enumerate(((168.0, 205.6, 2.3), (180.5, 200.5, 2.6), (212.0, 204.4, 2.0))):
            studs += screw("Screw%d%d" % (side, k), side, REC_HW - 0.35, Py(x), Pz(row), r, worn, dark)
    studs += screw("EjectorScrew", -1, REC_HW - 0.1, Py(203.0), Pz(193.5), 2.4, worn, dark)
    studs += screw("Release", 1, REC_HW + 0.5, Py(174.5), Pz(202.5), 1.9, worn, None)
    # The lower tang: from the receiver back under the wrist, carrying the guard.
    plate = prism_yz("TriggerPlate", poly([(156.5, 211.2), (159.5, 209.4), (184, 207.6), (181, 210.4), (176, 211.9), (159.5, 213.0), (156.5, 212.6)]),
                     -7.5, 7.5, case_c)
    bevel(plate, 0.6, 1)
    receiver = join([rec, collar, carrier, floor, plate] + studs, "Receiver")
    smooth(receiver, 34.0)

    # ---------------- the bolt: round-topped like the receiver, closed it fills the port
    bolt = prism_xz("Bolt", arch(8.5, -4.4, 12.3), Py(177.5), Py(215.2), worn)
    bevel(bolt, 0.5, 1)
    claw = box("Extractor", 7.6, 9.1, Py(199.0), Py(215.0), 0.2, 3.6, case_c)          # the extractor's bar down the right
    bevel(claw, 0.4, 1)
    bolt = join([bolt, claw], "Bolt")
    smooth(bolt, 34.0)

    # ---------------- the hammer: an exposed spur at the back, its origin on its pivot
    ham = prism_yz("Hammer", poly([(176.5, 198), (178, 191), (177, 185.5), (174.5, 181.5), (171, 180), (169.5, 181.5), (172, 184.5),
                                   (173, 191), (172.5, 198)]), -3.6, 3.6, case_c)
    bevel(ham, 0.6, 1)
    pivot(ham, (0.0, Py(174.5), Pz(196.0)))
    # The photo shows it down (fired); the model rests cocked, laid back 40 degrees over
    # the wrist (below the line you aim along), and the game drops it forward on the shot.
    ham.data.transform(Matrix.Rotation(math.radians(40.0), 4, "X"))

    # ---------------- trigger and guard
    trig = prism_yz("Trigger", poly([(169.2, 210), (170, 214.5), (168.4, 219.2), (166.8, 219.0), (167.6, 214.8), (167.4, 210)]), -2.4, 2.4, blued)
    # The guard: the round ring of the photo (outer 159-176 by 210.8-223.3), on the lower tang.
    guard = loop_band("TriggerGuard", Py(167.5), Pz(217.0), 7.25 * K, 5.35 * K, 7.0, 1.9 * K, blued, n=32)

    # ---------------- barrel, the magazine band, tube and cap
    rings = []
    # As big as the receiver where they meet and tapering evenly all round, slimmer by the shield.
    for y, r, c in ((-1.0, 15.4, 0.0), (18.0, 15.4, 0.0), (30.0, 14.7, 0.0), (44.0, 13.6, 0.0), (62.0, BREECH_R, 0.0), (100.0, barrel_r(100.0), 0.0),
                    (150.0, BARREL_R, 0.0), (BARREL, BARREL_R, 0.0)):
        rings.append([(r * math.cos(2 * math.pi * i / 24), y, c + r * math.sin(2 * math.pi * i / 24)) for i in range(24)])
    barrel = ring_loft("Barrel", rings, blued)
    bore = cyl_at("Bore", 9.3, BARREL - 4.0, BARREL + 0.05, 0.0, dark, verts=20)
    band_sec = superellipse(15.0, (12.5 - (TUBE_Z - TUBE_R - 1.5)) / 2.0, (12.5 + TUBE_Z - TUBE_R - 1.5) / 2.0, 2.4, 24)
    band = prism_xz("MagBand", band_sec, 0.0, Py(225.5), blued)
    bevel(band, 0.8, 1)
    tube = cyl_at("MagTube", TUBE_R, Py(222.0), Py(381.0), TUBE_Z, blued, verts=18)
    cap = cyl_at("TubeCap", TUBE_R + 0.6, Py(381.0), Py(383.5), TUBE_Z, worn, verts=18)
    tube = flat(join([tube, cap], "MagTube"))

    # The bead on a short blade at the muzzle (it stands just clear of the shield's top).
    blade = box("SightBlade", -1.4, 1.4, Py(421.5), Py(427.0), BARREL_R - 1.0, 17.6, blued)
    statics_extra = [bore]
    bead = cyl_at("Bead", 1.7, Py(422.8), Py(425.8), 17.6, brass, verts=10)
    sight_top = 17.6 + 1.7

    # ---------------- the slide handle ("corncob") on the tube, and its action bar
    y0s, y1s = Py(266.0), Py(337.0)
    zt, zb = -BARREL_R - 0.6, Pz(210.0)
    rings = []
    n_groove = 13
    steps = 4 * n_groove + 1
    for i in range(steps + 1):
        y = y0s + (y1s - y0s) * i / steps
        groove = (i % 4 == 2) and 2 < i < steps - 2
        hw = 18.5 - (1.6 if groove else 0.0)
        bot = zb + (1.6 if groove else 0.0)
        end = min(i, steps - i)
        if end == 0:
            hw -= 2.0
            bot += 2.0
        rings.append([(sx, y, sz) for sx, sz in superellipse(hw, (zt - bot) / 2.0, (zt + bot) / 2.0, 2.3, 22)])
    slide = ring_loft("Slide", rings, slide_w)
    bar = box("ActionBar", 12.0, 14.8, Py(222.0), y0s + 4.0, TUBE_Z + 1.0, TUBE_Z + 6.0, blued)
    forend = flat(join([slide, bar], "Forend"))

    # ---------------- the stock: straight walnut, a swell under the wrist, the butt plate
    top = [(161.6, 195.6), (156, 197), (150, 198.6), (144, 201), (138, 203), (132, 205), (126, 207), (120, 208), (114, 207),
           (108, 204.5), (102, 204), (96, 204.2), (78, 206), (60, 208), (48, 209.5), (30, 211.5), (18, 213), (14.5, 213)]
    bot = [(161.6, 211.5), (156, 214), (150, 216), (144, 218), (138, 220.5), (132, 225), (126, 231), (120, 235.5), (114, 234.5),
           (108, 231.5), (96, 235), (84, 240), (66, 247), (48, 254), (30, 260), (18, 264), (14.5, 265)]
    hw_t = [(14.5, 20.5), (60, 19.0), (100, 17.0), (120, 15.0), (140, 14.0), (161.6, 14.2)]
    stations = []
    for x in sorted(set([x for x, _ in top] + [x for x, _ in bot])):
        stations.append((Py(x), Pz(interp(top, x)), Pz(interp(bot, x)), interp(hw_t, x)))
    stock = loft_y("StockBody", stations, walnut, p=2.4, n=22)
    butt = prism_yz("ButtPlate", poly([(14.5, 212.6), (14.5, 265.4), (12.6, 265.2), (12.6, 212.8)]), -20.8, 20.8, dark)
    stock = flat(join([stock, butt], "Stock"))

    parts = [receiver, bolt, ham, trig, guard, barrel, tube, forend, stock]
    statics = [band, blade, bead] + statics_extra

    # ---------------- trench gun: the heat shield and the bayonet adapter
    if trench:
        s0, s1 = Py(245.0), Py(381.0)
        shield = cyl_at("ShieldOuter", 16.4, s0, s1, 0.0, shield_m, verts=32)
        cut(shield, cyl_at("ShieldInner", 15.0, s0 - 2.0, s1 + 2.0, 0.0, shield_m, verts=32))
        cut(shield, box("ShieldOpen", -30.0, 30.0, s0 - 3.0, s1 + 3.0, -40.0, -7.5, shield_m))
        # Three rows of round holes: across the top and down each side.
        for ang in (90.0, 30.0, 150.0):
            y = s0 + 12.0
            k = 0
            while y < s1 - 10.0:
                cut(shield, radial("Hole%d_%d" % (int(ang), k), 3.0, ang, y, shield_m))
                y += 13.0
                k += 1
        clamps = [cyl_at("ShieldClamp%d" % i, 17.4, a, b, 0.0, shield_m, verts=32) for i, (a, b) in enumerate(((s0, s0 + 9.0), (s1 - 9.0, s1)))]
        for i, c in enumerate(clamps):
            # Each clamp closes the space between the shield and the barrel at its end.
            cut(c, cyl_at("ClampIn%d" % i, barrel_r((s0, s1 - 9.0)[i]) - 0.2, s0 - 5.0, s1 + 5.0, 0.0, shield_m, verts=24))
            cut(c, box("ClampOpen%d" % i, -30.0, 30.0, s0 - 5.0, s1 + 5.0, -40.0, -9.0, shield_m))
        shield = flat(join([shield] + clamps, "HeatShield"))
        # The bayonet adapter: a band round barrel and tube, a sling swivel under it, a
        # lug bar to the muzzle ring.
        b0, b1 = Py(381.0), Py(393.0)
        bsec = superellipse(14.5, (12.8 - (TUBE_Z - TUBE_R - 2.0)) / 2.0, (12.8 + TUBE_Z - TUBE_R - 2.0) / 2.0, 2.4, 24)
        aband = prism_xz("BayonetBand", bsec, b0, b1, blued)
        bevel(aband, 0.8, 1)
        # The sling swivel: a narrow loop on a stem under the band (photo x 387.5-391, rows 208-218.5).
        band_bot = TUBE_Z - TUBE_R - 2.0
        stem = box("SwivelStem", -2.0, 2.0, Py(388.3), Py(390.4), Pz(209.6), band_bot + 1.0, worn)
        swivel = loop_band("Swivel", Py(389.3), Pz(213.6), 1.9 * K, 4.8 * K, 2.6, 0.9 * K, worn, n=20)
        # The lug body under the barrel from the band to the muzzle block, with its knob.
        lug = prism_yz("LugBody", poly([(391.0, 194.8), (419.0, 194.8), (419.0, 199.0), (410.6, 199.2), (409.6, 201.4),
                                        (406.6, 202.7), (403.6, 201.4), (402.6, 199.2), (397.5, 199.0), (394.2, 200.6),
                                        (392.0, 203.6), (391.0, 205.5)]), -4.2, 4.2, blued)
        bevel(lug, 0.6, 1)
        # The muzzle block: a collar round the barrel's end, deep below to carry the lug tip.
        ring_sec = superellipse(13.2, (14.8 - Pz(201.6)) / 2.0, (14.8 + Pz(201.6)) / 2.0, 2.4, 28)
        mring = prism_xz("MuzzleRing", ring_sec, Py(418.0), BARREL - 1.0, blued)
        bevel(mring, 0.8, 1)
        cut(mring, cyl_at("RingBore", 9.3, Py(416.0), BARREL + 2.0, 0.0, dark))
        lugtip = box("LugTip", -3.2, 3.2, BARREL - 6.0, Py(432.8), Pz(201.2), Pz(197.4), worn)
        bevel(lugtip, 0.6, 1)
        bayonet = flat(join([aband, stem, swivel, lug, mring, lugtip], "Bayonet"))
        parts += [shield, bayonet]

    barrel = flat(join([barrel] + statics, "Barrel"))
    parts[5] = barrel
    marks = [empty("Muzzle", (0.0, BARREL, 0.0)), empty("EjectionPort", (REC_HW + 1.0, Py(200.0), Pz(191.5))),
             empty("SightFront", (0.0, Py(424.3), sight_top)), empty("SightRear", (0.0, Py(182.0), SIGHT_REAR_Z))]
    name = "m1897_trench" if trench else "m1897_riot"
    bpy.ops.object.select_all(action="DESELECT")
    for o in parts + marks:
        o.select_set(True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in parts)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("M1897 %s: %d tris" % ("trench" if trench else "riot", tris))
    return sight_top


def write_dims(sight_top):
    sight_rear_z = SIGHT_REAR_Z
    rear_y, front_y = Py(182.0), Py(424.3)
    eye_y = -320.0
    eye_z = sight_rear_z + (sight_top - sight_rear_z) * (eye_y - rear_y) / (front_y - rear_y)
    dims = {
        "barrel_in": BARREL / 25.4,
        "overall_length_in": (Py(431.0) - Py(12.6)) / 25.4,
        "sight_front": [0.0, front_y * S, sight_top * S],
        "sight_rear": [0.0, rear_y * S, sight_rear_z * S],
        "eye_m": [0.0, eye_y * S, eye_z * S],
        "muzzle_y": BARREL * S,
        "travel_m": TRAVEL * S,
        "tube_z": TUBE_Z * S,
        # The right hand round the wrist of the straight stock (arms_build.build_shotgun_arms).
        "wrist_front_top": [Py(158.0) * S, Pz(214.5) * S],
        "wrist_angle_deg": 60.0,
        "wrist_depth_m": 0.042,
        "wrist_width_m": 0.03,
        "trigger_face": [Py(169.6) * S, Pz(214.0) * S],
        "safety": [0.0, Py(176.0) * S, Pz(206.0) * S],
        "forend_y": [Py(268.0) * S, Py(335.0) * S],
        "forend_center_z": ((-BARREL_R - 0.6 + Pz(210.0)) / 2.0) * S,
        "forend_radius_m": 0.018,
        "forend_travel_m": TRAVEL * S,
    }
    with open(os.path.join(OUT, "m1897_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    print("dims", json.dumps(dims))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    st = build(True)
    build(False)
    write_dims(st)
