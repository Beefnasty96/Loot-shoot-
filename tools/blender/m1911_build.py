"""Shared helpers for the Blender builders (materials, prisms, cylinders, booleans, UVs,
decals, pivots, markers) and the reference pistol grip the first-person hands are laid out
on. It used to build the M1911; m1911_family_build.py builds the 1911s now.

Conventions
- Modelled in millimetres from real dimensions, stored in metres (S = 0.001).
- Blender axes: +Y = muzzle direction, +Z = up, +X = the pistol's right side.
  glTF export turns this into Godot's -Z forward, +Y up.
- Bore axis runs along Y at x = 0, z = 0. Origin (0,0,0) is on the bore axis
  roughly above the trigger.
- Moving parts are separate nodes so they can be animated in Godot:
  Slide, Barrel, Hammer, Trigger, Magazine. Marker nodes: Muzzle, SightRear,
  SightFront, EjectionPort.
"""
import math
import os
import sys

import bpy  # must come first: it provides bmesh and mathutils
import bmesh
from mathutils import Matrix, Vector

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
TEX_DIR = os.path.join(ASSET_DIR, "textures")
S = 0.001  # mm -> m

GRIP_ANGLE = math.radians(18.0)
D = Vector((-math.sin(GRIP_ANGLE), -math.cos(GRIP_ANGLE)))  # down the grip (y, z)
N = Vector((-math.cos(GRIP_ANGLE), math.sin(GRIP_ANGLE)))   # across the grip, toward the back
F0 = Vector((-22.0, -28.0))                                  # top of the front strap
GRIP_DEPTH = 44.0
GRIP_LEN = 88.0


def gp(t, s=0.0):
    """Point on the grip: t mm down the front strap, s mm back across the grip."""
    p = F0 + D * t + N * s
    return (p.x, p.y)


def front(t):
    return gp(t, 0.0)


def rear(t):
    return gp(t, GRIP_DEPTH)


def t_at_z(z, s=0.0):
    """Grip distance t where a line at offset s reaches height z."""
    start = F0 + N * s
    return (z - start.y) / D.y


# --------------------------------------------------------------------- scene helpers

def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def material(name, color, tex=None, rough=0.55, metal=0.25, alpha=False):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nodes = m.node_tree.nodes
    bsdf = next(n for n in nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = rough
    bsdf.inputs["Metallic"].default_value = metal
    if tex:
        img = bpy.data.images.load(os.path.join(TEX_DIR, tex))
        node = nodes.new("ShaderNodeTexImage")
        node.image = img
        node.interpolation = "Linear"  # bilinear, like early-2000s PC games
        m.node_tree.links.new(node.outputs["Color"], bsdf.inputs["Base Color"])
        if alpha:
            m.node_tree.links.new(node.outputs["Alpha"], bsdf.inputs["Alpha"])
            if hasattr(m, "surface_render_method"):
                m.surface_render_method = "BLENDED"
            if hasattr(m, "blend_method"):
                m.blend_method = "BLEND"
    return m


def link(ob):
    bpy.context.scene.collection.objects.link(ob)
    return ob


def from_data(name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata([Vector(v) * S for v in verts], [], faces)
    me.update()
    ob = link(bpy.data.objects.new(name, me))
    me.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return ob


def prism_yz(name, pts, x0, x1, mat):
    """Side-profile polygon (y, z) extruded across X from x0 to x1."""
    n = len(pts)
    verts = [(x0, y, z) for y, z in pts] + [(x1, y, z) for y, z in pts]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return from_data(name, verts, faces, mat)


def prism_xz(name, pts, y0, y1, mat):
    """Cross-section polygon (x, z) extruded along Y from y0 to y1."""
    n = len(pts)
    verts = [(x, y0, z) for x, z in pts] + [(x, y1, z) for x, z in pts]
    faces = [list(range(n)), list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return from_data(name, verts, faces, mat)


def box(name, x0, x1, y0, y1, z0, z1, mat):
    return prism_xz(name, [(x0, z0), (x1, z0), (x1, z1), (x0, z1)], y0, y1, mat)


def cyl_y(name, r, y0, y1, cx, cz, mat, seg=12):
    pts = [(cx + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    return prism_xz(name, pts, y0, y1, mat)


def cyl_x(name, r, x0, x1, cy, cz, mat, seg=10):
    pts = [(cy + r * math.cos(2 * math.pi * i / seg), cz + r * math.sin(2 * math.pi * i / seg)) for i in range(seg)]
    return prism_yz(name, pts, x0, x1, mat)


def grip_box(name, t0, t1, s0, s1, x0, x1, mat):
    """Box aligned with the grip angle."""
    corners = [gp(t0, s0), gp(t0, s1), gp(t1, s1), gp(t1, s0)]
    return prism_yz(name, corners, x0, x1, mat)


def activate(ob):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    ob.select_set(True)
    bpy.context.view_layer.objects.active = ob


def cut(ob, cutter):
    """Boolean difference; the cut faces take the cutter's material."""
    mod = ob.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    try:
        mod.solver = "EXACT"
    except TypeError:
        pass
    try:
        mod.material_mode = "TRANSFER"
    except (AttributeError, TypeError):
        pass
    cutter.hide_set(True)
    activate(ob)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter, do_unlink=True)
    return ob


def join(objs, name):
    activate(objs[0])
    for o in objs[1:]:
        o.select_set(True)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def smart_uv(ob):
    activate(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(66), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def uv_box(ob, scale_mm=70.0):
    """Planar UVs per face from its dominant axis, with u along the gun (Y) wherever possible, so the
    brushed-steel texture's streaks run lengthwise like real polished flats."""
    me = ob.data
    uv = me.uv_layers.get("UVMap") or me.uv_layers.new(name="UVMap")
    for poly in me.polygons:
        n = poly.normal
        ax = max(range(3), key=lambda i: abs(n[i]))
        for li in poly.loop_indices:
            co = me.vertices[me.loops[li].vertex_index].co / S
            if ax == 0:
                u, v = co.y, co.z
            elif ax == 2:
                u, v = co.y, co.x
            else:
                u, v = co.z, co.x
            uv.data[li].uv = (u / scale_mm, v / scale_mm)


def decal(name, x, y0, y1, z0, z1, mat, right=True):
    """A flat quad just off a side face carrying a transparent texture (roll marks).
    Text reads rear-to-front on the right side, front-to-rear on the left (as stamped)."""
    if right:
        verts = [(x, y0, z0), (x, y1, z0), (x, y1, z1), (x, y0, z1)]
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    else:
        verts = [(x, y1, z0), (x, y0, z0), (x, y0, z1), (x, y1, z1)]
        uvs = [(0, 0), (1, 0), (1, 1), (0, 1)]
    ob = from_data(name, verts, [[0, 1, 2, 3]], mat)
    uv = ob.data.uv_layers.new(name="UVMap")
    for li, c in zip(ob.data.polygons[0].loop_indices, uvs):
        uv.data[li].uv = c
    return ob


def set_pivot(ob, pivot_mm):
    """Move the object's origin to a pivot point (for animation) without moving the mesh."""
    p = Vector(pivot_mm) * S
    ob.data.transform(Matrix.Translation(-p))
    ob.location = p


def empty(name, loc_mm, parent):
    e = link(bpy.data.objects.new(name, None))
    e.empty_display_type = "PLAIN_AXES"
    e.empty_display_size = 0.01
    e.location = Vector(loc_mm) * S
    e.parent = parent
    return e


# --------------------------------------------------------------------- the pistol
# The 1911s themselves are built by m1911_family_build.py (from a photo). This file keeps
# the helpers the other builders import, and the grip (F0, GRIP_ANGLE, GRIP_DEPTH, gp) that
# arms_build.py lays every pistol hold out from.

if __name__ == "__main__":
    sys.exit("The 1911s are built by m1911_family_build.py <repo_root> now.")
