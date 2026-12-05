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
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, smooth, sweep, tapered_prism  # noqa: E402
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


def axp(u, v, c=MAG_C0):
    """u mm down the grip axis, v mm toward the front, from c."""
    return (c[0] + D[0] * u + F[0] * v, c[1] + D[1] * u + F[1] * v)


def magazine(name, length, mats):
    steel, poly, dark = mats
    body = prism_yz(name + "Body", [axp(-1.0, -MAG_HD), axp(-1.0, MAG_HD), axp(length, MAG_HD), axp(length, -MAG_HD)],
                    -MAG_HW, MAG_HW, poly)
    bevel(body, 1.5, 1)
    lips = prism_yz(name + "Lips", [axp(-3.0, -MAG_HD + 6), axp(-3.0, MAG_HD - 4), axp(0.0, MAG_HD - 4), axp(0.0, -MAG_HD + 6)],
                    -MAG_HW + 2.5, MAG_HW - 2.5, steel)
    plate = prism_yz(name + "Plate", [axp(length, -MAG_HD - 1.5), axp(length, MAG_HD + 3.5), axp(length + 4.5, MAG_HD + 3.5),
                                      axp(length + 4.5, -MAG_HD - 1.5)], -MAG_HW - 1.2, MAG_HW + 1.2, poly)
    bevel(plate, 1.5, 1)
    return join([body, lips, plate], name)


def build():
    steel = material("GlockSlide", (0.035, 0.036, 0.04), rough=0.55, metal=0.5)      # nitrided black
    frame_mat = material("GlockFrame", (0.028, 0.028, 0.03), rough=0.85, metal=0.0)  # polymer
    barrel_mat = material("BarrelSteel", (0.1, 0.1, 0.105), rough=0.45, metal=0.7)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    white = material("SightWhite", (0.85, 0.85, 0.82), rough=0.6, metal=0.0)
    sight_mat = material("SightPolymer", (0.03, 0.03, 0.032), rough=0.7, metal=0.0)
    mag_poly = material("MagPolymer", (0.03, 0.03, 0.033), rough=0.8, metal=0.0)

    # ---------------- slide: the square block, port on the top right, the bore at the
    # front, nine serrations a side at the back, the optic cut (a cover plate in it).
    slide = box("SlideBody", -SLIDE_HW, SLIDE_HW, SLIDE_Y0, SLIDE_Y1, SLIDE_BOT, SLIDE_TOP, steel)
    bevel(slide, 2.2, 2)
    cut(slide, box("PortCut", -5.0, SLIDE_HW + 3.0, 4.0, 44.0, 1.5, SLIDE_TOP + 3.0, steel))
    cut(slide, box("MuzzleCut", -8.0, 8.0, 85.0, SLIDE_Y1 + 3.0, -8.0, 8.0, steel))
    for k in range(9):
        y = SLIDE_Y0 + 4.0 + k * 2.7
        for sx in (-1, 1):
            g = box("Serr%d%d" % (k, sx), sx * (SLIDE_HW - 0.7), sx * (SLIDE_HW + 2.0), y, y + 1.2, SLIDE_BOT + 4.0, SLIDE_TOP - 2.5, steel)
            cut(slide, g)
    mos_y0, mos_y1 = -54.0, -21.0
    cut(slide, box("MosCut", -10.4, 10.4, mos_y0 - 0.4, mos_y1 + 0.4, SLIDE_TOP - 2.2, SLIDE_TOP + 3.0, steel))
    mos_floor = box("MosFloor", -10.6, 10.6, mos_y0 - 0.6, mos_y1 + 0.6, SLIDE_TOP - 2.6, SLIDE_TOP - 2.1, dark)
    rear_plate = box("RearPlate", -9.0, 9.0, SLIDE_Y0 - 0.5, SLIDE_Y0 + 0.5, -13.0, 7.5, frame_mat)
    bevel(rear_plate, 1.0, 1)
    extractor = box("Extractor", SLIDE_HW - 0.3, SLIDE_HW + 0.5, -4.0, 12.0, -1.0, 3.5, steel)
    port_wall = box("PortWall", 7.6, 8.4, 4.0, 44.0, -4.0, 2.0, dark)
    # Rear sight: a polymer block on a dovetail, the U notch with its white outline.
    rs = box("RearSightBlock", -7.5, 7.5, REAR_Y - 3.0, REAR_Y + 3.0, SLIDE_TOP - 0.5, SLIDE_TOP + 6.5, sight_mat)
    bevel(rs, 0.8, 1)
    cut(rs, box("Notch", -NOTCH_HW, NOTCH_HW, REAR_Y - 6.0, REAR_Y + 6.0, SIGHT_Z, SLIDE_TOP + 10.0, sight_mat))
    rs_base = box("RearSightBase", -8.5, 8.5, REAR_Y - 4.5, REAR_Y + 4.5, SLIDE_TOP - 0.5, SLIDE_TOP + 1.2, sight_mat)
    face = REAR_Y - 3.05
    outline = [box("OutL", -NOTCH_HW - 1.0, -NOTCH_HW - 0.2, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SLIDE_TOP + 6.0, white),
               box("OutR", NOTCH_HW + 0.2, NOTCH_HW + 1.0, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SLIDE_TOP + 6.0, white),
               box("OutB", -NOTCH_HW - 1.0, NOTCH_HW + 1.0, face - 0.12, face + 0.2, SIGHT_Z - 0.8, SIGHT_Z - 0.2, white)]
    # Front sight: a polymer post with a white dot facing you.
    post = box("FrontPost", -NOTCH_HW, NOTCH_HW, FRONT_Y - 3.5, FRONT_Y + 3.5, SLIDE_TOP - 0.5, SIGHT_Z, sight_mat)
    bevel(post, 0.4, 1)
    dot = cyl("FrontDot", 0.95, FRONT_Y - 3.62, FRONT_Y - 3.4, white, z=SIGHT_Z - 1.9, verts=12)
    slide = join([slide, mos_floor, rear_plate, extractor, port_wall, rs, rs_base, post, dot] + outline, "Slide")
    smooth(slide, 35.0)

    # The cover plate in the optic cut (an adapter plate and a dot go there instead).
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

    # ---------------- frame: the band under the slide, the dust cover with the rail, the
    # square trigger guard, the grip (square to its axis at the bottom), the beavertail.
    band = box("Band", -13.5, 13.5, -62.0, 22.0, -29.0, SLIDE_BOT + 2.0, frame_mat)
    dust = box("DustCover", -12.0, 12.0, 20.0, 87.0, -29.5, SLIDE_BOT + 2.0, frame_mat)
    bevel(dust, 2.0, 1)
    for sx in (-1, 1):
        cut(dust, box("RailGroove%d" % sx, sx * 10.2, sx * 13.0, 38.0, 88.0, -27.6, -25.6, frame_mat))
    cut(dust, box("RailSlot", -13.0, 13.0, 66.0, 70.0, -31.0, -27.8, frame_mat))
    guard = sweep("Guard", [(46.0, -27.0), (46.8, -45.5), (44.5, -50.5), (36.0, -52.0), (8.0, -51.6), (-6.0, -49.5), (-11.5, -45.0)],
                  11.5, 7.0, frame_mat)
    zb = FRONT_BOT_Z + GRIP_DEPTH * math.sin(GRIP_A)
    back_bot = (front_y(FRONT_BOT_Z) - GRIP_DEPTH * math.cos(GRIP_A), zb)

    def back_y(z):
        return back_bot[0] + (z - back_bot[1]) * math.tan(GRIP_A)
    front = []
    for z, off in ((-44.0, 0.0), (-50.0, -1.0), (-57.0, 1.0), (-65.0, -1.0), (-73.0, 1.0), (-81.0, -0.8), (-90.0, 0.0), (FRONT_BOT_Z, 0.0)):
        front.append((front_y(z) + off, z))
    grip_pts = [(-8.0, -17.0), (-8.0, -29.0), (-10.0, -38.0)] + front
    grip_pts += [(front_y(FRONT_BOT_Z) - 1.5, FRONT_BOT_Z - 0.6), (back_bot[0] + 1.0, back_bot[1] - 0.6), (back_y(-40.0), -40.0),
                 (back_y(-25.0), -25.0), (back_y(-17.0) + 2.0, -17.0)]
    grip = tapered_prism("Grip", grip_pts, lambda y: GRIP_HW, frame_mat)
    bevel(grip, 4.0, 2)
    well = prism_yz("WellMouth", [axp(MAG10_L - 2.0, -MAG_HD - 1.0), axp(MAG10_L - 2.0, MAG_HD + 1.0), axp(MAG10_L + 0.3, MAG_HD + 1.0),
                                  axp(MAG10_L + 0.3, -MAG_HD - 1.0)], -MAG_HW - 1.0, MAG_HW + 1.0, dark)
    by = back_y(-17.0)
    tail = prism_yz("Beavertail", [(by + 4.0, -16.0), (by + 4.0, -26.0), (by - 4.0, -27.0), (-74.0, -23.5), (-80.5, -20.0), (-81.2, -17.0),
                                    (-79.0, -15.6)], -12.0, 12.0, frame_mat)
    bevel(tail, 2.5, 2)
    stop = box("SlideStop", -14.6, -13.4, -14.0, 6.0, -21.5, -18.5, steel)
    release = box("MagRelease", -16.9, -15.2, -16.5, -8.5, -44.0, -37.0, frame_mat)
    takedown = [box("Takedown%d" % sx, sx * 13.4, sx * 14.3, 11.0, 17.5, -23.5, -19.5, steel) for sx in (-1, 1)]
    pin = [cyl("Pin%d" % sx, 1.5, 0.0, 0.4, steel, verts=8) for sx in (-1, 1)]
    for sx, p_ in zip((-1, 1), pin):
        p_.rotation_euler = (0.0, 0.0, -sx * math.pi / 2)
        p_.location = (sx * GRIP_HW * 0.86 * S, -2.0 * S, -26.0 * S)
    frame = join([band, dust, guard, grip, well, tail, stop, release] + takedown + pin, "Frame")
    smooth(frame, 35.0)

    # ---------------- trigger: the curved blade with the safety lever in it.
    trig = sweep("TriggerBlade", [(8.0, -21.0), (6.6, -28.0), (5.4, -34.0), (5.8, -40.0), (8.5, -44.8)], 5.4, 3.2, frame_mat)
    safety = box("TrigSafety", -0.8, 0.8, 3.6, 5.4, -37.5, -29.0, frame_mat)
    trigger = join([trig, safety], "Trigger")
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
