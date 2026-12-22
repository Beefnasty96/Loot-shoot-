"""Builds the M1 Garand (.30-06) traced from the user's side photo (the rifle's right side,
muzzle to the right) and its two reference pictures (a 3/4 view, the sight picture).

The photo is small (562 px for the 43.6 in rifle: 1.97 mm a pixel), so the outline comes
from it and the details from the rifle's drawings: the walnut stock with its semi-pistol
grip, steel butt plate and sling swivel; the rear handguard over the receiver ring and the
front handguard, the lower band with its swivel; the receiver (the heel with the aperture
rear sight between its two protective ears and the elevation and windage drums, the
magazine well where the clip goes in from the top, the receiver ring); the bolt and the
operating rod with its handle on the right; the gas cylinder under the muzzle with the
front sight and its ears, the stacking swivel, the bayonet lug and the lock screw; the
trigger guard, trigger and safety; the 8-round en-bloc clip.

The stock and handguards are lofted from rounded cross-sections (not flat slabs).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/garand_build.py <dir>
Writes <dir>/garand.glb, garand_clip.glb (8 rounds), garand_clip_empty.glb and garand_dims.json.

Game nodes: Receiver, Barrel, Bolt (the bolt in the well, the op rod and its handle: they
run back together), Forend (handguards, bands), Stock, TriggerGuard, Trigger, Magazine (the
clip with 8 rounds). Markers: Muzzle, EjectionPort, SightFront, SightRear.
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
K = 1107.0 / (577.0 - 15.0)   # mm per photo pixel: butt plate (x 15) to muzzle (x 577) = 43.6 in
X0, Z0 = 268.0, 43.0          # the breech face (24 in behind the muzzle) and the bore row
MUZZLE_Y = (577.0 - X0) * K   # 24 in
BOLT_TRAVEL = 95.0            # the bolt runs back past a 3.34 in cartridge
SIGHT_Z = 31.0                # the line of sight above the bore (post top, aperture centre)


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def P(x, y):
    return (Py(x), Pz(y))


def poly(pts):
    return [P(x, y) for x, y in pts]


def interp(table, x):
    """Linear interpolation in a [(x, v)] table (x rising)."""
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
    """Convex hull of 2D points (monotone chain), counter-clockwise."""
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
    """A body lofted through photo stations xs: at each, a rounded (superellipse) section
    from bot(x) to top(x) (photo rows), half width half(x) mm."""
    rings = []
    for x in xs:
        zt, zb = Pz(top(x)), Pz(bot(x))
        sec = superellipse(half(x), (zt - zb) / 2.0, (zt + zb) / 2.0, p, n)
        rings.append([(sx, Py(x), sz) for sx, sz in sec])
    return ring_loft(name, rings, mat)


def revolve(name, prof, mat, n=12, x=0.0, z=0.0):
    """A body turned about an axis along Y through (x, z): prof = [(y, r)]."""
    rings = []
    for y, r in prof:
        rr = max(r, 0.05)
        rings.append([(x + rr * math.cos(2 * math.pi * i / n), y, z + rr * math.sin(2 * math.pi * i / n)) for i in range(n)])
    return ring_loft(name, rings, mat)


# ---------------------------------------------------------------- the en-bloc clip
CLIP_LEN = 58.0       # along the rounds, from the case heads forward
CLIP_W = 23.4         # outside, across
CLIP_H = 57.0
ROUND_DX, ROUND_DZ = 5.3, 6.05   # the two staggered columns


def cartridge(name, head_y, x, z, brass, copper):
    """A .30-06 M2 ball round lying along +Y, its head at head_y: 63.3 mm case, 84.8 overall."""
    case = revolve(name + "Case", [(head_y, 5.2), (head_y + 1.2, 6.0), (head_y + 3.0, 6.0), (head_y + 3.2, 5.4), (head_y + 4.6, 5.4),
                                   (head_y + 5.2, 6.0), (head_y + 49.5, 5.85), (head_y + 53.6, 4.45), (head_y + 63.3, 4.4)],
                   brass, n=12, x=x, z=z)
    bullet = revolve(name + "Bullet", [(head_y + 63.0, 3.9), (head_y + 70.0, 3.9), (head_y + 76.0, 3.3), (head_y + 81.0, 2.0),
                                       (head_y + 84.6, 0.6), (head_y + 84.8, 0.0)], copper, n=12, x=x, z=z)
    return [case, bullet]


def clip(name, head_y, top_z, steel, brass=None, copper=None):
    """The en-bloc clip: two side walls with a rib pressed along them and lips bent in at the
    top, joined by the spine across the bottom; with 8 rounds staggered in two columns if
    brass is given. The case heads at head_y, the clip's top at top_z."""
    y0, y1 = head_y + 1.0, head_y + 1.0 + CLIP_LEN
    zb = top_z - CLIP_H
    hw = CLIP_W / 2.0
    parts = []
    for sx in (-1, 1):
        parts.append(box("ClipWall%d" % sx, min(sx * hw, sx * (hw - 0.8)), max(sx * hw, sx * (hw - 0.8)), y0, y1, zb + 3.0, top_z, steel))
        parts.append(box("ClipLip%d" % sx, min(sx * (hw - 0.8), sx * (hw - 3.4)), max(sx * (hw - 0.8), sx * (hw - 3.4)), y0, y1,
                         top_z - 0.9, top_z, steel))
        parts.append(box("ClipRib%d" % sx, min(sx * hw, sx * (hw + 0.7)), max(sx * hw, sx * (hw + 0.7)), y0 + 6.0, y1 - 6.0,
                         top_z - 20.0, top_z - 16.0, steel))
    spine = box("ClipSpine", -hw, hw, y0, y1, zb, zb + 3.0, steel)
    cut(spine, box("SpineGap", -hw + 3.5, hw - 3.5, y0 + 9.0, y1 - 9.0, zb - 1.0, zb + 4.0, steel))
    parts.append(spine)
    if brass is not None:
        for i in range(8):
            x = ROUND_DX if i % 2 == 0 else -ROUND_DX
            z = top_z - 6.6 - i * ROUND_DZ
            parts += cartridge("Round%d" % i, head_y, x, z, brass, copper)
    return flat(join(parts, name))


def build():
    wood = material("GarandWalnut", (0.30, 0.13, 0.055), rough=0.5, metal=0.0)
    steel = material("GarandParkerized", (0.075, 0.078, 0.072), rough=0.55, metal=0.45)
    bright = material("GarandSteel", (0.12, 0.12, 0.125), rough=0.4, metal=0.65)
    dark = material("GarandDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)
    brass = material("GarandBrass", (0.55, 0.38, 0.12), rough=0.35, metal=0.9)
    copper = material("GarandCopper", (0.5, 0.22, 0.1), rough=0.35, metal=0.9)

    # ---------------- stock: lofted from the butt to the lower band. Top and bottom lines
    # from the photo (the comb, the wrist dipping into the semi-pistol grip, the line under
    # the receiver and the handguard); widths from the rifle (1.7 in at the butt, 1.35 in at
    # the wrist).
    top = [(16.5, 59.0), (60, 58.0), (110, 56.3), (128, 56.8), (137, 59.2), (143, 60.0), (150, 58.6), (156, 54.5), (163, 48.0),
           (170, 42.5), (178, 40.8), (190, 41.2), (255, 42.0), (262, 44.0), (392, 44.5)]
    bot = [(16.5, 120.5), (30, 118.0), (60, 111.0), (100, 101.0), (122, 96.6), (132, 94.2), (140, 93.2), (144, 91.4), (148, 86.0),
           (152, 80.5), (158, 76.5), (165, 74.2), (172, 72.6), (190, 71.2), (255, 69.6), (262, 66.5), (272, 63.2), (300, 61.6),
           (392, 60.2)]
    half = [(16.5, 21.5), (100, 20.5), (138, 17.6), (152, 16.6), (165, 17.4), (190, 20.0), (270, 20.6), (392, 19.2)]
    xs = sorted(set([16.5, 18, 22, 30] + list(range(40, 136, 8)) + list(range(136, 180, 2)) + list(range(180, 262, 6)) +
                    [262, 266, 272, 280, 300, 330, 360, 392]))
    stock_body = lofted("StockBody", xs, lambda x: interp(top, x), lambda x: interp(bot, x), lambda x: interp(half, x), wood)
    # The magazine well (open from the top behind the receiver ring) goes down into the wood.
    cut(stock_body, box("WellCut", -11.8, 11.8, Py(221.0), Py(252.0), -44.0, 30.0, wood))
    # Steel butt plate: the butt's section, 3.5 mm thick.
    zt, zb = Pz(59.0), Pz(120.5)
    sec = superellipse(21.9, (zt - zb) / 2.0 + 0.4, (zt + zb) / 2.0, 2.6, 20)
    plate = x_prism("ButtPlate", sec, Py(16.5) - 3.5, Py(16.5) + 0.5, steel)
    bevel(plate, 1.0, 1)
    sling = ring_yz("SlingSwivel", Py(59.0), Pz(117.0) + 1.8, 3.2, 5.6, -1.4, 1.4, bright, verts=12)
    sling_base = box("SwivelBase", -3.0, 3.0, Py(56.0), Py(62.0), Pz(113.5), Pz(111.0), steel)
    stock = flat(join([stock_body, plate, sling, sling_base], "Stock"))

    # ---------------- receiver: the heel (rear sight) and the well's walls, lofted round on
    # top, sunk in the wood; the receiver ring in front round the barrel's shank.
    REC_TOP = 12.0
    rec = lofted("ReceiverBody", [187.0, 189.0, 200.0, 240.0, 252.0], lambda x: Z0 - REC_TOP / K, lambda x: Z0 + 32.0 / K,
                 lambda x: 14.5, steel, p=3.2, n=20)
    cut(rec, box("Well", -11.5, 11.5, Py(221.0), Py(252.5), -44.0, 30.0, steel))
    floor = box("Follower", -11.0, 11.0, Py(221.5), Py(252.0), -44.0, -41.0, dark)
    ring = revolve("ReceiverRing", [(Py(251.0), 15.5), (Py(252.0), 16.4), (Py(277.0), 16.4), (Py(278.2), 15.6)], steel, n=24)
    latch = cyl("ClipLatch", 3.0, Py(228.0), Py(232.0), bright, x=-14.6, z=-2.0, verts=10)
    # The rear sight, as it looks down the sights (the user's reference): a wide base the
    # width of the heel, a big drum on each end (elevation on the left, windage on the right
    # with its small knob), the round aperture sitting right on the base's top, and two thin
    # protective ears at the base's edges, a little taller than the aperture.
    ry0, ry1 = Py(192.0), Py(221.0)
    peep_y = Py(195.6)
    BASE_TOP = SIGHT_Z - 5.6
    KNOB_Z = SIGHT_Z - 15.8           # the drums' tops level with the base's
    # The tall back (aperture and ears), stepping down to the front of the base (the photo).
    sbase = prism_yz("SightBase", [(ry0, REC_TOP - 1.0), (ry1, REC_TOP - 1.0), (ry1, REC_TOP + 6.0), (ry0 + 17.0, REC_TOP + 8.0),
                                   (ry0 + 11.0, BASE_TOP), (ry0, BASE_TOP)], -14.0, 14.0, steel)
    bevel(sbase, 1.0, 1)
    # The aperture: a round disc with the peep hole (5.2 mm: the real 1.5 mm hole looks like
    # this blurred ring to the eye, and a pinhole would black out the game's view).
    aperture = cyl("Aperture", 4.7, peep_y - 1.2, peep_y + 1.2, steel, z=SIGHT_Z, verts=20)
    cut(aperture, cyl("PeepHole", 2.6, peep_y - 3.0, peep_y + 3.0, steel, z=SIGHT_Z, verts=16))
    stem = box("ApertureStem", -2.4, 2.4, peep_y - 1.1, peep_y + 1.1, BASE_TOP - 1.0, SIGHT_Z - 3.8, steel)
    ears = []
    for sx in (-1, 1):
        ear = prism_yz("SightEar%d" % sx, [(ry0 + 0.6, BASE_TOP - 1.0), (ry0 + 9.0, BASE_TOP - 1.0), (ry0 + 8.0, SIGHT_Z + 2.0),
                                          (ry0 + 6.0, SIGHT_Z + 4.6), (ry0 + 3.0, SIGHT_Z + 4.8), (ry0 + 1.2, SIGHT_Z + 3.4)],
                       min(sx * 12.4, sx * 14.0), max(sx * 12.4, sx * 14.0), steel)
        ears.append(ear)
    drums = []
    knob_y = ry0 + 9.0
    for sx in (-1, 1):
        dr = cyl("Drum%d" % sx, 10.8, 0.0, 7.5, bright, verts=24)
        dr.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        dr.location = (sx * 13.6 * S, knob_y * S, KNOB_Z * S)
        drums.append(dr)
    wk = cyl("WindageKnob", 4.2, 0.0, 4.5, bright, verts=12)          # the small knob out of the right drum
    wk.rotation_euler = (0.0, 0.0, -math.pi / 2)
    wk.location = (20.8 * S, knob_y * S, (KNOB_Z - 1.5) * S)
    drums.append(wk)
    # The heel under the sight is as wide as the base and the drums' hubs.
    heel = prism_yz("Heel", [(Py(187.0), REC_TOP - 1.0), (ry1, REC_TOP - 1.0), (ry1, -8.0), (Py(187.0), -8.0)], -14.4, 14.4, steel)
    bevel(heel, 1.6, 1)
    aperture_ring = join([stem, heel], "SightStem")
    bpy.context.view_layer.update()
    receiver = flat(join([rec, floor, ring, latch, sbase, aperture, aperture_ring] + ears + drums, "Receiver"))

    # ---------------- barrel and the gas cylinder: the barrel tapers from the chamber to
    # 0.62 in at the muzzle; the gas cylinder (a ring round the barrel over a tube under it)
    # carries the front sight with its ears; the stacking swivel, the bayonet lug and the
    # lock screw at the front.
    barrel = revolve("BarrelTube", [(0.0, 14.5), (75.0, 14.5), (95.0, 11.5), (250.0, 10.2), (450.0, 8.6), (MUZZLE_Y, 7.9)],
                     steel, n=16)
    g0, g1 = Py(495.0), Py(566.0)
    gas_sec = hull(circle_pts(0.0, 0.0, 9.8, 24) + circle_pts(0.0, -13.0, 7.4, 24))
    gas = x_prism("GasCylinder", gas_sec, g0, g1, steel)
    bevel(gas, 0.8, 1)
    seat = prism_yz("SightSeat", poly([(541, 38.2), (558, 38.2), (556, 34.2), (543, 34.2)]), -5.8, 5.8, steel)
    bevel(seat, 0.8, 1)
    fy0, fy1 = Py(545.5), Py(554.0)
    fears = [prism_yz("FrontEar%d" % sx, [(fy0, 13.0), (fy1, 13.0), (fy1 - 1.5, SIGHT_Z + 1.2), (fy0 + 1.5, SIGHT_Z + 1.2)],
                      min(sx * 3.4, sx * 4.8), max(sx * 3.4, sx * 4.8), steel) for sx in (-1, 1)]
    post = prism_yz("Post", [(fy0 + 2.0, 13.0), (fy1 - 2.0, 13.0), (fy1 - 2.8, SIGHT_Z), (fy0 + 2.8, SIGHT_Z)], -0.95, 0.95, bright)
    lock = revolve("GasLock", [(g1, 10.4), (g1 + 0.6, 10.9), (g1 + 9.0, 10.9), (g1 + 9.6, 10.2)], steel, n=20)
    screw = revolve("LockScrew", [(g1, 7.0), (g1 + 11.5, 7.0), (g1 + 12.2, 6.2)], bright, n=6, z=-13.0)
    lug = box("BayonetLug", -3.2, 3.2, Py(556.0), Py(566.0), -24.5, -18.0, steel)
    stack = ring_yz("StackingSwivel", Py(524.0), -26.0, 3.2, 5.6, -1.4, 1.4, bright, verts=12)
    stack_base = box("StackBase", -3.0, 3.0, Py(521.0), Py(527.0), -21.5, -18.5, steel)
    bore = disk("Bore", 3.9, MUZZLE_Y + 0.05, dark, verts=12)
    barrel_node = flat(join([barrel, gas, seat] + fears + [post, lock, screw, lug, stack, stack_base, bore], "Barrel"))

    # ---------------- handguards and bands: the rear handguard over the barrel from the
    # receiver ring to the lower band (the op rod's groove down its right side), the front
    # handguard round the barrel to the gas cylinder, the lower band with its sling swivel
    # and the front band.
    rear_hg = lofted("RearHandguard", [278.2, 282.0, 300.0, 360.0, 392.5], lambda x: 33.0 + max(0.0, 281.0 - x) * 0.4,
                     lambda x: 49.5, lambda x: 16.6, wood, p=2.3)
    cut(rear_hg, box("RodGroove", 8.6, 25.0, Py(277.0), Py(340.0), -1.5, 9.5, wood))
    front_hg = lofted("FrontHandguard", [398.0, 402.0, 440.0, 486.0, 490.5],
                      lambda x: 34.7 + (x - 398.0) * 0.004 + max(0.0, x - 486.0) * 0.6,
                      lambda x: 57.4 - (x - 398.0) * 0.015 - max(0.0, x - 486.0) * 0.5, lambda x: 18.6 - max(0.0, x - 486.0) * 0.5,
                      wood, p=2.4)
    band_sec = superellipse(20.6, (Pz(32.6) - Pz(60.6)) / 2.0, (Pz(32.6) + Pz(60.6)) / 2.0, 2.5, 22)
    lower_band = x_prism("LowerBand", band_sec, Py(392.0), Py(398.5), steel)
    bevel(lower_band, 0.8, 1)
    swivel = ring_yz("BandSwivel", Py(388.5), Pz(64.5) + 1.8, 3.2, 5.6, -1.4, 1.4, bright, verts=12)
    swivel_base = box("BandSwivelBase", -3.0, 3.0, Py(386.0), Py(392.0), Pz(61.0), Pz(60.0), steel)
    fb_sec = superellipse(17.0, (Pz(35.0) - Pz(56.0)) / 2.0, (Pz(35.0) + Pz(56.0)) / 2.0, 2.4, 22)
    front_band = x_prism("FrontBand", fb_sec, Py(489.8), Py(495.5), steel)
    bevel(front_band, 0.6, 1)
    forend = flat(join([rear_hg, front_hg, lower_band, swivel, swivel_base, front_band], "Forend"))

    # ---------------- trigger guard (the big loop that locks the trigger group in), the
    # trigger housing under the well, the safety in the front of the guard; the trigger.
    g_out = prism_yz("GuardLoop", poly([(169.5, 71.5), (199, 71.5), (199.5, 79.0), (196, 84.0), (176, 84.5), (170.5, 80.0)]), -3.6, 3.6, steel)
    cut(g_out, prism_yz("GuardHole", poly([(172.5, 70.0), (196.5, 70.0), (196.8, 78.0), (194.5, 81.6), (177.5, 82.0), (173.0, 78.6)]),
                        -6.0, 6.0, steel))
    housing = box("TriggerHousing", -9.5, 9.5, Py(190.0), Py(255.0), Pz(73.2), Pz(69.0), steel)
    bevel(housing, 1.2, 1)
    safety = prism_yz("Safety", poly([(196.4, 71.0), (198.2, 71.0), (198.0, 76.5), (196.0, 76.0)]), -4.0, 4.0, bright)
    trigger_guard = flat(join([g_out, housing, safety], "TriggerGuard"))
    trig = prism_yz("Trigger", poly([(182.0, 71.0), (184.2, 71.0), (184.6, 76.0), (183.4, 79.8), (181.6, 79.6), (182.4, 75.5)]), -2.6, 2.6, bright)
    pivot(trig, (0.0, Py(183.0), Pz(71.0)))

    # ---------------- bolt, op rod and handle: forward (the game runs them back together).
    bolt_body = revolve("BoltBody", [(-98.0, 9.5), (-97.0, 10.4), (-4.0, 10.4), (-2.0, 9.8)], bright, n=16, z=1.5)
    lug_r = box("BoltLug", 8.0, 13.0, -60.0, -48.0, -2.0, 6.0, bright)
    rod = cyl("OpRod", 3.6, Py(266.0), Py(470.0), bright, x=12.8, z=4.0, verts=10)   # into the wood past the groove
    handle = prism_yz("OpHandle", poly([(256.5, 41.5), (258.0, 34.5), (262.0, 31.8), (271.0, 31.8), (276.5, 35.0), (277.0, 41.5)]),
                      16.0, 25.5, bright)
    bevel(handle, 1.4, 2)
    stem = box("HandleStem", 12.0, 17.0, Py(259.0), Py(275.0), -2.0, 8.0, bright)
    bolt = flat(join([bolt_body, lug_r, rod, handle, stem], "Bolt"))

    # ---------------- the clip in the gun, 8 rounds (the rounds' heads behind the chamber).
    head_y = -86.5
    clip_top = 2.5
    mag = clip("Magazine", head_y, clip_top, steel, brass, copper)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (6.0, Py(236.0), 12.0))
    empty("SightFront", (0.0, (fy0 + fy1) / 2.0, SIGHT_Z))
    empty("SightRear", (0.0, peep_y, SIGHT_Z))

    gf = P(167.0, 73.6)                   # the front of the wrist, where it meets the trigger guard
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - (Py(16.5) - 3.5)) / 25.4,
        "sight_front": [0.0, (fy0 + fy1) / 2.0 * S, SIGHT_Z * S],
        "sight_rear": [0.0, peep_y * S, SIGHT_Z * S],
        "sight_radius_mm": (fy0 + fy1) / 2.0 - peep_y,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "rec_top_m": REC_TOP * S,
        "rec_front_y": Py(278.0) * S,
        "knob": [21.0 * S, Py(267.0) * S, Pz(36.0) * S],
        # The support hand holds the stock under the rear handguard, behind the lower band.
        "handguard_y": [Py(385.0) * S, Py(330.0) * S],
        "rail_top_m": Pz(33.0) * S,
        "forend_center_z_m": ((Pz(33.0) + Pz(60.5)) / 2.0) * S,
        "grip_width_m": 0.034,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 34.0, "depth": 44.0},
        "selector": [0.0, Py(197.3) * S, Pz(73.5) * S],
        "trigger_face": [Py(184.4) * S, Pz(76.0) * S],
        "magazine_top": [0.0, (head_y + 1.0 + CLIP_LEN / 2.0) * S, clip_top * S],
        "thumb_x_extra": 5.0,
    }
    return dims, mag, steel


def center(ob):
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    for v in ob.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    ob.location = (0.0, 0.0, 0.0)


def export(path, only=None):
    for ob in bpy.context.scene.objects:
        ob.select_set(only is not None and ob == only)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, path), export_format="GLB", export_apply=True, export_yup=True,
                              use_selection=only is not None)


if __name__ == "__main__":
    reset()
    dims, mag, steel = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Garand: {tris} tris")
    with open(os.path.join(ASSET_DIR, "garand_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    export("garand.glb")
    # The empty clip that flies out after the 8th shot.
    empty_clip = clip("ClipEmpty", -30.0, 28.0, steel)
    center(empty_clip)
    export("garand_clip_empty.glb", empty_clip)
    bpy.data.objects.remove(empty_clip, do_unlink=True)
    center(mag)
    export("garand_clip.glb", mag)
    print("wrote garand.glb, garand_clip.glb, garand_clip_empty.glb", json.dumps(dims))
