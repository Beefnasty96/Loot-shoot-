"""Builds wearable test gear that fits the base body.

Usage:  python3 gear_build.py <body.blend> <gear_dir> [id ...]
Writes <gear_dir>/<id>/<id>.glb and <id>_detail.png for each item (or just the ids given).

Two kinds of gear:
- SKINNED (clothes): made from the body's own surface (selected regions + height
  limits), pushed outward along the normals. They keep the body's bone weights,
  so they bend exactly like the body. Exported with the skeleton.
- RIGID (hats, bags): modelled in rest-pose world space, exported without a
  skeleton. The game attaches them to a bone (Head, UpperChest...).

Each item gets a small detail texture: R = shading/seams (multiplied by the
item's main colour), G = secondary mask (soles, cuffs, straps; second colour).
Every vertex also carries its rest-pose position as vertex colour (x, y, z mapped
into 0-1: see bake_rest), so the cloth shader can draw camo, plaid and stripes that
stay put on the cloth as the body moves.
"""
import math
import os
import sys

import bpy  # must come first
import bmesh
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import body_build as bb  # noqa: E402  (rasterizer)

BODY = os.path.abspath(sys.argv[1])
OUT = os.path.abspath(sys.argv[2])
TEX_SIZE = 256

# id, regions to copy, (z_min, z_max) face-centre limits, inflate (m), (|x| min, |x| max) limits
SKINNED = [
    ("tshirt", ["torso", "upper_arms", "hips"], (0.90, 1.58), 0.007, None),
    ("jacket", ["torso", "upper_arms", "forearms", "hips"], (0.86, 1.58), 0.016, (0.0, 0.68)),
    ("pants", ["hips", "thighs", "shins", "torso"], (0.10, 1.03), 0.009, None),
    ("boots", ["feet", "shins"], (-1.0, 0.27), 0.012, None),
    ("gloves", ["hands", "forearms"], (-1.0, 9.0), 0.0035, (0.63, 9.0)),
    ("beanie", ["head"], (1.715, 9.0), 0.010, None),
    ("vest", ["torso"], (1.04, 1.46), 0.032, (0.0, 0.19)),
]


def rng_noise(n, seed, s=0.03):
    return np.random.default_rng(seed).normal(0, s, n)


# ----------------------------------------------------------------- detail painters (P: (N,3), n: normal)

def paint_tshirt(P, n):
    x, y, z = P.T
    r = 0.82 + 0.12 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 1, 0.015)
    r -= 0.18 * (np.abs(z - 1.455) < 0.008)                     # collar rib
    r -= 0.15 * (np.abs(np.abs(x) - 0.43) < 0.006)              # sleeve hems
    r -= 0.12 * (z < 0.915)                                      # bottom hem
    return np.stack([np.clip(r, 0, 1), np.zeros(len(P))], 1)


def paint_jacket(P, n):
    x, y, z = P.T
    r = 0.78 + 0.15 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 2, 0.02)
    front = y < -0.05
    r -= 0.25 * (front & (np.abs(x) < 0.006) & (z > 0.9))       # zip line
    r -= 0.15 * (front & (np.abs(np.abs(x) - 0.08) < 0.004) & (z > 1.0) & (z < 1.12))   # pocket flaps
    r -= 0.12 * (np.abs(np.abs(x) - 0.43) < 0.005)              # elbow seams
    g = ((z < 0.885) | (np.abs(x) > 0.64) | (z > 1.5)).astype(np.float32)  # hem, cuffs, collar
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_pants(P, n):
    x, y, z = P.T
    r = 0.80 + 0.12 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 3, 0.02)
    r -= 0.2 * (np.abs(x) < 0.006) * (z > 0.8)                  # fly / centre seam
    side = np.abs(np.abs(x) - 0.2) < 0.012
    r -= 0.12 * ((np.abs(y) < 0.01) & (z < 0.9))                # outer leg seams
    pocket = (np.abs(np.abs(x) - 0.17) < 0.05) & (np.abs(z - 0.62) < 0.07) & (np.abs(y) < 0.06)
    r -= 0.1 * pocket * (np.abs(z - 0.69) < 0.006)              # cargo pocket flap line
    g = (z > 0.98).astype(np.float32)                            # waistband
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_boots(P, n):
    x, y, z = P.T
    r = 0.75 + 0.2 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 4, 0.02)
    r -= 0.2 * (np.abs(z - 0.25) < 0.008)                       # top cuff
    laces = (y < -0.04) & (z > 0.05) & (z < 0.24) & (np.abs((z * 400) % 2 - 1) < 0.35)
    r -= 0.25 * laces
    g = (z < 0.028).astype(np.float32)                           # sole
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_gloves(P, n):
    x, y, z = P.T
    r = 0.8 + 0.15 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 5, 0.02)
    g = ((np.abs(x) > 0.735) & (np.abs(x) < 0.81) & (n[2] > 0.3)).astype(np.float32)  # knuckle pad
    r -= 0.15 * (np.abs(np.abs(x) - 0.665) < 0.006)             # cuff strap
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_beanie(P, n):
    x, y, z = P.T
    rib = 0.06 * np.sin(np.arctan2(y + 0.045, x) * 40)
    r = 0.8 + rib + rng_noise(len(P), 6, 0.02)
    g = (z < 1.755).astype(np.float32)                           # folded cuff
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_vest(P, n):
    x, y, z = P.T
    r = 0.78 + 0.15 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 7, 0.02)
    rows = (np.abs((z * 40) % 1 - 0.5) < 0.08) & (np.abs(x) < 0.15)  # MOLLE webbing rows
    r -= 0.2 * rows
    g = ((y < -0.1) & (np.abs(x) < 0.12) & (z > 1.08) & (z < 1.22)).astype(np.float32)  # mag pouches
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_cap(P, n):
    x, y, z = P.T
    r = 0.8 + 0.12 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 8, 0.02)
    seams = np.abs(np.sin(np.arctan2(y + 0.045, x) * 3)) < 0.06
    r -= 0.18 * seams * (z > 1.76)
    g = (y < -0.15).astype(np.float32)                           # brim
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_backpack(P, n):
    x, y, z = P.T
    r = 0.78 + 0.15 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 9, 0.02)
    r -= 0.25 * ((np.abs(z - 1.32) < 0.006) & (y > 0.3))        # top pocket zip
    g = ((y < 0.15) | (np.abs(x) > 0.165)).astype(np.float32)    # straps + side pockets
    return np.stack([np.clip(r, 0, 1), g], 1)


def paint_carrier(P, n):
    """Plate carriers: MOLLE rows across the plate bags; G = the shoulder pads (second colour)."""
    x, y, z = P.T
    r = 0.8 + 0.12 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), 10, 0.02)
    bag = (np.abs(x) < 0.14) & (z > 1.12) & (z < 1.5)
    r -= 0.22 * bag * (np.abs((z * 39.4) % 1 - 0.5) < 0.09) * (np.abs(n[1]) > 0.6)   # 1 in rows of webbing
    r -= 0.18 * (np.abs(np.abs(x) - 0.137) < 0.004) * bag                            # bag edge seams
    g = ((z > 1.488) & (np.abs(x) > 0.05)).astype(np.float32)          # shoulder pads (second colour)
    return np.stack([np.clip(r, 0, 1), g], 1)


PAINTERS = {"tshirt": paint_tshirt, "jacket": paint_jacket, "pants": paint_pants, "boots": paint_boots,
            "gloves": paint_gloves, "beanie": paint_beanie, "vest": paint_vest, "cap": paint_cap, "backpack": paint_backpack,
            "plate_carrier": paint_carrier, "plate_carrier_lp": paint_carrier}


# ----------------------------------------------------------------- build helpers

def select_only(*objs):
    for o in bpy.context.scene.objects:
        o.select_set(False)
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]


def smart_uv(ob):
    select_only(ob)
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.02)
    bpy.ops.object.mode_set(mode="OBJECT")


def write_detail(ob, item_id):
    painter = PAINTERS[item_id]
    old = bb.paint
    bb.paint = lambda P, n: np.concatenate([painter(P, n), np.zeros((len(P), 6), np.float32)], 1)
    img = bb.rasterize([ob], TEX_SIZE)
    bb.paint = old
    rgba = np.zeros((TEX_SIZE, TEX_SIZE, 4), np.float32)
    rgba[..., 0] = img[..., 0]
    rgba[..., 1] = img[..., 1]
    rgba[..., 2] = img[..., 0]
    rgba[..., 3] = 1.0
    folder = os.path.join(OUT, item_id)
    os.makedirs(folder, exist_ok=True)
    bb.save_rgba(rgba, os.path.join(folder, f"{item_id}_detail.png"))


def make_material(item_id):
    m = bpy.data.materials.new(f"{item_id}_mat")
    m.use_nodes = True
    return m


def build_skinned(rig, item_id, regions, zlim, inflate, xlim, keep=None):
    parts = []
    for r in regions:
        src = bpy.data.objects.get(f"Body_{r}")
        if src is None:
            continue
        dup = src.copy()
        dup.data = src.data.copy()
        bpy.context.scene.collection.objects.link(dup)
        parts.append(dup)
    select_only(*parts)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = item_id
    ob.data.name = item_id
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    kill = [f for f in bm.faces if not (zlim[0] <= f.calc_center_median().z <= zlim[1])
            or (xlim is not None and not (xlim[0] <= abs(f.calc_center_median().x) <= xlim[1]))
            or (keep is not None and not keep(f.calc_center_median()))]
    bmesh.ops.delete(bm, geom=kill, context="FACES")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * inflate
    if item_id in ("boots", "sneakers", "tac_boots"):
        for v in bm.verts:
            if v.co.z < 0.02:
                v.co.z = -0.004  # flat sole slightly below the foot
    bm.to_mesh(ob.data)
    bm.free()
    ob.data.materials.clear()
    ob.data.materials.append(make_material(item_id))
    for p in ob.data.polygons:
        p.use_smooth = False
    smart_uv(ob)
    return ob


def build_cap():
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=10, v_segments=6, radius=1.0)
    bmesh.ops.delete(bm, geom=[v for v in bm.verts if v.co.z < -0.05], context="VERTS")
    for v in bm.verts:
        v.co = Vector((v.co.x * 0.093, v.co.y * 0.112 - 0.045, max(v.co.z, 0.0) * 0.085 + 1.742))
    # Brim: a flat curved plate at the front.
    brim = []
    for i in range(6):
        a = math.radians(-70 + i * 28)
        inner = Vector((math.sin(a) * 0.09, -0.045 - math.cos(a) * 0.108, 1.745))
        outer = Vector((math.sin(a) * 0.1, -0.045 - math.cos(a) * 0.19, 1.735))
        brim.append((bm.verts.new(inner), bm.verts.new(outer)))
    for i in range(5):
        bm.faces.new([brim[i][0], brim[i + 1][0], brim[i + 1][1], brim[i][1]])
    bmesh.ops.holes_fill(bm, edges=[e for e in bm.edges if e.is_boundary and all(v.co.z > 1.74 and v.co.y > -0.15 for v in e.verts)], sides=0)
    me = bpy.data.meshes.new("cap")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("cap", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(make_material("cap"))
    smart_uv(ob)
    return ob


def build_backpack():
    bm = bmesh.new()

    def box(x0, x1, y0, y1, z0, z1, bevel=0.0):
        r = bmesh.ops.create_cube(bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
        if bevel:
            bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v in vs for v in e.verts)], offset=bevel, segments=1, affect="EDGES")

    box(-0.16, 0.16, 0.15, 0.33, 0.98, 1.45, 0.03)          # main bag
    box(-0.13, 0.13, 0.30, 0.38, 1.04, 1.28, 0.02)          # front pocket
    box(0.16, 0.2, 0.18, 0.3, 1.0, 1.2, 0.01)               # side pockets
    box(-0.2, -0.16, 0.18, 0.3, 1.0, 1.2, 0.01)
    for s in (1, -1):                                       # shoulder straps over the top and down the chest
        box(s * 0.07, s * 0.12, 0.0, 0.16, 1.45, 1.49)
        box(s * 0.07, s * 0.12, -0.14, -0.11, 1.12, 1.47)
        box(s * 0.07, s * 0.12, -0.11, 0.0, 1.44, 1.49)
    me = bpy.data.meshes.new("backpack")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("backpack", me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(make_material("backpack"))
    for p in me.polygons:
        p.use_smooth = False
    smart_uv(ob)
    return ob


# Plate carriers. The chest plane of the base body: front y -0.133, back y +0.150 (z 1.15-1.47).
FRONT_Y = -0.136
BACK_Y = 0.152


def build_carrier(rig, item_id, full):
    """A plate carrier: front and back plate bags (flat, square-edged boxes that ride the
    Chest bone, sized for 10 x 12 in plates), shoulder straps and a cummerbund made from
    the body's own surface (so they bend with it). `full`: three rifle-magazine pouches
    and an admin pouch on the front, a wider cummerbund; otherwise a slick low-profile
    carrier."""
    # Straps and cummerbund: torso faces, pushed out.
    src = bpy.data.objects["Body_torso"]
    band = src.copy()
    band.data = src.data.copy()
    bpy.context.scene.collection.objects.link(band)
    cz = (1.10, 1.25) if full else (1.13, 1.21)
    bm = bmesh.new()
    bm.from_mesh(band.data)

    def keep(c):
        strap = c.z > 1.42 and 0.05 < abs(c.x) < 0.13
        cumm = cz[0] < c.z < cz[1] and abs(c.x) > 0.1
        return strap or cumm
    bmesh.ops.delete(bm, geom=[f for f in bm.faces if not keep(f.calc_center_median())], context="FACES")
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=1e-4)
    bm.normal_update()
    for v in bm.verts:
        v.co += v.normal * 0.018
    bm.to_mesh(band.data)
    bm.free()
    # Plate bags and pouches: boxes, all on the Chest bone.
    bm = bmesh.new()

    def box(x0, x1, y0, y1, z0, z1, bevel=0.004):
        r = bmesh.ops.create_cube(bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
        if bevel:
            bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v in vs for v in e.verts)], offset=bevel, segments=1, affect="EDGES")

    t = 0.042 if full else 0.034                               # bag thickness (plate + cordura)
    box(-0.138, 0.138, FRONT_Y - t, FRONT_Y, 1.14, 1.485)      # front plate bag
    box(-0.138, 0.138, BACK_Y, BACK_Y + t, 1.13, 1.475)        # back plate bag
    if full:
        for cx in (-0.078, 0.0, 0.078):                        # rifle magazine pouches
            box(cx - 0.034, cx + 0.034, FRONT_Y - t - 0.04, FRONT_Y - t + 0.002, 1.14, 1.29, 0.005)
        box(-0.07, 0.07, FRONT_Y - t - 0.022, FRONT_Y - t + 0.002, 1.31, 1.4, 0.004)   # admin pouch
        box(-0.12, 0.12, BACK_Y + t - 0.002, BACK_Y + t + 0.012, 1.42, 1.465)        # drag handle
    me = bpy.data.meshes.new(item_id + "_bags")
    bm.to_mesh(me)
    bm.free()
    bags = bpy.data.objects.new(item_id + "_bags", me)
    bpy.context.scene.collection.objects.link(bags)
    grp = bags.vertex_groups.new(name="Chest")
    grp.add(list(range(len(me.vertices))), 1.0, "REPLACE")
    select_only(band, bags)
    bpy.ops.object.join()
    ob = bpy.context.view_layer.objects.active
    ob.name = ob.data.name = item_id
    ob.data.materials.clear()
    ob.data.materials.append(make_material(item_id))
    for p in ob.data.polygons:
        p.use_smooth = False
    smart_uv(ob)
    return ob


# ================================================================= more clothing
# Painters: R = shading and seams, G = second-colour mask. Positions are rest-pose metres.

def _shade(P, n, seed, base=0.8, s=0.02):
    return base + 0.13 * (n[2] * 0.5 + 0.5) + rng_noise(len(P), seed, s)


def _out(r, g=None):
    if g is None:
        g = np.zeros(len(r))
    return np.stack([np.clip(r, 0, 1), np.asarray(g, np.float32)], 1)


def paint_longsleeve(P, n):
    x, y, z = P.T
    r = _shade(P, n, 21, 0.82, 0.015)
    r -= 0.16 * (np.abs(z - 1.455) < 0.008) + 0.12 * (z < 0.915)
    r -= 0.14 * (np.abs(np.abs(x) - 0.2) < 0.005)                 # shoulder seams
    return _out(r, np.abs(x) > 0.62)                              # rib cuffs


def paint_tank_top(P, n):
    x, y, z = P.T
    r = _shade(P, n, 22, 0.83, 0.015)
    r -= 0.15 * (z < 0.915)
    return _out(r, (z > 1.44) & (np.abs(x) < 0.12) & (y < 0))     # neckline binding


def paint_flannel(P, n):
    x, y, z = P.T
    r = _shade(P, n, 23, 0.82, 0.02)
    front = y < -0.05
    r -= 0.2 * (front & (np.abs(x) < 0.008) & (z > 0.88))          # button placket
    r -= 0.3 * (front & (np.abs(x) < 0.01) & (np.abs((z * 12.5) % 1 - 0.5) < 0.06) & (z > 0.95))   # buttons
    r -= 0.14 * (front & (np.abs(np.abs(x) - 0.08) < 0.035) & (np.abs(z - 1.32) < 0.004))        # chest pocket tops
    r -= 0.1 * (np.abs(np.abs(x) - 0.2) < 0.005)
    return _out(r, ((z > 1.47) & (np.abs(x) < 0.1)) | (np.abs(x) > 0.6))   # collar, cuffs


def paint_buttonup(P, n):
    x, y, z = P.T
    r = _shade(P, n, 24, 0.84, 0.012)
    front = y < -0.05
    r -= 0.18 * (front & (np.abs(x) < 0.008) & (z > 0.88))
    r -= 0.3 * (front & (np.abs(x) < 0.01) & (np.abs((z * 12.5) % 1 - 0.5) < 0.06) & (z > 0.95))
    r -= 0.12 * (front & (np.abs(x - 0.08) < 0.035) & (np.abs(z - 1.33) < 0.004))
    r -= 0.12 * (np.abs(np.abs(x) - 0.38) < 0.006)                 # sleeve hems
    return _out(r, (z > 1.47) & (np.abs(x) < 0.1))                # collar


def paint_combat_shirt(P, n):
    x, y, z = P.T
    r = _shade(P, n, 25, 0.82, 0.02)
    r -= 0.15 * (np.abs(np.abs(x) - 0.2) < 0.005)
    r -= 0.18 * ((np.abs(np.abs(x) - 0.3) < 0.03) & (np.abs(z - 1.47) < 0.003))   # shoulder pocket flaps
    r -= 0.2 * ((np.abs(x) < 0.006) & (z > 1.4) & (y < 0))         # quarter zip
    return _out(r, np.abs(x) < 0.2)                               # plain body (sleeves carry the pattern)


def paint_hoodie(P, n):
    x, y, z = P.T
    r = _shade(P, n, 26, 0.8, 0.02)
    front = y < -0.05
    pocket = front & (np.abs(x) < 0.12) & (z > 0.93) & (z < 1.1)
    r -= 0.16 * (pocket & ((np.abs(z - 1.1) < 0.005) | (np.abs(np.abs(x) - 0.12) < 0.005)))
    r -= 0.3 * (front & (np.abs(np.abs(x) - 0.03) < 0.004) & (z > 1.3) & (z < 1.47))   # drawstrings
    r -= 0.12 * (np.abs(np.abs(x) - 0.2) < 0.005)
    return _out(r, (z < 0.9) | (np.abs(x) > 0.62))                # ribbed hem and cuffs


def paint_windbreaker(P, n):
    x, y, z = P.T
    r = _shade(P, n, 27, 0.8, 0.015)
    front = y < -0.05
    r -= 0.25 * (front & (np.abs(x) < 0.005) & (z > 0.88))
    r -= 0.14 * (front & (np.abs(np.abs(x) - 0.11) < 0.004) & (z > 0.95) & (z < 1.08))
    return _out(r, (z > 1.2) & (z < 1.33))                        # colour-block chest band


def paint_puffer(P, n):
    x, y, z = P.T
    r = _shade(P, n, 28, 0.84, 0.012)
    r -= 0.3 * (np.abs((z * 12.0) % 1 - 0.5) < 0.05)               # baffles
    r -= 0.3 * ((np.abs(x) > 0.2) & (np.abs((np.abs(x) * 12.0) % 1 - 0.5) < 0.05))
    r -= 0.25 * ((y < -0.05) & (np.abs(x) < 0.005))
    return _out(r, (z < 0.9) | (np.abs(x) > 0.63) | ((z > 1.5) & (np.abs(x) < 0.1)))


def paint_softshell(P, n):
    x, y, z = P.T
    r = _shade(P, n, 29, 0.8, 0.015)
    front = y < -0.05
    r -= 0.25 * (front & (np.abs(x) < 0.005) & (z > 0.88))
    r -= 0.18 * (front & (np.abs(np.abs(x) - 0.08) < 0.004) & (z > 1.22) & (z < 1.34))   # chest zips
    r -= 0.16 * ((np.abs(np.abs(x) - 0.3) < 0.035) & (np.abs(z - 1.46) < 0.004))           # sleeve pockets
    return _out(r, ((z > 1.48) & (np.abs(x) < 0.1)) | (np.abs(x) > 0.64))


def paint_work_jacket(P, n):
    x, y, z = P.T
    r = _shade(P, n, 30, 0.78, 0.025)
    r -= 0.06 * (np.abs((x * 300 + z * 300) % 2 - 1) < 0.3)        # duck canvas weave
    front = y < -0.05
    r -= 0.25 * (front & (np.abs(x) < 0.006) & (z > 0.88))
    r -= 0.16 * (front & (np.abs(x - 0.08) < 0.04) & (np.abs(z - 1.3) < 0.004))
    r -= 0.16 * (front & (np.abs(np.abs(x) - 0.1) < 0.05) & (np.abs(z - 1.06) < 0.004))
    return _out(r, (z > 1.49) & (np.abs(x) < 0.1))                # corduroy collar


def paint_coveralls(P, n):
    x, y, z = P.T
    r = _shade(P, n, 31, 0.8, 0.02)
    front = y < -0.05
    r -= 0.25 * (front & (np.abs(x) < 0.006) & (z > 0.8))
    r -= 0.16 * (front & (np.abs(np.abs(x) - 0.09) < 0.04) & (np.abs(z - 1.3) < 0.004))
    r -= 0.12 * ((np.abs(y) < 0.01) & (z < 0.9))
    r -= 0.12 * (np.abs(z - 0.97) < 0.006)                         # waist seam
    return _out(r, ((np.abs(z - 0.97) < 0.02) | ((z > 1.5) & (np.abs(x) < 0.1))))   # belt band, collar


def paint_hivis(P, n):
    x, y, z = P.T
    r = _shade(P, n, 32, 0.86, 0.01)
    r -= 0.06 * (np.abs((x * 500) % 2 - 1) < 0.4) * (np.abs((z * 500) % 2 - 1) < 0.4)   # mesh
    band = (np.abs(z - 1.08) < 0.022) | (np.abs(z - 1.22) < 0.022) | ((np.abs(np.abs(x) - 0.1) < 0.02) & (z > 1.24))
    return _out(r, band)                                          # reflective tape


def paint_jeans(P, n):
    x, y, z = P.T
    r = _shade(P, n, 33, 0.8, 0.03)
    r -= 0.07 * (np.abs((x * 400 - z * 400) % 2 - 1) < 0.35)       # twill
    r += 0.1 * ((y < -0.05) & (np.abs(z - 0.75) < 0.12)) * (rng_noise(len(P), 34, 0.5) > 0)  # wear on the thighs
    r -= 0.2 * (np.abs(x) < 0.006) * (z > 0.85)
    r -= 0.14 * ((np.abs(y) < 0.01) & (z < 0.95))
    back = (y > 0.05) & (np.abs(np.abs(x) - 0.09) < 0.05) & (z > 0.84) & (z < 0.98)
    r -= 0.14 * back * ((np.abs(np.abs(x) - 0.09) > 0.045) | (z < 0.845))
    return _out(r, (z > 0.98) | ((np.abs(y) < 0.004) & (z < 0.95)))     # waistband, side stitching


def paint_shorts(P, n):
    x, y, z = P.T
    r = _shade(P, n, 35, 0.8, 0.02)
    r -= 0.2 * (np.abs(x) < 0.006) * (z > 0.85)
    r -= 0.12 * ((np.abs(np.abs(x) - 0.17) < 0.05) & (np.abs(z - 0.62) < 0.004) & (np.abs(y) < 0.06))
    r -= 0.15 * (z < 0.49)
    return _out(r, z > 0.98)


def paint_sweatpants(P, n):
    x, y, z = P.T
    r = _shade(P, n, 36, 0.82, 0.02)
    r -= 0.12 * ((np.abs(y) < 0.01) & (z < 0.95))
    r -= 0.3 * ((np.abs(np.abs(x) - 0.03) < 0.004) & (z > 0.94) & (y < 0))   # drawstring
    return _out(r, (z > 0.98) | (z < 0.15))                       # waistband, cuffs


def paint_combat_pants(P, n):
    x, y, z = P.T
    r = _shade(P, n, 37, 0.8, 0.02)
    r -= 0.2 * (np.abs(x) < 0.006) * (z > 0.8)
    r -= 0.12 * ((np.abs(y) < 0.01) & (z < 0.9))
    r -= 0.12 * ((np.abs(np.abs(x) - 0.17) < 0.05) & (np.abs(z - 0.69) < 0.006) & (np.abs(y) < 0.06))
    knee = (y < -0.03) & (np.abs(z - 0.5) < 0.07)
    return _out(r, knee | (z > 0.98))                             # knee pads, waistband


def paint_sneakers(P, n):
    x, y, z = P.T
    r = _shade(P, n, 38, 0.82, 0.015)
    r -= 0.25 * ((y < -0.04) & (z > 0.05) & (np.abs((z * 400) % 2 - 1) < 0.35) & (np.abs(np.abs(x) - 0.19) < 0.03))
    r -= 0.15 * (np.abs(z - 0.115) < 0.006)
    return _out(r, z < 0.035)                                     # white rubber sole


def paint_tac_boots(P, n):
    x, y, z = P.T
    r = _shade(P, n, 39, 0.76, 0.02)
    r -= 0.25 * ((y < -0.03) & (z > 0.05) & (z < 0.31) & (np.abs((z * 300) % 2 - 1) < 0.35))
    r -= 0.12 * (np.abs(z - 0.1) < 0.006)
    return _out(r, (z < 0.032) | ((z > 0.04) & (z < 0.1) & (y < -0.1)))   # sole, toe cap


def paint_balaclava(P, n):
    x, y, z = P.T
    r = 0.82 + 0.06 * np.sin(z * 900) * 0.3 + rng_noise(len(P), 40, 0.02)
    return _out(r)


def paint_bandana(P, n):
    x, y, z = P.T
    r = _shade(P, n, 41, 0.84, 0.02)
    dots = (np.abs((x * 70) % 1 - 0.5) < 0.12) & (np.abs((z * 70) % 1 - 0.5) < 0.12)
    return _out(r, dots | (z < 1.53))                             # paisley-ish dots, hem


def paint_belt(P, n):
    x, y, z = P.T
    r = _shade(P, n, 42, 0.78, 0.02)
    r -= 0.12 * ((np.abs(z - 0.981) < 0.002) | (np.abs(z - 1.024) < 0.002))   # stitching
    return _out(r, (y < -0.1) & (np.abs(x) < 0.025))              # buckle


def paint_battle_belt(P, n):
    x, y, z = P.T
    r = _shade(P, n, 43, 0.78, 0.02)
    r -= 0.2 * (np.abs((x * 40) % 1 - 0.5) < 0.08) * (np.abs(n[2]) < 0.6)   # MOLLE slots
    return _out(r, (y < -0.11) & (np.abs(x) < 0.03))              # cobra buckle


def paint_hat(P, n, seed, band_z):
    x, y, z = P.T
    r = _shade(P, n, seed, 0.82, 0.02)
    return _out(r, np.abs(z - band_z) < 0.012)


PAINTERS.update({
    "longsleeve": paint_longsleeve, "tank_top": paint_tank_top, "flannel": paint_flannel, "buttonup": paint_buttonup,
    "combat_shirt": paint_combat_shirt, "hoodie": paint_hoodie, "windbreaker": paint_windbreaker, "puffer": paint_puffer,
    "softshell": paint_softshell, "work_jacket": paint_work_jacket, "coveralls": paint_coveralls, "hivis": paint_hivis,
    "jeans": paint_jeans, "shorts": paint_shorts, "sweatpants": paint_sweatpants, "combat_pants": paint_combat_pants,
    "sneakers": paint_sneakers, "tac_boots": paint_tac_boots, "balaclava": paint_balaclava, "bandana": paint_bandana,
    "belt": paint_belt, "battle_belt": paint_battle_belt,
    "boonie": lambda P, n: paint_hat(P, n, 44, 1.755), "hardhat": lambda P, n: _out(_shade(P, n, 45, 0.88, 0.01), (P[:, 2] < 1.752)),
    "sunglasses": lambda P, n: _out(0.85 + rng_noise(len(P), 46, 0.01), np.abs(P[:, 1] + 0.152) < 0.006),
    "shooting_glasses": lambda P, n: _out(0.9 + rng_noise(len(P), 47, 0.01), P[:, 1] > -0.13),
})

# Torso layers: inner shirts 0.006-0.010, outer 0.015-0.032, hi-vis vest 0.036 on top.
ARMS_LONG = (0.0, 0.66)
TOP = ["torso", "upper_arms", "forearms", "hips"]
LEGS = ["hips", "thighs", "shins", "torso"]
MORE = [
    # id, regions, (z min, z max), inflate, |x| limits, keep(face centre)
    ("longsleeve", TOP, (0.90, 1.58), 0.007, ARMS_LONG, None),
    ("tank_top", ["torso", "hips"], (0.90, 1.53), 0.006, None, lambda c: not (c.z > 1.38 and abs(c.x) > 0.13)),
    ("flannel", TOP, (0.86, 1.58), 0.010, ARMS_LONG, None),
    ("buttonup", ["torso", "upper_arms", "hips"], (0.88, 1.58), 0.009, (0.0, 0.38), None),
    ("combat_shirt", TOP, (0.90, 1.58), 0.009, (0.0, 0.67), None),
    ("hoodie", TOP, (0.84, 1.58), 0.017, (0.0, 0.67), None),
    ("windbreaker", TOP, (0.86, 1.58), 0.015, (0.0, 0.68), None),
    ("puffer", TOP, (0.88, 1.58), 0.030, ARMS_LONG, None),
    ("softshell", TOP, (0.86, 1.58), 0.015, (0.0, 0.68), None),
    ("work_jacket", TOP, (0.84, 1.58), 0.019, (0.0, 0.67), None),
    ("coveralls", ["torso", "upper_arms", "forearms", "hips", "thighs", "shins"], (0.09, 1.58), 0.021, (0.0, 0.67), None),
    ("hivis", ["torso"], (1.0, 1.52), 0.036, None, lambda c: not (c.z > 1.42 and abs(c.x) > 0.15)),
    ("jeans", LEGS, (0.10, 1.03), 0.008, None, None),
    ("shorts", ["hips", "thighs", "torso"], (0.47, 1.03), 0.010, None, None),
    ("sweatpants", LEGS, (0.09, 1.03), 0.012, None, None),
    ("combat_pants", LEGS, (0.10, 1.03), 0.011, None, None),
    ("sneakers", ["feet"], (-1.0, 0.12), 0.010, None, None),
    ("tac_boots", ["feet", "shins"], (-1.0, 0.33), 0.013, None, None),
    ("balaclava", ["head", "neck"], (1.50, 1.84), 0.006, None,
        lambda c: not (c.y < -0.08 and 1.672 < c.z < 1.752 and abs(c.x) < 0.08)),   # eye window
    ("bandana", ["head", "neck"], (1.52, 1.685), 0.011, None, lambda c: c.y < 0.0),
    ("belt", ["hips"], (0.975, 1.03), 0.016, None, None),
    ("battle_belt", ["hips"], (0.955, 1.05), 0.024, None, None),
]


def _boxes_on(name, bone, boxes, bevel=0.004):
    """Square-edged boxes (x0, x1, y0, y1, z0, z1) that ride one bone, as a mesh with that vertex group."""
    bm = bmesh.new()
    for x0, x1, y0, y1, z0, z1 in boxes:
        r = bmesh.ops.create_cube(bm, size=1.0)
        vs = r["verts"]
        for v in vs:
            v.co = Vector(((x0 + x1) / 2 + v.co.x * (x1 - x0), (y0 + y1) / 2 + v.co.y * (y1 - y0), (z0 + z1) / 2 + v.co.z * (z1 - z0)))
        if bevel:
            bmesh.ops.bevel(bm, geom=[e for e in bm.edges if all(v in vs for v in e.verts)], offset=bevel, segments=1, affect="EDGES")
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.vertex_groups.new(name=bone).add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return ob


def _hood_roll():
    """The hood down: a thick roll lying round the back of the neck (on UpperChest)."""
    bm = bmesh.new()
    rings = []
    for i in range(9):
        a = math.radians(-115 + i * 230 / 8)               # round the back, ending at the front corners
        cx, cy = math.sin(a) * 0.105, 0.015 + math.cos(a) * 0.1
        ring = []
        for k in range(5):
            b = math.radians(k * 72)
            out = Vector((math.sin(a), math.cos(a), 0.0))
            ring.append(bm.verts.new(Vector((cx, cy, 1.495)) + out * (math.cos(b) * 0.032) + Vector((0, 0, math.sin(b) * 0.028))))
        rings.append(ring)
    for i in range(8):
        for k in range(5):
            bm.faces.new([rings[i][k], rings[i][(k + 1) % 5], rings[i + 1][(k + 1) % 5], rings[i + 1][k]])
    me = bpy.data.meshes.new("hood")
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new("hood", me)
    bpy.context.scene.collection.objects.link(ob)
    ob.vertex_groups.new(name="UpperChest").add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return ob


EXTRAS = {
    "hoodie": lambda: _hood_roll(),
    # Battle belt: two rifle-mag pouches, an IFAK and a dump pouch, on the hips.
    "battle_belt": lambda: _boxes_on("bb_pouches", "Hips", [
        (0.11, 0.17, -0.16, -0.12, 0.88, 1.03), (0.17, 0.21, -0.12, -0.06, 0.88, 1.03),
        (-0.12, -0.04, 0.14, 0.19, 0.92, 1.03), (-0.22, -0.17, -0.06, 0.06, 0.9, 1.04)]),
    "belt": lambda: _boxes_on("buckle", "Hips", [(-0.024, 0.024, -0.152, -0.142, 0.978, 1.027)], 0.002),
}


def _waist_ring(name, z0, z1, pad, n=20):
    """A belt: a closed band round the waist between z0 and z1, `pad` outside the
    body (the body's outline sampled at 20 angles), riding the Hips bone."""
    vs = []
    for nm in ("Body_hips", "Body_torso"):
        o = bpy.data.objects[nm]
        vs += [o.matrix_world @ v.co for v in o.data.vertices if z0 - 0.05 < (o.matrix_world @ v.co).z < z1 + 0.05]
    cy = sum(v.y for v in vs) / len(vs)
    radii = []
    for i in range(n):
        a = 2 * math.pi * i / n
        d = Vector((math.sin(a), -math.cos(a), 0.0))
        best = max((Vector((v.x, v.y - cy, 0.0)).dot(d) for v in vs), default=0.15)
        radii.append(best)
    radii = [max(radii[i - 1], radii[i], radii[(i + 1) % n]) for i in range(n)]   # smooth over the facets
    bm = bmesh.new()
    rings = []
    for z in (z0, z1):
        rings.append([bm.verts.new(Vector((math.sin(2 * math.pi * i / n) * (radii[i] + pad), cy - math.cos(2 * math.pi * i / n) * (radii[i] + pad), z))) for i in range(n)])
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([rings[0][i], rings[0][j], rings[1][j], rings[1][i]])
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    ob.vertex_groups.new(name="Hips").add(list(range(len(me.vertices))), 1.0, "REPLACE")
    return ob


BELTS = {"belt": (0.978, 1.024, 0.014), "battle_belt": (0.955, 1.045, 0.022)}


def build_more(rig, spec):
    item_id, regions, zlim, inflate, xlim, keep = spec
    if item_id in BELTS:
        ob = _waist_ring(item_id, *BELTS[item_id])
        ob.name = ob.data.name = item_id
    else:
        ob = build_skinned(rig, item_id, regions, zlim, inflate, xlim, keep)
    if item_id in EXTRAS:
        extra = EXTRAS[item_id]()
        select_only(ob, extra)
        bpy.ops.object.join()
        ob = bpy.context.view_layer.objects.active
        ob.name = ob.data.name = item_id
        ob.data.materials.clear()
        ob.data.materials.append(make_material(item_id))
        for p in ob.data.polygons:
            p.use_smooth = False
        smart_uv(ob)
    return ob


# Rigid head gear (attached to the Head bone). The head: crown z 1.827, centre y -0.04,
# brow y -0.141 at z 1.70, eyes about z 1.705, x +-0.035.
def _rigid(name, bm):
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(ob)
    me.materials.append(make_material(name))
    for p in me.polygons:
        p.use_smooth = False
    smart_uv(ob)
    return ob


def _ring(bm, n, rx, ry, cy, z, droop=0.0):
    return [bm.verts.new(Vector((math.sin(2 * math.pi * i / n) * rx, cy - math.cos(2 * math.pi * i / n) * ry, z - droop))) for i in range(n)]


def _bridge(bm, a, b):
    for i in range(len(a)):
        j = (i + 1) % len(a)
        bm.faces.new([a[i], a[j], b[j], b[i]])


def build_boonie():
    bm = bmesh.new()
    n = 12
    base = _ring(bm, n, 0.102, 0.122, -0.04, 1.745)
    top = _ring(bm, n, 0.092, 0.11, -0.04, 1.84)
    _bridge(bm, base, top)
    bm.faces.new(top[::-1])
    brim_in = _ring(bm, n, 0.103, 0.123, -0.04, 1.744)
    brim_out = _ring(bm, n, 0.165, 0.185, -0.04, 1.744, 0.022)
    _bridge(bm, brim_out, brim_in)
    return _rigid("boonie", bm)


def build_hardhat():
    bm = bmesh.new()
    n = 12
    rings = []
    for k, (s, z) in enumerate([(1.0, 1.75), (0.97, 1.79), (0.85, 1.83), (0.6, 1.86), (0.25, 1.875)]):
        rings.append(_ring(bm, n, 0.112 * s, 0.132 * s, -0.04, z))
    for a, b in zip(rings, rings[1:]):
        _bridge(bm, a, b)
    bm.faces.new(rings[-1][::-1])
    rim_out = _ring(bm, n, 0.13, 0.15, -0.04, 1.748)
    _bridge(bm, rim_out, rings[0])
    peak = [bm.verts.new(Vector((x, y, 1.75))) for x, y in ((-0.09, -0.15), (0.09, -0.15), (0.075, -0.215), (-0.075, -0.215))]
    bm.faces.new(peak)
    return _rigid("hardhat", bm)


def _glasses(name, lens_pts, thick):
    """Lenses as flat quads (front view outline, at their y), plus temple arms to the ears."""
    bm = bmesh.new()
    for quad in lens_pts:
        vs = [bm.verts.new(Vector(p)) for p in quad]
        f = bm.faces.new(vs)
        r = bmesh.ops.extrude_face_region(bm, geom=[f])
        for v in [e for e in r["geom"] if isinstance(e, bmesh.types.BMVert)]:
            v.co.y += thick
    for s in (1, -1):
        r = bmesh.ops.create_cube(bm, size=1.0)
        for v in r["verts"]:
            v.co = Vector((s * 0.079 + v.co.x * 0.004, -0.075 + v.co.y * 0.11, 1.712 + v.co.z * 0.006))
    return _rigid(name, bm)


def build_sunglasses():
    lens = []
    for s in (1, -1):
        cx = s * 0.036
        lens.append([(cx - 0.025, -0.154, 1.72), (cx + 0.025, -0.154, 1.72), (cx + 0.022, -0.152, 1.693), (cx - 0.022, -0.152, 1.693)])
    lens.append([(-0.012, -0.156, 1.72), (0.012, -0.156, 1.72), (0.012, -0.156, 1.714), (-0.012, -0.156, 1.714)])   # bridge
    lens.append([(-0.081, -0.15, 1.72), (-0.061, -0.153, 1.72), (-0.061, -0.153, 1.712), (-0.081, -0.124, 1.712)])
    lens.append([(0.061, -0.153, 1.72), (0.081, -0.15, 1.72), (0.081, -0.124, 1.712), (0.061, -0.153, 1.712)])
    return _glasses("sunglasses", lens, 0.004)


def build_shooting_glasses():
    lens = []
    xs = [-0.082, -0.06, -0.02, 0.02, 0.06, 0.082]
    ys = [-0.118, -0.148, -0.158, -0.158, -0.148, -0.118]
    for i in range(5):
        lens.append([(xs[i], ys[i], 1.724), (xs[i + 1], ys[i + 1], 1.724), (xs[i + 1], ys[i + 1], 1.69 if 0 < i < 4 else 1.698), (xs[i], ys[i], 1.69 if 0 < i < 4 else 1.698)])
    return _glasses("shooting_glasses", lens, 0.003)


RIGID_MORE = [("boonie", build_boonie), ("hardhat", build_hardhat), ("sunglasses", build_sunglasses), ("shooting_glasses", build_shooting_glasses)]


def bake_rest(ob):
    """Rest-pose position as a linear (float) vertex colour: r = (x + 1) / 2, g = y + 0.5,
    b = z / 2. The cloth shader turns it back into metres for its patterns."""
    me = ob.data
    for a in list(me.color_attributes):
        me.color_attributes.remove(a)
    ca = me.color_attributes.new("Rest", "FLOAT_COLOR", "POINT")
    mw = ob.matrix_world
    for i, v in enumerate(me.vertices):
        w = mw @ v.co
        ca.data[i].color = ((w.x + 1.0) / 2.0, w.y + 0.5, w.z / 2.0, 1.0)
    me.color_attributes.active_color = ca


def export(objs, item_id, with_rig):
    folder = os.path.join(OUT, item_id)
    os.makedirs(folder, exist_ok=True)
    for o in objs:
        if o.type == "MESH":
            bake_rest(o)
    select_only(*objs)
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(folder, f"{item_id}.glb"), export_format="GLB", use_selection=True,
        export_yup=True, export_skins=with_rig, export_animations=False, export_materials="PLACEHOLDER",
        export_vertex_color="ACTIVE",
    )


def main():
    bpy.ops.wm.open_mainfile(filepath=BODY)
    rig = bpy.data.objects["HumanRig"]
    only = set(sys.argv[3:])
    for item_id, full in (("plate_carrier", True), ("plate_carrier_lp", False)):
        if only and item_id not in only:
            continue
        ob = build_carrier(rig, item_id, full)
        write_detail(ob, item_id)
        export([ob, rig], item_id, True)
        print(f"{item_id:<9} skinned {sum(len(p.vertices) - 2 for p in ob.data.polygons):>5} tris")
        bpy.data.objects.remove(ob)
    for spec in MORE:
        if only and spec[0] not in only:
            continue
        ob = build_more(rig, spec)
        write_detail(ob, spec[0])
        export([ob, rig], spec[0], True)
        print(f"{spec[0]:<9} skinned {sum(len(p.vertices) - 2 for p in ob.data.polygons):>5} tris")
        bpy.data.objects.remove(ob)
    for item_id, regions, zlim, inflate, xlim in SKINNED:
        if only and item_id not in only:
            continue
        ob = build_skinned(rig, item_id, regions, zlim, inflate, xlim)
        write_detail(ob, item_id)
        export([ob, rig], item_id, True)
        print(f"{item_id:<9} skinned {sum(len(p.vertices) - 2 for p in ob.data.polygons):>5} tris")
        bpy.data.objects.remove(ob)
    for item_id, builder in [("cap", build_cap), ("backpack", build_backpack)] + RIGID_MORE:
        if only and item_id not in only:
            continue
        ob = builder()
        write_detail(ob, item_id)
        export([ob], item_id, False)
        print(f"{item_id:<9} rigid   {sum(len(p.vertices) - 2 for p in ob.data.polygons):>5} tris")
        bpy.data.objects.remove(ob)


if __name__ == "__main__":
    main()
