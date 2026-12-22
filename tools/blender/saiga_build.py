"""Builds the Saiga-12K (12 gauge, AK action, box magazine, side-folding stock) traced from
the user's photo (the gun's LEFT side, muzzle to the left) and its sight picture.

Scale: the 430 mm barrel from the muzzle (photo x 20) to the breech gives 1.70 mm a pixel,
906 mm overall with the stock out, the published 910. The bore is the photo's row 165.

Parts: the barrel with its thread protector; the long polymer handguard (upper and lower,
the long recess down its sides, the sling loop under it) and the sight rail on top with
the front sight (a post between two ears) at its front end; the AK rear sight on the
trunnion (the leaf with its U notch); the stamped receiver (the long 12 gauge ejection
port on the right, rivets), the dust cover with its round back end and the ribbed button,
the charging handle on the right, the safety lever; the trigger guard, trigger and magazine
catch; the polymer pistol grip; the 8-round polymer box magazine; the side-folding polymer
stock (out, and folded along the right side), its hinge block and butt pad.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/saiga_build.py <dir>
Writes <dir>/saiga.glb, saiga_mag.glb and saiga_dims.json.

Game nodes: Receiver, TopCover, Barrel, Handguard, Grip, TriggerGroup, Trigger, Bolt (the
carrier in the port and the charging handle), StockOut, StockFolded, Magazine.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, from_data, join, material, prism_yz, reset, ring_loft, superellipse, sweep  # noqa: E402
from m1911_build import prism_xz  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat, ring_yz  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 1.70                      # mm per photo pixel
X0, Z0 = 273.0, 165.0         # the breech face (430 mm behind the muzzle) and the bore row
MUZZLE_Y = (X0 - 20.0) * K
SIGHT_Z = 48.5                # the notch's bottom and the post's tip over the bore
REC_HW = 16.5                 # the 12 gauge receiver: wider than the AK's
TRAVEL = 115.0                # the carrier's stroke (a 70 mm shell)
HINGE = (21.0, None)          # the stock folds to the right about a hinge at x = 21 mm


def Py(x):
    return (X0 - x) * K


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
    for y, zt, zb, hw in stations:
        rings.append([(sx, y, sz) for sx, sz in superellipse(hw, (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)])
    return ring_loft(name, rings, mat)


def revolve(name, prof, mat, n=16, x=0.0, z=0.0):
    rings = []
    for y, r in prof:
        rr = max(r, 0.05)
        rings.append([(x + rr * math.cos(2 * math.pi * i / n), y, z + rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


# ---------------------------------------------------------------- the box magazine
MAG_FRONT = [(281.0, 178.0), (280.0, 184.0), (255.0, 247.5)]     # photo: down the front edge
MAG_REAR = [(321.0, 178.0), (320.0, 184.0), (295.5, 264.0)]      # and the back edge
MAG_HW = 19.5


def magazine(poly_mat, dark):
    """The 8-round polymer box: 68 mm front to back, 39 wide, leaning forward toward the
    floor plate, a rib down each side, the feed lips on top."""
    outline = [P(*p) for p in MAG_FRONT] + [P(255.0, 247.5), P(259.0, 251.0), P(291.0, 264.0), P(295.5, 264.0)] + \
        [P(*p) for p in reversed(MAG_REAR)]
    body = prism_yz("MagBody", outline, -MAG_HW, MAG_HW, poly_mat)
    bevel(body, 2.0, 2)
    ribs = [prism_yz("MagRib%d" % sx, poly([(299.0, 190.0), (303.0, 190.0), (280.0, 255.0), (276.0, 253.5)]),
                     min(sx * (MAG_HW - 0.3), sx * (MAG_HW + 1.0)), max(sx * (MAG_HW - 0.3), sx * (MAG_HW + 1.0)), poly_mat)
            for sx in (-1, 1)]
    plate = prism_yz("MagFloor", poly([(253.5, 246.0), (257.5, 246.0), (297.0, 262.0), (296.0, 265.5), (291.0, 265.5), (253.0, 250.0)]),
                     -MAG_HW - 0.8, MAG_HW + 0.8, dark)
    bevel(plate, 0.8, 1)
    lips = box("MagLips", -9.0, 9.0, Py(316.0), Py(286.0), Pz(178.0) - 1.0, Pz(178.0) + 3.0, dark)
    return flat(join([body, plate, lips] + ribs, "Magazine"))


def stock_parts(steel, poly_mat, dark):
    """The side-folding polymer stock, out: the hinge block on the receiver's back, the
    stock (a flat-sided body, its long recess down each side, a cheek riser), the rubber
    pad. Returns the pieces (the receiver's hinge block stays on the receiver)."""
    top = [(413.0, 166.0), (458.0, 166.0), (466.0, 162.0), (548.0, 162.0), (552.0, 164.0)]
    bot = [(413.0, 187.0), (450.0, 196.0), (500.0, 210.0), (548.0, 222.0), (552.0, 222.0)]
    xs = [413.0, 420.0, 440.0, 455.0, 460.0, 464.0, 470.0, 500.0, 530.0, 548.0]
    body = loft_y("StockBody", [(Py(x), Pz(interp(top, x)), Pz(interp(bot, x)), 17.5 + (x - 413.0) * 0.02) for x in xs], poly_mat, p=4.0)
    for sx in (-1, 1):
        cut(body, prism_yz("Recess%d" % sx, poly([(432.0, 170.5), (500.0, 177.0), (500.0, 198.5), (432.0, 192.0)]),
                           sx * 16.6 - 3.0, sx * 16.6 + 3.0, poly_mat))
    pad = loft_y("ButtPad", [(Py(548.0), Pz(161.5), Pz(222.5), 21.0), (Py(553.5), Pz(162.5), Pz(222.0), 20.5)], dark, p=4.0)
    loop = ring_yz("SlingLoop", Py(545.0), Pz(196.0), 3.4, 6.0, -23.0, -21.0, steel, verts=12)
    knuckle = cyl("HingeKnuckle", 5.0, Pz(187.0), Pz(160.0), steel, verts=14)
    knuckle.rotation_euler = (math.pi / 2, 0.0, 0.0)
    knuckle.location = (HINGE[0] * S, Py(414.5) * S, 0.0)
    bpy.context.view_layer.update()
    return [body, pad, loop, knuckle]


def build():
    steel = material("SaigaSteel", (0.045, 0.047, 0.05), rough=0.5, metal=0.55)
    poly_mat = material("SaigaPolymer", (0.03, 0.03, 0.032), rough=0.75, metal=0.0)
    dark = material("SaigaDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)
    bright = material("SaigaBright", (0.6, 0.6, 0.62), rough=0.35, metal=0.85)      # the bright trigger guard (photo)

    COVER_TOP = Pz(142.5)
    COVER_LOW = Pz(160.0)
    REC_BOT = Pz(185.0)
    REC_FRONT, REC_REAR = Py(258.0), Py(406.0)

    # ---------------- receiver: the stamped box, the front trunnion, the long ejection
    # port on the right (12 gauge shells), the rear trunnion and the stock's hinge block.
    rsec = [(-REC_HW, COVER_LOW + 1.0), (REC_HW, COVER_LOW + 1.0), (REC_HW, REC_BOT + 2.5), (REC_HW - 2.5, REC_BOT),
            (-REC_HW + 2.5, REC_BOT), (-REC_HW, REC_BOT + 2.5)]
    rec = prism_xz("RecBody", rsec, REC_REAR, REC_FRONT - 8.0, steel)
    port_y0, port_y1 = Py(352.0), Py(286.0)
    cut(rec, box("PortCut", REC_HW - 5.0, REC_HW + 3.0, port_y0, port_y1, Pz(176.0), COVER_LOW + 3.0, steel))
    port_back = box("PortBack", REC_HW - 5.5, REC_HW - 4.5, port_y0, port_y1, Pz(177.0), COVER_LOW, dark)
    trun = prism_xz("Trunnion", [(-REC_HW - 0.3, Pz(146.0)), (REC_HW + 0.3, Pz(146.0)), (REC_HW + 0.3, REC_BOT + 6.0),
                                 (REC_HW - 2.5, REC_BOT + 2.0), (-REC_HW + 2.5, REC_BOT + 2.0), (-REC_HW - 0.3, REC_BOT + 6.0)],
                    Py(268.0), REC_FRONT, steel)
    hinge_block = box("HingeBlock", -REC_HW - 0.5, REC_HW + 0.5, Py(413.0), REC_REAR + 2.0, Pz(187.0), Pz(160.0), steel)
    bevel(hinge_block, 1.2, 1)
    rivets = []
    for k, (x, y) in enumerate(((290.0, 178.0), (330.0, 178.0), (355.0, 180.0), (380.0, 172.0), (395.0, 172.0), (262.0, 170.0),
                                (262.0, 178.0))):
        for sx in (-1, 1):
            rv = cyl("Rivet%d%d" % (k, sx), 1.8, 0.0, 0.6, steel, verts=8)
            rv.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            rv.location = (sx * (REC_HW + (0.3 if x < 268 else 0.0)) * S, Py(x) * S, Pz(y) * S)
            rivets.append(rv)
    # The safety lever (right side): it pivots at the back and runs forward over the slot.
    lever = prism_yz("SafetyLever", poly([(398.0, 165.0), (386.0, 164.0), (340.0, 162.0), (334.0, 162.5), (333.0, 168.5), (338.0, 169.5),
                                          (386.0, 170.0), (398.0, 170.0)]), REC_HW + 0.5, REC_HW + 2.1, steel)
    hub = cyl("SafetyHub", 6.0, 0.0, 2.2, steel, verts=12)
    hub.rotation_euler = (0.0, 0.0, -math.pi / 2)
    hub.location = ((REC_HW + 0.5) * S, Py(398.0) * S, Pz(167.0) * S)
    bpy.context.view_layer.update()
    receiver = flat(join([rec, port_back, trun, hinge_block, lever, hub] + rivets, "Receiver"))

    # ---------------- dust cover: a flat-topped arch from the rear sight back, its back
    # end rounded down, the ribbed recoil spring button (the user's sight picture).
    csec = [(-REC_HW - 0.6, COVER_LOW), (REC_HW + 0.6, COVER_LOW), (REC_HW + 0.6, COVER_TOP - 10.0), (REC_HW - 5.0, COVER_TOP - 1.6),
            (REC_HW - 9.0, COVER_TOP), (-REC_HW + 9.0, COVER_TOP), (-REC_HW + 5.0, COVER_TOP - 1.6), (-REC_HW - 0.6, COVER_TOP - 10.0)]
    cover = prism_xz("CoverBody", csec, Py(406.0), Py(268.0), steel)
    cut(cover, prism_yz("CoverRearRound", poly([(394.0, 139.0), (410.0, 139.0), (410.0, 160.0), (406.5, 158.0), (404.5, 151.0),
                                                (400.5, 145.0)]), -25.0, 25.0, steel))
    ribs = [box("CoverRib%d" % k, -6.0, 6.0, Py(300.0 + k * 22.0), Py(297.0 + k * 22.0), COVER_TOP - 0.2, COVER_TOP + 0.9, steel)
            for k in range(4)]
    button = box("SpringButton", -8.5, 8.5, Py(407.0), Py(403.0), COVER_LOW + 2.0, COVER_LOW + 11.0, steel)
    bevel(button, 1.0, 1)
    bribs = [box("ButtonRib%d" % k, -7.5, 7.5, Py(407.8), Py(406.5), COVER_LOW + 3.5 + k * 2.2, COVER_LOW + 4.5 + k * 2.2, steel)
             for k in range(3)]
    top_cover = flat(join([cover, button] + ribs + bribs, "TopCover"))

    # ---------------- rear sight on the trunnion: the block, the leaf (hinged at its front)
    # with its slider and the U notch at its back.
    REAR_Y = Py(264.0)
    rblock = box("RearBlock", -12.0, 12.0, Py(270.0), Py(256.0), COVER_TOP - 3.0, Pz(147.0), steel)
    bevel(rblock, 1.0, 1)
    leaf = prism_yz("Leaf", [(Py(254.0), Pz(147.5)), (Py(254.0), Pz(145.5)), (REAR_Y - 3.0, SIGHT_Z + 3.0), (REAR_Y - 6.0, SIGHT_Z + 3.0),
                             (REAR_Y - 6.0, Pz(147.5))], -8.0, 8.0, steel)
    cut(leaf, box("Notch", -1.3, 1.3, REAR_Y - 10.0, REAR_Y + 2.0, SIGHT_Z, SIGHT_Z + 6.0, steel))
    slider = box("Slider", -9.5, 9.5, Py(259.5), Py(256.0), Pz(147.0), SIGHT_Z - 4.0, steel)
    bevel(slider, 0.6, 1)
    rear_sight = join([rblock, leaf, slider], "RearSightParts")

    # ---------------- barrel and thread protector.
    tube = revolve("BarrelTube", [(REC_FRONT - 10.0, 12.5), (Py(250.0), 12.5), (Py(240.0), 11.2), (Py(36.0), 11.2), (Py(34.0), 12.6),
                                  (MUZZLE_Y - 1.0, 12.6), (MUZZLE_Y, 12.0)], steel, n=20)
    bore = revolve("Bore", [(MUZZLE_Y - 3.0, 9.3), (MUZZLE_Y + 0.05, 9.3)], dark, n=16)
    knurl = [revolve("Knurl%d" % k, [(Py(32.0 - k * 4.0), 12.6), (Py(31.0 - k * 4.0), 13.0), (Py(30.0 - k * 4.0), 12.6)], steel, n=20)
             for k in range(3)]
    barrel = flat(join([tube, bore] + knurl, "Barrel"))

    # ---------------- handguard: the polymer piece round the barrel and the gas block from
    # the trunnion to the rounded nose, its recess and the parting line; the sight rail on top
    # with the front sight (a post between two ears) at its front end; the sling loop.
    st = [(Py(258.5), Pz(141.0), Pz(180.5), 21.0), (Py(250.0), Pz(140.5), Pz(180.5), 21.0), (Py(150.0), Pz(140.5), Pz(180.0), 20.5),
          (Py(137.0), Pz(141.0), Pz(178.5), 20.0), (Py(132.0), Pz(143.0), Pz(175.0), 18.5), (Py(129.5), Pz(147.0), Pz(170.0), 15.0)]
    hg = loft_y("HandguardBody", st, poly_mat, p=3.0, n=22)
    for sx in (-1, 1):
        cut(hg, prism_yz("HgRecess%d" % sx, poly([(150.0, 160.5), (222.0, 160.5), (222.0, 167.5), (150.0, 167.5)]), sx * 20.4 - 3.0,
                         sx * 20.4 + 3.0, poly_mat))
        cut(hg, box("HgSplit%d" % sx, sx * 20.6 - 2.0, sx * 20.6 + 2.0, Py(256.0), Py(133.0), Pz(150.6), Pz(149.6), poly_mat))
    rail = box("SightRail", -7.0, 7.0, Py(258.0), Py(136.0), Pz(141.0) - 1.0, Pz(138.5), steel)
    slots = [box("RailSlot%d" % k, -7.5, 7.5, Py(156.0 + k * 30.0), Py(153.0 + k * 30.0), Pz(138.5) - 1.2, Pz(138.5) + 0.2, steel)
             for k in range(4)]
    for sl in slots:
        cut(rail, sl)
    FRONT_Y = Py(135.0)
    fbase = box("FrontBase", -8.0, 8.0, FRONT_Y - 5.0, FRONT_Y + 5.0, Pz(141.0) - 1.0, Pz(137.5), steel)
    bevel(fbase, 0.8, 1)
    ears = [box("FrontEar%d" % sx, min(sx * 5.4, sx * 7.0), max(sx * 5.4, sx * 7.0), FRONT_Y - 4.0, FRONT_Y + 4.0, Pz(138.0), SIGHT_Z + 2.0, steel)
            for sx in (-1, 1)]
    post = box("Post", -1.0, 1.0, FRONT_Y - 1.2, FRONT_Y + 1.2, Pz(138.0), SIGHT_Z, steel)
    loop = ring_yz("HgSlingLoop", Py(156.0), Pz(182.5), 2.6, 4.6, -3.0, 3.0, steel, verts=12)
    loop_base = box("HgLoopBase", -4.0, 4.0, Py(160.0), Py(152.0), Pz(181.0), Pz(179.5), steel)
    handguard = flat(join([hg, rail, fbase, post, loop, loop_base, rear_sight] + ears, "Handguard"))

    # ---------------- pistol grip (polymer, grooved), trigger guard, trigger, mag catch.
    gpts = [(365.5, 185.0), (401.0, 185.0), (404.0, 199.0), (408.0, 220.0), (412.0, 239.0), (410.0, 246.0), (404.0, 249.0),
            (389.0, 251.0), (384.0, 240.0), (378.0, 222.0), (372.0, 205.0), (367.0, 193.0)]
    grip = prism_yz("GripBody", poly(gpts), -14.5, 14.5, poly_mat)
    bevel(grip, 2.6, 2)
    for k in range(5):
        for sx in (-1, 1):
            gx = 379.0 + k * 4.6
            cut(grip, prism_yz("GripGroove%d%d" % (k, sx), poly([(gx, 204.0), (gx + 1.6, 204.0), (gx + 7.6, 244.0), (gx + 6.0, 244.0)]),
                               sx * 13.8 - 1.5, sx * 13.8 + 1.5, poly_mat))
    grip = flat(join([grip], "Grip"))
    guard = sweep("Guard", [P(334.0, 184.0), P(334.0, 202.0), P(337.0, 207.0), P(363.0, 207.0), P(366.5, 203.0), P(366.5, 184.0)],
                  10.0, 3.2, bright)
    catch = prism_yz("MagCatch", poly([(322.0, 184.5), (328.0, 184.5), (330.0, 196.0), (334.0, 205.0), (328.5, 205.5), (324.5, 196.0)]),
                     -5.0, 5.0, steel)
    tgroup = flat(join([guard, catch], "TriggerGroup"))
    trigger = sweep("Trigger", [P(353.0, 184.0), P(354.5, 191.0), P(353.0, 196.0), P(349.0, 199.0)], 5.0, 3.0, steel)
    pivot(trigger, (0.0, Py(353.0), Pz(185.0)))

    # ---------------- carrier in the port, charging handle at the front right (forward).
    flank = box("CarrierFlank", REC_HW - 4.4, REC_HW - 2.5, port_y0 + 2.0, port_y1 - 1.0, Pz(175.0), COVER_LOW - 1.5, dark)
    bolt_face = box("BoltFace", -REC_HW + 4.0, REC_HW - 4.4, port_y1 - 12.0, port_y1 - 1.0, Pz(175.0), Pz(162.0), steel)
    handle_arm = box("HandleArm", REC_HW - 1.0, REC_HW + 9.0, Py(276.0), Py(270.0), Pz(160.0), Pz(156.0), steel)
    knob = cyl("HandleKnob", 5.0, 0.0, 10.0, steel, verts=12)
    knob.rotation_euler = (0.0, 0.0, -math.pi / 2)
    knob.location = ((REC_HW + 7.0) * S, Py(273.0) * S, Pz(158.0) * S)
    bpy.context.view_layer.update()
    bolt = flat(join([flank, bolt_face, handle_arm, knob], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- the stock: out, and folded along the right side (turned half round
    # the hinge at the receiver's back right corner).
    out_parts = stock_parts(steel, poly_mat, dark)
    stock_out = flat(join(out_parts, "StockOut"))
    fold_parts = stock_parts(steel, poly_mat, dark)
    stock_fold = flat(join(fold_parts, "StockFolded"))
    hy = Py(414.5)
    for v in stock_fold.data.vertices:
        x, y = v.co.x / S, v.co.y / S
        v.co.x = (2.0 * (HINGE[0] + 2.5) - x) * S
        v.co.y = (2.0 * hy - y) * S
    stock_fold.data.flip_normals()

    mag = magazine(poly_mat, dark)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (REC_HW + 2.0, (port_y0 + port_y1) / 2.0, Pz(168.0)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(365.5, 185.0)
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(553.5)) / 25.4,
        "folded_length_in": (MUZZLE_Y - Py(413.0)) / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "muzzle_y": MUZZLE_Y * S,
        "travel_m": TRAVEL * S,
        "rec_top_m": COVER_TOP * S,
        # The support hand holds the handguard's middle (its flat sides 42 mm apart).
        "handguard_y": [Py(200.0) * S, Py(240.0) * S],
        "rail_top_m": Pz(140.5) * S,
        "forend_center_z_m": ((Pz(140.5) + Pz(180.0)) / 2.0) * S,
        "grip_width_m": 0.029,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 20.0, "depth": 44.0},
        "selector": [0.0, Py(340.0) * S, Pz(165.0) * S],
        "trigger_face": [Py(354.5) * S, Pz(192.0) * S],
        "magazine_top": [0.0, Py(300.5) * S, Pz(184.0) * S],
    }
    return dims, mag


if __name__ == "__main__":
    reset()
    dims, mag = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Saiga-12K: {tris} tris")
    with open(os.path.join(ASSET_DIR, "saiga_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "saiga.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min(v.co[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in mag.data.vertices) for i in range(3)]
    for v in mag.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "saiga_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote saiga.glb, saiga_mag.glb", json.dumps(dims))
