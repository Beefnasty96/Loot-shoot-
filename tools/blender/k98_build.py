"""Builds the Mauser Karabiner 98k (7.92x57 Mauser), traced from the user's photo of its LEFT
side (muzzle to the left, 547 x 365), turned 0.57 degrees about (290, 157.3) so the bore
lies level (the photo is a hair nose-down). Its other two photos (the right side, and the
rifle at an angle) give the bolt handle, the hood over the front sight and the nose cap.

Scale: 2.461 mm a photo pixel (1,110 mm, 43.7 in overall: 451 pixels from the butt plate
at x 503 to the muzzle at x 52). The breech face 600 mm (23.6 in) behind the muzzle, at
photo x 296 inside the receiver ring; the bore on the levelled photo's row 157.

Parts: the walnut stock in one piece with its upper handguard (the semi-pistol grip, the
comb, the steel butt plate, the sling slot through the butt and the disc on each side);
the receiver (the front ring, the walls with the thumb cut on the left for stripper clips,
the rear bridge with its clip guide, the tang); the barrel, stepped at the shank and
tapering to the muzzle; the tangent rear sight (base, leaf, slider and the V notch at the
leaf's back) ahead of the ring; the front post (an inverted V, "barleycorn") in its hood
on a base at the muzzle; the nose cap with the bayonet lug, the upper and lower bands (a
sling loop on the lower band's left), the cleaning rod under the barrel; the bottom metal
(floor plate, trigger guard) and the trigger; the bolt (body, extractor, the handle turned
down to a round knob on the right) and the bolt sleeve (the wing safety, laid over to the
left: "fire", and the cocking piece).

Units are mm while building; +Y is the muzzle, +Z up, +X right (the bolt handle), the bore
on the Y axis, the breech face at Y = 0. Run: python3 -I tools/blender/k98_build.py <repo>
Writes assets/weapons/k98/k98.glb and k98_dims.json.

Game nodes: Stock, Receiver, Barrel (with both sights, the bands, the nose cap, the
cleaning rod), Bolt (turns 90 degrees about the bore and runs back; pivot on the bore at
the bolt face), Shroud (the bolt sleeve and safety: runs back, doesn't turn), TriggerGuard,
Trigger. Markers: Muzzle, EjectionPort, SightFront (the post's tip), SightRear (the
bottom of the notch).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cyl, from_data, join, material, reset, ring_loft, smooth, superellipse, sweep  # noqa: E402
from m1911_build import cut, prism_xz, prism_yz  # noqa: E402   (cut: the cut faces take the cutter's material)
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat, ring_yz  # noqa: E402
from r700_build import handle_sweep, sphere_ish  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "k98")
K = 2.461                     # mm per photo pixel
X0, Z0 = 296.0, 157.0         # the breech face and the bore row (levelled photo)
MUZZLE_Y = (X0 - 52.0) * K    # 600 mm
BOLT_R = 8.9                  # the bolt body: 0.70 in
BOLT_TRAVEL = 95.0            # the bolt runs back past an 82 mm round
BOLT_LIFT = 90.0              # a Mauser bolt turns a quarter turn
NOTCH_Z = 21.6                # the top of the rear sight's notch plate (its shoulders): the post's tip sits level with them ("gestrichen Korn")
POST_Z = 22.6                 # the tip of the front post


def Py(x):
    """Photo column -> mm forward of the breech (the muzzle is to the photo's left)."""
    return (X0 - x) * K


def Pz(y):
    return (Z0 - y) * K


def P(x, y):
    return (Py(x), Pz(y))


def poly(pts):
    return [P(x, y) for x, y in pts]


def interp(table, x):
    table = sorted(table)
    if x <= table[0][0]:
        return table[0][1]
    for (xa, va), (xb, vb) in zip(table, table[1:]):
        if xa <= x <= xb:
            return va + (vb - va) * ((x - xa) / (xb - xa) if xb > xa else 0.0)
    return table[-1][1]


def revolve(name, prof, mat, n=20, x=0.0, z=0.0):
    """A body turned about an axis along Y through (x, z): prof = [(y, r)]."""
    rings = []
    for y, r in prof:
        rr = max(r, 0.05)
        rings.append([(x + rr * math.cos(2 * math.pi * i / n), y, z + rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


def collar(name, x0, x1, top, bot, hw, mat, p=2.5, n=28):
    """A band round barrel and wood: a rounded section from photo row top to bot, hw mm wide each side."""
    zt, zb = Pz(top), Pz(bot)
    ob = prism_xz(name, superellipse(hw, (zt - zb) / 2.0, (zt + zb) / 2.0, p, n), Py(x1), Py(x0), mat)
    bevel(ob, 0.7, 1)
    return ob


def lofted(name, xs, top, bot, half, mat, p=2.5, n=24):
    rings = []
    for x in sorted(xs, reverse=True):          # butt first: y rising
        zt, zb = Pz(top(x)), Pz(bot(x))
        rings.append([(sx, Py(x), sz) for sx, sz in superellipse(half(x), (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)])
    return ring_loft(name, rings, mat)


def arch(name, cx, cz, r_in, r_out, z_foot, y0, y1, mat, n=20):
    """A hood: a half ring over (cx, cz) from r_in to r_out, its legs straight down to z_foot,
    extruded along Y from y0 to y1."""
    path_o, path_i = [(cx + r_out, z_foot)], [(cx + r_in, z_foot)]
    for i in range(n + 1):
        a = math.pi * i / n
        path_o.append((cx + r_out * math.cos(a), cz + r_out * math.sin(a)))
        path_i.append((cx + r_in * math.cos(a), cz + r_in * math.sin(a)))
    path_o.append((cx - r_out, z_foot))
    path_i.append((cx - r_in, z_foot))
    m = len(path_o)
    vs, faces = [], []
    for y in (y0, y1):
        vs += [(x, y, z) for x, z in path_o] + [(x, y, z) for x, z in path_i]
    o0, i0, o1, i1 = 0, m, 2 * m, 3 * m
    for k in range(m - 1):
        faces.append([o0 + k, o0 + k + 1, i0 + k + 1, i0 + k])            # back face
        faces.append([o1 + k, i1 + k, i1 + k + 1, o1 + k + 1])            # front face
        faces.append([o0 + k, o1 + k, o1 + k + 1, o0 + k + 1])            # outside
        faces.append([i0 + k, i0 + k + 1, i1 + k + 1, i1 + k])            # inside
    for a, b in ((0, 0), (m - 1, m - 1)):                                   # the feet
        faces.append([o0 + a, i0 + a, i1 + a, o1 + a])
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 40.0)
    return ob


def build():
    reset()
    wood = material("K98Walnut", (0.30, 0.12, 0.06), rough=0.5, metal=0.0)
    blued = material("K98Blued", (0.05, 0.052, 0.058), rough=0.4, metal=0.75)
    bright = material("K98Bolt", (0.42, 0.42, 0.44), rough=0.3, metal=0.9)
    dark = material("K98Dark", (0.012, 0.012, 0.014), rough=0.7, metal=0.3)
    brass = material("K98Brass", (0.55, 0.4, 0.16), rough=0.35, metal=0.85)

    # ================= the stock (with its upper handguard), butt first
    top = [(104.0, 154.7), (156.0, 154.7), (158.0, 151.8), (166.0, 150.9), (200.0, 150.0), (232.5, 149.7), (234.0, 156.9),
           (376.0, 156.9), (378.0, 157.6), (381.0, 159.8), (387.0, 161.9), (393.0, 163.9), (399.0, 166.8), (405.0, 169.6),
           (408.0, 169.9), (411.0, 169.2), (417.0, 167.2), (423.0, 166.3), (429.0, 166.7), (438.0, 167.7), (450.0, 168.7),
           (462.0, 169.7), (474.0, 170.7), (486.0, 171.7), (495.0, 172.6), (500.5, 173.6)]
    bot = [(104.0, 167.6), (160.0, 168.2), (180.0, 169.4), (200.0, 170.2), (240.0, 171.3), (280.0, 173.0), (300.0, 173.6),
           (320.0, 175.4), (336.0, 176.5), (352.0, 177.1), (381.0, 177.6), (384.0, 178.6), (387.0, 179.8), (390.0, 182.2),
           (393.0, 184.5), (396.0, 187.3), (399.0, 190.2), (402.0, 193.1), (405.0, 195.1), (409.0, 196.3), (413.0, 196.5),
           (417.0, 195.8), (423.0, 195.7), (426.0, 196.3), (432.0, 198.3), (438.0, 200.3), (444.0, 203.1), (450.0, 205.2),
           (456.0, 208.1), (462.0, 210.2), (468.0, 212.2), (474.0, 215.0), (480.0, 217.1), (486.0, 219.1), (492.0, 220.4),
           (498.0, 221.2), (500.5, 221.2)]
    half = [(104.0, 13.6), (156.0, 14.8), (166.0, 15.4), (232.0, 16.6), (236.0, 18.0), (300.0, 19.0), (376.0, 19.4),
            (392.0, 17.0), (405.0, 16.4), (420.0, 17.6), (450.0, 20.0), (500.5, 21.0)]
    xs = sorted(set([104.0, 110.0, 120.0, 135.0, 150.0, 156.0, 158.0, 162.0, 166.0, 180.0, 200.0, 216.0, 232.5, 234.0, 240.0,
                     260.0, 280.0, 300.0, 320.0, 336.0, 352.0, 366.0, 376.0, 378.0] + [x for x in range(381, 500, 3)] + [500.5]))
    stock = lofted("StockBody", xs, lambda x: interp(top, x), lambda x: interp(bot, x), lambda x: interp(half, x), wood)
    # The recess for the bolt handle on the right, behind the bridge.
    cut(stock, box("HandleCut", 7.0, 32.0, Py(366.0), Py(347.0), -30.0, 3.0, wood))
    # The sling slot through the butt, lined with steel.
    slot = prism_yz("SlotCut", poly([(430.0, 177.6), (433.6, 177.6), (434.0, 179.0), (434.0, 186.8), (433.6, 188.2), (430.0, 188.2),
                                     (429.6, 186.8), (429.6, 179.0)]), -30.0, 30.0, dark)
    cut(stock, slot)
    liner = []
    rim_pts = poly([(429.2, 177.2), (434.4, 177.2), (434.4, 188.6), (429.2, 188.6)])
    for sx in (-1, 1):
        hw = interp(half, 432.0) - 0.6
        r = prism_yz("SlotRim%d" % sx, rim_pts, min(sx * hw, sx * (hw + 1.0)), max(sx * hw, sx * (hw + 1.0)), blued)
        cut(r, prism_yz("RimHole%d" % sx, poly([(430.0, 177.9), (433.6, 177.9), (433.6, 187.9), (430.0, 187.9)]), -40.0, 40.0, blued))
        liner.append(r)
    # The disc on each side of the butt (the one on the right is the take-down tool washer).
    discs = []
    for sx in (-1, 1):
        hw = interp(half, 450.0) - 1.0
        n = 24
        cy, cz = P(450.0, 186.8)
        pts = [(cy + 15.5 * math.cos(2 * math.pi * i / n), cz + 15.5 * math.sin(2 * math.pi * i / n)) for i in range(n)]
        d = prism_yz("Disc%d" % sx, pts, min(sx * hw, sx * (hw + 2.4)), max(sx * hw, sx * (hw + 2.4)), blued)
        bevel(d, 0.6, 1)
        hole = [(cy + 4.0 * math.cos(2 * math.pi * i / 12), cz + 4.0 * math.sin(2 * math.pi * i / 12)) for i in range(12)]
        h = prism_yz("DiscHole%d" % sx, hole, min(sx * (hw + 1.5), sx * (hw + 2.6)), max(sx * (hw + 1.5), sx * (hw + 2.6)), dark)
        discs += [d, h]
    # The steel butt plate: the butt's end, 3.5 mm thick, a lip over the toe and the heel.
    zt, zb = Pz(173.2), Pz(221.6)
    plate = prism_xz("ButtPlate", superellipse(21.6, (zt - zb) / 2.0 + 0.5, (zt + zb) / 2.0, 2.5, 24), Py(503.4), Py(500.0) + 0.6, blued)
    bevel(plate, 1.0, 1)
    stock = flat(join([stock] + liner + discs + [plate], "Stock"))
    smooth(stock, 35.0)

    # ================= the receiver
    ring = revolve("RecRing", [(Py(310.6), 15.0), (Py(310.0), 17.9), (Py(293.0), 17.9), (Py(292.4), 16.4)], blued, n=28)
    # Between the rings: the walls either side of the bolt, rounded outside, sunk in the wood.
    walls = prism_xz("RecWalls", superellipse(15.6, (12.6 + 18.0) / 2.0, (12.6 - 18.0) / 2.0, 2.6, 28), Py(340.4), Py(310.0), blued)
    cut(walls, cyl("BoltWay", BOLT_R + 0.5, Py(341.0), Py(309.0), dark, verts=20))
    cut(walls, box("PortTop", -10.0, 10.0, Py(341.0), Py(309.0), 4.0, 30.0, dark))
    cut(walls, box("PortRight", 8.0, 20.0, Py(338.0), Py(311.0), 3.0, 30.0, dark))         # the ejection side, low
    cut(walls, box("ThumbCut", -20.0, -8.0, Py(340.2), Py(331.0), 6.0, 30.0, dark))        # for your thumb on a clip
    floor = box("Follower", -8.0, 8.0, Py(339.0), Py(311.0), -9.6, -8.0, dark)
    bridge = revolve("Bridge", [(Py(352.4), 14.0), (Py(352.0), 16.8), (Py(340.6), 16.8), (Py(340.2), 15.2)], blued, n=28)
    cut(bridge, box("ClipGuide", -6.6, 6.6, Py(343.6), Py(339.5), 12.6, 30.0, dark))        # the stripper clip's slot
    release = box("BoltRelease", -18.6, -15.8, Py(352.0), Py(345.0), 1.0, 8.0, blued)
    bevel(release, 0.5, 1)
    tang = prism_yz("Tang", poly([(352.0, 155.9), (377.0, 156.3), (381.0, 158.9), (386.5, 161.1), (386.5, 162.4), (381.0, 160.4),
                                  (377.0, 157.6), (352.0, 157.4)]), -7.0, 7.0, blued)
    under = box("RecBelly", -14.0, 14.0, Py(352.0), Py(292.6), -26.0, -10.0, blued)         # in the wood
    receiver = flat(join([ring, walls, floor, bridge, release, tang, under], "Receiver"))
    smooth(receiver, 40.0)

    # ================= the bottom metal and the trigger
    plate_b = box("FloorPlate", -8.6, 8.6, Py(381.5), Py(335.5), Pz(177.7), Pz(176.4), blued)
    bevel(plate_b, 0.6, 1)
    gpath = [P(352.6, 176.8), P(352.9, 182.0), P(355.0, 186.5), P(359.0, 189.6), P(364.0, 190.7), P(370.0, 190.5), P(375.0, 189.0),
             P(378.6, 186.0), P(380.4, 182.0), P(381.0, 178.4), P(381.0, 176.8)]
    loop = sweep("GuardLoop", gpath, 8.0, 2.6, blued)
    guard = flat(join([plate_b, loop], "TriggerGuard"))
    trig = sweep("Trigger", [P(369.0, 177.0), P(369.6, 181.0), P(369.6, 184.5), P(370.9, 187.4), P(372.4, 188.6)], 4.4, 2.5, blued)
    pivot(trig, (0.0, Py(369.0), Pz(178.0)))

    # ================= the barrel: the shank, a step, tapering to 15 mm at the muzzle
    barrel = revolve("BarrelBody", [(-2.0, 14.4), (Py(272.0), 14.4), (Py(270.5), 12.8), (150.0, 11.6), (330.0, 9.6), (470.0, 8.4),
                                    (MUZZLE_Y - 0.6, 7.5), (MUZZLE_Y, 7.0)], blued, n=24)
    bore = cyl("Bore", 4.0, MUZZLE_Y - 6.0, MUZZLE_Y + 0.05, dark, verts=12)

    # The rear sight: the base on the barrel, the ramp, the leaf (hinged at the front),
    # the slider (at its rearmost: 100 m) and the notch plate at the leaf's back.
    rs_base = prism_yz("RSBase", [(Py(270.0), -6.0), (Py(270.0), 13.0), (Py(237.0), 13.0), (Py(234.0), 9.0), (Py(234.0), -6.0)],
                       -10.8, 10.8, blued)
    bevel(rs_base, 0.8, 1)
    ramp = prism_yz("RSRamp", [(Py(268.5), 12.0), (Py(268.5), 19.2), (Py(240.0), 19.2), (Py(238.0), 16.0), (Py(238.0), 12.0)],
                    -5.5, 5.5, blued)
    leaf = box("RSLeaf", -8.0, 8.0, Py(270.0), Py(238.5), 18.6, 20.2, blued)
    bevel(leaf, 0.5, 1)
    slider = box("RSSlider", -9.6, 9.6, Py(268.0), Py(262.5), 16.5, 20.8, blued)
    bevel(slider, 0.6, 1)
    buttons = [box("RSButton%d" % sx, min(sx * 9.6, sx * 11.0), max(sx * 9.6, sx * 11.0), Py(267.0), Py(263.5), 17.0, 20.0, blued)
               for sx in (-1, 1)]
    notch = prism_xz("RSNotch", [(-8.2, 18.4), (8.2, 18.4), (8.2, NOTCH_Z), (2.7, NOTCH_Z), (0.0, 19.0), (-2.7, NOTCH_Z), (-8.2, NOTCH_Z)],
                     Py(270.4), Py(269.4), blued)
    rear_sight = [rs_base, ramp, leaf, slider, notch] + buttons

    # The front sight: a base clamped round the muzzle, the post (an inverted V) and the hood.
    fs_y0, fs_y1 = Py(62.6), MUZZLE_Y - 0.4
    fs_band = cyl("FSBand", 9.4, fs_y0, fs_y1, blued, verts=24)
    fs_block = prism_yz("FSBlock", [(fs_y0, 6.0), (fs_y0 + 4.0, 13.6), (fs_y1, 13.6), (fs_y1, 6.0)], -5.2, 5.2, blued)
    post_y = Py(56.6)
    # The post: a blade with an inverted-V top (the "barleycorn"), its tip in the middle of the hood.
    post = prism_xz("FSPost", [(-1.6, 12.0), (1.6, 12.0), (1.6, POST_Z - 2.4), (0.0, POST_Z), (-1.6, POST_Z - 2.4)], post_y - 1.8, post_y + 1.8, blued)
    # The hood: a sheet-steel arch round the post (a half ring over the top on two legs
    # clipped to the base), open front and back.
    hood = arch("FSHood", 0.0, POST_Z, 6.7, 8.0, 7.0, Py(60.4), MUZZLE_Y - 1.2, blued)
    front_sight = [fs_band, fs_block, post, hood]

    # The nose cap (its bayonet lug and the cleaning rod's housing in front), the bands.
    ncap = collar("NoseCap", 104.0, 111.6, 152.8, 168.6, 15.0, blued)          # stands 1.4 mm proud of the wood (no fighting surfaces)
    ncap_fwd = prism_xz("NoseCapFwd", superellipse(9.4, (4.9 + 21.6) / 2.0, (4.9 - 21.6) / 2.0, 2.4, 24), Py(104.0), Py(88.6), blued)
    bevel(ncap_fwd, 0.6, 1)
    lug = box("BayonetLug", -3.0, 3.0, Py(104.0) - 1.0, Py(89.6), -24.4, -20.8, blued)
    bevel(lug, 0.5, 1)
    upper = collar("UpperBand", 113.0, 120.0, 153.1, 168.3, 15.0, blued)
    lower = collar("LowerBand", 158.0, 166.0, 151.4, 168.8, 17.2, blued)
    loop = ring_yz("SlingLoop", Py(162.0), -10.0, 3.4, 6.2, -19.6, -16.4, blued, verts=16)
    rod = cyl("CleaningRod", 3.0, Py(150.0), Py(58.6), bright, z=-15.6, verts=12)
    rod_head = revolve("RodHead", [(Py(58.8), 3.0), (Py(58.4), 4.3), (Py(56.4), 4.3), (Py(55.8), 3.6)], bright, n=12, z=-15.6)
    fittings = [ncap, ncap_fwd, lug, upper, lower, loop, rod, rod_head]

    barrel = flat(join([barrel, bore] + rear_sight + front_sight + fittings, "Barrel"))
    smooth(barrel, 40.0)

    # ================= the bolt: body, extractor, the handle turned down to a round knob
    root_y = Py(355.6)
    body = cyl("BoltBody", BOLT_R, root_y - 6.0, -0.6, bright, verts=20)
    extractor = box("Extractor", 7.6, 10.2, -80.0, -1.0, -3.2, 3.2, bright)
    bevel(extractor, 0.6, 1)
    hpath = [(BOLT_R - 1.2, root_y, 0.0), (20.0, root_y - 1.5, -4.5), (30.0, root_y - 3.5, -12.5), (38.0, root_y - 6.0, -22.0), (42.0, root_y - 7.6, -29.0)]
    handle = handle_sweep("Handle", hpath, 4.4, bright)
    kx, ky, kz = 43.0, root_y - 8.0, -30.5
    knob = sphere_ish("Knob", (kx, ky, kz), 10.2, 9.2, bright, seg=16, rings=8)
    bolt = join([body, extractor, handle, knob], "Bolt")
    smooth(bolt, 45.0)
    pivot(bolt, (0.0, 0.0, 0.0))

    # ================= the bolt sleeve: the wing safety (laid over to the left, "fire"),
    # the cocking piece under the back.
    sleeve = revolve("Sleeve", [(root_y - 5.6, 11.0), (root_y - 7.0, 12.4), (Py(374.5), 12.4), (Py(376.6), 10.4), (Py(377.4), 8.0)],
                     blued, n=24)
    spindle = cyl("SafetySpindle", 4.2, Py(372.0), Py(362.0), blued, z=12.4, verts=14)
    wing = prism_yz("SafetyWing", [(Py(371.4), 12.0), (Py(371.4), 15.6), (Py(363.4), 15.6), (Py(362.4), 12.0)], -21.0, -2.0, blued)
    bevel(wing, 0.6, 1)
    cock = prism_yz("CockingPiece", poly([(376.0, 158.6), (378.6, 158.6), (379.0, 156.0), (378.2, 154.0), (376.0, 153.6)]), -5.0, 5.0, blued)
    bevel(cock, 0.6, 1)
    shroud = join([sleeve, spindle, wing, cock], "Shroud")
    smooth(shroud, 40.0)
    pivot(shroud, (0.0, 0.0, 0.0))

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (10.0, Py(326.0), 6.0))
    empty("SightFront", (0.0, post_y, POST_Z))
    rear_y = Py(269.9)
    empty("SightRear", (0.0, rear_y, NOTCH_Z))

    eye_y = -275.0               # 2.8 in behind the cocking piece, at 3.75x: the back of the bolt fills the bottom (the user's sight picture)
    eye_z = NOTCH_Z + (POST_Z - NOTCH_Z) * (eye_y - rear_y) / (post_y - rear_y)
    gf = P(382.0, 178.4)                 # the front of the wrist, where it meets the trigger guard
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(503.0)) / 25.4,
        "sight_front": [0.0, post_y * S, POST_Z * S],
        "sight_rear": [0.0, rear_y * S, NOTCH_Z * S],
        "sight_radius_mm": post_y - rear_y,
        "eye_m": [0.0, eye_y * S, eye_z * S],
        "muzzle_y": MUZZLE_Y * S,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "bolt_lift_deg": BOLT_LIFT,
        "knob": [kx * S, ky * S, kz * S],
        # The support hand under the forend behind the lower band.
        "handguard_y": [Py(228.0) * S, Py(184.0) * S],
        "rail_top_m": 0.0245,
        "forend_center_z_m": ((Pz(150.0) + Pz(170.6)) / 2.0) * S,
        "grip_width_m": 0.033,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 42.0, "depth": 44.0},
        "selector": [0.0, Py(392.0) * S, Pz(163.0) * S],
        "trigger_face": [Py(369.9) * S, Pz(183.5) * S],
        "thumb_x_extra": 4.0,
        "casing": [0.006, 0.057],
    }
    return dims


def export(name):
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.context.scene.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name), export_format="GLB", use_selection=True, export_apply=True,
                              export_yup=True)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    dims = build()
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print("Kar98k: %d tris" % tris)
    export("k98.glb")
    with open(os.path.join(OUT, "k98_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    print("dims", json.dumps(dims))
