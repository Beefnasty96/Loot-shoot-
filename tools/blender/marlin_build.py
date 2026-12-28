"""Builds the Marlin Model 1894 Classic (.357 Magnum lever action) traced from the user's
side photo (the rifle's right side: muzzle right, loading gate and ejection port showing).

18.63 in barrel, 36 in overall, 9 rounds of .357 in the tube under the barrel. Walnut
straight stock with a black butt pad and a swivel stud, walnut forend with its band and
swivel, the blued receiver with the side ejection port and the loading gate on the right,
the hammer, the lever with its round loop round the trigger and the long loop behind, the
barrel band at the muzzle, the semi-buckhorn rear sight and the hooded brass bead.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/marlin_build.py <dir>
Writes <dir>/marlin.glb and marlin_dims.json.

Game nodes: Receiver, Barrel (barrel, tube, bands, sights), Bolt (slides back when the
lever goes down), Lever (turns down about its pin at the front of the receiver), Hammer
(modelled cocked; it falls forward on the shot and the bolt cocks it again), Trigger,
Forend, Stock. Markers: Muzzle, EjectionPort, SightFront (top of the bead), SightRear
(bottom of the rear notch).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m1911_build import prism_xz  # noqa: E402
from m500_build import S, bevel, box, cut, cyl, disk, join, material, prism_yz, reset  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat, ring_yz  # noqa: E402
from detail_kit import pin_z, round_prism, vertical  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 914.4 / 543.0             # mm per photo pixel (butt pad to muzzle = 36 in)
X0, Z0 = 286.0, 72.0          # the breech face (18.63 in behind the muzzle) and the bore row
MUZZLE_Y = 18.63 * 25.4
BOLT_TRAVEL = 68.0
LEVER_DEG = 48.0
SIGHT_Z = 17.7                # rear notch bottom = top of the front bead


def P(x, y):
    return ((x - X0) * K, (Z0 - y) * K)


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def poly(pts):
    return [P(x, y) for x, y in pts]


def build():
    wood = material("MarlinWalnut", (0.32, 0.14, 0.055), rough=0.55, metal=0.0)
    blue = material("MarlinBlued", (0.035, 0.037, 0.045), rough=0.32, metal=0.75)
    dark = material("MarlinDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)
    rubber = material("MarlinPad", (0.02, 0.02, 0.02), rough=0.9, metal=0.0)
    brass = material("MarlinBrass", (0.85, 0.65, 0.25), rough=0.3, metal=0.9)

    # ---------------- receiver: the side outline (tang up to the hammer, the lower tang
    # under it), the ejection port and the loading gate on the right.
    # The top and bottom edges rounded; the thin tang and the front face stay square.
    tang_y = Py(231.0)
    rec = round_prism("RecBody", poly([(236, 67.5), (290, 67.5), (291, 99), (262, 100), (258, 104), (236, 104), (230, 96),
                                       (228, 89), (218, 88), (213, 89), (213, 86), (226, 80), (232, 72)]), -14.0, 14.0, blue,
                      4.0, 2.0, keep=lambda p, q: (p[0] < tang_y and q[0] < tang_y) or vertical(p, q))
    port_y0, port_y1 = Py(253.0), Py(271.0)
    cut(rec, box("PortCut", 9.0, 16.0, port_y0, port_y1, Pz(92.0), Pz(83.0), blue))
    gate = box("LoadingGate", 13.6, 14.6, Py(268.0), Py(286.0), Pz(98.0), Pz(91.5), blue)
    pins = [prism_yz("Pin%d" % i, [(Py(px) + 1.8 * math.cos(2 * math.pi * k / 8), Pz(py) + 1.8 * math.sin(2 * math.pi * k / 8)) for k in range(8)],
                     13.8, 14.8, dark) for i, (px, py) in enumerate([(242, 77), (282, 75), (266, 101)])]
    # The cross-bolt safety: a button through the receiver behind the port.
    button = prism_yz("Safety", [(Py(240.0) + 2.4 * math.cos(2 * math.pi * k / 8), Pz(79.0) + 2.4 * math.sin(2 * math.pi * k / 8)) for k in range(8)],
                      -15.5, 15.5, dark)
    # The lug under the receiver's front that the lever's pin goes through.
    lug = box("LeverLug", -14.0, 14.0, Py(262.5), Py(270.0), Pz(103.0), Pz(99.0), blue)
    bevel(lug, 1.0, 1)
    # The four scope-mount filler screws along the top.
    top_z = Pz(67.5)
    fillers = [pin_z("Filler%d" % i, 0.0, Py(px), 1.7, top_z - 0.5, top_z + 0.45, dark, verts=8) for i, px in enumerate((244.0, 251.0, 276.0, 283.0))]
    receiver = join([rec, gate, button, lug] + pins + fillers, "Receiver")

    # ---------------- barrel, magazine tube, the bands, the sights.
    barrel = cyl("BarrelTube", 9.3, -2.0, Py(330.0), blue, verts=16)
    barrel2 = cyl("BarrelFront", 8.3, Py(330.0), MUZZLE_Y, blue, verts=16)
    bore = disk("Bore", 4.6, MUZZLE_Y + 0.05, dark, verts=12)
    tube_z = Pz(82.0)
    tube = cyl("MagTube", 6.4, Py(290.0), Py(565.0), blue, z=tube_z, verts=12)
    band = box("MuzzleBand", -10.0, 10.0, Py(527.0), Py(532.5), Pz(88.5), Pz(66.5), blue)
    bevel(band, 2.6, 2)
    fore_band = box("ForendBand", -18.5, 18.5, Py(420.0), Py(427.5), Pz(95.5), Pz(66.8), blue)
    bevel(fore_band, 3.4, 2)
    tube_cap = cyl("TubeCap", 7.0, Py(561.5), Py(566.5), blue, z=tube_z, verts=12)      # the magazine tube's plug
    swivel = ring_yz("ForendSwivel", Py(423.5), Pz(95.5) - 3.8, 2.6, 4.6, -1.1, 1.1, blue, verts=10)   # hung from the band
    # Rear sight: a dovetail base, the elevator step and the semi-buckhorn blade (from
    # behind: a shallow U with horns up each side and a small V in the middle).
    bar_top = 9.3
    rbase = box("RearBase", -5.0, 5.0, Py(315.0), Py(337.0), bar_top - 1.5, bar_top + 1.6, blue)
    rstep = box("RearStep", -4.0, 4.0, Py(323.0), Py(332.0), bar_top + 1.6, bar_top + 3.0, blue)
    blade_pts = [(-11.0, 10.4), (11.0, 10.4), (11.0, 15.0), (9.5, 20.6), (7.5, 22.0), (5.5, 20.2), (3.0, 18.9), (1.4, 18.9),
                 (0.0, SIGHT_Z), (-1.4, 18.9), (-3.0, 18.9), (-5.5, 20.2), (-7.5, 22.0), (-9.5, 20.6), (-11.0, 15.0)]
    blade = prism_xz("Buckhorn", blade_pts, Py(320.0), Py(320.0) + 1.6, blue)
    # Front sight: a ramp on the barrel, a hood over a post with the brass bead.
    ramp = prism_yz("FrontRamp", [(Py(535.0), 8.0), (Py(561.0), 8.0), (Py(561.0), 10.4), (Py(545.0), 10.4)], -3.8, 3.8, blue)
    walls = [box("HoodWall%d" % sx, min(sx * 3.6, sx * 5.0), max(sx * 3.6, sx * 5.0), Py(547.0), Py(561.0), 10.0, 24.0, blue) for sx in (-1, 1)]
    roof = box("HoodRoof", -5.0, 5.0, Py(547.0), Py(561.0), 23.5, 25.0, blue)
    bead_y = Py(553.0)
    post = box("BeadPost", -0.7, 0.7, bead_y - 1.2, bead_y + 1.2, 10.0, SIGHT_Z - 2.6, blue)
    bead = cyl("Bead", 1.3, bead_y - 1.4, bead_y + 0.4, brass, z=SIGHT_Z - 1.3, verts=10)
    barrel_node = join([barrel, barrel2, bore, tube, tube_cap, band, fore_band, swivel, rbase, rstep, blade, ramp, roof, post, bead] + walls, "Barrel")

    # ---------------- forend: walnut from the receiver to the band, and the tip past it.
    f1 = round_prism("ForendBody", poly([(289.5, 72), (421, 73), (421, 95), (380, 96), (330, 97), (289.5, 99)]), -16.5, 16.5, wood,
                     9.0, 5.0, keep=vertical)
    f2 = round_prism("ForendTip", poly([(427, 74), (451, 76), (452, 91), (447, 93), (427, 94)]), -16.0, 16.0, wood,
                     9.0, 4.5, keep=lambda p, q: p[0] < Py(428.0) and q[0] < Py(428.0))
    forend = join([f1, f2], "Forend")

    # ---------------- stock: straight walnut stock, black pad, swivel stud.
    stock_body = round_prism("StockBody", poly([(32, 105), (150, 92), (158, 94), (170, 99), (182, 100), (200, 93), (214, 88),
                                             (226, 82), (233, 84), (236, 104), (200, 121), (150, 136), (100, 153), (50, 170),
                                             (36, 175), (32, 175)]), -18.5, 18.5, wood,
                             11.0, 6.0, keep=lambda p, q: (p[0] < Py(33.0) and q[0] < Py(33.0)) or (p[0] > Py(232.0) and q[0] > Py(232.0)))
    pad = round_prism("ButtPad", poly([(24.5, 107), (32.5, 105), (33, 176), (28, 177), (25, 160)]), -19.0, 19.0, rubber,
                      11.0, 6.0, keep=vertical)
    stud = box("Stud", -2.0, 2.0, Py(67.0), Py(71.0), Pz(167.0), Pz(162.0), blue)
    stud_ring = ring_yz("StudRing", Py(69.0), Pz(167.5), 2.2, 4.0, -1.0, 1.0, blue, verts=10)
    stock = join([stock_body, pad, stud, stud_ring], "Stock")

    # ---------------- lever: the round loop round the trigger, the arm up to its pin,
    # and the long loop behind for the fingers. Turns about the pin.
    # One piece, as on the real lever: a single outline (the arm up to the pin, round the
    # trigger loop, back along the finger loop) with the two finger holes cut through.
    def arc(t0, t1, step):
        return [(243.0 + 9.8 * math.cos(math.radians(t)), 111.5 + 9.8 * math.sin(math.radians(t)))
                for t in range(t0, t1 + 1 if step > 0 else t1 - 1, step)]
    outline = ([(264.0, 98.5), (269.0, 100.5), (268.0, 104.0), (258.0, 107.5)] + arc(20, 120, 20) + [(236.7, 119.0), (231.0, 125.0),
               (196.0, 140.0), (189.0, 139.5), (184.5, 127.0), (191.0, 123.0), (229.0, 108.0)] + arc(200, 300, 20) + [(258.0, 100.0)])
    lever = prism_yz("Lever", poly(outline), -4.0, 4.0, blue)
    ring_c = (Py(243.0), Pz(111.5))
    cut(lever, prism_yz("RingHole", [(ring_c[0] + 11.5 * math.cos(2 * math.pi * k / 18), ring_c[1] + 11.5 * math.sin(2 * math.pi * k / 18))
                                     for k in range(18)], -6.0, 6.0, blue))
    cut(lever, prism_yz("LoopHole", poly([(227, 116.5), (200, 127), (202, 134), (229, 121.5)]), -6.0, 6.0, blue))
    bevel(lever, 0.8, 1)
    flat(lever)
    lever_pin = (0.0, Py(266.0), Pz(101.0))
    pivot(lever, lever_pin)

    # ---------------- trigger (inside the round loop) and the hammer (cocked).
    trig = prism_yz("Trigger", poly([(238, 100.5), (241, 100.5), (241.5, 107), (240, 113), (238.5, 112), (239, 106)]), -2.6, 2.6, blue)
    pivot(trig, (0.0, Py(239.5), Pz(101.0)))
    hammer = prism_yz("Hammer", poly([(215.5, 70), (219, 68), (226, 73.5), (231, 80), (232, 88.5), (226.5, 92), (222.5, 84)]), -3.2, 3.2, blue)
    pivot(hammer, (0.0, Py(228.5), Pz(89.0)))

    # ---------------- bolt: along the top of the receiver, its right face in the port.
    bolt = box("Bolt", -7.0, 10.5, Py(236.0), Py(289.0), Pz(86.0), Pz(70.0), blue)
    bevel(bolt, 0.8, 1)
    flat(bolt)

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (16.0, (port_y0 + port_y1) / 2.0, Pz(87.5)))
    empty("SightFront", (0.0, bead_y, SIGHT_Z))
    empty("SightRear", (0.0, Py(320.0) + 0.8, SIGHT_Z))

    wf = P(229.0, 105.0)
    loop_mid = P(212.0, 127.0)
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(24.5)) / 25.4,
        "sight_front": [0.0, bead_y * S, SIGHT_Z * S],
        "sight_rear": [0.0, (Py(320.0) + 0.8) * S, SIGHT_Z * S],
        "sight_radius_mm": bead_y - Py(320.8),
        "bolt_travel_m": BOLT_TRAVEL * S,
        "lever_deg": LEVER_DEG,
        "lever_pin": [lever_pin[0] * S, lever_pin[1] * S, lever_pin[2] * S],
        "lever_loop": [0.0, loop_mid[0] * S, loop_mid[1] * S],
        "muzzle_y": MUZZLE_Y * S,
        "tube_z": tube_z * S,
        # The right hand round the wrist of the straight stock (arms_build.build_shotgun_arms).
        "wrist_front_top": [wf[0] * S, wf[1] * S],
        "wrist_angle_deg": 66.0,
        "wrist_depth_m": 0.040,
        "wrist_width_m": 0.032,
        "trigger_face": [Py(238.0) * S, Pz(108.0) * S],
        "safety": [0.0, Py(240.0) * S, Pz(79.0) * S],
        # The left hand under the forend.
        "forend_y": [Py(300.0) * S, Py(415.0) * S],
        "forend_center_z": Pz(85.0) * S,
        "forend_radius_m": 0.019,
        "forend_travel_m": 0.0,
    }
    return dims


if __name__ == "__main__":
    reset()
    dims = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Marlin 1894: {tris} tris")
    with open(os.path.join(ASSET_DIR, "marlin_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "marlin.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("wrote marlin.glb", json.dumps(dims))
