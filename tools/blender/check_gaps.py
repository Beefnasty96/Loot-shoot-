"""Finds pieces of a model that float: connected islands that neither overlap nor touch any
other island (world space, rest pose). Prints each with its object, size, centre and gap in mm.

Usage:  python3 check_gaps.py <file.glb> [tolerance_mm, default 0.35]
An island fully inside another (hidden) also shows up; judge those by eye.
"""
import sys, json, bpy, bmesh
from mathutils import Vector
from mathutils.bvhtree import BVHTree
glb = sys.argv[1]
TOL = float(sys.argv[2]) if len(sys.argv) > 2 else 0.35   # mm
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.import_scene.gltf(filepath=glb)
dg = bpy.context.evaluated_depsgraph_get()
islands = []   # (objname, verts(list of Vector mm), tris, bvh, lo, hi)
for ob in bpy.context.scene.objects:
    if ob.type != "MESH":
        continue
    bm = bmesh.new()
    bm.from_mesh(ob.data)
    bm.transform(ob.matrix_world)
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=2e-6)   # glTF splits verts at flat-shaded edges
    bm.verts.ensure_lookup_table(); bm.faces.ensure_lookup_table(); bm.verts.index_update(); bm.faces.index_update()
    seen = set()
    for f0 in bm.faces:
        if f0.index in seen:
            continue
        stack = [f0]; comp = []
        seen.add(f0.index)
        while stack:
            f = stack.pop(); comp.append(f)
            for e in f.edges:
                for g in e.link_faces:
                    if g.index not in seen:
                        seen.add(g.index); stack.append(g)
        vids = sorted({v.index for f in comp for v in f.verts})
        remap = {vi: k for k, vi in enumerate(vids)}
        verts = [bm.verts[vi].co * 1000.0 for vi in vids]
        tris = []
        for f in comp:
            ids = [remap[v.index] for v in f.verts]
            for k in range(1, len(ids) - 1):
                tris.append((ids[0], ids[k], ids[k + 1]))
        lo = Vector(map(min, *verts)) if len(verts) > 1 else verts[0]
        hi = Vector(map(max, *verts)) if len(verts) > 1 else verts[0]
        islands.append((ob.name, verts, tris, BVHTree.FromPolygons(verts, tris), lo, hi))
    bm.free()
out = []
n = len(islands)
for i, (name, verts, tris, bvh, lo, hi) in enumerate(islands):
    best = 1e9; who = None
    for j, (n2, v2, t2, b2, lo2, hi2) in enumerate(islands):
        if i == j:
            continue
        pad = 3.0
        if any(lo[k] > hi2[k] + pad or hi[k] < lo2[k] - pad for k in range(3)):
            continue
        if bvh.overlap(b2):
            best = 0.0; who = n2; break
        d = 1e9
        step = max(1, len(verts) // 400)
        for v in verts[::step]:
            r = b2.find_nearest(v)
            if r[0] is not None:
                d = min(d, r[3])
        step2 = max(1, len(v2) // 400)
        for v in v2[::step2]:
            r = bvh.find_nearest(v)
            if r[0] is not None:
                d = min(d, r[3])
        if d < best:
            best = d; who = n2
        if best < TOL:
            break
    if best >= TOL:
        size = hi - lo; c = (hi + lo) / 2
        out.append({"obj": name, "size_mm": [round(x, 1) for x in size], "centre_mm": [round(x, 1) for x in c],
                    "gap_mm": (round(best, 2) if best < 1e8 else "far"), "nearest": who})
print("ISLANDS", n)
for o in out:
    print("FLOAT", json.dumps(o))
