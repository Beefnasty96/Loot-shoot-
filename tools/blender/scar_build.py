"""Builds the FN SCAR-L (5.56 NATO, select fire, side-folding stock) traced from the user's
photo (the gun's LEFT side, muzzle to the left, 588 x 210) and their sight picture.

Scale: 1.62 mm a photo pixel, from the STANAG magazine (its 107 mm below the well is 66
pixels). The breech face is 22 mm behind the magazine's front (as on the M4), photo x
273.6; the bore is the photo's row 62. The photo's barrel is the 14.5 in Mk 16; the user's
sheet gives 16 in (the civilian SCAR 16S, 7.2 lb), so the barrel runs out 16 in from the
breech and everything else is the photo's.

Parts: the aluminium upper (the full-length Picatinny rail on top, side and bottom rails up
front, the slots down both sides, the long charging-handle slot, the ejection port and brass
deflector on the right, the front cap); the polymer lower (magazine well, trigger guard,
pistol grip); the barrel, gas block with its regulator, and the SCAR flash hider (its own
part: fh_scar.glb, modelled from the thread shoulder); the folding sights: a hooded front
post (a ring round the post, as in the sight picture) and the rear aperture with its ears
and drums; the charging handle (left, reciprocating with the carrier); the selector; the
side-folding stock (out, and folded along the right side) with its cheek piece and butt pad;
our STANAG (stanag_build.py) seated in the well.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face at
Y = 0. Run: python3 -I tools/blender/scar_build.py <repo_root>
Writes assets/weapons/scar/scar.glb, scar_dims.json and assets/weapons/parts/fh_scar.glb.

Game nodes: Upper, Lower, Barrel, Grip, Trigger, Selector, Bolt (the carrier in the port and
the charging handle), SightLeafFront, SightLeafRear (they fold flat when an optic is up),
StockOut, StockFolded, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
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
import stanag_build  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "scar")
K = 1.62                      # mm per photo pixel
X0, Z0 = 273.6, 62.0          # the breech face and the bore row
BARREL = 16.0 * 25.4          # the crown
THREAD = 13.0                 # 1/2-28 thread ahead of the shoulder
SIGHT_Z = 86.0                # the aperture's centre and the post's tip over the bore (photo: hood row 6.4, peep row 10)
UP_HW = 24.0                  # the upper's half width
RAIL_TOP = 48.1               # the Picatinny rail's top
UP_TOP = 42.6
UP_BOT = -13.0
TRAVEL = 95.0                 # the carrier's stroke
HINGE_X = 22.0                # the stock folds to the right about a hinge at x = 22 mm
EYE_BACK = 150.0              # eye behind the rear aperture, stock out (the sight picture: the rear sight, 36 mm
                              # across, is about 9 times the front hood's width)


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


def picatinny(name, y0, y1, hw, z0, h, mat, axis="top"):
    """A rail: the body and its cross slots (5.2 mm every 10 mm). axis top / bottom / left / right."""
    if axis in ("top", "bottom"):
        zb, zt = (z0, z0 + h) if axis == "top" else (z0 - h, z0)
        body = prism_xz(name, [(-hw, zb), (hw, zb), (hw, zt - 1.2), (hw - 1.6, zt), (-hw + 1.6, zt), (-hw, zt - 1.2)] if axis == "top" else
                        [(-hw, zt), (hw, zt), (hw, zb + 1.2), (hw - 1.6, zb), (-hw + 1.6, zb), (-hw, zb + 1.2)], y0, y1, mat)
        face = zt if axis == "top" else zb
        sl = [box("%s_s%d" % (name, k), -hw - 1, hw + 1, y, y + 5.2, face - 1.6, face + 1.6, mat)
              for k, y in enumerate(frange(y0 + 3.0, y1 - 6.0, 10.0))]
    else:
        sx = 1 if axis == "right" else -1
        xa, xb = (z0, z0 + h)
        body = prism_yz(name, [(y0, -hw), (y1, -hw), (y1, hw), (y0, hw)], sx * xa, sx * xb, mat)
        sl = [box("%s_s%d" % (name, k), min(sx * (xb - 1.6), sx * (xb + 1)), max(sx * (xb - 1.6), sx * (xb + 1)), y, y + 5.2, -hw - 1, hw + 1, mat)
              for k, y in enumerate(frange(y0 + 3.0, y1 - 6.0, 10.0))]
    if sl:
        cut(body, join(sl, name + "_slots"))
    return body


def frange(a, b, step):
    out = []
    while a <= b:
        out.append(a)
        a += step
    return out


# ---------------------------------------------------------------- the stock
STOCK_TOP = [(405.0, 35.0), (430.0, 40.0), (467.0, 44.0), (489.0, 49.0), (491.0, 50.0), (550.0, 50.0)]
STOCK_BOT = [(405.0, 88.0), (475.0, 88.0), (512.0, 90.0), (522.0, 103.0), (533.0, 122.0), (543.0, 131.0), (550.0, 135.5)]


def stock_parts(tan, dark):
    xs = [405.0, 412.0, 430.0, 450.0, 467.0, 480.0, 489.0, 491.0, 500.0, 512.0, 518.0, 522.0, 528.0, 533.0, 540.0, 545.0, 550.0]
    body = loft_y("StockBody", [(Py(x), Pz(interp(STOCK_TOP, x)), Pz(interp(STOCK_BOT, x)), 19.0 - (x - 405.0) * 0.012) for x in xs],
                  tan, p=4.0, n=24)
    for sx in (-1, 1):   # the long recess down each side of the cheek piece, the window by the butt
        cut(body, prism_yz("StRecess%d" % sx, poly([(414.0, 52.0), (486.0, 54.0), (486.0, 80.0), (414.0, 80.0)]), sx * 18.2 - 3.0, sx * 18.2 + 3.0, tan))
    cut(body, prism_yz("StWindow", poly([(530.0, 70.0), (548.0, 70.0), (548.0, 80.0), (530.0, 80.0)]), -30.0, 30.0, dark))
    pad = prism_yz("ButtPad", poly([(549.0, 47.5), (562.0, 46.5), (565.5, 50.0), (566.0, 80.0), (567.0, 120.0), (567.5, 137.0), (563.0, 140.0),
                                    (551.0, 139.0), (551.5, 100.0), (550.5, 60.0)]), -20.0, 20.0, dark)
    bevel(pad, 1.6, 2)
    latch = box("FoldLatch", -19.5, 19.5, Py(422.0), Py(413.0), Pz(60.0), Pz(51.0), dark)
    bevel(latch, 1.0, 1)
    knuckle = cyl("HingeKnuckle", 5.0, Pz(88.0), Pz(36.0), tan, verts=14)
    knuckle.rotation_euler = (math.pi / 2, 0.0, 0.0)
    knuckle.location = (HINGE_X * S, Py(406.0) * S, 0.0)
    return [body, pad, latch, bake(knuckle)]


# ---------------------------------------------------------------- the flash hider (its own part)
def flash_hider(dark):
    """The SCAR's flash hider: a closed tube with six long slots, from the thread shoulder."""
    tube = revolve("FHTube", [(0.0, 9.6), (4.0, 10.4), (52.0, 10.4), (54.0, 9.8), (55.0, 9.0)], dark, n=18)
    bore = revolve("FHBore", [(52.0, 6.2), (55.05, 6.2)], material("FHInside", (0.01, 0.01, 0.01), rough=0.9, metal=0.0), n=12)
    slots = []
    for k in range(6):
        a = 2 * math.pi * (k + 0.5) / 6
        s = box("FHSlot%d" % k, -1.3, 1.3, 16.0, 47.0, 7.0, 12.0, dark)
        s.rotation_euler = (0.0, a, 0.0)
        slots.append(bake(s))
    cut(tube, join(slots, "FHSlots"))
    return flat(join([tube, bore], "FlashHider"))


def build():
    tan = material("ScarFDE", (0.42, 0.33, 0.21), rough=0.7, metal=0.05)          # flat dark earth
    tan_al = material("ScarFDEAlu", (0.40, 0.32, 0.205), rough=0.55, metal=0.2)   # the anodised upper
    dark = material("ScarBlack", (0.03, 0.03, 0.032), rough=0.55, metal=0.45)
    inside = material("ScarInside", (0.01, 0.01, 0.011), rough=0.8, metal=0.2)
    steel = material("ScarSteel", (0.07, 0.07, 0.075), rough=0.45, metal=0.65)

    UP_FRONT, UP_REAR = Py(139.0), Py(392.0)

    # ---------------- upper: the extruded body (a chamfered box), the top rail its whole
    # length, the front cap, the slots down both sides, the ejection port and deflector.
    usec = [(-UP_HW, UP_BOT), (UP_HW, UP_BOT), (UP_HW, UP_TOP - 4.0), (UP_HW - 4.0, UP_TOP), (-UP_HW + 4.0, UP_TOP), (-UP_HW, UP_TOP - 4.0)]
    upper = prism_xz("UpperBody", usec, UP_REAR, UP_FRONT, tan_al)
    cut(upper, prism_yz("FrontChamfer", [(UP_FRONT - 6.0, UP_TOP + 2), (UP_FRONT + 2, UP_TOP + 2), (UP_FRONT + 2, UP_TOP - 8.0)], -40, 40, tan_al))
    for x0, x1 in ((146.0, 152.0), (160.0, 174.0), (180.0, 198.0), (201.0, 215.0), (222.0, 311.0)):
        for sx in (-1, 1):   # one at a time: a joined cutter of separate pieces doesn't cut cleanly
            cut(upper, prism_yz("Slot%d%d" % (int(x0), sx), poly([(x0, 41.7), (x1, 41.7), (x1 + 1.5, 43.4), (x1, 45.0), (x0, 45.0), (x0 - 1.5, 43.4)]),
                                min(sx * (UP_HW - 2.0), sx * (UP_HW + 2.0)), max(sx * (UP_HW - 2.0), sx * (UP_HW + 2.0)), inside))
    port_y0, port_y1 = Py(302.0), Py(268.0)
    cut(upper, box("PortCut", UP_HW - 6.0, UP_HW + 3.0, port_y0, port_y1, Pz(65.0), Pz(50.0), inside))
    port_back = box("PortBack", UP_HW - 6.5, UP_HW - 5.5, port_y0, port_y1, Pz(65.5), Pz(49.5), inside)
    deflector = prism_xz("Deflector", [(UP_HW - 0.5, Pz(64.0)), (UP_HW + 5.5, Pz(62.0)), (UP_HW + 5.5, Pz(48.0)), (UP_HW - 0.5, Pz(46.0))],
                         port_y0 - 9.0, port_y0 - 1.0, tan_al)
    bevel(deflector, 1.0, 1)
    top_rail = picatinny("TopRail", UP_REAR + 1.0, UP_FRONT - 0.5, 10.6, UP_TOP - 0.5, RAIL_TOP - UP_TOP + 0.5, dark)
    bot_rail = picatinny("BottomRail", Py(247.0), UP_FRONT - 1.0, 10.6, UP_BOT + 0.5, UP_BOT - Pz(80.0) + 0.5, dark, axis="bottom")
    side_rails = [picatinny("SideRail%d" % sx, Py(203.0), UP_FRONT - 1.0, 10.0, UP_HW - 0.5, 6.0, dark, axis="right" if sx > 0 else "left")
                  for sx in (-1, 1)]
    front_cap = prism_xz("FrontCap", [(-UP_HW + 1.0, UP_BOT + 1.0), (UP_HW - 1.0, UP_BOT + 1.0), (UP_HW - 1.0, UP_TOP - 8.0),
                                      (UP_HW - 6.0, UP_TOP - 3.0), (-UP_HW + 6.0, UP_TOP - 3.0), (-UP_HW + 1.0, UP_TOP - 8.0)],
                         UP_FRONT - 0.5, UP_FRONT + 2.5, dark)
    hinge_block = box("HingeBlock", -UP_HW, UP_HW, Py(405.0), UP_REAR + 1.0, Pz(89.0), Pz(32.5), tan)
    bevel(hinge_block, 1.5, 2)
    pins = []
    for k, (x, y) in enumerate(((305.0, 64.0), (323.0, 61.0), (358.0, 60.0), (365.0, 61.0), (372.0, 61.0))):
        for sx in (-1, 1):
            pins.append(cyl_x("Pin%d%d" % (k, sx), 2.2, min(sx * UP_HW, sx * (UP_HW + 0.8)), max(sx * UP_HW, sx * (UP_HW + 0.8)), Py(x), Pz(y),
                              dark, verts=10))
    upper = flat(join([upper, port_back, deflector, top_rail, bot_rail, front_cap, hinge_block] + side_rails + pins, "Upper"))

    # ---------------- lower: the polymer receiver with the magazine well, its flared lip,
    # the trigger guard, the bolt catch and magazine release.
    LO_HW = 21.0
    low = prism_yz("LowerBody", poly([(252.0, 69.0), (254.0, 80.0), (260.0, 90.0), (264.5, 100.0), (266.0, 104.0), (309.0, 104.0), (310.0, 97.0),
                                      (350.0, 96.0), (392.0, 97.0), (400.0, 92.0), (405.0, 88.0), (405.0, 69.0)]), -LO_HW, LO_HW, tan)
    bevel(low, 1.5, 2)
    well = prism_yz("WellLip", poly([(263.0, 100.0), (266.5, 110.5), (309.0, 110.5), (309.5, 103.0)]), -LO_HW - 1.0, LO_HW + 1.0, tan)
    bevel(well, 1.2, 2)
    cut(well, box("WellHole", -13.0, 13.0, Py(309.0) + 2.0, Py(264.0) - 2.0, Pz(115.0), Pz(100.0), inside))
    guard = sweep("Guard", poly([(306.0, 98.0), (306.5, 111.0), (310.0, 115.5), (344.0, 115.5), (349.0, 111.0), (350.0, 98.0)]), 13.0, 3.8, tan)
    catch = box("BoltCatch", -LO_HW - 1.6, -LO_HW + 0.2, Py(313.0), Py(292.0), Pz(90.0), Pz(78.0), dark)
    bevel(catch, 0.8, 1)
    release = cyl_x("MagRelease", 4.0, LO_HW - 0.2, LO_HW + 2.0, Py(312.0), Pz(92.0), dark)
    lower = flat(join([low, well, guard, catch, release], "Lower"))

    grip = prism_yz("GripBody", poly([(350.0, 97.0), (354.0, 110.0), (360.0, 125.0), (364.0, 138.0), (366.5, 150.0), (365.0, 155.5), (368.0, 158.5),
                                      (400.0, 157.5), (403.5, 153.0), (402.0, 147.0), (398.0, 130.0), (394.0, 113.0), (392.0, 97.0)]), -14.5, 14.5, tan)
    bevel(grip, 2.8, 2)
    grip = flat(join([grip], "Grip"))
    trigger = sweep("Trigger", poly([(336.0, 95.0), (338.5, 102.0), (337.5, 108.0), (333.5, 112.5)]), 5.0, 3.0, dark)
    pivot(trigger, (0.0, Py(336.0), Pz(96.0)))
    flat(trigger)
    sel_c = (Py(352.5), Pz(82.0))
    sel = []
    for sx in (-1, 1):
        hub = cyl_x("SelHub%d" % sx, 4.5, min(sx * LO_HW, sx * (LO_HW + 2.2)), max(sx * LO_HW, sx * (LO_HW + 2.2)), sel_c[0], sel_c[1], dark)
        lever = box("SelLever%d" % sx, min(sx * (LO_HW + 0.8), sx * (LO_HW + 2.6)), max(sx * (LO_HW + 0.8), sx * (LO_HW + 2.6)),
                    sel_c[0], sel_c[0] + 15.0, sel_c[1] - 2.2, sel_c[1] + 2.2, dark)
        sel += [hub, lever]
    selector = flat(join(sel, "Selector"))
    pivot(selector, (0.0, sel_c[0], sel_c[1]))

    # ---------------- barrel, gas block with the regulator on the left.
    tube = revolve("BarrelTube", [(0.0, 12.0), (Py(140.0), 12.0), (Py(140.0) + 1.0, 9.2), (Py(112.0), 9.2), (Py(112.0) + 2.0, 8.2),
                                  (BARREL - THREAD, 8.2), (BARREL - THREAD + 0.1, 6.3), (BARREL, 6.3)], steel, n=18)
    gas = prism_xz("GasBlock", [(-12.0, -11.0), (12.0, -11.0), (12.0, 28.0), (9.0, 38.0), (-9.0, 38.0), (-12.0, 28.0)], UP_FRONT + 2.0, Py(112.0), dark)
    bevel(gas, 1.2, 1)
    reg = cyl_x("Regulator", 6.0, -18.0, -11.5, Py(118.0), Pz(46.0), dark, verts=14)
    regtab = box("RegulatorTab", -19.0, -17.0, Py(121.0), Py(115.0), Pz(46.0) - 8.5, Pz(46.0) + 8.5, dark)
    barrel = flat(join([tube, gas, reg, regtab], "Barrel"))

    # ---------------- the front sight: a folding tower with a ring round the post (it folds
    # back flat onto the gas block when an optic is up).
    FRONT_Y = Py(128.0)
    fbase = box("FrontBase", -9.0, 9.0, Py(137.0), Py(120.0), 37.0, 43.0, dark)
    bevel(fbase, 1.0, 1)
    # (the photo: 22 mm front to back at the foot, 13 under the hood; the sight picture: about
    # 1.25 hoods across under the hood, widening into the base)
    tower = prism_yz("FrontTower", [(FRONT_Y - 11.0, 42.5), (FRONT_Y + 11.0, 42.5), (FRONT_Y + 6.5, 56.0), (FRONT_Y + 6.5, SIGHT_Z - 6.0),
                                    (FRONT_Y - 6.5, SIGHT_Z - 6.0), (FRONT_Y - 6.5, 56.0)], -12.0, 12.0, dark)
    for sx in (-1, 1):
        cut(tower, prism_xz("TowerTaper%d" % sx, [(sx * 12.5, 50.0), (sx * 12.5, SIGHT_Z), (sx * 8.0, SIGHT_Z), (sx * 8.0, 57.0)],
                            FRONT_Y - 20.0, FRONT_Y + 20.0, dark))
    bevel(tower, 1.0, 1)
    hood = ring_xz("FrontHood", FRONT_Y, SIGHT_Z, 4.7, 6.6, FRONT_Y - 5.0, FRONT_Y + 5.0, dark, n=20)
    post = box("FrontPost", -0.8, 0.8, FRONT_Y - 1.0, FRONT_Y + 1.0, SIGHT_Z - 5.5, SIGHT_Z, dark)
    front_leaf = flat(join([tower, hood, post], "SightLeafFront"))
    pivot(front_leaf, (0.0, FRONT_Y - 11.0, 42.5))

    # ---------------- the rear sight: a base on the rail with drums each side, the leaf with
    # its aperture and ears (it folds forward flat onto the rail).
    REAR_Y = Py(378.0)
    rbase = box("RearBase", -12.0, 12.0, Py(388.0), Py(363.0), RAIL_TOP - 0.5, RAIL_TOP + 5.0, dark)
    bevel(rbase, 1.0, 1)
    drum_r = cyl_x("RearDrumR", 7.0, 11.5, 18.0, REAR_Y - 2.0, RAIL_TOP + 7.0, dark, verts=16)
    drum_l = cyl_x("RearDrumL", 6.0, -18.0, -11.5, REAR_Y - 2.0, RAIL_TOP + 7.0, dark, verts=14)
    # The leaf: a low body with low ears, everything well under the eye line (the sight
    # picture: the rear sight's top is 20 mm under it), and the peep on its thin stem.
    leaf = prism_yz("RearLeaf", [(REAR_Y - 5.0, RAIL_TOP + 5.0), (REAR_Y + 5.0, RAIL_TOP + 5.0), (REAR_Y + 3.5, SIGHT_Z - 18.0),
                                 (REAR_Y - 3.5, SIGHT_Z - 18.0)], -5.5, 5.5, dark)
    ears = [prism_yz("RearEar%d" % sx, [(REAR_Y - 6.0, RAIL_TOP + 5.0), (REAR_Y + 6.0, RAIL_TOP + 5.0), (REAR_Y + 3.0, RAIL_TOP + 15.0),
                                        (REAR_Y - 4.0, RAIL_TOP + 15.0)], min(sx * 7.5, sx * 10.5), max(sx * 7.5, sx * 10.5), dark) for sx in (-1, 1)]
    rear_leaf = flat(join([leaf] + ears, "SightLeafRear"))
    pivot(rear_leaf, (0.0, REAR_Y + 6.0, RAIL_TOP + 5.0))
    # The peep and its stem are their own node: up close a peep is out of focus and you look
    # straight through it, so the first-person gun hides it while you're on the sights.
    ring = ring_xz("PeepRing", REAR_Y, SIGHT_Z, 2.0, 4.0, REAR_Y - 1.5, REAR_Y + 1.5, dark, n=16)
    stem = box("PeepStem", -1.8, 1.8, REAR_Y - 1.5, REAR_Y + 1.5, SIGHT_Z - 18.5, SIGHT_Z - 3.6, dark)
    peep = flat(join([ring, stem], "Peep"))
    peep.data.transform(Matrix.Translation(-rear_leaf.location))    # into the leaf's space (it rides on the leaf)
    peep.parent = rear_leaf
    flat(join([fbase, rbase, drum_r, drum_l], "SightBases"))

    # ---------------- the carrier in the port, and the charging handle on the left (it
    # rides with the carrier: folded down along the side, its stem in the long slot).
    carrier = box("Carrier", UP_HW - 10.0, UP_HW - 6.5, port_y0 + 2.0, port_y1 - 2.0, Pz(64.0), Pz(51.0), steel)
    bolt_face = box("BoltFace", -6.0, UP_HW - 6.5, port_y1 - 10.0, port_y1 - 2.0, Pz(62.0), Pz(53.0), steel)
    stem = box("CHStem", -UP_HW - 4.0, -UP_HW + 3.0, Py(250.0), Py(242.0), Pz(45.0), Pz(42.0), dark)
    arm = prism_yz("CHArm", poly([(240.0, 45.0), (250.0, 45.0), (252.0, 58.0), (262.0, 60.0), (262.0, 65.0), (240.0, 65.0), (236.0, 62.0)]),
                   -UP_HW - 6.0, -UP_HW - 2.0, dark)
    bevel(arm, 1.0, 1)
    bolt = flat(join([carrier, bolt_face, stem, arm], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- the stock: out, and folded along the right side.
    stock_out = flat(join(stock_parts(tan, dark), "StockOut"))
    stock_fold = flat(join(stock_parts(tan, dark), "StockFolded"))
    hy = Py(406.0)
    for v in stock_fold.data.vertices:     # turned half round the hinge's axis (x = HINGE_X, y = hy)
        x, y = v.co.x / S, v.co.y / S
        v.co.x = (2.0 * HINGE_X - x) * S
        v.co.y = (2.0 * hy - y) * S

    # ---------------- the STANAG, seated: lips 8 mm under the bore, its front 22 mm ahead of the breech.
    mag = stanag_build.build_stanag(os.path.join(OUT, "textures"))
    mag.name = "Magazine"
    mag.location = (0.0, (22.0 - 31.5) * S, -8.0 * S)

    empty("Muzzle", (0.0, BARREL, 0.0))
    empty("EjectionPort", (UP_HW + 2.0, (port_y0 + port_y1) / 2.0, Pz(57.0)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(350.0, 97.0)
    dims = {
        "barrel_in": BARREL / 25.4,
        "overall_length_in": (BARREL + 42.0 - Py(567.5)) / 25.4,
        "folded_length_in": (BARREL + 42.0 - Py(405.0)) / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "eye_m": [0.0, (REAR_Y - EYE_BACK) * S, SIGHT_Z * S],
        "muzzle_y": BARREL * S,
        "thread_shoulder_y": (BARREL - THREAD) * S,
        "travel_m": TRAVEL * S,
        "rec_top_m": RAIL_TOP * S,
        "rail_top_m": RAIL_TOP * S,
        "bottom_rail_m": Pz(80.0) * S,
        # The support hand holds the handguard ahead of the magazine well.
        "handguard_y": [Py(215.0) * S, Py(170.0) * S],
        "forend_center_z_m": ((UP_TOP + Pz(80.0)) / 2.0) * S,
        "grip_width_m": 0.029,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 19.0, "depth": 46.0},
        "selector": [0.0, sel_c[0] * S, sel_c[1] * S],
        "trigger_face": [Py(338.5) * S, Pz(103.0) * S],
        "magazine_top": [0.0, (22.0 - 31.5) * S, -8.0 * S],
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
    print(f"SCAR-L: {tris} tris")
    with open(os.path.join(OUT, "scar_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "scar.glb"), export_format="GLB", export_apply=True, export_yup=True)
    # The flash hider on its own, from its thread shoulder.
    reset()
    fh = flash_hider(material("ScarBlack", (0.03, 0.03, 0.032), rough=0.55, metal=0.45))
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "parts", "fh_scar.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    print("wrote scar.glb, fh_scar.glb", json.dumps(dims))
