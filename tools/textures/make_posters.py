"""Made-up movie posters for the theater: one-sheets (27 x 40 in) with original titles,
taglines, simple flat art (silhouettes, skylines, moons, planets, bursts), a billing
block of invented names and a rating box. Nothing here is a real film.

Usage: python3 tools/textures/make_posters.py   (writes assets/textures/theater/posters)
Re-running gives identical files (fixed seeds). Fonts: DejaVu and Liberation (free).
"""
import math
import os
import random

from PIL import Image, ImageDraw, ImageFilter, ImageFont

OUT = "assets/textures/theater/posters"
W, H = 405, 600
FD = "/usr/share/fonts/truetype/dejavu/"
FL = "/usr/share/fonts/truetype/liberation/"
FONTS = {
    "serif": FD + "DejaVuSerif-Bold.ttf",
    "serif_c": FD + "DejaVuSerifCondensed-Bold.ttf",
    "sans": FL + "LiberationSans-Bold.ttf",
    "narrow": FL + "LiberationSansNarrow-Bold.ttf",
    "cond": FD + "DejaVuSansCondensed-Bold.ttf",
    "italic": FL + "LiberationSerif-BoldItalic.ttf",
}

FIRST = ["Dana", "Marcus", "Ellen", "Theo", "Rosa", "Calvin", "Nadia", "Grant", "Ivy", "Desmond", "Lena", "Owen", "Mara", "Felix", "June", "Rafael", "Tess", "Hollis"]
LAST = ["Whitlock", "Arden", "Castellan", "Brody", "Okafor", "Lindqvist", "Marlowe", "Petrakis", "Sayer", "Holloway", "Duquesne", "Navarro", "Pike", "Ashgrove", "Kessler", "Vance"]
STUDIOS = ["NORTHWIND PICTURES", "BLUE MESA FILMS", "HARBOR LIGHT ENTERTAINMENT", "RED KITE STUDIOS", "SILVER FALLS FILMWORKS", "PALOMAR PICTURES"]


def font(kind, size):
    return ImageFont.truetype(FONTS[kind], size)


def grad(top, bottom):
    im = Image.new("RGB", (W, H))
    d = ImageDraw.Draw(im)
    for y in range(H):
        t = y / (H - 1)
        d.line([(0, y), (W, y)], fill=tuple(int(top[i] + (bottom[i] - top[i]) * t) for i in range(3)))
    return im


def hexc(h):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


def person(d, x, y, s, col, stance=0):
    """A standing silhouette, feet at (x, y), s tall. stance 1: gun raised; 2: coat."""
    hd = s * 0.12
    d.ellipse([x - hd / 2, y - s, x + hd / 2, y - s + hd], fill=col)
    sh = s * 0.13
    body = [(x - sh, y - s + hd * 1.1), (x + sh, y - s + hd * 1.1), (x + sh * 0.8, y - s * 0.48), (x - sh * 0.8, y - s * 0.48)]
    if stance == 2:
        body = [(x - sh, y - s + hd * 1.1), (x + sh, y - s + hd * 1.1), (x + sh * 1.5, y - s * 0.12), (x - sh * 1.5, y - s * 0.12)]
    d.polygon(body, fill=col)
    d.polygon([(x - sh * 0.8, y - s * 0.5), (x - sh * 0.1, y - s * 0.5), (x - sh * 0.35, y), (x - sh * 0.95, y)], fill=col)
    d.polygon([(x + sh * 0.1, y - s * 0.5), (x + sh * 0.8, y - s * 0.5), (x + sh * 0.95, y), (x + sh * 0.35, y)], fill=col)
    if stance == 1:
        d.polygon([(x + sh, y - s * 0.8), (x + sh * 3.2, y - s * 0.86), (x + sh * 3.2, y - s * 0.8), (x + sh, y - s * 0.72)], fill=col)
        d.rectangle([x + sh * 2.6, y - s * 0.9, x + sh * 3.9, y - s * 0.86], fill=col)
    else:
        d.polygon([(x - sh, y - s * 0.84), (x - sh * 1.35, y - s * 0.45), (x - sh * 1.1, y - s * 0.44), (x - sh * 0.8, y - s * 0.7)], fill=col)
        d.polygon([(x + sh, y - s * 0.84), (x + sh * 1.35, y - s * 0.45), (x + sh * 1.1, y - s * 0.44), (x + sh * 0.8, y - s * 0.7)], fill=col)


def skyline(d, base, col, r, lit=None, tall=0.35):
    x = -10
    while x < W:
        w = r.randint(22, 52)
        h = int(H * r.uniform(0.08, tall))
        d.rectangle([x, base - h, x + w, base], fill=col)
        if lit:
            for wy in range(base - h + 8, base - 6, 11):
                for wx in range(x + 5, x + w - 5, 9):
                    if r.random() < 0.35:
                        d.rectangle([wx, wy, wx + 3, wy + 4], fill=lit)
        x += w + r.randint(-4, 6)


def tree(d, x, y, ang, ln, wdt, col, r, depth=0):
    x2, y2 = x + math.cos(ang) * ln, y - math.sin(ang) * ln
    d.line([(x, y), (x2, y2)], fill=col, width=max(1, int(wdt)))
    if depth < 6:
        for k in (-1, 1):
            tree(d, x2, y2, ang + k * r.uniform(0.25, 0.6), ln * r.uniform(0.62, 0.78), wdt * 0.65, col, r, depth + 1)


def burst(im, cx, cy, rad, inner, outer, rays=22, r=None):
    d = ImageDraw.Draw(im)
    for i in range(rays):
        a = i / rays * math.tau + (r.random() * 0.1 if r else 0)
        a2 = a + math.tau / rays * 0.45
        d.polygon([(cx, cy), (cx + math.cos(a) * rad * 2, cy + math.sin(a) * rad * 2), (cx + math.cos(a2) * rad * 2, cy + math.sin(a2) * rad * 2)], fill=outer)
    for k in range(6, 0, -1):
        t = k / 6
        c = tuple(int(inner[i] * (1 - t) + outer[i] * t) for i in range(3))
        d.ellipse([cx - rad * t, cy - rad * t, cx + rad * t, cy + rad * t], fill=c)


def stars(d, r, n, area=(0, 0, W, H)):
    for _ in range(n):
        x, y = r.uniform(area[0], area[2]), r.uniform(area[1], area[3])
        s = r.choice([1, 1, 1, 2])
        d.rectangle([x, y, x + s, y + s], fill=(255, 255, 240))


def fit_text(d, text, kind, max_w, size):
    while size > 10:
        f = font(kind, size)
        if d.textlength(text, font=f) <= max_w:
            return f
        size -= 2
    return font(kind, 10)


def title(im, lines, kind, col, y, size, shadow=(0, 0, 0), spacing=1.0, glow=None):
    d = ImageDraw.Draw(im)
    for ln in lines:
        f = fit_text(d, ln, kind, W - 40, size)
        w = d.textlength(ln, font=f)
        x = (W - w) / 2
        if glow:
            g = Image.new("RGBA", im.size, (0, 0, 0, 0))
            ImageDraw.Draw(g).text((x, y), ln, font=f, fill=glow + (255,))
            g = g.filter(ImageFilter.GaussianBlur(6))
            im.paste(g, (0, 0), g)
            d = ImageDraw.Draw(im)
        if shadow:
            d.text((x + 2, y + 3), ln, font=f, fill=shadow)
        d.text((x, y), ln, font=f, fill=col)
        y += int(f.size * spacing)
    return y


def small(im, text, y, col, size=13, kind="narrow", _spacing=0):
    """A tagline, centred."""
    d = ImageDraw.Draw(im)
    f = fit_text(d, text.upper(), kind, W - 30, size)
    w = d.textlength(text.upper(), font=f)
    d.text(((W - w) / 2, y), text.upper(), font=f, fill=col)


def billing(im, r, col, rating, date):
    """The credits block, the rating box and the date at the bottom."""
    d = ImageDraw.Draw(im)
    studio = r.choice(STUDIOS)
    names = [f"{r.choice(FIRST)} {r.choice(LAST)}".upper() for _ in range(10)]
    lines = [f"{studio} PRESENTS A {r.choice(['WREN', 'HALCYON', 'BRASS TACK', 'LOW TIDE'])} PRODUCTION",
             f"{names[0]}  {names[1]}  {names[2]}  CASTING BY {names[3]}  MUSIC BY {names[4]}",
             f"EDITED BY {names[5]}  DIRECTOR OF PHOTOGRAPHY {names[6]}  PRODUCED BY {names[7]}",
             f"WRITTEN BY {names[8]}  DIRECTED BY {names[9]}"]
    f = font("narrow", 9)
    y = H - 64
    for ln in lines:
        w = d.textlength(ln, font=f)
        if w > W - 30:
            f2 = ImageFont.truetype(FONTS["narrow"], max(6, int(9 * (W - 30) / w)))
        else:
            f2 = f
        w = d.textlength(ln, font=f2)
        d.text(((W - w) / 2, y), ln, font=f2, fill=col)
        y += 10
    fr = font("sans", 11)
    d.rectangle([16, H - 24, 16 + 26 + 8 * len(rating), H - 10], outline=col, width=1)
    d.text((20, H - 23), rating, font=fr, fill=col)
    fd = font("cond", 12)
    w = d.textlength(date, font=fd)
    d.text((W - 16 - w, H - 24), date, font=fd, fill=col)


# ------------------------------------------------------------------ the posters

def p_horror(r):
    im = grad(hexc("#0b0a18"), hexc("#3a0a10"))
    d = ImageDraw.Draw(im)
    d.ellipse([90, 120, 315, 345], fill=hexc("#e9e2c6"))
    d.ellipse([170, 160, 215, 190], fill=hexc("#d4ccae"))
    d.polygon([(0, 470), (130, 430), (260, 455), (405, 420), (405, 600), (0, 600)], fill=hexc("#07060a"))
    d.polygon([(250, 450), (250, 380), (290, 345), (330, 380), (330, 450)], fill=hexc("#07060a"))
    d.rectangle([300, 352, 312, 372], fill=hexc("#07060a"))
    d.rectangle([284, 400, 296, 414], fill=hexc("#e0a030"))
    tree(d, 90, 470, math.pi / 2, 90, 14, hexc("#07060a"), r)
    small(im, "some doors should stay closed", 30, hexc("#b8a8a0"), 14, "italic", 0)
    title(im, ["THE HOLLOW", "HOUR"], "serif", hexc("#c8141e"), 370, 64, glow=(120, 0, 0))
    billing(im, r, hexc("#9a8f8c"), "R", "OCTOBER 13")
    return im


def p_heist(r):
    im = grad(hexc("#0a1830"), hexc("#3a6aa0"))
    d = ImageDraw.Draw(im)
    skyline(d, 470, hexc("#0a1220"), r, hexc("#ffd27a"), 0.45)
    d.rectangle([0, 470, W, H], fill=hexc("#0a1220"))
    for i, x in enumerate([130, 200, 270]):
        person(d, x, 520, 190 - abs(i - 1) * 18, hexc("#05080f"), 2 if i == 1 else 0)
    title(im, ["BLUE HOUR"], "sans", hexc("#ffffff"), 40, 62)
    small(im, "one city. one night. one shot.", 112, hexc("#cfe0ff"), 14, "narrow", 0)
    billing(im, r, hexc("#9fb2cc"), "PG-13", "SUMMER")
    return im


def p_space(r):
    im = grad(hexc("#02030a"), hexc("#10183a"))
    d = ImageDraw.Draw(im)
    stars(d, r, 260)
    d.ellipse([-120, 260, 300, 680], fill=hexc("#c86a2a"))
    for k in range(9):
        y0 = 300 + k * 38
        d.arc([-120, 260, 300, 680], 200 + k * 3, 340 - k * 3, fill=hexc("#a8501e"), width=6)
    d.ellipse([-210, 430, 390, 520], outline=hexc("#e8c890"), width=5)
    d.polygon([(260, 200), (330, 230), (260, 240)], fill=hexc("#e8eef8"))
    d.line([(255, 222), (205, 232)], fill=hexc("#7ad0ff"), width=3)
    title(im, ["SKYBREAKER"], "cond", hexc("#e8eef8"), 50, 60, shadow=None, glow=(40, 120, 255))
    small(im, "the edge of the map is not the end", 118, hexc("#8aa0d0"), 14, "narrow", 0)
    billing(im, r, hexc("#7f8ab0"), "PG-13", "NOW PLAYING")
    return im


def p_western(r):
    im = grad(hexc("#f6c15a"), hexc("#d2552a"))
    d = ImageDraw.Draw(im)
    d.ellipse([110, 210, 295, 395], fill=hexc("#fff0b0"))
    d.polygon([(0, 420), (60, 360), (140, 360), (170, 420)], fill=hexc("#6a2418"))
    d.polygon([(250, 420), (300, 330), (390, 330), (405, 360), (405, 420)], fill=hexc("#6a2418"))
    d.rectangle([0, 420, W, H], fill=hexc("#3a140e"))
    cx = 70
    d.rectangle([cx - 8, 330, cx + 8, 470], fill=hexc("#1a0a08"))
    d.rectangle([cx - 34, 370, cx - 24, 410], fill=hexc("#1a0a08"))
    d.rectangle([cx - 34, 400, cx - 8, 410], fill=hexc("#1a0a08"))
    d.rectangle([cx + 24, 350, cx + 34, 395], fill=hexc("#1a0a08"))
    d.rectangle([cx + 8, 385, cx + 34, 395], fill=hexc("#1a0a08"))
    person(d, 260, 500, 200, hexc("#1a0a08"), 2)
    d.polygon([(220, 316), (300, 316), (285, 304), (235, 304)], fill=hexc("#1a0a08"))
    title(im, ["HIGH", "DESERT"], "serif_c", hexc("#3a140e"), 36, 70, shadow=hexc("#f8dc8c"))
    billing(im, r, hexc("#d8a080"), "PG-13", "COMING SOON")
    return im


def p_action(r):
    im = grad(hexc("#1a0c04"), hexc("#0a0a0a"))
    burst(im, 202, 330, 130, hexc("#fff4c0"), hexc("#e0501a"), 26, r)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 470, W, H], fill=hexc("#0a0a0a"))
    d.polygon([(40, 470), (60, 440), (150, 436), (175, 455), (200, 458), (205, 470)], fill=hexc("#0a0a0a"))
    person(d, 280, 500, 210, hexc("#0a0a0a"), 1)
    title(im, ["THE LONG", "RECOIL"], "sans", hexc("#ffffff"), 34, 66, shadow=hexc("#5a1000"))
    small(im, "every round counts", 182, hexc("#ffcf9a"), 15, "narrow", 0)
    billing(im, r, hexc("#a89080"), "R", "MAY 22")
    return im


def p_monster(r):
    im = grad(hexc("#2a3a2a"), hexc("#8aa890"))
    d = ImageDraw.Draw(im)
    pts = [(60, 470), (90, 300), (120, 250), (150, 200), (175, 170), (215, 150), (250, 165), (270, 210), (300, 260), (330, 330), (350, 470)]
    d.polygon(pts, fill=hexc("#16201a"))
    for k in range(9):
        x = 150 + k * 20
        y = 170 + int(abs(k - 3) ** 1.5 * 6)
        d.polygon([(x - 8, y + 10), (x, y - 22), (x + 8, y + 10)], fill=hexc("#16201a"))
    d.ellipse([228, 185, 244, 195], fill=hexc("#ffe25a"))
    skyline(d, 520, hexc("#0c120e"), r, hexc("#ffd27a"), 0.2)
    d.rectangle([0, 520, W, H], fill=hexc("#0c120e"))
    title(im, ["TITAN OF", "THE BAY"], "cond", hexc("#ffe25a"), 30, 64, shadow=hexc("#000000"))
    billing(im, r, hexc("#9ab0a0"), "PG-13", "JULY 4")
    return im


def p_romance(r):
    im = grad(hexc("#ff8a6a"), hexc("#5a2a6a"))
    d = ImageDraw.Draw(im)
    d.ellipse([120, 260, 285, 425], fill=hexc("#ffd8a0"))
    d.rectangle([0, 400, W, H], fill=hexc("#2a1a4a"))
    for k in range(10):
        y = 405 + k * 9
        d.line([(60 + k * 6, y), (345 - k * 6, y)], fill=hexc("#ffb890"), width=2)
    person(d, 185, 470, 150, hexc("#1a0e2a"))
    person(d, 225, 470, 162, hexc("#1a0e2a"))
    title(im, ["Paper", "Moonlight"], "italic", hexc("#fff4e8"), 60, 70, shadow=hexc("#6a2a4a"))
    small(im, "some summers last forever", 214, hexc("#ffe0d0"), 15, "italic", 0)
    billing(im, r, hexc("#d8b8d0"), "PG-13", "FEBRUARY 14")
    return im


def p_comedy(r):
    im = Image.new("RGB", (W, H), hexc("#ffd21a"))
    d = ImageDraw.Draw(im)
    for k in range(12):
        a = k / 12 * math.tau
        d.polygon([(202, 330), (202 + math.cos(a) * 500, 330 + math.sin(a) * 500), (202 + math.cos(a + 0.26) * 500, 330 + math.sin(a + 0.26) * 500)], fill=hexc("#ffbe0a"))
    d.ellipse([112, 240, 292, 420], fill=hexc("#ffffff"), outline=hexc("#111111"), width=5)
    d.ellipse([155, 290, 185, 330], fill=hexc("#111111"))
    d.ellipse([220, 290, 250, 330], fill=hexc("#111111"))
    d.arc([150, 300, 255, 390], 20, 160, fill=hexc("#111111"), width=7)
    title(im, ["DOUBLE", "PARKED"], "sans", hexc("#e8141e"), 40, 74, shadow=hexc("#111111"))
    small(im, "it's not a getaway if you can't get away", 470, hexc("#111111"), 15, "narrow", 0)
    billing(im, r, hexc("#5a4a10"), "PG", "THIS FALL")
    return im


def p_thriller(r):
    im = grad(hexc("#0a0a0c"), hexc("#1a1a20"))
    d = ImageDraw.Draw(im)
    d.ellipse([40, 200, 365, 360], fill=hexc("#e8e4dc"))
    d.ellipse([140, 205, 265, 355], fill=hexc("#3a6a7a"))
    d.ellipse([175, 245, 230, 315], fill=hexc("#050505"))
    d.ellipse([200, 250, 214, 262], fill=hexc("#ffffff"))
    d.chord([20, 150, 385, 290], 180, 360, fill=hexc("#0a0a0c"))
    d.chord([20, 270, 385, 410], 0, 180, fill=hexc("#0a0a0c"))
    for k in range(4):
        d.line([(180 + k * 14, 380), (176 + k * 15, 395)], fill=hexc("#7a0a10"), width=2)
    title(im, ["THE QUIET", "FLOOR"], "narrow", hexc("#e8e4dc"), 430, 60, shadow=None)
    small(im, "someone is always watching", 60, hexc("#8a8a94"), 15, "narrow", 0)
    billing(im, r, hexc("#7a7a84"), "R", "JANUARY 9")
    return im


def p_war(r):
    im = grad(hexc("#1a1e24"), hexc("#5a5040"))
    d = ImageDraw.Draw(im)
    for x, a in [(80, 1.2), (200, 1.7), (330, 2.0)]:
        d.polygon([(x, 600), (x + math.cos(a) * 700 - 14, 600 - math.sin(a) * 700), (x + math.cos(a) * 700 + 14, 600 - math.sin(a) * 700)], fill=hexc("#6a6450"))
    for x, y, s in [(110, 180, 1.0), (270, 140, 0.8), (320, 250, 0.6)]:
        d.polygon([(x - 40 * s, y), (x + 40 * s, y), (x + 40 * s, y + 6 * s), (x - 40 * s, y + 6 * s)], fill=hexc("#0e1014"))
        d.polygon([(x - 6 * s, y - 25 * s), (x + 6 * s, y - 25 * s), (x + 6 * s, y + 30 * s), (x - 6 * s, y + 30 * s)], fill=hexc("#0e1014"))
        d.polygon([(x - 16 * s, y - 22 * s), (x + 16 * s, y - 22 * s), (x + 16 * s, y - 18 * s), (x - 16 * s, y - 18 * s)], fill=hexc("#0e1014"))
    d.rectangle([0, 470, W, H], fill=hexc("#0e1014"))
    for x in (90, 160, 230, 300):
        person(d, x, 500, 120, hexc("#0e1014"))
        d.chord([x - 16, 500 - 124, x + 16, 500 - 100], 180, 360, fill=hexc("#0e1014"))
    title(im, ["COLD HARBOR", "LIGHTS"], "serif", hexc("#e8dcc0"), 300, 52, shadow=hexc("#000000"))
    billing(im, r, hexc("#a8a088"), "R", "DECEMBER 18")
    return im


def p_family(r):
    im = grad(hexc("#7ad0ff"), hexc("#c8f0ff"))
    d = ImageDraw.Draw(im)
    for cx, cy, s in [(80, 120, 1.0), (300, 90, 0.8), (340, 200, 0.6)]:
        for dx in (-30, 0, 30):
            d.ellipse([cx + dx * s - 30 * s, cy - 20 * s, cx + dx * s + 30 * s, cy + 20 * s], fill=hexc("#ffffff"))
    d.ellipse([-60, 470, 465, 760], fill=hexc("#5ac85a"))
    d.ellipse([120, 300, 285, 470], fill=hexc("#ff7ac0"))
    d.ellipse([160, 340, 192, 380], fill=hexc("#ffffff"))
    d.ellipse([214, 340, 246, 380], fill=hexc("#ffffff"))
    d.ellipse([170, 352, 186, 372], fill=hexc("#111111"))
    d.ellipse([222, 352, 238, 372], fill=hexc("#111111"))
    d.arc([175, 375, 235, 425], 20, 160, fill=hexc("#111111"), width=4)
    d.polygon([(140, 310), (150, 260), (170, 305)], fill=hexc("#ff7ac0"))
    d.polygon([(235, 305), (255, 260), (265, 310)], fill=hexc("#ff7ac0"))
    title(im, ["Pip & the", "Pocket Comet"], "sans", hexc("#ff3a9a"), 200, 50, shadow=hexc("#ffffff"))
    billing(im, r, hexc("#2a5a8a"), "G", "NOVEMBER 25")
    return im


def p_lighthouse(r):
    im = grad(hexc("#0a1420"), hexc("#1a3040"))
    d = ImageDraw.Draw(im)
    d.polygon([(255, 210), (405, 120), (405, 300)], fill=hexc("#3a5060"))
    d.polygon([(230, 220), (250, 220), (262, 460), (218, 460)], fill=hexc("#e8e4dc"))
    for y in (270, 330, 390):
        d.polygon([(226 - (y - 220) * 0.09, y), (254 + (y - 220) * 0.09, y), (255 + (y - 220) * 0.1, y + 25), (225 - (y - 220) * 0.1, y + 25)], fill=hexc("#b81e1e"))
    d.rectangle([224, 196, 256, 220], fill=hexc("#ffe8a0"))
    d.polygon([(220, 196), (260, 196), (240, 176)], fill=hexc("#101820"))
    d.polygon([(150, 470), (210, 450), (280, 455), (330, 470), (330, 600), (150, 600)], fill=hexc("#0a0e12"))
    for k in range(14):
        y = 470 + k * 9
        pts = [(x, y + 4 * math.sin(x * 0.06 + k)) for x in range(0, W + 10, 10)]
        d.line(pts, fill=hexc("#2a4a5a"), width=2)
    title(im, ["SALT AND", "THUNDER"], "serif_c", hexc("#e8e4dc"), 30, 62, shadow=hexc("#000000"))
    billing(im, r, hexc("#7a90a0"), "PG-13", "MARCH 6")
    return im


def p_noir(r):
    im = Image.new("RGB", (W, H), hexc("#d8d0c0"))
    d = ImageDraw.Draw(im)
    for k in range(9):
        d.polygon([(0, 80 + k * 50), (W, 20 + k * 50), (W, 44 + k * 50), (0, 104 + k * 50)], fill=hexc("#1a1a1a"))
    person(d, 202, 560, 330, hexc("#0a0a0a"), 2)
    d.polygon([(150, 248), (255, 248), (240, 228), (165, 228)], fill=hexc("#0a0a0a"))
    d.rectangle([0, 470, W, H], fill=hexc("#0a0a0a"))
    title(im, ["CROSSFIRE LANE"], "narrow", hexc("#c81e1e"), 490, 50, shadow=None)
    billing(im, r, hexc("#8a8a8a"), "R", "FRIDAY")
    return im


def p_comet(r):
    im = grad(hexc("#1a0a3a"), hexc("#ff7a4a"))
    d = ImageDraw.Draw(im)
    stars(d, r, 120, (0, 0, W, 300))
    for k in range(40):
        t = k / 40
        x, y = 330 - t * 230, 70 + t * 160
        rad = 3 + t * 16
        d.ellipse([x - rad, y - rad, x + rad, y + rad], fill=(255, int(240 - t * 60), int(200 - t * 120)))
    d.polygon([(0, 430), (90, 380), (180, 410), (260, 370), (405, 420), (405, 600), (0, 600)], fill=hexc("#1a0e24"))
    person(d, 150, 450, 80, hexc("#0a0612"))
    person(d, 175, 450, 70, hexc("#0a0612"))
    d.rectangle([100, 448, 260, 456], fill=hexc("#0a0612"))
    title(im, ["SUMMER OF", "THE COMET"], "serif", hexc("#fff4d8"), 300, 52, shadow=hexc("#3a0a2a"))
    billing(im, r, hexc("#e0b0c0"), "PG", "JUNE 12")
    return im


def p_neon(r):
    im = grad(hexc("#0a0418"), hexc("#1a0a2a"))
    d = ImageDraw.Draw(im)
    for k in range(12):
        y = 330 + k * k * 2.2
        d.line([(0, y), (W, y)], fill=hexc("#ff2a9a"), width=1)
    for k in range(-8, 9):
        d.line([(202 + k * 12, 330), (202 + k * 70, 600)], fill=hexc("#ff2a9a"), width=1)
    d.ellipse([110, 170, 295, 355], fill=hexc("#ffb21a"))
    for k in range(6):
        d.rectangle([100, 270 + k * 14, 305, 274 + k * 14 + k], fill=hexc("#0a0418"))
    d.rectangle([0, 326, W, 330], fill=hexc("#0a0418"))
    for x, s in [(120, 120), (290, 130)]:
        person(d, x, 520, s * 1.5, hexc("#05020a"))
    title(im, ["NEON WOLVES"], "cond", hexc("#2af0ff"), 50, 60, shadow=None, glow=(0, 160, 255))
    small(im, "the night belongs to the pack", 120, hexc("#ff7ad0"), 15, "narrow", 0)
    billing(im, r, hexc("#a080c0"), "R", "AUGUST 1")
    return im


def p_county(r):
    im = grad(hexc("#c8c0a8"), hexc("#8a8068"))
    d = ImageDraw.Draw(im)
    d.rectangle([0, 360, W, H], fill=hexc("#4a4030"))
    d.polygon([(170, 360), (235, 360), (405, 600), (0, 600)], fill=hexc("#2a2620"))
    for k in range(6):
        y = 380 + k * k * 7
        d.rectangle([198 - k * 2, y, 206 + k * 2, y + 6 + k * 2], fill=hexc("#e8d870"))
    for x in (40, 360):
        d.rectangle([x - 3, 250, x + 3, 380], fill=hexc("#2a2620"))
        d.rectangle([x - 30, 255, x + 30, 260], fill=hexc("#2a2620"))
    d.line([(10, 258), (395, 258)], fill=hexc("#2a2620"), width=1)
    d.rectangle([150, 330, 255, 365], fill=hexc("#2a2620"))
    d.polygon([(165, 330), (180, 312), (225, 312), (240, 330)], fill=hexc("#2a2620"))
    d.rectangle([160, 338, 175, 344], fill=hexc("#ff3a2a"))
    d.rectangle([230, 338, 245, 344], fill=hexc("#ff3a2a"))
    title(im, ["DEAD CALM", "COUNTY"], "serif", hexc("#2a2620"), 60, 62, shadow=hexc("#e8e0c8"))
    small(im, "nobody leaves town without a reason", 200, hexc("#3a3428"), 14, "italic", 0)
    billing(im, r, hexc("#d8d0b8"), "R", "SEPTEMBER 19")
    return im


POSTERS = [p_horror, p_heist, p_space, p_western, p_action, p_monster, p_romance, p_comedy,
           p_thriller, p_war, p_family, p_lighthouse, p_noir, p_comet, p_neon, p_county]


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i, fn in enumerate(POSTERS):
        im = fn(random.Random(4000 + i))
        im.save(os.path.join(OUT, "%02d_%s.png" % (i, fn.__name__[2:])))
    print("wrote %d posters to %s" % (len(POSTERS), OUT))
