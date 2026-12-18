"""Builds the game's Steyr AUG A1 from the user's source model:
"Steyr AUG A1 (Low-Poly)" by GoldbergR, CC-BY-4.0,
https://sketchfab.com/3d-models/steyr-aug-a1-low-poly-9fd2690307d54414ade4dbe9a045fb3d
(kept as assets/weapons/aug/source/steyr_aug_a1_low-poly.glb).

Usage:  python3 -I tools/blender/aug_import.py <source.glb> <asset_dir>
Writes <asset_dir>/aug.glb, aug_mag.glb (30 rounds), aug_mag42.glb and aug_dims.json.

The source points its muzzle down -Y and is 757 mm long; it is turned round (muzzle +Y,
right side +X, as in m1911_build.py) and scaled to the real A1's 790 mm. The bore goes on
the Y axis. A bullpup's grip is far ahead of its breech, and the first-person arms are built
round a pistol grip where the M4's is, so the origin is put 119 mm ahead of the grip
(the grip's front-top at y -118, as on the M4) rather than at the breech face.

Game nodes: Receiver (the stock, barrel, housing and scope body), Bolt (the bolt, its
carrier and the charging handle that rides on it), Trigger, Safety (the cross bolt),
FrontGrip, Magazine, Scope (only the glass: "Ocular" at the back, "Lens" at the front;
the scope's reticle is drawn by the game, so the source's reticle mesh is dropped).
Markers: Muzzle, EjectionPort, SightRear, SightFront.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

SRC = os.path.abspath(sys.argv[1])
OUT = os.path.abspath(sys.argv[2])
OAL = 0.790            # Steyr AUG A1, butt to muzzle
BORE_Z = 0.079         # source bore height
GRIP_FRONT = (-0.006, 0.030)   # source (y, z) of the pistol grip's front-top
GRIP_AT_Y = -0.118     # where that goes (the M4's grip)

bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=SRC)
bpy.context.view_layer.update()
meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]

# Bake every object's world transform into its mesh and drop the hierarchy.
for o in meshes:
    mw = o.matrix_world.copy()
    o.parent = None
    o.data.transform(mw)
    o.matrix_world = Matrix.Identity(4)
for o in list(bpy.context.scene.objects):
    if o.type != "MESH":
        bpy.data.objects.remove(o, do_unlink=True)

ys = [v.co.y for o in meshes for v in o.data.vertices]
S = OAL / (max(ys) - min(ys))
YO = GRIP_FRONT[0] + GRIP_AT_Y / S       # source y that becomes the origin


def N(y, z, x=0.0):
    """Source point (m) -> game point (m): turned round, scaled, bore on the Y axis."""
    return Vector((-x * S, (YO - y) * S, (z - BORE_Z) * S))


T = Matrix.Translation((0.0, YO * S, -BORE_Z * S)) @ Matrix.Rotation(math.pi, 4, "Z") @ Matrix.Scale(S, 4)
for o in meshes:
    o.data.transform(T)
    o.data.update()


def pick(*subs, but=()):
    return [o for o in bpy.context.scene.objects if o.type == "MESH" and any(s in o.name for s in subs) and not any(b in o.name for b in but)]


def join(objs, name):
    if not objs:
        return None
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = name
    ob.data.name = name
    return ob


def set_origin(ob, p):
    ob.data.transform(Matrix.Translation(-p))
    ob.location = p


def empty(name, p, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    e.location = p
    if parent:
        e.parent = parent
    return e


for o in pick("Scope Reticle", "Round 1.003", "Round 1 Bullet 1.003"):     # the drawn reticle; the round in the chamber
    bpy.data.objects.remove(o, do_unlink=True)

bolt = join(pick("Bolt Carrier", "Bolt 1", "Ejector", "Bolt Lock", "Charging Handle"), "Bolt")
mag = join(pick("Magazine", "Round 1"), "Magazine")
trig = join(pick("Trigger"), "Trigger")
safety = join(pick("Safety"), "Safety")
fgrip = join(pick("Front Grip"), "FrontGrip")
ocular = join(pick("Scope Glass 1.001"), "Ocular")
lens = join(pick("Scope Glass 1_"), "Lens")
rest = [o for o in bpy.context.scene.objects if o.type == "MESH" and o not in (bolt, mag, trig, safety, fgrip, ocular, lens)]
receiver = join(rest, "Receiver")

set_origin(trig, N(-0.058, 0.060))        # pivots at the top of the blade
set_origin(fgrip, N(-0.193, 0.050))
set_origin(safety, N(-0.025, 0.055))
mag_top = N(0.100, 0.066)
set_origin(mag, mag_top)
scope = empty("Scope", Vector((0.0, 0.0, 0.0)))
ocular.parent = scope
lens.parent = scope

SCOPE_Z = 0.1485
ocular_back = N(0.070, SCOPE_Z)           # the eyepiece's back edge
muzzle = N(-0.4465, BORE_Z)
empty("Muzzle", muzzle)
empty("EjectionPort", N(0.115, 0.084, -0.024))
empty("SightRear", N(0.064, SCOPE_Z))
empty("SightFront", N(-0.119, SCOPE_Z))
breech = N(0.074, BORE_Z)

stock_x = [abs(v.co.x) for v in receiver.data.vertices if abs(v.co.y - N(0.010, 0.0).y) < 0.012 and abs(v.co.z - N(0, 0.0).z) < 0.012]
dims = {
    "source": "Steyr AUG A1 (Low-Poly) by GoldbergR, CC-BY-4.0",
    "scale": S,
    "overall_length_m": OAL,
    "barrel_m": muzzle.y - breech.y,
    "breech_y": breech.y,
    "muzzle_y": muzzle.y,
    "scope_axis_z": ocular_back.z,
    "ocular_y": ocular_back.y,
    "sight_rear": list(N(0.064, SCOPE_Z)),
    "sight_front": list(N(-0.119, SCOPE_Z)),
    "magazine_top": list(mag_top),
    "grip_width_m": 2.0 * max(stock_x) if stock_x else 0.032,
    "arms_grip": {"front_top": [N(*GRIP_FRONT).y * 1000.0, N(*GRIP_FRONT).z * 1000.0], "angle": 12.0, "depth": 36.0},
    "selector": list(N(-0.025, 0.055, 0.0)),
    "trigger_face": [N(-0.057, 0.033).y, N(-0.057, 0.033).z],
    "vfg": {"y": N(-0.193, 0.0).y * 1000.0, "z_top": N(0.0, 0.047).z * 1000.0, "len": 97.0 * S, "r": 13.0, "rake": 10.0},
    "handguard_y": [N(-0.212, 0).y, N(-0.175, 0).y],
    "rail_top_m": 0.02,
    "forend_center_z_m": N(0.0, 0.0).z,
    "thumb_x_extra": 2.0,
}
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "aug_dims.json"), "w") as fh:
    json.dump(dims, fh, indent=1)
tris = 0
for o in bpy.context.scene.objects:
    if o.type == "MESH":
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
print(f"AUG: {tris} tris, scale {S:.4f}, barrel {dims['barrel_m'] / 0.0254:.1f} in")

bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "aug.glb"), export_format="GLB", export_apply=True, export_yup=True)


def export_mag(path, stretch):
    """The magazine alone, centred on its own box. stretch > 0 lengthens everything more
    than 30 mm below its top along its own axis (the 42-round one)."""
    for o in bpy.context.scene.objects:
        o.select_set(False)
    m = mag.copy()
    m.data = mag.data.copy()
    m.parent = None
    bpy.context.scene.collection.objects.link(m)
    m.data.transform(Matrix.Translation(m.location))
    m.location = (0.0, 0.0, 0.0)
    if stretch:
        low = [v.co for v in m.data.vertices]
        bot = min(low, key=lambda c: c.z)
        axis = (bot - Vector(mag_top)).normalized()
        for v in m.data.vertices:
            d = (v.co - Vector(mag_top)).dot(axis)
            if d > 0.030:
                v.co += axis * (d - 0.030) * stretch
    lo = [min(v.co[i] for v in m.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in m.data.vertices) for i in range(3)]
    m.data.transform(Matrix.Translation(-Vector([(lo[i] + hi[i]) / 2.0 for i in range(3)])))
    m.select_set(True)
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_apply=True, export_yup=True, use_selection=True)
    bpy.data.objects.remove(m, do_unlink=True)


export_mag(os.path.join(OUT, "aug_mag.glb"), 0.0)
export_mag(os.path.join(OUT, "aug_mag42.glb"), 0.42)
print("wrote aug.glb, aug_mag.glb, aug_mag42.glb", json.dumps(dims))
