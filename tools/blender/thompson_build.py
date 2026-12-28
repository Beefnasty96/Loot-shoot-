"""Builds the Thompson M1A1 (.45 ACP, open bolt) traced from the user's side photo.

Wood buttstock, raked wood pistol grip and straight wood forend, the black receiver with
the cocking slot and ejection port on the right, the hooded wedge rear sight with its peep,
the front sight with its ears, a round trigger guard and a 30-round stick magazine.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/thompson_build.py <dir>
Writes <dir>/thompson.glb, thompson_mag.glb (30 rounds), thompson_mag20.glb and
thompson_dims.json.

Game nodes: Receiver (with the rear sight), Barrel (with the front sight), Bolt (shown in
the ejection port, with the cocking knob: the gun rests cocked, back, and fires from an
open bolt), Forend, Stock, Grip, TriggerGuard, Trigger, Magazine. Markers: Muzzle,
EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset, smooth  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 0.8575                    # mm per photo pixel (butt plate to muzzle = 32 in)
X0, Z0 = 663.0, 389.5         # the breech face and the bore row in the photo
BOLT_TRAVEL = 75.0
MUZZLE_Y = 266.7              # 10.5 in barrel


def P(x, y):
    """Photo pixel -> (forward mm, up mm)."""
    return ((x - X0) * K, (Z0 - y) * K)


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def poly(pts):
    return [P(x, y) for x, y in pts]


def ring_yz(name, cy, cz, r_in, r_out, x0, x1, mat, verts=20):
    """An annulus in the YZ plane, extruded across X."""
    n = verts
    vs = []
    for x in (x0, x1):
        vs += [(x, cy + r_out * math.cos(2 * math.pi * i / n), cz + r_out * math.sin(2 * math.pi * i / n)) for i in range(n)]
        vs += [(x, cy + r_in * math.cos(2 * math.pi * i / n), cz + r_in * math.sin(2 * math.pi * i / n)) for i in range(n)]
    faces = []
    for i in range(n):
        j = (i + 1) % n
        faces.append([i, j, n + j, n + i][::-1])                    # front annulus (x0)
        faces.append([2 * n + i, 2 * n + j, 3 * n + j, 3 * n + i])  # back annulus (x1)
        faces.append([i, j, 2 * n + j, 2 * n + i])                  # outer
        faces.append([n + i, n + j, 3 * n + j, 3 * n + i][::-1])    # inner
    return from_data(name, vs, faces, mat)


def cone(name, r0, y0, r1, y1, mat, verts=20):
    n = verts
    vs = [(r0 * math.cos(2 * math.pi * i / n), y0, r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    vs += [(r1 * math.cos(2 * math.pi * i / n), y1, r1 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 40.0)
    return ob


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def magazine(mat, plate_mat, n_rounds):
    """The stick magazine: 30 rounds 8.5 in long (20 rounds 5.7 in), straight, with a
    curved-back floor plate and a rib down each side. Its top is at z = 0."""
    length = 216.0 if n_rounds == 30 else 145.0
    y0, y1 = 0.0, 44.0
    body = box("MagBody", -12.5, 12.5, y0, y1, -length, 0.0, mat)
    bevel(body, 1.4, 1)
    ribs = [box("Rib%d_%d" % (sx, k), sx * 12.4, sx * 13.4, y0 + 8.0 + k * 14.0, y0 + 11.0 + k * 14.0, -length + 12.0, -14.0, mat)
            for sx in (-1, 1) for k in range(2)]
    plate = box("MagPlate", -13.4, 13.4, y0 - 1.5, y1 + 1.5, -length - 3.0, -length + 1.0, plate_mat)
    bevel(plate, 1.0, 1)
    lips = box("MagLips", -9.0, 9.0, y0 + 3.0, y1 - 3.0, -1.0, 2.5, plate_mat)
    return flat(join([body, plate, lips] + ribs, "Magazine"))


def build():
    wood = material("ThompsonWood", (0.36, 0.17, 0.07), rough=0.6, metal=0.0)
    black = material("ThompsonBlack", (0.025, 0.026, 0.028), rough=0.5, metal=0.55)
    steel = material("ThompsonSteel", (0.09, 0.09, 0.095), rough=0.42, metal=0.65)
    dark = material("ThompsonDark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)

    # ---------------- upper receiver: a black block with a slot for the cocking knob on
    # the right, the ejection port on top-right, and the wedge hooded rear sight.
    REC_Y0, REC_Y1 = Py(277.0), Py(673.0)
    REC_TOP, REC_BOT = Pz(376.0), Pz(421.0)
    upper = box("Upper", -21.5, 21.5, REC_Y0, REC_Y1, REC_BOT, REC_TOP, black)
    bevel(upper, 3.2, 2)
    slot_y0, slot_y1 = Py(422.0), Py(537.0)
    cut(upper, box("CockSlot", 18.0, 25.0, slot_y0, slot_y1, Pz(399.0), Pz(389.0), black))
    port_y0, port_y1 = Py(582.0), Py(638.0)
    cut(upper, box("PortCut", 10.0, 25.0, port_y0, port_y1, Pz(390.0), REC_TOP + 2.0, black))
    # The lower frame under the receiver, round to the grip.
    lower_pts = poly([(383, 419), (391, 439), (421, 439), (428, 442), (436, 451), (444, 452), (451, 452), (458, 447), (480, 447),
                      (496, 460), (500, 481), (498, 485), (559, 484), (559, 419)])
    lower = prism_yz("Lower", lower_pts, -17.0, 17.0, black)
    bevel(lower, 1.4, 1)
    hole_c = (Py(539.0), Pz(464.0))
    cut(lower, prism_yz("GuardHole", [(hole_c[0] + 14.5 * math.cos(2 * math.pi * i / 20), hole_c[1] + 14.5 * math.sin(2 * math.pi * i / 20))
                                      for i in range(20)], -20.0, 20.0, black))
    # Rear sight (as in the rear-view photo): an aperture plate with a big round hole,
    # between two tall thin ears (the photo's side profile: tall at the back, sloping
    # forward) standing on a low U-bar across the receiver.
    ear_pts = poly([(302, 376), (304, 367), (318, 346), (327, 346), (376, 367), (375, 376)])
    ears = [prism_yz("RearEar%d" % sx, ear_pts, sx * 16.5 - 1.3, sx * 16.5 + 1.3, black) for sx in (-1, 1)]
    ubar = box("RearBar", -17.8, 17.8, Py(302.0), Py(334.0), REC_TOP - 1.0, REC_TOP + 2.6, black)
    peep_y = Py(309.0) + 1.5
    peep_z = Pz(357.0)
    plate = box("PeepPlate", -6.8, 6.8, Py(309.0), Py(309.0) + 3.0, REC_TOP - 1.0, Pz(346.0) - 2.6, black)
    cut(plate, cyl("PeepHole", 4.5, Py(300.0), Py(320.0), black, z=peep_z, verts=16))
    sight = join([plate, ubar] + ears, "RearSight")
    # Stock-screw disc on the right side of the receiver tang, and the rear plate pins.
    screw = prism_yz("Screw", [(Py(328.0) + 10.0 * math.cos(2 * math.pi * i / 10), Pz(450.0) + 10.0 * math.sin(2 * math.pi * i / 10))
                               for i in range(10)], 18.0, 20.5, steel)
    # The levers on the frame's left side (safety and fire selector above the grip, the
    # magazine catch above the trigger), their pin ends on the right, and the frame's pins.
    from detail_kit import pin_x
    levers = []
    for name, px, pz, back in (("Safety", 452.0, 430.5, 11.0), ("Selector", 476.0, 430.5, 11.0), ("MagCatch", 531.0, 436.0, 16.0)):
        levers.append(pin_x(name + "Pivot", Py(px), Pz(pz), 3.3, -19.6, -17.0, steel, verts=10))
        levers.append(box(name + "Lever", -19.9, -18.4, Py(px - back), Py(px), Pz(pz + 2.0), Pz(pz - 2.0), steel))
        levers.append(pin_x(name + "End", Py(px), Pz(pz), 2.3, 17.0, 17.9, steel, verts=8))
    levers += [pin_x("FramePin%d" % i, Py(px), Pz(pz), 2.0, -17.7, 17.7, steel, verts=8) for i, (px, pz) in enumerate(((405.0, 430.0), (551.0, 428.0)))]
    receiver = join([upper, lower, sight, screw] + levers, "Receiver")

    # ---------------- barrel: r 12.4 for the first 80 mm, a cone down to r 9, then
    # straight to the muzzle, with the front sight ears and post on top.
    b1 = cyl("BarrelStub", 12.4, -4.0, 79.7, steel, verts=16)
    b2 = cone("BarrelCone", 12.4, 79.7, 9.0, 141.5, steel, verts=16)
    b3 = cyl("BarrelFront", 9.0, 141.5, MUZZLE_Y, steel, verts=16)
    front_ears = []
    for sx in (-1, 1):
        ear = prism_yz("Ear%d" % sx, poly([(953, 380), (958, 360), (962, 357), (967, 357), (971, 362), (974, 372), (974, 381)]),
                       sx * 5.6 - 1.0, sx * 5.6 + 1.0, steel)
        front_ears.append(ear)
    post = box("Post", -0.9, 0.9, Py(961.0), Py(969.0), Pz(380.0), Pz(360.0), steel)
    bore = disk("Bore", 4.9, MUZZLE_Y + 0.05, dark, verts=12)
    collar = cyl("FrontCollar", 10.3, Py(952.0), MUZZLE_Y - 0.4, steel, verts=16)       # the front sight's band
    barrel = join([b1, b2, b3, collar, post, bore] + front_ears, "Barrel")

    # ---------------- forend (wood), a shallow groove down each side.
    from detail_kit import round_prism, vertical
    fore = round_prism("Forend", poly([(673, 426), (674, 433), (678, 436), (921, 430), (926, 417), (926, 394), (679, 392)]),
                       -21.0, 21.0, wood, 10.0, 4.5, keep=lambda p, q: p[0] < Py(680.0) and q[0] < Py(680.0))
    for sx in (-1, 1):
        cut(fore, box("Groove%d" % sx, sx * 20.0, sx * 23.0, Py(722.0), Py(873.0), Pz(412.0), Pz(398.0), wood))
    swivel = ring_yz("SwivelRing", Py(871.0), Pz(438.0), 3.0, 5.5, -1.2, 1.2, steel, verts=12)
    swivel_base = box("SwivelBase", -5.0, 5.0, Py(863.0), Py(879.0), Pz(433.6), Pz(430.6), steel)
    forend = join([fore, swivel, swivel_base], "Forend")

    # ---------------- buttstock: the photo outline, a black butt plate, a sling loop.
    # Cleaned of the photo's jitter; its top runs flush along the receiver's underside from
    # the receiver's back end to the lower frame, so there's no gap under the receiver.
    stock_pts = poly([(28, 487), (39, 481), (224, 432), (236, 429), (250, 437), (262, 442), (270, 438), (277, 420.0),
                      (372, 420.0), (381, 428), (384, 438), (378, 450), (362, 460), (345, 476), (325, 486),
                      (282, 497), (235, 516), (133, 580), (75, 607), (51, 614), (40, 613), (32, 600), (32, 520), (28, 500)])
    # Rounded along the comb and the belly; square under the receiver, against the frame
    # and under the butt plate.
    under_rec, frame_y, butt_y = Pz(421.0), Py(371.0), Py(34.0)
    stock_body = round_prism("StockBody", stock_pts, -19.5, 19.5, wood, 11.0, 6.0,
                             keep=lambda p, q: (p[1] > under_rec and q[1] > under_rec) or (p[0] > frame_y and q[0] > frame_y)
                             or (p[0] < butt_y and q[0] < butt_y))
    plate = round_prism("ButtPlate", poly([(26, 482), (33, 482), (33, 617), (26, 617)]), -19.8, 19.8, black, 11.0, 6.0, keep=vertical)
    cross_bolt = pin_x("StockBolt", Py(300.0), Pz(456.0), 3.6, -20.3, 20.3, steel, verts=10)      # the M1A1's reinforcing bolt
    loop_base = box("LoopBase", -5.0, 5.0, Py(101.0), Py(117.0), Pz(592.5), Pz(589.0), steel)
    sling = ring_yz("SlingLoop", Py(109.0), Pz(594.0), 3.0, 5.5, -1.2, 1.2, steel, verts=12)
    stock = join([stock_body, plate, sling, cross_bolt, loop_base], "Stock")

    # ---------------- pistol grip: raked wood, the photo outline.
    # Smooth front and back edges (the photo's outline was lumpy); the top and front run a few
    # pixels up into the lower frame (which is wider) so the two meet with no seam.
    grip_pts = poly([(483, 444), (458, 444), (450, 448), (442, 451), (437, 465), (421, 482), (399, 512), (398, 537),
                     (404, 543), (437, 563), (444, 560), (452, 540), (466, 515), (482, 497), (502, 483), (499, 460)])
    grip_body = round_prism("GripBody", grip_pts, -16.5, 16.5, wood, 10.0, 5.0)
    grip = flat(join([grip_body], "Grip"))

    # ---------------- trigger guard (a round ring) and trigger.
    guard = ring_yz("GuardRing", Py(539.0), Pz(464.0), 14.5, 18.0, -2.2, 2.2, black, verts=20)
    guard_arm = box("GuardBridge", -4.0, 4.0, Py(521.0), Py(559.0), Pz(449.0), Pz(443.0), black)
    trigger_guard = join([guard, guard_arm], "TriggerGuard")
    trig = prism_yz("Trigger", poly([(514, 448), (523, 448), (531, 463), (534, 477), (529, 478), (520, 466)]), -3.0, 3.0, steel)
    pivot(trig, (0.0, Py(518.0), Pz(449.0)))

    # ---------------- bolt: modelled forward (the game rests it back and runs it forward
    # to fire), seen in the ejection port, with the cocking knob in the right slot.
    bolt_side = box("BoltSide", 15.5, 19.0, port_y0 + 2.0, port_y1 - 1.0, Pz(393.0), Pz(377.0), steel)   # down into the bolt body
    bolt_body = box("BoltBody", -16.0, 19.0, Py(663.0) - 45.0, Py(663.0) - 1.0, Pz(420.0), Pz(392.0), steel)
    knob_y = Py(535.0)
    knob_stem = box("KnobStem", 17.0, 22.5, knob_y - 3.5, knob_y + 3.5, Pz(397.0), Pz(391.0), steel)
    knob_pts = [(knob_y + 6.0 * math.cos(2 * math.pi * i / 10), Pz(394.0) + 6.0 * math.sin(2 * math.pi * i / 10)) for i in range(10)]
    knob = prism_yz("Knob", knob_pts, 22.0, 30.0, steel)
    bolt = join([bolt_side, bolt_body, knob_stem, knob], "Bolt")

    # ---------------- magazine (30 rounds, in the gun) and the 20-round one.
    mag_top_z = Pz(419.0)
    mag = magazine(steel, dark, 30)
    mag.location = (0.0, Py(560.0) * S, mag_top_z * S)
    mag20 = magazine(steel, dark, 20)
    mag20.name = "Mag20"
    mag20.location = (0.0, 1.0, 0.0)  # moved out of the scene before the export

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (22.0, (port_y0 + port_y1) / 2.0, Pz(384.0)))
    front_z, rear_z = Pz(360.0), peep_z
    empty("SightFront", (0.0, Py(965.0), front_z))
    empty("SightRear", (0.0, peep_y, rear_z))

    gf = P(480.0, 448.0)                       # the front strap of the grip, where it meets the lower frame
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(26.0)) / 25.4,
        "sight_front": [0.0, Py(965.0) * S, front_z * S],
        "sight_rear": [0.0, peep_y * S, rear_z * S],
        "sight_radius_mm": Py(965.0) - peep_y,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "rec_top_m": REC_TOP * S,
        "rec_front_y": REC_Y1 * S,
        "knob": [0.0, knob_y * S, Pz(394.0) * S],
        # The support hand wraps the straight forend (flat sides 42 mm apart).
        "handguard_y": [Py(921.0) * S, Py(679.0) * S],
        "rail_top_m": 0.023,
        "forend_center_z_m": ((Pz(392.0) + Pz(426.0)) / 2.0) * S,
        "grip_width_m": 0.033,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 40.0, "depth": 50.0},
        "selector": [0.0, Py(560.0) * S, Pz(447.0) * S],
        "trigger_face": [Py(531.0) * S, Pz(463.0) * S],
        "magazine_top": [0.0, (Py(560.0) + 22.0) * S, mag_top_z * S],
        "thumb_x_extra": 5.0,
    }
    return dims, mag, mag20, trig, bolt


if __name__ == "__main__":
    reset()
    dims, mag, mag20, trig, bolt = build()
    os.makedirs(ASSET_DIR, exist_ok=True)

    # The 20-round magazine is exported on its own, so keep it out of the gun file.
    mag20.hide_set(True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Thompson: {tris} tris")
    with open(os.path.join(ASSET_DIR, "thompson_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)

    def center(ob):
        lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
        hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
        for v in ob.data.vertices:
            for i in range(3):
                v.co[i] -= (lo[i] + hi[i]) / 2.0
        ob.location = (0.0, 0.0, 0.0)

    # 20-round magazine first (alone), then the gun, then the 30-round magazine alone.
    mag20.hide_set(False)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag20)
    center(mag20)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "thompson_mag20.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    bpy.data.objects.remove(mag20, do_unlink=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "thompson.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    center(mag)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "thompson_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote thompson.glb, thompson_mag.glb, thompson_mag20.glb", json.dumps(dims))
