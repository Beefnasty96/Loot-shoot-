"""Builds the game's M16A2 from the same source model as the M4A1 (assets/weapons/m4a1/source/M4A1_New.blend).

Usage:  python3 m16a2_import.py <source.blend> <asset_dir> [photo.jpg]
Writes <asset_dir>/m16a2.blend, <asset_dir>/m16a2.glb and <asset_dir>/m16a2_dims.json
(grip and handguard geometry, read by arms_build.py m16a2 and used for WeaponDB's rig).

The receivers, grip, trigger group and carry handle are the M4A1's (by Beefnasty96), at the
same scale. What makes it an M16A2 (traced against the user's side photo):
- 20 in barrel. Everything ahead of the middle of the handguard moves forward 5.5 in: the
  front sight base, the front handguard cap, the flash hider. The barrel, gas tube, round
  ribbed handguards and heat shield stretch to meet them: the rifle-length handguard.
- The A2 fixed stock in place of the six-position stock and carbine buffer tube: its side
  outline traced from the photo (39.63 in overall, butt to flash hider), wider at the butt
  than at the receiver, edges chamfered, with the sling swivel under the toe.
- Same game nodes as the M4: Bolt, ChargingHandle, Selector, Trigger, Magazine, RearSight
  (here the fixed carry handle), flash_hider, Handguard. Markers: Muzzle, SightRear, SightFront,
  EjectionPort.

Conventions as in m1911_build.py: +Y muzzle, +Z up, +X right, bore on the Y axis.
glTF export turns this into Godot's -Z forward.
"""
import json
import math
import os
import sys

import bpy
import bmesh
from mathutils import Matrix, Vector

SRC = os.path.abspath(sys.argv[1])
OUT = os.path.abspath(sys.argv[2])

IN = 0.0254
BARREL_M4 = 14.5 * IN       # the source is scaled as for the M4 (same receivers) ...
STRETCH = 5.5 * IN          # ... then the barrel grows to 20 in
BARREL = BARREL_M4 + STRETCH
OAL = 39.63 * IN            # M16A2, butt plate to flash hider

bpy.ops.wm.open_mainfile(filepath=SRC, load_ui=False, use_scripts=False)
scene = bpy.context.scene
O = bpy.data.objects


def world_verts(ob):
    return [ob.matrix_world @ v.co for v in ob.data.vertices]


def bounds(obs):
    vs = [v for ob in obs for v in world_verts(ob)]
    return (Vector((min(v.x for v in vs), min(v.y for v in vs), min(v.z for v in vs))),
            Vector((max(v.x for v in vs), max(v.y for v in vs), max(v.z for v in vs))))


def activate(obs):
    for o in scene.objects:
        o.select_set(False)
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]


def join(names, new_name):
    obs = [O[n] for n in names if n in O]
    activate(obs)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = new_name
    ob.data.name = new_name
    return ob


def apply_modifiers(ob):
    activate([ob])
    for m in list(ob.modifiers):
        bpy.ops.object.modifier_apply(modifier=m.name)


# ------------------------------------------------------------------ clean up
for n in ["M855 - light AP"]:
    if n in O:
        bpy.data.objects.remove(O[n], do_unlink=True)
for ob in list(scene.objects):
    if ob.type == "MESH":
        apply_modifiers(ob)

# ------------------------------------------------------------------ real size
bolt_face = max(v.y for v in world_verts(O["bolt"]))
muzzle_crown = max(v.y for v in world_verts(O["barrel"]))
s = BARREL_M4 / (muzzle_crown - bolt_face)
for ob in scene.objects:
    if ob.parent is None:
        ob.location = ob.location * s
        ob.scale = ob.scale * s
activate([o for o in scene.objects if o.type == "MESH"])
bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)

# ------------------------------------------------------------------ rifle length
# Split in the middle of the handguard: what's ahead moves forward, what spans it stretches.
cap_r = max(v.y for v in world_verts(O["handguard_cap_rear"]))
cap_f = min(v.y for v in world_verts(O["handguard_cap_front"]))
SPLIT = (cap_r + cap_f) / 2.0
for n in ("gas_block", "handguard_cap_front", "flash_hider"):
    O[n].location.y += STRETCH
K = (cap_f + STRETCH - cap_r) / (cap_f - cap_r)
for n in ("barrel", "gas_tube", "handguard_upper", "handguard_lower", "heeatshield"):
    ob = O[n]
    mw = ob.matrix_world
    inv = mw.inverted()
    even = n != "barrel"       # handguards, heat shield, gas tube: stretched evenly cap to cap (ribs stay evenly spaced)
    for v in ob.data.vertices:
        w = mw @ v.co
        if even and cap_r < w.y <= cap_f:
            w.y = cap_r + (w.y - cap_r) * K
        elif (w.y > cap_f) if even else (w.y > SPLIT):
            w.y += STRETCH
        else:
            continue
        v.co = inv @ w
bpy.context.view_layer.update()
fin = bpy.data.materials["finish"]
poly = bpy.data.materials.get("polymer") or O["buttstock"].active_material or fin    # the A2 stock is moulded polymer
for n in ("buttstock", "buffer_tube"):
    bpy.data.objects.remove(O[n], do_unlink=True)
bpy.context.view_layer.update()
y0 = cap_r - 0.001
y1 = cap_f + STRETCH + 0.001
hg_r = max(v.x for v in world_verts(O["handguard_upper"]))   # the round handguard's radius


def mesh_from(name, verts, faces, mat):
    me = bpy.data.meshes.new(name)
    me.from_pydata(verts, [], faces)
    me.update()
    ob = bpy.data.objects.new(name, me)
    scene.collection.objects.link(ob)
    me.materials.append(mat)
    bm = bmesh.new()
    bm.from_mesh(me)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    return ob


# ------------------------------------------------------------------ A2 stock
# Side outline from the photo (480 px = the whole gun; column, row; bore on row 154.5).
PHOTO_PX = 480.0
MMPX = OAL / PHOTO_PX
BORE_ROW = 154.5
STOCK_PX = [(1.0, 145.5), (118.0, 145.5), (118.0, 173.0), (30.0, 198.5), (12.0, 204.0), (4.0, 201.0)]
meshes = [o for o in scene.objects if o.type == "MESH"]
muzzle_y = bounds(meshes)[1].y
butt_y = muzzle_y - OAL
recv_back = min(v.y for v in world_verts(O["lower"]))
front_y = recv_back + 0.0015                        # tucked against the back of the receiver


def stock_pt(c, r):
    y = butt_y + (c / 118.0) * (front_y - butt_y)   # the photo's stock, fitted butt to receiver
    return y, (BORE_ROW - r) * MMPX


def half_w(y):                                       # 1.75 in across at the butt, 1.3 in at the front
    t = (y - butt_y) / (front_y - butt_y)
    return 0.0222 + (0.0165 - 0.0222) * t


pts = [stock_pt(c, r) for c, r in STOCK_PX]
n = len(pts)
# Rounded over the top and under the belly like the real moulding (detail_kit.round_prism,
# which works in mm); the butt and the face against the receiver stay square.
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from detail_kit import round_prism, vertical  # noqa: E402
stock = round_prism("buttstock", [(y * 1000.0, z * 1000.0) for y, z in pts], None, None, poly, 13.0, 7.5, seg=4,
                    keep=vertical, hw=lambda y: half_w(y / 1000.0) * 1000.0)
# The butt plate: a darker cap on the back, and the sling swivel under the toe.
bz0, bz1 = sorted(((pts[0][1] - 0.001) * 1000.0, (pts[-1][1] + 0.001) * 1000.0))
by0 = butt_y * 1000.0
bp = round_prism("ButtPlate", [(by0, bz0), (by0 + 6.0, bz0), (by0 + 6.0, bz1), (by0, bz1)], -22.6, 22.6, fin, 13.0, 7.5, seg=4,
                 keep=vertical)
sw_y, sw_z = stock_pt(24.0, 201.0)
sw = mesh_from("StockSwivel", [(x, y, z) for x in (-0.0016, 0.0016) for y in (sw_y - 0.009, sw_y + 0.009) for z in (sw_z - 0.012, sw_z + 0.001)],
               [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], fin)
hole = mesh_from("SwivelHole", [(x, y, z) for x in (-0.01, 0.01) for y in (sw_y - 0.006, sw_y + 0.006) for z in (sw_z - 0.009, sw_z - 0.003)],
                 [[0, 1, 3, 2], [4, 6, 7, 5], [0, 4, 5, 1], [2, 3, 7, 6], [0, 2, 6, 4], [1, 5, 7, 3]], fin)
m = sw.modifiers.new("Hole", "BOOLEAN")
m.object = hole
m.operation = "DIFFERENCE"
apply_modifiers(sw)
bpy.data.objects.remove(hole, do_unlink=True)
activate([stock, bp, sw])
bpy.ops.object.join()
stock = bpy.context.view_layer.objects.active
stock.name = stock.data.name = "buttstock"
# The round handguards are one part for the game (the hand goes round them).
join(["handguard_upper", "handguard_lower", "heeatshield"], "Handguard")
R = hg_r
lo, hi = bounds([o for o in scene.objects if o.type == "MESH"])

# ------------------------------------------------------------------ game nodes
rlo, rhi = bounds([O["rear_sight"]])
ap_y = (rlo.y + rhi.y) / 2.0          # the flip aperture, before it's joined to the carry handle
join(["bolt_carrier", "bolt"], "Bolt")
# Magazine: our STANAG model (stanag_build.py) in place of the source's, seated where it sat:
# feed lips at the same height, centred front-to-back on the same spot in the well.
src_mag = world_verts(O["magazine"])
mag_top = max(v.z for v in src_mag)
top_band = [v for v in src_mag if v.z > mag_top - 0.02]
mag_y = (min(v.y for v in top_band) + max(v.y for v in top_band)) / 2.0
for n in ("magazine", "follower"):
    bpy.data.objects.remove(O[n], do_unlink=True)
sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import stanag_build  # noqa: E402
stanag = stanag_build.build_stanag(os.path.join(OUT, "textures"))
stanag.location = (0.0, mag_y, mag_top)
join(["carryhandle", "rear_sight_base", "rear_sight"], "RearSight")
O["charging_handle"].name = "ChargingHandle"
O["selector"].name = "Selector"
O["trigger"].name = "Trigger"
O["dustcover"].name = "DustCoverOpen"

# Sight line: rear aperture centre and the front post tip.
gb = [v for v in world_verts(O["gas_block"]) if abs(v.x) < 0.0016]
post = max(gb, key=lambda v: v.z)
sight_z = post.z
# The aperture: the hole in the rear sight leaf. Take the middle of the leaf's vertical extent
# and line it up with the post tip (the sight is zeroed: aperture centre, post tip, target).
rear_sight = Vector((0.0, ap_y, sight_z))
front_sight = Vector((0.0, post.y, sight_z))

root = bpy.data.objects.new("M16A2", None)
scene.collection.objects.link(root)
for ob in list(scene.objects):
    if ob.type == "MESH" and ob.parent is None:
        mw = ob.matrix_world.copy()
        ob.parent = root
        ob.matrix_world = mw
    if ob.type == "MESH":
        for p in ob.data.polygons:
            p.use_smooth = False


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    scene.collection.objects.link(e)
    e.location = loc
    e.parent = root
    return e


meshes = [o for o in scene.objects if o.type == "MESH"]
lo, hi = bounds(meshes)
empty("Muzzle", (0.0, hi.y + 0.001, 0.0))
empty("SightRear", rear_sight)
empty("SightFront", front_sight)
dc = world_verts(O["DustCoverOpen"])
empty("EjectionPort", (0.024, sum(v.y for v in dc) / len(dc), 0.004))


# ------------------------------------------------------------------ measurements
def ray(origin, direction):
    hit, loc, n, idx, ob, _ = scene.ray_cast(bpy.context.evaluated_depsgraph_get(), origin, direction)
    return loc if hit and ob.name == "grip" else None


def trigger_face():
    """(y, z) of the front of the trigger blade, where the finger pad goes."""
    tv = [v for v in world_verts(O["Trigger"]) if abs(v.z - (TRIG_Z)) < 0.003]
    return [max(v.y for v in tv), TRIG_Z]


TRIG_Z = min(v.z for v in world_verts(O["Trigger"])) + 0.011   # a finger's width up from the tip of the blade
bpy.context.view_layer.update()
grip_pts = []
glo, ghi = bounds([O["grip"]])
for k in range(1, 10):
    z = ghi.z - (ghi.z - glo.z) * k / 10.0
    f = ray(Vector((0, glo.y + 0.12, z)), Vector((0, -1, 0)))
    b = ray(Vector((0, glo.y - 0.05, z)), Vector((0, 1, 0)))
    if f and b:
        grip_pts.append((z, f.y, b.y))
top, bot = grip_pts[1], grip_pts[-2]
angle = math.degrees(math.atan2(top[1] - bot[1], top[0] - bot[0]))   # lean of the front strap from vertical
mag_lo, mag_hi = bounds([O["Magazine"]])
no_mag = [o for o in meshes if o.name != "Magazine"]
nlo, nhi = bounds(no_mag)
flat = [o for o in meshes if o.name not in ("Magazine", "RearSight")]
flo, fhi = bounds(flat)
dims = {
    "scale": s,
    "overall_length_in": (hi.y - lo.y) / IN,
    "barrel_in": BARREL / IN,
    "height_with_mag_in": (hi.z - lo.z) / IN, "height_no_mag_in": (nhi.z - nlo.z) / IN,
    "height_flattop_no_mag_in": (fhi.z - flo.z) / IN,
    "width_in": (hi.x - lo.x) / IN,
    "rail_top_m": R, "handguard_y": [y0, y1],
    "sight_rear": list(rear_sight), "sight_front": list(front_sight), "sight_height_in": sight_z / IN,
    "grip_front_top": [top[1], top[0]], "grip_front_bottom": [bot[1], bot[0]],
    "grip_depth_m": sum(p[1] - p[2] for p in grip_pts[1:-1]) / max(1, len(grip_pts) - 2),
    "grip_angle_deg": angle, "grip_bottom_z": glo.z, "grip_width_m": ghi.x - glo.x,
    "trigger": list(bounds([O["Trigger"]])[0]) + list(bounds([O["Trigger"]])[1]),
    "magazine": [list(mag_lo), list(mag_hi)],
    "selector": list(O["Selector"].matrix_world.translation),
    "trigger_face": trigger_face(),
}
os.makedirs(OUT, exist_ok=True)
with open(os.path.join(OUT, "m16a2_dims.json"), "w") as fh:
    json.dump(dims, fh, indent=1)
for k, v in dims.items():
    print(f"  {k}: {v}")
total = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in meshes)
print(f"  TOTAL tris {total}")

blend = os.path.join(OUT, "m16a2.blend")
bpy.ops.wm.save_as_mainfile(filepath=blend)
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "m16a2.glb"), export_format="GLB", export_apply=True, export_yup=True)
print("wrote", blend, "and m16a2.glb")
