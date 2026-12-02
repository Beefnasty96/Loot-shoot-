"""Builds the M4's swappable handguards and muzzle devices (one .glb each).

Usage:  python3 m4_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb.

Same space as the other part builders (mm -> m, +Y toward the muzzle, +Z up, bore on
the Y axis; exported Y-up so Godot sees -Z forward, z_godot = -y).

Handguards are built in gun space: they fit between the M4's handguard caps (the
delta ring's front face at y 35.7, the front cap's rear face at y 196.9; inside
radii about 27 and 24 mm), round the barrel (17 mm) and gas tube (top, 14-22 mm up).

Muzzle devices are built from the thread shoulder (y 0 = the M4 barrel's shoulder,
gun-space y 370.3); the barrel's 1/2-28 thread runs 15.7 mm into them.
"""
import math
import os
import sys

import bpy  # noqa: F401  (must load before m1911_build's bmesh/mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1911_build as mb  # noqa: E402
from m1911_build import box, from_data, material, reset  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)
mb.TEX_DIR = OUT


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    tris = sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in objs if o.type == "MESH")
    print("part", name, tris, "tris")


def mats():
    alu = material("Anodised", (0.07, 0.07, 0.07), "anodised.png", rough=0.55, metal=0.3)
    poly = material("Polymer", (0.018, 0.018, 0.018), None, rough=0.8, metal=0.0)
    dark = material("Recess", (0.008, 0.008, 0.008), None, rough=0.9, metal=0.0)
    steel = material("Parkerized", (0.035, 0.035, 0.034), None, rough=0.6, metal=0.5)
    return alu, poly, dark, steel


def loft(name, rings, mat, cap0=False, cap1=False):
    """Skin a list of (y, [(x, z), ...]) rings with the same point count (closed loops)."""
    n = len(rings[0][1])
    v = [(x, y, z) for y, pts in rings for x, z in pts]
    f = []
    for r in range(len(rings) - 1):
        a, b = r * n, (r + 1) * n
        for i in range(n):
            k = (i + 1) % n
            f.append([a + i, a + k, b + k, b + i])
    if cap0:
        f.append(list(range(n))[::-1])
    if cap1:
        f.append(list(range((len(rings) - 1) * n, len(rings) * n)))
    return from_data(name, v, f, mat)


def circle(r, seg, phase=0.0):
    return [(r * math.cos(phase + 2 * math.pi * i / seg), r * math.sin(phase + 2 * math.pi * i / seg)) for i in range(seg)]


def tube(name, sections, r_in, mat, seg=12):
    """Revolved shell: sections = [(y, r_out), ...] front to back or back to front;
    the bore (r_in) runs through, and both ends are closed with a ring face."""
    rings = [(y, circle(r, seg)) for y, r in sections]
    y0, y1 = sections[0][0], sections[-1][0]
    rings = [(y0, circle(r_in, seg))] + rings + [(y1, circle(r_in, seg))]
    rings.append((y0, circle(r_in, seg)))
    return loft(name, rings, mat)


def quad(name, a, b, c, d, mat):
    return from_data(name, [a, b, c, d], [[0, 1, 2, 3]], mat)


# --- Handguards ---------------------------------------------------------------

Y_REAR, Y_FRONT = 35.0, 197.5


def handguard_m4_std():
    """Issue M4 oval handguards: a round ribbed shell, a touch fatter at the back
    where it sits in the delta ring, 12 ribs running lengthwise."""
    reset()
    _, poly, _, _ = mats()

    def ribbed(r):
        return [((r if i % 2 == 0 else r - 1.6) * math.cos(math.pi * i / 12),
                 (r if i % 2 == 0 else r - 1.6) * math.sin(math.pi * i / 12)) for i in range(24)]
    shell = loft("Shell", [(Y_REAR, ribbed(26.4)), (Y_REAR + 12.0, ribbed(26.9)), (Y_FRONT - 14.0, ribbed(25.0)),
                           (Y_FRONT, ribbed(23.6))], poly)
    export("handguard_m4_std", [shell])


def handguard_m4_mlok():
    """Drop-in polymer handguard (MOE style): squarish section with rounded corners,
    M-LOK slots down each side, a short Picatinny section underneath for a light
    (rail face 30.4 mm below the bore, like the quad rail's), and a lip at the front."""
    reset()
    _, poly, dark, _ = mats()

    def section(r):
        pts = []
        for i in range(16):
            a = 2 * math.pi * i / 16
            c, s = math.cos(a), math.sin(a)
            k = (abs(c) ** 3 + abs(s) ** 3) ** (-1 / 3)      # superellipse: flat sides, round corners
            pts.append((r * k * c * 0.97, r * k * s))
        return pts
    shell = loft("Shell", [(Y_REAR, section(25.2)), (Y_FRONT - 12.0, section(23.8)), (Y_FRONT - 9.0, section(27.0)),
                           (Y_FRONT, section(26.0))], poly)
    objs = [shell]
    # M-LOK slots (32 x 7 mm) on both flat sides.
    for side in (-1, 1):
        for k in range(4):
            y0 = 52.0 + k * 34.0
            y1 = y0 + 26.0
            def x_at(y):
                r = 25.2 + (23.8 - 25.2) * (y - Y_REAR) / (Y_FRONT - 12.0 - Y_REAR)
                return side * (r * 0.97 + 0.15)
            pts = [(x_at(y0), y0, -3.5), (x_at(y1), y1, -3.5), (x_at(y1), y1, 3.5), (x_at(y0), y0, 3.5)]
            objs.append(quad("SlotR" if side > 0 else "SlotL", *(pts if side > 0 else pts[::-1]), dark))
    # Rail section at 6 o'clock with its cross slots.
    objs.append(box("Rail", -10.6, 10.6, 112.0, 182.0, -30.4, -22.0, poly))
    for k in range(6):
        y = 116.0 + k * 10.5
        objs.append(quad("RailSlot", (-10.6, y, -30.45), (-10.6, y + 5.2, -30.45), (10.6, y + 5.2, -30.45), (10.6, y, -30.45), dark))
    export("handguard_m4_mlok", objs)


# --- Muzzle devices -------------------------------------------------------------

BORE = 3.2      # visible bore hole radius at the front of a device


def fh_3prong():
    """Body threaded on the barrel, then three open prongs (A1-style slots between)."""
    reset()
    _, _, _, steel = mats()
    objs = [tube("Body", [(0.0, 10.8), (3.0, 11.2), (21.0, 11.2), (23.0, 10.4)], BORE, steel, seg=12)]
    for k in range(3):
        a0 = math.radians(90 + 120 * k - 22)
        a1 = math.radians(90 + 120 * k + 22)
        def pt(a, r, y):
            return (r * math.cos(a), y, r * math.sin(a))
        v = [pt(a0, 6.0, 23.0), pt(a1, 6.0, 23.0), pt(a1, 10.4, 23.0), pt(a0, 10.4, 23.0),
             pt(a0, 6.6, 56.0), pt(a1, 6.6, 56.0), pt(a1, 9.4, 56.0), pt(a0, 9.4, 56.0)]
        f = [[0, 1, 2, 3], [7, 6, 5, 4], [0, 4, 5, 1], [1, 5, 6, 2], [2, 6, 7, 3], [3, 7, 4, 0]]
        objs.append(from_data("Prong", v, f, steel))
    export("fh_3prong", objs)


def brake_556():
    """Octagonal brake with three big side ports each side and a flat front face."""
    reset()
    _, _, dark, steel = mats()
    objs = [tube("Body", [(0.0, 10.5), (4.0, 11.0), (55.0, 11.0), (58.0, 10.2)], BORE, steel, seg=8)]
    ap = 11.0 * math.cos(math.pi / 8)          # flat-face distance of the octagon
    hw = 11.0 * math.sin(math.pi / 8) * 0.85   # port half-height on that face
    for side in (-1, 1):
        for k in range(3):
            y0 = 14.0 + k * 13.0
            y1 = y0 + 8.5
            x = side * (ap + 0.12)
            pts = [(x, y0, -hw), (x, y1, -hw), (x, y1, hw), (x, y0, hw)]
            objs.append(quad("Port", *(pts if side > 0 else pts[::-1]), dark))
    export("brake_556", objs)


def supp_556():
    """6.3 in direct-thread can, 1.5 in across: a narrow mount at the back, a cone up
    to the tube, a chamfered front cap with the bore hole."""
    reset()
    alu, _, _, _ = mats()
    can = tube("Can", [(0.0, 12.0), (16.0, 12.0), (24.0, 19.0), (152.0, 19.0), (158.0, 17.0), (160.0, 15.5)],
               BORE + 0.6, alu, seg=14)
    export("supp_556", [can])


if __name__ == "__main__":
    handguard_m4_std()
    handguard_m4_mlok()
    fh_3prong()
    brake_556()
    supp_556()
