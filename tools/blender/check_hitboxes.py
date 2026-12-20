"""Checks Npc.HITBOXES against the body mesh: every vertex of the body (in its rest pose)
should be inside a hit box, or a bullet through that part of the outline passes clean
through. Hands have no box (a hit there is a miss, as before).

Run: python3 -I tools/blender/check_hitboxes.py [tolerance_mm]
Prints, per body part, the share of its vertices inside a box and the worst miss in mm;
exits 1 if any part outside the hands is below 97% inside.
"""
import os
import re
import sys

import bpy
from mathutils import Vector

ROOT = os.path.abspath(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", ".."))
TOL = float(sys.argv[1]) / 1000.0 if len(sys.argv) > 1 else 0.012   # clothes sit about this far out


def boxes():
    src = open(os.path.join(ROOT, "scripts", "character", "npc.gd")).read()
    table = src[src.index("const HITBOXES := ["):src.index("const LOOT := [")]
    out = []
    for m in re.finditer(r'\["(\w+)", "(\w+)", Vector3\(([^)]*)\), Vector3\(([^)]*)\)', table):
        c = [float(v) for v in m.group(3).split(",")]
        s = [float(v) for v in m.group(4).split(",")]
        out.append((m.group(1), m.group(2), Vector(c), Vector(s)))
    return out


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(ROOT, "assets", "characters", "base", "body.glb"))
    hb = boxes()
    dg = bpy.context.evaluated_depsgraph_get()
    bad = False
    for o in bpy.context.scene.objects:
        if o.type != "MESH" or not o.name.startswith("Body_"):
            continue
        e = o.evaluated_get(dg)
        m = e.to_mesh()
        inside = 0
        worst = 0.0
        for v in m.vertices:
            w = o.matrix_world @ v.co
            p = Vector((w.x, w.z, -w.y))     # glTF rig space: +Y up, +Z forward
            best = 1e9
            for _z, _b, c, s in hb:
                d = Vector([max(abs(p[i] - c[i]) - s[i] / 2.0, 0.0) for i in range(3)]).length
                best = min(best, d)
            if best <= TOL:
                inside += 1
            worst = max(worst, best)
        share = inside / max(len(m.vertices), 1)
        e.to_mesh_clear()
        part = o.name[5:]
        ok = part == "hands" or share >= 0.97
        bad = bad or not ok
        print("%-11s %5.1f%% inside, worst %3.0f mm %s" % (part, share * 100.0, worst * 1000.0, "" if ok else "  <-- gaps"))
    sys.exit(1 if bad else 0)


main()
