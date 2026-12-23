"""The numerals on football jerseys (assets/gear/football_jersey/digits.png): ten block
digits side by side, R = the numeral, G = the numeral with its outline. Drawn here from
straight strokes with cut corners. shaders/jersey.gdshader puts them on chest and back.

Usage: python3 make_digits.py <repo>
"""
import os
import sys

import cairocffi as cairo
import numpy as np
from PIL import Image

W, H = 48, 80                         # one digit
L, R, T, M, B = 0.24, 0.76, 0.17, 0.5, 0.83
C = 0.085                              # the cut corners
D = {
    0: [[(L + C, T), (R - C, T), (R, T + C), (R, B - C), (R - C, B), (L + C, B), (L, B - C), (L, T + C), (L + C, T), (R - C, T)]],
    1: [[(0.33, T + 0.045), (0.52, T), (0.52, B)], [(0.33, B), (0.71, B)]],
    2: [[(L, T + 0.17), (L, T + C), (L + C, T), (R - C, T), (R, T + C), (R, M - C), (R - C, M + 0.02), (L + 0.02, B - 0.1), (L + 0.02, B), (R + 0.02, B)]],
    3: [[(L, T + 0.16), (L, T + C), (L + C, T), (R - C, T), (R, T + C), (R, M - C), (R - C, M), (0.42, M)], [(R - C, M), (R, M + C), (R, B - C), (R - C, B), (L + C, B), (L, B - C), (L, B - 0.16)]],
    4: [[(0.6, B), (0.6, T), (0.56, T), (L - 0.02, 0.63), (R + 0.06, 0.63)]],
    5: [[(R, T), (L + 0.02, T), (L + 0.02, M - 0.05), (R - C, M - 0.05), (R, M + C - 0.05), (R, B - C), (R - C, B), (L + C, B), (L, B - C), (L, B - 0.15)]],
    6: [[(R, T + 0.15), (R, T + C), (R - C, T), (L + C, T), (L, T + C), (L, B - C), (L + C, B), (R - C, B), (R, B - C), (R, M + C), (R - C, M), (L, M)]],
    7: [[(L - 0.02, T + 0.1), (L - 0.02, T), (R, T), (R, T + 0.1), (0.46, B)]],
    8: [[(L + C, M), (L, M - C), (L, T + C), (L + C, T), (R - C, T), (R, T + C), (R, M - C), (R - C, M), (L + C, M), (L, M + C), (L, B - C), (L + C, B), (R - C, B), (R, B - C), (R, M + C), (R - C, M)]],
    9: [[(L, B - 0.15), (L, B - C), (L + C, B), (R - C, B), (R, B - C), (R, T + C), (R - C, T), (L + C, T), (L, T + C), (L, M - C), (L + C, M), (R, M)]],
}


def draw(width):
    s = cairo.ImageSurface(cairo.FORMAT_A8, W * 10, H)
    c = cairo.Context(s)
    c.set_line_join(cairo.LINE_JOIN_MITER)
    c.set_line_cap(cairo.LINE_CAP_BUTT)
    for n, strokes in D.items():
        for st in strokes:
            for i, (x, y) in enumerate(st):
                (c.line_to if i else c.move_to)((n + x) * W, y * H)
            c.set_line_width(width * W)
            c.stroke()
    return np.frombuffer(s.get_data(), np.uint8).reshape(H, s.get_stride())[:, :W * 10]


a = np.zeros((H, W * 10, 3), np.uint8)
a[..., 0] = draw(0.22)
a[..., 1] = np.maximum(draw(0.38), a[..., 0])
Image.fromarray(a).save(os.path.join(sys.argv[1], "assets", "gear", "football_jersey", "digits.png"))
print("digits.png", a.shape)
