"""Builds the Heckler & Koch MP5A4 (9x19mm, 8.9 in barrel, fixed A2 stock, SEF-style
0-1-3-F trigger group with the 3-round burst, hooded front post and diopter drum).

Usage:  python3 mp5_build.py <asset_dir>
Writes <asset_dir>/mp5.glb, mp5_mag.glb (the magazine on its own, centred, for the
item) and mp5_dims.json (sight line, grip and handguard for the aim pose and
`arms_build.py <dir> smg`).

Traced from the user's reference photo (left side, 549 px wide): HK's figures fix the
scale - 680 mm overall from the muzzle (x 6) to the butt (x 536) is 1.283 mm a pixel,
and that puts the front post and the rear drum 340 mm apart, which is HK's sight
radius. The bolt face is 225 mm (the barrel) behind the muzzle, over the front of the
magazine well; the bore is at y 137.5 in the photo.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, bolt face
at Y = 0; exported Y-up so Godot sees -Z forward.

Game nodes: Receiver, Barrel, Handguard, Stock, TriggerGroup, Magazine, Bolt (seen in
the ejection port on the right; rides back when firing), ChargingHandle (the cocking
lever on the left of the tube), Selector (pivots on its own origin), Trigger,
RearSight (the drum, with a real aperture), FrontSight. Markers: Muzzle, EjectionPort,
SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset, smooth, superellipse, sweep, tapered_prism  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PX = 1.283                    # mm per photo pixel
X_BOLT, Y_BORE = 181.4, 137.5


def P(x, y):
    """Photo pixel -> (forward mm, up mm)."""
    return ((X_BOLT - x) * PX, (Y_BORE - y) * PX)


def Py(x):
    return (X_BOLT - x) * PX


def Pz(y):
    return (Y_BORE - y) * PX


SIGHT_Z = Pz(101.0)            # 46.7 mm: the line through the post tip and the drum's aperture
FRONT_Y = Py(40.5)             # front post
REAR_Y = Py(306.0)             # rear aperture
HOOD_R = 10.0                  # front sight hood ring, outer radius
DRUM_R = 10.5                  # rear drum radius (knurled)
DRUM_TILT = 18.0               # its axis tips this far toward the muzzle
APERTURE_R = 2.6               # rear aperture radius: the front ring fills ~3/4 of it from the eye
REC_HW = 14.0                  # receiver half width (28 mm stamped steel)
TUBE_Z, TUBE_R = Pz(116.5), 7.2


def pivot(ob, p):
    """Move an object's origin to p (mm) without moving its mesh."""
    off = (p[0] * S, p[1] * S, p[2] * S)
    for v in ob.data.vertices:
        v.co.x -= off[0]
        v.co.y -= off[1]
        v.co.z -= off[2]
    ob.location = off
    return ob


def ring_y(name, r_out, r_in, y0, y1, z, mat, seg=12, x=0.0):
    """A ring (hollow short tube) along Y."""
    v = []
    for yy in (y0, y1):
        for r in (r_out, r_in):
            for i in range(seg):
                a = 2 * math.pi * i / seg
                v.append((x + r * math.cos(a), yy, z + r * math.sin(a)))

    def idx(e, ring, i):
        return e * 2 * seg + ring * seg + i % seg
    f = []
    for i in range(seg):
        f.append([idx(0, 0, i), idx(0, 0, i + 1), idx(1, 0, i + 1), idx(1, 0, i)])
        f.append([idx(0, 1, i), idx(1, 1, i), idx(1, 1, i + 1), idx(0, 1, i + 1)])
        f.append([idx(0, 0, i), idx(0, 1, i), idx(0, 1, i + 1), idx(0, 0, i + 1)])
        f.append([idx(1, 0, i), idx(1, 0, i + 1), idx(1, 1, i + 1), idx(1, 1, i)])
    return from_data(name, v, f, mat)


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = (loc[0] * S, loc[1] * S, loc[2] * S)
    return e


KNURL_W, KNURL_H = 1024, 256        # texture: once round the drum (66 mm) by its 16 mm height
KNURL_BAND = 6.5                     # mm of knurling at the top


def knurl_maps():
    """Diamond knurling (1 mm pitch, crossed 30 deg ridges) on the top band of the drum
    texture, plain below: a colour map (the grooves darker) and a tangent-space normal
    map from the same height field. Returns the two images."""
    import numpy as np
    circ = 2.0 * math.pi * DRUM_R
    u = (np.arange(KNURL_W) + 0.5) / KNURL_W * circ            # mm round
    v = (np.arange(KNURL_H) + 0.5) / KNURL_H * 16.0            # mm up from the bottom
    U, V = np.meshgrid(u, v)
    pitch = circ / round(circ / 1.0)                             # whole number of diamonds round
    a = (U + V * math.tan(math.radians(60))) / pitch
    b = (U - V * math.tan(math.radians(60))) / pitch
    tri = lambda t: 1.0 - 2.0 * np.abs(t - np.floor(t) - 0.5)    # 0 in a groove, 1 on a crest
    h = np.minimum(tri(a), tri(b))                               # pyramids: the knurl diamonds
    band = np.clip((V - (16.0 - KNURL_BAND)) / 0.4, 0.0, 1.0) * np.clip((16.0 - V) / 0.3, 0.0, 1.0)
    h = h * band
    du = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * KNURL_W / circ / 2.0
    dv = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * KNURL_H / 16.0 / 2.0
    depth = 0.6                                                  # mm crest to groove (a touch deep: it reads)
    n = np.dstack([-du * depth, -dv * depth, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    nrm = np.dstack([(n + 1.0) * 0.5, np.ones_like(h)])
    shade = np.where(band > 0.0, 0.18 + 0.82 * np.sqrt(h), 0.5)  # dark grooves, bright crests; plain below
    col = np.dstack([np.clip(shade[..., None] * np.array([0.9, 0.9, 0.95]), 0, 1), np.ones_like(h)])
    imgs = []
    for name, px, colour in (("KnurlColor", col, True), ("KnurlNormal", nrm, False)):
        img = bpy.data.images.new(name, KNURL_W, KNURL_H, alpha=True)
        img.colorspace_settings.name = "sRGB" if colour else "Non-Color"
        img.pixels.foreach_set(px.astype(np.float32).ravel())
        img.file_format = "PNG"
        img.pack()
        imgs.append(img)
    return imgs


def knurl_material():
    """Blued steel like the rest, with the knurl maps: colour x steel tint, normal map."""
    m = material("DrumSteel", (0.05, 0.051, 0.056), rough=0.5, metal=0.45)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    col_img, nrm_img = knurl_maps()
    tc = nodes.new("ShaderNodeTexImage")
    tc.image = col_img
    tint = nodes.new("ShaderNodeMix")
    tint.data_type = "RGBA"
    tint.blend_type = "MULTIPLY"
    tint.inputs["Factor"].default_value = 1.0
    tint.inputs["A"].default_value = (0.12, 0.122, 0.13, 1.0)   # x 0.5 on the plain part = the gun's black
    links.new(tc.outputs["Color"], tint.inputs["B"])
    links.new(tint.outputs["Result"], bsdf.inputs["Base Color"])
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = nrm_img
    nm = nodes.new("ShaderNodeNormalMap")
    nm.inputs["Strength"].default_value = 1.5
    links.new(tn.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def drum_uvs(ob, tilt):
    """Cylindrical UVs for the drum, from its own (untipped) axis: u round it, v up it
    (0 at the bottom, 1 at the top), so the knurl band lands round the top."""
    me = ob.data
    uv = me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        us, vs = [], []
        for li in poly.loop_indices:
            x, y, z = (me.vertices[me.loops[li].vertex_index].co / S)
            yr, zr = y - REAR_Y, z - SIGHT_Z
            yl = yr * math.cos(-tilt) - zr * math.sin(-tilt)
            zl = yr * math.sin(-tilt) + zr * math.cos(-tilt)
            us.append(math.atan2(yl, x) / (2.0 * math.pi) + 0.5)
            vs.append((zl + 16.0) / 16.0)
        if max(us) - min(us) > 0.5:          # straddles the seam
            us = [t + 1.0 if t < 0.5 else t for t in us]
        for li, a, b in zip(poly.loop_indices, us, vs):
            uv.data[li].uv = (a, b)


def build():
    steel = material("HKBlack", (0.045, 0.046, 0.05), rough=0.55, metal=0.45)
    poly = material("Polymer", (0.035, 0.035, 0.037), rough=0.8, metal=0.0)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    bright = material("BoltSteel", (0.55, 0.55, 0.57), rough=0.3, metal=0.85)
    paint = material("SelectorPaint", (0.75, 0.08, 0.06), rough=0.6, metal=0.0)

    # ---------------- receiver: a stamped box from the handguard back to the stock, the
    # cocking tube along its top running forward to the front sight.
    y_front, y_rear = Py(178.0), Py(329.0)
    rec = tapered_prism("Receiver", [(y_front, Pz(111.5)), (y_rear + 4.0, Pz(111.5)), (y_rear, Pz(115.0)),
                                     (y_rear, Pz(150.0)), (y_front, Pz(150.0))], lambda y: REC_HW, steel)
    bevel(rec, 1.6, 1)
    tube = cyl("Tube", TUBE_R, y_front, Py(46.0), steel, z=TUBE_Z, verts=12)
    tube_cap = disk("TubeCap", TUBE_R, Py(46.0) + 0.2, steel, z=TUBE_Z, verts=12)
    # Ejection port (right side, forward of the magazine well's back edge) and the
    # rail of welded "claw mount" notches along the top, the HK look.
    port = box("Port", REC_HW - 0.6, REC_HW + 0.05, Py(232.0), Py(192.0), Pz(130.0), Pz(117.0), dark)
    notches = [box("Notch%d" % i, -6.0, 6.0, Py(200.0 + i * 24.0) - 3.0, Py(200.0 + i * 24.0) + 3.0, Pz(111.5) - 0.1, Pz(111.5) + 1.2, steel)
               for i in range(4)]
    # The stamped rib along each side, the cocking slot down the tube's left, the pins
    # that hold the stock and the trigger housing, the selector's axle end and the
    # magazine release button on the right.
    from detail_kit import pin_x, round_prism, vertical
    from thompson_build import ring_yz
    ribs = [box("Rib%d" % sx, min(sx * (REC_HW - 0.2), sx * (REC_HW + 0.8)), max(sx * (REC_HW - 0.2), sx * (REC_HW + 0.8)),
                Py(322.0), Py(240.0), Pz(127.0), Pz(121.5), steel) for sx in (-1, 1)]
    slot = box("CockingSlot", -(TUBE_R + 0.25), -(TUBE_R - 1.0), Py(166.0), Py(92.0), TUBE_Z - 2.2, TUBE_Z + 2.2, dark)
    pins = [pin_x("Pin%d" % i, P(px, pz)[0], P(px, pz)[1], 2.4, -(REC_HW + 0.9), REC_HW + 0.9, steel, verts=8)
            for i, (px, pz) in enumerate(((324.0, 119.5), (324.0, 144.0), (218.5, 156.0)))]
    axle = pin_x("SelectorAxle", Py(270.0), Pz(163.0), 2.6, REC_HW - 1.0, REC_HW + 0.7, steel, verts=8)
    button = pin_x("MagButton", Py(206.0), Pz(163.0), 3.2, REC_HW + 0.5, REC_HW + 3.0, steel, verts=10)
    loop = ring_yz("SlingLoop", Py(41.0), -5.0, 3.0, 5.0, -12.4, -11.0, steel, verts=10)       # on the sight block's left
    rec = join([rec, tube, tube_cap, port, slot, axle, button, loop] + notches + ribs + pins, "Receiver")

    # Bolt carrier showing in the port: rides back `travel` m when firing.
    bolt = box("Bolt", REC_HW - 2.5, REC_HW - 0.5, Py(230.0), Py(194.0), Pz(128.0), Pz(119.0), bright)
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- barrel: inside the handguard, out in front of the sight block; the
    # three locking lugs for a suppressor or flash hider behind the muzzle.
    barrel = cyl("Barrel", 7.0, 2.0, 225.0, steel, verts=14)
    bore = disk("Bore", 4.6, 225.3, dark, verts=10)
    lugs = []
    for k in range(3):
        a = math.radians(90 + 120 * k)
        cx, cz = 8.2 * math.cos(a), 8.2 * math.sin(a)
        lugs.append(box("Lug%d" % k, cx - 2.2, cx + 2.2, 196.0, 203.0, cz - 2.2, cz + 2.2, steel))
    barrel = join([barrel, bore] + lugs, "Barrel")

    # ---------------- front sight: a block round barrel and tube, the hood ring, the post.
    fy0, fy1 = Py(50.0), Py(32.0)
    block = box("Block", -9.5, 9.5, fy0, fy1, -10.0, TUBE_Z + TUBE_R + 1.5, steel)
    bevel(block, 1.5, 1)
    hood_z = SIGHT_Z                 # post tip dead centre in the hood ring ("ring in ring")
    # A thin ring (inner 0.82 of outer, as it looks through the drum) and a slim post
    # from its bottom to the centre, a little wider at the foot.
    hood = ring_y("Hood", HOOD_R, HOOD_R * 0.82, FRONT_Y - 2.0, FRONT_Y + 2.0, hood_z, steel, seg=20)
    hood_foot = box("HoodFoot", -5.0, 5.0, FRONT_Y - 4.5, FRONT_Y + 4.5, TUBE_Z + TUBE_R, hood_z - HOOD_R + 0.5, steel)
    post = box("Post", -0.8, 0.8, FRONT_Y - 1.0, FRONT_Y + 1.0, hood_z - HOOD_R * 0.85, SIGHT_Z, steel)
    post_foot = box("PostFoot", -1.25, 1.25, FRONT_Y - 1.0, FRONT_Y + 1.0, hood_z - HOOD_R * 0.85, hood_z - HOOD_R * 0.68, steel)
    front = join([block, hood, hood_foot, post, post_foot], "FrontSight")

    # ---------------- handguard: the slim polymer one, deeper at the back where your
    # hand goes, its top just under the cocking tube.
    stations = []
    hy0, hy1 = Py(178.0), Py(50.0)
    for k in range(5):
        t = k / 4.0
        y = hy0 + (hy1 - hy0) * t
        top = Pz(122.0)
        bot = Pz(165.0) + (Pz(150.0) - Pz(165.0)) * t
        hw = 22.0 - 3.0 * t
        k0 = 0.92 if k in (0, 4) else 1.0
        sec = superellipse(hw * k0, (top - bot) / 2.0 * k0, (top + bot) / 2.0, p=3.0, n=14)
        stations.append([(x, y, z) for x, z in sec])
    from m500_build import ring_loft
    hg = ring_loft("Handguard", stations, poly)

    # ---------------- trigger group: housing, guard, pistol grip, magazine well.
    housing = tapered_prism("Housing", [(Py(212.0), Pz(150.0)), (Py(330.0), Pz(150.0)), (Py(330.0), Pz(170.0)),
                                        (Py(300.0), Pz(178.0)), (Py(222.0), Pz(178.0)), (Py(212.0), Pz(170.0))],
                            lambda y: REC_HW - 0.5, poly)
    bevel(housing, 2.0, 1)
    # Trigger guard: down from the housing, round the bottom, and up into the front
    # strap of the grip (one moulding with it on the real gun).
    gpath = [P(238.5, 175.0), P(238.5, 199.0), P(243.0, 207.0), P(256.0, 209.5), P(276.0, 208.5), P(285.5, 202.0),
             P(293.0, 193.0)]
    guard = sweep("Guard", gpath, 11.0, 6.0, poly)
    grip = round_prism("Grip", [P(287.0, 176.0), P(305.0, 248.0), P(309.0, 254.0), P(343.0, 241.0), P(346.0, 236.0),
                                P(326.0, 196.0), P(316.0, 174.0)], -15.0, 15.0, poly, 8.0, 4.5)
    well = box("MagWell", -15.5, 15.5, Py(212.0), Py(179.0), Pz(176.0), Pz(150.0), steel)
    bevel(well, 1.5, 1)
    # The paddle magazine release behind the well.
    paddle = prism_yz("MagPaddle", [P(213.5, 176.0), P(224.0, 176.0), P(225.5, 184.0), P(220.0, 188.5), P(215.5, 187.0)], -5.5, 5.5, steel)
    bevel(paddle, 0.8, 1)
    tgroup = join([housing, guard, grip, well, paddle], "TriggerGroup")

    trig_pts = [P(258.5, 175.0), P(257.5, 183.0), P(257.0, 190.0), P(259.0, 197.0), P(263.0, 201.0)]   # from inside the housing
    trigger = sweep("Trigger", trig_pts, 6.0, 3.5, bright)
    # Selector lever on the left above the grip: a short paddle round its pivot.
    sp = (-(REC_HW + 1.0), Py(270.0), Pz(163.0))
    lever = box("Selector", sp[0] - 2.5, sp[0], sp[1] - 3.5, sp[1] + 3.5, sp[2] - 1.0, sp[2] + 15.0, steel)
    dot = box("SelDot", sp[0] - 2.7, sp[0] - 2.4, sp[1] - 2.0, sp[1] + 2.0, sp[2] + 10.0, sp[2] + 14.0, paint)
    selector = join([lever, dot], "Selector")
    pivot(selector, sp)

    # ---------------- magazine: curved steel box, a centre line traced from the photo,
    # 34 mm front to back, 22 mm across, a base plate.
    mpath = [P(197.5, 168.0), P(195.5, 200.0), P(187.0, 232.0), P(173.0, 262.0), P(158.0, 286.0)]
    mag = sweep("MagBody", mpath, 22.0, 34.0, steel)
    base = sweep("MagBase", [P(158.5, 285.0), P(154.5, 291.5)], 25.0, 38.0, steel)     # the floor plate
    mag = join([mag, base], "Magazine")

    # ---------------- stock: the fixed A2 stock, traced; a rubber butt plate.
    stock = round_prism("Stock", [P(327.0, 109.5), P(345.0, 110.5), P(362.0, 117.0), P(400.0, 131.0), P(529.0, 133.5),
                                  P(529.0, 218.0), P(523.0, 218.0), P(367.0, 159.0), P(350.0, 163.0), P(329.0, 168.0)],
                        None, None, poly, 8.0, 5.0, keep=vertical,
                        hw=lambda y: 14.0 if y > Py(360.0) else min(19.0, 14.0 + (Py(360.0) - y) * 0.03))
    pad = round_prism("ButtPad", [P(528.5, 133.5), P(536.0, 135.5), P(536.0, 217.0), P(528.5, 218.5)], -19.5, 19.5, poly,
                      8.0, 5.0, keep=vertical)
    sling = box("SlingPlate", -19.6, 19.6, Py(476.0), Py(437.0), Pz(186.0), Pz(162.0), steel)
    stock = join([stock, pad, sling], "Stock")

    # ---------------- rear sight (after HK's part and photos through it): a knurled drum,
    # its axis tipped 18 deg toward the muzzle, so from behind its near rim is an arch
    # over the aperture; the aperture is a hole through the drum's back wall on the sight
    # line (the far wall dips below the line). It stands on a saddle between two side
    # wings with rounded tops, whose upper edges slope down toward the front, and a hook
    # at the front of the saddle grips the receiver.
    top = Pz(111.5)                  # receiver top
    tilt = math.radians(-DRUM_TILT)  # negative: the top leans toward the muzzle

    def tipped(name, pts_xy, z0, z1, mat):
        """A prism along a local vertical axis (section pts_xy), tipped about X by
        `tilt` round the drum's top centre, which sits on the sight line."""
        n = len(pts_xy)
        vs = []
        for zl in (z0, z1):
            for x, yl in pts_xy:
                y = yl * math.cos(tilt) - zl * math.sin(tilt)
                z = yl * math.sin(tilt) + zl * math.cos(tilt)
                vs.append((x, REAR_Y + y, SIGHT_Z + z))
        faces = [list(range(n)), list(range(n, 2 * n))]
        faces += [[k, (k + 1) % n, n + (k + 1) % n, n + k] for k in range(n)]
        return from_data(name, vs, faces, mat)

    # Knurled all round (the wings hide all but the top band).
    # A plain round drum; the knurling is texture (knurl_material: a diamond pattern in
    # the colour and normal maps round its top band).
    ring = [(DRUM_R * math.cos(2 * math.pi * k / 32), DRUM_R * math.sin(2 * math.pi * k / 32)) for k in range(32)]
    drum = tipped("Drum", ring, -16.0, 0.0, knurl_material())
    bore = [(8.4 * math.cos(2 * math.pi * k / 20), 8.4 * math.sin(2 * math.pi * k / 20)) for k in range(20)]
    cut(drum, tipped("DrumBore", bore, -11.0, 3.0, steel))
    cut(drum, cyl("Aperture", APERTURE_R, REAR_Y - 25.0, REAR_Y, steel, z=SIGHT_Z, verts=28))
    smooth(drum, 50.0)
    drum_uvs(drum, tilt)

    # Thick wings, each about a third the drum's width, tops a little under the aperture;
    # the saddle steps out wider below them.
    ry_r, ry_f = REAR_Y - 13.0, REAR_Y + 15.0
    wing_top = SIGHT_Z - 3.2
    wing = [(ry_r, top - 3.0), (ry_r, wing_top - 2.0), (ry_r + 2.0, wing_top), (REAR_Y + 4.0, wing_top),
            (ry_f - 3.0, top + 8.0), (ry_f, top + 5.0), (ry_f, top - 3.0)]
    parts = [drum]
    for tag, x0, x1 in (("L", -16.5, -10.9), ("R", 10.9, 16.5)):
        w = prism_yz("Wing" + tag, wing, x0, x1, steel)
        bevel(w, 1.8, 2)
        parts.append(w)
    saddle = box("Saddle", -18.0, 18.0, ry_r - 1.0, ry_f, top - 3.0, top + 1.2, steel)
    bevel(saddle, 1.0, 1)
    skirts = [box("Skirt" + t, x0, x1, ry_r + 2.0, ry_f - 2.0, top - 9.0, top - 2.0, steel)
              for t, x0, x1 in (("L", -(REC_HW + 1.6), -REC_HW + 0.2), ("R", REC_HW - 0.2, REC_HW + 1.6))]
    hook = box("Hook", -6.0, 6.0, ry_f, ry_f + 4.0, top - 4.0, top + 2.0, steel)
    parts += [saddle, hook] + skirts
    rear = join(parts, "RearSight")

    # ---------------- cocking lever: folded forward along the left of the tube.
    cy, cz = Py(98.0), Pz(106.0)
    arm = box("Arm", -(TUBE_R + 8.0), -(TUBE_R - 1.0), cy - 4.0, cy + 4.0, TUBE_Z - 3.0, TUBE_Z + 3.0, steel)
    knob = box("Knob", -(TUBE_R + 14.0), -(TUBE_R + 7.0), cy - 6.0, cy + 6.0, TUBE_Z - 4.0, cz + 4.0, steel)
    bevel(knob, 1.5, 1)
    charging = join([arm, knob], "ChargingHandle")

    empty("Muzzle", (0.0, 226.0, 0.0))
    empty("EjectionPort", (REC_HW + 2.0, Py(212.0), Pz(123.0)))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = P(287.0, 176.0)
    dims = {
        "barrel_in": 225.0 / 25.4,
        "overall_length_in": (226.0 - Py(536.0)) / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "hood_r_m": HOOD_R * S,
        "sight_height_in": SIGHT_Z / 25.4,
        "handguard_y": [Py(176.0) * S, Py(56.0) * S],
        "rail_top_m": 0.023,                 # the handguard's half depth, for the left hand
        "grip_width_m": 0.030,
        "arms_grip": {"front_top": [gf[0], gf[1] - 2.0], "angle": 16.0, "depth": 44.0},
        "selector": [0.0, sp[1] * S, sp[2] * S],
        "trigger_face": [P(257.0, 190.0)[0] * S, P(257.0, 190.0)[1] * S],
        "magazine_top": [0.0, P(197.5, 172.0)[0] * S, P(197.5, 172.0)[1] * S],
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
    print(f"MP5A4: {tris} tris")
    with open(os.path.join(ASSET_DIR, "mp5_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mp5.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    # The magazine on its own (centred) for the inventory item and dropped magazines.
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    c = [(lo[i] + hi[i]) / 2.0 for i in range(3)]
    for v in mag.data.vertices:
        v.co.x -= c[0]
        v.co.y -= c[1]
        v.co.z -= c[2]
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mp5_mag.glb"), export_format="GLB",
                              export_apply=True, export_yup=True, use_selection=True)
    print("wrote mp5.glb, mp5_mag.glb", json.dumps(dims))
