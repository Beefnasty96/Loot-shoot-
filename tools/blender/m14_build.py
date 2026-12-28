"""Builds the M14 (7.62x51mm NATO) traced from the user's side photo (the rifle's right side).

Walnut stock with its steel butt plate and sling loop, the long walnut handguard with the
op-rod channel, the black receiver with the ejection port, the aperture rear sight on its
elevation knob, the gas cylinder under the barrel, the barrel with its flash suppressor and
the front sight, the trigger guard and the 20-round box magazine.

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis, the breech face
at Y = 0. Run: python3 -I tools/blender/m14_build.py <dir>
Writes <dir>/m14.glb, m14_mag.glb (20 rounds), m14_mag10.glb and m14_dims.json.

Game nodes: Receiver (rear sight and front block), Barrel (gas cylinder, flash suppressor,
front sight), Bolt (seen in the ejection port, with the op-rod handle), Forend, Stock,
TriggerGuard, Trigger, Magazine. Markers: Muzzle, EjectionPort, SightFront, SightRear.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, disk, from_data, join, material, prism_yz, reset  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
from thompson_build import flat, ring_yz  # noqa: E402
from m1911_build import cut as cut_mat  # noqa: E402   (the cut faces take the cutter's material)
from detail_kit import pin_x, round_prism, vertical  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
K = 2.12                      # mm per photo pixel (butt plate to flash suppressor = 44.3 in)
X0, Z0 = 296.0, 192.0         # the breech face and the bore row in the photo
BOLT_TRAVEL = 75.0


def P(x, y):
    """Photo pixel -> (forward mm, up mm)."""
    return ((x - X0) * K, (Z0 - y) * K)


def Py(x):
    return (x - X0) * K


def Pz(y):
    return (Z0 - y) * K


def poly(pts):
    return [P(x, y) for x, y in pts]


def circle_pts(cy, cz, r, n=12):
    return [(cy + r * math.cos(2 * math.pi * i / n), cz + r * math.sin(2 * math.pi * i / n)) for i in range(n)]


def magazine(mat, plate_mat, length):
    """A box magazine, 80 mm front to back, 22 mm thick, a raised rib down each side,
    its top at z = 0 and `length` mm tall."""
    y0, y1 = Py(226.0), Py(264.0)
    body = box("MagBody", -11.0, 11.0, y0, y1, -length, 0.0, mat)
    bevel(body, 1.2, 1)
    ym = (y0 + y1) / 2.0
    ribs = [box("Rib%d" % sx, sx * 10.9, sx * 11.8, ym - 1.5, ym + 1.5, -length + 6.0, -4.0, mat) for sx in (-1, 1)]
    ribs += [box("RibF%d" % sx, sx * 10.9, sx * 11.6, y0 + 6.0, y0 + 8.5, -length + 6.0, -4.0, mat) for sx in (-1, 1)]
    plate = box("MagPlate", -11.8, 11.8, y0 - 1.5, y1 + 1.5, -length - 3.0, -length + 1.0, plate_mat)
    bevel(plate, 1.0, 1)
    lips = box("MagLips", -8.5, 8.5, y0 + 6.0, y1 - 6.0, -1.0, 2.5, plate_mat)
    return flat(join([body, plate, lips] + ribs, "Magazine"))


def build():
    wood = material("M14Walnut", (0.33, 0.15, 0.06), rough=0.55, metal=0.0)
    steel = material("M14Parkerized", (0.06, 0.062, 0.066), rough=0.5, metal=0.5)
    bright = material("M14Steel", (0.12, 0.12, 0.125), rough=0.4, metal=0.65)
    dark = material("M14Dark", (0.012, 0.012, 0.013), rough=0.7, metal=0.3)

    # ---------------- receiver: a steel block set in the wood, the ejection port on the
    # right, the tall block at its front, the aperture rear sight on its back.
    REC_Y0, REC_Y1 = Py(178.0), Py(274.0)
    REC_TOP, REC_BOT = Pz(184.0), Pz(198.0)
    upper = box("Upper", -16.0, 16.0, REC_Y0, REC_Y1, REC_BOT, REC_TOP, steel)
    bevel(upper, 1.6, 1)
    port_y0, port_y1 = Py(192.0), Py(248.0)
    cut(upper, box("PortCut", 9.0, 25.0, port_y0, port_y1, Pz(190.0), REC_TOP + 2.0, steel))
    front_block = box("FrontBlock", -14.0, 14.0, Py(248.0), Py(274.0), Pz(186.0), Pz(181.0), steel)
    bevel(front_block, 1.4, 1)
    rear_y0, rear_y1 = Py(196.0), Py(232.0)
    sight_base = box("SightBase", -7.5, 7.5, rear_y0, rear_y1, REC_TOP - 1.0, Pz(180.0), steel)
    bevel(sight_base, 1.4, 1)
    # The aperture (as in the reference): a plate with a round hole between two thin
    # ears, a big knob on each side of the base.
    peep_z = Pz(176.5)
    plate = box("PeepPlate", -6.6, 6.6, rear_y0 + 3.0, rear_y0 + 7.0, REC_TOP - 1.0, 40.0, steel)
    cut(plate, cyl("PeepHole", 3.9, rear_y0, rear_y0 + 12.0, steel, z=peep_z, verts=12))
    ears = [box("SightEar%d" % sx, sx * 8.0 - 1.1, sx * 8.0 + 1.1, rear_y0 + 1.0, rear_y0 + 9.0, REC_TOP - 1.0, 40.0, steel)
            for sx in (-1, 1)]
    knob_y = rear_y0 + 17.0
    # On the base's sides (the right one sits over the ejection port, so it can't hang off the receiver).
    knobs = [prism_yz("SightKnob%d" % sx, circle_pts(knob_y, 22.0, 5.6, 14), min(sx * 7.0, sx * 14.0), max(sx * 7.0, sx * 14.0), bright)
             for sx in (-1, 1)]
    sight_base = join([sight_base, plate] + ears + knobs, "SightBase")
    # The stripper clip guide between the rear sight and the front block (two short rails,
    # well under the sight line), and the bolt stop on the left wall.
    guide = [box("ClipGuide%d" % sx, min(sx * 4.6, sx * 8.4), max(sx * 4.6, sx * 8.4), Py(234.0), Py(246.0), REC_TOP - 1.0, REC_TOP + 3.4, steel)
             for sx in (-1, 1)]
    bolt_stop = box("BoltStop", -17.6, -15.5, Py(236.0), Py(252.0), 5.0, 12.5, steel)
    bevel(bolt_stop, 0.6, 1)
    receiver = join([upper, front_block, sight_base, bolt_stop] + guide, "Receiver")

    # ---------------- barrel: a 16 mm tube from the receiver to the muzzle, the gas
    # collar and cylinder under it, the front sight and the flash suppressor at the end.
    MUZZLE_Y = Py(559.0)
    barrel = cyl("BarrelTube", 8.0, -4.0, MUZZLE_Y - 36.0, steel, verts=14)
    collar = cyl("GasCollar", 10.0, Py(429.0), Py(446.0), steel, verts=14)
    gas = cyl("GasCylinder", 8.0, Py(432.0), Py(466.0), steel, z=-15.0, verts=12)
    gas_end = cyl("GasPlug", 6.0, Py(466.0), Py(472.0), bright, z=-15.0, verts=10)
    base = cyl("FrontBase", 11.0, Py(509.0), Py(522.0), steel, verts=14)
    hider = cyl("FlashSuppressor", 8.6, Py(522.0), MUZZLE_Y, steel, verts=14)
    ears = [box("FrontEar%d" % sx, sx * 5.0 - 1.0, sx * 5.0 + 1.0, Py(511.0), Py(520.0), Pz(190.0), Pz(177.0), steel) for sx in (-1, 1)]
    post = box("Post", -0.9, 0.9, Py(513.0), Py(519.0), Pz(188.5), Pz(177.0), bright)   # down into the base
    bore = disk("Bore", 4.6, MUZZLE_Y + 0.05, dark, verts=12)
    # The flash suppressor's five slots (solid underneath), the bayonet lug under it and
    # the spindle valve through the gas cylinder.
    for ang in (90.0, 30.0, 150.0, -30.0, 210.0):
        slot = box("Slot", -1.3, 1.3, Py(530.0), Py(555.5), 4.4, 12.0, dark)
        slot.rotation_euler = (0.0, math.radians(ang - 90.0), 0.0)
        hider.data.materials.append(dark) if dark.name not in hider.data.materials else None
        cut_mat(hider, slot)
    lug = box("BayonetLug", -3.0, 3.0, Py(523.0), Py(533.0), -12.6, -7.6, steel)
    bevel(lug, 0.6, 1)
    valve = pin_x("SpindleValve", Py(439.0), -15.0, 2.6, -10.6, 10.6, bright, verts=8)
    barrel_node = join([barrel, collar, gas, gas_end, base, hider, post, bore, lug, valve] + ears, "Barrel")

    # ---------------- walnut forend (a tall handguard), the op-rod channel on the right.
    # It starts against the receiver's front (no gap) and is the stock's width (a hair over,
    # so the faces don't fight), tapering a little toward the front band; a groove along
    # each side marks the handguard on top of the stock.
    fore = round_prism("Forend", poly([(273.6, 181), (428, 180), (430, 203.5), (290, 207), (273.6, 208)]), -19.3, 19.3, wood,
                       10.0, 5.0, keep=vertical)
    for sx in (-1, 1):
        cut(fore, box("HandguardLine%d" % sx, sx * 18.7, sx * 21.0, Py(286.0), Py(426.0), Pz(190.6), Pz(189.8), wood))
    cut(fore, box("RodChannel", 15.0, 25.0, Py(276.0), Py(336.0), Pz(190.0), Pz(184.0), wood))
    rod = cyl("OpRod", 3.5, Py(278.0), Py(334.0), bright, x=13.0, z=Pz(187.5), verts=10)
    swivel = ring_yz("SwivelRing", Py(382.0), Pz(204.5) - 4.5, 3.0, 5.5, -1.2, 1.2, bright, verts=12)   # hung from the forend's underside
    # The front band round the handguard and the stock's ferrule.
    band = round_prism("FrontBand", poly([(426.6, 179.4), (431.2, 179.4), (431.6, 204.2), (426.6, 204.5)]), -20.0, 20.0, steel,
                       10.0, 5.0, keep=vertical)
    forend = join([fore, rod, swivel, band], "Forend")

    # ---------------- stock: the photo outline, a steel butt plate, a sling loop.
    stock_pts = poly([(31, 203), (36, 199.5), (140, 199.5), (147, 201), (160, 196), (172, 192), (180, 191.5), (279, 191.5),
                      (279, 208), (264, 213), (182, 214), (172, 217), (160, 224), (154, 230), (146, 234), (136, 232), (112, 237),
                      (88, 246), (80, 255), (33, 256), (29, 250), (28, 215)])
    # Rounded along the top and bottom (the butt end and the front stay square).
    butt_y, front_y = Py(34.0), Py(278.0)
    stock_body = round_prism("StockBody", stock_pts, -19.0, 19.0, wood, 11.0, 6.0,
                             keep=lambda p, q: (p[0] < butt_y and q[0] < butt_y) or (p[0] > front_y and q[0] > front_y))
    plate = round_prism("ButtPlate", poly([(27.5, 201), (31.5, 201), (33.5, 257), (29.5, 257)]), -19.4, 19.4, steel,
                        11.0, 6.0, keep=vertical)
    sling = ring_yz("SlingLoop", Py(70.0), Pz(257.5), 3.0, 5.5, -1.2, 1.2, bright, verts=12)
    stock = join([stock_body, plate, sling], "Stock")

    # ---------------- trigger guard (a bow in the photo's outline) and the trigger.
    guard = ring_yz("GuardRing", Py(193.0), Pz(221.0), 9.5, 14.0, -2.0, 2.0, steel, verts=20)
    guard_arm = box("GuardBridge", -3.5, 3.5, Py(181.0), Py(207.0), Pz(213.0), Pz(209.0), steel)
    # The safety (a tab through the front of the guard) and the magazine catch behind the magazine.
    safety = box("Safety", -1.6, 1.6, Py(196.2), Py(198.6), Pz(224.5), Pz(214.0), steel)
    catch = prism_yz("MagCatch", poly([(215, 210), (224.6, 210), (224.6, 217), (222.2, 220.5), (218.6, 220.5)]), -4.0, 4.0, steel)
    trigger_guard = join([guard, guard_arm, safety, catch], "TriggerGuard")
    trig = prism_yz("Trigger", poly([(188, 212), (192, 212), (195, 221), (193, 225), (190, 225), (187, 218)]), -3.0, 3.0, bright)
    pivot(trig, (0.0, Py(190.0), Pz(212.0)))

    # ---------------- bolt: forward in the port (the game runs it back on each shot),
    # with the op-rod handle sticking out of the right side.
    bolt_body = box("BoltBody", -10.0, 13.0, port_y0 + 4.0, port_y0 + 44.0, Pz(190.0), Pz(185.0), bright)
    handle_stem = box("HandleStem", 11.0, 18.0, Py(204.0), Py(212.0), Pz(197.0), Pz(187.0), bright)
    handle_knob = prism_yz("HandleKnob", circle_pts(Py(208.0), Pz(194.0), 5.0, 10), 17.5, 25.0, bright)
    bolt = join([bolt_body, handle_stem, handle_knob], "Bolt")

    # ---------------- magazines: 20 rounds in the gun, and a 10-round one on its own.
    mag_top_z = Pz(212.0) + 10.0
    mag = magazine(steel, dark, (260.0 - 212.0) * K + 10.0)
    mag.location = (0.0, 0.0, mag_top_z * S)
    mag10 = magazine(steel, dark, 62.0)
    mag10.name = "Mag10"

    empty("Muzzle", (0.0, MUZZLE_Y, 0.0))
    empty("EjectionPort", (24.0, (port_y0 + port_y1) / 2.0, Pz(187.0)))
    front_z = Pz(177.0)
    peep_y = rear_y0 + 5.0
    empty("SightFront", (0.0, Py(516.0), front_z))
    empty("SightRear", (0.0, peep_y, peep_z))

    gf = P(182.0, 214.0)                       # the front of the wrist, where it meets the trigger guard
    dims = {
        "barrel_in": MUZZLE_Y / 25.4,
        "overall_length_in": (MUZZLE_Y - Py(28.0)) / 25.4,
        "sight_front": [0.0, Py(516.0) * S, front_z * S],
        "sight_rear": [0.0, peep_y * S, peep_z * S],
        "sight_radius_mm": Py(516.0) - peep_y,
        "bolt_travel_m": BOLT_TRAVEL * S,
        "muzzle_y": MUZZLE_Y * S,
        "rec_top_m": REC_TOP * S,
        "rec_front_y": REC_Y1 * S,
        "knob": [0.0, Py(208.0) * S, Pz(194.0) * S],
        # The support hand wraps the tall walnut handguard (flat sides 42 mm apart).
        "handguard_y": [Py(428.0) * S, Py(290.0) * S],
        "rail_top_m": 0.026,
        "forend_center_z_m": ((Pz(180.0) + Pz(206.5)) / 2.0) * S,
        "grip_width_m": 0.034,
        "arms_grip": {"front_top": [gf[0], gf[1]], "angle": 30.0, "depth": 45.0},
        "selector": [0.0, Py(200.0) * S, Pz(205.0) * S],
        "trigger_face": [Py(193.0) * S, Pz(221.0) * S],
        "magazine_top": [0.0, (Py(226.0) + Py(264.0)) / 2.0 * S, mag_top_z * S],
        "thumb_x_extra": 5.0,
    }
    return dims, mag, mag10


def center(ob):
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    for v in ob.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    ob.location = (0.0, 0.0, 0.0)


if __name__ == "__main__":
    reset()
    dims, mag, mag10 = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"M14: {tris} tris")
    with open(os.path.join(ASSET_DIR, "m14_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)

    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag10)
    center(mag10)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m14_mag10.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    bpy.data.objects.remove(mag10, do_unlink=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m14.glb"), export_format="GLB", export_apply=True, export_yup=True)
    for ob in bpy.context.scene.objects:
        ob.select_set(ob == mag)
    center(mag)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m14_mag.glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    print("wrote m14.glb, m14_mag.glb, m14_mag10.glb", json.dumps(dims))
