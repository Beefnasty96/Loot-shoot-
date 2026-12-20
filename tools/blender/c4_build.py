"""Builds the C4 breaching charge and its clacker (firing device).

Usage:  python3 c4_build.py <asset_dir>
Writes <asset_dir>/c4_charge.glb and clacker.glb.

The charge: a 4 oz strip of C4 (M112-style olive-drab Mylar wrapper, 50 x 140 x 25 mm)
with two bands of tape, the blasting cap pushed into its top, and the firing module
(a black receiver box with the red LED, node "Led", the game blinks it) taped to its
face, a short lead from the module to the cap. Built facing out: in Godot its local
+Z points away from the door it's stuck to, +Y up, centred on the door face at z = 0.

The clacker: an M57-style squeeze-type firing device in olive-drab plastic, the hinged
squeeze lever down its front (node "Lever", pivot on the hinge at the top), the wire
safety bail over the top and the lead out of the bottom. Built in the shared first-
person arms space on the 1911 grip line (m1911_build.gp), like kabar.glb: put it under
the same parent as arms.glb and it sits in the right fist, lever under the fingers.
"""
import math
import os
import sys

import bpy  # noqa: F401

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cyl, join, material, reset  # noqa: E402
from m1911_build import GRIP_ANGLE, gp  # noqa: E402
from mp5_build import empty, pivot  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")


def flat(ob):
    for poly in ob.data.polygons:
        poly.use_smooth = False
    return ob


def export(name, objs):
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
        for c in o.children_recursive:
            c.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, name), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("wrote", name)


def charge():
    reset()
    od = material("C4Wrapper", (0.24, 0.26, 0.16), rough=0.55, metal=0.05)      # olive-drab Mylar film
    tape = material("C4Tape", (0.08, 0.08, 0.085), rough=0.8, metal=0.0)
    black = material("C4Module", (0.03, 0.03, 0.032), rough=0.6, metal=0.1)
    alu = material("C4Cap", (0.62, 0.63, 0.65), rough=0.35, metal=0.8)
    wire = material("C4Lead", (0.85, 0.75, 0.1), rough=0.5, metal=0.0)          # yellow lead
    led = material("C4Led", (0.9, 0.05, 0.04), rough=0.3, metal=0.0)
    # Blender: -Y is out of the door (Godot +Z), +Z up, X across.
    block = box("Block", -25.0, 25.0, -25.0, 0.0, -70.0, 70.0, od)
    bevel(block, 3.0, 1)
    bands = [box("Band%d" % i, -25.8, 25.8, -25.8, 0.4, z - 9.0, z + 9.0, tape) for i, z in enumerate((-45.0, 30.0))]
    # Tape tabs out onto the door at the four corners.
    tabs = [box("Tab%d" % i, sx * 22.0 - 9.0, sx * 22.0 + 9.0, -0.8, 0.0, sz * 62.0 - 6.0, sz * 62.0 + 6.0, tape)
            for i, (sx, sz) in enumerate(((-1, -1), (1, -1), (-1, 1), (1, 1)))]
    # The firing module on the face, near the top, and its LED.
    module = box("Module", -18.0, 18.0, -44.0, -24.0, 12.0, 58.0, black)
    bevel(module, 2.0, 1)
    antenna = cyl("Antenna", 1.2, 0.0, 34.0, black, verts=6)
    antenna.rotation_euler = (math.pi / 2, 0.0, 0.0)
    antenna.location = (12.0 * S, -34.0 * S, 58.0 * S)
    led_ob = cyl("Led", 2.6, 0.0, 2.0, led, verts=10)
    led_ob.rotation_euler = (0.0, 0.0, 0.0)
    led_ob.location = (-8.0 * S, -46.0 * S, 48.0 * S)
    # The blasting cap pushed into the block's top, the lead from the module to it.
    cap = cyl("Cap", 3.6, 0.0, 34.0, alu, verts=10)
    cap.rotation_euler = (math.pi / 2, 0.0, 0.0)
    cap.location = (-8.0 * S, -12.0 * S, 52.0 * S)
    lead_pts = [(-8.0, -12.0, 86.0), (-6.0, -20.0, 94.0), (2.0, -32.0, 92.0), (6.0, -38.0, 76.0), (6.0, -38.0, 58.0)]
    leads = []
    for i, (a, b) in enumerate(zip(lead_pts, lead_pts[1:])):
        l = cyl("Lead%d" % i, 1.4, 0.0, 1.0, wire, verts=6)
        va, vb = [x * S for x in a], [x * S for x in b]
        d = [vb[k] - va[k] for k in range(3)]
        length = math.sqrt(sum(c * c for c in d))
        l.scale = (1.0, length / S, 1.0)
        l.location = tuple(va)
        # point local +Y along d
        yaw = math.atan2(-d[0], d[1])
        pitch = math.atan2(d[2], math.sqrt(d[0] ** 2 + d[1] ** 2))
        l.rotation_euler = (pitch, 0.0, yaw)
        leads.append(l)
    bpy.context.view_layer.update()
    body = flat(join([block] + bands + tabs + [module, antenna, cap] + leads, "C4Charge"))
    led_ob.name = "Led"
    flat(led_ob)
    led_ob.parent = body
    led_ob.matrix_parent_inverse = body.matrix_world.inverted()
    export("c4_charge.glb", [body])


def clacker():
    reset()
    od = material("ClackerBody", (0.2, 0.23, 0.13), rough=0.6, metal=0.0)
    steel = material("ClackerSteel", (0.45, 0.46, 0.48), rough=0.4, metal=0.8)
    wire = material("ClackerLead", (0.85, 0.75, 0.1), rough=0.5, metal=0.0)

    def gp3(t, s, x=0.0):
        y, z = gp(t, s)
        return (x, y, z)

    # The body: a block in the palm along the grip line (t = down the front strap, s = back across).
    def slab(name, t0, t1, s0, s1, hw, mat):
        corners = [gp3(t0, s0), gp3(t1, s0), gp3(t1, s1), gp3(t0, s1)]
        ob = box(name, -hw, hw, 0.0, 1.0, 0.0, 1.0, mat)      # replaced below
        me = ob.data
        # Rebuild as a prism over the four (y, z) corners, x from -hw to hw.
        import bmesh
        bm = bmesh.new()
        vs = [bm.verts.new((x * S, c[1] * S, c[2] * S)) for x in (-hw, hw) for c in corners]
        bm.faces.new([vs[0], vs[1], vs[2], vs[3]][::-1])
        bm.faces.new([vs[4], vs[5], vs[6], vs[7]])
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new([vs[i], vs[j], vs[4 + j], vs[4 + i]])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        ob.location = (0.0, 0.0, 0.0)
        ob.scale = (1.0, 1.0, 1.0)
        return ob

    body = slab("Body", -8.0, 96.0, 8.0, 46.0, 14.0, od)
    bevel(body, 3.0, 1)
    ribs = [slab("Rib%d" % k, 10.0 + k * 16.0, 16.0 + k * 16.0, 44.0, 47.5, 12.0, od) for k in range(5)]
    # The squeeze lever on the front (under the fingers), hinged at the top; modelled open a little.
    lever = slab("LeverBar", -2.0, 88.0, -1.0, 7.0, 12.5, od)
    bevel(lever, 1.5, 1)
    hinge = cyl("HingePin", 2.2, 0.0, 30.0, steel, verts=8)
    hinge.rotation_euler = (0.0, 0.0, -math.pi / 2)
    hy, hz = gp(-4.0, 6.0)
    hinge.location = (-15.0 * S, hy * S, hz * S)
    # The safety bail: a wire loop over the top of the lever.
    bail = slab("Bail", -12.0, -9.0, -1.0, 30.0, 13.0, steel)
    # The lead out of the bottom.
    ly, lz = gp(98.0, 28.0)
    lead = cyl("Lead", 2.4, 0.0, 26.0, wire, verts=8)
    lead.rotation_euler = (math.atan2(-math.cos(GRIP_ANGLE), -math.sin(GRIP_ANGLE)), 0.0, 0.0)   # down the grip line
    lead.location = (0.0, ly * S, lz * S)
    bpy.context.view_layer.update()
    root = flat(join([body] + ribs + [hinge, bail, lead], "Clacker"))
    lev = flat(join([lever], "Lever"))
    pivot(lev, (0.0, hy, hz))
    bpy.context.view_layer.update()
    lev.parent = root
    lev.matrix_parent_inverse = root.matrix_world.inverted()
    export("clacker.glb", [root])


if __name__ == "__main__":
    os.makedirs(ASSET_DIR, exist_ok=True)
    charge()
    clacker()
