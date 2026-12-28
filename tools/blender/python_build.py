"""Builds the Colt Python (2020, 6 in, stainless) in .357 Magnum: the vent-rib barrel
with its full-length underlug, the frame with the cylinder window and the narrow top
strap, the fluted six-shot cylinder on its crane (it swings out to the left), a round in
every chamber, the hammer (down), the trigger and guard, checkered walnut grips with a
plain gold medallion, the black adjustable rear sight and the front ramp with its orange
insert. Also a speedloader (six rounds round a knob) for its inventory item.

Usage:  python3 python_build.py <asset_dir>
Writes <asset_dir>/python.glb, speedloader_357.glb and python_dims.json.

Its side outlines are traced from the user's reference photo (python_trace.py, made by
python_trace_photo.py): 220 px of gun = 11.5 in (292 mm), so 1.327 mm a photo pixel.
Colt's figures: 6 in barrel, 11.5 in overall, about 48 oz, a 1.55 in cylinder.

Same space as the other builders: mm -> m, +Y = muzzle, +Z = up, +X = right, the back of
the cylinder (the case heads) at Y = 0, bore at Z = 0; exported Y-up so Godot sees -Z
forward. The photo shows the left side (muzzle right).

Game nodes: Frame, Barrel (with the Muzzle and the sights' markers), Crane (pivot on its
hinge, below and left of the cylinder) holding Cylinder (pivot on its axis) with Case0-5,
Hammer (pivot on its pin), Trigger, EjectionPort (where the empties fall from).
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, material, prism_yz, reset, smooth  # noqa: E402
from m1911_build import prism_xz, uv_box  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402
import python_trace as T  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")

MMP = 292.0 / 220.0              # mm per photo pixel
X_BREECH, Y_BORE = 75.8, 74.0     # the cylinder's back face and the bore, photo pixels


def P(xb, yb):
    """A point on the 6x photo -> (y, z) mm."""
    return ((xb / 6.0 - X_BREECH) * MMP, (Y_BORE - yb / 6.0) * MMP)


def Ps(pts):
    out = [P(x, y) for x, y in pts]
    if sum(a[0] * b[1] - b[0] * a[1] for a, b in zip(out, out[1:] + out[:1])) < 0:
        out.reverse()
    return out


MUZZLE_Y = P(1332, 0)[0]
CYL_L = 45.0
CYL_R = 19.7                     # 1.55 in cylinder
CYL_Z = -12.7                    # its axis: the top chamber lines up with the bore
CHAMBER_R = 4.65
CRANE_HINGE = (-8.0, -35.0)      # (x, z): the crane swings out to the left about this
SIGHT_Z = 21.2                   # the sight line: the rear notch's top, level with the front blade's top
RS_BASE = 10.8                   # the rear sight block's base (it's ~10 mm tall, as wide as the frame)
NOTCH_D = 2.6                    # the notch's depth (its floor at SIGHT_Z - NOTCH_D)
FRONT_Y, REAR_Y = 184.0, -6.5
NOTCH_HW = 1.85
HAMMER_PIN = P(395, 520)
RIB_TOP = P(0, 378)[1]


def checker_wood():
    """Walnut with checkering: the M9's diamond pyramids as a normal map, over brown."""
    import numpy as np
    W = 128
    t = (np.arange(W) + 0.5) / W * 8.0
    U, V = np.meshgrid(t, t)
    a, b = (U + V) / 1.4142 / 1.2, (U - V) / 1.4142 / 1.2
    tri = lambda x: 1.0 - 2.0 * np.abs(x - np.floor(x) - 0.5)
    h = np.minimum(tri(a), tri(b))
    du = (np.roll(h, -1, axis=1) - np.roll(h, 1, axis=1)) * W / 16.0
    dv = (np.roll(h, -1, axis=0) - np.roll(h, 1, axis=0)) * W / 16.0
    n = np.dstack([-du * 0.3, -dv * 0.3, np.ones_like(h)])
    n /= np.linalg.norm(n, axis=2, keepdims=True)
    img = bpy.data.images.new("PyChecker", W, W, alpha=True)
    img.colorspace_settings.name = "Non-Color"
    img.pixels.foreach_set(np.dstack([(n + 1.0) * 0.5, np.ones_like(h)]).astype(np.float32).ravel())
    img.file_format = "PNG"
    img.pack()
    m = material("PyWalnut", (0.22, 0.09, 0.04), rough=0.55, metal=0.0)
    nodes, links = m.node_tree.nodes, m.node_tree.links
    bsdf = next(nd for nd in nodes if nd.type == "BSDF_PRINCIPLED")
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = img
    nm = nodes.new("ShaderNodeNormalMap")
    links.new(tn.outputs["Color"], nm.inputs["Color"])
    links.new(nm.outputs["Normal"], bsdf.inputs["Normal"])
    return m


def cyl_x(name, r, x0, x1, y, z, mat, verts=16):
    """A disc/cylinder along X (pins, screws, medallions)."""
    c = cyl(name, r, 0.0, x1 - x0, mat, verts=verts)
    c.rotation_euler = (0.0, 0.0, -math.pi / 2)
    c.location = (x0 * S, y * S, z * S)
    return c


def at_angle(a, r):
    """(x, z) on the cylinder's face at angle a (0 = top, clockwise seen from behind), radius r."""
    return (r * math.sin(a), CYL_Z + r * math.cos(a))


def rounds(name, mats, y0=0.0, centre=(0.0, CYL_Z), length=33.0, nose=True):
    """Six .357 rounds in a ring (chambers, or a speedloader): rim, case, bullet nose."""
    brass, lead = mats
    out = []
    for k in range(6):
        a = k * math.pi / 3.0
        x, z = centre[0] + 12.7 * math.sin(a), centre[1] + 12.7 * math.cos(a)
        rim = cyl("%sRim%d" % (name, k), 5.3, y0 - 0.6, y0 + 0.7, brass, z=z, x=x, verts=12)
        case = cyl("%sBody%d" % (name, k), 4.45, y0 + 0.7, y0 + length, brass, z=z, x=x, verts=12)
        primer = cyl("%sPrimer%d" % (name, k), 2.0, y0 - 0.75, y0 - 0.5, lead, z=z, x=x, verts=8)
        parts = [rim, case, primer]
        if nose:
            parts.append(cyl("%sNose%d" % (name, k), 4.4, y0 + length, y0 + length + 8.0, lead, z=z, x=x, verts=12))
        out.append(join(parts, "%s%d" % (name, k)))
    return out


def build():
    steel = material("PyStainless", (0.7, 0.71, 0.73), rough=0.32, metal=0.12)      # as the 1911's (metal reads dark without reflections)
    bright = material("PyPolished", (0.8, 0.81, 0.83), rough=0.2, metal=0.18)
    dark = material("Inside", (0.03, 0.03, 0.035), rough=0.6, metal=0.3)
    black = material("SightBlack", (0.025, 0.025, 0.028), rough=0.6, metal=0.2)
    shade = material("PyShieldShade", (0.36, 0.37, 0.39), rough=0.45, metal=0.12)   # the recoil shield's face sits in shadow
    orange = material("SightOrange", (1.0, 0.3, 0.04), rough=0.4, metal=0.0)
    gold = material("PyMedal", (0.78, 0.62, 0.28), rough=0.3, metal=0.9)
    brass = material("Brass", (0.75, 0.55, 0.22), rough=0.35, metal=0.9)
    lead = material("Lead", (0.42, 0.4, 0.38), rough=0.5, metal=0.5)
    wood = checker_wood()

    # ---------------- frame: the traced side, extruded; narrow at the top strap and the
    # back, the window for the cylinder cut through, a slot for the hammer.
    frame = prism_yz("FrameSide", Ps(T.FRAME), -18.5, 18.5, steel)
    for sx in (-1, 1):
        cut(frame, box("StrapSide%d" % sx, *((9.5, 30.0) if sx > 0 else (-30.0, -9.5)), -40.0, 80.0, 6.0, 40.0, steel))
        cut(frame, box("RearSide%d" % sx, *((11.0, 30.0) if sx > 0 else (-30.0, -11.0)), -80.0, -13.0, -60.0, 40.0, steel))
    cut(frame, box("Window", -30.0, 30.0, -0.6, CYL_L + 0.8, CYL_Z - CYL_R - 0.6, CYL_Z + CYL_R + 0.6, steel))
    # Under the cylinder the real frame is a slim rail (~7/8 in across), not the gun's full width:
    # narrow it, trim its bottom to where the guard meets it, and chamfer the lower edges.
    low = CYL_Z - CYL_R - 1.0
    for sx in (-1, 1):
        cut(frame, box("UnderSide%d" % sx, *((11.0, 30.0) if sx > 0 else (-30.0, -11.0)), -14.0, 64.0, -70.0, low, steel))
        cut(frame, prism_xz("UnderChamfer%d" % sx, [(sx * 6.5, -60.0), (sx * 20.0, -60.0), (sx * 20.0, -39.0)], -14.0, 64.0, steel))
    # Ahead of the cylinder the frame only has to hold the barrel shank: ~15/16 in across,
    # its top corners chamfered down into the narrow strap.
    for sx in (-1, 1):
        cut(frame, box("FrontSide%d" % sx, *((12.0, 30.0) if sx > 0 else (-30.0, -12.0)), CYL_L + 0.8, 70.0, -70.0, 40.0, steel))
        cut(frame, prism_xz("FrontChamfer%d" % sx, [(sx * 9.5, 6.0), (sx * 20.0, 6.0), (sx * 20.0, -4.0)], CYL_L + 0.8, 70.0, steel))
    # The recoil shield (the frame just behind the cylinder) follows the cylinder round:
    # outside a circle a little bigger than the cylinder it's cut away, leaving the top
    # strap above and the slim rail below. (A full-width block here framed the cylinder
    # as a square in the sight picture.)
    shield_r = CYL_R - 2.2          # a little under the cylinder, so its rim shows round it
    for sx in (-1, 1):
        a0 = math.asin(9.5 / shield_r)
        a1 = math.pi - math.asin(11.0 / shield_r)
        arc = [(sx * shield_r * math.sin(a0 + (a1 - a0) * i / 14.0), CYL_Z + shield_r * math.cos(a0 + (a1 - a0) * i / 14.0)) for i in range(15)]
        pts = [(sx * 9.5, 40.0)] + arc + [(sx * 11.0, -70.0), (sx * 30.0, -70.0), (sx * 30.0, 40.0)]
        if sx < 0:
            pts.reverse()     # keep it counter-clockwise in (x, z), as box() is
        cut(frame, prism_xz("ShieldRound%d" % sx, pts, -14.0, -0.5, steel))
    shield_face = cyl("ShieldFace", shield_r - 0.3, -14.15, -14.0, shade, z=CYL_Z, verts=30)
    # The traced side carries the rear sight's outline in steel; the black sight replaces it.
    cut(frame, box("SightSeat", -30.0, 30.0, -20.0, REAR_Y + 4.5, RS_BASE, 40.0, steel))
    cut(frame, box("UnderTrim", -30.0, 30.0, -3.0, 58.0, -70.0, -44.6, steel))
    cut(frame, box("HammerSlot", -3.8, 3.8, -40.0, -8.0, -30.0, 30.0, steel))
    cut(frame, cyl("Firing", 1.5, -2.0, 0.5, steel, verts=10))
    bevel(frame, 1.2, 1)
    gripframe = prism_yz("GripFrame", Ps(T.GRIPFRAME), -9.5, 9.5, steel)
    bevel(gripframe, 1.5, 1)
    guard = prism_yz("Guard", Ps(T.GUARD), -4.2, 4.2, steel)
    cut(guard, prism_yz("Opening", Ps(T.OPENING), -6.0, 6.0, steel))
    bevel(guard, 1.0, 1)
    from detail_kit import round_prism
    grips = round_prism("Grips", Ps(T.WOOD), -14.5, 14.5, wood, 8.0, 4.5)   # ~1.15 in across, like the real walnut, edges rounded
    # The grips taper in toward the top (they meet the frame at its width), so they
    # don't stick out either side of the frame in the sight picture.
    for sx in (-1, 1):
        cut(grips, prism_xz("GripTaper%d" % sx, [(sx * 15.0, -50.0), (sx * 30.0, -50.0), (sx * 30.0, 10.0), (sx * 11.0, 10.0), (sx * 11.0, -24.0)],
                            -140.0, 20.0, wood))
    uv_box(grips, 8.0)
    medal_y, medal_z = P(255, 645)
    screw_y, screw_z = P(180, 770)
    trims = []
    for sx in (-1, 1):
        x0 = 14.1 if sx > 0 else -14.8
        trims.append(cyl_x("Medal%d" % sx, 6.5, x0, x0 + 0.7, medal_y, medal_z, gold))
        trims.append(cyl_x("GripScrew%d" % sx, 2.3, x0, x0 + 0.7, screw_y, screw_z, steel, verts=10))
    # The cylinder latch (left, behind the window) and the frame's pins.
    # The cylinder latch: seen from behind it's a round knob on the left of the shield.
    latch = cyl("Latch", 3.6, -13.0, -1.5, bright, z=-14.0, x=-17.2, verts=16)
    bevel(latch, 1.4, 2)
    pins = [cyl_x("HammerPin%d" % sx, 1.8, (10.8 if sx > 0 else -11.2), (11.2 if sx > 0 else -10.8), HAMMER_PIN[0], HAMMER_PIN[1], steel, verts=10)
            for sx in (-1, 1)]
    tp = P(490, 668)
    for sx in (-1, 1):
        pins.append(cyl_x("TrigPin%d" % sx, 1.5, (10.8 if sx > 0 else -11.2), (11.2 if sx > 0 else -10.8), tp[0], -41.0, steel, verts=10))   # in the frame, above its trimmed bottom
    # The rear sight: a black adjustable block on the strap, a square notch.
    rs = box("RearSight", -9.2, 9.2, REAR_Y - 4.5, REAR_Y + 4.5, RS_BASE, SIGHT_Z, black)
    cut(rs, box("Notch", -NOTCH_HW, NOTCH_HW, REAR_Y - 6.0, REAR_Y + 6.0, SIGHT_Z - NOTCH_D, SIGHT_Z + 5.0, black))
    bevel(rs, 0.4, 1)
    frame = join([frame, shield_face, gripframe, guard, grips, latch, rs] + trims + pins, "Frame")
    for poly in frame.data.polygons:
        poly.use_smooth = False

    # ---------------- barrel: the traced side (rib on top, the full underlug below) at
    # the underlug's width, the round barrel through it, the rib narrowed with its vents.
    bar = prism_yz("BarrelSide", Ps(T.BARREL), -6.6, 6.6, steel)
    for sx in (-1, 1):
        cut(bar, box("RibSide%d" % sx, *((4.6, 20.0) if sx > 0 else (-20.0, -4.6)), 0.0, 260.0, 9.2, 40.0, steel))
        cut(bar, prism_xz("LugCh%d" % sx, [(sx * 7.0, -21.0), (sx * 7.0, -16.0), (sx * 2.0, -21.0)], 0.0, 260.0, steel))
    for y0, y1 in ((74.1, 89.6), (118.4, 138.3), (162.6, 180.3)):
        cut(bar, box("Vent%.0f" % y0, -8.0, 8.0, y0, y1, 9.6, RIB_TOP - 2.4, steel))
    tube = cyl("Tube", 9.0, CYL_L + 0.8, MUZZLE_Y - 0.2, steel, verts=24)
    barrel = join([bar, tube], "BarrelBody")
    cut(barrel, cyl("Bore", 4.55, MUZZLE_Y - 4.0, MUZZLE_Y + 1.0, steel, verts=16))
    bevel(barrel, 0.6, 1)
    crown = cyl("Crown", 4.55, MUZZLE_Y - 4.0, MUZZLE_Y - 3.6, dark, verts=16)
    fs = prism_yz("FrontRamp", [(FRONT_Y - 7.0, RIB_TOP - 0.4), (FRONT_Y + 8.0, RIB_TOP - 0.4), (FRONT_Y + 8.0, SIGHT_Z), (FRONT_Y - 1.0, SIGHT_Z)],
                  -1.5, 1.5, steel)
    insert = box("FrontInsert", -1.55, 1.55, FRONT_Y - 1.5, FRONT_Y - 0.4, SIGHT_Z - 2.6, SIGHT_Z, orange)   # the orange insert at the blade's top
    barrel = join([barrel, crown, fs, insert], "Barrel")
    smooth(barrel, 35.0)

    # ---------------- crane and cylinder.
    cylb = cyl("CylBody", CYL_R, 0.0, CYL_L, bright, z=CYL_Z, verts=30)
    for k in range(6):
        a = k * math.pi / 3.0
        x, z = at_angle(a, 12.7)
        cut(cylb, cyl("Chamber%d" % k, CHAMBER_R, -1.0, CYL_L + 1.0, bright, z=z, x=x, verts=12))
        fx, fz = at_angle(a + math.pi / 6.0, CYL_R + 2.4)
        cut(cylb, cyl("Flute%d" % k, 4.6, 7.0, CYL_L - 6.0, bright, z=fz, x=fx, verts=12))
    cut(cylb, cyl("Centre", 2.6, -1.0, CYL_L + 1.0, bright, z=CYL_Z, verts=10))
    bevel(cylb, 0.9, 1)
    cases = rounds("Case", (brass, lead))
    cylinder = join([cylb], "CylinderBody")
    smooth(cylinder, 30.0)
    yoke = box("Yoke", -5.0, 5.0, CYL_L + 0.8, CYL_L + 5.5, CRANE_HINGE[1] - 3.5, CYL_Z + 3.0, steel)
    bevel(yoke, 1.0, 1)
    hinge = cyl("Hinge", 3.4, CYL_L + 0.8, CYL_L + 22.0, steel, z=CRANE_HINGE[1], x=CRANE_HINGE[0], verts=12)
    yoke2 = box("YokeArm", CRANE_HINGE[0] - 3.0, 3.0, CYL_L + 0.8, CYL_L + 5.5, CRANE_HINGE[1] - 3.4, CRANE_HINGE[1] + 3.4, steel)
    rod = cyl("EjectorRod", 2.6, CYL_L + 0.8, CYL_L + 40.0, steel, z=CYL_Z, verts=10)
    knob = cyl("RodHead", 3.6, CYL_L + 37.0, CYL_L + 42.0, steel, z=CYL_Z, verts=12)
    crane = join([yoke, yoke2, hinge, rod, knob], "CraneArm")
    crane_node = empty("Crane", (CRANE_HINGE[0], 0.0, CRANE_HINGE[1]))
    bpy.context.view_layer.update()
    for ob in (crane,):
        ob.parent = crane_node
        ob.matrix_parent_inverse = crane_node.matrix_world.inverted()
    cyl_node = empty("CylinderPivot", (0.0, 0.0, CYL_Z))
    bpy.context.view_layer.update()
    cyl_node.parent = crane_node
    cyl_node.matrix_parent_inverse = crane_node.matrix_world.inverted()
    bpy.context.view_layer.update()
    cylinder.parent = cyl_node
    cylinder.matrix_parent_inverse = cyl_node.matrix_world.inverted()
    for k, c in enumerate(cases):
        c.name = "Case%d" % k
        c.parent = cyl_node
        c.matrix_parent_inverse = cyl_node.matrix_world.inverted()
    cyl_node.name = "Cylinder"

    # ---------------- hammer (down, at rest) on its pin: the traced spur, its body down
    # to the pin.
    hb = prism_yz("HammerSpur", Ps(T.HAMMER), -3.4, 3.4, steel)
    body = prism_yz("HammerBody", [(HAMMER_PIN[0] - 5.0, HAMMER_PIN[1] - 4.0), (HAMMER_PIN[0] + 5.5, HAMMER_PIN[1] - 4.0),
                                   (HAMMER_PIN[0] + 7.0, P(0, 470)[1]), (HAMMER_PIN[0] - 2.0, P(0, 470)[1])], -3.4, 3.4, steel)
    # The spur's thumb piece is wide (about 9/16 in) and rounded; the rest is the narrow body.
    pad = prism_yz("HammerPad", [(-36.9, 8.2), (-36.2, 7.2), (-30.3, 7.2), (-27.6, 5.9), (-26.9, 4.6), (-24.6, 4.6), (-24.6, 9.6),
                                 (-28.3, 9.9), (-34.7, 10.4), (-36.7, 9.5)], -7.0, 7.0, bright)
    bevel(pad, 1.8, 2)
    hammer = join([hb, body, pad], "Hammer")
    bevel(hammer, 0.4, 1)
    pivot(hammer, (0.0, HAMMER_PIN[0], HAMMER_PIN[1]))

    # ---------------- trigger: the traced curve, smooth-faced, its pin at the top.
    trigger = prism_yz("Trigger", Ps(T.TRIGGER), -3.0, 3.0, steel)
    bevel(trigger, 0.6, 1)
    top = max(Ps(T.TRIGGER), key=lambda p: p[1])
    pivot(trigger, (0.0, top[0], top[1]))

    for name, loc in (("Muzzle", (0.0, MUZZLE_Y, 0.0)), ("SightFront", (0.0, FRONT_Y, SIGHT_Z)), ("SightRear", (0.0, REAR_Y, SIGHT_Z))):
        e = empty(name, loc)
        e.parent = barrel
    port = empty("EjectionPort", (-CYL_R - 6.0, CYL_L * 0.5, CYL_Z))

    tf = P(478, 700)
    dims = {
        "barrel_in": (MUZZLE_Y - CYL_L) / 25.4,
        "overall_length_mm": MUZZLE_Y - min(p[0] for p in Ps(T.SIL)),
        "height_mm": max(p[1] for p in Ps(T.SIL)) - min(p[1] for p in Ps(T.SIL)),
        "sight_front": [0.0, FRONT_Y * S, SIGHT_Z * S],
        "sight_rear": [0.0, REAR_Y * S, SIGHT_Z * S],
        "sight_radius_mm": FRONT_Y - REAR_Y,
        "muzzle_y": MUZZLE_Y * S,
        "cylinder": {"axis_z_mm": CYL_Z, "length_mm": CYL_L, "radius_mm": CYL_R, "hinge_mm": list(CRANE_HINGE)},
        "trigger_face": [tf[0] * S, tf[1] * S],
    }
    return dims


def speedloader():
    """A speedloader: six .357 rounds held round a black knob."""
    reset()
    brass = material("Brass", (0.75, 0.55, 0.22), rough=0.35, metal=0.9)
    lead = material("Lead", (0.42, 0.4, 0.38), rough=0.5, metal=0.5)
    blk = material("LoaderBlack", (0.04, 0.04, 0.045), rough=0.6, metal=0.2)
    body = cyl("LoaderBody", 18.5, -8.0, 0.0, blk, z=0.0, verts=24)
    for k in range(6):
        a = k * math.pi / 3.0
        cut(body, cyl("Hole%d" % k, 5.4, -9.0, 1.0, blk, x=12.7 * math.sin(a), z=12.7 * math.cos(a), verts=12))
    knob = cyl("Knob", 6.0, -24.0, -8.0, blk, verts=16)
    bevel(knob, 1.5, 2)
    rs = rounds("SL", (brass, lead), y0=0.6, centre=(0.0, 0.0))
    return join([body, knob] + rs, "Speedloader")


if __name__ == "__main__":
    reset()
    dims = build()
    os.makedirs(ASSET_DIR, exist_ok=True)
    tris = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            tris += len(ob.data.loop_triangles)
    print(f"Python: {tris} tris")
    with open(os.path.join(ASSET_DIR, "python_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "python.glb"), export_format="GLB", export_apply=True, export_yup=True)
    sl = speedloader()
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "speedloader_357.glb"), export_format="GLB", export_apply=True, export_yup=True)
    print("wrote python.glb, speedloader_357.glb", json.dumps(dims))
