"""Shared pieces for the "fun guns" builders (Desert Eagle, Model 29, Uzi, SPAS-12, the
sawed-off, M60, P90, Vector, FAMAS, MP7, TEC-9): the materials every one of them uses
(named for the finish classes in tools/weapons/apply_finishes.py), rounded slabs, tubes,
Picatinny rail, pistol grips, box magazines, trigger and guard, the markers the game
looks for, and the export (the gun, each magazine on its own, the dims file).

Units are mm; +Y is the muzzle, +Z up, +X right, the bore on the Y axis. The guns are
angular (flat faces, bevelled edges) with rounded furniture, like the rest.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, bevel, box, cut, cyl, join, loft, material, prism_yz, reset, smooth, superellipse, sweep  # noqa: E402,F401
from m1911_build import cyl_x, from_data, prism_xz  # noqa: E402,F401
from mp5_build import empty, pivot, ring_y  # noqa: E402,F401
from detail_kit import pin_x, pin_z, round_prism, vertical  # noqa: E402,F401


def mats():
    """The shared materials, by finish."""
    return {
        "blued": material("Blued", (0.03, 0.033, 0.04), rough=0.38, metal=0.55),
        "black": material("MatteBlack", (0.028, 0.029, 0.032), rough=0.52, metal=0.45),
        "parked": material("Parkerized", (0.055, 0.06, 0.055), rough=0.62, metal=0.35),
        "gunmetal": material("BarrelSteel", (0.07, 0.075, 0.085), rough=0.45, metal=0.6),
        "bright": material("BoltSteel", (0.47, 0.47, 0.49), rough=0.3, metal=0.8),
        "stainless": material("Stainless", (0.56, 0.57, 0.59), rough=0.32, metal=0.35),
        "anodized": material("Anodized", (0.018, 0.019, 0.022), rough=0.5, metal=0.35),
        "polymer": material("Polymer", (0.025, 0.025, 0.027), rough=0.8, metal=0.0),
        "rubber": material("Rubber", (0.02, 0.02, 0.02), rough=0.95, metal=0.0),
        "walnut": material("WalnutStock", (0.11, 0.045, 0.018), rough=0.55, metal=0.0),
        "dark": material("Inside", (0.012, 0.012, 0.013), rough=0.75, metal=0.2),
        "brass": material("Brass", (0.58, 0.39, 0.11), rough=0.35, metal=0.8),
        "copper": material("Copper", (0.43, 0.19, 0.09), rough=0.38, metal=0.8),
    }


def flat(ob):
    for p in ob.data.polygons:
        p.use_smooth = False
    return ob


def slab(name, pts, hw, mat, bev=0.8, x=0.0, seg=1):
    """A side outline (y, z) extruded across X to half width hw about x, edges bevelled."""
    ob = prism_yz(name, pts, x - hw, x + hw, mat)
    if bev > 0.0:
        bevel(ob, bev, seg)
    return flat(ob)


def soft(name, pts, hw, mat, rx=None, rz=None, seg=3, keep=None, x=0.0):
    """A rounded body (grip, stock, forend): the outline's long edges rolled over."""
    rx = hw * 0.55 if rx is None else rx
    rz = rx * 0.8 if rz is None else rz
    ob = round_prism(name, pts, x - hw, x + hw, mat, rx, rz, seg=seg, keep=keep)
    smooth(ob, 50.0)
    return ob


def block(name, x0, x1, y0, y1, z0, z1, mat, bev=0.8):
    ob = box(name, x0, x1, y0, y1, z0, z1, mat)
    if bev > 0.0:
        bevel(ob, bev, 1)
    return flat(ob)


def tube(name, r_out, r_in, y0, y1, mat, z=0.0, x=0.0, seg=16):
    ob = ring_y(name, r_out, r_in, y0, y1, z, mat, seg=seg, x=x)
    smooth(ob, 40.0)
    return ob


def barrel(name, steps, mat, dark, bore_r, z=0.0, x=0.0, seg=16):
    """A stepped barrel: steps = [(y0, y1, r), ...]; the last step is the muzzle, with a
    dark bore sunk into it."""
    obs = [cyl("%s%d" % (name, i), r, y0, y1, mat, x=x, z=z, verts=seg) for i, (y0, y1, r) in enumerate(steps)]
    y_end = steps[-1][1]
    obs.append(cyl(name + "Bore", bore_r, y_end - 6.0, y_end + 0.15, dark, x=x, z=z, verts=10))
    return join(obs, name)


def hex_y(name, r, y0, y1, mat, z=0.0, x=0.0, n=6, rot=0.0):
    """A flat-sided prism along Y (a nut, an octagonal can, a flash hider)."""
    pts = [(x + r * math.cos(rot + 2 * math.pi * i / n), z + r * math.sin(rot + 2 * math.pi * i / n)) for i in range(n)]
    return flat(prism_xz(name, pts, y0, y1, mat))


def rail(name, y0, y1, z, mat, hw=10.6, h=6.0, down=False, x=0.0, side=0):
    """Picatinny rail: a base and its teeth (5 mm lands, 10 mm pitch). z is the surface it
    sits on; down=True hangs it under that surface; side = -1 / +1 turns it onto the
    left / right face at x (z is then its centre height)."""
    sgn = -1.0 if down else 1.0
    obs = []
    n = max(1, int((y1 - y0 - 2.0) // 10.0))
    start = y0 + ((y1 - y0) - (n * 10.0 - 5.0)) / 2.0
    if side:
        obs.append(box(name + "Base", x, x + side * h * 0.45, y0, y1, z - hw * 0.72, z + hw * 0.72, mat))
        for i in range(n):
            ya = start + i * 10.0
            obs.append(box("%sT%d" % (name, i), x + side * h * 0.45, x + side * h, ya, ya + 5.0, z - hw, z + hw, mat))
    else:
        obs.append(box(name + "Base", x - hw * 0.72, x + hw * 0.72, y0, y1, z, z + sgn * h * 0.45, mat))
        for i in range(n):
            ya = start + i * 10.0
            obs.append(box("%sT%d" % (name, i), x - hw, x + hw, ya, ya + 5.0, z + sgn * h * 0.45, z + sgn * h, mat))
    ob = join(obs, name)
    return flat(ob)


def holes_x(ob, pts, r, hw, mat, verts=10):
    """Drill holes straight across the gun at (y, z) points."""
    for i, (y, z) in enumerate(pts):
        cut(ob, pin_x("Hole%d" % i, y, z, r, -hw, hw, mat, verts))
    return ob


def slots_x(ob, slots, hw, mat):
    """Cut slots across the gun: (y0, y1, z0, z1) boxes."""
    for i, (y0, y1, z0, z1) in enumerate(slots):
        cut(ob, box("Slot%d" % i, -hw, hw, y0, y1, z0, z1, mat))
    return ob


def grip(name, front_top, angle_deg, length, depth, hw, mat, rx=None, rz=None, heel=0.0, toe=0.0, swell=0.0):
    """A raked pistol grip. front_top = (y, z) of the top of its front strap; it runs
    `length` down a line raked back `angle_deg` from vertical and is `depth` deep. heel /
    toe lengthen the back / front at the bottom, swell bulges the backstrap. Returns the
    object and the frame the arms builder wants."""
    a = math.radians(angle_deg)
    d = (-math.sin(a), -math.cos(a))           # down the grip
    n = (-math.cos(a), math.sin(a))            # toward the back

    def at(t, s_):
        return (front_top[0] + d[0] * t + n[0] * s_, front_top[1] + d[1] * t + n[1] * s_)
    pts = [at(0.0, 0.0), at(length * 0.5, -1.0), at(length + toe, 0.0), at(length + heel, depth),
           at(length * 0.55, depth + swell), at(length * 0.2, depth + swell * 0.6), at(0.0, depth)]
    ob = soft(name, pts[::-1], hw, mat, rx=rx, rz=rz, keep=lambda p, q: False)
    return ob, {"front_top": [front_top[0], front_top[1]], "angle": angle_deg, "depth": depth}


def box_mag(name, top, length, depth, hw, mat, plate_mat, rake_deg=0.0, curve=0.0, steps=1, ribs=0, lips_mat=None, plate=3.0):
    """A box magazine hanging from top = (y of its front, z of its top), `length` long and
    `depth` deep (front to back, toward -Y), raked forward at the bottom by rake_deg and
    curved forward by `curve` mm at the bottom. Flat sides, bevelled."""
    y_f, z_t = top
    a = math.radians(rake_deg)

    def off(t):
        k = t / length
        return math.sin(a) * t + curve * k * k
    front, back = [], []
    n = max(1, steps)
    for i in range(n + 1):
        t = length * i / n
        front.append((y_f + off(t), z_t - t * math.cos(a)))
        back.append((y_f - depth + off(t), z_t - t * math.cos(a)))
    body = slab(name + "Body", front + back[::-1], hw, mat, bev=1.0)
    obs = [body]
    fy, fz = front[-1]
    by, bz = back[-1]
    obs.append(slab(name + "Plate", [(fy + 1.5, fz + 0.5), (fy + 1.5, fz - plate), (by - 1.5, bz - plate), (by - 1.5, bz + 0.5)], hw + 0.9,
                    plate_mat, bev=0.7))
    obs.append(block(name + "Lips", -hw * 0.72, hw * 0.72, y_f - depth + 2.0, y_f - 2.0, z_t - 1.0, z_t + 2.0, lips_mat or plate_mat, bev=0.4))
    for k in range(ribs):
        t0, t1 = length * 0.12, length * 0.9
        yy = y_f - depth * (k + 1) / (ribs + 1)
        obs += [prism_yz("%sRib%d_%d" % (name, k, sx), [(yy - 1.2 + off(t0), z_t - t0), (yy + 1.2 + off(t0), z_t - t0),
                                                         (yy + 1.2 + off(t1), z_t - t1), (yy - 1.2 + off(t1), z_t - t1)],
                         sx * hw - 0.2 * sx, sx * (hw + 0.8), mat) for sx in (-1, 1)]
    return flat(join(obs, name))


def trigger(pin, mat, length=20.0, hw=3.0, sweep_fwd=5.0):
    """A curved trigger hanging from its pin (y, z), pivoted there."""
    y, z = pin
    pts = [(y - 2.5, z + 2.0), (y + 3.0, z + 2.0), (y + 3.6, z - length * 0.45), (y + sweep_fwd, z - length),
           (y + sweep_fwd - 3.0, z - length), (y - 0.2, z - length * 0.5)]
    ob = slab("Trigger", pts, hw, mat, bev=0.6)
    pivot(ob, (0.0, y, z))
    return ob


def guard(path, hw, mat, thick=2.6, name="TriggerGuard"):
    """A trigger guard: a band along a (y, z) path."""
    return flat(sweep(name, path, hw * 2.0, thick, mat))


def post_sight(name, y, z_base, z_top, mat, hw=1.0, depth=3.0, ears=None, ear_h=None):
    """A front post, with protective ears either side if ears = their half spacing."""
    obs = [box(name + "Post", -hw, hw, y - depth / 2.0, y + depth / 2.0, z_base, z_top, mat)]
    if ears:
        eh = ear_h if ear_h is not None else z_top + 3.0
        for sx in (-1, 1):
            obs.append(prism_yz("%sEar%d" % (name, sx), [(y - depth * 1.6, z_base), (y + depth * 1.6, z_base), (y + depth * 0.8, eh), (y - depth * 0.8, eh)],
                                sx * ears - 1.0, sx * ears + 1.0, mat))
    return flat(join(obs, name))


def notch_sight(name, y, z_base, z_top, mat, hw=7.0, notch=1.5, notch_d=2.2, depth=4.0):
    """A rear blade with a square notch whose top is the sight line."""
    obs = [box(name + "L", -hw, -notch, y - depth / 2.0, y + depth / 2.0, z_base, z_top, mat),
           box(name + "R", notch, hw, y - depth / 2.0, y + depth / 2.0, z_base, z_top, mat),
           box(name + "B", -notch, notch, y - depth / 2.0, y + depth / 2.0, z_base, z_top - notch_d, mat)]
    return flat(join(obs, name))


def peep_sight(name, y, z, mat, r_in=1.4, r_out=5.0, base_z=None, hw=None, depth=3.0, seg=14):
    """A rear aperture: a ring at the sight line on a stem down to base_z."""
    obs = [ring_y(name + "Ring", r_out, r_in, y - depth / 2.0, y + depth / 2.0, z, mat, seg=seg)]
    if base_z is not None:
        w = hw if hw is not None else r_out
        obs.append(box(name + "Stem", -w, w, y - depth / 2.0, y + depth / 2.0, base_z, z - r_out + 0.6, mat))
    return flat(join(obs, name))


def markers(parent, muzzle, front, rear, port):
    """The empties the game reads: Muzzle, SightFront, SightRear (children of `parent`) and
    EjectionPort."""
    for nm, loc in (("Muzzle", muzzle), ("SightFront", front), ("SightRear", rear)):
        e = empty(nm, loc)
        e.parent = parent
    return empty("EjectionPort", port)


def child(ob, parent):
    bpy.context.view_layer.update()
    ob.parent = parent
    ob.matrix_parent_inverse = parent.matrix_world.inverted()
    return ob


def base_dims(muzzle_y, butt_y, front, rear, **more):
    d = {
        "overall_length_mm": muzzle_y - butt_y,
        "muzzle_y": muzzle_y * S,
        "sight_front": [0.0, front[1] * S, front[2] * S],
        "sight_rear": [0.0, rear[1] * S, rear[2] * S],
        "sight_radius_mm": front[1] - rear[1],
    }
    d.update(more)
    return d


def hold(grip_frame, grip_w, handguard_y, radius, forend_z, trigger_face, mag_top, **more):
    """The numbers arms_build.py's rifle hold wants (mm in, metres out where it says _m):
    the left hand wraps, palm up, a forend `radius` across (centre to its faces) whose
    middle is at height forend_z, between handguard_y. (A gun with a "vfg" entry gets
    a fist round that instead.)"""
    d = {
        "arms_grip": grip_frame, "grip_width_m": grip_w * S,
        "handguard_y": [handguard_y[0] * S, handguard_y[1] * S], "rail_top_m": radius * S, "forend_center_z_m": forend_z * S,
        "trigger_face": [trigger_face[0] * S, trigger_face[1] * S],
        "magazine_top": [0.0, mag_top[0] * S, mag_top[1] * S],
    }
    d.update(more)
    return d


def _center(ob):
    lo = [min(v.co[i] for v in ob.data.vertices) for i in range(3)]
    hi = [max(v.co[i] for v in ob.data.vertices) for i in range(3)]
    for v in ob.data.vertices:
        for i in range(3):
            v.co[i] -= (lo[i] + hi[i]) / 2.0
    ob.location = (0.0, 0.0, 0.0)
    ob.parent = None


def _tris():
    n = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            ob.data.calc_loop_triangles()
            n += len(ob.data.loop_triangles)
    return n


def export(asset_dir, stem, dims, mag=None, extras=None):
    """Write <stem>.glb (everything but the extras), <stem>_dims.json, then the gun's own
    Magazine node on its own as <mag[0]>.glb (mag = (file stem, object)) and each extra
    (objects that aren't part of the gun: a second magazine size, a speedloader) as
    <file>.glb, centred. extras = {file stem: object}."""
    extras = extras or {}
    os.makedirs(asset_dir, exist_ok=True)
    for ob in extras.values():
        bpy.context.scene.collection.objects.unlink(ob)
    print("%s: %d tris" % (stem, _tris()))
    with open(os.path.join(asset_dir, stem + "_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    for ob in bpy.context.scene.objects:
        ob.select_set(False)
    bpy.ops.export_scene.gltf(filepath=os.path.join(asset_dir, stem + ".glb"), export_format="GLB", export_apply=True, export_yup=True)
    alone = dict(extras)
    if mag:
        alone[mag[0]] = mag[1]
    for ob in list(bpy.context.scene.objects):
        if ob not in alone.values():
            bpy.data.objects.remove(ob, do_unlink=True)
        else:
            bpy.context.scene.collection.objects.unlink(ob)
    for file, ob in alone.items():
        bpy.context.scene.collection.objects.link(ob)
        _center(ob)
        bpy.ops.export_scene.gltf(filepath=os.path.join(asset_dir, file + ".glb"), export_format="GLB", export_apply=True, export_yup=True)
        bpy.context.scene.collection.objects.unlink(ob)
    print("wrote", stem + ".glb", " ".join(f + ".glb" for f in alone), json.dumps(dims))


def cone(name, r0, y0, r1, y1, mat, z=0.0, x=0.0, verts=16):
    """A tapered round along Y."""
    n = verts
    vs = [(x + r0 * math.cos(2 * math.pi * i / n), y0, z + r0 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    vs += [(x + r1 * math.cos(2 * math.pi * i / n), y1, z + r1 * math.sin(2 * math.pi * i / n)) for i in range(n)]
    faces = [list(range(n))[::-1], list(range(n, 2 * n))] + [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
    ob = from_data(name, vs, faces, mat)
    smooth(ob, 40.0)
    return ob


def cartridge(name, case_r, case_len, bullet_len, brass, bullet, x=0.0, z=0.0, y0=0.0, rim_r=None, neck=None, verts=10):
    """One round lying along Y, its head at y0: rim, case (necked if neck = (shoulder at,
    neck radius)), bullet."""
    obs = [cyl(name + "Rim", rim_r or case_r, y0, y0 + 1.4, brass, x=x, z=z, verts=verts)]
    if neck:
        sh, nr = neck
        obs.append(cyl(name + "Case", case_r, y0 + 1.4, y0 + sh, brass, x=x, z=z, verts=verts))
        obs.append(cone(name + "Sh", case_r, y0 + sh, nr, y0 + sh + (case_r - nr) * 1.3, brass, z=z, x=x, verts=verts))
        obs.append(cyl(name + "Neck", nr, y0 + sh + (case_r - nr) * 1.3, y0 + case_len, brass, x=x, z=z, verts=verts))
        br = nr * 0.92
    else:
        obs.append(cyl(name + "Case", case_r, y0 + 1.4, y0 + case_len, brass, x=x, z=z, verts=verts))
        br = case_r * 0.94
    obs.append(cone(name + "Bullet", br, y0 + case_len, br * 0.45, y0 + case_len + bullet_len, bullet, z=z, x=x, verts=verts))
    return join(obs, name)


def wheel(n, radius, cz, start=math.pi / 2.0):
    """(x, z) of n chambers round an axis at height cz, the first one on top."""
    return [(radius * math.cos(start + 2 * math.pi * k / n), cz + radius * math.sin(start + 2 * math.pi * k / n)) for k in range(n)]


def smooth_path(pts, n=3):
    """A curve through (y, z) points (Catmull-Rom), n pieces a span: for a round trigger
    guard or a curved strap traced from a few points."""
    out = []
    for i in range(len(pts) - 1):
        p0 = pts[max(i - 1, 0)]
        p1, p2 = pts[i], pts[i + 1]
        p3 = pts[min(i + 2, len(pts) - 1)]
        for k in range(n):
            t = k / float(n)
            out.append(tuple(0.5 * ((2 * p1[a]) + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t * t * t) for a in (0, 1)))
    out.append(tuple(pts[-1]))
    return out


def curve(pts, n=3):
    """A closed outline through (y, z) points (Catmull-Rom), n pieces a span. Give a point
    twice in a row to keep a sharp corner there."""
    m = len(pts)
    out = []
    for i in range(m):
        p0, p1, p2, p3 = pts[(i - 1) % m], pts[i], pts[(i + 1) % m], pts[(i + 2) % m]
        if p1 == p2:
            continue
        for k in range(n):
            t = k / float(n)
            out.append(tuple(0.5 * ((2 * p1[a]) + (-p0[a] + p2[a]) * t + (2 * p0[a] - 5 * p1[a] + 4 * p2[a] - p3[a]) * t * t
                                    + (-p0[a] + 3 * p1[a] - 3 * p2[a] + p3[a]) * t * t * t) for a in (0, 1)))
    return out
