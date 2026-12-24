"""Original textures for the suburban houses' modelled furniture.

Same recipe as make_cabin_textures.py (its helpers, its woods and weave are shared).
Writes assets/textures/house/<name>.png and <name>_normal.png:

  Tiling:  wood_cherry, wood_white, fab_<floral|plaid>_<green|cream|navy|brown|burgundy>,
           quilted, sheet_stripe, sheet_kid, brick
  One go (UV 0-1): rug_persian, rug_navy, rug_geo, hprint (an atlas: pictures, posters,
           children's drawings, packets, a clock face)

Usage: python3 tools/textures/make_house_textures.py [--only=name,...]
"""
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
_argv, sys.argv = sys.argv, sys.argv[:1]
import make_cabin_textures as ct  # noqa: E402
sys.argv = _argv
from make_cabin_textures import _font, _landscape, _weave, mix_to  # noqa: E402
from make_textures import coords, fractal, hexc, mix, rng, smooth, wood_grain  # noqa: E402

ct.OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "textures", "house")
OUT = ct.OUT
save = ct.save
ONLY = None
for a in sys.argv[1:]:
    if a.startswith("--only"):
        ONLY = set(a.split("=", 1)[1].split(","))


def want(name):
    return ONLY is None or name in ONLY


def woods():
    for name, light, dark, seed, rings in [("wood_cherry", "#9c5434", "#5a2715", 501, 14.0), ("wood_white", "#e9e4d8", "#cbc3b2", 504, 13.0)]:
        if not want(name):
            continue
        n = 512
        g = wood_grain(n, seed, rings=rings, wobble=0.7)
        fibre = fractal(n, 0.9, seed + 1, sx=14.0, sy=0.25)
        col = mix(hexc(dark), hexc(light), np.clip(0.15 + 0.55 * g + 0.36 * fibre, 0, 1))
        save(name, col, smooth(fibre * 0.6 + g * 0.35, 1), 1.4)


# ground, flower, leaf, accent: the colour sets the houses have always drawn from
SETS = {
    "green": ("#3f5147", "#b8596a", "#7d9a62", "#d9c9a0"),
    "cream": ("#ded1b0", "#a35462", "#76895c", "#c79a55"),
    "navy": ("#3a4260", "#c9ab68", "#7f8f9c", "#e2dac2"),
    "brown": ("#8a6a4e", "#c29468", "#5e4a34", "#d8c19a"),
    "burgundy": ("#71303a", "#c08a5a", "#51262b", "#dcc6a0"),
}


def florals():
    """Chintz: sprays of roses with leaves and tendrils, drawn at 2x and wrapped at the edges."""
    n, S = 512, 2
    N = n * S
    for key, (ground, petal, leaf, accent) in SETS.items():
        name = "fab_floral_" + key
        if not want(name):
            continue
        r = rng(sum(map(ord, key)))
        im = Image.new("RGB", (N, N), ground)
        d = ImageDraw.Draw(im)
        pc, lc = np.array(hexc(petal)), np.array(hexc(leaf))

        def wrapped(x, y, rad, fn):
            for ox in (-N, 0, N):
                for oy in (-N, 0, N):
                    if -rad < x + ox < N + rad and -rad < y + oy < N + rad:
                        fn(x + ox, y + oy)

        def rgb(c, k=1.0):
            return tuple(int(255 * min(1.0, v * k)) for v in c)
        spots = [(0.25, 0.22, 1.0), (0.75, 0.72, 1.0), (0.74, 0.24, 0.62), (0.24, 0.74, 0.62), (0.5, 0.48, 0.45), (0.0, 0.48, 0.4), (0.5, 0.0, 0.4)]
        for (fx, fy, s) in spots:                      # leaves and stems first
            x, y = fx * N, fy * N
            for k in range(7):
                a = k * 0.9 + r.random()
                ln = 120 * s * r.uniform(0.9, 1.35)

                def leafy(px, py, a=a, ln=ln):
                    tip = (px + ln * np.cos(a), py + ln * np.sin(a))
                    m = (px + ln * 0.55 * np.cos(a), py + ln * 0.55 * np.sin(a))
                    w = ln * 0.20
                    d.polygon([(px, py), (m[0] - w * np.sin(a), m[1] + w * np.cos(a)), tip, (m[0] + w * np.sin(a), m[1] - w * np.cos(a))], fill=rgb(lc, 0.85 + 0.3 * (k % 2)))
                    d.line([(px, py), tip], fill=rgb(lc, 0.6), width=2)
                wrapped(x, y, ln * 1.3, leafy)
        for (fx, fy, s) in spots:                      # then the roses
            x, y = fx * N, fy * N

            def rose(px, py, s=s):
                for ring, (rad, cnt, k) in enumerate([(66, 7, 0.82), (46, 6, 1.0), (28, 5, 1.16), (13, 4, 0.74)]):
                    for q in range(cnt):
                        a = q * 2 * np.pi / cnt + ring * 0.5
                        c, w = rad * s * 0.62, rad * s * 0.56
                        cx, cy = px + c * np.cos(a), py + c * np.sin(a)
                        d.ellipse((cx - w, cy - w, cx + w, cy + w), fill=rgb(pc, k), outline=rgb(pc, k * 0.8), width=2)
                d.ellipse((px - 7 * s, py - 7 * s, px + 7 * s, py + 7 * s), fill=accent)
            wrapped(x, y, 130 * s, rose)
        for _ in range(46):                            # sprigs
            x, y = r.random() * N, r.random() * N
            wrapped(x, y, 10, lambda px, py: d.ellipse((px - 5, py - 5, px + 5, py + 5), fill=accent))
        col = np.asarray(im.resize((n, n), Image.LANCZOS), np.float64) / 255.0
        w = _weave(n, 96)
        col = col * (0.84 + 0.12 * w + 0.14 * fractal(n, 0.7, 511))[..., None]
        save(name, col, smooth(w, 1), 0.8)


def plaids():
    n = 512
    x, y = coords(n)
    w = _weave(n, 96)
    twill = ((np.floor(x * 128) + np.floor(y * 128)) % 4 < 2) * 1.0
    for key, (ground, petal, leaf, accent) in SETS.items():
        name = "fab_plaid_" + key
        if not want(name):
            continue

        def bands(v):
            v = (v * 2.0) % 1.0
            return ((v > 0.10) & (v < 0.34)) * 1.0 + ((v > 0.44) & (v < 0.52)) * 1.0
        t = bands(x) * 0.5 + bands(y) * 0.5
        col = mix(hexc(ground), np.array(hexc(leaf)) * 0.62, np.clip(t + (twill - 0.5) * 0.4 * ((t > 0.2) & (t < 0.8)), 0, 1))
        for v in (x, y):
            for at, c in ((0.22, petal), (0.72, accent), (0.76, accent)):
                dd = np.abs(((v * 2.0) % 1.0) - at)
                col = mix_to(col, c, np.clip(1.3 - dd / 0.013, 0, 1) * (0.5 + 0.35 * twill))
        save(name, col * (0.82 + 0.14 * w + 0.14 * fractal(n, 0.6, 521))[..., None], smooth(w, 1), 0.9)


def bedding():
    n = 512
    x, y = coords(n)
    w = _weave(n, 128)
    if want("quilted"):                                # diamond quilting, neutral: tinted per house
        a, b = np.abs(np.sin((x + y) * np.pi * 4)), np.abs(np.sin((x - y) * np.pi * 4))
        puff = (a * b) ** 0.4
        t = 0.74 + 0.22 * puff + 0.05 * w + 0.05 * fractal(n, 1.8, 531)
        save("quilted", np.stack([t, t * 0.99, t * 0.975], -1), smooth(puff * 5.0 + w * 0.15, 2), 2.0)
    if want("sheet_stripe"):
        v = (x * 6.0) % 1.0
        s = np.clip(np.minimum(v - 0.18, 0.62 - v) / 0.02, 0, 1) * 0.30 + np.clip(1.2 - np.abs(v - 0.80) / 0.025, 0, 1) * 0.42
        t = (0.96 - s) * (0.90 + 0.08 * w + 0.06 * fractal(n, 1.6, 532))
        save("sheet_stripe", np.stack([t, t * 0.99, t * 0.97], -1), smooth(w, 1), 0.6)
    if want("sheet_kid"):                              # stars and planets on navy
        S = 2
        im = Image.new("RGB", (n * S, n * S), "#2a3a66")
        d = ImageDraw.Draw(im)
        r = rng(533)
        N = n * S
        for k in range(16):
            cx, cy, q = (k % 4 + 0.5 + r.uniform(-0.18, 0.18)) * N / 4, (k // 4 + 0.5 + r.uniform(-0.18, 0.18)) * N / 4, r.uniform(34, 58)
            c = ["#e6c14a", "#d8543f", "#e9e4d2", "#5fa9c9"][k % 4]
            if k % 5 == 2:
                d.ellipse((cx - q * 0.7, cy - q * 0.7, cx + q * 0.7, cy + q * 0.7), fill=c)
                d.arc((cx - q * 1.3, cy - q * 0.4, cx + q * 1.3, cy + q * 0.4), 0, 360, fill="#e9e4d2", width=7)
            else:
                pts = []
                for i in range(10):
                    a = i * np.pi / 5 + k
                    rr = q if i % 2 == 0 else q * 0.42
                    pts.append((cx + rr * np.sin(a), cy - rr * np.cos(a)))
                d.polygon(pts, fill=c)
        col = np.asarray(im.resize((n, n), Image.LANCZOS), np.float64) / 255.0
        save("sheet_kid", col * (0.88 + 0.12 * w)[..., None], smooth(w, 1), 0.6)


def brick():
    """Running-bond brick, pale: tinted red, brown or painted white per house. 0.8 m a repeat."""
    n = 512
    rows, cols = 12, 4
    x, y = coords(n)
    row = np.floor(y * rows).astype(int)
    u = (x * cols + 0.5 * (row % 2)) % cols
    c = np.floor(u).astype(int)
    fu, fy = u % 1.0, (y * rows) % 1.0
    r = rng(541)
    tone = r.uniform(0.74, 1.06, (rows, cols))[row, c]
    e = np.minimum(np.minimum(fu, 1 - fu) * (1.0 / cols), np.minimum(fy, 1 - fy) * (1.0 / rows))
    wob = (fractal(n, 1.8, 542) - 0.5) * 0.005
    mortar = np.clip(1.0 - (e + wob - 0.0065) / 0.004, 0, 1)
    rough = fractal(n, 1.2, 543)
    t = tone * (0.74 + 0.36 * rough)
    col = np.stack([t, t * 0.965, t * 0.94], -1)
    m = 0.66 + 0.2 * rough
    col = col + (np.stack([m * 0.96, m, m * 1.0], -1) - col) * mortar[..., None]
    save("brick", col, smooth((1 - mortar) * 4.0 + rough * 1.2, 1), 2.4)


def _rug(name, field, border, motif, light, seed, geo=False):
    """A pile carpet drawn on a coarse grid: a medallion, a scattered field, banded borders."""
    if not want(name):
        return
    n, G = 768, 192
    x, y = np.meshgrid(np.arange(G), np.arange(G))
    cx, cy = np.abs(x - 95.5), np.abs(y - 95.5)
    px = np.zeros((G, G), int)
    pal = np.array([hexc(c) for c in (field, border, motif, light, "#2a201c")])
    e = np.minimum(np.minimum(x, G - 1 - x), np.minimum(y, G - 1 - y))
    if geo:
        px[(np.floor(cx / 6) + np.floor(cy / 6)) % 4 == 0] = 2
        px[np.abs((cx + cy) % 36 - 18) < 3] = 3
        px[np.abs((cx - cy) % 36 - 18) < 2] = 1
    else:
        a = np.arctan2(y - 95.5, x - 95.5)
        rad = np.sqrt(cx ** 2 + cy ** 2)
        lobes = rad / (1 + 0.12 * np.cos(8 * a))
        for px0, py0 in [(i * 16 + 8 * (j % 2), j * 16) for i in range(13) for j in range(13)]:      # sprigs over the field
            q = np.abs(x - px0) + np.abs(y - py0)
            px[(q < 5) & (q > 2)] = 2
            px[q < 2] = 3
        for lim, c in [(56, 1), (53, 3), (51, 1), (44, 2), (40, 0), (30, 3), (28, 1), (18, 2), (12, 3), (6, 4)]:
            px[lobes < lim] = c
        ring = (np.abs(lobes - 36) < 3) & (np.cos(16 * a) > 0.2)
        px[ring] = 3
        for lim, c in [(62, 1), (58, 3), (56, 1), (40, 2), (34, 0), (18, 3), (10, 1)]:                # quarter medallions
            corner = np.sqrt((cx - 95.5) ** 2 + (cy - 95.5) ** 2)
            px[corner < lim] = c
    along = np.where(np.minimum(x, G - 1 - x) < np.minimum(y, G - 1 - y), y, x)
    px[e < 26] = 1
    px[(e >= 23) & (e < 25)] = 3
    m = (along + 4) % 16
    d1 = np.abs(m - 8) + np.abs(e - 14)
    px[(e < 22) & (d1 < 7)] = 2
    px[(e < 22) & (d1 < 4)] = 3
    px[(e < 22) & (d1 < 2)] = 0
    px[(e >= 4) & (e < 6)] = 3
    px[e < 4] = 0
    px[e < 1] = 4
    img = np.repeat(np.repeat(pal[px], n // G, 0), n // G, 1)
    pile = fractal(512, 0.4, seed)
    pile = np.asarray(Image.fromarray((pile * 255).astype(np.uint8)).resize((n, n)), np.float64) / 255.0
    f = np.asarray(Image.fromarray((fractal(512, 2.2, seed + 1) * 255).astype(np.uint8)).resize((n, n)), np.float64) / 255.0
    save(name, img * (0.70 + 0.26 * pile + 0.20 * f)[..., None], smooth(pile, 1), 1.4)


# The atlas: name -> (x, y, w, h) in 1024 px. furniture_kit.py has the same table ("hprint").
ATLAS = {
    "pic0": (0, 0, 240, 192), "pic1": (240, 0, 240, 192), "pic2": (480, 0, 240, 192), "pic3": (720, 0, 240, 192),
    "pic4": (0, 192, 240, 192), "pic5": (240, 192, 240, 192), "pic6": (480, 192, 240, 192), "pic7": (720, 192, 240, 192),
    "post0": (0, 384, 160, 232), "post1": (160, 384, 160, 232), "post2": (320, 384, 160, 232), "post3": (480, 384, 160, 232), "post4": (640, 384, 160, 232), "post5": (800, 384, 160, 232),
    "draw0": (0, 616, 128, 100), "draw1": (128, 616, 128, 100), "list": (256, 616, 80, 100), "magnet": (336, 616, 100, 100), "cereal0": (436, 616, 90, 128), "cereal1": (526, 616, 90, 128),
    "soap": (616, 616, 90, 128), "clockd": (706, 616, 128, 128), "sheetm": (834, 616, 128, 100), "plate": (834, 716, 128, 64), "mag0": (0, 716, 96, 128), "mag1": (96, 716, 96, 128),
    "vhs": (192, 744, 256, 96), "gauge2": (448, 744, 160, 64), "burner": (608, 744, 96, 96), "keysd": (0, 850, 512, 60), "label": (704, 780, 128, 64), "swatch": (960, 0, 64, 64), "gbook": (832, 780, 128, 96),
}


def atlas():
    n = 1024
    im = Image.new("RGB", (n, n), "#ffffff")
    r = rng(561)

    def put(name, pic):
        x, y, w, h = ATLAS[name]
        im.paste(pic.resize((w, h), Image.LANCZOS), (x, y))
    W, H = 480, 384
    put("pic0", _landscape(W, H, 571, ("#9db9c9", "#efe2c2"), "#9aa7b0", "#4a6148", water="#6f93a2"))
    put("pic1", _landscape(W, H, 572, ("#d9a679", "#f3dfb4"), "#b98a72", "#5a4632", sun="#fff2cf"))
    # A vase of flowers.
    c = Image.new("RGB", (W, H), "#d8c8a8")
    d = ImageDraw.Draw(c)
    d.rectangle((0, 270, W, H), fill="#8a6a4a")
    for k in range(26):
        a, l = r.uniform(-2.5, -0.65), r.uniform(80, 190)
        x, y = 240 + l * np.cos(a), 230 + l * np.sin(a)
        d.line((240, 260, x, y), fill="#56713f", width=5)
        q = r.uniform(16, 30)
        for s in range(6):
            b = s * np.pi / 3
            d.ellipse((x + q * 0.7 * np.cos(b) - q * 0.6, y + q * 0.7 * np.sin(b) - q * 0.6, x + q * 0.7 * np.cos(b) + q * 0.6, y + q * 0.7 * np.sin(b) + q * 0.6),
                      fill=["#c4524a", "#e3b04a", "#e9dfd0", "#8a6aa0"][k % 4])
        d.ellipse((x - 7, y - 7, x + 7, y + 7), fill="#6a4a20")
    d.polygon([(196, 236), (284, 236), (300, 300), (276, 350), (204, 350), (180, 300)], fill="#4d7486")
    d.line((190, 276, 290, 276), fill="#dfe8ea", width=5)
    put("pic2", c.filter(ImageFilter.GaussianBlur(0.8)))
    # Mallards over reeds.
    c = _landscape(W, H, 573, ("#c9c3a8", "#e9dfc0"), "#a9a287", "#6f6a48", water="#8c9a8a")
    d = ImageDraw.Draw(c)
    for (x, y, s) in [(150, 110, 1.0), (262, 74, 0.8), (346, 132, 0.9)]:
        d.ellipse((x - 44 * s, y - 13 * s, x + 32 * s, y + 13 * s), fill="#6b5a48")
        d.ellipse((x + 40 * s, y - 20 * s, x + 66 * s, y + 2 * s), fill="#2f5a44")
        d.line((x + 24 * s, y - 2 * s, x + 46 * s, y - 9 * s), fill="#efe9da", width=int(9 * s))
        d.polygon([(x - 12 * s, y - 4 * s), (x - 30 * s, y - 66 * s), (x + 12 * s, y - 8 * s)], fill="#8d7c68")
    put("pic3", c)
    # A lighthouse.
    c = _landscape(W, H, 574, ("#7fa3bd", "#e3e6e0"), "#9fb4bf", "#6d7f7a", water="#4f7d96")
    d = ImageDraw.Draw(c)
    d.polygon([(0, 330), (130, 280), (250, 300), (330, 384), (0, 384)], fill="#5b6a4a")
    d.polygon([(110, 290), (160, 290), (152, 110), (118, 110)], fill="#eeeae0")
    for k in range(3):
        d.polygon([(112 + k * 2, 250 - k * 55), (158 - k * 2, 250 - k * 55), (157 - k * 2, 226 - k * 55), (113 + k * 2, 226 - k * 55)], fill="#a83a30")
    d.rectangle((120, 84, 150, 110), fill="#f6d984")
    d.polygon([(114, 84), (156, 84), (135, 62)], fill="#33383c")
    put("pic4", c)
    # Two abstracts, very 1995.
    for nm, pal, sd in [("pic5", ["#d8c7b4", "#a86f6a", "#6d8a90", "#c9a45f", "#4a4f63"], 575), ("pic6", ["#e6dfd0", "#7a9a86", "#c58a6a", "#53626b", "#d9bc7a"], 576)]:
        q = rng(sd)
        c = Image.new("RGB", (W, H), pal[0])
        d = ImageDraw.Draw(c, "RGBA")
        for k in range(13):
            x, y, s = q.uniform(0, W), q.uniform(0, H), q.uniform(50, 170)
            col = tuple(int(v * 255) for v in hexc(pal[1 + k % 4])) + (190,)
            if k % 3 == 0:
                d.ellipse((x - s, y - s, x + s, y + s), fill=col)
            else:
                a = q.uniform(0, 3)
                d.polygon([(x + s * 1.5 * np.cos(a + t), y + s * 0.6 * np.sin(a + t)) for t in (0, 1.2, 2.6, 4.0)], fill=col)
        put(nm, c.filter(ImageFilter.GaussianBlur(1.2)))
    # A family photo: four people on a lawn.
    c = _landscape(W, H, 577, ("#a9c6da", "#eef0e4"), "#8fa889", "#5f8452")
    d = ImageDraw.Draw(c)
    d.rectangle((0, 300, W, H), fill="#6f9455")
    for (x, s, shirt, hair) in [(150, 1.0, "#3f5a80", "#3a2a1e"), (230, 0.94, "#b5574f", "#8a5a30"), (296, 0.66, "#d6b24a", "#7a4e2a"), (346, 0.56, "#6d9a78", "#3a2a1e")]:
        by = 344
        d.rounded_rectangle((x - 34 * s, by - 176 * s, x + 34 * s, by - 70 * s), 16 * s, fill=shirt)
        d.rectangle((x - 28 * s, by - 76 * s, x + 28 * s, by), fill="#4a4f5f")
        d.ellipse((x - 21 * s, by - 232 * s, x + 21 * s, by - 176 * s), fill="#e0b896")
        d.pieslice((x - 24 * s, by - 238 * s, x + 24 * s, by - 186 * s), 180, 360, fill=hair)
    put("pic7", c)

    # Posters.
    PW, PH = 320, 464
    c = Image.new("RGB", (PW, PH), "#141022")                       # a band that never was
    d = ImageDraw.Draw(c)
    for k in range(9):
        d.polygon([(160, 250), (160 + 420 * np.cos(k * 0.7), 250 + 420 * np.sin(k * 0.7)), (160 + 420 * np.cos(k * 0.7 + 0.32), 250 + 420 * np.sin(k * 0.7 + 0.32))], fill="#4a1f4f" if k % 2 else "#7a2440")
    d.polygon([(150, 120), (172, 120), (178, 250), (210, 300), (196, 372), (124, 372), (110, 300), (142, 250)], fill="#e0b13c")
    d.ellipse((138, 292, 182, 336), fill="#1a1420")
    d.text((160, 50), "VOLT", font=_font(78), fill="#f2ead8", anchor="mm")
    d.text((160, 424), "LOUDER TOUR '95", font=_font(27), fill="#e0b13c", anchor="mm")
    put("post0", c)
    c = Image.new("RGB", (PW, PH), "#0f2038")                       # space
    d = ImageDraw.Draw(c)
    for _ in range(150):
        x, y = r.random() * PW, r.random() * PH
        d.point((x, y), fill="#ffffff")
        d.ellipse((x, y, x + 2, y + 2), fill="#dfe8ff")
    d.ellipse((60, 130, 260, 330), fill="#c9733f")
    for k in range(6):
        d.chord((60, 130, 260, 330), 20 + k * 6, 160 - k * 6, fill=["#b5602f", "#d98a52"][k % 2])
    d.arc((10, 190, 310, 270), 0, 360, fill="#e9d6a8", width=9)
    d.text((160, 412), "EXPLORE", font=_font(52), fill="#e9e4d2", anchor="mm")
    put("post1", c)
    c = Image.new("RGB", (PW, PH), "#c9382c")                       # a sports car
    d = ImageDraw.Draw(c)
    d.rectangle((0, 300, PW, PH), fill="#2a2a2e")
    for k in range(7):
        d.line((0, 312 + k * 22, PW, 306 + k * 26), fill="#3a3a40", width=3)
    d.polygon([(26, 300), (40, 262), (108, 246), (148, 214), (222, 214), (262, 250), (300, 262), (302, 300)], fill="#f0c52e")
    d.polygon([(118, 246), (152, 222), (214, 222), (240, 248)], fill="#1d2a38")
    for x in (84, 246):
        d.ellipse((x - 27, 274, x + 27, 328), fill="#111114")
        d.ellipse((x - 14, 287, x + 14, 315), fill="#b9bcc2")
    d.text((160, 86), "TURBO", font=_font(76), fill="#f7efdc", anchor="mm")
    put("post2", c)
    c = Image.new("RGB", (PW, PH), "#e9e0c8")                       # a cat up a tree
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, PW, 356), fill="#7fb2c9")
    d.line((0, 104, PW, 92), fill="#6b4a2c", width=20)
    d.ellipse((102, 150, 218, 330), fill="#c98a45")
    d.ellipse((108, 96, 212, 190), fill="#d2964f")
    d.polygon([(114, 124), (112, 78), (148, 104)], fill="#c98a45")
    d.polygon([(206, 124), (208, 78), (172, 104)], fill="#c98a45")
    for x in (140, 180):
        d.ellipse((x - 11, 124, x + 11, 148), fill="#f2f0d8")
        d.ellipse((x - 4, 128, x + 4, 146), fill="#1c2a1c")
    d.polygon([(153, 156), (167, 156), (160, 165)], fill="#a8504a")
    for x in (122, 198):
        d.rounded_rectangle((x - 13, 84, x + 13, 176), 12, fill="#d2964f")
    d.text((160, 410), "CATS RULE", font=_font(46), fill="#3a4a55", anchor="mm")
    put("post3", c)
    c = Image.new("RGB", (PW, PH), "#1f4d3a")                       # dinosaurs
    d = ImageDraw.Draw(c)
    d.rectangle((0, 330, PW, PH), fill="#16352a")
    d.polygon([(40, 330), (60, 240), (110, 200), (170, 190), (210, 130), (268, 118), (292, 140), (262, 160), (232, 172), (214, 236), (222, 330), (190, 330), (178, 270), (120, 272), (112, 330), (82, 330), (80, 284)], fill="#8ab04a")
    d.ellipse((248, 128, 258, 138), fill="#10201a")
    for k in range(6):
        d.polygon([(70 + k * 26, 232 - k * 8), (86 + k * 26, 194 - k * 12), (98 + k * 26, 220 - k * 8)], fill="#d9a03c")
    d.text((160, 60), "DINO", font=_font(66), fill="#e9d79a", anchor="mm")
    d.text((160, 404), "THUNDER LIZARDS", font=_font(29), fill="#e9d79a", anchor="mm")
    put("post4", c)
    c = Image.new("RGB", (PW, PH), "#f0ead8")                       # a ballplayer
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, PW, 90), fill="#1f3a6a")
    d.ellipse((30, 120, 290, 380), fill="#c9432f")
    d.polygon([(140, 250), (196, 236), (208, 340), (236, 430), (208, 436), (172, 356), (140, 436), (112, 430), (136, 340)], fill="#f3f1ea")
    d.ellipse((146, 188, 192, 240), fill="#d9a988")
    d.pieslice((142, 178, 196, 226), 180, 360, fill="#1f3a6a")
    d.line((190, 256, 236, 210), fill="#d9a988", width=15)
    d.line((226, 226, 268, 112), fill="#b98a4a", width=12)
    d.text((160, 46), "SLUGGER 24", font=_font(42), fill="#f3efe2", anchor="mm")
    put("post5", c)

    # Fridge things, packets, papers.
    for nm, sd in (("draw0", 581), ("draw1", 582)):
        q = rng(sd)
        c = Image.new("RGB", (256, 200), "#f4f1e6")
        d = ImageDraw.Draw(c)
        d.line((0, 166, 256, 160), fill="#4f9a45", width=11)
        d.pieslice((-34, -34, 40, 40), 0, 90, fill="#f2c531")
        if nm == "draw0":
            d.rectangle((92, 92, 168, 162), outline="#b03a2e", width=6)
            d.polygon([(82, 94), (130, 46), (178, 94)], outline="#2f5f8a", width=6)
            d.rectangle((120, 124, 140, 162), outline="#7a4a2a", width=5)
        else:
            for k, x in enumerate((70, 130, 190)):
                s = [1.0, 0.9, 0.6][k]
                cc = ["#2f5f8a", "#b03a2e", "#8a4a9a"][k]
                d.ellipse((x - 15 * s, 76, x + 15 * s, 76 + 30 * s), outline=cc, width=5)
                d.line((x, 76 + 30 * s, x, 140), fill=cc, width=5)
                d.line((x - 22 * s, 118, x + 22 * s, 118), fill=cc, width=5)
                d.line((x, 140, x - 14 * s, 164), fill=cc, width=5)
                d.line((x, 140, x + 14 * s, 164), fill=cc, width=5)
        put(nm, c)
    c = Image.new("RGB", (160, 200), "#f3efb8")
    d = ImageDraw.Draw(c)
    d.text((80, 20), "GROCERIES", font=_font(19), fill="#8b2a22", anchor="mm")
    for k in range(7):
        d.line((18, 48 + k * 21, 18 + r.uniform(50, 118), 48 + k * 21), fill="#3f4460", width=5)
    put("list", c)
    c = Image.new("RGB", (200, 200), "#ffffff")
    d = ImageDraw.Draw(c)
    for i in range(4):
        for j in range(4):
            d.rectangle((i * 50, j * 50, i * 50 + 50, j * 50 + 50), fill=["#c23a2e", "#2f5f8a", "#d9a72a", "#3f8a4f"][(i + j * 3) % 4])
    put("magnet", c)
    for nm, bg, tx, fg in [("cereal0", "#d9a72a", "CORN\nLOOPS", "#8b2a22"), ("cereal1", "#a83227", "OAT\nPUFFS", "#f3e6c0"), ("soap", "#d2561f", "SUDS", "#fff3d8")]:
        c = Image.new("RGB", (180, 256), bg)
        d = ImageDraw.Draw(c)
        d.multiline_text((90, 74), tx, font=_font(40), fill=fg, anchor="mm", align="center")
        d.ellipse((38, 134, 142, 234), fill="#f3e9cf" if nm != "soap" else "#2f6f9a")
        for k in range(12):
            a = k * 0.52
            d.ellipse((90 + 30 * np.cos(a) - 9, 184 + 26 * np.sin(a) - 9, 90 + 30 * np.cos(a) + 9, 184 + 26 * np.sin(a) + 9), fill=fg)
        put(nm, c)
    c = Image.new("RGB", (256, 256), "#efe9da")
    d = ImageDraw.Draw(c)
    d.ellipse((6, 6, 249, 249), fill="#f7f3e6", outline="#6b4a2c", width=9)
    for i in range(12):
        a = (i + 1) * np.pi / 6
        d.text((128 + 92 * np.sin(a), 128 - 92 * np.cos(a)), str(i + 1), font=_font(24), fill="#2a211a", anchor="mm")
    d.line((128, 128, 128 - 44, 128 - 34), fill="#1c1612", width=9)
    d.line((128, 128, 128 + 66, 128 - 44), fill="#1c1612", width=6)
    put("clockd", c)
    c = Image.new("RGB", (256, 200), "#f5f1e4")
    d = ImageDraw.Draw(c)
    for k in range(4):
        for j in range(5):
            d.line((14, 24 + k * 46 + j * 6, 242, 24 + k * 46 + j * 6), fill="#6a6a6a", width=1)
        for q in range(11):
            x, y = 24 + q * 20, 24 + k * 46 + r.integers(0, 5) * 6
            d.ellipse((x, y - 4, x + 9, y + 4), fill="#1c1c1c")
            d.line((x + 8, y, x + 8, y - 22), fill="#1c1c1c", width=2)
    put("sheetm", c)
    c = Image.new("RGB", (256, 128), "#e9ecef")
    d = ImageDraw.Draw(c)
    d.rectangle((3, 3, 252, 124), outline="#2f5f8a", width=6)
    d.text((128, 72), "RTL 482", font=_font(50), fill="#24365a", anchor="mm")
    put("plate", c)
    for nm, bg, tx in [("mag0", "#2f5f6f", "HOME"), ("mag1", "#8b2a3a", "TV WEEK")]:
        c = _landscape(192, 256, 590 + len(tx), (bg, "#e9dcc0"), bg, "#33302a")
        d = ImageDraw.Draw(c)
        d.rectangle((0, 0, 192, 54), fill=bg)
        d.text((96, 28), tx, font=_font(34 if len(tx) < 6 else 32), fill="#f7efdc", anchor="mm")
        put(nm, c)
    c = Image.new("RGB", (512, 192), "#17181a")
    d = ImageDraw.Draw(c)
    x = 0
    while x < 512:
        w = int(r.integers(26, 32))
        cc = ["#1c1c1e", "#7a2a22", "#23405a", "#b9a27c", "#d9d4c6", "#3f6a4a"][int(r.integers(0, 6))]
        d.rectangle((x, 0, x + w - 3, 191), fill=cc)
        d.rectangle((x + 4, 24, x + w - 7, 128), fill="#efe9d6" if r.random() < 0.55 else cc)
        x += w
    put("vhs", c)
    c = Image.new("RGB", (320, 128), "#26282b")
    d = ImageDraw.Draw(c)
    d.rectangle((112, 26, 208, 72), fill="#0b1a12")
    d.text((160, 50), "12:47", font=_font(32), fill="#4fe08a", anchor="mm")
    for x in (34, 78, 242, 286):
        d.ellipse((x - 17, 34, x + 17, 68), fill="#d8d6ce", outline="#8a8a86", width=3)
        d.line((x, 51, x + 6, 38), fill="#b3261e", width=4)
    put("gauge2", c)
    c = Image.new("RGB", (192, 192), "#1a1b1d")
    d = ImageDraw.Draw(c)
    d.ellipse((4, 4, 188, 188), fill="#8d9094")
    d.ellipse((16, 16, 176, 176), fill="#141516")
    for k in range(5):
        q = 72 - k * 14
        d.ellipse((96 - q, 96 - q, 96 + q, 96 + q), outline="#4a4444", width=8)
    put("burner", c)
    c = Image.new("RGB", (1024, 120), "#efeadd")                    # 52 white keys and their blacks
    d = ImageDraw.Draw(c)
    kw = 1024 / 52.0
    for k in range(52):
        d.line((k * kw, 0, k * kw, 120), fill="#5d574c", width=2)
        if (k % 7) not in (1, 4):
            d.rectangle((k * kw + kw * 0.68, 0, k * kw + kw * 1.30, 76), fill="#141214")
    put("keysd", c)
    c = Image.new("RGB", (256, 128), "#f3e36a")
    d = ImageDraw.Draw(c)
    d.text((128, 32), "ENERGY GUIDE", font=_font(27), fill="#1c1c1c", anchor="mm")
    d.rectangle((20, 66, 236, 82), fill="#1c1c1c")
    d.polygon([(118, 100), (138, 100), (128, 84)], fill="#1c1c1c")
    put("label", c)
    c = Image.new("RGB", (256, 192), "#e4d6b8")
    d = ImageDraw.Draw(c)
    d.rectangle((0, 0, 256, 192), fill="#74343a")
    d.rectangle((14, 14, 242, 178), outline="#d0a860", width=4)
    d.text((128, 96), "FAMILY ALBUM", font=_font(25), fill="#d0a860", anchor="mm")
    put("gbook", c)
    im.save(os.path.join(OUT, "hprint.png"))
    print("   hprint")


def main():
    os.makedirs(OUT, exist_ok=True)
    woods()
    florals()
    plaids()
    bedding()
    if want("brick"):
        brick()
    _rug("rug_persian", "#7a2a28", "#26304a", "#b98a4a", "#dccaa2", 551)
    _rug("rug_navy", "#33405f", "#7a3a3a", "#8fa0ab", "#dccfae", 553)
    _rug("rug_geo", "#c9b794", "#6d7a68", "#a8765a", "#ece2ca", 555, geo=True)
    if want("hprint"):
        atlas()


if __name__ == "__main__":
    main()
