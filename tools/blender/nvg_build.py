"""Night vision helmets: a high-cut ballistic helmet (Level IIIA) with a shroud, side
rails and a mount, carrying one of three goggles:
  nvg_helmet_1  Gen 1: a single tube (monocular) over the right eye on a J-arm
  nvg_helmet_2  Gen 2: one housing, one objective lens in the middle, two eyepieces
  nvg_helmet_3  Gen 3: two tubes side by side on a bridge (white phosphor), a battery
                pack on the back of the helmet as a counterweight
Each is built twice: the goggles down over the eyes (<id>) and flipped up in front of
the helmet (<id>_up); the game swaps between them when you turn them on and off.

Usage: python3 nvg_build.py <body.blend> <gear_dir> [ids]   (rigid, on the Head bone)
Detail texture: R = shading, G = the second colour (goggles, rails, edging: the item's
accent), B = the trim (lens glass).
Head (Blender metres): crown z 1.827, centre y -0.04, brow y -0.141 at z 1.70, eyes
z 1.705 at x +-0.035; -y is the front.
"""
import math
import os
import sys

import bpy  # noqa: F401  (must come first)
import numpy as np
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import faction_gear_build as k  # noqa: E402
from faction_gear_build import HEAD, accent, boxes, disc, finish, out, prism, shade, trim  # noqa: E402
from faction_gear_more import ball  # noqa: E402

C = Vector((0.0, -0.036, 1.735))         # the shell's centre
RX, RY, RZ = 0.122, 0.145, 0.128         # its radii (about 1 in of padding over the head)
EYE_Z = 1.705
EYE_X = 0.033
PIVOT = Vector((0.0, -0.18, 1.79))       # where the mount hinges (front of the shroud)
FLIP = math.radians(-100.0)              # goggles up: swung forward and up about x


def _front_y(z):
    """y of the shell's front surface at height z (on the centre line)."""
    t = max(0.0, 1.0 - ((z - C.z) / RZ) ** 2)
    return C.y - RY * math.sqrt(t)


def _cut(ang):
    """Height of the shell's rim at an angle from the front (degrees): over the brow,
    high over the ears, then down the back of the head."""
    if ang < 55:
        return 1.752
    if ang < 105:
        return 1.745
    if ang < 125:
        return 1.715
    return 1.668


def _shell():
    def paint(P, n):
        x, y, z = P.T
        r = shade(P, n, 0.84, 0.008)
        patch = ((np.abs(x) < 0.05) & (z > 1.84)) | ((np.abs(x) < 0.045) & (y > 0.05) & (z > 1.76) & (z < 1.82))
        r = np.where(patch, r - 0.1, r)                       # velcro patches on top and back
        edge = z < 1.7 + 0.0                                   # (edging is drawn below)
        return out(r, edge.astype(np.float32) * 0)

    def keep(f):
        ang = abs(math.degrees(math.atan2(f.x, -(f.y - C.y))))
        return f.z > _cut(ang)
    parts = [ball(C, RX, RY, RZ, paint, HEAD, rows=10, cols=28, keep=keep)]
    # Rubber edging round the rim (dark), a strip just inside the cut.
    rim = []
    for i in range(41):
        a = math.radians(-180 + 9 * i)
        z = _cut(abs(math.degrees(a))) + 0.003
        t = max(0.0, 1.0 - ((z - C.z) / RZ) ** 2) ** 0.5
        rim.append((math.sin(a) * (RX * t + 0.002), C.y - math.cos(a) * (RY * t + 0.002), z))
    from faction_gear_more import wire
    parts.append(wire(rim, 0.004, accent(0.3, 0.01), HEAD, closed=True))
    # Side rails (ARC-style) and the front shroud.
    for s in (1, -1):
        x0, x1 = (RX - 0.006, RX + 0.008) if s > 0 else (-RX - 0.008, -RX + 0.006)
        parts.append(boxes([(x0, x1, C.y - 0.07, C.y + 0.055, 1.728, 1.748)], accent(0.4, 0.01), HEAD, 0.002))
    fy = _front_y(1.80)
    parts.append(boxes([(-0.026, 0.026, fy - 0.014, fy + 0.006, 1.782, 1.822)], accent(0.42, 0.01), HEAD, 0.003))
    return parts


def _lens():
    return lambda P, n: out(shade(P, n, 0.3, 0.01), None, np.ones(len(P)))


def _tube(x, y_back, length, r, parts):
    """A goggle tube pointing forward from the eye: eyecup, body, objective lens."""
    yc = y_back - length / 2.0
    parts.append(prism((x, y_back + 0.006, EYE_Z), (0, -1, 0), (0, 0, 1), r * 1.15, 0.014, 12, accent(0.18, 0.01), HEAD))   # rubber eyecup
    parts.append(prism((x, yc, EYE_Z), (0, -1, 0), (0, 0, 1), r, length, 12, accent(0.45, 0.012), HEAD))
    parts.append(prism((x, y_back - length - 0.008, EYE_Z), (0, -1, 0), (0, 0, 1), r * 1.08, 0.016, 12, accent(0.38, 0.01), HEAD))  # focus ring
    parts.append(disc((x, y_back - length - 0.016, EYE_Z), (0, -1, 0), r * 0.9, 0.002, _lens(), HEAD, sides=12))


def _goggles(gen):
    parts = []
    yb = -0.168                                                 # back of the eyepieces (1 in of eye relief)
    # The mount: a plate down from the shroud and a bar out to the optics.
    parts.append(boxes([(-0.013, 0.013, PIVOT.y - 0.012, PIVOT.y + 0.004, 1.73, PIVOT.z + 0.004)], accent(0.4, 0.01), HEAD, 0.002))
    if gen == 1:
        parts.append(boxes([(-EYE_X - 0.006, 0.006, -0.19, -0.176, 1.722, 1.736)], accent(0.4, 0.01), HEAD, 0.002))     # J-arm across
        _tube(-EYE_X, yb, 0.105, 0.021, parts)
    elif gen == 2:
        # One housing across both eyes, the objective in the middle, two eyepieces.
        parts.append(boxes([(-0.058, 0.058, -0.232, -0.172, 1.684, 1.732)], accent(0.42, 0.012), HEAD, 0.008))
        parts.append(prism((0, -0.25, 1.712), (0, -1, 0), (0, 0, 1), 0.027, 0.04, 14, accent(0.45, 0.012), HEAD))
        parts.append(disc((0, -0.27, 1.712), (0, -1, 0), 0.024, 0.002, _lens(), HEAD, sides=14))
        for s in (1, -1):
            parts.append(prism((s * EYE_X, yb + 0.004, EYE_Z), (0, -1, 0), (0, 0, 1), 0.019, 0.016, 12, accent(0.18, 0.01), HEAD))
        parts.append(boxes([(0.03, 0.05, -0.236, -0.22, 1.732, 1.742)], accent(0.3, 0.01), HEAD))                       # power knob
    else:
        # Two tubes on a bridge.
        parts.append(boxes([(-0.016, 0.016, -0.235, -0.185, 1.712, 1.736)], accent(0.42, 0.012), HEAD, 0.003))
        for s in (1, -1):
            _tube(s * EYE_X, yb, 0.112, 0.0195, parts)
    return parts


def _flipped(parts):
    """Swing the goggles up in front of the helmet (about x through the pivot)."""
    c, s = math.cos(FLIP), math.sin(FLIP)
    for ob in parts:
        if not isinstance(ob, bpy.types.Object):
            continue
        for v in ob.data.vertices:
            d = v.co - PIVOT
            v.co = PIVOT + Vector((d.x, d.y * c - d.z * s, d.y * s + d.z * c))
        ob.data.update()
    return parts


def _battery():
    by = C.y + RY * math.sqrt(1.0 - ((1.792 - C.z) / RZ) ** 2)
    return [boxes([(-0.042, 0.042, by - 0.004, by + 0.026, 1.765, 1.82)], accent(0.4, 0.012), HEAD, 0.005),
            boxes([(-0.03, 0.03, by + 0.026, by + 0.03, 1.775, 1.81)], accent(0.3, 0.01), HEAD)]


def build(gen, up):
    parts = _shell()
    g = _goggles(gen)
    parts += _flipped(g) if up else g
    if gen == 3:
        parts += _battery()
    return finish("nvg_helmet_%d%s" % (gen, "_up" if up else ""), parts, 256)


ITEMS = {}
for _gen in (1, 2, 3):
    for _up in (False, True):
        ITEMS["nvg_helmet_%d%s" % (_gen, "_up" if _up else "")] = ((lambda g=_gen, u=_up: build(g, u)), False)


if __name__ == "__main__":
    k.run(ITEMS, 300000)
