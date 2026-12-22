"""Builds the PPSh-41 (7.62x25mm Tokarev, open bolt, select fire) traced from the user's
photo (the gun's RIGHT side, muzzle to the right, 341 x 148, with the 35-round box) and
their other photos (the 71-round drum) and sight picture.

Scale: 2.58 mm a photo pixel (843 mm overall, the photo's 327 pixels). The breech face is
at the magazine housing's front (photo x 213), the bore on the photo's row 55. Barrel 269
mm (10.6 in); the jacket runs on 41 mm past the crown to the slanted compensator.

Parts: the receiver (round topped, its rear end ringed), the bolt handle on the right in
its slot, the flip rear sight (an L notch) with its guards; the slotted barrel jacket with
its round front port and the slanted compensator face with the bullet's hole, the hooded
front sight; the magazine housing; the wooden stock with its forend under the receiver; the
wire trigger guard, trigger and the fire selector in front of it; the barrel inside the
jacket; the bolt (seen through the ejection port, it sits back: an open bolt); and both
magazines under one Magazine node: the 71-round drum (MagDrum) and the curved 35-round box
(MagStick). Each also on its own (ppsh_drum.glb, ppsh_stick.glb) for the items.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/ppsh_build.py <repo_root>
Writes assets/weapons/ppsh/ppsh.glb, ppsh_drum.glb, ppsh_stick.glb and ppsh_dims.json.

Game nodes: Receiver, Jacket, Barrel, Stock, TriggerGroup, Trigger, Selector, Bolt,
Magazine (MagDrum, MagStick). Markers: Muzzle, EjectionPort, SightFront, SightRear.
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
OUT = os.path.join(ROOT, "assets", "weapons", "ppsh")
K = 2.58                      # mm per photo pixel
X0, Z0 = 213.0, 55.0          # the breech face and the bore row
BARREL = 269.0
SIGHT_Z = 31.0                # the rear notch's top and the post's tip over the bore
NOTCH = 2.8                   # the notch's depth
JHW = 14.5                    # the jacket's and receiver's half width
EYE_BACK = 140.0              # eye behind the rear sight (the sight picture: the front hood about 0.8 of the notch)
DRUM_R, DRUM_HW = 70.0, 29.0  # the 71-round drum: 140 mm across, 58 thick (fore and aft: its faces point
                              # at the muzzle and the shooter, so from the side it shows edge-on)
TRAVEL = 80.0                 # the bolt's stroke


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
    """A cylinder across X (from x0 to x1) at (y, z)."""
    c = cyl(name, r, 0.0, x1 - x0, mat, verts=verts)
    c.rotation_euler = (0.0, 0.0, -math.pi / 2)
    c.location = (x0 * S, y * S, z * S)
    return bake(c)


# ---------------------------------------------------------------- the magazines
def stick(steel, dark):
    """The curved 35-round box (the photo's): its lips 8 mm under the bore, its body
    curving gently forward, a rib down each side, the floor plate."""
    front = [(212.5, 58.0), (212.5, 78.0), (213.5, 95.0), (213.0, 110.0), (211.5, 120.0)]
    rear = [(194.0, 58.0), (194.0, 78.0), (195.0, 95.0), (196.5, 110.0), (197.0, 120.5)]
    outline = poly(front) + poly(list(reversed(rear)))
    body = prism_yz("StickBody", outline, -11.0, 11.0, steel)
    bevel(body, 1.0, 1)
    ribs = [prism_yz("StickRib%d" % sx, poly([(205.0, 80.0), (207.0, 80.0), (207.5, 116.0), (205.5, 116.0)]),
                     min(sx * 10.8, sx * 11.8), max(sx * 10.8, sx * 11.8), steel) for sx in (-1, 1)]
    plate = prism_yz("StickFloor", poly([(213.0, 119.0), (196.0, 119.5), (196.5, 122.5), (213.0, 122.0)]), -12.0, 12.0, dark)
    lips = box("StickLips", -6.0, 6.0, Py(209.0), Py(198.0), Pz(58.0) - 2.0, Pz(58.0) + 1.0, dark)
    return flat(join([body, plate, lips] + ribs, "MagStick"))


def cyl_y(name, r, y0, y1, z, mat, verts=16):
    """A cylinder along Y (fore and aft) from y0 to y1, its axis at height z."""
    c = cyl(name, r, y0, y1, mat, verts=verts)
    c.location = (0.0, 0.0, z * S)
    return bake(c)


def drum(steel, dark):
    """The 71-round drum: a round can hung under the housing with its faces fore and aft
    (seen edge-on from the side, like the photos), a rolled rim at each edge and two
    beads round its band; the front cover with its raised ring, the hub and the winding
    key; the plain back face; the feed neck up into the housing."""
    cy, cz = Py(203.5), -62.0 - DRUM_R
    y0, y1 = cy - DRUM_HW, cy + DRUM_HW
    shell = cyl_y("DrumShell", DRUM_R, y0, y1, cz, steel, verts=40)
    rims = [cyl_y("DrumRimF", DRUM_R + 1.8, y1 - 4.0, y1 - 0.5, cz, steel, verts=40),
            cyl_y("DrumRimB", DRUM_R + 1.8, y0 + 0.5, y0 + 4.0, cz, steel, verts=40)]
    beads = [cyl_y("DrumBead%d" % k, DRUM_R + 0.9, cy - 9.0 + k * 15.0, cy - 6.0 + k * 15.0, cz, steel, verts=40) for k in range(2)]
    cover = cyl_y("DrumCover", DRUM_R - 6.0, y1, y1 + 1.5, cz, steel, verts=36)
    ring = cyl_y("DrumCoverRing", DRUM_R - 24.0, y1 + 1.5, y1 + 2.8, cz, steel, verts=32)
    cut(ring, cyl_y("DrumCoverRingIn", DRUM_R - 30.0, y1 + 1.0, y1 + 3.5, cz, steel, verts=32))
    hub = cyl_y("DrumHub", 13.0, y1 + 1.5, y1 + 5.0, cz, steel, verts=20)
    key = box("WindingKey", -14.0, 14.0, y1 + 5.0, y1 + 10.0, cz - 3.5, cz + 3.5, dark)
    bevel(key, 1.0, 1)
    back = cyl_y("DrumBack", DRUM_R - 6.0, y0 - 1.2, y0, cz, steel, verts=36)
    bhub = cyl_y("DrumBackHub", 9.0, y0 - 3.0, y0 - 1.2, cz, steel, verts=16)
    neck = box("DrumNeck", -10.0, 10.0, Py(196.0), Py(211.0), cz + DRUM_R - 6.0, Pz(58.0), steel)
    bevel(neck, 1.0, 1)
    lips = box("DrumLips", -6.0, 6.0, Py(209.0), Py(198.0), Pz(58.0) - 2.0, Pz(58.0) + 1.0, dark)
    return flat(join([shell, cover, ring, hub, key, back, bhub, neck, lips] + rims + beads, "MagDrum"))


def stadium(x0, x1, y0, y1, n=6):
    """A slot with round ends in photo coordinates: x0..x1 long, rows y0..y1."""
    r = (y1 - y0) / 2.0
    yc = (y0 + y1) / 2.0
    pts = []
    for i in range(n + 1):
        a = -math.pi / 2 + math.pi * i / n
        pts.append((x1 - r + r * math.cos(a), yc + r * math.sin(a)))
    for i in range(n + 1):
        a = math.pi / 2 + math.pi * i / n
        pts.append((x0 + r + r * math.cos(a), yc + r * math.sin(a)))
    return poly(pts)


def build():
    blued = material("PPShBlued", (0.035, 0.036, 0.04), rough=0.5, metal=0.55)
    worn = material("PPShWorn", (0.09, 0.09, 0.095), rough=0.45, metal=0.65)       # the bright edges, the bolt
    wood = material("PPShWood", (0.32, 0.12, 0.05), rough=0.55, metal=0.0)          # birch, stained red-brown
    dark = material("PPShDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)
    inside = material("PPShInside", (0.008, 0.008, 0.009), rough=0.8, metal=0.2)

    # ---------------- receiver: round topped, from its ringed rear end to the jacket; the
    # ejection port on top (the bolt's flank shows on the right), the bolt handle's slot.
    rtop = Pz(50.0)
    st = [(Py(121.0), rtop - 6.0, Pz(59.0), JHW - 4.0), (Py(122.5), rtop - 1.5, Pz(59.5), JHW - 1.0), (Py(125.0), rtop, Pz(60.0), JHW),
          (Py(177.0), rtop, Pz(60.0), JHW), (Py(179.0), rtop + 0.3, Pz(60.0), JHW)]
    rec = loft_y("RecBody", st, blued, p=2.4, n=24)
    for k in range(3):
        y = Py(122.5) + 2.0 + k * 3.0
        cut(rec, box("RecGroove%d" % k, -JHW - 2.0, JHW + 2.0, y, y + 1.0, rtop - 1.2, rtop + 2.0, blued))
    port_y0, port_y1 = Py(160.0), Py(176.0)
    cut(rec, box("PortCut", -6.5, JHW + 3.0, port_y0, port_y1, rtop - 6.0, rtop + 3.0, inside))
    cut(rec, box("HandleSlot", JHW - 4.0, JHW + 3.0, Py(126.0), Py(160.0), -3.5, 3.5, inside))
    # The rear sight: a base, the 100 m leaf standing (an L with a square notch), the 200 m
    # leaf lying flat behind it, low guards each side.
    REAR_Y = Py(155.5)
    rbase = box("RearBase", -7.0, 7.0, REAR_Y - 10.0, REAR_Y + 9.0, rtop - 1.0, rtop + 2.6, blued)
    bevel(rbase, 0.6, 1)
    leaf = prism_yz("RearLeaf", [(REAR_Y - 2.0, rtop + 2.0), (REAR_Y + 2.5, rtop + 2.0), (REAR_Y + 1.2, SIGHT_Z), (REAR_Y - 1.2, SIGHT_Z)],
                    -5.5, 5.5, blued)
    cut(leaf, box("Notch", -1.8, 1.8, REAR_Y - 5.0, REAR_Y + 5.0, SIGHT_Z - NOTCH, SIGHT_Z + 2.0, blued))
    leaf2 = box("RearLeaf200", -5.5, 5.5, REAR_Y - 9.0, REAR_Y - 2.0, rtop + 2.0, rtop + 3.6, blued)
    guards = [prism_yz("RearGuard%d" % sx, [(REAR_Y - 8.0, rtop + 2.0), (REAR_Y + 8.0, rtop + 2.0), (REAR_Y + 4.0, SIGHT_Z - 3.5),
                                           (REAR_Y - 3.0, SIGHT_Z - 3.5)], min(sx * 6.0, sx * 8.0), max(sx * 6.0, sx * 8.0), blued) for sx in (-1, 1)]
    # The magazine housing under the jacket's back, the latch behind it.
    house = prism_yz("MagHousing", poly([(176.5, 59.0), (214.5, 59.0), (214.5, 75.0), (212.0, 77.5), (192.0, 77.5), (190.0, 75.0), (178.0, 75.0),
                                         (176.5, 72.0)]), -JHW + 0.5, JHW - 0.5, blued)
    bevel(house, 1.0, 1)
    cut(house, box("WellCut", -12.0, 12.0, Py(194.0) - 0.5, Py(212.5) + 0.5, Pz(79.0), Pz(60.0), inside))
    mcatch = prism_yz("MagCatch", poly([(186.0, 75.0), (191.0, 75.0), (190.5, 80.0), (186.5, 80.0)]), -5.0, 5.0, blued)
    receiver = flat(join([rec, rbase, leaf, leaf2, house, mcatch] + guards, "Receiver"))

    # ---------------- the barrel jacket: slotted, its round port up front, the compensator
    # face slanting down and back with the bullet's hole; the hooded front sight.
    jt, jb = Pz(49.5), Pz(60.0)
    jac = loft_y("JacketBody", [(Py(178.0), jt, jb, JHW), (Py(333.5), jt + 1.0, jb, JHW)], blued, p=2.3, n=24)
    # Five big oval cooling slots down each side, high on the jacket (through both sides:
    # the barrel shows through them), and a row of short ones along the top.
    for x0, x1 in ((222.0, 235.0), (238.0, 251.0), (254.0, 267.0), (270.0, 283.0), (285.5, 296.0)):
        cut(jac, prism_yz("Slot%d" % int(x0), stadium(x0, x1, 50.6, 55.8), -JHW - 3.0, JHW + 3.0, inside))
        cut(jac, box("TopSlot%d" % int(x0), -3.2, 3.2, Py(x0) + 4.0, Py(x1) - 4.0, jt - 5.0, jt + 3.0, inside))
    # The compensator's side port: an oval through both sides.
    cut(jac, prism_yz("FrontPort", stadium(313.0, 326.0, 51.0, 57.5), -JHW - 3.0, JHW + 3.0, inside))
    cut(jac, prism_yz("CompFace", poly([(333.5, 45.0), (329.0, 63.0), (345.0, 63.0), (345.0, 45.0)]), -30.0, 30.0, blued))
    cut(jac, cyl("BulletHole", 5.0, Py(320.0), Py(340.0), inside, verts=14))
    FRONT_Y = Py(300.5)
    fbase = box("FrontBase", -5.0, 5.0, FRONT_Y - 9.0, FRONT_Y + 9.0, jt - 1.0, jt + 2.5, blued)
    bevel(fbase, 0.6, 1)
    hood = ring_xz("FrontHood", FRONT_Y, SIGHT_Z - 1.5, 4.6, 5.8, FRONT_Y - 6.0, FRONT_Y + 6.0, blued, n=20)
    hood_foot = box("HoodFoot", -5.8, 5.8, FRONT_Y - 6.0, FRONT_Y + 6.0, jt + 1.5, SIGHT_Z - 5.0, blued)
    cut(hood_foot, box("HoodFootCut", -4.6, 4.6, FRONT_Y - 7.0, FRONT_Y + 7.0, jt + 4.0, SIGHT_Z - 4.0, blued))
    post = box("FrontPost", -0.9, 0.9, FRONT_Y - 1.2, FRONT_Y + 1.2, jt + 1.5, SIGHT_Z, blued)
    jacket = flat(join([jac, fbase, hood, hood_foot, post], "Jacket"))

    barrel = flat(join([revolve("BarrelTube", [(0.0, 10.5), (Py(185.0), 10.5), (Py(185.0) + 1.0, 8.0), (BARREL, 8.0)], worn, n=16),
                        revolve("Bore", [(BARREL - 2.0, 4.0), (BARREL + 0.05, 4.0)], inside, n=12)], "Barrel"))

    # ---------------- the wooden stock: butt, wrist and the forend under the receiver.
    top = [(7.0, 77.5), (10.0, 76.0), (50.0, 72.6), (80.0, 71.0), (95.0, 72.0), (104.0, 68.0), (110.0, 64.0), (116.0, 60.0),
           (121.0, 59.0), (177.0, 59.0)]
    bot = [(7.0, 119.0), (10.0, 121.0), (50.0, 110.5), (80.0, 101.0), (90.0, 100.0), (96.0, 96.0), (104.0, 88.0), (112.0, 82.0),
           (120.0, 78.0), (128.0, 77.0), (177.0, 76.0)]
    xs = [7.0, 8.5, 10.0, 30.0, 50.0, 70.0, 80.0, 90.0, 96.0, 104.0, 112.0, 120.0, 128.0, 150.0, 175.0, 177.0]
    hws = {7.0: 14.0, 8.5: 17.0, 10.0: 18.0, 30.0: 18.0, 50.0: 17.5, 70.0: 16.5, 80.0: 15.5, 90.0: 14.0, 96.0: 13.5, 104.0: 13.5,
           112.0: 14.5, 120.0: 15.5, 128.0: 16.0, 150.0: 16.0, 175.0: 16.0, 177.0: 15.0}
    sbody = loft_y("StockBody", [(Py(x), Pz(interp(top, x)), Pz(interp(bot, x)), hws[x]) for x in xs], wood, p=3.4, n=24)
    plate = prism_yz("ButtPlate", poly([(6.0, 77.0), (8.5, 76.5), (8.5, 121.5), (6.0, 120.0)]), -17.5, 17.5, blued)
    # The sling slot through the butt.
    cut(sbody, prism_yz("SlingSlot", stadium(38.0, 52.0, 92.0, 97.5), -20.0, 20.0, wood))
    stock = flat(join([sbody, plate], "Stock"))

    # ---------------- trigger guard (bent steel), trigger, and the fire selector ahead of it.
    guard = sweep("Guard", poly([(126.0, 77.0), (126.0, 88.0), (128.0, 90.0), (155.0, 90.0), (157.0, 88.0), (157.0, 77.0)]), 11.0, 2.0, blued)
    tgroup = flat(join([guard], "TriggerGroup"))
    trigger = sweep("Trigger", poly([(145.5, 76.5), (146.5, 80.0), (145.5, 83.5), (143.5, 85.5)]), 5.0, 2.6, blued)
    pivot(trigger, (0.0, Py(145.5), Pz(77.0)))
    flat(trigger)
    selector = flat(join([box("SelLever", -2.0, 2.0, Py(138.5), Py(140.5), Pz(83.0), Pz(77.0), blued),
                          box("SelTab", -3.0, 3.0, Py(138.0), Py(141.0), Pz(84.5), Pz(82.5), blued)], "Selector"))
    pivot(selector, (0.0, Py(139.5), Pz(77.0)))

    # ---------------- the bolt, modelled closed (forward, filling the port): it's an open
    # bolt, so the game holds it back (cocked) by its travel and runs it forward to fire.
    # Its handle sticks out on the right at the front of its slot.
    HY = Py(157.0)
    flank = box("BoltFlank", -6.0, 6.5, port_y0 - 34.0, port_y1 - 2.0, -6.0, rtop - 3.0, worn)
    arm = box("HandleArm", JHW - 4.0, JHW + 6.0, HY - 4.0, HY + 4.0, -2.5, 2.5, worn)
    knob = cyl_x("HandleKnob", 4.2, JHW + 5.0, JHW + 13.0, HY, 0.0, worn, verts=12)
    safety = box("HandleSafety", JHW + 1.0, JHW + 5.0, HY - 9.0, HY - 4.0, -2.0, 2.0, blued)
    bolt = flat(join([flank, arm, knob, safety], "Bolt"))
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- the magazines: one Magazine node, the game shows the one that's in.
    mag_root = empty("Magazine", (0.0, 0.0, 0.0))
    md = drum(worn, dark)
    ms = stick(worn, dark)
    for m in (md, ms):
        m.parent = mag_root

    empty("Muzzle", (0.0, Py(333.0), 0.0))
    empty("EjectionPort", (6.0, (port_y0 + port_y1) / 2.0, rtop))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(121.0, 78.0)
    dims = {
        "barrel_in": BARREL / 25.4,
        "overall_length_in": (Py(333.5) - Py(6.0)) / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "eye_m": [0.0, (REAR_Y - EYE_BACK) * S, SIGHT_Z * S],
        "muzzle_y": Py(333.0) * S,
        "travel_m": TRAVEL * S,
        "rec_top_m": rtop * S,
        "rail_top_m": jt * S,
        # No forend: the support hand holds the jacket's back, behind the front port (or the
        # drum, as the soldiers did; the hold here is on the jacket ahead of the housing).
        "handguard_y": [Py(222.0) * S, Py(250.0) * S],
        "forend_center_z_m": ((jt + jb) / 2.0) * S,
        "grip_width_m": 0.03,
        # The wrist of the stock is the grip: steep, behind the trigger guard.
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 52.0, "depth": 40.0},
        "selector": [0.0, Py(139.5) * S, Pz(80.0) * S],
        "trigger_face": [Py(146.5) * S, Pz(80.0) * S],
        "magazine_top": [0.0, Py(203.0) * S, Pz(58.0) * S],
    }
    return dims, md, ms


def export_alone(ob, path):
    """One magazine on its own, centred (for the item)."""
    for o in bpy.context.scene.objects:
        o.select_set(o == ob)
    mw = ob.matrix_world.copy()
    ob.parent = None
    ob.matrix_world = mw
    bake(ob)
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    for v in ob.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, use_selection=True)


if __name__ == "__main__":
    reset()
    os.makedirs(OUT, exist_ok=True)
    dims, md, ms = build()
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
            print(f"  {ob.name:<16} {len(ob.data.loop_triangles):>5}")
    print(f"PPSh-41: {tris} tris")
    with open(os.path.join(OUT, "ppsh_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "ppsh.glb"), export_format="GLB", export_apply=True, export_yup=True)
    export_alone(md, os.path.join(OUT, "ppsh_drum.glb"))
    export_alone(ms, os.path.join(OUT, "ppsh_stick.glb"))
    print("wrote ppsh.glb, ppsh_drum.glb, ppsh_stick.glb", json.dumps(dims))
