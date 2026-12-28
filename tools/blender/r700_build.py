"""Remington 700 SPS Tactical, .308 Win: the gun model, traced from a side photo.

Usage:  python3 r700_build.py <asset_dir>
Writes r700.glb and r700_dims.json into <asset_dir>.

Model space (as the other guns): millimetres while building (exported in metres),
+Y = towards the muzzle, +Z = up, +X = the right side (the bolt handle), bolt face
at Y = 0 on the bore axis.

The outline comes from a right-side photo of the rifle on white, 981 px muzzle to butt
for the real 39.6 in (1,006 mm): 1.0255 mm per pixel. The 20 in barrel (495 px) puts
the bolt face at x = 525 px, inside the receiver ring; the bore is at y = 201.3 px.

Nodes:
  Stock (Hogue-style overmoulded: straight comb, vertical-ish pistol grip, wide flat
  forend) and RecoilPad; Receiver (round, the ejection port cut through on the right);
  Rail (one-piece Picatinny base on the receiver: the optic slot); Barrel (heavy
  contour: 1.09 in at the shank, 0.81 in from 8 in on, crowned); Bolt (body, handle and
  knob: turns 60 deg up about the bore and runs back on a cycle, pivot on the bore at the
  bolt face); Shroud (bolt shroud and cocking piece: runs back with the bolt, doesn't
  turn); TriggerGuard (bottom metal and hinged floorplate); Trigger; Safety; SlingStuds.
Markers: Muzzle, EjectionPort.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, from_data, join, material, reset, ring_loft, smooth, superellipse, sweep  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
PX = 1.0255                   # mm per photo pixel
X_BOLT, Y_BORE = 525.0, 201.3


def P(x, y):
    """Photo pixel -> (forward mm, up mm)."""
    return ((x - X_BOLT) * PX, (Y_BORE - y) * PX)


def Py(x):
    return (x - X_BOLT) * PX


def Pz(y):
    return (Y_BORE - y) * PX


REC_R = 17.2                  # receiver: 1.355 in round
REC_Y0, REC_Y1 = Py(406.0), Py(545.0)
BOLT_R = 8.85                 # bolt body: 0.697 in
BOLT_TRAVEL = 84.0            # bolt throw: clears a 2.8 in cartridge
BOLT_LIFT = 60.0              # degrees the handle turns up
RAIL_TOP = REC_R + 10.0       # top of the one-piece Picatinny base, over the bore
RAIL_Y0, RAIL_Y1 = Py(408.0), Py(544.0)
MUZZLE_Y = Py(1020.0)


def lerp_pts(pts, x):
    """Linear interpolation along a polyline of (x, y) photo points."""
    if x <= pts[0][0]:
        return pts[0][1]
    for (x0, y0), (x1, y1) in zip(pts, pts[1:]):
        if x0 <= x <= x1:
            t = (x - x0) / (x1 - x0) if x1 > x0 else 0.0
            return y0 + (y1 - y0) * t
    return pts[-1][1]


# Stock outline (photo px): its top (comb, comb nose, wrist, the line along the action
# and the forend's top at the bore) and its bottom (toe, belly, the grip, under the
# action, the forend's underside).
STOCK_TOP = [(40, 222.0), (62, 221.5), (150, 220.0), (275, 218.5), (280, 221.5), (286, 230.0), (292, 233.0), (300, 232.5),
             (312, 228.0), (330, 221.5), (350, 214.5), (370, 209.0), (390, 206.0), (545, 205.0), (562, 200.8), (812, 200.3),
             (817, 202.0)]
STOCK_BOT = [(40, 353.0), (62, 346.5), (250, 293.0), (257, 300.0), (268, 308.0), (280, 312.5), (300, 313.8), (306, 311.0),
             (309, 300.0), (313, 285.0), (323, 270.5), (340, 259.0), (367, 256.5), (412, 252.0), (470, 248.5), (560, 241.0),
             (700, 237.0), (790, 235.0), (806, 233.0), (812, 230.0), (817, 226.0)]


def stock_half_width(x):
    """Half width (mm) of the stock at photo x: butt 1.65 in, wrist and grip narrower,
    wide round the action, a flat 1.85 in forend."""
    pts = [(40, 20.0), (62, 20.8), (240, 20.8), (275, 19.5), (300, 16.5), (340, 16.8), (367, 18.5), (400, 22.5),
           (545, 22.5), (600, 23.5), (790, 23.0), (812, 21.0), (817, 18.0)]
    return lerp_pts(pts, x)


def stock_station(x, n=16):
    top, bot = Pz(lerp_pts(STOCK_TOP, x)), Pz(lerp_pts(STOCK_BOT, x))
    hw = stock_half_width(x)
    # Squarer in the butt and forend, rounder at the wrist and grip.
    p = 3.4 if x < 250 or x > 560 else 2.6
    sec = superellipse(hw, (top - bot) / 2.0, (top + bot) / 2.0, p=p, n=n)
    return [(sx, Py(x), sz) for sx, sz in sec]


def build():
    rubber = material("Overmould", (0.03, 0.03, 0.032), rough=0.92, metal=0.0)
    pad_m = material("RecoilPad", (0.02, 0.02, 0.022), rough=0.97, metal=0.0)
    steel = material("MatteBlack", (0.04, 0.041, 0.045), rough=0.5, metal=0.5)
    bolt_m = material("BoltSteel", (0.5, 0.5, 0.52), rough=0.3, metal=0.9)
    dark = material("Inside", (0.012, 0.012, 0.014), rough=0.7, metal=0.2)

    # ---------------- stock: lofted along the traced outline.
    xs = [62, 90, 130, 180, 230, 250, 257, 266, 275, 281, 287, 294, 302, 309, 316, 324, 333, 343, 355, 367, 382,
          398, 420, 460, 500, 545, 556, 570, 620, 680, 740, 790, 806, 812, 817]
    stock = ring_loft("Stock", [stock_station(x) for x in xs], rubber)
    smooth(stock, 50.0)
    pad = ring_loft("RecoilPad", [stock_station(x) for x in (40, 44, 58, 62)], pad_m)

    # ---------------- receiver: round, with the ejection port cut on the right.
    receiver = cyl("ReceiverBody", REC_R, REC_Y0, REC_Y1, steel, verts=24)
    port = box("Port", 4.0, REC_R + 5.0, Py(445.0), Py(502.0), Pz(204.0), Pz(190.5), steel)
    cut(receiver, port)
    smooth(receiver, 40.0)
    # The bolt raceway seen through the port: a dark liner.
    liner = cyl("Liner", REC_R - 1.6, Py(446.0), Py(501.0), dark, verts=16)
    tang = box("Tang", -7.0, 7.0, Py(372.0), REC_Y0 + 2.0, Pz(208.0), Pz(203.0), steel)
    # The recoil lug between the receiver and the barrel, and the gas vent in the ring.
    from detail_kit import pin_x, pin_z
    lug = cyl("RecoilLug", REC_R + 0.9, REC_Y1 - 0.6, REC_Y1 + 3.6, steel, verts=24)
    vent = pin_x("GasVent", REC_Y1 - 14.0, 0.0, 1.5, REC_R - 0.6, REC_R + 0.08, dark, verts=8)
    recv = join([receiver, liner, tang, lug, vent], "Receiver")

    # ---------------- one-piece Picatinny base on the receiver top.
    rail_parts = [box("RailBase", -7.8, 7.8, RAIL_Y0, RAIL_Y1, REC_R - 3.0, RAIL_TOP - 3.0, steel)]
    y = RAIL_Y0 + 3.0
    k = 0
    while y + 5.2 <= RAIL_Y1 - 2.0:
        rail_parts.append(box("Tooth%d" % k, -10.6, 10.6, y, y + 5.2, RAIL_TOP - 3.0, RAIL_TOP, steel))
        y += 10.0
        k += 1
    rail_parts.append(box("RailSpine", -7.8, 7.8, RAIL_Y0, RAIL_Y1, RAIL_TOP - 3.0, RAIL_TOP - 0.5, steel))
    rail = join(rail_parts, "Rail")

    # ---------------- barrel: heavy contour, crowned.
    prof = [(Py(545.0), 13.8), (Py(560.0), 13.6), (Py(620.0), 11.8), (Py(680.0), 10.4), (Py(720.0), 9.95),
            (MUZZLE_Y - 2.5, 9.75), (MUZZLE_Y, 8.6)]
    stations = []
    for yy, r in prof:
        stations.append([(r * math.cos(2 * math.pi * i / 20), yy, r * math.sin(2 * math.pi * i / 20)) for i in range(20)])
    barrel = ring_loft("BarrelBody", stations, steel)
    smooth(barrel, 40.0)
    bore = cyl("Bore", 3.9, MUZZLE_Y - 6.0, MUZZLE_Y + 0.2, dark, verts=10)
    barrel = join([barrel, bore], "Barrel")

    # ---------------- bolt: body, handle and knob (turns and runs back); pivot on the bore.
    body = cyl("BoltBody", BOLT_R, Py(388.0), -1.0, bolt_m, verts=16)
    root_y = Py(398.0)
    hpath = [(BOLT_R - 1.0, root_y, 0.0), (22.0, root_y - 3.0, -6.0), (34.0, root_y - 6.0, -18.0), (42.0, root_y - 8.0, -29.0)]
    handle = handle_sweep("Handle", hpath, 4.2, bolt_m)
    kx, ky, kz = 45.0, root_y - 9.0, -35.5
    knob = sphere_ish("Knob", (kx, ky, kz), 8.6, 7.2, steel)
    bolt = join([body, handle, knob], "Bolt")
    smooth(bolt, 45.0)

    # Shroud and cocking piece: rides back with the bolt, doesn't turn.
    shroud = cyl("ShroudBody", 10.6, Py(367.0), Py(388.0), steel, verts=18)
    cock = box("CockingPiece", -3.5, 3.5, Py(362.0), Py(372.0), Pz(212.0), Pz(203.0), steel)
    bevel(cock, 1.2, 1)
    shroud = join([shroud, cock], "Shroud")
    smooth(shroud, 40.0)

    # ---------------- bottom metal: trigger guard loop and the hinged floorplate.
    gpath = [P(412.5, 251.5), P(414.0, 262.0), P(411.0, 274.0), P(402.0, 282.5), P(388.0, 285.0), P(375.0, 282.0),
             P(368.0, 271.0), P(367.5, 257.0)]
    guard = sweep("GuardLoop", gpath, 8.5, 3.6, steel)
    floorplate = box("Floorplate", -8.5, 8.5, Py(412.0), Py(478.0), Pz(250.5), Pz(247.5), steel)
    bevel(floorplate, 0.8, 1)
    # The floorplate latch inside the front of the bow, the guard's rear tang, and the two
    # action screws.
    latch = box("FloorLatch", -2.4, 2.4, Py(409.0), Py(413.0), Pz(259.0), Pz(251.0), steel)
    tang_z = Pz(lerp_pts(STOCK_BOT, 358.0))
    guard_tang = box("GuardTang", -6.0, 6.0, Py(350.0), Py(369.0), tang_z - 1.4, tang_z + 1.5, steel)
    bevel(guard_tang, 0.8, 1)
    screws = [pin_z("ActionScrewF", 0.0, Py(470.0), 2.8, Pz(250.5) - 0.6, Pz(250.5) + 0.3, dark, verts=8),
              pin_z("ActionScrewR", 0.0, Py(356.0), 2.8, tang_z - 2.0, tang_z - 1.0, dark, verts=8)]
    guard = join([guard, floorplate, latch, guard_tang] + screws, "TriggerGuard")
    trig = sweep("TriggerBlade", [P(383.0, 253.0), P(381.0, 262.0), P(380.5, 270.0), P(384.0, 277.0)],
                 5.0, 2.8, bolt_m)
    trig.name = "Trigger"
    safety = box("Safety", REC_R * 0.55, REC_R * 0.55 + 4.0, Py(392.0), Py(399.0), Pz(212.0), Pz(206.0), steel)
    bevel(safety, 1.0, 1)

    studs = []
    for name, sx in (("Front", 763.0), ("Bipod", 728.0), ("Rear", 110.0)):      # two up front: sling and bipod
        bot = Pz(lerp_pts(STOCK_BOT, sx))
        studs.append(cyl("Stud" + name, 2.4, Py(sx) - 2.4, Py(sx) + 2.4, steel, z=bot - 2.0, verts=8))
        studs.append(box("Eye" + name, -1.0, 1.0, Py(sx) - 4.0, Py(sx) + 4.0, bot - 8.0, bot - 3.0, steel))
    join(studs, "SlingStuds")

    # Pivots: the bolt turns about the bore and runs back along it.
    pivot(bolt, (0.0, 0.0, 0.0))
    pivot(shroud, (0.0, 0.0, 0.0))
    pivot(trig, (0.0, P(383.0, 253.0)[0], P(383.0, 253.0)[1]))

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (REC_R + 2.0, Py(474.0), Pz(197.0)))

    gp = P(323.0, 270.5)
    dims = {
        "barrel_in": (MUZZLE_Y - 0.0) / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(40.0)) / 25.4,
        "pic_rail_top_m": RAIL_TOP * S,
        "pic_rail_y": [RAIL_Y0 * S, RAIL_Y1 * S],
        # For the arms (arms_build.py "bolt"): the left hand wraps a 22 mm "radius" round
        # the forend's middle, 17.8 mm under the bore.
        "rail_top_m": 0.022,
        "forend_center_z_m": (Pz(200.3) + Pz(237.0)) / 2.0 * S,
        "comb_z_m": Pz(219.0) * S,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "bolt_lift_deg": BOLT_LIFT,
        "knob": [kx * S, ky * S, kz * S],
        "handguard_y": [Py(560.0) * S, Py(800.0) * S],
        "grip_width_m": 0.034,
        # The pistol grip's front edge (for the right hand), its rake from vertical.
        "arms_grip": {"front_top": [P(340.0, 259.0)[0], P(340.0, 259.0)[1]], "angle": 35.0, "depth": 48.0},
        "selector": [0.0, Py(352.0) * S, Pz(214.0) * S],   # where the thumb rests: the top of the wrist
        "forend_bottom_m": Pz(lerp_pts(STOCK_BOT, 700.0)) * S,
        "trigger_face": [P(381.0, 265.0)[0] * S, P(381.0, 265.0)[1] * S],
        "grip_point": [0.0, gp[0] * S, gp[1] * S],
    }
    return dims


def handle_sweep(name, path, r, mat, seg=10):
    """A round bar along a 3D polyline (the bolt handle)."""
    import mathutils
    pts = [mathutils.Vector(p) for p in path]
    stations = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = t.cross(mathutils.Vector((0.0, 1.0, 0.0)))
        if a.length < 1e-3:
            a = t.cross(mathutils.Vector((0.0, 0.0, 1.0)))
        a.normalize()
        b = t.cross(a).normalized()
        stations.append([tuple(p + (a * math.cos(2 * math.pi * k / seg) + b * math.sin(2 * math.pi * k / seg)) * r)
                         for k in range(seg)])
    return ring_loft(name, stations, mat)


def sphere_ish(name, c, r, half_len, mat, seg=12, rings=6):
    """The bolt knob: a ball stretched along its axis (pointing out and down)."""
    vs = []
    for j in range(rings + 1):
        th = math.pi * j / rings
        for i in range(seg):
            ph = 2 * math.pi * i / seg
            x = r * math.sin(th) * math.cos(ph)
            y = r * math.sin(th) * math.sin(ph)
            z = half_len * math.cos(th)
            vs.append((c[0] + x * 0.95 + z * 0.35, c[1] + y, c[2] + z * 0.9 - x * 0.2))
    faces = []
    for j in range(rings):
        for i in range(seg):
            a = j * seg + i
            b = j * seg + (i + 1) % seg
            faces.append([a, b, b + seg, a + seg])
    return from_data(name, vs, faces, mat)


def pivot(ob, p):
    off = (p[0] * S, p[1] * S, p[2] * S)
    for v in ob.data.vertices:
        v.co.x -= off[0]
        v.co.y -= off[1]
        v.co.z -= off[2]
    ob.location = off
    return ob


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = (loc[0] * S, loc[1] * S, loc[2] * S)
    return e


if __name__ == "__main__":
    reset()
    dims = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"R700: {tris} tris")
    with open(os.path.join(ASSET_DIR, "r700_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "r700.glb"), export_format="GLB",
                              export_apply=True, export_yup=True)
    print("wrote r700.glb", json.dumps(dims))
