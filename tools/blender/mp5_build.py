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
from m500_build import S, bevel, box, cyl, disk, from_data, join, material, reset, superellipse, sweep, tapered_prism  # noqa: E402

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
PEEP_R = 3.4                   # rear peep radius; the eye sits where the hood ring fills ~2/3 of it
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
    rec = join([rec, tube, tube_cap, port] + notches, "Receiver")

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
    grip = tapered_prism("Grip", [P(287.0, 176.0), P(305.0, 248.0), P(309.0, 254.0), P(343.0, 241.0), P(346.0, 236.0),
                                  P(326.0, 196.0), P(316.0, 174.0)], lambda y: 15.0, poly)
    bevel(grip, 3.0, 1)
    well = box("MagWell", -15.5, 15.5, Py(212.0), Py(179.0), Pz(176.0), Pz(150.0), steel)
    bevel(well, 1.5, 1)
    tgroup = join([housing, guard, grip, well], "TriggerGroup")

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
    stock = tapered_prism("Stock", [P(327.0, 109.5), P(345.0, 110.5), P(362.0, 117.0), P(400.0, 131.0), P(529.0, 133.5),
                                    P(529.0, 218.0), P(523.0, 218.0), P(367.0, 159.0), P(350.0, 163.0), P(329.0, 168.0)],
                          lambda y: 14.0 if y > Py(360.0) else min(19.0, 14.0 + (Py(360.0) - y) * 0.03), poly)
    bevel(stock, 3.0, 1)
    pad = tapered_prism("ButtPad", [P(528.5, 133.5), P(536.0, 135.5), P(536.0, 217.0), P(528.5, 218.5)], lambda y: 19.5, poly)
    bevel(pad, 2.5, 1)
    sling = box("SlingPlate", -19.6, 19.6, Py(476.0), Py(437.0), Pz(186.0), Pz(162.0), steel)
    stock = join([stock, pad, sling], "Stock")

    # ---------------- rear drum: a round drum on the sight line, bored out, with a thin
    # aperture plate at its back face (a round peep, so the front hood sits in it
    # ring-in-ring); guard ears either side, on a base on the receiver top.
    ry0, ry1 = REAR_Y - 9.0, REAR_Y + 9.0
    top = Pz(111.5)
    parts = [
        box("DrumBase", -7.0, 7.0, ry0 - 4.0, ry1 + 4.0, top - 0.5, SIGHT_Z - 5.5, steel),
        ring_y("Drum", 7.5, 5.0, ry0 + 2.0, ry1, SIGHT_Z, steel, seg=16),
        ring_y("Peep", 7.5, PEEP_R, ry0, ry0 + 2.0, SIGHT_Z, steel, seg=16),
        box("EarL", -11.5, -10.0, ry0 + 1.0, ry1 - 1.0, top, SIGHT_Z + 7.5, steel),
        box("EarR", 10.0, 11.5, ry0 + 1.0, ry1 - 1.0, top, SIGHT_Z + 7.5, steel),
    ]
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
