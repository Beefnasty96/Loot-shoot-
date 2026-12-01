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
from m1911_build import box, cyl_y, from_data, material, reset  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)
mb.TEX_DIR = OUT

AXIS = 40.0          # optical axis above the rail top, mm
RAIL_W = 21.2        # Picatinny width, mm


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


def holo():
    reset()
    alu, glass = mats()
    hw, z0, z1 = 14.0, AXIS - 12.5, AXIS + 12.5      # window half-width, bottom, top
    objs = clamp(alu, -40.0, 10.0)
    objs += [
        box("Base", -16.0, 16.0, -55.0, 30.0, 6.0, z0, alu),
        box("Battery", -15.0, 15.0, -55.0, -12.0, z0, z0 + 8.0, alu),
        box("Buttons", -7.0, 7.0, -58.0, -55.0, z0 - 6.0, z0 + 3.0, alu),
        # The hood: two side walls and a roof round the window, front and rear frames.
        box("WallL", -hw - 3.0, -hw, -10.0, 30.0, z0, z1, alu),
        box("WallR", hw, hw + 3.0, -10.0, 30.0, z0, z1, alu),
        box("Roof", -hw - 3.0, hw + 3.0, -10.0, 30.0, z1, z1 + 3.0, alu),
        box("Ears", -4.0, 4.0, -6.0, 26.0, z1 + 3.0, z1 + 9.0, alu),
        quad_y("Lens", -hw, hw, z0, z1, 26.0, glass),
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


if __name__ == "__main__":
    rds_micro()
    holo()
    prism_4x()
    buis_rear()
