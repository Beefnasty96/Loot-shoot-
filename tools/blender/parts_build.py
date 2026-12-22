"""Builds weapon attachments as separate .glb files (one per part).

Usage:  python3 parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb (+ textures).

Same space as m1911_build.py (mm -> m, +Y forward, +Z up, +X right; exported Y-up so
Godot sees -Z forward). Two kinds of part:
  - "on the gun":   modelled where they sit on the gun, placed at the gun's origin (the
                    1911's own are built by m1911_family_build.py).
  - "on a mount":   modelled around their own mount point at the origin (suppressor
                    screws on at its rear face, a light clamps on at its top centre);
                    placed at the attach point of the slot they go in.
"""
import os
import sys

import bpy  # must come first: it provides bmesh and mathutils
import numpy as np
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1911_build as mb  # noqa: E402
from m1911_build import box, cyl_y, material, reset  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)
mb.TEX_DIR = OUT


def textures():
    rng = np.random.default_rng(7)
    # Pebbled black rubber.
    r = np.zeros((64, 64, 3), np.float32) + 28
    r += rng.normal(0, 7.0, (64, 64, 1))
    Image.fromarray(np.clip(r, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "rubber.png"))
    # Matte black anodised aluminium.
    a = np.zeros((32, 32, 3), np.float32) + 22
    a += rng.normal(0, 2.0, (32, 32, 1))
    Image.fromarray(np.clip(a, 0, 255).astype(np.uint8)).save(os.path.join(OUT, "anodised.png"))


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True, export_yup=True, use_selection=True)
    print("part", name)


def emissive(name, color, strength=3.0):
    m = material(name, color, None, rough=0.4, metal=0.0)
    bsdf = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bsdf.inputs["Emission Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    return m


def suppressor():
    reset()
    alu = material("Anodised", (0.09, 0.09, 0.09), "anodised.png", rough=0.55, metal=0.3)
    objs = [
        cyl_y("Collar", 10.0, 0.0, 10.0, 0, 0, alu, seg=16),
        cyl_y("Tube", 17.0, 8.0, 185.0, 0, 0, alu, seg=20),
        cyl_y("EndCap", 15.0, 185.0, 188.0, 0, 0, alu, seg=20),
    ]
    for i in range(3):                                                               # grip flats
        y = 20.0 + i * 6.0
        objs.append(cyl_y("Ring%d" % i, 17.6, y, y + 2.0, 0, 0, alu, seg=20))
    export("supp_45", objs)


def weapon_light():
    reset()
    alu = material("Anodised", (0.09, 0.09, 0.09), "anodised.png", rough=0.55, metal=0.3)
    lens = emissive("Lens", (1.0, 0.97, 0.85), 2.0)
    objs = [
        box("RailClamp", -10.5, 10.5, -14.0, 16.0, -7.0, 0.0, alu),
        cyl_y("Body", 11.5, -26.0, 40.0, 0, -17.0, alu, seg=16),
        cyl_y("Bezel", 13.5, 34.0, 44.0, 0, -17.0, alu, seg=16),
        cyl_y("LensDisk", 12.0, 44.0, 44.6, 0, -17.0, lens, seg=16),
        box("Switch", -6.0, 6.0, -30.0, -24.0, -22.0, -12.0, alu),
    ]
    export("light_m3", objs)


if __name__ == "__main__":
    # The 1911's own parts (grips, sights, rail adapter, threaded barrel) are built with
    # the guns, on their shape: m1911_family_build.py <repo> parts.
    textures()
    suppressor()
    weapon_light()
