"""Builds the Ingram MAC-10 in .45 ACP (Military Armament Corp. M10): 5.75 in threaded
barrel, stamped box receiver, open bolt with the cocking knob on top (it rides with the
bolt), the magazine through the grip, a wire trigger guard and the telescoping wire
stock, here folded up over the receiver (StockFolded) and pulled out (StockOut).

Usage:  python3 mac10_build.py <asset_dir>
Writes <asset_dir>/mac10.glb, mac10_mag.glb (the 30-round magazine on its own, centred,
for the item) and mac10_dims.json (sight line, grip and the hold for `arms_build.py
<dir> mac10`).

Traced from the user's reference photo (right side, muzzle right, 360 px wide). The
published figures fix the scale: 295 mm with the stock folded, from the muzzle (x 357)
to the back of the folded butt (x 2), is 0.831 mm a pixel, and that puts the bolt face
146 mm (the 5.75 in barrel) behind the muzzle, at x 181, right under the cocking knob.
The bore is at y 62. Pulled out, the stock adds 253 mm: 548 mm overall.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, bolt face
at Y = 0; exported Y-up so Godot sees -Z forward.

Game nodes: Receiver, Barrel, Bolt (seen in the ejection port on the right, with the
cocking knob on top: the gun rests with it back, cocked - it fires from an open bolt),
TriggerGroup (grip housing, magazine well, wire guard), Trigger, Selector (right side,
pivots on its own origin), RearSight (a peep in two ears), FrontSight (a post in two
ears), Magazine, StockFolded, StockOut. Markers: Muzzle, EjectionPort, SightFront,
SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset, smooth, sweep, tapered_prism  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PX = 0.831                    # mm per photo pixel
X_BOLT, Y_BORE = 181.0, 62.0


def P(x, y):
    """Photo pixel -> (forward mm, up mm). The photo's muzzle points right."""
    return ((x - X_BOLT) * PX, (Y_BORE - y) * PX)


def Py(x):
    return (x - X_BOLT) * PX


def Pz(y):
    return (Y_BORE - y) * PX


REC_HW = 25.0                  # receiver half width (50 mm)
REC_TOP, REC_BOT = Pz(27.0), Pz(97.5)          # 29.1 / -29.5
SEAM_Z = Pz(65.5)              # where the upper and lower stampings meet
REC_REAR, REC_FRONT = Py(40.0), Py(300.0)      # -117 / 98.9
SIGHT_Z = 35.0                 # sight line over the bore: the post tip and the peep's centre
FRONT_Y = Py(289.0)            # front post (89.8)
REAR_Y = Py(57.0)              # rear peep (-103)
APERTURE_R = 2.1               # rear peep radius
MUZZLE_Y = Py(357.0)           # 146.3: the 5.75 in barrel
THREAD_Y0, THREAD_Y1 = Py(306.0), Py(327.0)
KNOB_Y = Py(178.5)             # cocking knob, over the bolt face
BOLT_TRAVEL = 75.0             # how far the bolt (and the knob) runs back
STOCK_OUT = 253.0              # the stock pulls out this far


def cyl_z(name, r, z0, z1, mat, x=0.0, y=0.0, verts=16):
    pts = [(x + r * math.cos(2 * math.pi * i / verts), y + r * math.sin(2 * math.pi * i / verts)) for i in range(verts)]
    vs = [(px, py, z0) for px, py in pts] + [(px, py, z1) for px, py in pts]
    n = verts
    faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 40.0)
    return ob


def tube(name, path, r, mat, seg=8):
    """A round wire along a 3D path (mm points), bent at the given points."""
    from mathutils import Vector
    pts = [Vector(p) for p in path]
    n = len(pts)
    vs, faces = [], []
    ref = Vector((1.0, 0.0, 0.0))
    for i, p in enumerate(pts):
        t = (pts[min(n - 1, i + 1)] - pts[max(0, i - 1)]).normalized()
        a = ref - t * ref.dot(t)
        if a.length < 1e-4:
            a = Vector((0.0, 0.0, 1.0)) - t * t.z
        a.normalize()
        b = t.cross(a)
        for k in range(seg):
            ang = 2 * math.pi * k / seg
            vs.append(tuple(p + (a * math.cos(ang) + b * math.sin(ang)) * r))
    for i in range(n - 1):
        o, q = i * seg, (i + 1) * seg
        faces += [[o + k, o + (k + 1) % seg, q + (k + 1) % seg, q + k] for k in range(seg)]
    faces += [list(range(seg))[::-1], [(n - 1) * seg + k for k in range(seg)]]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 60.0)
    return ob


def bend(p0, p1, p2, steps=4):
    """Points round the corner at p1 (a quadratic curve from p0 to p2), for a wire bend."""
    out = []
    for k in range(steps + 1):
        t = k / steps
        out.append(tuple((1 - t) ** 2 * a + 2 * (1 - t) * t * b + t * t * c for a, b, c in zip(p0, p1, p2)))
    return out


def build():
    steel = material("MacGray", (0.085, 0.087, 0.09), rough=0.6, metal=0.4)      # parkerized gray
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    bolt_mat = material("BoltSteel", (0.2, 0.2, 0.21), rough=0.4, metal=0.75)
    poly = material("Polymer", (0.03, 0.03, 0.032), rough=0.82, metal=0.0)
    mag_mat = material("MagSteel", (0.07, 0.068, 0.066), rough=0.55, metal=0.5)
    wire = material("StockWire", (0.06, 0.061, 0.064), rough=0.5, metal=0.5)

    # ---------------- receiver: two stamped boxes, the upper over the lower, a slot
    # down the top for the cocking knob and the ejection port cut in the right side.
    upper = box("Upper", -REC_HW, REC_HW, REC_REAR, REC_FRONT, SEAM_Z, REC_TOP, steel)
    bevel(upper, 2.0, 1)
    lower = box("Lower", -REC_HW + 0.4, REC_HW - 0.4, REC_REAR, REC_FRONT - 0.5, REC_BOT, SEAM_Z + 0.2, steel)
    bevel(lower, 1.5, 1)
    port_y0, port_y1 = Py(127.0), Py(179.0)
    port_z0, port_z1 = Pz(66.0), Pz(32.0)
    cut(upper, box("PortCut", REC_HW - 6.0, REC_HW + 5.0, port_y0, port_y1, SEAM_Z + 0.5, port_z1, steel))
    cut(lower, box("PortCut2", REC_HW - 6.0, REC_HW + 5.0, port_y0, port_y1, port_z0, SEAM_Z + 0.5, steel))
    slot_y0, slot_y1 = KNOB_Y - BOLT_TRAVEL - 6.0, KNOB_Y + 6.0
    cut(upper, box("SlotCut", -3.6, 3.6, slot_y0, slot_y1, REC_TOP - 5.0, REC_TOP + 5.0, steel))
    # The dark inside: the port's back wall and the bottom of the knob slot.
    port_back = box("PortBack", REC_HW - 6.5, REC_HW - 5.5, port_y0 - 1.0, port_y1 + 1.0, port_z0 - 1.0, port_z1 + 1.0, dark)
    slot_floor = box("SlotFloor", -4.0, 4.0, slot_y0 - 1.0, slot_y1 + 1.0, REC_TOP - 5.5, REC_TOP - 4.5, dark)
    # Front plate (the barrel nut flange) with the hook under it the sling/strap clips on,
    # and the rear end cap the stock struts run through.
    plate = box("FrontPlate", -22.0, 22.0, REC_FRONT - 0.5, Py(305.0), Pz(100.0), Pz(46.0), steel)
    bevel(plate, 2.5, 1)
    hook = sweep("Hook", [P(303.5, 98.0), P(304.5, 104.0), P(302.0, 108.5)], 8.0, 2.5, steel)
    cap = box("EndCap", -REC_HW + 1.0, REC_HW - 1.0, REC_REAR - 2.5, REC_REAR + 0.5, REC_BOT + 2.0, REC_TOP - 2.0, steel)
    bevel(cap, 1.0, 1)
    holes = [disk("StrutHole" + t, 3.6, REC_REAR - 2.6, dark, x=x, z=12.0, verts=10) for t, x in (("L", -20.0), ("R", 20.0))]
    # Two screws on the right: the barrel nut lock (the round one at the front) and a pin.
    screw = cyl("Screw", 6.2, 0.0, 2.0, steel, verts=16)
    screw.rotation_euler = (0.0, 0.0, -math.pi / 2)
    screw.location = ((REC_HW - 0.8) * S, Py(290.0) * S, Pz(85.0) * S)
    receiver = join([upper, lower, port_back, slot_floor, plate, hook, cap, screw] + holes, "Receiver")

    # ---------------- sights: a post between two ears up front, a peep between two ears
    # at the back (191 mm apart).
    fb = box("FrontBase", -7.0, 7.0, FRONT_Y - 10.0, FRONT_Y + 8.0, REC_TOP - 0.5, REC_TOP + 2.0, steel)
    ear = [(FRONT_Y - 9.0, REC_TOP + 1.5), (FRONT_Y - 1.0, SIGHT_Z + 6.5), (FRONT_Y + 3.0, SIGHT_Z + 6.5), (FRONT_Y + 7.5, REC_TOP + 1.5)]
    fears = [prism_yz("FrontEar" + t, ear, x0, x1, steel) for t, x0, x1 in (("L", -6.5, -4.5), ("R", 4.5, 6.5))]
    post = box("Post", -0.85, 0.85, FRONT_Y - 1.0, FRONT_Y + 1.0, REC_TOP + 1.0, SIGHT_Z, steel)
    post_foot = box("PostFoot", -1.4, 1.4, FRONT_Y - 1.5, FRONT_Y + 1.5, REC_TOP + 1.0, REC_TOP + 3.0, steel)
    front = join([fb] + fears + [post, post_foot], "FrontSight")

    rb = box("RearBase", -10.0, 10.0, REAR_Y - 7.0, REAR_Y + 7.0, REC_TOP - 0.5, REC_TOP + 2.0, steel)
    leaf = box("Leaf", -6.0, 6.0, REAR_Y - 1.4, REAR_Y + 1.4, REC_TOP + 1.0, SIGHT_Z + 4.5, steel)
    bevel(leaf, 0.8, 1)
    cut(leaf, cyl("Peep", APERTURE_R, REAR_Y - 5.0, REAR_Y + 5.0, steel, z=SIGHT_Z, verts=24))
    rear_ear = [(REAR_Y - 6.0, REC_TOP + 1.5), (REAR_Y - 4.0, SIGHT_Z + 7.0), (REAR_Y + 3.0, SIGHT_Z + 7.0), (REAR_Y + 6.5, REC_TOP + 1.5)]
    rears = [prism_yz("RearEar" + t, rear_ear, x0, x1, steel) for t, x0, x1 in (("L", -9.5, -7.0), ("R", 7.0, 9.5))]
    for r in rears:
        bevel(r, 0.8, 1)
    rear = join([rb, leaf] + rears, "RearSight")

    # ---------------- barrel: threaded (for the can) ahead of the front plate, plain to the muzzle.
    stub = cyl("Stub", 9.5, REC_FRONT - 2.0, THREAD_Y0, steel, verts=20)
    thread = cyl("Thread", 8.0, THREAD_Y0, THREAD_Y1, steel, verts=20)
    ridges = [cyl("Ridge%d" % k, 8.9, THREAD_Y0 + 1.0 + k * 2.8, THREAD_Y0 + 2.4 + k * 2.8, steel, verts=20) for k in range(6)]
    tube_b = cyl("BarrelTube", 6.6, THREAD_Y1, MUZZLE_Y, steel, verts=18)
    bore = disk("Bore", 5.7, MUZZLE_Y + 0.25, dark, verts=14)
    barrel = join([stub, thread, tube_b, bore] + ridges, "Barrel")
    smooth(barrel, 40.0)

    # ---------------- bolt: its right flank in the port, the knob on top (modelled forward,
    # as in the photo; the game rests it BOLT_TRAVEL back, cocked).
    bolt_side = box("BoltSide", REC_HW - 5.6, REC_HW - 3.4, port_y0 + 1.5, port_y1 - 1.0, port_z0 + 1.5, port_z1 - 1.5, bolt_mat)
    bolt_face = box("BoltFace", -REC_HW + 3.0, REC_HW - 3.6, port_y1 - 6.0, port_y1 - 1.0, port_z0 + 1.5, port_z1 - 1.5, bolt_mat)
    stem = cyl_z("KnobStem", 3.0, REC_TOP - 5.0, REC_TOP + 1.0, bolt_mat, y=KNOB_Y, verts=10)
    knob = cyl_z("Knob", 9.4, REC_TOP + 0.6, Pz(15.0), steel, y=KNOB_Y, verts=24)
    bevel(knob, 1.2, 1)
    # The knob stands in the sight line: it has a slot through it, front to back, so you
    # can see the front post through it cocked (and closed).
    cut(knob, box("KnobSlot", -2.8, 2.8, KNOB_Y - 15.0, KNOB_Y + 15.0, REC_TOP + 2.0, Pz(15.0) + 5.0, steel))
    bolt = join([bolt_side, bolt_face, stem, knob], "Bolt")
    pivot(bolt, (0.0, 0.0, 0.0))

    # ---------------- trigger group: the magazine well (it is the grip), the plastic back
    # panel, the wire guard.
    well = box("MagWell", -17.5, 17.5, Py(125.0), Py(168.0), Pz(207.0), REC_BOT + 0.5, steel)
    bevel(well, 2.0, 1)
    well_mouth = box("WellMouth", -13.0, 13.0, Py(127.5), Py(165.5), Pz(207.0) - 0.4, Pz(207.0) + 2.0, dark)
    panel = tapered_prism("GripPanel", [P(126.0, 98.0), P(95.0, 98.0), P(97.0, 106.0), P(103.0, 113.0), P(100.0, 124.0),
                                        P(98.0, 150.0), P(98.0, 192.0), P(96.0, 203.0), P(101.0, 209.0), P(126.0, 209.0)],
                          lambda y: 18.5, poly)
    bevel(panel, 3.5, 2)
    guard = sweep("Guard", [P(170.0, 98.0), P(171.0, 127.0), P(176.0, 135.0), P(186.0, 137.0), P(219.0, 136.5),
                            P(226.0, 132.0), P(228.5, 124.0), P(228.0, 98.0)], 4.2, 3.6, steel)
    tab = box("GuardTab", -3.0, 3.0, Py(208.0), Py(222.0), Pz(103.0), REC_BOT + 0.5, steel)
    tgroup = join([well, well_mouth, panel, guard, tab], "TriggerGroup")

    trigger = sweep("Trigger", [P(190.5, 96.0), P(189.5, 106.0), P(190.5, 116.0), P(195.0, 125.0), P(200.0, 130.0)], 5.0, 3.6, bolt_mat)
    pivot(trigger, (0.0, P(190.5, 99.0)[0], P(190.5, 99.0)[1]))
    # Selector: the lever on the right ahead of the guard (rotates on its pin).
    sp = (REC_HW + 0.6, Py(236.0), Pz(84.0))
    lever = box("SelLever", sp[0], sp[0] + 2.4, sp[1] - 3.0, sp[1] + 3.0, sp[2] - 14.0, sp[2] + 2.5, steel)
    hub = cyl("SelHub", 4.0, 0.0, 2.6, steel, verts=12)
    hub.rotation_euler = (0.0, 0.0, -math.pi / 2)
    hub.location = (sp[0] * S, sp[1] * S, sp[2] * S)
    selector = join([lever, hub], "Selector")
    pivot(selector, sp)

    # ---------------- magazine: the 30-round .45 box (the Grease Gun's), straight down
    # through the grip, two pressed ribs on each side and a floor plate.
    mag_top = REC_BOT + 3.0
    body = box("MagBody", -12.5, 12.5, Py(128.0), Py(165.0), Pz(320.0) + 2.0, mag_top, mag_mat)
    bevel(body, 1.5, 1)
    ribs = [box("Rib%s%d" % (t, k), sx * 12.4, sx * 13.3, Py(140.0 + k * 12.0) - 1.6, Py(140.0 + k * 12.0) + 1.6,
                Pz(318.0), Pz(212.0), mag_mat) for t, sx in (("L", -1), ("R", 1)) for k in range(2)]
    floor = box("MagFloor", -13.5, 13.5, Py(127.0), Py(166.0), Pz(321.0), Pz(318.0), mag_mat)
    bevel(floor, 1.0, 1)
    follower = box("Lips", -9.0, 9.0, Py(131.0), Py(162.0), mag_top - 0.2, mag_top + 2.5, dark)
    mag = join([body, floor, follower] + ribs, "Magazine")

    # ---------------- stock, folded: a U of round wire, the two struts lying along the top
    # (outboard, clear of the sights), bending down behind the receiver into the butt,
    # which hangs folded against the end cap.
    WR = 3.1
    folded = []
    for t, x in (("L", -19.0), ("R", 19.0)):
        top_z = Pz(15.0)
        path = [(x, Py(121.0), top_z - 1.5), (x, Py(100.0), top_z), (x, Py(45.0), top_z + 1.0)]
        path += bend((x, Py(30.0), top_z + 1.5), (x, Py(12.0), top_z + 2.0), (x, Py(13.0), top_z - 14.0))[1:]
        path += [(x, Py(14.0), Pz(70.0)), (x, Py(16.0), Pz(84.0))]
        folded.append(tube("Strut" + t, path, WR, wire))
        tip = cyl("Tip" + t, WR + 0.6, Py(118.0), Py(123.0), wire, x=x, z=top_z - 1.5, verts=10)
        folded.append(tip)
        # The short leg each side that drops into the end cap's bracket.
        folded.append(tube("Leg" + t, [(x, Py(42.0), top_z + 1.0), (x, Py(42.5), REC_TOP + 2.0), (x, Py(43.0), 12.0)], WR - 0.6, wire))
    butt = tapered_prism("ButtFolded", [P(38.0, 80.0), P(10.0, 80.0), P(4.0, 92.0), P(4.0, 120.0), P(10.0, 128.0), P(38.0, 128.0)],
                         lambda y: 23.0, wire)
    bevel(butt, 3.0, 2)
    pin = cyl("Pin", 3.2, 0.0, 1.0, steel, verts=10)
    pin.rotation_euler = (0.0, 0.0, -math.pi / 2)
    pin.location = (23.2 * S, Py(14.0) * S, Pz(115.0) * S)
    stock_f = join(folded + [butt, pin], "StockFolded")

    # ---------------- stock, pulled out: the two struts out of the end cap, the butt
    # plate swung up square at their ends (548 mm overall).
    rear = MUZZLE_Y - 548.0
    out = []
    for t, x in (("L", -20.0), ("R", 20.0)):
        out.append(tube("OutStrut" + t, [(x, REC_REAR + 20.0, 12.0), (x, rear + 40.0, 12.0)]
                        + bend((x, rear + 25.0, 12.0), (x, rear + 9.0, 12.5), (x, rear + 9.0, -6.0))[1:], WR, wire))
    plate_out = tapered_prism("ButtPlate", [(rear, 22.0), (rear + 8.0, 22.0), (rear + 8.0, -64.0), (rear, -64.0)], lambda y: 25.0, wire)
    bevel(plate_out, 3.5, 2)
    hinge = box("Hinge", -22.0, 22.0, rear + 5.0, rear + 22.0, -10.0, 4.0, wire)
    bevel(hinge, 2.0, 1)
    stock_o = join(out + [plate_out, hinge], "StockOut")

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (REC_HW + 2.0, (port_y0 + port_y1) / 2.0, (port_z0 + port_z1) / 2.0))
    empty("SightFront", (0.0, FRONT_Y, SIGHT_Z))
    empty("SightRear", (0.0, REAR_Y, SIGHT_Z))

    gf = (Py(168.0), REC_BOT)
    tf = P(190.0, 116.0)
    dims = {
        "barrel_in": 146.0 / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(2.0)) / 25.4,
        "overall_length_out_in": 548.0 / 25.4,
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "sight_height_in": SIGHT_Z / 25.4,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "thread_y": [THREAD_Y0 * S, THREAD_Y1 * S],
        "muzzle_y": MUZZLE_Y * S,
        "stock_out_rear_y": rear * S,
        "rec_top_m": REC_TOP * S,
        "rec_front_y": REC_FRONT * S,
        "knob": [0.0, KNOB_Y * S, Pz(15.0) * S],
        # The support hand wraps the front of the receiver ahead of the guard (a box
        # 50 x 58 mm round the bore: rail_top_m its half size).
        "handguard_y": [Py(232.0) * S, Py(298.0) * S],
        "rail_top_m": 0.0275,
        "grip_width_m": 0.036,
        "arms_grip": {"front_top": [gf[0], gf[1] - 1.0], "angle": 0.0, "depth": (Py(168.0) - Py(98.0))},
        "selector": [0.0, -0.020, -0.040],      # where the right thumb rests (left side of the magazine well)
        "thumb_x_extra": 5.0,
        "trigger_face": [tf[0] * S, tf[1] * S],
        "magazine_top": [0.0, Py(146.5) * S, mag_top * S],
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
    print(f"MAC-10: {tris} tris")
    with open(os.path.join(ASSET_DIR, "mac10_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mac10.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    lo = [min((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    hi = [max((mag.matrix_world @ v.co)[i] for v in mag.data.vertices) for i in range(3)]
    c = [(lo[i] + hi[i]) / 2.0 for i in range(3)]
    for v in mag.data.vertices:
        v.co.x -= c[0]
        v.co.y -= c[1]
        v.co.z -= c[2]
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "mac10_mag.glb"), export_format="GLB",
                              export_apply=True, export_yup=True, use_selection=True)
    print("wrote mac10.glb, mac10_mag.glb", json.dumps(dims))
