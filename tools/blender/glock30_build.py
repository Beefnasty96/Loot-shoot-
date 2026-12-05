"""Builds the Glock 30 (Gen4) in .45 ACP: polymer frame, the square slide, polymer sights
(white-outline U notch, white-dot post), the blade trigger, the 10-round magazine (and
the Glock 21's 13-rounder, which fits it and sticks out under the grip).

Usage:  python3 glock30_build.py <asset_dir>
Writes <asset_dir>/glock30.glb, mag_g30.glb and mag_g21.glb (each magazine on its own,
centred, for the item) and glock30_dims.json.

Built to Glock's published figures (Gen4): 177 mm overall, slide 172 mm long and 28.5 mm
wide, 35 mm wide overall, 122 mm high with the magazine, 96 mm barrel, 150 mm sight radius
(polymer sights), 72.5 mm trigger reach, the 22 degree grip.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, breech face
at Y = 0, bore at Z = 0; exported Y-up so Godot sees -Z forward.

Shapes: the slide is extruded from its real cross-section (flat sides, the 45 degree top
chamfers) with the nose bevelled; the grip is lofted from rounded sections square to its
axis (the D-shaped front strap with its two finger grooves, flatter back strap, the flare
at the bottom); the trigger guard is a rounded bar along its outline (the square front
with the little hook); the frame carries the Gen4 rough texture as a normal map.

Game nodes: Frame, Slide (origin at 0 so parts on it are built in gun space; it carries
the sights, the Barrel, the MosCover plate over the optic cut and the Muzzle, SightFront,
SightRear and EjectionPort markers), Trigger, Magazine (an empty: Mag10 and Mag13 under
it, the game shows the one that's in).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, from_data, join, material, prism_yz, reset, ring_loft, smooth  # noqa: E402
from m1911_build import prism_xz, uv_box  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")

SLIDE_Y0, SLIDE_Y1 = -76.0, 96.0        # 172 mm
SLIDE_TOP, SLIDE_BOT = 12.5, -17.5
SLIDE_HW = 14.25                        # 28.5 mm
MUZZLE_Y = 95.6                         # 96 mm barrel, a hair inside the slide
SIGHT_Z = SLIDE_TOP + 4.4               # front post tip = rear notch bottom
FRONT_Y, REAR_Y = 88.5, -61.5           # 150 mm sight radius
NOTCH_HW = 1.7                          # 0.135 in notch (and post)
TRAVEL = 46.0                           # the slide's run back
GRIP_A = math.radians(22.0)
D = (-math.sin(GRIP_A), -math.cos(GRIP_A))        # down the grip (y, z)
F = (math.cos(GRIP_A), -math.sin(GRIP_A))         # across the grip, toward the front
GRIP_FRONT = (-11.0, -44.0)            # front strap, under the guard
GRIP_DEPTH = 52.0
GRIP_HW = 16.0
FRONT_BOT_Z = -98.0                     # front of the grip's bottom (it's square to the grip: higher at the back)
MAG_C0 = (-26.9, -14.0)                 # top of the magazine's centre line
MAG_HW, MAG_HD = 12.25, 18.0
MAG10_L = 80.1                          # down the grip to the floor plate
MAG13_EXTRA = 18.0                      # the G21 magazine's three more rounds


def front_y(z):
    return GRIP_FRONT[0] + (z - GRIP_FRONT[1]) * math.tan(GRIP_A)


def back_y(z):
    """The back strap line (the grip's depth back from the front strap)."""
    zb = FRONT_BOT_Z + GRIP_DEPTH * math.sin(GRIP_A)
    yb = front_y(FRONT_BOT_Z) - GRIP_DEPTH * math.cos(GRIP_A)
    return yb + (z - zb) * math.tan(GRIP_A)


def axp(u, v, c=MAG_C0):
    """u mm down the grip axis, v mm toward the front, from c."""
    return (c[0] + D[0] * u + F[0] * v, c[1] + D[1] * u + F[1] * v)


def magazine(name, length, mats):
    steel, poly, dark = mats
    body = prism_yz(name + "Body", [axp(-1.0, -MAG_HD), axp(-1.0, MAG_HD), axp(length, MAG_HD), axp(length, -MAG_HD)],
                    -MAG_HW, MAG_HW, poly)
    bevel(body, 3.0, 2)
    lips = prism_yz(name + "Lips", [axp(-3.0, -MAG_HD + 6), axp(-3.0, MAG_HD - 4), axp(0.0, MAG_HD - 4), axp(0.0, -MAG_HD + 6)],
                    -MAG_HW + 2.5, MAG_HW - 2.5, steel)
    follower = prism_yz(name + "Top", [axp(-0.5, -MAG_HD + 3), axp(-0.5, MAG_HD - 2), axp(0.5, MAG_HD - 2), axp(0.5, -MAG_HD + 3)],
                        -MAG_HW + 1.0, MAG_HW - 1.0, dark)
    # The floor plate: thicker at the front, with the lip you strip it out by.
    plate = prism_yz(name + "Plate", [axp(length - 1.0, -MAG_HD - 1.2), axp(length - 1.0, MAG_HD + 1.5), axp(length + 1.5, MAG_HD + 4.0),
                                      axp(length + 5.0, MAG_HD + 3.5), axp(length + 4.5, -MAG_HD - 1.2)], -MAG_HW - 1.3, MAG_HW + 1.3, poly)
    bevel(plate, 1.6, 2)
    # Witness holes up the back (the round count).
    holes = []
    for k, n in enumerate((5, 7, 10, 13)):
        u = 8.0 + (n - 1) * 6.2
        if u > length - 6.0:
            break
        holes.append(prism_yz(name + "Witness%d" % k, [axp(u - 1.3, -MAG_HD - 0.15), axp(u + 1.3, -MAG_HD - 0.15),
                                                        axp(u + 1.3, -MAG_HD + 0.4), axp(u - 1.3, -MAG_HD + 0.4)], -1.3, 1.3, dark))
    return join([body, lips, follower, plate] + holes, name)


def rtf_material():
    """The Gen4 frame's rough texture: a tight grid of little pyramids, as a normal map
    (1 mm pitch) over the polymer's black."""
    import numpy as np
    W = 128
    t = (np.arange(W) + 0.5) / W * 8.0                      # 8 mm a tile, 1 mm pyramids
    U, V = np.meshgrid(t, t)
    tri = lambda a: 1.0 - 2.0 * np.abs(a - np.floor(a) - 0.5)
    h = np.minimum(tri(U), tri(V))
    du = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * W / 8.0 / 2.0
    dv = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * W / 8.0 / 2.0
    depth = 0.25
    n = np.dstack([-du * depth, -dv * depth, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    px = np.dstack([(n + 1.0) * 0.5, np.ones_like(h)])
    img = bpy.data.images.new("GlockRTF", W, W, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(px.astype(np.float32).ravel())
    img.file_format = "PNG"
    img.pack()
    m = material("GlockGrip", (0.03, 0.03, 0.032), rough=0.9, metal=0.0)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(nd for nd in nodes if nd.type == "BSDF_PRINCIPLED")
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = img
    nm = nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.0
    links.new(tn.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def se(c, s, a, b, pa=2.6, pb=2.6):
    """A superellipse point: half sizes a (x) and b, exponents for each."""
    return (a * math.copysign(abs(c) ** (2 / pa), c), b * math.copysign(abs(s) ** (2 / pb), s))


def pipe(name, path, hx, hn, mat, n=16, p=2.8):
    """A rounded bar (half width hx across X, half thickness hn) along a y-z path."""
    from mathutils import Vector
    rings = []
    m = len(path)
    for i, (y, z) in enumerate(path):
        ya, za = path[max(0, i - 1)]
        yb, zb = path[min(m - 1, i + 1)]
        t = Vector((yb - ya, zb - za)).normalized()
        nv = Vector((-t.y, t.x))
        ring = []
        for k in range(n):
            a = 2 * math.pi * k / n
            x, d = se(math.cos(a), math.sin(a), hx, hn, p, p)
            ring.append((x, y + nv.x * d, z + nv.y * d))
        rings.append(ring)
    return ring_loft(name, rings, mat)


def grip_loft(mat, dark):
    """The grip: rounded sections square to its axis, from inside the frame down to the
    bottom (square to the axis too). The front strap is D-shaped with two finger grooves,
    the back strap flatter; the bottom flares a little at the magazine well."""
    zc0 = -24.0
    c0 = (GRIP_FRONT[0] + (zc0 - 26.0 * F[1] - GRIP_FRONT[1]) * math.tan(GRIP_A) - 26.0 * F[0], zc0)
    zb = FRONT_BOT_Z + GRIP_DEPTH * math.sin(GRIP_A)
    bot_c = (front_y(FRONT_BOT_Z) - 26.0 * F[0], FRONT_BOT_Z - 26.0 * F[1])
    u_end = (c0[1] - bot_c[1]) / math.cos(GRIP_A)
    rings = []
    us = [-8.0 + k * 3.5 for k in range(int((u_end + 8.0) / 3.5) + 1)] + [u_end - 0.8, u_end]
    us = sorted(set(round(u, 2) for u in us if u <= u_end))
    for u in us:
        c = (c0[0] + D[0] * u, c0[1] + D[1] * u)
        bf = GRIP_DEPTH / 2.0
        # Finger grooves on the front strap (the G30's two), the undercut under the guard.
        bf += 1.3 * math.cos((u - 32.0) / 18.0 * 2 * math.pi) * (1.0 if 14.0 < u < 62.0 else 0.0)
        bf -= 1.2 * max(0.0, 1.0 - abs(u - 8.0) / 6.0)
        flare = max(0.0, (u - (u_end - 7.0)) / 7.0) * 1.2
        # Up top it narrows into the frame (13 mm a side), hidden inside the band and tang.
        narrow = min(1.0, max(0.0, (u - 2.0) / 12.0))
        hw, bb = 12.8 + (GRIP_HW - 12.8) * narrow + flare, GRIP_DEPTH / 2.0 + flare
        bf += flare
        ring = []
        for k in range(28):
            a = 2 * math.pi * k / 28
            co, si = math.cos(a), math.sin(a)
            x, v = se(co, si, hw, bf if si > 0 else bb, 2.9, 2.3 if si > 0 else 3.4)
            ring.append((x, c[0] + F[0] * v, c[1] + F[1] * v))
        rings.append(ring)
    ob = ring_loft("Grip", rings, mat)
    ob.data.materials.append(dark)
    ob.data.polygons[-1].material_index = 1          # the magazine well's mouth
    uv_box(ob, 8.0)
    return ob


def build():
    steel = material("GlockSlide", (0.035, 0.036, 0.04), rough=0.55, metal=0.5)      # nitrided black
    frame_mat = material("GlockFrame", (0.028, 0.028, 0.03), rough=0.8, metal=0.0)   # polymer
    grip_mat = rtf_material()
    barrel_mat = material("BarrelSteel", (0.1, 0.1, 0.105), rough=0.45, metal=0.7)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    white = material("SightWhite", (0.85, 0.85, 0.82), rough=0.6, metal=0.0)
    sight_mat = material("SightPolymer", (0.03, 0.03, 0.032), rough=0.7, metal=0.0)
    mag_poly = material("MagPolymer", (0.03, 0.03, 0.033), rough=0.8, metal=0.0)

    # ---------------- slide, from its cross-section: flat sides, the 45 degree chamfers
    # up to a 21 mm flat top. The nose bevelled underneath, the port on the top right.
    ch = 4.0
    sec = [(-SLIDE_HW, SLIDE_BOT + 0.6), (-SLIDE_HW + 0.6, SLIDE_BOT), (SLIDE_HW - 0.6, SLIDE_BOT), (SLIDE_HW, SLIDE_BOT + 0.6),
           (SLIDE_HW, SLIDE_TOP - ch), (SLIDE_HW - ch, SLIDE_TOP), (-SLIDE_HW + ch, SLIDE_TOP), (-SLIDE_HW, SLIDE_TOP - ch)]
    slide = prism_xz("SlideBody", sec, SLIDE_Y0, SLIDE_Y1, steel)
    bevel(slide, 0.5, 1)
    # Nose: the bottom front cut back at an angle, and a smaller one along the top.
    cut(slide, prism_yz("NoseCut", [(SLIDE_Y1 - 12.0, SLIDE_BOT - 1.0), (SLIDE_Y1 + 1.0, SLIDE_BOT - 1.0), (SLIDE_Y1 + 1.0, -4.0)],
                        -SLIDE_HW - 1.0, SLIDE_HW + 1.0, steel))
    cut(slide, prism_yz("NoseTop", [(SLIDE_Y1 - 3.0, SLIDE_TOP + 1.0), (SLIDE_Y1 + 1.0, SLIDE_TOP + 1.0), (SLIDE_Y1 + 1.0, SLIDE_TOP - 3.0)],
                        -SLIDE_HW - 1.0, SLIDE_HW + 1.0, steel))
    cut(slide, prism_xz("NoseSides", [(-SLIDE_HW - 1.0, SLIDE_BOT - 1.0), (-SLIDE_HW + 1.6, SLIDE_BOT - 1.0), (-SLIDE_HW - 1.0, SLIDE_TOP + 1.0)],
                        SLIDE_Y1 - 2.0, SLIDE_Y1 + 1.0, steel))
    cut(slide, prism_xz("NoseSidesR", [(SLIDE_HW + 1.0, SLIDE_BOT - 1.0), (SLIDE_HW - 1.6, SLIDE_BOT - 1.0), (SLIDE_HW + 1.0, SLIDE_TOP + 1.0)],
                        SLIDE_Y1 - 2.0, SLIDE_Y1 + 1.0, steel))
    # Ejection port: across the top from just left of centre, down the right side.
    cut(slide, box("PortCut", -4.0, SLIDE_HW + 3.0, 4.0, 43.0, 1.0, SLIDE_TOP + 3.0, steel))
    cut(slide, cyl("MuzzleCut", 7.9, 80.0, SLIDE_Y1 + 3.0, steel, verts=20))
    # Recoil spring hole under the bore, with the guide rod's end in it.
    cut(slide, cyl("SpringHole", 4.6, SLIDE_Y1 - 6.0, SLIDE_Y1 + 3.0, steel, z=-11.0, verts=14))
    rod = cyl("GuideRod", 3.2, SLIDE_Y1 - 8.0, SLIDE_Y1 - 1.2, dark, z=-11.0, verts=12)
    # Nine serrations a side at the back, up into the chamfer.
    for k in range(9):
        y = SLIDE_Y0 + 4.5 + k * 2.6
        for sx in (-1, 1):
            cut(slide, prism_xz("Serr%d%d" % (k, sx), [(sx * (SLIDE_HW - 0.8), SLIDE_BOT + 3.5), (sx * (SLIDE_HW + 2.0), SLIDE_BOT + 3.5),
                                                       (sx * (SLIDE_HW + 2.0), SLIDE_TOP + 1.0), (sx * (SLIDE_HW - ch - 0.2), SLIDE_TOP + 1.0),
                                                       (sx * (SLIDE_HW - 0.8), SLIDE_TOP - ch + 0.5)], y, y + 1.1, steel))
    mos_y0, mos_y1 = -54.0, -21.0
    cut(slide, box("MosCut", -10.4, 10.4, mos_y0 - 0.4, mos_y1 + 0.4, SLIDE_TOP - 2.2, SLIDE_TOP + 3.0, steel))
    mos_floor = box("MosFloor", -10.6, 10.6, mos_y0 - 0.6, mos_y1 + 0.6, SLIDE_TOP - 2.6, SLIDE_TOP - 2.1, dark)
    rear_plate = box("RearPlate", -9.0, 9.0, SLIDE_Y0 - 0.5, SLIDE_Y0 + 0.5, -13.0, 7.0, frame_mat)
    bevel(rear_plate, 1.2, 1)
    extractor = box("Extractor", SLIDE_HW - 0.3, SLIDE_HW + 0.45, -6.0, 13.0, -1.5, 3.2, steel)
    bevel(extractor, 0.3, 1)
    port_wall = box("PortWall", 7.7, 8.4, 4.0, 43.0, -4.0, 1.5, dark)
    # Rear sight: a polymer block on a dovetail, ramped at the front, square at the back,
    # wider at the foot; the U notch with its white outline.
    rs = prism_yz("RearSightBlock", [(REAR_Y - 3.0, SLIDE_TOP - 0.3), (REAR_Y + 4.5, SLIDE_TOP - 0.3), (REAR_Y + 1.5, SLIDE_TOP + 6.5),
                                      (REAR_Y - 3.0, SLIDE_TOP + 6.5)], -7.4, 7.4, sight_mat)
    for sx in (-1, 1):
        cut(rs, prism_xz("RsTaper%d" % sx, [(sx * 7.6, SLIDE_TOP + 7.0), (sx * 7.6, SLIDE_TOP + 1.5), (sx * 6.0, SLIDE_TOP + 7.0)],
                         REAR_Y - 4.0, REAR_Y + 5.0, sight_mat))
    bevel(rs, 0.5, 1)
    cut(rs, box("Notch", -NOTCH_HW, NOTCH_HW, REAR_Y - 6.0, REAR_Y + 6.0, SIGHT_Z, SLIDE_TOP + 10.0, sight_mat))
    rs_base = prism_xz("RearDovetail", [(-8.6, SLIDE_TOP - 0.4), (8.6, SLIDE_TOP - 0.4), (7.6, SLIDE_TOP + 1.0), (-7.6, SLIDE_TOP + 1.0)],
                       REAR_Y - 3.5, REAR_Y + 4.0, sight_mat)
    face = REAR_Y - 3.05
    outline = [box("OutL", -NOTCH_HW - 1.0, -NOTCH_HW - 0.15, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SLIDE_TOP + 6.2, white),
               box("OutR", NOTCH_HW + 0.15, NOTCH_HW + 1.0, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SLIDE_TOP + 6.2, white),
               box("OutB", -NOTCH_HW - 1.0, NOTCH_HW + 1.0, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SIGHT_Z - 0.15, white)]
    # Front sight: a post that widens to its foot, ramped at the front, the white dot facing you.
    post = prism_yz("FrontPost", [(FRONT_Y - 3.0, SLIDE_TOP - 0.4), (FRONT_Y + 4.5, SLIDE_TOP - 0.4), (FRONT_Y + 2.0, SIGHT_Z),
                                  (FRONT_Y - 3.0, SIGHT_Z)], -NOTCH_HW, NOTCH_HW, sight_mat)
    foot = prism_xz("FrontFoot", [(-2.8, SLIDE_TOP - 0.4), (2.8, SLIDE_TOP - 0.4), (NOTCH_HW, SLIDE_TOP + 1.6), (-NOTCH_HW, SLIDE_TOP + 1.6)],
                    FRONT_Y - 3.0, FRONT_Y + 4.5, sight_mat)
    bevel(post, 0.3, 1)
    dot = cyl("FrontDot", 0.95, FRONT_Y - 3.12, FRONT_Y - 2.9, white, z=SIGHT_Z - 1.9, verts=12)
    slide = join([slide, rod, mos_floor, rear_plate, extractor, port_wall, rs, rs_base, post, foot, dot] + outline, "Slide")
    for poly in slide.data.polygons:          # machined flats: flat shading keeps them crisp
        poly.use_smooth = False

    cover = box("MosCover", -10.0, 10.0, mos_y0, mos_y1, SLIDE_TOP - 2.1, SLIDE_TOP - 0.05, steel)
    bevel(cover, 0.6, 1)
    screws = [cyl("CoverScrew%d" % k, 1.6, 0.0, 0.3, dark, verts=10) for k in range(2)]
    for k, s_ in enumerate(screws):
        s_.rotation_euler = (math.pi / 2, 0.0, 0.0)
        s_.location = (0.0, (mos_y0 + 6.0 + k * (mos_y1 - mos_y0 - 12.0)) * S, (SLIDE_TOP - 0.05) * S)
    cover = join([cover] + screws, "MosCover")

    # ---------------- barrel: the hood (seen in the port) and the tube to the muzzle.
    hood = box("Hood", -7.6, 7.6, 0.0, 41.0, -7.0, SLIDE_TOP - 1.3, barrel_mat)
    bevel(hood, 1.0, 1)
    lug = box("Lug", -6.0, 6.0, 4.0, 22.0, -15.0, -7.0, barrel_mat)
    tube = cyl("Tube", 7.5, 38.0, MUZZLE_Y, barrel_mat, verts=20)
    bore = cyl("Bore", 5.7, MUZZLE_Y - 3.0, MUZZLE_Y + 0.1, dark, verts=14)
    barrel = join([hood, lug, tube, bore], "Barrel")
    smooth(barrel, 40.0)

    # ---------------- frame.
    # Dust cover with the universal rail, from its cross-section.
    dsec = [(-13.0, -15.5), (13.0, -15.5), (13.0, -22.5), (12.0, -25.0), (10.2, -25.4), (10.2, -27.4), (11.6, -27.7), (11.6, -29.6),
            (-11.6, -29.6), (-11.6, -27.7), (-10.2, -27.4), (-10.2, -25.4), (-12.0, -25.0), (-13.0, -22.5)]
    dust = prism_xz("DustCover", dsec, 16.0, 88.0, frame_mat)
    cut(dust, prism_yz("DustNose", [(84.0, -31.0), (89.0, -31.0), (89.0, -18.0)], -14.0, 14.0, frame_mat))
    cut(dust, box("RailSlot", -13.0, 13.0, 66.0, 70.0, -31.0, -27.4, frame_mat))
    # The band above the trigger, back to the grip: slightly narrower than the slide.
    bsec = [(-13.5, -15.5), (13.5, -15.5), (13.5, -26.0), (12.0, -29.2), (-12.0, -29.2), (-13.5, -26.0)]
    band = prism_xz("Band", bsec, -62.0, 17.0, frame_mat)
    # The thumb rests: a shallow shelf moulded in each side above the trigger.
    for sx in (-1, 1):
        cut(band, box("ThumbRest%d" % sx, sx * 12.9, sx * 15.0, -34.0, -6.0, -27.0, -21.0, frame_mat))
    # The trigger guard: a rounded bar, square in front with the little hook at the bottom.
    guard = pipe("Guard", [(45.0, -27.0), (46.0, -36.0), (46.6, -44.0), (47.6, -48.0), (46.0, -50.6), (41.0, -52.0), (30.0, -52.0),
                           (14.0, -51.6), (2.0, -50.8), (-5.0, -49.0), (-9.5, -46.0), (-11.0, -42.0)], 6.0, 3.9, frame_mat)
    grip = grip_loft(grip_mat, dark)
    # The tang (beavertail) over the web of the hand.
    tail = prism_yz("Beavertail", [(-55.0, -15.6), (-55.0, -27.0), (-62.0, -27.5), (-70.0, -25.5), (-76.0, -22.5), (-80.5, -19.5),
                                    (-81.2, -17.0), (-79.0, -15.6)], -11.5, 11.5, frame_mat)
    bevel(tail, 3.0, 2)
    # Controls: slide stop (left), the reversible mag catch (left), takedown tabs and pins.
    stop = prism_yz("SlideStop", [(-14.0, -21.5), (5.0, -21.5), (8.0, -19.5), (8.0, -18.0), (-14.0, -18.0)], -14.7, -13.3, steel)
    stop_tab = box("SlideStopTab", -15.4, -13.3, 2.0, 8.0, -21.5, -18.6, steel)
    release = box("MagRelease", -16.6, -15.2, -15.5, -8.0, -45.0, -37.5, frame_mat)
    bevel(release, 0.5, 1)
    takedown = []
    for sx in (-1, 1):
        t = box("Takedown%d" % sx, sx * 13.2, sx * 14.2, 10.5, 17.5, -24.0, -19.0, steel)
        takedown.append(t)
        for k in range(3):
            takedown.append(box("TdRib%d%d" % (sx, k), sx * 14.15, sx * 14.5, 11.5 + k * 2.0, 12.3 + k * 2.0, -24.0, -19.0, steel))
    pins = []
    for sx in (-1, 1):
        for name, y, z, r in (("TriggerPin", -2.0, -25.5, 1.6), ("BlockPin", 30.0, -20.5, 1.6), ("TrigHousingPin", -48.0, -21.0, 1.4)):
            pn = cyl(name + str(sx), r, 0.0, 0.35, steel, verts=10)
            pn.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
            half = 13.5 if y > -50 else 11.5
            pn.location = (sx * half * S, y * S, z * S)
            pins.append(pn)
    frame = join([band, dust, guard, tail, stop, stop_tab, release] + takedown + pins, "FrameBody")
    smooth(frame, 35.0)
    frame = join([frame, grip], "Frame")

    # ---------------- trigger: the curved shoe with the safety lever in its face.
    shoe = pipe("TriggerShoe", [(8.0, -20.0), (7.4, -26.0), (6.0, -31.0), (5.4, -35.5), (6.0, -40.0), (8.2, -44.5)], 2.9, 1.8, frame_mat, n=12)
    safety = prism_yz("TrigSafety", [(4.6, -28.5), (5.6, -28.5), (4.6, -38.0), (3.6, -37.0)], -0.75, 0.75, frame_mat)
    trigger = join([shoe, safety], "Trigger")
    pivot(trigger, (0.0, 8.0, -21.0))

    # ---------------- magazines: an empty "Magazine" (it slides out on reloads) with both.
    mags = (steel, mag_poly, dark)
    mag10 = magazine("Mag10", MAG10_L, mags)
    mag13 = magazine("Mag13", MAG10_L + MAG13_EXTRA, mags)
    mag_node = empty("Magazine", (0.0, 0.0, 0.0))
    for m in (mag10, mag13):
        m.parent = mag_node
    mag13.hide_render = False

    # The slide carries its sights, barrel, cover plate and the markers.
    for ob in (barrel, cover):
        ob.parent = slide
    for name, loc in (("Muzzle", (0.0, MUZZLE_Y, 0.0)), ("EjectionPort", (SLIDE_HW + 1.0, 24.0, 7.0)),
                      ("SightFront", (0.0, FRONT_Y, SIGHT_Z)), ("SightRear", (0.0, REAR_Y, SIGHT_Z))):
        e = empty(name, loc)
        e.parent = slide

    tf = (5.4, -34.0)
    dims = {
        "barrel_in": 96.0 / 25.4,
        "overall_length_mm": SLIDE_Y1 - (-81.2),
        "height_with_mag_mm": (SLIDE_TOP + 6.5) - (axp(MAG10_L + 4.5, MAG_HD + 3.5)[1]),
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "sight_height_mm": SIGHT_Z,
        "slide_top_m": SLIDE_TOP * S,
        "slide_travel_m": TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "optic_cut": {"y": [mos_y0 * S, mos_y1 * S], "floor_m": (SLIDE_TOP - 2.1) * S},
        "grip": {"angle": 22.0, "front": list(GRIP_FRONT), "depth": GRIP_DEPTH, "half_width": GRIP_HW},
        "trigger_face": [tf[0] * S, tf[1] * S],
        "trigger_reach_mm": tf[0] - back_y(tf[1]),
        "mag_axis": [0.0, -math.cos(GRIP_A), math.sin(GRIP_A)],
        "mag13_extra_mm": MAG13_EXTRA,
    }
    return dims, mag10, mag13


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
    dims, mag10, mag13 = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH" and ob.name != "Mag13":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Glock 30: {tris} tris")
    with open(os.path.join(ASSET_DIR, "glock30_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "glock30.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    export_alone(mag10, os.path.join(ASSET_DIR, "mag_g30.glb"))
    export_alone(mag13, os.path.join(ASSET_DIR, "mag_g21.glb"))
    print("wrote glock30.glb, mag_g30.glb, mag_g21.glb", json.dumps(dims))
