"""Builds low-poly first-person arms (gloves + sleeves) gripping the M1911.

Usage:  python3 arms_build.py <asset_dir> [rifle|m16a2|benelli|shotgun|shotgun_pg|smg|bolt|mac10|mac10_strap|glock30|glock18|m9|python|akm|ump45|thompson|m14|aug|marlin|ump45_vfg|
        deagle|m29|uzi|tec9|mp7|vector|p90|famas|m60|spas12|sawedoff]
Writes <asset_dir>/arms.blend, <asset_dir>/arms.glb (or arms_rifle.* holding the M4A1,
arms_shotgun.* holding the Mossberg 500)
and textures in <asset_dir>/textures.

- Same space as m1911_build.py: millimetres -> metres, +Y = muzzle, +Z = up,
  +X = right. Place arms.glb and m1911.glb under the same parent and they line up.
- Rest pose = the two-handed 1911 grip. Other grips/animations are bone poses on top.
- Rigid skinning (each piece follows exactly one bone), like early-2000s viewmodels.
  Bones per side: Forearm, Hand, Thumb1-3, Index1-3, Middle1-3, Ring1-3, Pinky1-3.
"""
import json
import math
import os
import sys

import bpy  # must come first: it provides bmesh and mathutils
import bmesh
import numpy as np
from mathutils import Vector
from PIL import Image

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1911_build as mb  # noqa: E402
from m1911_build import GRIP_DEPTH, S, activate, gp, link, material, reset  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
TEX_DIR = os.path.join(ASSET_DIR, "textures")
mb.TEX_DIR = TEX_DIR  # material() loads textures from here


# --------------------------------------------------------------------- textures

def make_textures():
    os.makedirs(TEX_DIR, exist_ok=True)
    rng = np.random.default_rng(45)
    # Glove: dark synthetic fabric with faint stitching rows.
    g = np.zeros((64, 64, 3), np.float32) + np.array([34, 34, 36], np.float32)
    g += rng.normal(0, 3.0, (64, 64, 1))
    g[::16, :] += 10
    Image.fromarray(np.clip(g, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "glove.png"))
    # Knuckle guard: slightly lighter moulded plastic.
    k = np.zeros((32, 32, 3), np.float32) + np.array([52, 52, 55], np.float32)
    k += rng.normal(0, 2.0, (32, 32, 1))
    Image.fromarray(np.clip(k, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "knuckle.png"))
    # Sleeve: olive drab twill weave.
    ys, xs = np.mgrid[0:128, 0:128]
    weave = (((xs + ys) // 2) % 4 < 2).astype(np.float32)
    s = np.zeros((128, 128, 3), np.float32) + np.array([78, 82, 52], np.float32)
    s += weave[..., None] * 7.0 + rng.normal(0, 3.0, (128, 128, 1))
    Image.fromarray(np.clip(s, 0, 255).astype(np.uint8)).save(os.path.join(TEX_DIR, "sleeve.png"))


# --------------------------------------------------------------------- geometry helpers

# The pistol hold is laid out on the 1911's grip (m1911_build's gp). Another pistol moves
# that frame (pistol_grip): a different grip angle, front strap and depth (k scales the
# across-the-grip offsets), and SHIFT moves the free points (thumbs, trigger finger).
GRIP = {"k": 1.0, "shift": Vector((0.0, 0.0, 0.0))}


def G(t, s, x):
    """Grip coordinates (t down the front strap, s back across the grip, x sideways) -> world mm."""
    y, z = gp(t, s * GRIP["k"])
    return Vector((x, y, z))


def A(x, y, z):
    """A point placed by hand on the 1911 (a thumb, the trigger finger), moved with the grip."""
    return Vector((x, y, z)) + GRIP["shift"]


def pistol_grip(angle_deg, front_top, depth, shift):
    """Lay the pistol hold on another grip: front_top is where the 1911's front strap top
    (F0) falls on it, shift where its trigger is relative to the 1911's."""
    global GRIP_DEPTH
    a = math.radians(angle_deg)
    mb.D = Vector((-math.sin(a), -math.cos(a)))
    mb.N = Vector((-math.cos(a), math.sin(a)))
    mb.F0 = Vector(front_top)
    GRIP["k"] = depth / GRIP_DEPTH
    GRIP_DEPTH = depth
    GRIP["shift"] = Vector(shift)


def grip_center(t):
    return G(t, GRIP_DEPTH / 2.0, 0.0)


class Builder:
    """Collects mesh pieces, each bound rigidly to one bone, into a single skinned mesh."""

    def __init__(self):
        self.verts, self.faces, self.face_mat, self.vert_bone = [], [], [], []
        self.mats = {}
        self.bones = {}   # name -> (head, tail, parent)

    def mat_index(self, mat):
        if mat.name not in self.mats:
            self.mats[mat.name] = (len(self.mats), mat)
        return self.mats[mat.name][0]

    def add(self, verts, faces, mat, bone):
        base = len(self.verts)
        self.verts += [Vector(v) for v in verts]
        self.vert_bone += [bone] * len(verts)
        mi = self.mat_index(mat)
        for f in faces:
            self.faces.append([base + i for i in f])
            self.face_mat.append(mi)

    def bone(self, name, head, tail, parent=None):
        self.bones[name] = (Vector(head), Vector(tail), parent)

    def segment(self, p0, p1, w0, h0, w1, h1, up, mat, bone, ext0=0.0, ext1=0.0):
        """Tapered octagonal prism from p0 to p1. `up` points to the back of the finger/hand."""
        p0, p1 = Vector(p0), Vector(p1)
        a = (p1 - p0).normalized()
        side = a.cross(Vector(up)).normalized()
        upv = side.cross(a).normalized()
        ring = [(0.5, 0.3), (0.3, 0.5), (-0.3, 0.5), (-0.5, 0.3), (-0.5, -0.3), (-0.3, -0.5), (0.3, -0.5), (0.5, -0.3)]
        start, end = p0 - a * ext0, p1 + a * ext1
        verts = [start + side * (cx * w0) + upv * (cy * h0) for cx, cy in ring]
        verts += [end + side * (cx * w1) + upv * (cy * h1) for cx, cy in ring]
        n = len(ring)
        faces = [list(range(n))[::-1], list(range(n, 2 * n))]
        faces += [[i, (i + 1) % n, n + (i + 1) % n, n + i] for i in range(n)]
        self.add(verts, faces, mat, bone)

    def block(self, corners, mat, bone):
        """8 corners: bottom 4 then top 4 (same winding)."""
        faces = [[0, 1, 2, 3], [4, 5, 6, 7], [0, 1, 5, 4], [1, 2, 6, 5], [2, 3, 7, 6], [3, 0, 4, 7]]
        self.add(corners, faces, mat, bone)

    def finger(self, side, name, pts, widths, up_fn, mat, parent):
        """Three phalanges through 4 points; one bone per phalanx."""
        prev = parent
        for i in range(3):
            bname = f"{name}{i + 1}.{side}"
            p0, p1 = pts[i], pts[i + 1]
            w0, w1 = widths[i], widths[i + 1]
            up = up_fn((p0 + p1) / 2)
            self.segment(p0, p1, w0, w0 * 0.85, w1, w1 * 0.85, up, mat, bname,
                         ext0=w0 * 0.25, ext1=(w1 * 0.45 if i == 2 else w1 * 0.25))
            self.bone(bname, p0, p1, prev)
            prev = bname

    def build(self, name):
        me = bpy.data.meshes.new(name)
        me.from_pydata([v * S for v in self.verts], [], self.faces)
        me.update()
        for mi, mat in sorted(self.mats.values(), key=lambda m: m[0]):
            me.materials.append(mat)
        for poly, mi in zip(me.polygons, self.face_mat):
            poly.material_index = mi
            poly.use_smooth = False
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        bm.to_mesh(me)
        bm.free()
        ob = link(bpy.data.objects.new(name, me))

        # Armature.
        arm_data = bpy.data.armatures.new(name + "Rig")
        rig = link(bpy.data.objects.new(name + "Rig", arm_data))
        activate(rig)
        bpy.ops.object.mode_set(mode="EDIT")
        ebones = {}
        for bname, (head, tail, _parent) in self.bones.items():
            eb = arm_data.edit_bones.new(bname)
            eb.head, eb.tail = head * S, tail * S
            ebones[bname] = eb
        for bname, (_h, _t, parent) in self.bones.items():
            if parent:
                ebones[bname].parent = ebones[parent]
        bpy.ops.object.mode_set(mode="OBJECT")

        # Rigid weights.
        groups = {b: ob.vertex_groups.new(name=b) for b in self.bones}
        for vi, b in enumerate(self.vert_bone):
            groups[b].add([vi], 1.0, "REPLACE")
        mod = ob.modifiers.new("Armature", "ARMATURE")
        mod.object = rig
        ob.parent = rig

        activate(ob)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.uv.cube_project(cube_size=0.06)
        bpy.ops.object.mode_set(mode="OBJECT")
        return rig, ob


# --------------------------------------------------------------------- the arms

def build_arms():
    glove = material("Glove", (0.13, 0.13, 0.14), "glove.png", rough=0.85, metal=0.0)
    knuckle = material("KnuckleGuard", (0.2, 0.2, 0.21), "knuckle.png", rough=0.6, metal=0.0)
    sleeve = material("Sleeve", (0.3, 0.32, 0.2), "sleeve.png", rough=0.9, metal=0.0)
    b = Builder()

    def outward(t):
        """Back-of-finger direction for a finger wrapped around the grip at height t."""
        return lambda mid: (mid - grip_center(t)).normalized()

    # ================= RIGHT HAND (firing hand) =================
    # Wrist sits behind and below the grip; the palm covers the right grip panel.
    r_wrist = G(66, 84, 20)
    r_elbow = Vector((140, -360, -190))
    r_knuckles = G(38, -4, 30)
    b.bone("Forearm.R", r_elbow, r_wrist)
    b.bone("Hand.R", r_wrist, r_knuckles, "Forearm.R")
    # Sleeve + glove cuff.
    b.segment(r_elbow, r_wrist + (r_elbow - r_wrist).normalized() * 45, 80, 70, 70, 62, (0.3, 0, 1), sleeve, "Forearm.R")
    b.segment(r_wrist + (r_elbow - r_wrist).normalized() * 55, r_wrist, 62, 52, 56, 46, (0.3, 0, 1), glove, "Forearm.R")
    # Palm: knuckle edge at the front of the grip, heel back toward the wrist.
    # Palm: rounded slab on the right panel, knuckle edge at the front of the grip.
    b.segment(G(44, 60, 27), G(44, -6, 28), 84, 26, 86, 24, (1, 0, 0), glove, "Hand.R")
    # Heel / back of hand wrapping behind the back strap toward the wrist.
    b.segment(G(46, 50, 22), r_wrist, 70, 32, 58, 46, (1, 0, 0.2), glove, "Hand.R")
    # Knuckle guard on the back of the hand.
    b.segment(G(44, 24, 41), G(44, -3, 41), 66, 6, 70, 6, (1, 0, 0), knuckle, "Hand.R")

    # Thumb: wraps behind the grip under the beavertail and lies along the left side on the safety.
    thumb = [G(10, 58, 14), A(-12, -70, -22), A(-20, -46, -16), A(-20, -24, -14)]
    b.finger("R", "Thumb", thumb, [26, 22, 20, 18], lambda mid: Vector((-0.6, 0, 0.8)), glove, "Hand.R")

    # Index finger: along the right side of the frame, into the guard, pad on the trigger face.
    index = [G(5, -4, 22), A(15, 3, -36), A(-1, 8, -39), A(-8, 0, -40)]
    b.finger("R", "Index", index, [19, 18, 16, 15], lambda mid: Vector((0.3, 0.2, 1)).normalized(), glove, "Hand.R")

    # Middle, ring, pinky wrap around the front strap below the trigger guard.
    for name, t, w in (("Middle", 31, 20), ("Ring", 51, 19), ("Pinky", 70, 16)):
        pts = [G(t, -2, 24), G(t, -14, -12), G(t + 1, 6, -24), G(t + 1, 22, -21)]
        b.finger("R", name, pts, [w, w * 0.95, w * 0.88, w * 0.8], outward(t), glove, "Hand.R")

    # ================= LEFT HAND (support hand) =================
    # Palm on the left grip panel over the right fingertips; fingers wrap the front over the right hand.
    l_wrist = G(78, 82, -34)
    l_elbow = Vector((-190, -350, -230))
    l_knuckles = G(54, -6, -40)
    b.bone("Forearm.L", l_elbow, l_wrist)
    b.bone("Hand.L", l_wrist, l_knuckles, "Forearm.L")
    b.segment(l_elbow, l_wrist + (l_elbow - l_wrist).normalized() * 45, 80, 70, 70, 62, (-0.3, 0, 1), sleeve, "Forearm.L")
    b.segment(l_wrist + (l_elbow - l_wrist).normalized() * 55, l_wrist, 62, 52, 56, 46, (-0.3, 0, 1), glove, "Forearm.L")
    b.segment(G(58, 56, -38), G(58, -8, -38), 70, 24, 72, 22, (-1, 0, 0), glove, "Hand.L")
    b.segment(G(62, 48, -36), l_wrist, 64, 28, 56, 46, (-1, 0, 0.2), glove, "Hand.L")
    b.segment(G(58, 20, -51), G(58, -5, -51), 56, 6, 58, 6, (-1, 0, 0), knuckle, "Hand.L")

    # Support thumb points forward along the left side of the frame, under the right thumb.
    thumb_l = [G(30, 50, -28), A(-26, -54, -30), A(-23, -30, -27), A(-21, -7, -26)]
    b.finger("L", "Thumb", thumb_l, [26, 22, 20, 18], lambda mid: Vector((-0.8, 0, 0.6)), glove, "Hand.L")

    # Fingers wrap around the front, outside the right hand's fingers.
    for name, t, w in (("Index", 27, 18), ("Middle", 45, 19), ("Ring", 62, 18), ("Pinky", 78, 15)):
        pts = [G(t, -4, -32), G(t, -30, -6), G(t, -22, 22), G(t, -2, 31)]
        b.finger("L", name, pts, [w, w * 0.95, w * 0.88, w * 0.8], outward(t), glove, "Hand.L")

    return b.build("Arms")


def build_rifle_arms(dims_rel=("m4a1", "m4_dims.json"), over=None):
    """Arms holding the M4A1 (m4_import.py space, measurements from m4_dims.json): right
    hand on the A2 pistol grip with the index finger on the trigger and the thumb by the
    selector, left hand under the quad rail, palm up, fingers round the right side and
    the thumb along the left."""
    import json
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons", *dims_rel)) as fh:
        dims = json.load(fh)
    dims.update(over or {})          # a variant's own hold (the MAC-10's strap)
    glove = material("Glove", (0.13, 0.13, 0.14), "glove.png", rough=0.85, metal=0.0)
    knuckle = material("KnuckleGuard", (0.2, 0.2, 0.21), "knuckle.png", rough=0.6, metal=0.0)
    sleeve = material("Sleeve", (0.3, 0.32, 0.2), "sleeve.png", rough=0.9, metal=0.0)
    b = Builder()

    # Pistol grip frame: front strap line from GF0 down the grip, GN across toward the back.
    # (A gun's dims can give its own grip frame - the MP5's - as "arms_grip".)
    ag = dims.get("arms_grip", {})
    ang = math.radians(ag.get("angle", 26.0))
    gd = Vector((-math.sin(ang), -math.cos(ang)))
    gn = Vector((-math.cos(ang), math.sin(ang)))
    gf0 = Vector(ag.get("front_top", (-118.0, -52.0)))
    depth = ag.get("depth", 46.0)
    half_w = dims["grip_width_m"] * 1000.0 / 2.0

    def RG(t, s_, x):
        p = gf0 + gd * t + gn * s_
        return Vector((x, p.x, p.y))

    def rg_center(t):
        return RG(t, depth / 2.0, 0.0)

    def outward(t):
        return lambda mid: (mid - rg_center(t)).normalized()

    w = half_w + 5.5          # palm surface off the grip side
    # ================= RIGHT HAND (pistol grip) =================
    r_wrist = RG(62, depth + 14, w - 2)
    r_elbow = Vector((150, -400, -240))
    r_knuckles = RG(30, -4, w + 8)
    b.bone("Forearm.R", r_elbow, r_wrist)
    b.bone("Hand.R", r_wrist, r_knuckles, "Forearm.R")
    b.segment(r_elbow, r_wrist + (r_elbow - r_wrist).normalized() * 45, 80, 70, 70, 62, (0.3, 0, 1), sleeve, "Forearm.R")
    b.segment(r_wrist + (r_elbow - r_wrist).normalized() * 55, r_wrist, 62, 52, 56, 46, (0.3, 0, 1), glove, "Forearm.R")
    b.segment(RG(36, depth + 10, w + 2), RG(36, -4, w + 2), 80, 24, 82, 22, (1, 0, 0), glove, "Hand.R")
    b.segment(RG(42, depth + 4, w - 2), r_wrist, 66, 30, 56, 44, (1, 0, 0.2), glove, "Hand.R")
    b.segment(RG(36, depth - 6, w + 15), RG(36, -3, w + 15), 62, 6, 66, 6, (1, 0, 0), knuckle, "Hand.R")
    # Thumb: over the top of the grip and along the left side, resting above the selector.
    sel = Vector(dims.get("selector", [0.0, -0.1269, -0.0334])) * 1000.0
    tx = dims.get("thumb_x_extra", 0.0)      # a wide grip (the MAC-10's magazine well) pushes the thumb out
    thumb = [RG(4, depth + 2, w - 8), Vector((-15 - tx, sel.y - 22, sel.z + 2)), Vector((-19 - tx, sel.y - 6, sel.z + 4)), Vector((-19 - tx, sel.y + 11, sel.z + 5))]
    b.finger("R", "Thumb", thumb, [26, 22, 20, 18], lambda mid: Vector((-0.6, 0, 0.8)), glove, "Hand.R")
    # Index finger: from the front of the grip, pad on the trigger face.
    tip_y = dims["trigger_face"][0] * 1000.0 + 1.0
    tip_z = dims["trigger_face"][1] * 1000.0
    index = [Vector((w + 3, gf0.x - 10, gf0.y + 4)), Vector((12, tip_y - 12, tip_z + 9)), Vector((5, tip_y - 3, tip_z + 4)), Vector((0, tip_y, tip_z))]
    b.finger("R", "Index", index, [19, 18, 16, 15], lambda mid: Vector((0.3, 0.2, 1)).normalized(), glove, "Hand.R")
    # Middle, ring, pinky round the front strap below the trigger guard.
    for name, t, fw in (("Middle", 22, 20), ("Ring", 40, 19), ("Pinky", 58, 16)):
        pts = [RG(t, -2, w), RG(t, -13, -half_w + 2), RG(t + 1, 5, -w), RG(t + 1, 19, -w + 2)]
        b.finger("R", name, pts, [fw, fw * 0.95, fw * 0.88, fw * 0.8], outward(t), glove, "Hand.R")

    # ================= LEFT HAND (on a vertical foregrip) =================
    # dims "vfg": {y, z_top, len, r, rake} (mm, gun space): the grip hangs from (y, z_top),
    # r across flats, raked `rake` mm forward at the bottom. The fist closes round it:
    # palm on its left and back, fingers round the front to the right, thumb behind.
    if "vfg" in dims:
        v = dims["vfg"]
        vr = v["r"]
        a = v.get("rake", 0.0) / v["len"]
        vd = Vector((a, -1.0)).normalized()
        vn = Vector((-1.0, -a)).normalized()
        vf0 = Vector((v["y"] + vr, v["z_top"] - 6.0))
        vdepth = vr * 2.0

        def LG(t, s_, x):
            q = vf0 + vd * t + vn * s_
            return Vector((x, q.x, q.y))

        def lg_out(t):
            c = LG(t, vdepth / 2.0, 0.0)
            return lambda mid: (mid - c).normalized()
        wl = vr + 5.5
        l_wrist = LG(70, vdepth + 16, -wl + 2)
        l_elbow = Vector((-190, v["y"] - 330, -300))
        l_knuckles = LG(34, -4, -wl - 8)
        b.bone("Forearm.L", l_elbow, l_wrist)
        b.bone("Hand.L", l_wrist, l_knuckles, "Forearm.L")
        b.segment(l_elbow, l_wrist + (l_elbow - l_wrist).normalized() * 45, 80, 70, 70, 62, (-0.3, 0, 1), sleeve, "Forearm.L")
        b.segment(l_wrist + (l_elbow - l_wrist).normalized() * 55, l_wrist, 62, 52, 56, 46, (-0.3, 0, 1), glove, "Forearm.L")
        b.segment(LG(40, vdepth + 10, -wl - 2), LG(40, -4, -wl - 2), 80, 24, 82, 22, (-1, 0, 0), glove, "Hand.L")
        b.segment(LG(46, vdepth + 4, -wl + 2), l_wrist, 66, 30, 56, 44, (-1, 0, 0.2), glove, "Hand.L")
        b.segment(LG(40, vdepth - 6, -wl - 15), LG(40, -3, -wl - 15), 62, 6, 66, 6, (-1, 0, 0), knuckle, "Hand.L")
        for name, t, fw in (("Index", 10, 19), ("Middle", 29, 20), ("Ring", 48, 19), ("Pinky", 66, 16)):
            pts = [LG(t, -2, -wl), LG(t, -13, vr - 2), LG(t + 1, 5, wl), LG(t + 1, 19, wl - 2)]
            b.finger("L", name, pts, [fw, fw * 0.95, fw * 0.88, fw * 0.8], lg_out(t), glove, "Hand.L")
        thumb_v = [LG(14, vdepth + 4, -wl + 6), LG(4, vdepth + 9, -6), LG(0, vdepth + 7, 6), LG(-2, vdepth + 2, 13)]
        b.finger("L", "Thumb", thumb_v, [26, 22, 20, 18], lambda mid: Vector((0, -0.4, 0.9)).normalized(), glove, "Hand.L")
        return b.build("Arms")

    # ================= LEFT HAND (under the quad rail) =================
    # A forend below the barrel (the Remington 700's) gives its middle's height:
    # the hand wraps round that instead of the bore.
    fcz = dims.get("forend_center_z_m", 0.0) * 1000.0

    def LV(v):
        return Vector((v[0], v[1], v[2] + fcz))
    y0, y1 = dims["handguard_y"]
    yh = (y0 + y1) / 2.0 * 1000.0
    R = dims["rail_top_m"] * 1000.0      # rail tops this far from the bore, all round
    l_wrist = LV((-58 - (R - 24), yh - 14, -44 - (R - 24)))
    l_elbow = LV((-200, yh - 320, -290))
    l_knuckles = LV((12, yh, -R - 7))
    b.bone("Forearm.L", l_elbow, l_wrist)
    b.bone("Hand.L", l_wrist, l_knuckles, "Forearm.L")
    b.segment(l_elbow, l_wrist + (l_elbow - l_wrist).normalized() * 45, 80, 70, 70, 62, (-0.3, 0, 1), sleeve, "Forearm.L")
    b.segment(l_wrist + (l_elbow - l_wrist).normalized() * 55, l_wrist, 62, 52, 56, 46, (-0.3, 0, 1), glove, "Forearm.L")
    b.segment(LV((-40, yh, -R - 12)), LV((12, yh, -R - 9)), 78, 24, 80, 22, (0, 0, -1), glove, "Hand.L")
    b.segment(LV((-36, yh - 4, -R - 14)), l_wrist, 66, 28, 56, 44, (0, 0, -1), glove, "Hand.L")
    b.segment(LV((-22, yh, -R - 25)), LV((10, yh, -R - 22)), 64, 6, 66, 6, (0, 0, -1), knuckle, "Hand.L")
    for name, dy, fw in (("Index", 27, 18), ("Middle", 9, 19), ("Ring", -9, 18), ("Pinky", -26, 15)):
        y = yh + dy
        pts = [LV((14, y, -R - 7)), LV((R + 3, y, -R + 6)), LV((R + 6, y, -1)), LV((R + 3, y, R - 12))]
        b.finger("L", name, pts, [fw, fw * 0.95, fw * 0.88, fw * 0.8], lambda mid: Vector((mid.x, 0, mid.z - fcz)).normalized(), glove, "Hand.L")
    thumb_l = [LV((-24, yh - 18, -R - 10)), LV((-R - 5, yh + 2, -R - 1)), LV((-R - 6, yh + 20, -R + 6)), LV((-R - 5, yh + 36, -R + 11))]
    b.finger("L", "Thumb", thumb_l, [26, 22, 20, 18], lambda mid: Vector((-0.8, 0, -0.6)), glove, "Hand.L")

    return b.build("Arms")


def build_shotgun_arms(dims_file="m500_dims.json", folder="m500"):
    """Arms holding the Mossberg 500 (m500_build.py space, measurements from m500_dims.json):
    right hand round the wrist of the stock, index finger on the trigger, thumb over the
    top of the wrist; left hand under the forend, palm up, fingers round the right side
    and the thumb along the left (the game slides the left arm back with the forend)."""
    import json
    with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons", folder, dims_file)) as fh:
        dims = json.load(fh)
    glove = material("Glove", (0.13, 0.13, 0.14), "glove.png", rough=0.85, metal=0.0)
    knuckle = material("KnuckleGuard", (0.2, 0.2, 0.21), "knuckle.png", rough=0.6, metal=0.0)
    sleeve = material("Sleeve", (0.3, 0.32, 0.2), "sleeve.png", rough=0.9, metal=0.0)
    b = Builder()

    # Wrist frame: the front strap (underside of the wrist behind the trigger guard) runs
    # down and back at wrist_angle_deg from vertical; GN goes across to the top of the wrist.
    ang = math.radians(dims["wrist_angle_deg"])
    gd = Vector((-math.sin(ang), -math.cos(ang)))
    gn = Vector((-math.cos(ang), math.sin(ang)))
    gf0 = Vector(dims["wrist_front_top"]) * 1000.0
    depth = dims["wrist_depth_m"] * 1000.0
    half_w = dims["wrist_width_m"] * 1000.0 / 2.0

    def RG(t, s_, x):
        p = gf0 + gd * t + gn * s_
        return Vector((x, p.x, p.y))

    def rg_center(t):
        return RG(t, depth / 2.0, 0.0)

    def outward(t):
        return lambda mid: (mid - rg_center(t)).normalized()

    w = half_w + 5.5
    # ================= RIGHT HAND (wrist of the stock) =================
    r_wrist = RG(64, depth + 12, w - 2)
    r_elbow = Vector((150, r_wrist.y - 330, -250))
    r_knuckles = RG(30, -4, w + 8)
    b.bone("Forearm.R", r_elbow, r_wrist)
    b.bone("Hand.R", r_wrist, r_knuckles, "Forearm.R")
    b.segment(r_elbow, r_wrist + (r_elbow - r_wrist).normalized() * 45, 80, 70, 70, 62, (0.3, 0, 1), sleeve, "Forearm.R")
    b.segment(r_wrist + (r_elbow - r_wrist).normalized() * 55, r_wrist, 62, 52, 56, 46, (0.3, 0, 1), glove, "Forearm.R")
    b.segment(RG(36, depth + 10, w + 2), RG(36, -4, w + 2), 80, 24, 82, 22, (1, 0, 0), glove, "Hand.R")
    b.segment(RG(42, depth + 4, w - 2), r_wrist, 66, 30, 56, 44, (1, 0, 0.2), glove, "Hand.R")
    b.segment(RG(36, depth - 6, w + 15), RG(36, -3, w + 15), 62, 6, 66, 6, (1, 0, 0), knuckle, "Hand.R")
    # Thumb: up over the top of the wrist and down the left side.
    top = RG(14, depth + 3, 0.0)
    thumb = [RG(8, depth + 2, w - 8), Vector((4, top.y + 6, top.z + 5)), Vector((-12, top.y + 14, top.z + 1)), Vector((-w, top.y + 22, top.z - 8))]
    b.finger("R", "Thumb", thumb, [26, 22, 20, 18], lambda mid: Vector((0, -0.3, 1)).normalized(), glove, "Hand.R")
    # Index finger: forward from the front of the wrist, pad on the trigger.
    tip_y = dims["trigger_face"][0] * 1000.0 + 1.0
    tip_z = dims["trigger_face"][1] * 1000.0
    index = [Vector((w + 3, gf0.x - 4, gf0.y - 2)), Vector((11, tip_y - 16, tip_z + 6)), Vector((5, tip_y - 5, tip_z + 2)), Vector((0, tip_y, tip_z))]
    b.finger("R", "Index", index, [19, 18, 16, 15], lambda mid: Vector((0.3, 0.2, 1)).normalized(), glove, "Hand.R")
    for name, t, fw in (("Middle", 20, 20), ("Ring", 38, 19), ("Pinky", 56, 16)):
        pts = [RG(t, -2, w), RG(t, -13, -half_w + 2), RG(t + 1, 5, -w), RG(t + 1, 19, -w + 2)]
        b.finger("R", name, pts, [fw, fw * 0.95, fw * 0.88, fw * 0.8], outward(t), glove, "Hand.R")

    # ================= LEFT HAND (under the forend) =================
    y0, y1 = dims["forend_y"]
    yh = (y0 + y1) / 2.0 * 1000.0
    zc = dims["forend_center_z"] * 1000.0
    R = dims["forend_radius_m"] * 1000.0 + 2.0
    C = Vector((0, 0, zc))
    l_wrist = Vector((-58 - (R - 24), yh - 14, -44 - (R - 24))) + C
    l_elbow = Vector((-200, yh - 320, -290)) + C
    l_knuckles = Vector((12, yh, -R - 7)) + C
    b.bone("Forearm.L", l_elbow, l_wrist)
    b.bone("Hand.L", l_wrist, l_knuckles, "Forearm.L")
    b.segment(l_elbow, l_wrist + (l_elbow - l_wrist).normalized() * 45, 80, 70, 70, 62, (-0.3, 0, 1), sleeve, "Forearm.L")
    b.segment(l_wrist + (l_elbow - l_wrist).normalized() * 55, l_wrist, 62, 52, 56, 46, (-0.3, 0, 1), glove, "Forearm.L")
    b.segment(Vector((-40, yh, -R - 12)) + C, Vector((12, yh, -R - 9)) + C, 78, 24, 80, 22, (0, 0, -1), glove, "Hand.L")
    b.segment(Vector((-36, yh - 4, -R - 14)) + C, l_wrist, 66, 28, 56, 44, (0, 0, -1), glove, "Hand.L")
    b.segment(Vector((-22, yh, -R - 25)) + C, Vector((10, yh, -R - 22)) + C, 64, 6, 66, 6, (0, 0, -1), knuckle, "Hand.L")
    for name, dy, fw in (("Index", 27, 18), ("Middle", 9, 19), ("Ring", -9, 18), ("Pinky", -26, 15)):
        y = yh + dy
        pts = [Vector((14, y, -R - 7)) + C, Vector((R + 3, y, -R + 6)) + C, Vector((R + 6, y, -1)) + C, Vector((R + 2, y, R - 12)) + C]
        b.finger("L", name, pts, [fw, fw * 0.95, fw * 0.88, fw * 0.8], lambda mid: Vector((mid.x, 0, mid.z - zc)).normalized(), glove, "Hand.L")
    thumb_l = [Vector((-24, yh - 18, -R - 10)) + C, Vector((-R - 5, yh + 2, -R - 1)) + C, Vector((-R - 6, yh + 20, -R + 6)) + C, Vector((-R - 5, yh + 36, -R + 11)) + C]
    b.finger("L", "Thumb", thumb_l, [26, 22, 20, 18], lambda mid: Vector((-0.8, 0, -0.6)), glove, "Hand.L")

    return b.build("Arms")


FUN_PISTOLS = ("deagle", "m29")
FUN_RIFLES = ("uzi", "tec9", "mp7", "vector", "p90", "famas", "m60")
FUN_SHOTGUNS = ("spas12", "sawedoff")


if __name__ == "__main__":
    reset()
    make_textures()
    variant = sys.argv[2] if len(sys.argv) > 2 else ""
    rifle = variant == "rifle"
    if variant == "smg":              # the MP5 (mp5_build.py writes its grip and handguard)
        rig, arms = build_rifle_arms(("mp5", "mp5_dims.json"))
    elif variant == "bolt":           # the Remington 700 (r700_build.py writes its grip and forend)
        rig, arms = build_rifle_arms(("r700", "r700_dims.json"))
    elif variant == "m16a2":          # the M16A2, left hand at the middle of its rifle-length handguard (m16a2_import.py)
        rig, arms = build_rifle_arms(("m16a2", "m16a2_dims.json"))
    elif variant == "akm":            # the AKM (akm_build.py writes its grip and lower handguard)
        rig, arms = build_rifle_arms(("akm", "akm_dims.json"))
    elif variant == "ump45":          # the UMP45, left hand under the handguard (ump45_build.py writes the hold)
        rig, arms = build_rifle_arms(("ump45", "ump45_dims.json"))
    elif variant == "aug":            # the Steyr AUG, left hand on its front grip (aug_import.py writes the hold)
        rig, arms = build_rifle_arms(("aug", "aug_dims.json"))
    elif variant == "saiga":          # the Saiga-12K, left hand on the polymer handguard (saiga_build.py writes the hold)
        rig, arms = build_rifle_arms(("saiga", "saiga_dims.json"))
    elif variant == "scar":           # the FN SCAR-L, left hand under the front of the upper (scar_build.py writes the hold)
        rig, arms = build_rifle_arms(("scar", "scar_dims.json"))
    elif variant == "stg44":          # the StG 44, left hand round the gas housing (stg44_build.py writes the hold)
        rig, arms = build_rifle_arms(("stg44", "stg44_dims.json"))
    elif variant == "garand":         # the M1 Garand, left hand under the rear handguard (garand_build.py writes the hold)
        rig, arms = build_rifle_arms(("garand", "garand_dims.json"))
    elif variant == "k98":            # the Kar98k, right hand round its semi-pistol grip, left under the forend (k98_build.py writes the hold)
        rig, arms = build_rifle_arms(("k98", "k98_dims.json"))
    elif variant == "fal":            # the FN FAL, left hand round the handguard (fal_build.py writes the hold)
        rig, arms = build_rifle_arms(("fal", "fal_dims.json"))
    elif variant == "m14":            # the M14, left hand round the tall handguard (m14_build.py writes the hold)
        rig, arms = build_rifle_arms(("m14", "m14_dims.json"))
    elif variant == "ppsh":           # the PPSh-41, right hand round the stock's wrist, left on the jacket (ppsh_build.py writes the hold)
        rig, arms = build_rifle_arms(("ppsh", "ppsh_dims.json"))
    elif variant == "mp40":           # the MP40, left hand round the magazine housing (mp40_build.py writes the hold)
        rig, arms = build_rifle_arms(("mp40", "mp40_dims.json"))
    elif variant == "thompson":       # the Thompson, left hand round the forend (thompson_build.py writes the hold)
        rig, arms = build_rifle_arms(("thompson", "thompson_dims.json"))
    elif variant == "ump45_vfg":      # the UMP45, left hand on the vertical foregrip (ump45_parts_build.py)
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons", "ump45", "ump45_dims.json")) as fh:
            _d = json.load(fh)
        rig, arms = build_rifle_arms(("ump45", "ump45_dims.json"), {"vfg": {
            "y": _d["vfg_y_m"] * 1000.0, "z_top": _d["bottom_rail_bot_m"] * 1000.0 - 9.0, "len": 110.0, "r": 14.0, "rake": 6.0}})
    elif variant == "m1911":          # the 1911s: the pistol hold on their 17 degree, 51 mm grip (m1911_family_build.py, traced from a photo)
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons", "m1911", "m1911_dims.json")) as fh:
            _d = json.load(fh)
        pistol_grip(_d["grip_angle_deg"], tuple(_d["front_top_mm"]), 51.0, (0.0, 3.4, -1.2))
        rig, arms = build_arms()
    elif variant == "glock30":        # the Glock 30: the pistol hold on its 22 degree, 52 mm grip (glock30_build.py)
        pistol_grip(22.0, (-6.3, -32.3), 52.0, (0.0, 7.5, 1.0))
        rig, arms = build_arms()
    elif variant == "glock18":        # the Glock 18: the pistol hold on its 22 degree, 49 mm grip (glock18_build.py)
        pistol_grip(22.0, (-6.3, -32.3), 49.0, (0.0, 7.5, 1.0))
        rig, arms = build_arms()
    elif variant == "m9":             # the Beretta M9: the pistol hold on its 14 degree, 56 mm grip (m9_build.py, traced from a photo)
        pistol_grip(14.3, (-26.7, -46.5), 56.0, (0.0, 1.5, -9.5))
        rig, arms = build_arms()
    elif variant == "python":         # the Colt Python: the pistol hold on its raked walnut grip (python_build.py, traced from a photo)
        pistol_grip(25.0, (-14.3, -61.0), 56.0, (0.0, 8.6, -17.6))
        rig, arms = build_arms()
    elif variant == "mac10":          # the MAC-10, left hand round the front of the receiver (mac10_build.py writes the hold)
        rig, arms = build_rifle_arms(("mac10", "mac10_dims.json"))
    elif variant == "mac10_strap":    # the MAC-10, left hand through the strap (its bottom loop, mac10_parts_build.py)
        rig, arms = build_rifle_arms(("mac10", "mac10_dims.json"), {"handguard_y": [0.050, 0.082], "rail_top_m": 0.009,
                                                                    "forend_center_z_m": -0.074})
    elif variant in FUN_PISTOLS:       # the Desert Eagle and the Model 29: the pistol hold on their grips (their builders write the frame)
        with open(os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "weapons", variant, variant + "_dims.json")) as fh:
            _d = json.load(fh)
        pistol_grip(_d["grip_angle_deg"], tuple(_d["front_top_mm"]), _d["grip_depth_mm"], tuple(_d["arms_shift"]))
        rig, arms = build_arms()
    elif variant in FUN_RIFLES:        # the Uzi, TEC-9, MP7, Vector, P90, FAMAS and M60 (their builders write the hold)
        rig, arms = build_rifle_arms((variant, variant + "_dims.json"))
    elif variant in FUN_SHOTGUNS:      # the SPAS-12 (pistol grip, pump forend) and the sawed-off (its cut-down wrist, the forend)
        rig, arms = build_shotgun_arms(variant + "_dims.json", variant)
    elif variant == "benelli":          # the Benelli M4: right hand on its pistol grip, left under the forend (benelli_build.py writes the frame)
        rig, arms = build_shotgun_arms("benelli_dims.json", "benelli")
    elif variant == "m1897":           # the Winchester 1897: round the wrist of its straight stock, under the slide
        rig, arms = build_shotgun_arms("m1897_dims.json", "m1897")
    elif variant == "marlin":          # the Marlin 1894: round the wrist of its straight stock, under its forend
        rig, arms = build_shotgun_arms("marlin_dims.json", "marlin")
    elif variant == "shotgun_pg":       # the Mossberg with the pistol-grip stock (m500_parts_build.py writes the grip frame)
        rig, arms = build_shotgun_arms("stock_m500_pg_dims.json")
    else:
        rig, arms = build_rifle_arms() if rifle else (build_shotgun_arms() if variant == "shotgun" else build_arms())
    tris = sum(len(p.vertices) - 2 for p in arms.data.polygons)
    print(f"Arms: {tris} tris, {len(rig.data.bones)} bones")
    stem = {"rifle": "arms_rifle", "shotgun": "arms_shotgun", "shotgun_pg": "arms_shotgun_pg", "smg": "arms_smg", "bolt": "arms_bolt",
            "mac10": "arms_mac10", "mac10_strap": "arms_mac10_strap", "m1911": "arms_m1911", "glock30": "arms_glock30", "glock18": "arms_glock18", "m9": "arms_m9", "python": "arms_python", "m16a2": "arms_m16a2", "benelli": "arms_benelli", "akm": "arms_akm",
            "ump45": "arms_ump45", "thompson": "arms_thompson", "mp40": "arms_mp40", "ppsh": "arms_ppsh", "m14": "arms_m14", "fal": "arms_fal", "garand": "arms_garand", "k98": "arms_k98", "stg44": "arms_stg44", "scar": "arms_scar", "saiga": "arms_saiga", "aug": "arms_aug", "marlin": "arms_marlin", "m1897": "arms_m1897", "ump45_vfg": "arms_ump45_vfg"}.get(variant, "arms_" + variant if variant in FUN_PISTOLS + FUN_RIFLES + FUN_SHOTGUNS else "arms")
    blend = os.path.join(ASSET_DIR, stem + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    bpy.ops.export_scene.gltf(
        filepath=os.path.join(ASSET_DIR, stem + ".glb"),
        export_format="GLB",
        export_yup=True,
        export_skins=True,
        export_animations=False,
    )
    print("wrote", blend, "and", stem + ".glb")
