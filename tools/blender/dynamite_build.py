"""Builds a stick of dynamite (from the user's picture).

Usage:  python3 dynamite_build.py <asset_dir>
Writes <asset_dir>/dynamite.glb.

A stick as sold: a waxed red paper cartridge 8 in long and 1 1/4 in across (200 x 32 mm,
about 190 g), "DYNAMITE" printed down it in black, the ends folded in; a length of
safety fuse out of the top end, curling over to one side.

Nodes: "Dynamite" (the stick), its children "Fuse0".."Fuse7" (the fuse in eight pieces,
from the stick out to the tip) and empties "Burn0".."Burn8" (where it's burning when
that many pieces are gone: Burn0 is the tip, Burn8 the stick's end). The game hides the
pieces as the fuse burns down and puts the sparks at the burn point.
Origin at the stick's middle; +Z up (Godot +Y) along it, the fuse at the top.
"""
import math
import os
import sys
import tempfile

import bpy
import bmesh  # noqa: E402  (after bpy)
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from m500_build import S, material, reset  # noqa: E402

ASSET_DIR = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")
L = 200.0                 # stick length, mm
R = 16.0                  # radius
FUSE_R = 1.4
# The fuse out of the top: up, then curling over to one side (as in the picture).
FUSE = [(0.0, 0.0, L / 2 - 6.0), (0.0, 0.0, L / 2 + 8.0), (1.5, 0.0, L / 2 + 24.0), (7.0, 0.0, L / 2 + 40.0),
        (17.0, 0.0, L / 2 + 53.0), (30.0, 0.0, L / 2 + 61.0), (44.0, 0.0, L / 2 + 62.0), (56.0, 0.0, L / 2 + 55.0),
        (64.0, 0.0, L / 2 + 44.0)]
PIECES = 8


def label_png():
    """The paper: red, a little uneven, "DYNAMITE" down the stick twice round it, black.
    u runs round the stick (0..1 = all the way), v along it (0 bottom, 1 top)."""
    from PIL import Image, ImageDraw, ImageFont, ImageFilter
    import random
    W, H = 512, 1024
    img = Image.new("RGB", (W, H), (178, 44, 32))
    rnd = random.Random(7)
    px = img.load()
    for y in range(H):
        for x in range(W):
            n = rnd.randint(-9, 9)
            r, g, b = px[x, y]
            px[x, y] = (r + n, g + n // 2, b + n // 2)
    img = img.filter(ImageFilter.GaussianBlur(0.8))
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 150)
    word = "DYNAMITE"
    tw, th = font.getbbox(word)[2:]
    strip = Image.new("L", (tw + 20, th + 30), 0)
    ImageDraw.Draw(strip).text((10, 0), word, font=font, fill=235)
    strip = strip.rotate(-90, expand=True)              # reads down the stick, top to bottom
    sw, sh = strip.size
    k = (H * 0.78) / sh
    strip = strip.resize((max(1, int(sw * k)), int(sh * k)))
    ink = Image.new("RGB", strip.size, (22, 16, 14))
    for cx in (0.25, 0.75):                              # front and back
        img.paste(ink, (int(cx * W - strip.size[0] / 2), int(H * 0.11)), strip)
    # The folded ends: a little darker.
    d = ImageDraw.Draw(img)
    for y0, y1 in ((0, 22), (H - 22, H)):
        d.rectangle([0, y0, W, y1], fill=(150, 36, 26))
    path = os.path.join(tempfile.gettempdir(), "dynamite_label.png")
    img.save(path)
    return path


def stick(mat, cap_mat):
    """The cartridge: a 20-sided tube with UVs (u round, v along), the ends pinched in."""
    bm = bmesh.new()
    uv = bm.loops.layers.uv.new("UVMap")
    n = 20
    zs = [-L / 2, L / 2]
    rings = []
    for z in zs:
        rings.append([bm.verts.new((R * math.cos(2 * math.pi * i / n) * S, R * math.sin(2 * math.pi * i / n) * S, z * S)) for i in range(n)])
    for i in range(n):
        j = (i + 1) % n
        f = bm.faces.new((rings[0][i], rings[0][j], rings[1][j], rings[1][i]))
        u0, u1 = i / n, (i + 1) / n
        for loop, (u, v) in zip(f.loops, ((u0, 0.0), (u1, 0.0), (u1, 1.0), (u0, 1.0))):
            loop[uv].uv = (u, v)
    # The ends: folded in, a shallow cone in the cap colour.
    for k, z in ((0, -L / 2), (1, L / 2)):
        c = bm.verts.new((0.0, 0.0, (z + (-3.0 if k == 0 else 3.0)) * S))
        for i in range(n):
            j = (i + 1) % n
            f = bm.faces.new((rings[k][j], rings[k][i], c) if k == 0 else (rings[k][i], rings[k][j], c))
            f.material_index = 1
            for loop in f.loops:
                loop[uv].uv = (0.5, 0.01 if k == 0 else 0.99)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new("Dynamite")
    bm.to_mesh(me)
    bm.free()
    for p in me.polygons:
        p.use_smooth = p.material_index == 0
    ob = bpy.data.objects.new("Dynamite", me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    me.materials.append(cap_mat)
    return ob


def tube(name, pts, r, mat, sides=6):
    """A round cord along 3D points (mm)."""
    bm = bmesh.new()
    pts = [Vector(p) for p in pts]
    rings = []
    for i, p in enumerate(pts):
        t = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = Vector((0, 1, 0)) if abs(t.y) < 0.9 else Vector((1, 0, 0))
        u = t.cross(a).normalized()
        w = t.cross(u).normalized()
        rings.append([bm.verts.new(((p + (u * math.cos(2 * math.pi * k / sides) + w * math.sin(2 * math.pi * k / sides)) * r) * S)) for k in range(sides)])
    for i in range(len(rings) - 1):
        for k in range(sides):
            m = (k + 1) % sides
            bm.faces.new((rings[i][k], rings[i][m], rings[i + 1][m], rings[i + 1][k]))
    bm.faces.new(list(reversed(rings[-1])))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    ob = bpy.data.objects.new(name, me)
    bpy.context.collection.objects.link(ob)
    me.materials.append(mat)
    return ob


def along(pts, t):
    """The point a fraction t of the way along a polyline."""
    segs = [(Vector(pts[i]), Vector(pts[i + 1])) for i in range(len(pts) - 1)]
    total = sum((b - a).length for a, b in segs)
    d = t * total
    for a, b in segs:
        l = (b - a).length
        if d <= l:
            return a + (b - a) * (d / l if l > 0 else 0.0)
        d -= l
    return Vector(pts[-1])


def build():
    reset()
    paper = material("DynamitePaper", (0.7, 0.17, 0.12), rough=0.55, metal=0.0)
    nodes, links = paper.node_tree.nodes, paper.node_tree.links
    bsdf = next(nd for nd in nodes if nd.type == "BSDF_PRINCIPLED")
    tn = nodes.new("ShaderNodeTexImage")
    tn.image = bpy.data.images.load(label_png())
    tn.image.pack()
    links.new(tn.outputs["Color"], bsdf.inputs["Base Color"])
    cap = material("DynamiteEnd", (0.55, 0.13, 0.09), rough=0.7, metal=0.0)
    cord = material("DynamiteFuse", (0.55, 0.42, 0.26), rough=0.95, metal=0.0)

    root = stick(paper, cap)
    # The fuse in eight pieces, stick to tip, each a little longer than its share so
    # they meet without a gap; Burn markers at the joins (Burn0 = the tip).
    total_pts = 48
    fine = [along(FUSE, i / (total_pts - 1)) for i in range(total_pts)]
    per = (total_pts - 1) / PIECES
    pieces = []
    for k in range(PIECES):
        a = int(round(k * per))
        b = int(round((k + 1) * per))
        pieces.append(tube("Fuse%d" % k, [tuple(p) for p in fine[a:b + 1]], FUSE_R, cord))
    for k in range(PIECES + 1):
        # Burn k: k pieces gone from the tip.
        p = fine[int(round((PIECES - k) * per))]
        e = bpy.data.objects.new("Burn%d" % k, None)
        e.location = p * S
        bpy.context.collection.objects.link(e)
        e.parent = root
    for ob in pieces:
        ob.parent = root
    bpy.ops.object.select_all(action="DESELECT")
    for o in bpy.context.collection.objects:
        o.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ASSET_DIR, "dynamite.glb"), export_format="GLB", use_selection=True,
                              export_apply=True, export_yup=True)
    print("wrote dynamite.glb")


if __name__ == "__main__":
    os.makedirs(ASSET_DIR, exist_ok=True)
    build()
