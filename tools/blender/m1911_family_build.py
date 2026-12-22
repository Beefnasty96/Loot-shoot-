"""Builds the 1911 family from one shape, traced from the user's photo of a stainless Colt
Government Model (right side, muzzle right, 447 x 447):

  m1911       the stainless Government Model: rosewood double-diamonds, GI-style sights,
              spur hammer, short grip-safety tang, relief cut behind the trigger.
  m1911_ww1   a WWI M1911 (the user's photo of a worn blued one): long trigger, flat
              mainspring housing with a lanyard loop, fine rear serrations, small port,
              wide spur hammer, walnut double-diamonds, no relief cut.
  m1911_tac   a modern railed 1911 (the user's photo of a black one): Picatinny rail on a
              longer dust cover, beavertail grip safety with a memory bump, skeleton
              hammer, ambidextrous extended safety, slanted front and rear serrations,
              Novak-style 3-dot sights, flat trigger, magwell, black G10 grips.

Usage:  python3 -I m1911_family_build.py <repo_root> [m1911 m1911_ww1 m1911_tac parts]
Writes assets/weapons/<id>/<id>.glb (+ .blend) for each gun and, for "parts", the 1911
parts that are their own models (assets/weapons/parts/: the three grips, both stock
sights, night sights, rubber grips, the rail adapter, the threaded barrel).

Space: mm -> m, +Y = muzzle, +Z = up, +X = right, bore on Z = 0; exported Y-up so
Godot sees -Z forward. The photo's scale is 0.492 mm a pixel (8.6 in overall, 5.4 in
high: between Colt's 8.5 x 5.5 figures and the photo's own proportions); the bushing's
face is at Y 131.5, the bore at photo row 124. Breech face at Y 4.5 (5 in barrel).

Every sight set has its rear top and front top 20.4 mm over the bore (the notch 1.8 mm
deep), so any sights on any of the three line up with the same eye (rig view aim -0.0204).

Game nodes (as the old model): Frame (with the grip safety, mainspring housing and
controls), Grips<Kind> (its own grips: a part's model_node), Slide (carries
Sights<Kind>), Barrel, Hammer (cocked; pivot on its pin, falls -38 deg), Trigger,
Magazine. Markers: Muzzle, SightRear, SightFront, EjectionPort.
"""
import json
import math
import os
import sys

import bpy  # noqa: F401  (first: it provides bmesh and mathutils)
import numpy as np
from mathutils import Vector
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import m1911_build as mb  # noqa: E402
from m1911_build import S, box, cut, cyl_x, cyl_y, empty, from_data, join, link, prism_xz, prism_yz, reset, set_pivot, uv_box  # noqa: E402
from m500_build import bevel, smooth  # noqa: E402

ROOT = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else ".")

# ------------------------------------------------------------------ photo -> gun space
K = 0.492


def ph(px, py):
    """A point on the stainless Colt photo -> (y, z) mm."""
    return (131.5 - (446.0 - px) * K, (124.0 - py) * K)


def phs(pts):
    return [ph(*p) for p in pts]


# The grip: the front strap runs at 17.2 degrees (photo rows 252 to 357).
GA = math.radians(17.2)
D = Vector((-math.sin(GA), -math.cos(GA)))     # down the grip (y, z)
N = Vector((-math.cos(GA), math.sin(GA)))      # across the grip, toward the back
_mid = Vector(ph(127.0, 304.5))
FT = _mid + D * ((-28.0 - _mid.y) / D.y)       # the front strap's line where it reaches z -28


def gq(t, s):
    p = FT + D * t + N * s
    return (p.x, p.y)


def t_at(z, s):
    """t where the line s across the grip reaches height z."""
    return (z - FT.y - N.y * s) / D.y


def to_ts(y, z):
    r = Vector((y, z)) - FT
    return r.dot(D), r.dot(N)


SLIDE_HW, FRAME_HW, GRIP_IN, GRIP_OUT = 11.6, 10.2, 9.9, 15.4
SLIDE_TOP, SLIDE_BOT = 15.25, -12.3          # photo rows 93 and 149
SLIDE_REAR, SLIDE_FACE, MUZZLE = ph(60, 0)[0], ph(440, 0)[0], 131.5
BREECH = 4.5
SIGHT_H = 20.4                # the eye line: rear sight top = front sight top
NOTCH = 1.8                   # notch depth
HAMMER_PIN = ph(57, 159)
SAFETY_PIN = (-51.0, -23.0)
STOP_PIN = ph(213, 160)
PLUG_Z, PLUG_R = -14.0, 5.8

VARIANTS = {
    "m1911": dict(finish="stainless", grips="rosewood", sights="gi", trigger="colt", hammer="spur", gs="gi",
                  msh="colt", port="lowered", serr="colt", relief=True, rail=False, lanyard=False, safety="std",
                  magwell=False, marks=("GOVERNMENT MODEL", "CAL .45 AUTO   No. GV11045")),
    "m1911_ww1": dict(finish="blued", grips="walnut", sights="gi_small", trigger="long", hammer="wide", gs="gi",
                      msh="flat", port="small", serr="fine", relief=False, rail=False, lanyard=True, safety="small",
                      magwell=False, marks=("MODEL OF 1911. U.S. ARMY", "UNITED STATES PROPERTY   No. 210431")),
    "m1911_tac": dict(finish="black", grips="g10", sights="novak", trigger="flat", hammer="skeleton", gs="beaver",
                      msh="flat", port="lowered", serr="slant", relief=True, rail=True, lanyard=False, safety="ambi",
                      magwell=True, marks=("1911 TACTICAL", "CAL .45 ACP")),
}
GRIP_NODE = {"rosewood": "GripsRosewood", "walnut": "GripsWalnut", "g10": "GripsG10"}
SIGHT_NODE = {"gi": "SightsGI", "gi_small": "SightsGI", "novak": "SightsNovak"}


# ------------------------------------------------------------------ textures

def _save(img, path):
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).save(path)


def make_textures(tex):
    os.makedirs(tex, exist_ok=True)
    rng = np.random.default_rng(1911)
    # Brushed stainless (streaks along u = the gun's length) and bead-blasted.
    n = 256
    img = np.zeros((n, n, 3), np.float32) + [150, 152, 156]
    img += rng.normal(0, 2.0, (n, n, 1)) + rng.normal(0, 5.0, (n, 1, 1)) + np.repeat(rng.normal(0, 3.0, (n // 8, 1, 1)), 8, 0)
    _save(img, os.path.join(tex, "stainless_brushed.png"))
    img = np.zeros((128, 128, 3), np.float32) + [140, 142, 146] + rng.normal(0, 4.0, (128, 128, 1))
    _save(img, os.path.join(tex, "stainless_matte.png"))
    # Old blued steel, a century of holster wear: blue-black with grey-brown worn patches.
    n = 256
    noise = Image.fromarray((rng.random((n, n)) * 255).astype(np.uint8)).filter(ImageFilter.GaussianBlur(9))
    wear = np.asarray(noise, np.float32) / 255.0
    wear = np.clip((wear - 0.5) / 0.06, 0, 1) ** 1.5           # soft, random patches where the bluing's gone
    img = np.zeros((n, n, 3), np.float32) + [38, 43, 54]
    img += wear[..., None] * np.array([34, 32, 28], np.float32)
    img += rng.normal(0, 2.5, (n, n, 1)) + rng.normal(0, 2.0, (n, 1, 1))
    pits = rng.random((n, n)) > 0.985
    img[pits] *= 0.6
    _save(img, os.path.join(tex, "blued_worn.png"))
    # Black nitride: flat black, fine speckle.
    img = np.zeros((128, 128, 3), np.float32) + [30, 31, 34] + rng.normal(0, 2.5, (128, 128, 1))
    _save(img, os.path.join(tex, "black_nitride.png"))
    # Magazine steel.
    img = np.zeros((64, 64, 3), np.float32) + [58, 60, 66] + rng.normal(0, 2.5, (64, 64, 1)) + rng.normal(0, 2.0, (1, 64, 1))
    _save(img, os.path.join(tex, "steel_mag.png"))
    # Grips (u = front -> back across the panel, v = top -> bottom).
    _wood(tex, "grip_rosewood.png", (92, 34, 22), (7, 3, 2), (16, 8, 5), 26, rng)
    _wood(tex, "grip_walnut.png", (74, 40, 22), (6, 4, 2), (12, 7, 4), 20, rng)
    _g10(tex, "grip_g10.png", rng)
    # Lengthwise lines (the mainspring housing, a trigger face) and the WWI hammer spur.
    img = np.zeros((32, 32, 3), np.float32) + 110
    img[:, ::4] = 40
    img[:, 1::4] = 70
    _save(img, os.path.join(tex, "lines.png"))


def _wood(tex, name, base, grain_c, streak_c, lines, rng, w=128, h=288):
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xs / (w - 1), ys / (h - 1)
    img = np.zeros((h, w, 3), np.float32) + np.array(base, np.float32)
    grain = np.sin(u * 40.0 + np.sin(v * 7.0) * 2.2 + np.sin(v * 23.0 + u * 5.0) * 0.6)
    img += grain[..., None] * np.array(grain_c, np.float32)
    streak = (np.sin(u * 13.0 + np.sin(v * 5.0) * 1.3) > 0.82).astype(np.float32)
    img -= streak[..., None] * np.array(streak_c, np.float32)
    img += rng.normal(0, 3.0, (h, w, 1))
    aspect = h / w
    a = (u * lines + v * aspect * lines * 0.55) % 1.0
    b = (u * lines - v * aspect * lines * 0.55) % 1.0
    groove = ((np.minimum(a, 1 - a) < 0.14) | (np.minimum(b, 1 - b) < 0.14)).astype(np.float32)
    border = (u < 0.06) | (u > 0.94) | (v < 0.03) | (v > 0.97)
    sm = border.copy()
    for cv in SCREW_V:
        sm |= (np.abs(u - 0.5) / 0.36 + np.abs(v - cv) / 0.12) < 1.0
    img -= (groove * (~sm))[..., None] * 26.0
    img += (sm & ~border)[..., None] * 10.0
    edge = np.minimum(np.minimum(u, 1 - u) * 7, np.minimum(v, 1 - v) * 16).clip(0, 1)
    img *= (0.72 + 0.28 * edge)[..., None]
    _save(img, os.path.join(tex, name))


def _g10(tex, name, rng, w=128, h=288):
    """Black G10: a fine scale pattern, a little lighter on the raised tops."""
    ys, xs = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = xs / (w - 1), ys / (h - 1)
    a = (u * 30.0) % 1.0
    b = (v * 30.0 * h / w * 0.5 + np.floor(u * 30.0) * 0.5) % 1.0
    scale = np.clip(1.0 - np.hypot(a - 0.5, b - 0.3) * 2.2, 0, 1)
    img = np.zeros((h, w, 3), np.float32) + 22 + scale[..., None] * 26 + rng.normal(0, 2.0, (h, w, 1))
    border = (u < 0.05) | (u > 0.95) | (v < 0.025) | (v > 0.975)
    img[border] = 30
    _save(img, os.path.join(tex, name))


def roll_mark(tex, name, text, size, px):
    font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", px)
    img = Image.new("L", size, 0)
    ImageDraw.Draw(img).text((4, 2), text, fill=255, font=font)
    img = img.filter(ImageFilter.GaussianBlur(0.4))
    rgba = Image.new("RGBA", size, (38, 38, 40, 0))
    rgba.putalpha(img.point(lambda a: int(a * 0.85)))
    rgba.save(os.path.join(tex, name))


SCREW_V = (0.12, 0.87)      # the grip screws, down the panel (the photo's)


# ------------------------------------------------------------------ helpers

def offset(poly, d):
    """Offset a polygon (list of (y, z)) inwards by d mm (miter joins), either winding."""
    pts = [Vector(p) for p in poly]
    n = len(pts)
    area = sum(pts[i].x * pts[(i + 1) % n].y - pts[(i + 1) % n].x * pts[i].y for i in range(n))
    sgn = 1.0 if area > 0 else -1.0
    out = []
    for i in range(n):
        a, b, c = pts[i - 1], pts[i], pts[(i + 1) % n]
        e1 = (b - a).normalized()
        e2 = (c - b).normalized()
        n1 = Vector((-e1.y, e1.x)) * sgn
        n2 = Vector((-e2.y, e2.x)) * sgn
        m = (n1 + n2)
        if m.length < 1e-6:
            m = n1
        m.normalize()
        k = d / max(m.dot(n1), 0.35)
        out.append(tuple(b + m * k))
    return out


def slab(name, poly, x0, steps, mat, sx=1.0):
    """A panel: poly at x0, then inset rings outwards (steps: [(dx, inset)...]) - a flat top
    with rounded edges."""
    rings = [[(sx * x0, y, z) for y, z in poly]]
    for dx, ins in steps:
        rings.append([(sx * (x0 + dx), y, z) for y, z in offset(poly, ins)])
    n = len(poly)
    vs = [v for r in rings for v in r]
    faces = [list(range(n))]
    for j in range(len(rings) - 1):
        a, b = j * n, (j + 1) * n
        faces += [[a + i, a + (i + 1) % n, b + (i + 1) % n, b + i] for i in range(n)]
    faces.append([(len(rings) - 1) * n + i for i in range(n)])
    return from_data(name, vs, faces, mat)


def torus_yz(name, cy, cz, R, r, mat, seg=16, tseg=6, x=0.0):
    """A ring in the y-z plane (a lanyard loop)."""
    vs, faces = [], []
    for i in range(seg):
        a = 2 * math.pi * i / seg
        c = Vector((0.0, math.cos(a), math.sin(a)))
        for j in range(tseg):
            b = 2 * math.pi * j / tseg
            p = c * (R + r * math.cos(b)) + Vector((r * math.sin(b), 0.0, 0.0))
            vs.append((x + p.x, cy + p.y, cz + p.z))
    for i in range(seg):
        for j in range(tseg):
            a0, a1 = i * tseg + j, i * tseg + (j + 1) % tseg
            b0, b1 = ((i + 1) % seg) * tseg + j, ((i + 1) % seg) * tseg + (j + 1) % tseg
            faces.append([a0, a1, b1, b0])
    return from_data(name, vs, faces, mat)


def circle(c, r, a0=0.0, a1=360.0, n=12):
    return [(c[0] + r * math.cos(math.radians(a0 + (a1 - a0) * i / (n - 1))),
             c[1] + r * math.sin(math.radians(a0 + (a1 - a0) * i / (n - 1)))) for i in range(n)]


def rot(pts, c, deg):
    a = math.radians(deg)
    out = []
    for y, z in pts:
        dy, dz = y - c[0], z - c[1]
        out.append((c[0] + dy * math.cos(a) - dz * math.sin(a), c[1] + dy * math.sin(a) + dz * math.cos(a)))
    return out


def mat(name, color, tex_file=None, rough=0.5, metal=0.3, alpha=False):
    return mb.material(name, color, tex_file, rough=rough, metal=metal, alpha=alpha)


def flat(*obs):
    for ob in obs:
        for p in ob.data.polygons:
            p.use_smooth = False


def union(ob, other):
    """Boolean union (overlapping solids joined into one closed mesh)."""
    mod = ob.modifiers.new("u", "BOOLEAN")
    mod.operation = "UNION"
    mod.object = other
    mod.solver = "EXACT"
    mb.activate(ob)
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(other, do_unlink=True)
    return ob


def bevelled(ob, w=0.6, seg=2, angle=35.0):
    bevel(ob, w, seg, angle)
    return ob


# ------------------------------------------------------------------ materials

def materials(v):
    f = v["finish"]
    M = {}
    if f == "stainless":
        M["body"] = mat("Stainless", (0.7, 0.71, 0.73), "stainless_brushed.png", rough=0.32, metal=0.12)
        M["small"] = mat("StainlessMatte", (0.6, 0.61, 0.63), "stainless_matte.png", rough=0.6, metal=0.08)
        M["top"] = M["small"]
        M["barrel"] = M["body"]
        M["trigger"] = mat("TriggerAlu", (0.05, 0.05, 0.055), None, rough=0.5, metal=0.3)
    elif f == "blued":
        M["body"] = mat("BluedWorn", (0.52, 0.55, 0.62), "blued_worn.png", rough=0.42, metal=0.3)
        M["small"] = M["body"]
        M["top"] = M["body"]
        M["barrel"] = mat("BarrelBlued", (0.3, 0.32, 0.36), "blued_worn.png", rough=0.45, metal=0.3)
        M["trigger"] = mat("TriggerBlued", (0.36, 0.38, 0.43), "lines.png", rough=0.45, metal=0.3)
    else:
        M["body"] = mat("BlackNitride", (0.5, 0.5, 0.52), "black_nitride.png", rough=0.55, metal=0.35)
        M["small"] = M["body"]
        M["top"] = M["body"]
        M["barrel"] = mat("BarrelStainless", (0.62, 0.63, 0.65), "stainless_matte.png", rough=0.35, metal=0.2)
        M["trigger"] = mat("TriggerBlack", (0.04, 0.04, 0.045), None, rough=0.5, metal=0.35)
    M["sight"] = mat("SightBlack", (0.05, 0.05, 0.055), None, rough=0.6, metal=0.3) if f == "stainless" else M["small"]
    M["lines"] = mat("Lines" + f, {"stainless": (0.9, 0.9, 0.92), "blued": (0.32, 0.34, 0.4), "black": (0.22, 0.22, 0.24)}[f],
                     "lines.png", rough=0.6, metal=0.15)
    M["mag"] = mat("SteelMag", (0.23, 0.24, 0.26), "steel_mag.png", rough=0.45, metal=0.35)
    M["brass"] = mat("Brass", (0.75, 0.55, 0.22), None, rough=0.4, metal=0.6)
    M["bore"] = mat("Bore", (0.02, 0.02, 0.02), None, rough=0.9, metal=0.0)
    M["white"] = mat("SightDot", (0.92, 0.92, 0.88), None, rough=0.6, metal=0.0)
    M["inside"] = mat("Inside", (0.03, 0.03, 0.035), None, rough=0.8, metal=0.1)
    M["screw"] = mat("ScrewHead", (0.66, 0.67, 0.7), "stainless_matte.png", rough=0.45, metal=0.15) if f != "black" else \
        mat("ScrewHead", (0.1, 0.1, 0.11), None, rough=0.5, metal=0.3)
    M["rubber"] = mat("PadRubber", (0.03, 0.03, 0.03), None, rough=0.9, metal=0.0)
    return M


def grip_material(kind):
    file = {"rosewood": "grip_rosewood.png", "walnut": "grip_walnut.png", "g10": "grip_g10.png"}[kind]
    name = {"rosewood": "Rosewood", "walnut": "Walnut", "g10": "G10"}[kind]
    return mat(name, (0.44, 0.17, 0.1) if kind != "g10" else (0.05, 0.05, 0.055), file,
               rough=0.45 if kind != "g10" else 0.8, metal=0.0)


# ------------------------------------------------------------------ the shared outlines

def frame_outline(v):
    top = [(50, 149), (353, 149)]
    if v["rail"]:
        cover = [(371, 149), (373, 152), (373, 177), (370, 180), (268, 180), (259, 184), (251, 191)]
    else:
        cover = [(355, 152), (355, 170), (352, 174.5), (262, 175), (257, 178), (251, 184)]
    guard = [(249, 187), (247.5, 200), (247, 209), (245, 215), (238, 225), (234, 228), (218, 233), (171, 233),
             (161, 235), (153, 239), (147, 245), (143, 252), (133, 281), (131, 292), (111, 357)]
    # The bottom, then up the front edge of the mainspring housing (it sits behind it).
    back = [(20, 347), (52, 254), (56, 200), (57, 160)]
    return phs(top[:1]) + phs(top[1:] + cover + guard + back)


def guard_opening():
    return phs([(240, 195), (236, 188), (228, 181), (219, 178), (195, 178), (172, 178), (170, 182), (170, 224),
                (173, 226), (192, 226), (221, 226), (230, 222), (238, 213), (240, 209)])


def relief_cut():
    """The scallop behind the trigger (the frame is thinner there): photo's lighter patch."""
    return phs([(172, 177), (161, 179), (153, 189), (150, 204), (153, 219), (161, 229), (172, 231)])


def panel_poly():
    return phs([(146, 165), (89, 161), (83, 175), (22, 334), (26, 345), (34, 354), (86, 361), (95, 343)])


def msh_poly(v):
    if v["msh"] == "colt":      # the photo's: its back flares out toward the bottom
        back = [(37, 253), (17, 304), (10, 321), (2, 339), (0, 343)]
    else:                       # flat: straight, parallel to the front strap
        back = [(37, 253), (8, 343)]
    return phs(back + [(6, 347), (20, 347), (52, 254)])


def grip_safety_poly(v):
    if v["gs"] == "gi":
        return phs([(4, 175), (2, 177), (2, 179), (6, 182), (29, 184), (36, 188), (43, 195), (47, 204), (48, 212),
                    (46, 220), (34, 247), (34, 251), (37, 253), (53, 253), (57, 200), (58, 175)])
    # Beavertail: the tang runs back over the web of the hand, a bump to fill the palm.
    tip = (-93.0, -18.0)
    pts = [(-58.0, -12.3), (-62.0, -13.0), (-70.0, -14.2), (-80.0, -15.4), (-88.0, -15.8)]
    pts += circle(tip, 3.4, 90, 270, 7)[1:]
    pts += [(-87.0, -21.8), (-80.5, -24.5), (-75.5, -29.0), (-72.6, -35.0), (-71.6, -42.0), (-72.8, -49.0),
            (-75.2, -53.5), (-75.8, -58.0), (-73.6, -61.5), ph(37, 253), ph(53, 253), ph(57, 200), (-60.0, -16.0)]
    return pts


def frame_tang_poly(v):
    if v["gs"] != "gi":
        return None
    return phs([(57, 149), (48, 150), (42, 158), (29, 162), (13, 164), (7, 167), (3, 172), (4, 175), (20, 175),
                (40, 174), (57, 172)])


# ------------------------------------------------------------------ the parts

def build_frame(v, M):
    frame = prism_yz("FrameBody", frame_outline(v), -FRAME_HW, FRAME_HW, M["body"])
    bevelled(frame, 0.7)
    cut(frame, prism_yz("cut_guard", guard_opening(), -20, 20, M["body"]))
    if v["relief"]:
        for sx in (-1, 1):
            cut(frame, prism_yz("cut_relief", relief_cut(), sx * (FRAME_HW - 0.9), sx * 20, M["body"]))
    # The trigger's slot (it's in the frame, behind the opening).
    cut(frame, prism_yz("cut_tslot", phs([(170, 179), (160, 179), (160, 222), (170, 222)]), -4.0, 4.0, M["body"]))
    if v["rail"]:
        # Picatinny rail under the dust cover: cross slots and the rail's side grooves.
        for i in range(4):
            y = 58.0 + i * 10.0
            cut(frame, box("slot%d" % i, -12, 12, y, y + 5.2, -28.5, -25.6, M["body"]))
        for sx in (-1, 1):
            cut(frame, prism_xz("rgroove", [(sx * 10.4, -23.4), (sx * 8.4, -24.6), (sx * 10.4, -25.8), (sx * 14, -25.8), (sx * 14, -23.4)],
                                38.0, 96.0, M["body"]))
    uv_box(frame)
    parts = [frame]

    tang = frame_tang_poly(v)
    if tang:
        t = prism_yz("Tang", tang, -9.4, 9.4, M["body"])
        bevelled(t, 0.6)
        uv_box(t)
        parts.append(t)
    gs = prism_yz("GripSafety", grip_safety_poly(v), -8.8, 8.8, M["small"])
    bevelled(gs, 0.8)
    uv_box(gs)
    parts.append(gs)
    msh = prism_yz("MSH", msh_poly(v), -8.9, 8.9, M["lines"] if v["msh"] != "colt" else M["body"])
    bevelled(msh, 0.6)
    uv_box(msh, 12.0)
    parts.append(msh)
    if v["lanyard"]:
        lug = prism_yz("LanyardLug", phs([(6, 344), (4, 352), (14, 354), (18, 347)]), -3.0, 3.0, M["body"])
        uv_box(lug)
        c = ph(8, 357)
        parts += [lug, torus_yz("LanyardLoop", c[0], c[1], 4.4, 1.0, M["body"])]
    if v["magwell"]:
        # A flared magwell round the bottom of the grip (the magazine's pad sits in it).
        tb = to_ts(*ph(70, 352))[0]
        well = [gq(tb - 9.0, -1.6), gq(tb + 1.5, -3.0), gq(tb + 1.5, 52.5), gq(tb - 9.0, 50.5)]
        mw = prism_yz("Magwell", well, -11.6, 11.6, M["body"])
        cut(mw, prism_yz("cut_well", [gq(tb - 12, 2.5), gq(tb + 3, 1.8), gq(tb + 3, 44.0), gq(tb - 12, 43.0)], -8.4, 8.4, M["body"]))
        bevelled(mw, 0.8)
        uv_box(mw)
        parts.append(mw)

    # Left-side controls: thumb safety, slide stop, plunger tube, magazine catch.
    sp = SAFETY_PIN
    lever = [(-55.0, -19.5), (-50.5, -12.9), (-41.0, -12.9), (-35.5, -14.4), (-37.2, -17.4), (-44.5, -18.0), (-46.6, -21.0)]
    lever += circle(sp, 4.0, 20, 250, 8)
    shelf_y = {"std": (-44.0, -35.5, -15.0), "small": (-42.5, -37.0, -13.6), "ambi": (-46.0, -29.5, -17.2)}[v["safety"]]
    for sx in ((-1, 1) if v["safety"] == "ambi" else (-1,)):
        s = prism_yz("Safety", lever, sx * FRAME_HW, sx * (FRAME_HW + 2.0), M["small"])
        shelf = [(shelf_y[0], -12.9), (shelf_y[1] + 1.5, -12.9), (shelf_y[1], -14.2), (shelf_y[1] + 1.2, -16.4), (shelf_y[0], -17.0)]
        sh = prism_yz("SafetyShelf", shelf, sx * FRAME_HW, sx * -shelf_y[2], M["small"])
        bevelled(sh, 0.5)
        parts += [s, sh, cyl_x("SafetyBoss", 3.2, sx * FRAME_HW, sx * (FRAME_HW + 2.6), sp[0], sp[1], M["small"], seg=10)]
        uv_box(s)
        uv_box(sh)
    stop = [(-15.8, -12.6), (-3.0, -12.6), (9.3, -12.9)] + circle(STOP_PIN, 4.6, 80, -100, 7) + [(4.0, -21.9), (-6.0, -19.6), (-15.6, -18.9), (-17.0, -15.0)]
    ss = prism_yz("SlideStop", stop, -FRAME_HW, -(FRAME_HW + 2.0), M["small"])
    pad = prism_yz("SlideStopPad", [(-16.6, -12.7), (-7.0, -12.7), (-7.5, -18.8), (-15.4, -18.8)], -FRAME_HW, -(FRAME_HW + 2.7), M["lines"])
    uv_box(ss)
    uv_box(pad, 10.0)
    parts += [ss, pad, cyl_x("SlideStopPin", 2.6, FRAME_HW, FRAME_HW + 0.9, STOP_PIN[0], STOP_PIN[1], M["small"], seg=10)]
    parts.append(cyl_y("PlungerTube", 2.4, -45.5, -21.0, -FRAME_HW - 1.6, -15.2, M["small"], seg=8))
    mc = cyl_x("MagCatch", 4.6, -FRAME_HW, -(FRAME_HW + 2.4), -12.5, -39.5, M["lines"], seg=12)
    uv_box(mc, 10.0)
    parts.append(mc)
    parts.append(cyl_x("MagCatchR", 3.4, FRAME_HW - 0.2, FRAME_HW + 0.5, -13.5, -44.5, M["small"], seg=10))
    # Pins showing on the right: hammer, sear, the safety's shaft end, the housing pin.
    for nm, p, r in (("HammerPin", HAMMER_PIN, 2.2), ("SearPin", ph(36, 171), 2.0), ("SafetyShaft", SAFETY_PIN, 2.6),
                     ("MSHPin", ph(20, 333), 1.8)):
        parts.append(cyl_x(nm, r, FRAME_HW - 0.2, FRAME_HW + 0.7, p[0], p[1], M["small"], seg=10))
    for p in parts:
        if p.data.uv_layers.get("UVMap") is None:
            uv_box(p)
    return parts


def build_grips(kind, name, gm, screw):
    """Both panels with their screws, a double-diamond texture (u across, v down the grip)."""
    poly = panel_poly()
    ts = [to_ts(*p) for p in poly]
    t0, t1 = min(t for t, s in ts), max(t for t, s in ts)
    s0, s1 = min(s for t, s in ts), max(s for t, s in ts)
    thick = GRIP_OUT - GRIP_IN
    steps = [(thick - 1.4, 0.35), (thick - 0.5, 1.2), (thick, 2.2)] if kind != "g10" else [(thick - 1.6, 0.3), (thick - 0.8, 0.9), (thick - 0.2, 1.4)]
    obs = []
    slot_mat = bpy.data.materials.get("ScrewSlot") or mat("ScrewSlot", (0.05, 0.05, 0.05), None, 0.8, 0.0)
    for side, sx in (("R", 1.0), ("L", -1.0)):
        p = slab("Grip" + side, poly, GRIP_IN, steps, gm, sx)
        me = p.data
        uv = me.uv_layers.new(name="UVMap")
        for poly_ in me.polygons:
            for li in poly_.loop_indices:
                co = me.vertices[me.loops[li].vertex_index].co / S
                t, s = to_ts(co.y, co.z)
                u = (s - s0) / (s1 - s0)
                if sx < 0:
                    u = 1.0 - u
                uv.data[li].uv = (u, 1.0 - (t - t0) / (t1 - t0))
        obs.append(p)
        if screw:
            for cv in SCREW_V:
                c = gq(t0 + cv * (t1 - t0), (s0 + s1) / 2.0)
                hx = GRIP_OUT - 0.35
                head = cyl_x("Screw%s" % side, 3.3, sx * hx, sx * (hx + 0.9), c[0], c[1], screw, seg=10)
                slot = box("Slot%s" % side, sx * (hx + 0.75) - 0.25, sx * (hx + 0.75) + 0.25, c[0] - 3.0, c[0] + 3.0, c[1] - 0.35, c[1] + 0.35,
                           slot_mat)
                obs += [head, slot]
    for o in obs:
        if o.data.uv_layers.get("UVMap") is None:
            uv_box(o)
    g = join(obs, name)
    flat(g)
    return g


def build_slide(v, M):
    rear, face = SLIDE_REAR, SLIDE_FACE
    side = [(rear, SLIDE_TOP), (face, SLIDE_TOP), (face, -5.9), ph(400, 136.5), ph(390, 137.5), ph(375, 139.5), ph(360, 143),
            ph(352, 146.5), (ph(352, 0)[0], SLIDE_BOT), (rear, SLIDE_BOT)]
    slide = prism_yz("SlideBody", side, -SLIDE_HW, SLIDE_HW, M["body"])
    # The rounded top: two facets each side.
    for sx in (-1, 1):
        cut(slide, prism_xz("ctop", [(sx * (SLIDE_HW + 0.05), 10.6), (sx * 10.6, 13.6), (sx * 8.4, 15.0), (sx * 5.8, SLIDE_TOP + 0.02),
                                     (sx * 5.8, 30), (sx * 30, 30), (sx * 30, 10.6)], rear - 5, face + 5, M["body"]))
    nose = prism_xz("Tunnel", [(11.0, -3.0), (11.0, -9.0), (10.4, -13.5), (9.0, -17.5), (6.6, -20.3), (3.4, -21.6),
                               (-3.4, -21.6), (-6.6, -20.3), (-9.0, -17.5), (-10.4, -13.5), (-11.0, -9.0), (-11.0, -3.0)],
                    ph(350, 0)[0], face, M["body"])
    slide = union(slide, nose)
    slide.name = "Slide"
    if v["rail"]:   # dehorned: the nose's front edges taken off
        for sx in (-1, 1):
            cut(slide, prism_yz("cnose", [(face - 2.2, 40), (face + 5, 40), (face + 5, -40), (face - 2.2, -40)],
                                sx * (SLIDE_HW - 1.4), sx * 20, M["body"]))
    bevelled(slide, 0.5)
    cut(slide, cyl_y("cut_plug", PLUG_R + 0.25, face - 6.0, face + 5.0, 0.0, PLUG_Z, M["inside"], seg=12))
    cut(slide, cyl_y("cut_bush", 10.0, face - 2.0, face + 5.0, 0.0, 0.0, M["inside"], seg=16))
    # Ejection port (right).
    port = {"lowered": phs([(189, 99), (249, 99), (249, 119), (243, 122), (198, 122), (189, 113)]),
            "small": [(8.0, 12.4), (31.0, 12.4), (31.0, 4.6), (8.0, 4.6)]}[v["port"]]
    cut(slide, prism_yz("cut_port", port, 5.6, 20.0, M["inside"]))
    # Firing pin stop at the back, a little proud, with the pin's hole.
    serr = []
    if v["serr"] in ("colt", "fine"):
        n, y0, y1 = (17, -47.6, -14.1) if v["serr"] == "colt" else (26, -50.0, -17.0)
        pitch = (y1 - y0) / n
        w = pitch * (0.5 if v["serr"] == "colt" else 0.48)
        for i in range(n):
            y = y0 + pitch * (i + 0.25)
            for sx in (-1, 1):
                serr.append(box("g%d%d" % (i, sx), sx * (SLIDE_HW - 0.75), sx * 16.0, y, y + w, -11.0, 11.4, M["body"]))
    else:
        for yr, n in ((-50.5, 9), (96.0, 8)):
            for i in range(n):
                y = yr + i * 3.2
                g = [(y, -11.0), (y + 1.6, -11.0), (y + 1.6 + 7.8, 11.4), (y + 7.8, 11.4)]
                for sx in (-1, 1):
                    serr.append(prism_yz("g%d%d" % (i, sx), g, sx * (SLIDE_HW - 0.75), sx * 16.0, M["body"]))
    cut(slide, join(serr, "cut_serr"))
    uv_box(slide)
    # Top faces take the matte finish (no glare down the sights).
    if M["top"] is not M["body"]:
        slide.data.materials.append(M["top"])
        ti = len(slide.data.materials) - 1
        bi = slide.data.materials.find(M["body"].name)
        for p in slide.data.polygons:
            if p.material_index == bi and p.normal.z > 0.55:
                p.material_index = ti
    stop = box("FPStop", -7.0, 7.0, rear - 0.6, rear + 0.5, -7.5, 9.0, M["small"])
    pinhole = cyl_y("FPHole", 1.6, rear - 0.7, rear - 0.55, 0.0, 0.0, M["inside"], seg=8)
    bush = cyl_y("Bushing", 10.9, face - 2.0, MUZZLE, 0.0, 0.0, M["small"], seg=20)
    cut(bush, cyl_y("cut_b", 7.5, face - 5, MUZZLE + 5, 0, 0, M["small"], seg=16))
    cut(bush, cyl_y("cut_bp", PLUG_R + 0.3, face - 5, MUZZLE + 5, 0, PLUG_Z, M["small"], seg=12))
    plug = cyl_y("RecoilPlug", PLUG_R, face - 5.0, face + 1.0, 0.0, PLUG_Z, M["small"], seg=12)
    for o in (stop, bush, plug):
        uv_box(o)
    marks = mb.decal("SlideMarks", SLIDE_HW + 0.03, 40.0, 104.0, -1.0, 4.0, M["marks_slide"])
    return join([slide, stop, pinhole, bush, plug, marks], "Slide")


def build_sights(kind, M, name):
    """Rear (in a dovetail) and front sight, notch bottom and front top at SIGHT_H."""
    obs = []
    if kind in ("gi", "gi_small"):
        hw = 3.2 if kind == "gi" else 2.6
        rear = prism_yz("Rear", [(-47.6, SLIDE_TOP - 0.3), (-41.2, SLIDE_TOP - 0.3), (-41.6, 17.0), (-44.0, 17.4), (-44.0, SIGHT_H),
                                 (-46.4, SIGHT_H), (-47.2, 17.4)], -hw * 2.2, hw * 2.2, M["sight"])
        nw = 1.6 if kind == "gi" else 1.2
        cut(rear, box("notch", -nw, nw, -50, -38, SIGHT_H - NOTCH, 25, M["sight"]))
        bw = 1.2 if kind == "gi" else 0.8
        front = prism_yz("Front", [(113.8, SLIDE_TOP - 0.3), (126.1, SLIDE_TOP - 0.3), (124.4, 17.8), (122.2, SIGHT_H), (119.4, SIGHT_H),
                                   (116.4, 18.2)], -bw, bw, M["sight"])
        obs += [rear, front]
    else:   # Novak-style: the rear's front ramps down, white dots, a dovetailed front post
        rear = prism_yz("Rear", [(-52.5, SLIDE_TOP - 0.3), (-37.0, SLIDE_TOP - 0.3), (-44.5, SIGHT_H), (-50.0, SIGHT_H), (-52.5, SIGHT_H - 1.8)],
                        -8.2, 8.2, M["sight"])
        for sx in (-1, 1):
            cut(rear, prism_xz("rch", [(sx * 8.3, SIGHT_H - 4.0), (sx * 8.3, 22), (sx * 5.6, 22)], -60, -30, M["sight"]))
        cut(rear, box("notch", -1.7, 1.7, -60, -30, SIGHT_H - NOTCH, 25, M["sight"]))
        front = prism_yz("Front", [(115.0, SLIDE_TOP - 0.3), (123.6, SLIDE_TOP - 0.3), (123.0, 17.6), (122.2, SIGHT_H), (117.4, SIGHT_H),
                                   (116.4, 18.0)], -1.6, 1.6, M["sight"])
        obs += [rear, front]
        for sx in (-1, 1):
            obs.append(cyl_y("RDot", 0.75, -52.6, -52.4, sx * 3.6, SIGHT_H - 1.4, M["white"], seg=8))
        obs.append(cyl_y("FDot", 0.75, 117.2, 117.4, 0.0, SIGHT_H - 1.3, M["white"], seg=8))
    for o in obs:
        if o.data.uv_layers.get("UVMap") is None:
            uv_box(o)
    s = join(obs, name)
    flat(s)
    return s


def build_hammer(v, M):
    if v["hammer"] == "skeleton":
        down = [(-59.2, -20.0), (-59.2, 0.0)] + circle((-64.0, 4.0), 6.8, 20, 230, 10) + [(-66.0, -8.0), (-64.0, -20.0)]
        h = prism_yz("Hammer", down, -3.3, 3.3, M["small"])
        cut(h, cyl_x("hole", 3.0, -5, 5, -64.0, 4.6, M["small"], seg=10))
    else:
        spur = [(58.5, 108), (57, 105), (52, 106), (49, 109), (41, 109), (31, 103), (23, 105), (23, 111), (28, 112), (37, 117), (48, 128)] \
            if v["hammer"] == "spur" else \
            [(58.5, 107), (57, 103.5), (50, 103.5), (41, 104), (29, 99), (16, 100.5), (14.5, 108), (22, 111), (34, 116), (46, 128)]
        down = phs([(58.5, 166)] + spur + [(48, 150), (50, 166)])
        h = prism_yz("Hammer", down, -3.4 if v["hammer"] == "spur" else -4.2, 3.4 if v["hammer"] == "spur" else 4.2,
                     M["lines"] if v["hammer"] == "wide" else M["small"])
    bevelled(h, 0.4)
    uv_box(h, 12.0)
    # Built down (as in the photo), stored cocked: 38 degrees back round the pin.
    from mathutils import Matrix
    hp = Vector((0.0, HAMMER_PIN[0], HAMMER_PIN[1])) * S
    h.data.transform(Matrix.Translation(hp) @ Matrix.Rotation(math.radians(38.0), 4, "X") @ Matrix.Translation(-hp))
    set_pivot(h, (0.0, HAMMER_PIN[0], HAMMER_PIN[1]))
    flat(h)
    return h


def build_trigger(v, M):
    if v["trigger"] == "colt":      # the curved aluminium shoe
        pts = phs([(188, 179), (184, 189), (182, 198), (182.5, 207), (184.5, 215), (188, 221), (185, 224), (178, 222), (174, 212),
                   (172, 200), (172, 186), (172, 176), (188, 176)])
        hw = 3.2
    elif v["trigger"] == "long":    # WWI: long, flat-faced, its face lined
        pts = [(8.0, -25.0), (8.0, -27.0), (6.2, -30.0), (5.6, -38.0), (6.0, -45.0), (7.2, -48.4), (4.0, -49.4), (-1.5, -48.0),
               (-3.6, -42.0), (-4.6, -32.0), (-4.6, -25.0)]
        hw = 3.8
    else:                           # flat face, square bottom
        pts = [(4.4, -25.0), (4.4, -27.0), (3.6, -29.0), (3.4, -46.8), (2.6, -48.2), (-1.0, -48.2), (-3.0, -44.0),
               (-4.6, -32.0), (-4.6, -25.0)]
        hw = 3.4
    t = prism_yz("Trigger", pts, -hw, hw, M["trigger"])
    bevelled(t, 0.4)
    uv_box(t, 8.0)
    flat(t)
    return t


def build_barrel(M):
    b = cyl_y("Barrel", 7.4, BREECH, MUZZLE - 0.3, 0, 0, M["barrel"], seg=16)
    cut(b, cyl_y("cut_bore", 5.7, 90, 140, 0, 0, M["bore"], seg=16))
    hood = box("Hood", -7.4, 7.4, BREECH, BREECH + 30.0, 0.0, 9.8, M["barrel"])
    chamber = cyl_y("ChamberEnd", 6.2, BREECH - 0.1, BREECH + 0.1, 0, 0, M["inside"], seg=12)
    for o in (b, hood):
        uv_box(o)
    br = join([b, hood, chamber], "Barrel")
    flat(br)
    return br


def build_magazine(v, M):
    """Single stack, 7 rounds (the 8-rounder looks the same), in the grip."""
    tb = to_ts(*ph(60, 350))[0]
    body = [gq(t_at(-14.0, 4.0), 4.0), gq(tb - 3.5, 4.0), gq(tb - 2.0, 37.5), gq(t_at(-14.0, 37.5), 37.5)]
    tube = prism_yz("MagTube", body, -7.1, 7.1, M["mag"])
    base_pts = phs([(6, 346.5), (110, 356.5), (117, 361), (116, 365), (91, 364), (14, 353), (6, 350)])
    base = prism_yz("MagBase", base_pts, -8.6, 8.6, M["mag"] if not v["magwell"] else M["rubber"])
    if v["magwell"]:   # a thick bumper pad
        base = prism_yz("MagBase", phs([(6, 346.5), (110, 356.5), (118, 362), (117, 369), (91, 368), (12, 357), (5, 352)]), -8.8, 8.8, M["rubber"])
    bevelled(base, 0.6)
    rnd = cyl_y("TopRound", 5.7, -48.0, -16.5, 0.0, -17.0, M["brass"], seg=10)
    for o in (tube, base, rnd):
        uv_box(o)
    m = join([tube, base, rnd], "Magazine")
    flat(m)
    return m


def build(vid):
    v = VARIANTS[vid]
    out = os.path.join(ROOT, "assets", "weapons", vid)
    tex = os.path.join(out, "textures")
    make_textures(tex)
    roll_mark(tex, "rollmark_slide.png", v["marks"][0], (512, 40), 30)
    roll_mark(tex, "rollmark_frame.png", v["marks"][1], (512, 40), 26)
    mb.TEX_DIR = tex
    reset()
    M = materials(v)
    M["marks_slide"] = mat("RollMarkSlide", (0.15, 0.15, 0.16), "rollmark_slide.png", rough=0.7, metal=0.0, alpha=True)
    M["marks_frame"] = mat("RollMarkFrame", (0.15, 0.15, 0.16), "rollmark_frame.png", rough=0.7, metal=0.0, alpha=True)

    fparts = build_frame(v, M)
    fparts.append(mb.decal("FrameMarks", FRAME_HW + 0.03, -40.0, 20.0, -21.8, -17.0, M["marks_frame"]))
    frame = join(fparts, "Frame")
    flat(frame)
    grips = build_grips(v["grips"], GRIP_NODE[v["grips"]], grip_material(v["grips"]), M["screw"])
    grips.parent = frame
    slide = build_slide(v, M)
    flat(slide)
    sights = build_sights(v["sights"], M, SIGHT_NODE[v["sights"]])
    sights.parent = slide
    barrel = build_barrel(M)
    hammer = build_hammer(v, M)
    trigger = build_trigger(v, M)
    magazine = build_magazine(v, M)

    root = link(bpy.data.objects.new("M1911", None))
    for ob in (frame, slide, barrel, hammer, trigger, magazine):
        ob.parent = root
    empty("Muzzle", (0, MUZZLE, 0), root)
    empty("SightRear", (0, -44.4, SIGHT_H), root)
    empty("SightFront", (0, 120.2, SIGHT_H), root)
    empty("EjectionPort", (13, 20, 7.5), root)

    total = 0
    for ob in bpy.context.scene.objects:
        if ob.type == "MESH":
            tris = sum(len(p.vertices) - 2 for p in ob.data.polygons)
            total += tris
            print(f"  {ob.name:<14} {tris:>5} tris")
    print(f"  {vid} TOTAL {total} tris")
    os.makedirs(out, exist_ok=True)
    blend = os.path.join(out, vid + ".blend")
    bpy.ops.wm.save_as_mainfile(filepath=blend)
    bpy.ops.file.make_paths_relative()
    bpy.ops.wm.save_mainfile()
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, vid + ".glb"), export_format="GLB", export_apply=True, export_yup=True)
    # The hold, for arms_build.py (pistol_grip) and the tests.
    dims = {"grip_angle_deg": math.degrees(GA), "front_top_mm": list(FT), "sight_h_m": SIGHT_H * S,
            "trigger_face_mm": list(ph(182, 204)), "muzzle_m": MUZZLE * S}
    with open(os.path.join(out, vid + "_dims.json"), "w") as fh:
        json.dump(dims, fh, indent=1)
    print("wrote", vid)


# ------------------------------------------------------------------ parts that are their own models

def export_part(name, obs):
    for o in bpy.context.scene.objects:
        o.select_set(o in obs)
    bpy.ops.export_scene.gltf(filepath=os.path.join(ROOT, "assets", "weapons", "parts", name + ".glb"), export_format="GLB",
                              export_apply=True, export_yup=True, use_selection=True)
    print("part", name)


def build_parts():
    tex = os.path.join(ROOT, "assets", "weapons", "parts", "textures_1911")
    make_textures(tex)
    mb.TEX_DIR = tex
    screw_ss = lambda: mat("ScrewHead", (0.66, 0.67, 0.7), "stainless_matte.png", rough=0.45, metal=0.15)  # noqa: E731
    for pid, kind, screw in (("grips_1911_walnut", "rosewood", True), ("grips_1911_ww1", "walnut", True), ("grips_1911_g10", "g10", False)):  # G10: black screws
        reset()
        g = build_grips(kind, "Grips", grip_material(kind), screw_ss() if screw else mat("ScrewHead", (0.1, 0.1, 0.11), None, 0.5, 0.3))
        export_part(pid, [g])
    for pid, kind, finish in (("sights_1911_gi", "gi", "stainless"), ("sights_1911_novak", "novak", "black")):
        reset()
        M = materials({"finish": finish})
        export_part(pid, [build_sights(kind, M, "Sights")])
    # Tritium night sights: steel blocks, white rings round green vials (3 dots).
    reset()
    steel = mat("SightSteel", (0.08, 0.08, 0.09), None, rough=0.5, metal=0.4)
    tritium = mat("Tritium", (0.35, 1.0, 0.35), None, rough=0.4, metal=0.0)
    bs = next(n for n in tritium.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    bs.inputs["Emission Color"].default_value = (0.35, 1.0, 0.35, 1.0)
    bs.inputs["Emission Strength"].default_value = 4.0
    ring = mat("SightRing", (0.95, 0.95, 0.9), None, rough=0.5, metal=0.0)
    rear = prism_yz("Rear", [(-52.5, SLIDE_TOP - 0.3), (-37.0, SLIDE_TOP - 0.3), (-44.5, SIGHT_H), (-50.0, SIGHT_H), (-52.5, SIGHT_H - 1.8)], -8.4, 8.4, steel)
    cut(rear, box("notch", -1.8, 1.8, -60, -30, SIGHT_H - NOTCH, 25, steel))
    front = prism_yz("Front", [(114.6, SLIDE_TOP - 0.3), (123.8, SLIDE_TOP - 0.3), (123.2, 17.0), (122.4, SIGHT_H), (116.6, SIGHT_H),
                               (115.6, 17.4)], -1.75, 1.75, steel)
    obs = [rear, front, cyl_y("FRing", 1.05, 116.2, 116.6, 0.0, SIGHT_H - 1.45, ring, seg=10),
           cyl_y("FVial", 0.6, 116.0, 116.3, 0.0, SIGHT_H - 1.45, tritium, seg=8)]
    for sx in (-1, 1):
        obs += [cyl_y("RRing", 1.05, -52.9, -52.5, sx * 4.4, SIGHT_H - 1.4, ring, seg=10),
                cyl_y("RVial", 0.6, -53.1, -52.8, sx * 4.4, SIGHT_H - 1.4, tritium, seg=8)]
    export_part("sights_1911_night", obs)
    # Wraparound rubber grips: thicker, with finger ridges up the front.
    reset()
    rub = mat("Rubber", (0.12, 0.12, 0.12), None, rough=0.95, metal=0.0)
    poly = panel_poly()
    ts = [to_ts(*p) for p in poly]
    t0, t1 = min(t for t, s in ts), max(t for t, s in ts)
    s0 = min(s for t, s in ts)
    rpoly = offset(poly, -1.2)
    obs = []
    for sx in (-1, 1):
        obs.append(slab("Grip", rpoly, GRIP_IN, [(5.2, 0.6), (6.4, 2.2)], rub, sx))
        for k in range(5):
            t = t0 + 14 + k * 11.5
            a, b, c, d = gq(t, s0 - 4.6), gq(t + 4.5, s0 - 4.6), gq(t + 4.5, s0 + 6), gq(t, s0 + 6)
            obs.append(prism_yz("Ridge", [a, b, c, d], sx * GRIP_IN, sx * (GRIP_OUT + 0.6), rub))
    export_part("grips_1911_rubber", obs)
    # Dust-cover rail adapter (the Colt and the WWI gun): clamps under the dust cover.
    reset()
    alu = mat("Anodised", (0.09, 0.09, 0.09), None, rough=0.55, metal=0.3)
    cover_bot = ph(0, 174.5)[1]
    obs = [box("Clamp", -11.2, 11.2, 36.0, 84.0, cover_bot - 4.0, cover_bot + 0.2, alu),
           box("Rail", -10.6, 10.6, 40.0, 82.0, cover_bot - 8.0, cover_bot - 4.0, alu),
           box("GuardStrap", -10.8, 10.8, 30.0, 37.0, cover_bot - 14.0, cover_bot + 0.2, alu)]
    for i in range(4):
        y = 43.0 + i * 10.0
        obs.append(box("Slot%d" % i, -10.7, 10.7, y, y + 5.0, cover_bot - 9.0, cover_bot - 7.6, alu))
    export_part("rail_1911", obs)
    # Threaded barrel: stainless, out past the bushing, 0.578-28 rings.
    reset()
    steel = mat("BarrelSS", (0.62, 0.62, 0.6), None, rough=0.3, metal=0.9)
    obs = [cyl_y("BarrelExt", 7.4, MUZZLE - 1.0, 144.0, 0, 0, steel, seg=16)]
    for i in range(5):
        y = 136.0 + i * 1.6
        obs.append(cyl_y("Thread%d" % i, 7.9, y, y + 0.7, 0, 0, steel, seg=16))
    export_part("barrel_1911_threaded", obs)
    with open(os.path.join(ROOT, "assets", "weapons", "parts", "rail_1911_dims.json"), "w") as fh:
        json.dump({"rail_bottom_m": (cover_bot - 8.0) * S, "tac_rail_bottom_m": ph(0, 180)[1] * S}, fh)


if __name__ == "__main__":
    which = sys.argv[2:] or ["m1911", "m1911_ww1", "m1911_tac", "parts"]
    for w in which:
        if w == "parts":
            build_parts()
        else:
            build(w)
