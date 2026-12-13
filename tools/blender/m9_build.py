"""Builds the Beretta M9 (92FS) in 9x19mm: the open-top slide with its front bridge, the
slide-mounted safety/decocker levers, the exposed hammer (cocked), the big trigger guard
with the squared, hooked front, plastic grip panels, a 3-dot dovetail rear sight and the
integral front blade, the 15-round magazine (and a 20-round extended one, which sticks
out under the grip).

Usage:  python3 m9_build.py <asset_dir>
Writes <asset_dir>/m9.glb, mag_m9.glb and mag_m9_20.glb (each magazine on its own,
centred, for the item) and m9_dims.json.

Built to the published figures: 217 mm overall, 137 mm high, 38 mm wide over the levers
(33 mm grip), 125 mm (4.92 in) barrel, 158 mm sight radius, about 950 g unloaded.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, breech face
at Y = 0, bore at Z = 0; exported Y-up so Godot sees -Z forward.

Shapes: angular (the user's taste): the slide is extruded from a chamfered cross-section
(the real one is rounded on top), the open top cut out between the breech and the front
bridge so the barrel shows; the grip is lofted from chamfered sections square to its
axis; the grip panels are flat slabs with bevelled edges and a checkered normal map.

Game nodes: Frame, Slide (origin at 0; carries the sights, levers, the Barrel and the
Muzzle, SightFront, SightRear and EjectionPort markers), Hammer (pivot on its pin),
Trigger, Magazine (an empty: Mag15 and Mag20 under it, the game shows the one that's in).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, ring_loft, smooth, sweep  # noqa: E402
from m1911_build import prism_xz, uv_box  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")

# The reference photo (the user's, left side, muzzle left: 330 x 221) traced at 4x:
# 306 px of gun = 217 mm, so 0.709 mm a photo pixel; the bore is the muzzle's centre
# (row 26.5), the muzzle is 125 mm ahead of the breech face (column 9.5).
MM = 217.0 / 306.0


def P(xb, yb):
    """A point on the 4x photo -> (y, z) mm in gun space."""
    return (125.0 - (xb / 4.0 - 9.5) * MM, (26.5 - yb / 4.0) * MM)


def Ps(pts):
    return [P(x, y) for x, y in pts]


SLIDE_HW = 15.0                         # 30 mm slide (38 over the levers)
FRAME_HW = 11.8
GRIP_HW = 12.3                          # the frame's grip; the panels make it 33 mm
MUZZLE_Y = 125.0
SIGHT_Z = 11.0                          # front blade tip = rear notch bottom
FRONT_Y, REAR_Y = P(125, 0)[0], P(1030, 0)[0]      # ~160 mm (Beretta: 158)
NOTCH_HW = 1.75
TRAVEL = 50.0
GRIP_A = math.atan2(115.0, 450.0)       # the front strap's rake in the photo (14 degrees)
D = (-math.sin(GRIP_A), -math.cos(GRIP_A))
F = (math.cos(GRIP_A), -math.sin(GRIP_A))
MAG_FRONT_TOP = P(843, 212)
MAG_DEPTH = 35.0
MAG_HW = 11.0
MAG15_L = (P(843, 212)[1] - P(986, 788)[1]) / math.cos(GRIP_A)
MAG20_EXTRA = 24.0
HAMMER_PIN = P(1135, 188)


def axp(u, v):
    """u mm down the magazine's axis from the top of its front edge, v mm back from it."""
    c = MAG_FRONT_TOP
    return (c[0] + D[0] * u - F[0] * v, c[1] + D[1] * u - F[1] * v)


def magazine(name, length, mats):
    """Blued steel tube, a round showing at the lips, the polymer floor plate."""
    steel, poly, brass = mats
    body = prism_yz(name + "Body", [axp(-1.0, 0.0), axp(-1.0, MAG_DEPTH), axp(length, MAG_DEPTH), axp(length, 0.0)],
                    -MAG_HW, MAG_HW, steel)
    bevel(body, 1.6, 1)
    lips = prism_yz(name + "Lips", [axp(-3.0, 6.0), axp(-3.0, MAG_DEPTH - 4.0), axp(0.0, MAG_DEPTH - 2.0), axp(0.0, 4.0)],
                    -MAG_HW + 2.0, MAG_HW - 2.0, steel)
    rnd = cyl(name + "Round", 4.6, 0.0, 26.0, brass, verts=10)
    rnd.rotation_euler = (-GRIP_A, 0.0, 0.0)
    q = axp(-2.5, MAG_DEPTH - 3.0)
    rnd.location = (1.8 * S, q[0] * S, (q[1] + 1.0) * S)
    # The floor plate: a lip at the front, the back square, a little wider than the tube.
    plate = prism_yz(name + "Plate", [axp(length - 1.0, -2.0), axp(length - 1.0, MAG_DEPTH + 3.0), axp(length + 6.0, MAG_DEPTH + 3.0),
                                      axp(length + 6.5, MAG_DEPTH + 1.0), axp(length + 6.5, -2.5), axp(length + 3.0, -4.0)],
                     -MAG_HW - 1.6, MAG_HW + 1.6, poly)
    bevel(plate, 1.4, 1)
    holes = []
    for k in range(5):
        u = 12.0 + k * 18.0
        if u > length - 8.0:
            break
        for sx in (-1, 1):
            h = cyl(name + "Witness%d%d" % (k, sx), 1.3, 0.0, 0.3, poly, verts=8)
            h.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            w = axp(u, MAG_DEPTH - 6.0)
            h.location = (sx * (MAG_HW - 0.1) * S, w[0] * S, w[1] * S)
            holes.append(h)
    return join([body, lips, rnd, plate] + holes, name)


def checker_material():
    """The grip panels' checkering: small square pyramids on the diagonal (1.4 mm), as a
    normal map over black plastic."""
    import numpy as np
    W = 128
    t = (np.arange(W) + 0.5) / W * 8.0
    U, V = np.meshgrid(t, t)
    a, b = (U + V) / 1.4142 / 1.4, (U - V) / 1.4142 / 1.4
    tri = lambda x: 1.0 - 2.0 * np.abs(x - np.floor(x) - 0.5)
    h = np.minimum(tri(a), tri(b))
    du = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * W / 8.0 / 2.0
    dv = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * W / 8.0 / 2.0
    n = np.dstack([-du * 0.3, -dv * 0.3, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    px = np.dstack([(n + 1.0) * 0.5, np.ones_like(h)])
    img = bpy.data.images.new("M9Checker", W, W, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.file_format = "PNG"
    img.pack()
    m = material("M9Grips", (0.025, 0.025, 0.027), rough=0.75, metal=0.0)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(nd for nd in nodes if nd.type == "BSDF_PRINCIPLED")
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = img
    nm = nodes.new("ShaderNodeNormalMap")
    links.new(tn.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def chamfer_top(ob, hw, top, c, y0, y1, mat):
    """Bevel the two top long edges of a part off at 45 degrees (c mm)."""
    for sx in (-1, 1):
        cut(ob, prism_xz("Ch%d" % sx, [(sx * (hw + 1.0), top - c - 1.0), (sx * (hw + 1.0), top + 1.0), (sx * (hw - c - 1.0), top + 1.0)],
                         y0, y1, mat))


def build():
    steel = material("M9Slide", (0.04, 0.041, 0.045), rough=0.5, metal=0.55)        # Bruniton black
    frame_mat = material("M9Frame", (0.035, 0.035, 0.038), rough=0.6, metal=0.4)    # anodised aluminium
    barrel_mat = material("BarrelSteel", (0.1, 0.1, 0.105), rough=0.4, metal=0.75)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    white = material("SightWhite", (0.88, 0.88, 0.85), rough=0.6, metal=0.0)
    red = material("RedDot", (0.7, 0.05, 0.04), rough=0.5, metal=0.0)
    grip_mat = checker_material()
    medal = material("M9Medal", (0.3, 0.3, 0.31), rough=0.4, metal=0.8)
    screw = material("ScrewSteel", (0.55, 0.55, 0.56), rough=0.35, metal=0.9)
    brass = material("Brass", (0.75, 0.55, 0.22), rough=0.35, metal=0.9)
    mag_poly = material("MagPolymer", (0.03, 0.03, 0.033), rough=0.8, metal=0.0)

    # ---------------- slide: its side outline from the photo - the tall front bridge
    # wrapping down round the guide rod, the low walls along the open top (the barrel
    # shows over them), the full-height back with the serrations - then the top edges
    # chamfered (the real one is rounded) and the inside hollowed out.
    out = Ps([(88, 62), (185, 62), (192, 70), (200, 112), (230, 118), (700, 118), (735, 112), (742, 70), (1105, 68), (1112, 100),
              (1128, 150), (1150, 205), (190, 205), (185, 258), (135, 258), (100, 245), (88, 215)])
    slide = prism_yz("SlideBody", out, -SLIDE_HW, SLIDE_HW, steel)
    top = P(0, 68)[1]
    y0, y1 = P(1160, 0)[0], P(80, 0)[0]
    chamfer_top(slide, SLIDE_HW, top, 4.5, y0, y1, steel)
    # The open top: between the walls, from the breech to the bridge (the barrel's room).
    cut(slide, box("OpenTop", -SLIDE_HW + 2.6, SLIDE_HW - 2.6, P(742, 0)[0], P(190, 0)[0], -9.0, top + 2.0, steel))
    cut(slide, box("Channel", -FRAME_HW - 0.3, FRAME_HW + 0.3, P(1140, 0)[0], P(188, 0)[0], P(0, 206)[1] - 1.0, -9.0, steel))
    cut(slide, cyl("MuzzleCut", 7.3, P(200, 0)[0], P(80, 0)[0], steel, verts=20))
    gz = P(0, 225)[1]
    cut(slide, cyl("SpringHole", 4.8, P(150, 0)[0], P(80, 0)[0], steel, z=gz, verts=14))
    cut(slide, box("Port", 1.0, SLIDE_HW + 2.0, 1.0, 32.0, P(0, 150)[1], top + 2.0, steel))
    for k in range(11):
        x0 = 752 + k * 19
        y_a, y_b = P(x0 + 7, 0)[0], P(x0, 0)[0]
        for sx in (-1, 1):
            cut(slide, box("Serr%d%d" % (k, sx), *((SLIDE_HW - 0.7, SLIDE_HW + 2.0) if sx > 0 else (-SLIDE_HW - 2.0, -SLIDE_HW + 0.7)),
                           y_a, y_b, P(0, 203)[1], P(0, 135)[1], steel))
    bevel(slide, 0.5, 1)
    # Sights: the integral front blade on the bridge, the dovetailed rear with two dots.
    post = prism_yz("FrontBlade", [(P(150, 0)[0], P(0, 63)[1]), (P(100, 0)[0], P(0, 63)[1]), (P(112, 0)[0], SIGHT_Z), (P(140, 0)[0], SIGHT_Z)],
                    -NOTCH_HW + 0.15, NOTCH_HW - 0.15, steel)
    bevel(post, 0.3, 1)
    fdot = cyl("FrontDot", 0.85, FRONT_Y - 2.9, FRONT_Y - 2.4, white, z=SIGHT_Z - 1.4, verts=12)
    ry0, ry1 = P(1056, 0)[0], P(1006, 0)[0]
    rs = prism_yz("RearSight", [(ry0, top - 0.3), (ry1, top - 0.3), (ry1 - 2.0, SIGHT_Z + 2.4), (ry0, SIGHT_Z + 2.4)], -8.0, 8.0, steel)
    for sx in (-1, 1):
        cut(rs, prism_xz("RsTaper%d" % sx, [(sx * 8.4, SIGHT_Z + 3.0), (sx * 8.4, top + 0.5), (sx * 6.2, SIGHT_Z + 3.0)], ry0 - 1.0, ry1 + 1.0, steel))
    cut(rs, box("Notch", -NOTCH_HW, NOTCH_HW, ry0 - 1.0, ry1 + 1.0, SIGHT_Z, SIGHT_Z + 5.0, steel))
    bevel(rs, 0.4, 1)
    dots = [cyl("RearDot%d" % sx, 0.85, ry0 - 0.25, ry0 + 0.2, white, x=sx * 4.4, z=SIGHT_Z + 0.5, verts=12) for sx in (-1, 1)]
    # The safety/decocker: a drum through the back of the slide and a curved paddle on
    # each side, its ear up by the hammer; the red dot under it shows when it's on fire.
    levers = []
    lever_pts = Ps([(1048, 108), (1096, 80), (1118, 92), (1116, 140), (1088, 190), (1030, 198), (1012, 186), (1062, 162), (1080, 128)])
    for sx in (-1, 1):
        x0, x1 = (SLIDE_HW - 0.2, SLIDE_HW + 2.6) if sx > 0 else (-SLIDE_HW - 2.6, -SLIDE_HW + 0.2)
        ear = prism_yz("Lever%d" % sx, lever_pts, x0, x1, steel)
        bevel(ear, 0.6, 1)
        levers.append(ear)
        for k in range(4):
            a, b = P(1104 - k * 0, 84 + k * 9), P(1116, 88 + k * 9)
            levers.append(box("LeverRib%d%d" % (sx, k), *((x1 - 0.2, x1 + 0.3) if sx > 0 else (x0 - 0.3, x0 + 0.2)),
                              P(1116, 0)[0], P(1098, 0)[0], P(0, 90 + k * 10)[1] - 0.5, P(0, 90 + k * 10)[1], steel))
    rd = P(1036, 182)
    levers.append(cyl("RedDot", 1.1, 0.0, 0.3, red, verts=10))
    levers[-1].rotation_euler = (0.0, 0.0, math.pi / 2)
    levers[-1].location = (-(SLIDE_HW - 0.05) * S, rd[0] * S, rd[1] * S)
    fp = cyl("FiringPin", 1.6, P(1150, 0)[0] - 0.3, P(1150, 0)[0] + 0.2, dark, z=0.0, verts=10)
    extractor = box("Extractor", SLIDE_HW - 0.3, SLIDE_HW + 0.5, -14.0, 2.0, -2.5, 2.0, steel)
    slide = join([slide, rs, post, fdot, fp, extractor] + dots + levers, "Slide")
    for poly in slide.data.polygons:
        poly.use_smooth = False

    # ---------------- barrel: the chamber block (it fills the open top behind), the tube
    # out past the bridge to the crown, the locking block under it.
    btop = P(0, 70)[1]
    block = box("ChamberBlock", -8.0, 8.0, 0.0, 28.0, -7.0, btop, barrel_mat)
    bevel(block, 1.2, 1)
    tube = cyl("Tube", 7.1, 26.0, MUZZLE_Y, barrel_mat, verts=20)
    crown = cyl("Crown", 7.2, MUZZLE_Y - 1.2, MUZZLE_Y, barrel_mat, verts=20)
    bore = cyl("Bore", 4.5, MUZZLE_Y - 3.0, MUZZLE_Y + 0.1, dark, verts=14)
    lock = box("LockBlock", -9.0, 9.0, 10.0, 28.0, P(0, 205)[1], -7.0, barrel_mat)
    barrel = join([block, tube, crown, bore, lock], "Barrel")
    smooth(barrel, 40.0)

    # ---------------- frame: one outline from the photo - the dust cover under the slide,
    # the band over the trigger, the tang sweeping back under the hammer - then the grip.
    fr = Ps([(188, 205), (1150, 205), (1200, 222), (1240, 255), (1262, 285), (1248, 302), (1210, 320), (1200, 348), (892, 348),
             (870, 300), (600, 298), (566, 282), (560, 272), (200, 270), (190, 262)])
    frame = prism_yz("FrameBody", fr, -FRAME_HW, FRAME_HW, frame_mat)
    cut(frame, box("HammerSlot", -4.0, 4.0, P(1200, 0)[0], P(1100, 0)[0], P(0, 225)[1], P(0, 200)[1], frame_mat))
    bevel(frame, 1.6, 1)
    # The trigger guard: a band round the photo's opening.
    guard = sweep("Guard", Ps([(568, 272), (572, 330), (582, 395), (608, 440), (660, 463), (730, 470), (795, 462), (843, 436),
                               (870, 395), (885, 348)]), 9.6, 4.4, frame_mat)
    bevel(guard, 1.0, 1)
    # The grip: its side outline (straight front strap, the back strap swelling into the
    # palm), extruded and chamfered all round.
    gr = Ps([(888, 345), (912, 435), (936, 525), (960, 620), (984, 718), (998, 792), (1250, 796), (1250, 700), (1240, 560),
             (1224, 440), (1205, 345)])
    grip = prism_yz("Grip", gr, -GRIP_HW, GRIP_HW, frame_mat)
    bevel(grip, 2.4, 1)
    cut(grip, prism_yz("Well", [axp(MAG15_L - 12.0, -1.0), axp(MAG15_L - 12.0, MAG_DEPTH + 1.0), axp(MAG15_L + 3.0, MAG_DEPTH + 1.0),
                                axp(MAG15_L + 3.0, -1.0)], -MAG_HW - 0.5, MAG_HW + 0.5, dark))
    # Grip panels: flat slabs on each side, bevelled, the round medallion, two screws.
    panels = []
    pp = Ps([(900, 252), (1180, 246), (1212, 335), (1235, 560), (1240, 762), (1226, 782), (1008, 782), (992, 760), (966, 640),
             (938, 512), (914, 412), (904, 330)])
    for sx in (-1, 1):
        x0, x1 = (GRIP_HW - 0.3, GRIP_HW + 4.2) if sx > 0 else (-GRIP_HW - 4.2, -GRIP_HW + 0.3)
        pn = prism_yz("Panel%d" % sx, pp, x0, x1, grip_mat)
        bevel(pn, 1.3, 1)
        uv_box(pn, 8.0)
        panels.append(pn)
        xo = (GRIP_HW + 4.15) * sx
        for name, c, r, m, h in (("Medal", (1040, 470), 10.5, medal, 0.4), ("MedalIn", (1040, 470), 8.0, grip_mat, 0.55),
                                 ("ScrewA", (985, 295), 3.4, screw, 0.6), ("ScrewB", (1095, 700), 3.4, screw, 0.6)):
            d = cyl(name + str(sx), r, 0.0, h, m, verts=16)
            d.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            q = P(*c)
            d.location = (xo * S, q[0] * S, q[1] * S)
            panels.append(d)
    # Controls (left side): slide stop, takedown lever, the magazine release button;
    # the takedown button on the right; pins.
    ctrl = []
    ctrl.append(prism_yz("SlideStop", Ps([(722, 210), (952, 210), (958, 238), (880, 242), (860, 228), (722, 226)]),
                         -FRAME_HW - 1.5, -FRAME_HW + 0.3, steel))
    ctrl.append(prism_yz("Takedown", Ps([(574, 208), (648, 208), (646, 246), (614, 268), (592, 282), (574, 262)]),
                         -FRAME_HW - 1.3, -FRAME_HW + 0.3, steel))
    for name, c, r, x, h in (("TdPivot", (590, 272), 2.4, -FRAME_HW - 1.2, 0.5), ("MagRelease", (906, 440), 4.0, -GRIP_HW - 4.6, 2.4),
                             ("TdButton", (590, 250), 2.6, FRAME_HW - 0.2, 1.2), ("TriggerPin", (745, 292), 1.5, -FRAME_HW - 0.2, 0.4),
                             ("HammerPinL", (1135, 188), 1.8, -FRAME_HW - 0.2, 0.4)):
            d = cyl(name, r, 0.0, h, steel, verts=12)
            sgn = 1 if x > 0 else -1
            d.rotation_euler = (0.0, 0.0, -sgn * math.pi / 2)
            q = P(*c)
            d.location = (x * S, q[0] * S, q[1] * S)
            ctrl.append(d)
    rod = cyl("GuideRod", 3.0, P(150, 0)[0], P(92, 0)[0], barrel_mat, z=gz, verts=12)
    lan = cyl("Lanyard", 3.0, 0.0, 2.4, steel, verts=12)
    lan.rotation_euler = (0.0, 0.0, -math.pi / 2)
    q = P(1222, 802)
    lan.location = (-1.2 * S, q[0] * S, q[1] * S)
    frame = join([frame, guard, grip, rod, lan] + panels + ctrl, "Frame")
    for poly in frame.data.polygons:
        poly.use_smooth = False

    # ---------------- hammer (cocked), the spur with its ring; on its pin.
    hammer = prism_yz("Hammer", Ps([(1112, 205), (1122, 140), (1138, 98), (1160, 76), (1184, 80), (1192, 104), (1176, 130),
                                    (1152, 150), (1148, 205)]), -3.4, 3.4, steel)
    ring = cyl("HammerRing", 2.4, 0.0, 10.0, steel, verts=12)
    ring.rotation_euler = (0.0, 0.0, -math.pi / 2)
    q = P(1163, 102)
    ring.location = (-5.0 * S, q[0] * S, q[1] * S)
    cut(hammer, ring)
    bevel(hammer, 0.4, 1)
    pivot(hammer, (0.0, HAMMER_PIN[0], HAMMER_PIN[1]))

    # ---------------- trigger: the curved blade, its pin at the top of the guard.
    shoe = sweep("TriggerShoe", Ps([(745, 296), (744, 345), (728, 395), (700, 428), (668, 446)]), 6.4, 4.0, steel)
    bevel(shoe, 0.5, 1)
    trigger = join([shoe], "Trigger")
    tp = P(745, 292)
    pivot(trigger, (0.0, tp[0], tp[1]))

    # ---------------- magazines.
    mats = (steel, mag_poly, brass)
    mag15 = magazine("Mag15", MAG15_L, mats)
    mag20 = magazine("Mag20", MAG15_L + MAG20_EXTRA, mats)
    mag_node = empty("Magazine", (0.0, 0.0, 0.0))
    for m in (mag15, mag20):
        m.parent = mag_node

    barrel.parent = slide
    for name, loc in (("Muzzle", (0.0, MUZZLE_Y, 0.0)), ("EjectionPort", (SLIDE_HW + 1.0, 16.0, 3.0)),
                      ("SightFront", (0.0, FRONT_Y, SIGHT_Z)), ("SightRear", (0.0, REAR_Y, SIGHT_Z))):
        e = empty(name, loc)
        e.parent = slide

    tf = P(744, 380)
    gf = P(888, 345)
    dims = {
        "barrel_in": 125.0 / 25.4,
        "overall_length_mm": MUZZLE_Y - P(1262, 0)[0],
        "height_with_mag_mm": (SIGHT_Z + 2.4) - axp(MAG15_L + 6.5, MAG_DEPTH)[1],
        "width_mm": 2 * (SLIDE_HW + 2.6),
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "sight_height_mm": SIGHT_Z,
        "slide_top_m": top * S,
        "slide_travel_m": TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "grip": {"angle": math.degrees(GRIP_A), "front_top": list(gf), "depth": 56.0, "half_width": GRIP_HW + 4.2},
        "trigger_face": [tf[0] * S, tf[1] * S],
        "mag_axis": [0.0, -math.cos(GRIP_A), math.sin(GRIP_A)],
        "mag20_extra_mm": MAG20_EXTRA,
    }
    return dims, mag15, mag20


def export_alone(ob, path):
    """One magazine on its own, centred (for its inventory item)."""
    import mathutils
    for o in bpy.context.scene.objects:
        o.select_set(False)
    dup = ob.copy()
    dup.data = ob.data.copy()
    dup.parent = None
    bpy.context.scene.collection.objects.link(dup)
    dup.matrix_world = mathutils.Matrix.Identity(4)
    lo = [min(v.co[i] for v in dup.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in dup.data.vertices) for i in range(3)]
    for v in dup.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    dup.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, use_selection=True)
    bpy.data.objects.remove(dup)


if __name__ == "__main__":
    reset()
    dims, mag15, mag20 = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH" and ob.name != "Mag20":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"M9: {tris} tris")
    with open(os.path.join(ASSET_DIR, "m9_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m9.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    export_alone(mag15, os.path.join(ASSET_DIR, "mag_m9.glb"))
    export_alone(mag20, os.path.join(ASSET_DIR, "mag_m9_20.glb"))
    print("wrote m9.glb, mag_m9.glb, mag_m9_20.glb", json.dumps(dims))
