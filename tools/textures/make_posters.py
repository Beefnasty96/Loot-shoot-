"""Made-up movie posters for the theater (48 films): one-sheets (27 x 40 in) with original titles,
taglines, simple flat art (silhouettes, skylines, moons, planets, bursts), a billing
block of invented names and a rating box. Nothing here is a real film.

Usage: python3 tools/textures/make_posters.py   (writes assets/textures/theater/posters: the
posters, screens/<name>.png (a wide frame of each film for the auditorium screen) and
films.json (title, genre, rating, poster, and the frame's average colour to light the room))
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

# The hand-drawn sixteen: title, genre, and where the title sits (y0, y1) so the screen
# frame (a wide band of the art) can stay clear of it.
SIXTEEN = {
    "horror": ("THE HOLLOW HOUR", "horror", "R", (370, 500)),
    "heist": ("BLUE HOUR", "crime", "PG-13", (40, 130)),
    "space": ("SKYBREAKER", "sci-fi", "PG-13", (50, 135)),
    "western": ("HIGH DESERT", "western", "PG-13", (36, 180)),
    "action": ("THE LONG RECOIL", "action", "R", (34, 200)),
    "monster": ("TITAN OF THE BAY", "monster", "PG-13", (30, 160)),
    "romance": ("PAPER MOONLIGHT", "romance", "PG-13", (60, 235)),
    "comedy": ("DOUBLE PARKED", "comedy", "PG", (40, 190)),
    "thriller": ("THE QUIET FLOOR", "thriller", "R", (430, 540)),
    "war": ("COLD HARBOR LIGHTS", "war", "R", (300, 410)),
    "family": ("PIP & THE POCKET COMET", "family", "G", (200, 300)),
    "lighthouse": ("SALT AND THUNDER", "drama", "PG-13", (30, 160)),
    "noir": ("CROSSFIRE LANE", "crime", "R", (490, 545)),
    "comet": ("SUMMER OF THE COMET", "drama", "PG", (300, 410)),
    "neon": ("NEON WOLVES", "action", "R", (50, 140)),
    "county": ("DEAD CALM COUNTY", "thriller", "R", (60, 220)),
}


# ------------------------------------------------------------------ 32 more, from art styles

def mix(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def hills(d, base, amp, col, r, waves=3, step=8):
    ph = [r.uniform(0, 6.3) for _ in range(waves)]
    fr = [r.uniform(0.008, 0.03) * (k + 1) for k in range(waves)]
    pts = [(0, H)]
    for x in range(0, W + step, step):
        y = base - sum(math.sin(x * fr[k] + ph[k]) * amp / (k + 1) for k in range(waves))
        pts.append((x, y))
    pts.append((W, H))
    d.polygon(pts, fill=col)


def mountains(d, base, col, r, peaks=4, snow=None):
    x = -60
    while x < W + 60:
        w = r.randint(120, 220)
        h = r.randint(120, 260)
        top = (x + w / 2, base - h)
        d.polygon([(x, base), top, (x + w, base)], fill=col)
        if snow:
            d.polygon([top, (top[0] - w * 0.12, top[1] + h * 0.22), (top[0] - w * 0.02, top[1] + h * 0.16), (top[0] + w * 0.12, top[1] + h * 0.24)], fill=snow)
        x += int(w * r.uniform(0.5, 0.8))


def car(d, x, y, s, col, lights=None):
    d.rectangle([x - s, y - s * 0.32, x + s, y], fill=col)
    d.polygon([(x - s * 0.55, y - s * 0.32), (x - s * 0.3, y - s * 0.62), (x + s * 0.35, y - s * 0.62), (x + s * 0.6, y - s * 0.32)], fill=col)
    for wx in (x - s * 0.6, x + s * 0.6):
        d.ellipse([wx - s * 0.2, y - s * 0.18, wx + s * 0.2, y + s * 0.22], fill=(10, 10, 12))
    if lights:
        d.polygon([(x + s, y - s * 0.24), (x + s * 4, y - s * 0.6), (x + s * 4, y + s * 0.3), (x + s, y - s * 0.1)], fill=lights)


def art_sea(im, d, r, c):
    hills(d, 380, 10, c["dark"], r, 2, 6)
    for k in range(6):
        y = 400 + k * 30
        hills(d, y, 6, mix(c["dark"], c["light"], 0.12 * (k % 2)), r, 2, 6)
    d.ellipse([250, 150, 330, 230], fill=c["light"])
    x, y = r.randint(90, 220), 392
    d.polygon([(x - 70, y), (x + 70, y), (x + 50, y + 26), (x - 55, y + 26)], fill=c["ink"])
    d.polygon([(x - 4, y), (x - 4, y - 150), (x + 70, y - 12)], fill=c["accent"])
    d.polygon([(x - 8, y), (x - 8, y - 130), (x - 70, y - 10)], fill=mix(c["accent"], c["light"], 0.4))


def art_mountain(im, d, r, c):
    d.ellipse([140, 120, 270, 250], fill=c["light"])
    mountains(d, 430, mix(c["dark"], c["top"], 0.4), r, snow=c["light"])
    mountains(d, 470, c["dark"], r, snow=None)
    d.rectangle([0, 470, W, H], fill=c["dark"])
    person(d, r.randint(120, 290), 470, 70, c["ink"], 0)


def art_desert(im, d, r, c):
    d.ellipse([60, 250, 240, 430], fill=c["light"])
    hills(d, 430, 26, mix(c["accent"], c["dark"], 0.3), r, 2)
    hills(d, 470, 18, c["dark"], r, 2)
    car(d, r.randint(110, 280), 480, 44, c["ink"])
    d.line([(0, 498), (W, 486)], fill=mix(c["dark"], c["light"], 0.3), width=3)


def art_road(im, d, r, c):
    hz = 300
    d.rectangle([0, hz, W, H], fill=c["dark"])
    d.polygon([(W / 2 - 6, hz), (W / 2 + 6, hz), (W - 20, H), (20, H)], fill=mix(c["dark"], (40, 40, 44), 0.6))
    for k in range(8):
        y0 = hz + (H - hz) * (k / 8) ** 1.6
        y1 = hz + (H - hz) * ((k + 0.5) / 8) ** 1.6
        w0, w1 = 1 + 10 * (y0 - hz) / (H - hz), 1 + 10 * (y1 - hz) / (H - hz)
        d.polygon([(W / 2 - w0, y0), (W / 2 + w0, y0), (W / 2 + w1, y1), (W / 2 - w1, y1)], fill=c["accent"])
    d.ellipse([W / 2 - 60, hz - 60, W / 2 + 60, hz + 60], fill=c["light"])
    d.rectangle([0, hz, W, hz + 4], fill=c["dark"])
    person(d, W / 2 + r.choice([-120, 120]), 500, 220, c["ink"], 2)


def art_city_day(im, d, r, c):
    skyline(d, 470, mix(c["dark"], c["top"], 0.5), r, None, 0.5)
    skyline(d, 500, c["dark"], r, c["light"], 0.32)
    d.rectangle([0, 500, W, H], fill=c["ink"])
    for i, x in enumerate(sorted(r.sample(range(80, 330), 3))):
        person(d, x, 540, 150 + 12 * (i % 2), c["ink"], 0)
    d.ellipse([290, 80, 360, 150], fill=c["light"])


def art_city_night(im, d, r, c):
    stars(d, r, 80, (0, 0, W, 250))
    skyline(d, 500, c["dark"], r, c["accent"], 0.55)
    d.rectangle([0, 500, W, H], fill=c["ink"])
    person(d, r.randint(140, 260), 560, 260, c["ink"], 1 if r.random() < 0.5 else 2)


def art_forest(im, d, r, c):
    d.ellipse([230, 110, 330, 210], fill=c["light"])
    for k in range(14):
        x = r.randint(-20, W + 20)
        tree(d, x, H - 90, math.pi / 2 + r.uniform(-0.08, 0.08), r.randint(80, 150), r.randint(10, 18), mix(c["dark"], c["ink"], k / 14), r)
    d.rectangle([0, H - 100, W, H], fill=c["ink"])
    for _ in range(3):
        x, y = r.randint(60, 340), r.randint(380, 470)
        d.ellipse([x, y, x + 6, y + 4], fill=c["accent"])
        d.ellipse([x + 12, y, x + 18, y + 4], fill=c["accent"])


def art_snow(im, d, r, c):
    mountains(d, 420, mix(c["dark"], c["top"], 0.3), r, snow=(250, 250, 255))
    hills(d, 450, 20, c["light"], r, 2)
    d.polygon([(250, 450), (250, 405), (290, 375), (330, 405), (330, 450)], fill=c["ink"])
    d.rectangle([280, 420, 292, 434], fill=c["accent"])
    for _ in range(220):
        x, y = r.uniform(0, W), r.uniform(0, H)
        d.ellipse([x, y, x + 2.5, y + 2.5], fill=(255, 255, 255))
    person(d, r.randint(70, 180), 500, 120, c["ink"], 2)


def art_underwater(im, d, r, c):
    for k in range(7):
        x = r.randint(0, W)
        d.polygon([(x, 0), (x + 30, 0), (x + 130, H), (x + 80, H)], fill=mix(c["top"], c["light"], 0.18))
    hills(d, 520, 20, c["dark"], r, 3)
    for _ in range(8):
        x = r.randint(0, W)
        for k in range(10):
            d.ellipse([x + math.sin(k) * 8, 520 - k * 18, x + 10 + math.sin(k) * 8, 532 - k * 18], fill=mix(c["dark"], c["accent"], 0.5))
    x, y = r.randint(120, 280), r.randint(260, 360)
    d.ellipse([x - 40, y - 20, x + 40, y + 20], fill=c["ink"])
    d.rectangle([x - 6, y - 40, x + 6, y - 18], fill=c["ink"])
    d.ellipse([x + 16, y - 6, x + 28, y + 6], fill=c["accent"])
    for k in range(12):
        bx, by = x + r.randint(-60, 60), y - 30 - k * 14
        d.ellipse([bx, by, bx + 6, by + 6], outline=c["light"], width=1)


def art_jungle(im, d, r, c):
    d.ellipse([150, 140, 260, 250], fill=c["light"])
    base = 470
    for k in range(5):
        w = 230 - k * 40
        d.rectangle([W / 2 - w / 2, base - (k + 1) * 34, W / 2 + w / 2, base - k * 34], fill=mix(c["dark"], c["accent"], 0.25 + 0.05 * k))
    d.rectangle([W / 2 - 14, base - 40, W / 2 + 14, base], fill=c["ink"])
    for _ in range(26):
        x, y = r.choice([r.uniform(-40, 80), r.uniform(320, 440)]), r.uniform(0, H)
        a = r.uniform(0, math.tau)
        d.polygon([(x, y), (x + math.cos(a) * 90, y + math.sin(a) * 90), (x + math.cos(a + 0.4) * 60, y + math.sin(a + 0.4) * 60)], fill=c["dark"])
    d.rectangle([0, base, W, H], fill=c["ink"])
    person(d, W / 2 + 90, base + 40, 120, c["ink"], 0)


def art_space(im, d, r, c):
    stars(d, r, 300)
    R = r.randint(140, 220)
    cx, cy = r.choice([60, 345]), r.randint(380, 520)
    d.ellipse([cx - R, cy - R, cx + R, cy + R], fill=c["accent"])
    d.ellipse([cx - R + 20, cy - R + 10, cx + R - 30, cy + R - 40], fill=mix(c["accent"], c["light"], 0.25))
    d.ellipse([260, 120, 300, 160], fill=c["light"])
    x, y = r.randint(130, 260), r.randint(250, 330)
    d.polygon([(x, y - 40), (x + 14, y), (x + 6, y + 30), (x - 6, y + 30), (x - 14, y)], fill=(235, 238, 245))
    d.polygon([(x - 6, y + 30), (x + 6, y + 30), (x, y + 70)], fill=c["light"])


def art_robot(im, d, r, c):
    burst(im, W / 2, 330, 120, c["light"], c["top"], 20, r)
    d = ImageDraw.Draw(im)
    d.rounded_rectangle([W / 2 - 90, 220, W / 2 + 90, 400], 24, fill=c["ink"])
    for s_ in (-1, 1):
        d.ellipse([W / 2 + s_ * 45 - 22, 270, W / 2 + s_ * 45 + 22, 314], fill=c["accent"])
    d.rectangle([W / 2 - 50, 350, W / 2 + 50, 362], fill=c["accent"])
    d.line([(W / 2, 220), (W / 2, 170)], fill=c["ink"], width=6)
    d.ellipse([W / 2 - 12, 158, W / 2 + 12, 182], fill=c["accent"])
    d.rectangle([0, 470, W, H], fill=c["dark"])
    d.polygon([(W / 2 - 120, 470), (W / 2 - 70, 400), (W / 2 + 70, 400), (W / 2 + 120, 470)], fill=c["ink"])


def art_sports(im, d, r, c):
    d.rectangle([0, 330, W, H], fill=c["accent"])
    for k in range(7):
        y = 340 + k * 28
        d.line([(0, y), (W, y)], fill=mix(c["accent"], (255, 255, 255), 0.6), width=2)
    for k in range(40):
        x, y = r.uniform(0, W), r.uniform(150, 320)
        d.ellipse([x, y, x + 10, y + 10], fill=mix(c["dark"], c["light"], r.random() * 0.3))
    for x in (120, 290):
        d.rectangle([x - 3, 120, x + 3, 330], fill=c["light"])
        d.rectangle([x - 40, 110, x + 40, 126], fill=c["light"])
    person(d, W / 2, 540, 250, c["ink"], 0)
    d.ellipse([W / 2 + 40, 300, W / 2 + 74, 322], fill=(120, 60, 30))


def art_animal(im, d, r, c):
    d.ellipse([-80, 380, 485, 760], fill=c["accent"])
    cx, cy = W / 2, 330
    body = c["ink"] if c.get("ink_animal") is None else c["ink_animal"]
    d.ellipse([cx - 90, cy - 80, cx + 90, cy + 90], fill=body)
    for s_ in (-1, 1):
        d.polygon([(cx + s_ * 40, cy - 60), (cx + s_ * 85, cy - 140), (cx + s_ * 90, cy - 40)], fill=body)
        d.ellipse([cx + s_ * 38 - 18, cy - 20, cx + s_ * 38 + 18, cy + 16], fill=(255, 255, 255))
        d.ellipse([cx + s_ * 38 - 8, cy - 10, cx + s_ * 38 + 8, cy + 8], fill=(20, 20, 20))
    d.ellipse([cx - 14, cy + 20, cx + 14, cy + 40], fill=(30, 20, 20))
    d.arc([cx - 30, cy + 26, cx + 30, cy + 66], 20, 160, fill=(30, 20, 20), width=4)
    for _ in range(30):
        x, y = r.uniform(0, W), r.uniform(0, 250)
        d.ellipse([x, y, x + 5, y + 5], fill=c["light"])


def art_musical(im, d, r, c):
    for k, x in enumerate((40, 200, 360)):
        g = Image.new("RGBA", im.size, (0, 0, 0, 0))
        ImageDraw.Draw(g).polygon([(x - 8, 0), (x + 8, 0), (W / 2 + 120 * (k - 1) + 80, 520), (W / 2 + 120 * (k - 1) - 80, 520)], fill=c["light"] + (70,))
        im.paste(g, (0, 0), g)
    d = ImageDraw.Draw(im)
    d.rectangle([0, 500, W, H], fill=c["accent"])
    d.rectangle([0, 492, W, 502], fill=mix(c["accent"], (255, 255, 255), 0.4))
    person(d, W / 2, 500, 230, c["ink"], 2)
    d.line([(W / 2 + 70, 330), (W / 2 + 70, 500)], fill=c["ink"], width=4)
    d.ellipse([W / 2 + 60, 316, W / 2 + 80, 338], fill=c["ink"])
    for x in (0, W - 70):
        d.rectangle([x, 0, x + 70, 500], fill=mix(c["accent"], c["ink"], 0.4))


def art_disaster(im, d, r, c):
    hills(d, 470, 16, c["dark"], r)
    if r.random() < 0.5:
        d.polygon([(110, 470), (200, 250), (230, 250), (320, 470)], fill=c["ink"])
        burst(im, 215, 245, 60, c["light"], c["accent"], 16, r)
        d = ImageDraw.Draw(im)
        for _ in range(30):
            x, y = 215 + r.uniform(-120, 120), r.uniform(60, 240)
            d.ellipse([x - 20, y - 20, x + 20, y + 20], fill=mix(c["dark"], c["top"], r.random()))
    else:
        for k in range(18):
            y = 120 + k * 20
            w = 140 - k * 7
            d.ellipse([W / 2 - w + math.sin(k) * 10, y, W / 2 + w + math.sin(k) * 10, y + 26], fill=mix(c["ink"], c["top"], 0.25))
    skyline(d, 520, c["ink"], r, None, 0.12)
    d.rectangle([0, 520, W, H], fill=c["ink"])
    car(d, 300, 545, 30, c["ink"], c["light"])


def art_spy(im, d, r, c):
    cx, cy = W / 2, 320
    for k in range(6, 0, -1):
        d.ellipse([cx - k * 34, cy - k * 34, cx + k * 34, cy + k * 34], fill=c["accent"] if k % 2 else c["top"])
    person(d, cx, cy + 200, 300, c["ink"], 1)
    d.line([(0, cy), (W, cy)], fill=c["light"], width=2)
    d.line([(cx, 80), (cx, 560)], fill=c["light"], width=2)


ARTS = {"sea": art_sea, "mountain": art_mountain, "desert": art_desert, "road": art_road, "city_day": art_city_day,
        "city_night": art_city_night, "forest": art_forest, "snow": art_snow, "underwater": art_underwater, "jungle": art_jungle,
        "space": art_space, "robot": art_robot, "sports": art_sports, "animal": art_animal, "musical": art_musical,
        "disaster": art_disaster, "spy": art_spy}

# slug, title lines, tagline, art, genre, colours (top, bottom, dark, light, accent, ink, title), font, title at top?, rating, date
FILMS = [
    ("gravel_saints", ["GRAVEL", "SAINTS"], "the road doesn't forgive", "road", "drama", ("#f2a65a", "#5a2440", "#2a1420", "#ffe6a8", "#ffd060", "#120a10", "#fff2dc"), "serif_c", True, "R", "APRIL 3"),
    ("tin_orchard", ["THE TIN", "ORCHARD"], "he was built to pick apples", "robot", "family", ("#9fd4c8", "#f6e6b0", "#4a6a50", "#fffbe0", "#e85a3a", "#2a3a34", "#e85a3a"), "sans", True, "PG", "MARCH 20"),
    ("beneath_kelp", ["BENEATH", "THE KELP"], "the ocean keeps what it takes", "underwater", "thriller", ("#0a5a6a", "#02121a", "#032a26", "#9ff0ff", "#ffb030", "#010a0c", "#d8fbff"), "cond", True, "PG-13", "JUNE 26"),
    ("snowblind_pass", ["SNOWBLIND", "PASS"], "forty miles. no road. no way back.", "snow", "thriller", ("#6a7a9a", "#dfe6f0", "#3a4660", "#ffffff", "#ffb040", "#101420", "#14203a"), "narrow", True, "R", "JANUARY 16"),
    ("backlot_bandits", ["BACKLOT", "BANDITS"], "lights. camera. getaway.", "city_day", "comedy", ("#7ac8ff", "#fff0c0", "#3a5a8a", "#ffe066", "#ff3a3a", "#1a2238", "#ff3a3a"), "sans", True, "PG", "AUGUST 14"),
    ("hex_holler", ["HEX &", "HOLLER"], "don't follow the lantern", "forest", "horror", ("#1a2a1a", "#020402", "#0a140a", "#e8f0c0", "#ff3020", "#010201", "#c8f040"), "serif", False, "R", "OCTOBER 30"),
    ("orbital_drift", ["ORBITAL", "DRIFT"], "nine hundred miles up. no one coming.", "space", "sci-fi", ("#04060e", "#141c3a", "#0a0e1c", "#fff6e0", "#3a7ad0", "#000000", "#e8f0ff"), "cond", True, "PG-13", "NOVEMBER 7"),
    ("copper_crown", ["THE COPPER", "CROWN"], "the jungle remembers", "jungle", "adventure", ("#f0b050", "#1a4a2a", "#123a1c", "#fff2c0", "#b87a30", "#061a0c", "#ffd27a"), "serif", True, "PG-13", "JULY 18"),
    ("fourth_down", ["FOURTH DOWN", "FOREVER"], "one play. one town. one shot.", "sports", "sports", ("#1a2a5a", "#3a6ad0", "#0a142a", "#ffffff", "#2a8a3a", "#0a0e1a", "#ffd030"), "sans", True, "PG", "SEPTEMBER 12"),
    ("whisker_patrol", ["WHISKER", "PATROL"], "small paws. big trouble.", "animal", "family", ("#7ad0ff", "#d8f4ff", "#3a8acf", "#ffffff", "#7ac850", "#e88a2a", "#ff5a9a"), "sans", True, "G", "MAY 29"),
    ("marquee_hearts", ["Marquee", "Hearts"], "the show must go on", "musical", "musical", ("#2a0a2a", "#6a1a3a", "#1a0618", "#fff0c8", "#a8142a", "#0a020a", "#ffd2e0"), "italic", True, "PG", "DECEMBER 4"),
    ("volcano_season", ["VOLCANO", "SEASON"], "the mountain has waited long enough", "disaster", "disaster", ("#3a1a14", "#a84020", "#1a0c08", "#fff0a0", "#ff6a1a", "#0a0604", "#ffd060"), "cond", True, "PG-13", "JULY 2"),
    ("glass_agent", ["THE GLASS", "AGENT"], "you'll never see her coming", "spy", "spy", ("#0a0a12", "#1a1a2a", "#0a0a10", "#d8e0f0", "#7a0a14", "#000000", "#e8e8f0"), "narrow", False, "PG-13", "OCTOBER 9"),
    ("static_channel", ["STATIC ON", "CHANNEL 9"], "it only broadcasts at 3:13", "city_night", "horror", ("#0a0a0a", "#1a2a2a", "#050808", "#e0ffff", "#7affd0", "#000000", "#bfffef"), "cond", False, "R", "MARCH 13"),
    ("red_mesa_run", ["RED MESA", "RUN"], "outrun the law. outrun the sun.", "desert", "action", ("#ffb060", "#e0502a", "#5a1a10", "#fff4c0", "#c83a1a", "#1a0806", "#fff4dc"), "sans", True, "R", "JUNE 5"),
    ("last_lifeguard", ["THE LAST", "LIFEGUARD"], "summer's over when he says it is", "sea", "comedy", ("#7ad8ff", "#fff0b0", "#1a6a9a", "#fff8d0", "#ff3a2a", "#0a2a40", "#ff3a2a"), "sans", True, "PG-13", "JUNE 19"),
    ("ironclad_hearts", ["IRONCLAD", "HEARTS"], "the sea gives no medals", "sea", "war", ("#3a3a4a", "#9a8a70", "#1a1a22", "#f0e0c0", "#5a5a60", "#0a0a10", "#f0e4c8"), "serif", True, "R", "NOVEMBER 11"),
    ("moonlight_diner", ["Moonlight", "Diner"], "open all night. closed for love.", "city_night", "romance", ("#1a1040", "#a03a6a", "#100820", "#fff0d0", "#ff7ab0", "#05020c", "#ffe0f0"), "italic", True, "PG-13", "FEBRUARY 12"),
    ("project_halcyon", ["PROJECT", "HALCYON"], "they gave it a heart", "robot", "sci-fi", ("#0a1a2a", "#2a6a8a", "#06121c", "#c8f4ff", "#30d0ff", "#02080e", "#c8f4ff"), "cond", False, "PG-13", "APRIL 24"),
    ("wolves_mill_creek", ["THE WOLVES OF", "MILL CREEK"], "the woods are listening", "forest", "thriller", ("#2a3a4a", "#0a1014", "#141c22", "#f0f4ff", "#ffd040", "#05080a", "#f0f4ff"), "serif_c", True, "R", "JANUARY 30"),
    ("deep_freeze", ["DEEP FREEZE", "PROTOCOL"], "trust no one below zero", "snow", "spy", ("#1a2a3a", "#8aa0c0", "#0e1620", "#eaf4ff", "#ff3a3a", "#05080c", "#eaf4ff"), "narrow", True, "PG-13", "FEBRUARY 26"),
    ("sand_dollar", ["Sand Dollar", "Summer"], "the best summers are found", "sea", "family", ("#ffd08a", "#7ad8f0", "#2a8ab0", "#fffbe8", "#ff8a5a", "#1a4a6a", "#ff6a3a"), "italic", True, "PG", "JULY 25"),
    ("storm_chasers", ["STORM", "CHASERS CLUB"], "it's only a little wind", "disaster", "comedy", ("#4a5a6a", "#c8c08a", "#2a3038", "#fff8c0", "#ffd030", "#101418", "#ffd030"), "sans", True, "PG", "MAY 8"),
    ("cul_de_sac", ["KINGS OF THE", "CUL-DE-SAC"], "the block party is war", "city_day", "comedy", ("#a8e0ff", "#f6f0d0", "#5a7a5a", "#fff8d0", "#3aa84a", "#1a2a1a", "#3aa84a"), "sans", True, "PG-13", "AUGUST 28"),
    ("astronauts_daughter", ["THE ASTRONAUT'S", "DAUGHTER"], "she's still waiting for the call", "space", "drama", ("#1a1030", "#3a2a5a", "#100a1c", "#fff6e0", "#c88a5a", "#05030a", "#fff0e0"), "serif", False, "PG", "SEPTEMBER 26"),
    ("bolt_barnaby", ["Bolt &", "Barnaby"], "a boy. a robot dog. a very long walk.", "robot", "family", ("#ffd04a", "#ff8a3a", "#c84a1a", "#fff8c8", "#3a8aff", "#4a3a6a", "#3a3aaa"), "sans", True, "G", "NOVEMBER 21"),
    ("marble_throne", ["THE MARBLE", "THRONE"], "kingdoms fall. legends don't.", "mountain", "fantasy", ("#3a2a5a", "#c8a0a0", "#1a1430", "#fff4e0", "#c8a040", "#0a0814", "#f4dca0"), "serif", True, "PG-13", "DECEMBER 18"),
    ("nine_lives_left", ["NINE LIVES", "LEFT"], "she's used eight", "spy", "action", ("#1a0a0a", "#4a0a0a", "#0a0404", "#ffe0c0", "#c81e1e", "#000000", "#ffffff"), "sans", True, "R", "MAY 15"),
    ("harbor_ghosts", ["HARBOR OF", "GHOSTS"], "the tide brings them home", "sea", "horror", ("#0a141a", "#1a2a2a", "#050a0c", "#d0f0e0", "#3a5a5a", "#000304", "#a0ffd0"), "serif", False, "R", "OCTOBER 23"),
    ("velvet_stage", ["THE VELVET", "STAGE"], "one night only. every night.", "musical", "musical", ("#100a20", "#3a1a5a", "#08040e", "#fff4d8", "#5a1aa0", "#020104", "#ffd27a"), "serif_c", True, "PG-13", "MARCH 27"),
    ("midnight_altitude", ["MIDNIGHT", "ALTITUDE"], "the summit is the easy part", "mountain", "thriller", ("#0a1020", "#2a3a5a", "#060a14", "#e8f0ff", "#ffb040", "#02040a", "#e8f0ff"), "narrow", True, "PG-13", "FEBRUARY 5"),
    ("second_string", ["SECOND", "STRING"], "nobody picked them. good.", "sports", "sports", ("#5a1a1a", "#c83a2a", "#2a0a0a", "#ffffff", "#3a8a3a", "#1a0606", "#ffffff"), "sans", True, "PG", "OCTOBER 2"),
]


def make_film(f, seed):
    slug, lines, tag, art, genre, cols, fnt, top, rating, date = f
    c = dict(zip(["top", "bottom", "dark", "light", "accent", "ink", "title"], [hexc(x) for x in cols]))
    r = random.Random(seed)
    im = grad(c["top"], c["bottom"])
    d = ImageDraw.Draw(im)
    ARTS[art](im, d, r, c)
    # Fade the sky back in behind the title, so a sun or a goalpost doesn't fight it.
    veil = Image.new("RGBA", im.size, (0, 0, 0, 0))
    vd = ImageDraw.Draw(veil)
    span = range(0, 230) if top else range(H - 260, H - 66)
    for y in span:
        t = (y / 230.0) if top else ((H - 66 - y) / 194.0)
        a = int(235 * max(0.0, 1.0 - max(0.0, t - 0.55) / 0.45)) if top else int(200 * max(0.0, 1.0 - max(0.0, t - 0.6) / 0.4))
        vd.line([(0, y), (W, y)], fill=(c["top"] if top else c["ink"]) + (a,))
    im.paste(veil, (0, 0), veil)
    d = ImageDraw.Draw(im)
    if top:
        y1 = title(im, lines, fnt, c["title"], 34, 66, shadow=mix(c["ink"], (0, 0, 0), 0.5))
        small(im, tag, y1 + 6, c["light"], 14, "narrow", 0)
        band = (34, y1 + 24)
    else:
        small(im, tag, 30, c["light"], 14, "italic", 0)
        y1 = title(im, lines, fnt, c["title"], 400, 62, shadow=mix(c["ink"], (0, 0, 0), 0.5))
        band = (400, y1)
    billing(im, r, mix(c["light"], c["bottom"], 0.35), rating, date)
    return im, band


def screen_frame(im, title_band):
    """The widest 2.39:1 band of the art clear of the title (and above the credits)."""
    h = int(W / 2.39)
    best, score = 0, -1
    for y0 in range(0, H - 70 - h, 6):
        overlap = max(0, min(y0 + h, title_band[1]) - max(y0, title_band[0]))
        s = 1000 - overlap * 4 - abs(y0 + h / 2 - 330) * 0.3
        if s > score:
            best, score = y0, s
    fr = im.crop((0, best, W, best + h)).resize((256, 107), Image.LANCZOS)
    a = fr.resize((1, 1), Image.BOX).getpixel((0, 0))
    return fr, a


if __name__ == "__main__":
    import json
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(OUT + "/screens", exist_ok=True)
    films = []
    for i, fn in enumerate(POSTERS):
        im = fn(random.Random(4000 + i))
        name = "%02d_%s" % (i, fn.__name__[2:])
        im.save(os.path.join(OUT, name + ".png"))
        t, genre, rating, band = SIXTEEN[fn.__name__[2:]]
        fr, avg = screen_frame(im, band)
        fr.save(os.path.join(OUT, "screens", name + ".png"))
        films.append({"title": t, "genre": genre, "rating": rating, "poster": name, "glow": [round(v / 255, 3) for v in avg]})
    for j, f in enumerate(FILMS):
        i = len(POSTERS) + j
        im, band = make_film(f, 5000 + j)
        name = "%02d_%s" % (i, f[0])
        im.save(os.path.join(OUT, name + ".png"))
        fr, avg = screen_frame(im, band)
        fr.save(os.path.join(OUT, "screens", name + ".png"))
        films.append({"title": " ".join(f[1]).upper(), "genre": f[4], "rating": f[8], "poster": name, "glow": [round(v / 255, 3) for v in avg]})
    with open(os.path.join(OUT, "films.json"), "w") as fh:
        json.dump(films, fh, indent=1)
    print("wrote %d posters, their screen frames and films.json to %s" % (len(films), OUT))
