"""Builds the first set of optics as separate .glb files (one per part).

Usage:  python3 optics_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb.

Same space as parts_build.py (mm -> m, +Y forward, +Z up, +X right; exported Y-up so
Godot sees -Z forward). Every optic here is modelled around its mount point: the
origin is the top of the Picatinny rail, at the middle of the clamp. The optical
axis sits AXIS mm above the rail (lower-1/3 co-witness with the M4's iron sights,
whose line is 34.5 mm above the rail).

Named nodes the game looks for:
  Lens    - the glass the reticle is drawn on (red dot / holographic window), or the
            objective of a scope.
  Ocular  - a scope's eyepiece glass, facing back (the picture-in-picture view goes
            here).
"""
import math
import os
import sys

import bpy  # must come first: it provides bmesh and mathutils

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1911_build as mb  # noqa: E402
from m1911_build import box, cyl_x, cyl_y, from_data, material, prism_xz, prism_yz, reset  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)
mb.TEX_DIR = OUT

AXIS = 40.0          # optical axis above the rail top, mm
HOLO_AXIS = 44.2     # the EXPS3's axis: 1.74 in over the rail
RAIL_W = 21.2        # Picatinny width, mm
PISTOL_AXIS = 14.0   # the pistol dot's axis over its adapter plate


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True, use_selection=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")
    print("part", name, tris, "tris")


def tube(name, r_out, r_in, y0, y1, cz, mat, seg=16, cx=0.0):
    """Hollow tube along Y: outer and inner walls and the two end rings."""
    v = []
    for y in (y0, y1):
        for r in (r_out, r_in):
            for i in range(seg):
                a = 2 * math.pi * i / seg
                v.append((cx + r * math.cos(a), y, cz + r * math.sin(a)))
    def idx(end, ring, i):
        return end * 2 * seg + ring * seg + i % seg
    f = []
    for i in range(seg):
        f.append([idx(0, 0, i), idx(0, 0, i + 1), idx(1, 0, i + 1), idx(1, 0, i)])   # outer
        f.append([idx(0, 1, i), idx(1, 1, i), idx(1, 1, i + 1), idx(0, 1, i + 1)])   # inner
        f.append([idx(0, 0, i), idx(0, 1, i), idx(0, 1, i + 1), idx(0, 0, i + 1)])   # rear ring
        f.append([idx(1, 0, i), idx(1, 0, i + 1), idx(1, 1, i + 1), idx(1, 1, i)])   # front ring
    return from_data(name, v, f, mat)


def disk_y(name, r, y, cz, mat, seg=16):
    """A flat round glass facing along Y."""
    v = [(r * math.cos(2 * math.pi * i / seg), y, cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    return from_data(name, v, [list(range(seg))], mat)


def quad_y(name, x0, x1, z0, z1, y, mat):
    return from_data(name, [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)], [[0, 1, 2, 3]], mat)


def clamp(alu, y0, y1, top=6.0):
    """Rail clamp: a block over the rail with the two jaws hooking under its edges."""
    w = RAIL_W / 2 + 2.0
    return [
        box("Clamp", -w, w, y0, y1, 0.0, top, alu),
        box("JawL", -w, -w + 2.5, y0, y1, -5.5, 0.0, alu),
        box("JawR", w - 2.5, w, y0, y1, -5.5, 0.0, alu),
        box("ClampKnob", w, w + 4.0, (y0 + y1) / 2 - 5, (y0 + y1) / 2 + 5, -4.0, 2.0, alu),
    ]


def mats():
    alu = material("Anodised", (0.07, 0.07, 0.07), "anodised.png", rough=0.55, metal=0.3)
    glass = material("Glass", (0.25, 0.32, 0.36), None, rough=0.05, metal=0.0)
    bsdf = next(n for n in glass.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Alpha"].default_value = 0.25
    if hasattr(glass, "surface_render_method"):
        glass.surface_render_method = "BLENDED"
    if hasattr(glass, "blend_method"):
        glass.blend_method = "BLEND"
    return alu, glass


def rds_micro():
    reset()
    alu, glass = mats()
    objs = clamp(alu, -14.0, 14.0)
    objs += [
        box("Riser", -9.0, 9.0, -11.0, 11.0, 6.0, AXIS - 10.0, alu),
        tube("Body", 13.0, 10.5, -12.0, 12.0, AXIS, alu),
        box("Turret", -5.0, 5.0, -5.0, 5.0, AXIS + 11.5, AXIS + 17.0, alu),
        box("Windage", 11.5, 17.0, -5.0, 5.0, AXIS - 5.0, AXIS + 5.0, alu),
        disk_y("Lens", 10.5, 2.0, AXIS, glass),
    ]
    export("rds_micro", objs)


def rrect(xl, xr, zb, zt, r_top, n=4, taper=0.0):
    """Closed profile (x, z), counter-clockwise from the bottom left: square bottom
    corners, rounded top corners of radius r_top with n segments each. `taper`
    narrows the top by that fraction (sloped side walls)."""
    pts = [(xl, zb), (xr, zb)]
    for k in range(n + 1):                                   # top right, 0 -> 90 deg
        a = math.pi / 2 * k / n
        pts.append((xr - r_top + r_top * math.cos(a), zt - r_top + r_top * math.sin(a)))
    for k in range(n + 1):                                   # top left, 90 -> 180 deg
        a = math.pi / 2 + math.pi / 2 * k / n
        pts.append((xl + r_top + r_top * math.cos(a), zt - r_top + r_top * math.sin(a)))
    return [(x * (1.0 - taper * (z - zb) / (zt - zb)), z) for x, z in pts]


def ring_y(name, outer, inner, y0, y1, mat):
    """A frame: the area between two closed (x, z) profiles with the same number of
    points, extruded along Y (outer walls, inner walls, both end faces)."""
    n = len(outer)
    v = [(x, y0, z) for x, z in outer] + [(x, y0, z) for x, z in inner] + \
        [(x, y1, z) for x, z in outer] + [(x, y1, z) for x, z in inner]
    O0, I0, O1, I1 = 0, n, 2 * n, 3 * n
    f = []
    for i in range(n):
        k = (i + 1) % n
        f.append([O0 + i, O0 + k, O1 + k, O1 + i])       # outside
        f.append([I0 + i, I1 + i, I1 + k, I0 + k])       # inside of the window tunnel
        f.append([O0 + i, I0 + i, I0 + k, O0 + k])       # rear face
        f.append([O1 + i, O1 + k, I1 + k, I1 + i])       # front face
    return from_data(name, v, f, mat)


def holo():
    """After an EOTech EXPS3: 3.8 in long, 2.3 in wide, 1.2 x 0.8 in window, a hood
    with sloped sides and rounded top corners over the window, the controls in a
    sloped block behind it (buttons on the left), a transverse CR123 in the front
    of the base (cap on the right), windage/elevation screws on the right, a
    quick-detach lever on the left. Axis 1.74 in over the rail (lower 1/3)."""
    reset()
    alu, glass = mats()
    ax = HOLO_AXIS
    win_w, win_b, win_t = 16.0, ax - 10.7, ax + 10.8     # window opening (a bit over 30.5 x 20.3 mm)
    yb, yf = -50.0, 46.5                                  # back / front of the sight
    hood_b = -22.0                                        # rear edge of the hood
    base_top = win_b - 9.0
    objs = [
        # Rail clamp, jaws hooking under the rail edges (one profile).
        prism_xz("Clamp", [(-13.5, -5.5), (-11.0, -5.5), (-11.0, 0.0), (11.0, 0.0), (11.0, -5.5), (13.5, -5.5),
                           (13.5, 6.0), (-13.5, 6.0)], -16.0, 22.0, alu),
        # Raised base, chamfered along its edges.
        prism_xz("Base", [(-19.0, 6.0), (19.0, 6.0), (21.0, 8.5), (21.0, base_top - 2.0), (19.5, base_top),
                          (-19.5, base_top), (-21.0, base_top - 2.0), (-21.0, 8.5)], yb, yf, alu),
        # The hood: one frame round the window from the rear edge to the front.
        ring_y("Hood", rrect(-21.0, 21.0, base_top, win_t + 7.5, 12.0, n=3, taper=0.14),
               rrect(-win_w, win_w, win_b, win_t, 5.0, n=3), hood_b, yf, alu),
        # Control block behind the hood, below the window line, its top sloping down to the back.
        prism_yz("Controls", [(yb, base_top), (hood_b, base_top), (hood_b, win_b - 1.0), (hood_b - 6.0, win_b - 1.0),
                              (yb, base_top + 3.5)], -19.0, 19.0, alu),
        # Brightness buttons on the left (one raised pad).
        box("Buttons", -23.0, -19.0, -46.0, -32.0, base_top + 1.0, base_top + 6.0, alu),
        # Transverse CR123 battery in the front of the base, cap on the right.
        cyl_x("BatteryCap", 9.5, 21.0, 25.0, 33.0, 15.5, alu, seg=8),
        # Windage and elevation screws on the right.
        cyl_x("Windage", 4.0, 21.0, 23.5, 2.0, 16.0, alu, seg=6),
        cyl_x("Elevation", 4.0, 21.0, 23.5, 14.0, 16.0, alu, seg=6),
        # Quick-detach lever along the left side of the clamp.
        prism_yz("QDLever", [(-14.0, 1.0), (16.0, 1.0), (21.0, 4.5), (21.0, 10.0), (-14.0, 10.0)], -25.5, -21.0, alu),
        # Front window (the reticle is drawn on it); set just inside the hood mouth.
        quad_y("Lens", -win_w, win_w, win_b, win_t, yf - 4.0, glass),
    ]
    export("holo", objs)


def prism_4x():
    reset()
    alu, glass = mats()
    objs = clamp(alu, -30.0, 25.0)
    objs += [
        box("Mount", -12.0, 12.0, -30.0, 25.0, 6.0, AXIS - 14.0, alu),
        box("Housing", -16.0, 16.0, -42.0, 38.0, AXIS - 15.0, AXIS + 15.0, alu),
        tube("Objective", 19.5, 16.0, 38.0, 74.0, AXIS, alu, seg=18),
        tube("Hood", 20.5, 17.5, 74.0, 80.0, AXIS, alu, seg=18),
        tube("Eyepiece", 15.0, 12.0, -82.0, -42.0, AXIS, alu, seg=16),
        tube("EyeRing", 16.5, 12.0, -86.0, -82.0, AXIS, alu, seg=16),
        box("Turret", -6.0, 6.0, -8.0, 8.0, AXIS + 15.0, AXIS + 22.0, alu),
        box("Windage", 16.0, 23.0, -8.0, 8.0, AXIS - 6.0, AXIS + 6.0, alu),
        box("Dial", -22.0, -16.0, -30.0, -14.0, AXIS - 6.0, AXIS + 6.0, alu),
        disk_y("Lens", 16.0, 72.0, AXIS, glass, seg=18),
        # The eyepiece glass faces back; its rear face is the ocular plane (82 mm behind the mount).
        disk_y("Ocular", 12.0, -82.5, AXIS, glass, seg=16),
    ]
    export("prism_4x", objs)


SCOPE_AXIS = 24.0    # the 3.5-10x40's axis over the rail top (medium 30 mm rings)


def cone_y(name, r0, r1, y0, y1, cz, mat, seg=20):
    """A closed frustum along Y (scope bells)."""
    v = [(r0 * math.cos(2 * math.pi * i / seg), y0, cz + r0 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    v += [(r1 * math.cos(2 * math.pi * i / seg), y1, cz + r1 * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    f = [list(range(seg))[::-1], list(range(seg, 2 * seg))]
    f += [[i, (i + 1) % seg, seg + (i + 1) % seg, seg + i] for i in range(seg)]
    return from_data(name, v, f, mat)


def cyl_z(name, r, z0, z1, cx, cy, mat, seg=14):
    """An upright cylinder (the elevation turret)."""
    v = [(cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z0) for i in range(seg)]
    v += [(cx + r * math.cos(2 * math.pi * i / seg), cy + r * math.sin(2 * math.pi * i / seg), z1) for i in range(seg)]
    f = [list(range(seg))[::-1], list(range(seg, 2 * seg))]
    f += [[i, (i + 1) % seg, seg + (i + 1) % seg, seg + i] for i in range(seg)]
    return from_data(name, v, f, mat)


def scope_mildot():
    """3.5-10x40 tactical scope in two 30 mm rings (Leupold Mark 4-class): 307 mm long,
    50 mm objective bell, 42 mm eyepiece, elevation turret on top, windage on the right.
    The mount point (origin) is the rail top midway between the rings."""
    reset()
    alu, glass = mats()
    A = SCOPE_AXIS
    objs = []
    for tag, y in (("F", 38.0), ("R", -38.0)):
        objs += clamp(alu, y - 7.0, y + 7.0)
        objs.append(box("RingPost" + tag, -9.0, 9.0, y - 6.0, y + 6.0, 5.0, A - 13.0, alu))
        objs.append(tube("Ring" + tag, 18.5, 15.0, y - 6.5, y + 6.5, A, alu, seg=18))
        for side in (-1.0, 1.0):
            objs.append(box("RingScrew" + tag + ("L" if side < 0 else "R"), side * 17.0 - 2.5, side * 17.0 + 2.5, y - 3.0, y + 3.0, A - 3.0, A + 3.0, alu))
    objs += [
        cyl_y("MainTube", 15.0, -88.0, 100.0, 0.0, A, alu, seg=20),
        cyl_y("Saddle", 17.5, -14.0, 20.0, 0.0, A, alu, seg=20),
        cyl_z("Elevation", 12.0, A + 14.0, A + 31.0, 0.0, 3.0, alu),
        cyl_z("ElevationCap", 10.5, A + 31.0, A + 33.0, 0.0, 3.0, alu),
        cyl_x("Windage", 12.0, 14.0, 31.0, 3.0, A, alu, seg=14),
        cyl_y("PowerRing", 17.0, -74.0, -58.0, 0.0, A, alu, seg=20),
        box("PowerLever", -2.0, 2.0, -70.0, -62.0, A + 16.0, A + 21.0, alu),
        cone_y("OcularBell", 15.0, 20.0, -100.0, -88.0, A, alu),
        cyl_y("Eyepiece", 20.5, -130.0, -100.0, 0.0, A, alu, seg=20),
        cyl_y("EyeRing", 21.0, -134.0, -130.0, 0.0, A, alu, seg=20),
        cone_y("ObjectiveBell", 15.0, 25.0, 100.0, 126.0, A, alu),
        cyl_y("Objective", 25.0, 126.0, 168.0, 0.0, A, alu, seg=22),
        tube("Sunshade", 25.0, 21.5, 168.0, 172.0, A, alu, seg=22),
        disk_y("Lens", 21.5, 169.0, A, glass, seg=20),
        # The eyepiece glass faces back; its rear face is the ocular plane (134.5 mm behind the mount).
        disk_y("Ocular", 17.5, -134.5, A, glass, seg=18),
    ]
    export("scope_mildot", objs)


def buis_rear():
    reset()
    alu, _ = mats()
    hole, ap = 34.5, 1.4      # aperture centre above the rail, half-size
    objs = clamp(alu, -12.0, 12.0, top=8.0)
    objs += [
        box("Hinge", -8.0, 8.0, -4.0, 4.0, 8.0, 12.0, alu),
        box("EarL", -10.5, -8.5, -8.0, 8.0, 8.0, 17.0, alu),
        box("EarR", 8.5, 10.5, -8.0, 8.0, 8.0, 17.0, alu),
    ]
    # The leaf with its small square aperture, on a pivot at the hinge ("Leaf"): the
    # game folds it flat, backwards, when there's an optic on the gun.
    leaf = [
        box("LeafL", -7.0, -ap, -2.0, 2.0, 10.0, hole + 3.5, alu),
        box("LeafR", ap, 7.0, -2.0, 2.0, 10.0, hole + 3.5, alu),
        box("LeafB", -ap, ap, -2.0, 2.0, 10.0, hole - ap, alu),
        box("LeafT", -ap, ap, -2.0, 2.0, hole + ap, hole + 3.5, alu),
    ]
    pivot = bpy.data.objects.new("Leaf", None)
    bpy.context.scene.collection.objects.link(pivot)
    pivot.location = (0.0, 0.0, 0.010)
    bpy.context.view_layer.update()
    for o in leaf:
        o.parent = pivot
        o.matrix_parent_inverse = pivot.matrix_world.inverted()
    export("buis_rear", objs + leaf + [pivot])


def rds_pistol():
    """A pistol red dot (RMR-style open emitter) for a slide's optic cut: the origin is
    the middle of its footprint on the adapter plate. A 22 x 16 mm window in a stout
    hood, the emitter low at the back of the window, the body under it. The axis is
    PISTOL_AXIS over the plate."""
    reset()
    alu, glass = mats()
    ax = PISTOL_AXIS
    win_w, win_b, win_t = 11.0, ax - 7.0, ax + 8.0
    yb, yf = -22.0, 22.0
    base_top = 6.0
    objs = [
        prism_xz("Base", [(-12.5, 0.0), (12.5, 0.0), (12.5, base_top - 1.0), (11.5, base_top), (-11.5, base_top), (-12.5, base_top - 1.0)], yb, yf, alu),
        # The hood: thick at the front (the RMR's "ears" protect the lens), sloping back.
        ring_y("Hood", rrect(-12.5, 12.5, base_top, win_t + 3.5, 6.0, n=3, taper=0.1),
               rrect(-win_w, win_w, win_b, win_t, 3.0, n=3), 6.0, yf, alu),
        prism_yz("Body", [(yb, base_top), (6.0, base_top), (6.0, win_b - 0.5), (-4.0, win_b - 1.5), (yb, base_top + 3.0)], -12.5, 12.5, alu),
        box("Emitter", -2.0, 2.0, -6.0, -2.0, win_b - 3.0, win_b - 0.5, alu),
        box("ButtonL", -13.5, -12.5, -4.0, 4.0, base_top - 3.0, base_top + 1.0, alu),
        box("ButtonR", 12.5, 13.5, -4.0, 4.0, base_top - 3.0, base_top + 1.0, alu),
        quad_y("Lens", -win_w, win_w, win_b, win_t, yf - 3.0, glass),
    ]
    export("rds_pistol", objs)


if __name__ == "__main__":
    if len(sys.argv) > 2 and sys.argv[2] == "rds_pistol":
        rds_pistol()
        sys.exit(0)
    rds_micro()
    holo()
    prism_4x()
    buis_rear()
    scope_mildot()
    rds_pistol()
