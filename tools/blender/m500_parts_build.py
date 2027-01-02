"""Builds the Mossberg 500's swappable parts (one .glb each), in the gun's own space
(m500_build.py: millimetres -> metres, +Y = muzzle, +Z = up, bolt face at Y = 0).

Usage:  python3 m500_parts_build.py <repo_root>
Writes assets/weapons/parts/<id>.glb and assets/weapons/m500/stock_m500_pg_dims.json
(the pistol grip's frame, for `arms_build.py <dir> shotgun_pg`).

  barrel_m500_20      20 in barrel with its bead and the ring to the magazine tube
  heat_shield_m500    perforated half-round shield over the barrel, two clamps
  stock_m500_pg       straight-comb stock with a real pistol grip, rubber pad
  forend_m500_light   slide handle with a light in its front (rides on the Forend node)
  saddle_m500         side saddle on the left of the receiver; Shell0-5 (Hull0-5 for
                      the load's colour) are shown one per shell carried
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m500_build as mbu  # noqa: E402
from m500_build import (BARREL_R, FOREND_A, FOREND_B, FOREND_Y, FOREND_Z, IN, REC_BOT, REC_HW, REC_REAR, REC_TOP,  # noqa: E402
                        TUBE_R, TUBE_Z, S, box, cyl, disk, from_data, join, loft, material, reset, superellipse,
                        tapered_prism, bevel)

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
OUT = os.path.join(ROOT, "assets", "weapons", "parts")
os.makedirs(OUT, exist_ok=True)


def export(name, objs):
    for o in bpy.context.scene.objects:
        o.select_set(o in objs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", export_apply=True,
                              export_yup=True, use_selection=True)
    tris = 0
    for o in objs:
        if o.type == "MESH":
            o.data.calc_loop_triangles()
            tris += len(o.data.loop_triangles)
    print("part", name, tris, "tris")


def mats():
    return dict(
        blued=material("Blued", (0.075, 0.08, 0.095), rough=0.32, metal=0.65),
        poly=material("Synthetic", (0.045, 0.045, 0.047), rough=0.82, metal=0.0),
        steel=material("BoltSteel", (0.6, 0.6, 0.62), rough=0.3, metal=0.85),
        brass=material("Bead", (0.85, 0.66, 0.28), rough=0.3, metal=0.9),
        rubber=material("Rubber", (0.03, 0.03, 0.032), rough=0.95, metal=0.0),
        dark=material("Inside", (0.02, 0.02, 0.022), rough=0.7, metal=0.2),
        shield=material("ShieldBlack", (0.05, 0.05, 0.055), rough=0.5, metal=0.5),
        lens=material("Lens", (0.85, 0.88, 0.8), rough=0.05, metal=0.0),
        hull=material("Hull", (0.6, 0.1, 0.08), rough=0.6, metal=0.0),
    )


def empty(name, parent=None):
    e = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(e)
    if parent:
        e.parent = parent
    return e


# ------------------------------------------------------------------ 20 in barrel

def barrel_20():
    reset()
    m = mats()
    end = 20.0 * IN                                   # 508 mm
    barrel = mbu.barrel_body("Barrel20", end, m["blued"])
    bore = disk("Bore", 9.25, end + 0.3, m["dark"], z=mbu.BORE_Z, verts=12)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=1.8 * S, segments=6, ring_count=4, location=(0, (end - 8.0) * S, (mbu.BORE_Z + BARREL_R + 1.2) * S))
    bead = bpy.context.active_object
    bead.name = "BeadSphere"
    bead.data.materials.append(m["brass"])
    # The ring that clamps the barrel to the magazine tube's cap stays where the cap is.
    ring_b = cyl("RingB", BARREL_R + 2.2, 398.0, 412.0, m["blued"], z=mbu.BORE_Z, verts=10)
    ring_t = cyl("RingT", TUBE_R + 2.2, 398.0, 412.0, m["blued"], z=TUBE_Z, verts=10)
    web = box("RingWeb", -6.0, 6.0, 398.0, 412.0, TUBE_Z, -4.0, m["blued"])
    export("barrel_m500_20", [join([barrel, bore, bead, ring_b, ring_t, web], "Barrel20")])


# ------------------------------------------------------------------ heat shield

def heat_shield():
    reset()
    m = mats()
    # It follows the barrel: flush with the receiver at the back (as in the photo), then
    # standing off the barrel further out.
    def at(y):
        r, c = mbu.barrel_at(y)
        return max(BARREL_R + 2.9, r + 0.7), c
    a0, a1, n = 28.0, 152.0, 10
    rings = []
    for y in (22.0, 30.0, 50.0, 80.0, 120.0, 170.0, 296.0):
        r_o, c = at(y)
        rings.append([(r_o * math.cos(math.radians(a0 + (a1 - a0) * i / n)), y, c + r_o * math.sin(math.radians(a0 + (a1 - a0) * i / n))) for i in range(n + 1)]
                     + [((r_o - 1.1) * math.cos(math.radians(a1 - (a1 - a0) * i / n)), y, c + (r_o - 1.1) * math.sin(math.radians(a1 - (a1 - a0) * i / n))) for i in range(n + 1)])
    objs = [mbu.ring_loft("Shield", rings, m["shield"])]
    holes = []
    k = 0
    for a in (62.0, 90.0, 118.0):
        for j in range(13):
            y = 42.0 + j * 19.0 + (9.5 if a == 90.0 else 0.0)
            if y > 282.0:
                continue
            pts = []
            for da, dy in ((-6.0, -5.5), (6.0, -5.5), (6.0, 5.5), (-6.0, 5.5)):
                r_o, c = at(y + dy)
                aa = math.radians(a + da)
                pts.append(((r_o + 0.15) * math.cos(aa), y + dy, c + (r_o + 0.15) * math.sin(aa)))
            holes.append(from_data("Hole%d" % k, [pts[0], pts[3], pts[2], pts[1]], [[0, 1, 2, 3]], m["dark"]))
            k += 1
    objs.append(join(holes, "Holes"))
    for y in (176.0, 284.0):
        objs.append(cyl("Clamp", BARREL_R + 1.1, y - 3.0, y + 3.0, m["shield"], z=mbu.BORE_Z, verts=10))
        objs.append(box("ClampPost", -2.5, 2.5, y - 3.0, y + 3.0, mbu.BORE_Z + BARREL_R, mbu.BORE_Z + BARREL_R + 2.2, m["shield"]))
    export("heat_shield_m500", objs)


# ------------------------------------------------------------------ pistol-grip stock

GRIP_ANG = 18.0           # from vertical: a real pistol grip
GRIP_LEN = 104.0
GRIP_DEPTH = 47.0
GRIP_FRONT_TOP = (-155.0, -42.0)


def stock_pg():
    reset()
    m = mats()
    ang = math.radians(GRIP_ANG)
    gd = (-math.sin(ang), -math.cos(ang))             # down the front strap
    gn = (-math.cos(ang), math.sin(ang))              # across to the back strap
    f0 = GRIP_FRONT_TOP
    f1 = (f0[0] + gd[0] * GRIP_LEN, f0[1] + gd[1] * GRIP_LEN)
    b0 = (f0[0] + gn[0] * GRIP_DEPTH, f0[1] + gn[1] * GRIP_DEPTH)
    b1 = (f1[0] + gn[0] * (GRIP_DEPTH + 4.0), f1[1] + gn[1] * (GRIP_DEPTH + 4.0))
    # A palm swell at the back, a flared base.
    mid_b = ((b0[0] + b1[0]) / 2.0 + gn[0] * 4.0, (b0[1] + b1[1]) / 2.0 + gn[1] * 4.0)
    base_f = (f1[0] + gd[0] * 4.0 - gn[0] * 3.0, f1[1] + gd[1] * 4.0 - gn[1] * 3.0)
    base_b = (b1[0] + gd[0] * 4.0, b1[1] + gd[1] * 4.0)
    grip = tapered_prism("Grip", [f0, (f1[0] - gn[0] * 1.0, f1[1] - gn[1] * 1.0), base_f, base_b, b1, mid_b, b0], lambda y: 14.5, m["poly"])
    bevel(grip, 2.5, 1)
    butt = -509.0
    # Rounded like the standard stock, its front just inside the receiver's rear (which
    # curves down to z 5 at y -191).
    top = [(-187.0, 3.4), (-200.0, 3.2), (-240.0, 2.6), (butt, 0.0)]
    bot = [(-187.0, -41.5), (-200.0, -43.5), (-214.0, -46.0), (-262.0, -64.0), (butt, -136.0)]

    def hw(y):
        return 14.6 if y > -200.0 else min(20.5, 14.6 + (-200.0 - y) * 0.03)
    rings = []
    for y in (-187.0, -200.0, -214.0, -240.0, -262.0, -340.0, -420.0, butt):
        zt, zb = mbu.interp(top, y), mbu.interp(bot, y)
        rings.append([(x, y, z) for x, z in superellipse(hw(y), (zt - zb) / 2.0, (zt + zb) / 2.0, p=3.4, n=18)])
    body = mbu.ring_loft("StockBody", rings, m["poly"])
    pad = tapered_prism("PadPG", [(butt + 0.5, 0.0), (butt - 24.0, -1.5), (butt - 24.0, -134.0), (butt + 0.5, -136.0)], lambda y: 20.5, m["rubber"])
    bevel(pad, 3.0, 1)
    export("stock_m500_pg", [grip, body, pad])
    # The grip's frame for the first-person arms (arms_build.py shotgun_pg).
    dims_path = os.path.join(ROOT, "assets", "weapons", "m500", "m500_dims.json")
    with open(dims_path) as fh:
        dims = json.load(fh)
    dims.update({
        "wrist_front_top": [f0[0] * S, (f0[1] - 1.0) * S],
        "wrist_angle_deg": GRIP_ANG,
        "wrist_depth_m": GRIP_DEPTH * S,
        "wrist_width_m": 29.0 * S,
    })
    with open(os.path.join(ROOT, "assets", "weapons", "m500", "stock_m500_pg_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)


# ------------------------------------------------------------------ light forend

LAMP = (-17.0, -36.0)       # x, z of the lamp; it shines from y 350


def forend_light():
    reset()
    m = mats()
    sec = superellipse(FOREND_A * 1.04, FOREND_B * 1.08, FOREND_Z, n=12)
    y0, y1 = FOREND_Y[0], FOREND_Y[1] - 12.0
    st = [(y0, 0.86), (y0 + 6.0, 0.97)]
    for i in range(9):          # coarser ribs than the standard forend, flat-topped
        y = y0 + 28.0 + (y1 - y0 - 56.0) * i / 8
        st += [(y - 3.0, 1.0 if i % 2 == 0 else 0.93), (y + 3.0, 1.0 if i % 2 == 0 else 0.93)]
    st += [(y1 - 4.0, 1.0), (y1, 0.96)]
    body = loft("ForendLight", sec, st, m["poly"], cz=FOREND_Z)
    # Lamp head: a short tube out of the front, lower left, with its lens.
    head = cyl("LampHead", 10.0, y1 - 8.0, y1 + 22.0, m["poly"], x=LAMP[0], z=LAMP[1], verts=12)
    bezel = cyl("Bezel", 10.8, y1 + 18.0, y1 + 22.0, m["steel"], x=LAMP[0], z=LAMP[1], verts=12)
    lens = disk("LampLens", 8.6, y1 + 22.3, m["lens"], x=LAMP[0], z=LAMP[1], verts=12)
    # Pressure switch pads on both sides where the fingers and thumb lie.
    pads = [box("Switch%d" % i, s * (FOREND_A * 1.04) - 1.5 * (s < 0), s * (FOREND_A * 1.04) + 1.5 * (s > 0), 200.0, 268.0,
                FOREND_Z - 7.0, FOREND_Z + 5.0, m["rubber"]) for i, s in enumerate((-1, 1))]
    bars = [box("Bar%d" % i, s * 12.5 - 1.5, s * 12.5 + 1.5, 25.0 - 8.0, y0 + 4.0, TUBE_Z - 3.0, TUBE_Z + 5.0, m["steel"])
            for i, s in enumerate((-1, 1))]
    export("forend_m500_light", [join([body, head, bezel] + pads + bars, "ForendLight"), lens])


# ------------------------------------------------------------------ side saddle

def saddle():
    reset()
    m = mats()
    x_plate = -REC_HW - 0.5
    plate = box("SaddlePlate", x_plate - 3.0, x_plate, -152.0, -14.0, -46.0, 8.0, m["poly"])
    bevel(plate, 1.5, 1)
    objs = [plate]
    r = 10.3
    xc = x_plate - 3.0 - r
    for k, z in enumerate((-34.0, -3.0)):       # two straps round the shells
        objs.append(box("Strap%d" % k, xc - r - 2.0, x_plate - 3.0, -150.0, -16.0, z - 4.0, z + 4.0, m["poly"]))
    for i in range(6):
        y = -138.0 + i * 22.5
        grp = empty("Shell%d" % i)
        hull = cyl("Hull%d" % i, r, 0.0, 1.0, m["hull"], verts=8)
        # cyl() runs along Y: build the shell standing up instead.
        bpy.data.objects.remove(hull)
        hv, hf = [], []
        seg = 8
        for zz in (-38.0, 17.0):        # the tops stay under the receiver line, out of the sight picture
            for j in range(seg):
                a = 2 * math.pi * j / seg
                hv.append((xc + r * math.cos(a), y + r * math.sin(a), zz))
        hf = [[j, (j + 1) % seg, seg + (j + 1) % seg, seg + j] for j in range(seg)] + [list(range(seg, 2 * seg))]
        hull = from_data("Hull%d" % i, hv, hf, m["hull"])
        bv = []
        for zz in (-50.0, -38.0):
            for j in range(seg):
                a = 2 * math.pi * j / seg
                bv.append((xc + (r + 0.3) * math.cos(a), y + (r + 0.3) * math.sin(a), zz))
        bf = [[j, (j + 1) % seg, seg + (j + 1) % seg, seg + j] for j in range(seg)] + [list(range(seg))[::-1]]
        brass = from_data("Brass%d" % i, bv, bf, m["brass"])
        hull.parent = grp
        brass.parent = grp
        objs += [grp, hull, brass]
    export("saddle_m500", objs)


if __name__ == "__main__":
    makers = {"barrel": barrel_20, "heat_shield": heat_shield, "stock_pg": stock_pg, "forend_light": forend_light, "saddle": saddle}
    for key in sys.argv[2:] or makers:        # name some to build only those
        makers[key]()
