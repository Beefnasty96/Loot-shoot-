"""Builds the M67 fragmentation grenade (from the user's photo).

Usage:  python3 m67_build.py <asset_dir>
Writes <asset_dir>/m67.glb.

Real size: a smooth steel sphere 2.5 in (64 mm) across with a seam round its middle,
3.53 in (90 mm) tall with the M213 fuze: a short neck, the bronze fuze head with the
pin through it, the olive spoon (safety lever) over the head and down the side, the
pull ring and the safety clip. Olive drab body and spoon, bronze fuze, steel ring.

Nodes: "M67" (body, neck, fuze head, clip), its children "Spoon" and "Pin" (ring and
pin) - the game hides the pin when it's pulled and flings the spoon off on the throw.
Origin at the sphere's centre; +Z up (Godot +Y), the spoon on the -X side.
"""
import math
import os
import sys

import bpy
import bmesh  # noqa: E402  (after bpy)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cyl, join, material, reset  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
R = 32.0                  # body radius, mm


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def sphere(name, r, mat, segs=14, rings=9):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=segs, ring_count=rings, radius=r * S, location=(0, 0, 0))
    ob = bpy.context.active_object
    ob.name = name
    ob.data.materials.append(mat)
    return ob


def strip(name, pts, width, thick, mat):
    """A flat strip (the spoon) through (x, z) points in mm, `width` across Y."""
    bm = bmesh.new()
    rows = []
    for i, (x, z) in enumerate(pts):
        a = pts[max(i - 1, 0)]
        b = pts[min(i + 1, len(pts) - 1)]
        dx, dz = b[0] - a[0], b[1] - a[1]
        ln = math.hypot(dx, dz) or 1.0
        nx, nz = -dz / ln * thick / 2, dx / ln * thick / 2      # normal in the XZ plane
        row = []
        for sx, sz in ((nx, nz), (-nx, -nz)):
            for y in (-width / 2, width / 2):
                row.append(bm.verts.new(((x + sx) * S, y * S, (z + sz) * S)))
        rows.append(row)
    for r0, r1 in zip(rows, rows[1:]):
        # row: [outer -y, outer +y, inner -y, inner +y]
        bm.faces.new([r0[0], r0[1], r1[1], r1[0]])
        bm.faces.new([r0[2], r1[2], r1[3], r0[3]])
        bm.faces.new([r0[0], r1[0], r1[2], r0[2]])
        bm.faces.new([r0[1], r0[3], r1[3], r1[1]])
    bm.faces.new([rows[0][0], rows[0][2], rows[0][3], rows[0][1]])
    bm.faces.new([rows[-1][0], rows[-1][1], rows[-1][3], rows[-1][2]])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.data.materials.append(mat)
    return ob


def build():
    reset()
    od = material("M67Body", (0.27, 0.29, 0.18), rough=0.55, metal=0.25)
    spoon_m = material("M67Spoon", (0.3, 0.31, 0.2), rough=0.5, metal=0.3)
    bronze = material("M67Fuze", (0.52, 0.38, 0.17), rough=0.4, metal=0.7)
    steel = material("M67Ring", (0.55, 0.55, 0.57), rough=0.35, metal=0.85)
    dark = material("M67Seam", (0.12, 0.13, 0.08), rough=0.7, metal=0.1)

    body = sphere("Body", R, od)
    seam = cyl("Seam", R + 0.3, -0.8, 0.8, dark, verts=14)       # the weld round its middle
    seam.rotation_euler = (math.pi / 2, 0.0, 0.0)
    neck = cyl("Neck", 11.0, 0.0, 12.0, od, verts=12)
    neck.rotation_euler = (math.pi / 2, 0.0, 0.0)      # along +Z, up into the fuze head
    neck.location = (0.0, 0.0, (R - 4.0) * S)
    # The fuze head: a squared bronze body, a lug on the far side for the spoon's hinge.
    head = box("FuzeHead", -11.0, 13.0, -9.5, 9.5, 38.0, 56.0, bronze)
    bevel(head, 1.2, 1)
    lug = box("HingeLug", 13.0, 17.0, -7.0, 7.0, 47.0, 57.0, bronze)
    rivet = cyl("Rivet", 2.6, -9.0, 9.0, bronze, x=15.5, z=54.0, verts=8)
    clip = box("SafetyClip", -14.0, -12.0, -7.0, 7.0, 34.0, 50.0, steel)
    bpy.context.view_layer.update()
    root = flat(join([body, seam, neck, head, lug, rivet, clip], "M67"))

    # The spoon: over the head from the hinge, then down the side, hugging the body, a hook at the end.
    pts = [(16.5, 58.5), (6.0, 58.8), (-10.0, 58.5), (-13.8, 55.0), (-14.2, 44.0), (-14.6, 33.0), (-21.0, 25.5),
           (-29.0, 15.5), (-33.6, 0.0), (-31.6, -14.0), (-27.6, -22.0), (-30.5, -27.5)]
    spoon = flat(strip("Spoon", pts, 13.0, 1.4, spoon_m))
    # The pin through the head (along Y) and its pull ring, on the +Y side.
    pin = cyl("PinShaft", 1.4, -12.0, 15.0, steel, x=-4.0, z=50.0, verts=8)
    bpy.ops.mesh.primitive_torus_add(major_radius=12.0 * S, minor_radius=1.3 * S, major_segments=16, minor_segments=6,
                                     location=(-4.0 * S, 16.0 * S, 62.0 * S), rotation=(math.pi / 2, 0.0, 0.0))
    ring = bpy.context.active_object
    ring.data.materials.append(steel)
    bpy.context.view_layer.update()
    pin_ob = flat(join([pin, ring], "Pin"))
    for ch in (spoon, pin_ob):
        ch.parent = root
    bpy.ops.object.select_all(action="DESELECT")
    for o in (root, spoon, pin_ob):
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "m67.glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("wrote m67.glb")


if __name__ == "__main__":
    os.makedirs(ASSET_DIR, exist_ok=True)
    build()
