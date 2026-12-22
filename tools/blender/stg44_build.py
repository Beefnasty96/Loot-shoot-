"""Builds the StG 44 (7.92x33mm Kurz) traced from the user's side photo (the rifle's right
side, muzzle to the right) and its sight picture.

The photo is small (426 px for the 37 in rifle: 2.2 mm a pixel), so the outline comes
from it and the details from the rifle: the wooden butt with its steel butt plate; the
round-topped stamped upper receiver (the ejection port on the right, the cocking handle's
slot down the left), the gas housing over the barrel with its vents, the front band and
the gas cylinder's plug; the tall tangent rear sight (a block with rounded shoulders, the
leaf sloping up to the V notch, the range slider); the barrel with the tall front sight
tower and its hood; the stamped lower with the wooden pistol grip, the trigger guard and
trigger; the magazine housing and the curved 30-round magazine.

The stock, receiver and magazine are lofted from rounded cross-sections. The sight line is
high (56 mm over the bore: the gas piston runs above the barrel).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/stg44_build.py <dir>
Writes <dir>/stg44.glb, stg44_mag.glb and stg44_dims.json.

Game nodes: Receiver, Barrel, Bolt (the bolt in the port and the cocking handle on the
left: they run back together), Stock, Grip, TriggerGuard, Trigger, Magazine.
Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset, ring_loft, superellipse  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat, ring_yz  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 940.0 / (439.0 - 13.0)    # mm per photo pixel: butt plate (x 13) to muzzle (x 439) = 37 in
X0, Z0 = 249.0, 201.0         # the breech face (16.5 in behind the muzzle) and the bore row
MUZZLE_Y = (439.0 - X0) * K
BOLT_TRAVEL = 72.0
SIGHT_Z = 56.0                # the notch's bottom and the post's tip over the bore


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


def circle_pts(cy, cz, r, n=12):
    return [(cy + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def hull(pts):
    pts = sorted(set((round(a, 4), round(b, 4)) for a, b in pts))

    def cross(o, a, b):
        return (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0])
    lo, hi = [], []
    for p in pts:
        while len(lo) >= 2 and cross(lo[-2], lo[-1], p) <= 0:
            lo.pop()
        lo.append(p)
    for p in reversed(pts):
        while len(hi) >= 2 and cross(hi[-2], hi[-1], p) <= 0:
            hi.pop()
        hi.append(p)
    return lo[:-1] + hi[:-1]


def x_prism(name, sec, y0, y1, mat):
    """An (x, z) cross-section extruded along Y."""
    n = len(sec)
    vs = [(x, y0, z) for x, z in sec] + [(x, y1, z) for x, z in sec]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return from_data(name, vs, faces, mat)


def lofted(name, xs, top, bot, half, mat, p=2.6, n=20):
    """Lofted through photo stations xs: a rounded section from bot(x) to top(x) (photo
    rows), half width half(x) mm."""
    rings = []
    for x in xs:
        zt, zb = Pz(top(x)), Pz(bot(x))
        sec = superellipse(half(x), (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)
        rings.append([(sx, Py(x), sz) for sx, sz in sec])
    return ring_loft(name, rings, mat)


def revolve(name, prof, mat, n=12, x=0.0, z=0.0):
    rings = []
    for y, r in prof:
        rr = max(r, 0.05)
        rings.append([(x + rr * math.cos(2 * math.pi * i / n), y, z + rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


# ---------------------------------------------------------------- the curved magazine
MAG_TOP = Pz(206.0)           # up inside the housing
MAG_Y = (Py(213.0) + Py(240.0)) / 2.0
MAG_LEN = 250.0               # along its curve
MAG_A0 = math.radians(4.0)    # leaning forward a little at the top...
MAG_BEND = math.radians(24.0)  # ...and curving forward evenly to the floor plate
MAG_HT, MAG_HD = 12.3, 27.0   # half its thickness, half its depth (front to back)


def mag_frame(s):
    """The magazine's centre line at s mm down from the top: (centre (y, z), the forward
    normal (y, z)). It bends evenly: a circular arc."""
    k = MAG_BEND / MAG_LEN
    if s <= 0.0:
        return (MAG_Y, MAG_TOP), (math.cos(MAG_A0), math.sin(MAG_A0))
    th = MAG_A0 + k * s
    cy = MAG_Y + (math.cos(MAG_A0) - math.cos(th)) / k
    cz = MAG_TOP - (math.sin(th) - math.sin(MAG_A0)) / k
    return (cy, cz), (math.cos(th), math.sin(th))


def mag_pt(x, u, s):
    """x across, u forward along the normal, at s down the curve."""
    (cy, cz), (ny, nz) = mag_frame(s)
    return (x, cy + u * ny, cz + u * nz)


def mag_band(name, s0, s1, sec, mat, steps=14):
    """A strip of (x, u) section swept down the curve from s0 to s1."""
    rings = [[mag_pt(x, u, s0 + (s1 - s0) * i / steps) for x, u in sec] for i in range(steps + 1)]
    return ring_loft(name, rings, mat)


def magazine(steel, plate_mat):
    """The 30-round magazine as in the user's references: 54 mm front to back, 25 mm thick,
    curving evenly forward; six fine ribs pressed down each side below the smooth reinforced
    top panel, which carries two raised tabs; a thin floor plate; the feed lips on top."""
    body = mag_band("MagBody", -2.0, MAG_LEN, superellipse(MAG_HT, MAG_HD, 0.0, 6.0, 24), steel, steps=24)
    parts = [body]
    for sx in (-1, 1):
        # The reinforcing panel over the top third, and its two tabs.
        parts.append(mag_band("Panel%d" % sx, 2.0, 74.0, [(sx * (MAG_HT - 0.2), -MAG_HD + 1.5), (sx * (MAG_HT + 0.7), -MAG_HD + 2.0),
                                                           (sx * (MAG_HT + 0.7), MAG_HD - 2.0), (sx * (MAG_HT - 0.2), MAG_HD - 1.5)][::sx], steel, steps=6))
        for u in (-11.0, 11.0):
            parts.append(mag_band("Tab%d_%d" % (sx, int(u)), 16.0, 46.0, [(sx * MAG_HT, u - 3.5), (sx * (MAG_HT + 1.9), u - 2.8),
                                                                        (sx * (MAG_HT + 1.9), u + 2.8), (sx * MAG_HT, u + 3.5)][::sx], steel, steps=3))
        # Six ribs down the rest of the side.
        for k in range(6):
            u = -20.0 + k * 8.0
            parts.append(mag_band("Rib%d_%d" % (sx, k), 80.0, MAG_LEN - 9.0, [(sx * (MAG_HT - 0.2), u - 1.4), (sx * (MAG_HT + 0.75), u - 0.9),
                                                                            (sx * (MAG_HT + 0.75), u + 0.9), (sx * (MAG_HT - 0.2), u + 1.4)][::sx], steel, steps=16))
    plate = mag_band("MagPlate", MAG_LEN - 1.0, MAG_LEN + 2.4, superellipse(MAG_HT + 0.9, MAG_HD + 1.4, 0.0, 6.0, 24), plate_mat, steps=1)
    lips = box("MagLips", -8.0, 8.0, MAG_Y - 22.0, MAG_Y + 18.0, MAG_TOP - 1.0, MAG_TOP + 2.5, plate_mat)
    return flat(join(parts + [plate, lips], "Magazine"))


def build():
    wood = material("StgWood", (0.27, 0.12, 0.06), rough=0.55, metal=0.0)
    steel = material("StgSteel", (0.045, 0.047, 0.05), rough=0.5, metal=0.55)
    bright = material("StgBright", (0.11, 0.11, 0.115), rough=0.4, metal=0.65)
    dark = material("StgDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)

    # ---------------- butt: traced from the user's photo of a real StG 44 (the replica's
    # was off): tall where it wraps the receiver's back end, the top nearly level with a short
    # rise to the steel cap, one straight slope from the receiver down to a deep toe, the
    # slightly hollow steel butt plate, the sling slot through the butt. Lofted, mm.
    top = [(-513.0, 23.5), (-501.0, 24.6), (-444.0, 25.4), (-419.0, 21.5), (-370.0, 19.8), (-341.0, 21.3), (-331.0, 26.0),
           (-323.0, 31.0), (-312.0, 33.6), (-300.0, 33.8)]
    bot = [(-513.0, -96.0), (-507.0, -104.0), (-501.0, -109.5), (-468.0, -99.9), (-403.0, -72.1), (-370.0, -59.0), (-337.0, -44.2),
           (-313.0, -31.1), (-300.0, -29.0)]
    half = [(-513.0, 21.5), (-420.0, 20.5), (-340.0, 17.6), (-300.0, 16.6)]
    ys = [-513.0, -509.0, -505.0, -501.0, -490.0, -470.0, -444.0, -425.0, -410.0, -390.0, -370.0, -350.0, -341.0, -335.0, -331.0,
          -327.0, -323.0, -318.0, -312.0, -306.0, -300.0]
    rings = []
    for y in ys:
        zt, zb = interp(top, y), interp(bot, y)
        rings.append([(sx, y, sz) for sx, sz in superellipse(interp(half, y), (zt - zb) / 2.0, (zt + zb) / 2.0, 3.2, 22)])
    stock_body = ring_loft("StockBody", rings, wood)
    cut(stock_body, box("SlingSlot", -30.0, 30.0, -437.5, -431.0, -56.0, -22.0, wood))
    plate = prism_yz("ButtPlate", [(-517.5, 23.0), (-512.5, 24.0), (-512.5, -95.5), (-500.5, -110.0), (-504.0, -111.0), (-510.0, -101.0),
                                   (-514.0, -75.0), (-514.5, -30.0), (-516.8, 5.0)], -21.8, 21.8, steel)
    bevel(plate, 1.0, 1)
    sling = ring_yz("ButtSwivel", -489.0, interp(bot, -489.0) - 3.0, 3.0, 5.4, -1.3, 1.3, bright, verts=12)
    sling_base = box("ButtSwivelBase", -3.0, 3.0, -492.0, -486.0, interp(bot, -489.0) + 1.5, interp(bot, -489.0) + 4.0, steel)
    # The steel cap over the receiver's back end that the butt fits into.
    cap = box("StockCap", -17.4, 17.4, Py(111.0), Py(122.0), -30.0, 35.0, steel)
    bevel(cap, 1.6, 2)
    stock = flat(join([stock_body, plate, sling, sling_base, cap], "Stock"))

    # ---------------- upper receiver: a round-topped stamped tube from the butt's ferrule
    # to the breech, then the gas housing over the barrel and piston to the front band.
    up = lofted("Upper", [111.5, 113.0, 140.0, 200.0, 249.0], lambda x: 185.6 + max(0.0, 113.0 - x) * 1.2,
                lambda x: 205.0 - max(0.0, 113.0 - x) * 1.2, lambda x: 15.6 - max(0.0, 113.0 - x) * 1.0, steel, p=3.0, n=22)
    cut(up, box("Port", 9.0, 20.0, Py(215.0), Py(242.0), -2.0, 10.0, steel))
    cut(up, box("HandleSlot", -20.0, -11.0, Py(240.0), Py(292.0), 17.5, 23.0, steel))
    gas_h = lofted("GasHousing", [249.0, 300.0, 362.0, 365.0], lambda x: 185.6 + (x - 249.0) * 0.012 + max(0.0, x - 362.0) * 0.8,
                   lambda x: 208.0 - max(0.0, x - 362.0) * 0.8, lambda x: 14.4 - max(0.0, x - 362.0) * 0.6, steel, p=2.8, n=22)
    for sx in (-1, 1):
        for k in range(6):
            y = Py(262.0 + k * 13.0)
            cut(gas_h, box("Vent%d_%d" % (sx, k), sx * 11.0 - 6.0, sx * 11.0 + 6.0, y, y + 7.0, 8.0, 13.0, steel))
    cut(gas_h, box("HandleSlot2", -20.0, -11.0, Py(240.0), Py(292.0), 17.5, 23.0, steel))
    band_sec = superellipse(15.8, (Pz(184.6) - Pz(209.2)) / 2.0, (Pz(184.6) + Pz(209.2)) / 2.0, 2.8, 22)
    band = x_prism("FrontBand", band_sec, Py(349.5), Py(355.5), steel)
    bevel(band, 0.6, 1)
    swivel = ring_yz("BandSwivel", Py(352.5), Pz(209.2) - 4.9, 3.0, 5.4, -1.3, 1.3, bright, verts=12)
    gas_plug = revolve("GasPlug", [(Py(363.5), 4.2), (Py(386.0), 3.2), (Py(386.5), 4.6), (Py(389.5), 4.6), (Py(390.0), 3.6)],
                       bright, n=10, z=Pz(191.0))
    # The rear sight: a block on the receiver with rounded shoulders (what you see down the
    # sights), the leaf hinged at its front sloping up to the notch at its back, the slider.
    ry0, ry1 = Py(213.0), Py(250.0)
    REC_TOP = Pz(185.6)
    # As in the user's sight picture: a narrow neck on the receiver, a wide head on it (wider
    # than the receiver) with a round drum along each upper corner, and the notch plate at
    # the back of the leaf standing a little above the head.
    HEAD_B, HEAD_T = 36.0, 48.0
    neck = box("SightNeck", -8.0, 8.0, ry0 + 1.0, ry1, REC_TOP - 3.0, HEAD_B + 1.0, steel)
    bevel(neck, 0.8, 1)
    notch_y = Py(221.5)
    head = box("SightHead", -11.0, 11.0, notch_y - 1.5, ry1, HEAD_B, HEAD_T, steel)
    bevel(head, 1.0, 1)
    # The back of the sight stands tall: its flat top carries the V notch.
    kimme = box("NotchBlock", -11.0, 11.0, notch_y - 1.5, notch_y + 7.0, HEAD_B, SIGHT_Z + 2.2, steel)
    bevel(kimme, 0.8, 1)
    cut(kimme, from_data("Vee", [(x, notch_y + dy, z) for dy in (-3.0, 9.0) for x, z in ((-2.2, SIGHT_Z + 3.0), (2.2, SIGHT_Z + 3.0),
                                                                                        (0.0, SIGHT_Z))],
                        [[0, 1, 2], [3, 5, 4], [0, 3, 4, 1], [1, 4, 5, 2], [2, 5, 3, 0]], steel))
    # A knob out of each side of the block's upper half.
    shoulders = []
    for sx in (-1, 1):
        kn = cyl("Drum%d" % sx, 5.8, 0.0, 7.0, steel, verts=18)
        kn.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        kn.location = (sx * 10.5 * S, (notch_y + 3.0) * S, (SIGHT_Z - 8.5) * S)
        shoulders.append(kn)
    bpy.context.view_layer.update()
    leaf = prism_yz("Leaf", [(ry1 - 3.0, HEAD_T - 1.0), (ry1 - 3.0, HEAD_T + 1.5), (notch_y + 6.5, SIGHT_Z - 4.0),
                             (notch_y + 6.5, HEAD_T - 1.0)], -6.0, 6.0, steel)
    sbase = join([neck, head], "SightBase")
    slider = box("Slider", -8.0, 8.0, Py(232.0), Py(237.0), HEAD_T - 1.0, HEAD_T + 3.5, bright)
    bevel(slider, 0.6, 1)
    # The lower: the trigger housing, its front up into the magazine housing; a selector
    # button through it.
    lower = prism_yz("Lower", poly([(113.0, 204.0), (211.0, 204.0), (211.0, 231.0), (193.0, 231.0), (191.0, 224.5), (146.0, 224.5),
                                    (145.0, 217.5), (113.0, 216.0)]), -13.0, 13.0, steel)
    bevel(lower, 1.6, 1)
    housing = prism_yz("MagHousing", poly([(208.5, 204.0), (246.5, 204.0), (246.5, 233.5), (208.5, 233.5)]), -15.5, 15.5, steel)
    bevel(housing, 1.6, 1)
    for k in range(3):
        for sx in (-1, 1):
            cut(housing, box("HRib%d_%d" % (k, sx), sx * 14.6, sx * 16.5, Py(212.0 + k * 11.0), Py(215.0 + k * 11.0), Pz(230.0), Pz(209.0), steel))
    sel = cyl("Selector", 3.2, 0.0, 2.5, bright, verts=10)
    sel.rotation_euler = (0.0, 0.0, -math.pi / 2)
    sel.location = (12.6 * S, Py(150.0) * S, Pz(209.0) * S)
    bpy.context.view_layer.update()
    receiver = flat(join([up, gas_h, band, swivel, gas_plug, sbase, leaf, kimme, slider, lower, housing, sel] + shoulders,
                         "Receiver"))

    # ---------------- barrel: from the breech through the housing to the muzzle nut, the
    # front sight tower (a fin up from a ring round the barrel) with the post and its hood.
    barrel = revolve("BarrelTube", [(0.0, 11.0), (60.0, 11.0), (80.0, 9.6), (Py(430.0), 8.4), (Py(432.0), 9.0), (MUZZLE_Y, 9.0)],
                     steel, n=16)
    fy0, fy1 = Py(417.0), Py(428.5)
    fring = revolve("SightRing", [(fy0, 9.6), (fy0 + 0.5, 11.2), (fy1 - 0.5, 11.2), (fy1, 9.6)], steel, n=18)
    tower = prism_yz("SightTower", [(fy0 + 0.5, 8.0), (fy1 - 0.5, 8.0), (fy1 - 1.5, SIGHT_Z - 6.0), (fy0 + 1.5, SIGHT_Z - 6.0)],
                     -3.4, 3.4, steel)
    post = prism_yz("Post", [(fy0 + 3.5, SIGHT_Z - 7.0), (fy1 - 3.5, SIGHT_Z - 7.0), (fy1 - 4.3, SIGHT_Z), (fy0 + 4.3, SIGHT_Z)],
                    -1.0, 1.0, bright)
    hood_c = SIGHT_Z + 2.5
    arc_o = [(9.6 * math.cos(math.radians(a)), hood_c + 9.6 * math.sin(math.radians(a))) for a in range(-35, 216, 10)]
    arc_i = [(8.2 * math.cos(math.radians(a)), hood_c + 8.2 * math.sin(math.radians(a))) for a in range(215, -36, -10)]
    hood = x_prism("Hood", arc_o + arc_i, fy0 + 0.5, fy1 - 0.5, steel)
    feet = [box("HoodFoot%d" % sx, min(sx * 6.0, sx * 8.6), max(sx * 6.0, sx * 8.6), fy0 + 0.5, fy1 - 0.5, SIGHT_Z - 8.0,
                hood_c - 4.5, steel) for sx in (-1, 1)]
    bridge = box("HoodBridge", -8.6, 8.6, fy0 + 0.5, fy1 - 0.5, SIGHT_Z - 9.0, SIGHT_Z - 6.0, steel)
    bore = disk("Bore", 4.0, MUZZLE_Y + 0.05, dark, verts=12)
    barrel_node = flat(join([barrel, fring, tower, post, hood, bridge, bore] + feet, "Barrel"))

    # ---------------- grip (wood, grooved), trigger guard, trigger.
    gb = prism_yz("GripBody", poly([(146.0, 224.0), (166.0, 224.0), (150.5, 262.0), (141.0, 266.0), (126.0, 259.0), (127.5, 252.0)]),
                  -14.5, 14.5, wood)
    bevel(gb, 3.0, 2)
    for k in range(8):
        t = 0.16 + k * 0.09
        ax, ay = 146.0 - 18.0 * t, 226.0 + 38.0 * t
        for sx in (-1, 1):
            cut(gb, prism_yz("Groove%d_%d" % (k, sx), poly([(ax - 7.0, ay - 0.6), (ax + 7.5, ay - 0.6), (ax + 7.5, ay + 0.6), (ax - 7.0, ay + 0.6)]),
                             sx * 13.6 - 2.0, sx * 13.6 + 2.0, wood))
    grip = flat(join([gb], "Grip"))
    g_out = prism_yz("GuardOuter", poly([(165.0, 224.0), (193.5, 224.0), (194.5, 232.0), (189.0, 242.0), (178.0, 245.0), (169.0, 242.0),
                                         (164.5, 233.0)]), -3.2, 3.2, steel)
    cut(g_out, prism_yz("GuardHole", poly([(167.5, 222.0), (191.0, 222.0), (191.8, 231.5), (187.0, 239.5), (178.0, 242.0), (170.5, 239.5),
                                           (167.2, 232.0)]), -6.0, 6.0, steel))
    trigger_guard = flat(join([g_out], "TriggerGuard"))
    trig = prism_yz("Trigger", poly([(175.5, 223.5), (178.0, 223.5), (179.8, 230.0), (179.0, 236.5), (177.4, 236.2), (177.4, 230.0)]),
                    -2.4, 2.4, bright)
    pivot(trig, (0.0, Py(176.8), Pz(224.0)))

    # ---------------- bolt: seen in the port, with the cocking handle out of the left side
    # (forward: the game runs it back on each shot).
    bolt_body = revolve("BoltBody", [(-78.0, 8.5), (-77.0, 9.2), (-2.0, 9.2), (-1.0, 8.6)], bright, n=14, z=3.0)
    hy = Py(287.0)
    stem = cyl("HandleStem", 3.0, 0.0, 14.0, bright, verts=10)
    stem.rotation_euler = (0.0, 0.0, math.pi / 2)
    stem.location = (-10.0 * S, hy * S, 20.2 * S)
    knob = cyl("HandleKnob", 5.0, 0.0, 6.0, bright, verts=14)
    knob.rotation_euler = (0.0, 0.0, math.pi / 2)
    knob.location = (-23.0 * S, hy * S, 20.2 * S)
    carrier = box("CarrierArm", -12.0, -6.0, hy - 6.0, hy + 6.0, 16.0, 24.0, bright)
    bpy.context.view_layer.update()
    bolt = flat(join([bolt_body, stem, knob, carrier], "Bolt"))

    mag = magazine(steel, dark)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (17.0, Py(228.0), 4.0))
    empty("SightFront", (0.0, (fy0 + fy1) / 2.0, SIGHT_Z))
    empty("SightRear", (0.0, notch_y, SIGHT_Z))

    gf = P(166.0, 224.0)
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(11.5)) / 25.4,
        "sight_front": [0.0, (fy0 + fy1) / 2.0 * S, SIGHT_Z * S],
        "sight_rear": [0.0, notch_y * S, SIGHT_Z * S],
        "sight_radius_mm": (fy0 + fy1) / 2.0 - notch_y,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "rec_top_m": REC_TOP * S,
        "rec_front_y": Py(250.0) * S,
        "knob": [-26.0 * S, hy * S, 20.2 * S],
        # The support hand holds the gas housing ahead of the magazine.
        "handguard_y": [Py(335.0) * S, Py(262.0) * S],
        "rail_top_m": Pz(185.6) * S,
        "forend_center_z_m": ((Pz(185.6) + Pz(208.0)) / 2.0) * S,
        "grip_width_m": 0.029,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 23.0, "depth": 40.0},
        "selector": [0.0, Py(150.0) * S, Pz(209.0) * S],
        "trigger_face": [Py(178.5) * S, Pz(230.0) * S],
        "magazine_top": [0.0, MAG_Y * S, Pz(228.0) * S],
        "thumb_x_extra": 5.0,
    }
    return dims, mag


def center(ob):
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    for v in ob.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    ob.location = (0.0, 0.0, 0.0)


if __name__ == "__main__":
    reset()
    dims, mag = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"StG 44: {tris} tris")
    with open(os.path.join(ASSET_DIR, "stg44_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "stg44.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    center(mag)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "stg44_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote stg44.glb, stg44_mag.glb", json.dumps(dims))
