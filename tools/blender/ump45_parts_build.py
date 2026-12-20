"""Builds the UMP45's parts (one .glb each), around their mount points, in the gun's
space (ump45_build.py: millimetres -> metres, +Y = muzzle, +Z = up).

Usage:  python3 ump45_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb:

  supp_ump45   a .45 can, 190 mm long and 40 mm across flats (12 flats: angular), on the
               barrel's thread. Modelled from its back face (the muzzle slot's `at`).
  vfg          a vertical foregrip: a rail clamp and an angular, slightly raked grip
               110 mm long with finger ridges and an end cap. Modelled hanging from the
               middle of its clamp's top face (the slot's `at`, the rail's bottom).
"""
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import bevel, box, cyl, join, material, reset  # noqa: E402
from m1911_build import from_data, prism_yz  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)

SUPP_LEN, SUPP_R = 190.0, 20.0
VFG_LEN = 110.0


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    tris = 0
    for o in objs:
        o.data.calc_loop_triangles()
        tris += len(o.data.loop_triangles)
    print("part", name, tris, "tris")


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def ngon_tube(name, r, y0, y1, n, mat, r1=None, rot=0.0):
    """A prism along Y with n flats (r across flats), optionally tapering to r1."""
    r1 = r if r1 is None else r1
    k = 1.0 / math.cos(math.pi / n)
    pts = [(math.cos(2 * math.pi * i / n + rot), math.sin(2 * math.pi * i / n + rot)) for i in range(n)]
    vs = [(c * r * k, y0, s * r * k) for c, s in pts] + [(c * r1 * k, y1, s * r1 * k) for c, s in pts]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))]
    faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    return from_data(name, vs, faces, mat)


def suppressor():
    reset()
    can = material("CanBlack", (0.045, 0.045, 0.05), rough=0.65, metal=0.35)
    dark = material("Inside", (0.015, 0.015, 0.017), rough=0.7, metal=0.2)
    L, R = SUPP_LEN, SUPP_R
    mount = ngon_tube("Mount", 12.5, 0.0, 14.0, 6, can)                 # hex wrench flats
    shoulder = ngon_tube("Shoulder", R - 3.0, 12.0, 20.0, 12, can, r1=R)
    body = ngon_tube("Body", R, 20.0, L - 8.0, 12, can)
    rings = [ngon_tube("Ring%d" % k, R + 0.7, 50.0 + k * 45.0, 54.0 + k * 45.0, 12, can) for k in range(3)]
    cap = ngon_tube("Cap", R, L - 8.0, L, 12, can, r1=R - 5.0)
    bore = cyl("Bore", 6.0, L - 2.0, L + 0.1, dark, verts=10)
    back = cyl("Back", 12.0, -0.1, 0.0, dark, verts=12)
    ob = flat(join([body, mount, shoulder, cap, bore, back] + rings, "Suppressor"))
    export("supp_ump45", [ob])


def foregrip():
    reset()
    poly = material("GripPolymer", (0.04, 0.042, 0.045), rough=0.7, metal=0.05)
    steel = material("ClampSteel", (0.05, 0.052, 0.056), rough=0.5, metal=0.5)
    # The clamp: a block under the rail with the dovetail jaws up its sides, a cross bolt.
    clamp = box("Clamp", -12.5, 12.5, -22.0, 22.0, -9.0, 0.0, poly)
    bevel(clamp, 1.2, 1, 30.0)
    jaws = [box("Jaw%d" % sx, min(sx * 10.5, sx * 13.5), max(sx * 10.5, sx * 13.5), -20.0, 20.0, -1.0, 4.0, poly) for sx in (-1, 1)]   # mirrored both sides
    bolt = cyl("CrossBolt", 3.0, -14.5, 14.5, steel, verts=6)
    bolt.rotation_euler = (0.0, 0.0, math.pi / 2)
    bolt.location = (0.0, 0.006, -0.0045)
    # The grip: an octagonal prism raked forward a little at the bottom, a touch narrower
    # at the top, ridges round its lower half for the fingers, the end cap.
    top, bot = -9.0, -9.0 - VFG_LEN
    rake = 6.0
    n = 8
    k = 1.0 / math.cos(math.pi / n)
    pts = [(math.cos(2 * math.pi * i / n + math.pi / n), math.sin(2 * math.pi * i / n + math.pi / n)) for i in range(n)]
    r_top, r_bot = 13.5, 15.0
    vs = [(c * r_top * k, s * r_top * k, top) for c, s in pts] + [(c * r_bot * k, s * r_bot * k + rake, bot) for c, s in pts]
    faces = [list(range(n)), list(range(n, 2 * n))[::-1]]
    faces += [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)]
    grip = from_data("Grip", vs, faces, poly)
    bevel(grip, 1.0, 1, 30.0)
    ridges = []
    for j in range(5):
        z = bot + 12.0 + j * 9.0
        f = (z - top) / (bot - top)
        r = r_top + (r_bot - r_top) * f + 1.0
        yo = rake * f
        ring = []
        for i in range(n):
            c, s = pts[i]
            ring.append((c * r * k, s * r * k + yo))
        rv = [(x, y, z - 1.8) for x, y in ring] + [(x, y, z + 1.8) for x, y in ring]
        rf = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)]
        ridges.append(from_data("Ridge%d" % j, rv, rf, poly))
    capv = [(c * (r_bot + 0.8) * k, s * (r_bot + 0.8) * k + rake, bot - 4.0) for c, s in pts] + \
           [(c * (r_bot + 0.8) * k, s * (r_bot + 0.8) * k + rake, bot + 1.0) for c, s in pts]
    capf = [list(range(n)), list(range(n, 2 * n))[::-1]] + [[i, n + i, n + (i + 1) % n, (i + 1) % n] for i in range(n)]
    cap = from_data("EndCap", capv, capf, poly)
    bevel(cap, 1.2, 1, 30.0)
    ob = flat(join([clamp, grip, cap, bolt] + jaws + ridges, "Foregrip"))
    export("vfg", [ob])


if __name__ == "__main__":
    suppressor()
    foregrip()
