"""Draws simple inventory icons for loot and ammo (transparent PNG, 64 px per square).

Usage: python3 draw_icons.py <out_dir>
Drawn at 4x and scaled down for smooth edges.
"""
import os
import sys

from PIL import Image, ImageDraw

OUT = sys.argv[1] if len(sys.argv) > 1 else "."
CELL = 64
SS = 4
os.makedirs(OUT, exist_ok=True)


def canvas(w, h):
    img = Image.new("RGBA", (w * CELL * SS, h * CELL * SS), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img)


def save(img, name):
    w, h = img.size
    img.resize((w // SS, h // SS), Image.LANCZOS).save(os.path.join(OUT, name + ".png"))
    print("icon", name)


def S(*v):
    return [x * SS for x in v]


def shaded_rect(d, box, fill, outline=(20, 20, 20, 255), r=6):
    d.rounded_rectangle(S(*box), radius=r * SS, fill=fill, outline=outline, width=2 * SS)
    x0, y0, x1, y1 = box
    hi = tuple(min(255, c + 35) for c in fill[:3]) + (255,)
    d.rounded_rectangle(S(x0 + 3, y0 + 3, x1 - 3, y0 + 3 + (y1 - y0) * 0.25), radius=r * SS, fill=hi)


# ---------------------------------------------------------------- ammo (3 cartridges)
BULLETS = {
    "fmj": ((184, 115, 51), "round"),
    "jhp": ((150, 150, 150), "hollow"),
    "jhpp": ((150, 150, 150), "hollow_p"),
    "cu_hp": ((196, 110, 60), "hollow"),
    "lswc": ((120, 122, 128), "swc"),
    "frang": ((90, 100, 130), "round"),
}
for key, (bc, shape) in BULLETS.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((14, 30, 46)):
        top = 14 + (i % 2) * 4
        d.rectangle(S(x - 6, top + 14, x + 6, 56), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)   # brass case
        d.rectangle(S(x - 6, 52, x + 6, 56), fill=(170, 130, 50))
        if shape == "round":
            d.chord(S(x - 6, top, x + 6, top + 22), 180, 360, fill=bc, outline=(60, 40, 20), width=SS)
            d.rectangle(S(x - 6, top + 11, x + 6, top + 15), fill=bc)
        elif shape.startswith("hollow"):
            d.polygon(S(x - 6, top + 15, x - 5, top + 6, x + 5, top + 6, x + 6, top + 15), fill=bc, outline=(50, 50, 50))
            d.ellipse(S(x - 3, top + 4, x + 3, top + 9), fill=(30, 30, 30))
        elif shape == "swc":
            d.rectangle(S(x - 6, top + 9, x + 6, top + 15), fill=bc)
            d.rectangle(S(x - 4, top + 3, x + 4, top + 9), fill=bc, outline=(60, 60, 60))
        if shape == "hollow_p":
            d.rectangle(S(x - 6, top + 22, x + 6, top + 24), fill=(170, 30, 30))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 9x19mm (3 short, slim straight cases)
NINES = {"9_fmj": ((184, 115, 51), "round"), "9_fmj_115": ((200, 130, 70), "round"), "9_jhpp": ((150, 150, 150), "hollow_p"),
         "9_jhp_147": ((120, 120, 125), "hollow"), "9_frang": ((90, 100, 130), "round")}
for key, (bc, shape) in NINES.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((15, 32, 49)):
        top = 18 + (i % 2) * 4
        d.rectangle(S(x - 5, top + 12, x + 5, 54), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)   # brass case
        d.rectangle(S(x - 5, 50, x + 5, 54), fill=(170, 130, 50))
        if shape == "round":
            d.chord(S(x - 5, top, x + 5, top + 18), 180, 360, fill=bc, outline=(60, 40, 20), width=SS)
            d.rectangle(S(x - 5, top + 9, x + 5, top + 13), fill=bc)
        else:
            d.polygon(S(x - 5, top + 13, x - 4, top + 5, x + 4, top + 5, x + 5, top + 13), fill=bc, outline=(50, 50, 50))
            d.ellipse(S(x - 2.5, top + 3, x + 2.5, top + 8), fill=(30, 30, 30))
        if shape == "hollow_p":
            d.rectangle(S(x - 5, top + 19, x + 5, top + 21), fill=(170, 30, 30))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- loot
img, d = canvas(1, 1)   # IFAK pouch
shaded_rect(d, (8, 12, 56, 54), (110, 115, 70, 255))
d.rectangle(S(28, 20, 36, 46), fill=(200, 30, 30)); d.rectangle(S(19, 29, 45, 37), fill=(200, 30, 30))
save(img, "ifak")

img, d = canvas(2, 1)   # car first aid kit
shaded_rect(d, (8, 10, 120, 56), (190, 40, 35, 255))
d.rectangle(S(58, 18, 70, 48), fill=(245, 245, 245)); d.rectangle(S(49, 27, 79, 39), fill=(245, 245, 245))
d.rectangle(S(54, 6, 74, 12), fill=(40, 40, 40))
save(img, "medkit")

img, d = canvas(1, 1)   # painkiller blister
shaded_rect(d, (10, 14, 54, 50), (210, 210, 215, 255), r=3)
for row in range(2):
    for col in range(4):
        cx, cy = 17 + col * 10, 24 + row * 16
        d.ellipse(S(cx - 4, cy - 4, cx + 4, cy + 4), fill=(240, 240, 240), outline=(150, 150, 160), width=SS)
save(img, "painkillers")

img, d = canvas(1, 1)   # a pint of blood, hung by its tab
shaded_rect(d, (17, 12, 47, 50), (225, 220, 214, 255), r=6)
d.rounded_rectangle(S(20, 20, 44, 47), radius=4 * SS, fill=(138, 14, 18))
d.rectangle(S(24, 27, 40, 38), fill=(238, 235, 228)); d.rectangle(S(26, 30, 38, 31), fill=(120, 30, 30)); d.rectangle(S(26, 34, 34, 35), fill=(120, 30, 30))
d.rectangle(S(29, 7, 35, 12), fill=(190, 188, 182)); d.rectangle(S(30, 50, 34, 57), fill=(150, 30, 30))
save(img, "blood_bag")

WHITE, RED, GREY = (244, 244, 242), (200, 30, 30), (120, 122, 128)


def cross(d, cx, cy, r, c=RED):
    t = r * 0.36
    d.rectangle(S(cx - t, cy - r, cx + t, cy + r), fill=c); d.rectangle(S(cx - r, cy - t, cx + r, cy + t), fill=c)


img, d = canvas(1, 1)   # a roll of gauze
shaded_rect(d, (20, 20, 56, 50), (238, 234, 222, 255), r=3)
for x in range(24, 56, 5):
    d.line(S(x, 21, x, 49), fill=(212, 206, 190), width=SS)
d.ellipse(S(8, 20, 30, 50), fill=(246, 243, 233), outline=(170, 164, 148), width=SS)
for r in (8, 5, 2):
    d.ellipse(S(19 - r, 35 - r * 1.35, 19 + r, 35 + r * 1.35), outline=(190, 184, 168), width=SS)
save(img, "bandage")

img, d = canvas(1, 1)   # a tourniquet: a loop of black strap, its windlass
d.ellipse(S(8, 12, 50, 54), outline=(30, 30, 34), width=7 * SS)
d.rectangle(S(36, 24, 58, 40), fill=(44, 44, 50), outline=(15, 15, 18), width=SS)
d.rectangle(S(40, 28, 54, 36), fill=(235, 235, 230))
d.line(S(30, 46, 58, 14), fill=(210, 120, 30), width=4 * SS)
save(img, "tourniquet")

img, d = canvas(1, 1)   # clotting gauze: a foil packet
shaded_rect(d, (12, 8, 52, 56), (96, 108, 76, 255), r=2)
d.rectangle(S(12, 8, 52, 14), fill=(74, 84, 58)); d.rectangle(S(12, 50, 52, 56), fill=(74, 84, 58))
d.rectangle(S(18, 20, 46, 32), fill=WHITE); cross(d, 32, 26, 5)
d.rectangle(S(18, 37, 46, 39), fill=(220, 222, 210)); d.rectangle(S(18, 43, 38, 45), fill=(220, 222, 210))
save(img, "hemostatic")

img, d = canvas(1, 1)   # chest seals: a clear disc with a valve, the needle under it
d.ellipse(S(8, 6, 50, 48), fill=(200, 222, 236, 220), outline=(90, 120, 140), width=2 * SS)
d.ellipse(S(22, 20, 36, 34), fill=(240, 246, 250), outline=(90, 120, 140), width=SS)
d.polygon(S(29, 20, 36, 30, 22, 30), fill=(60, 110, 160))
d.line(S(24, 58, 58, 40), fill=(170, 174, 180), width=2 * SS); d.line(S(44, 47, 58, 40), fill=(220, 120, 40), width=5 * SS)
save(img, "chest_seal")

img, d = canvas(2, 1)   # a rolled splint
shaded_rect(d, (34, 14, 120, 50), (222, 120, 44, 255), r=3)
d.rectangle(S(34, 29, 120, 35), fill=(70, 96, 150))
d.ellipse(S(8, 12, 46, 52), fill=(232, 136, 62), outline=(120, 60, 20), width=2 * SS)
for r in (13, 8, 3):
    d.ellipse(S(27 - r, 32 - r, 27 + r, 32 + r), outline=(70, 96, 150), width=2 * SS)
save(img, "splint")

img, d = canvas(2, 1)   # surgery kit: an open roll with steel tools
shaded_rect(d, (6, 8, 122, 56), (44, 92, 96, 255), r=4)
d.rectangle(S(6, 38, 122, 56), fill=(34, 74, 78))
for i, x in enumerate((20, 38, 56, 74)):
    d.rectangle(S(x - 2, 14, x + 2, 46), fill=(206, 210, 214), outline=(90, 94, 100))
    if i % 2:
        d.ellipse(S(x - 6, 40, x + 1, 50), outline=(206, 210, 214), width=2 * SS); d.ellipse(S(x - 1, 40, x + 6, 50), outline=(206, 210, 214), width=2 * SS)
    else:
        d.polygon(S(x - 2, 14, x + 3, 10, x + 3, 22, x - 2, 22), fill=(226, 230, 234))
d.rectangle(S(90, 18, 114, 42), fill=WHITE); cross(d, 102, 30, 9)
save(img, "surgical_kit")

img, d = canvas(1, 1)   # a bag of saline
shaded_rect(d, (17, 10, 47, 50), (214, 230, 240, 235), r=6)
d.rounded_rectangle(S(20, 22, 44, 47), radius=4 * SS, fill=(178, 210, 232, 240))
d.rectangle(S(23, 18, 41, 30), fill=WHITE); d.rectangle(S(25, 21, 39, 23), fill=(40, 90, 160)); d.rectangle(S(25, 26, 34, 27), fill=(40, 90, 160))
d.ellipse(S(29, 5, 35, 11), outline=(140, 150, 160), width=SS); d.rectangle(S(30, 50, 34, 58), fill=(190, 205, 215))
save(img, "saline")

img, d = canvas(2, 2)   # a medic's bag
shaded_rect(d, (8, 32, 120, 116), (176, 40, 34, 255), r=10)
d.arc(S(40, 10, 88, 54), 180, 360, fill=(40, 40, 44), width=6 * SS)
d.rectangle(S(8, 58, 120, 62), fill=(120, 24, 20))
for x in (26, 102):
    d.rectangle(S(x - 4, 32, x + 4, 116), fill=(36, 36, 40))
d.ellipse(S(44, 66, 84, 106), fill=WHITE); cross(d, 64, 86, 14)
save(img, "medic_bag")


def bottle(name, body, cap, band):
    img, d = canvas(1, 1)
    d.rounded_rectangle(S(17, 20, 47, 56), radius=4 * SS, fill=body, outline=(60, 60, 64), width=SS)
    d.rectangle(S(19, 9, 45, 20), fill=cap, outline=(60, 60, 64), width=SS)
    for x in range(22, 45, 4):
        d.line(S(x, 10, x, 19), fill=(120, 120, 124), width=SS)
    d.rectangle(S(17, 28, 47, 48), fill=WHITE); d.rectangle(S(17, 28, 47, 35), fill=band)
    d.rectangle(S(21, 39, 43, 41), fill=GREY); d.rectangle(S(21, 44, 36, 45), fill=GREY)
    save(img, name)


bottle("ibuprofen", (232, 232, 228), (240, 240, 238), (214, 92, 30))
bottle("caffeine", (60, 50, 44), (30, 30, 32), (236, 190, 40))


def injector(name, body, tip, label):
    img, d = canvas(1, 1)
    d.line(S(12, 52, 52, 12), fill=(40, 40, 44), width=13 * SS)
    d.line(S(13, 51, 51, 13), fill=body, width=10 * SS)
    d.line(S(23, 41, 41, 23), fill=label, width=10 * SS)
    d.line(S(8, 56, 15, 49), fill=tip, width=8 * SS)
    d.line(S(48, 16, 56, 8), fill=(70, 74, 84), width=8 * SS)
    save(img, name)


injector("morphine", (206, 206, 200), (150, 30, 30), (240, 232, 200))
injector("epinephrine", (244, 210, 60), (230, 110, 30), (248, 248, 246))

img, d = canvas(1, 2)   # water bottle
d.rounded_rectangle(S(18, 30, 46, 120), radius=8 * SS, fill=(120, 170, 220, 210), outline=(40, 70, 110), width=2 * SS)
d.rectangle(S(25, 16, 39, 30), fill=(120, 170, 220, 210), outline=(40, 70, 110), width=SS)
d.rectangle(S(24, 8, 40, 16), fill=(30, 90, 170))
d.rectangle(S(18, 60, 46, 84), fill=(240, 240, 240)); d.rectangle(S(18, 68, 46, 76), fill=(40, 120, 200))
save(img, "water")

img, d = canvas(1, 1)   # canned beans
d.rectangle(S(14, 12, 50, 54), fill=(170, 170, 175), outline=(70, 70, 75), width=2 * SS)
d.rectangle(S(14, 20, 50, 46), fill=(170, 60, 30)); d.ellipse(S(24, 26, 40, 40), fill=(230, 200, 140))
save(img, "beans")

img, d = canvas(1, 1)   # cash roll
d.rounded_rectangle(S(10, 20, 54, 46), radius=12 * SS, fill=(95, 140, 85), outline=(40, 70, 40), width=2 * SS)
d.rectangle(S(28, 18, 36, 48), fill=(210, 180, 60))
save(img, "cash")

img, d = canvas(1, 1)   # gold bar
d.polygon(S(8, 46, 16, 22, 48, 22, 56, 46), fill=(225, 180, 50), outline=(130, 90, 10))
d.polygon(S(16, 22, 48, 22, 44, 28, 20, 28), fill=(250, 215, 100))
save(img, "gold")

img, d = canvas(1, 1)   # classified folder
shaded_rect(d, (8, 14, 56, 52), (205, 175, 110, 255), r=2)
d.rectangle(S(8, 30, 56, 37), fill=(180, 30, 30))
save(img, "docs")

img, d = canvas(2, 1)   # graphics card
shaded_rect(d, (6, 14, 122, 50), (45, 48, 52, 255), r=3)
for cx in (40, 88):
    d.ellipse(S(cx - 15, 17, cx + 15, 47), fill=(25, 25, 28), outline=(90, 90, 95), width=SS)
    d.ellipse(S(cx - 4, 28, cx + 4, 36), fill=(90, 90, 95))
d.rectangle(S(12, 50, 100, 55), fill=(200, 160, 50))
save(img, "gpu")

img, d = canvas(3, 2)   # laptop
d.polygon(S(40, 18, 152, 18, 156, 82, 36, 82), fill=(70, 72, 78), outline=(20, 20, 20))
d.rectangle(S(46, 24, 146, 76), fill=(40, 70, 110))
d.polygon(S(20, 86, 172, 86, 182, 110, 10, 110), fill=(95, 97, 103), outline=(20, 20, 20))
for r in range(3):
    d.rectangle(S(36 + r * 4, 90 + r * 6, 156 - r * 4, 93 + r * 6), fill=(60, 62, 66))
save(img, "laptop")

# ---------------------------------------------------------------- 5.56 NATO (3 slim bottlenecked cartridges)
TIPS = {"m193": None, "m855": (60, 140, 60), "m856": (220, 110, 30)}
for key, tip in TIPS.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((16, 32, 48)):
        top = 6 + (i % 2) * 4
        # case body, shoulder, neck
        d.rectangle(S(x - 5, top + 24, x + 5, 58), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)
        d.polygon(S(x - 5, top + 24, x + 5, top + 24, x + 3, top + 19, x - 3, top + 19), fill=(205, 165, 70), outline=(90, 70, 20))
        d.rectangle(S(x - 3, top + 14, x + 3, top + 19), fill=(205, 165, 70))
        d.rectangle(S(x - 5, 54, x + 5, 58), fill=(170, 130, 50))
        # copper bullet: long ogive
        d.polygon(S(x - 3, top + 14, x + 3, top + 14, x + 2, top + 6, x, top, x - 2, top + 6), fill=(184, 115, 51), outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - 2, top + 6, x + 2, top + 6, x, top), fill=tip)
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 12 gauge (3 shotshells: plastic hull, brass head)
SHELLS = {"00_buck": ((175, 30, 30), "buck"), "00_rr": ((40, 65, 140), "buck"), "1_buck": ((35, 110, 55), "buck"),
          "4_buck": ((215, 165, 30), "buck"), "slug": ((30, 30, 30), "slug")}
for key, (hc, kind) in SHELLS.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((15, 32, 49)):
        top = 6 + (i % 2) * 5
        hi = tuple(min(255, c + 45) for c in hc)
        d.rounded_rectangle(S(x - 7, top, x + 7, 46), radius=2 * SS, fill=hc, outline=(25, 15, 15), width=SS)   # hull
        d.rectangle(S(x - 4, top + 3, x - 2, 44), fill=hi)                                                    # shine
        d.rectangle(S(x - 7, 44, x + 7, 58), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)              # brass head
        d.rectangle(S(x - 8, 55, x + 8, 58), fill=(170, 130, 50))                                              # rim
        if kind == "slug":
            d.ellipse(S(x - 5, top - 3, x + 5, top + 5), fill=(120, 122, 128), outline=(60, 60, 60))           # the slug's nose
        else:
            for k in range(6):                                                                                 # crimp star
                d.line(S(x, top + 3, x + (6 if k % 2 else -6) * (1 if k < 3 else 0.5), top + (1 if k % 3 else 4)), fill=(30, 15, 15), width=SS)
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- .308 Win (2 long, fat bottlenecked cartridges)
THREES = {"308_m80": ((184, 115, 51), None, False), "308_m118lr": ((184, 115, 51), None, True),
          "308_168_smk": ((190, 120, 55), None, True), "308_sp_150": ((184, 115, 51), (150, 150, 155), False),
          "308_m61_ap": ((184, 115, 51), (25, 25, 25), False)}
for key, (bc, tip, hollow) in THREES.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((21, 43)):
        top = 3 + i * 4
        d.rectangle(S(x - 7, top + 25, x + 7, 60), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)        # case body
        d.polygon(S(x - 7, top + 25, x + 7, top + 25, x + 4, top + 20, x - 4, top + 20), fill=(205, 165, 70), outline=(90, 70, 20))
        d.rectangle(S(x - 4, top + 15, x + 4, top + 20), fill=(205, 165, 70))                               # neck
        d.rectangle(S(x - 7, 56, x + 7, 60), fill=(170, 130, 50))
        d.polygon(S(x - 4, top + 15, x + 4, top + 15, x + 3, top + 6, x, top, x - 3, top + 6), fill=bc, outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - 2.4, top + 5, x + 2.4, top + 5, x, top), fill=tip)
        if hollow:
            d.ellipse(S(x - 1, top - 0.5, x + 1, top + 1.5), fill=(40, 30, 20))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- .30-06 (2 long bottlenecked cartridges, longer than .308)
THIRTIES = {"3006_m2": ((184, 115, 51), None, False), "3006_m2_ap": ((184, 115, 51), (25, 25, 25), False),
            "3006_m72": ((190, 120, 55), None, False), "3006_sp_150": ((184, 115, 51), (150, 150, 155), False),
            "3006_sp_180": ((175, 108, 48), (150, 150, 155), False)}
for key, (bc, tip, hollow) in THIRTIES.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((21, 43)):
        top = 1 + i * 3
        d.rectangle(S(x - 6.5, top + 23, x + 6.5, 62), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)      # case body
        d.polygon(S(x - 6.5, top + 23, x + 6.5, top + 23, x + 4, top + 18.5, x - 4, top + 18.5), fill=(205, 165, 70), outline=(90, 70, 20))
        d.rectangle(S(x - 4, top + 13, x + 4, top + 18.5), fill=(205, 165, 70))                            # neck
        d.rectangle(S(x - 6.5, 58.5, x + 6.5, 62), fill=(170, 130, 50))
        d.polygon(S(x - 4, top + 13, x + 4, top + 13, x + 3, top + 5, x, top, x - 3, top + 5), fill=bc, outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - 2.4, top + 4.5, x + 2.4, top + 4.5, x, top), fill=tip)
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 7.92x57 Mauser (2 long bottlenecked cartridges, rimless)
MAUSERS = {"792_ss": ((184, 115, 51), None, False), "792_smk": ((184, 115, 51), None, True), "792_sp_196": ((175, 108, 48), (150, 150, 155), False)}
for key, (bc, tip, core) in MAUSERS.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((21, 43)):
        top = 2 + i * 3
        d.rectangle(S(x - 6.2, top + 22, x + 6.2, 62), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)      # case body
        d.polygon(S(x - 6.2, top + 22, x + 6.2, top + 22, x + 4, top + 18, x - 4, top + 18), fill=(205, 165, 70), outline=(90, 70, 20))
        d.rectangle(S(x - 4, top + 12, x + 4, top + 18), fill=(205, 165, 70))                            # neck
        d.rectangle(S(x - 6.2, 58.5, x + 6.2, 62), fill=(170, 130, 50))
        d.polygon(S(x - 4, top + 12, x + 4, top + 12, x + 3, top + 5, x, top, x - 3, top + 5), fill=bc, outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - 2.4, top + 4.5, x + 2.4, top + 4.5, x, top), fill=tip)
        if core:
            d.rectangle(S(x - 4, top + 10.5, x + 4, top + 12), fill=(30, 30, 30))     # the black ring: steel core
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 7.62x39 (3 tapered, lacquered steel cases)
SEVENS = {"762_ps": ((150, 110, 70), None), "762_m67": ((184, 115, 51), None), "762_ap": ((150, 110, 70), (25, 25, 25)),
          "762_us": ((150, 110, 70), (30, 120, 60)), "762_sp": ((184, 115, 51), (150, 150, 155))}
for key, (bc, tip) in SEVENS.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((16, 32, 48)):
        top = 6 + (i % 2) * 4
        lac = (95, 100, 70)                        # lacquered steel, the Soviet green-grey
        d.polygon(S(x - 6, 58, x + 6, 58, x + 5, top + 24, x - 5, top + 24), fill=lac, outline=(40, 42, 28))   # tapered body
        d.polygon(S(x - 5, top + 24, x + 5, top + 24, x + 3, top + 20, x - 3, top + 20), fill=lac, outline=(40, 42, 28))
        d.rectangle(S(x - 3, top + 14, x + 3, top + 20), fill=lac)
        d.rectangle(S(x - 6, 55, x + 6, 58), fill=(70, 74, 52))
        d.polygon(S(x - 3, top + 14, x + 3, top + 14, x + 2.5, top + 6, x, top + 1, x - 2.5, top + 6), fill=bc, outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - 1.8, top + 5, x + 1.8, top + 5, x, top + 1), fill=tip)
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 7.92x33 Kurz (3 short bottlenecked cartridges)
KURZ = {"792k_pp43": ((150, 110, 70), True), "792k_fmj_124": ((184, 115, 51), False), "792k_sp_125": ((184, 115, 51), False)}
for key, (bc, steel) in KURZ.items():
    img, d = canvas(1, 1)
    case = (95, 100, 70) if steel else (205, 165, 70)          # wartime: lacquered steel
    edge = (40, 42, 28) if steel else (90, 70, 20)
    for i, x in enumerate((16, 32, 48)):
        top = 12 + (i % 2) * 4
        d.rectangle(S(x - 6, top + 22, x + 6, 58), fill=case, outline=edge, width=SS)
        d.polygon(S(x - 6, top + 22, x + 6, top + 22, x + 3.5, top + 18, x - 3.5, top + 18), fill=case, outline=edge)
        d.rectangle(S(x - 3.5, top + 13, x + 3.5, top + 18), fill=case)
        d.rectangle(S(x - 6, 55, x + 6, 58), fill=tuple(int(c * 0.8) for c in case))
        d.polygon(S(x - 3.5, top + 13, x + 3.5, top + 13, x + 2.8, top + 5, x, top, x - 2.8, top + 5), fill=bc, outline=(60, 40, 20))
        if key.endswith("sp_125"):
            d.polygon(S(x - 1.8, top + 4, x + 1.8, top + 4, x, top), fill=(150, 150, 155))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 7.62x25 Tokarev (3 bottlenecked pistol cartridges)
TOKAREV = {"762t_pst": ((184, 115, 51), True), "762t_fmj_86": ((184, 115, 51), True), "762t_jhp_85": ((150, 150, 155), False)}
for key, (bc, steel) in TOKAREV.items():
    img, d = canvas(1, 1)
    case = (95, 100, 70) if steel else (205, 165, 70)          # surplus: lacquered steel
    edge = (40, 42, 28) if steel else (90, 70, 20)
    for i, x in enumerate((16, 32, 48)):
        top = 18 + (i % 2) * 4
        d.rectangle(S(x - 5, top + 18, x + 5, 56), fill=case, outline=edge, width=SS)
        d.polygon(S(x - 5, top + 18, x + 5, top + 18, x + 3.2, top + 15, x - 3.2, top + 15), fill=case, outline=edge)
        d.rectangle(S(x - 3.2, top + 11, x + 3.2, top + 15), fill=case)
        d.rectangle(S(x - 5, 53, x + 5, 56), fill=tuple(int(c * 0.8) for c in case))
        if key.endswith("jhp_85"):
            d.polygon(S(x - 3.2, top + 11, x - 2.8, top + 4, x + 2.8, top + 4, x + 3.2, top + 11), fill=bc, outline=(50, 50, 50))
            d.ellipse(S(x - 1.6, top + 3, x + 1.6, top + 6), fill=(30, 30, 30))
        else:
            d.polygon(S(x - 3.2, top + 11, x + 3.2, top + 11, x + 2.6, top + 4, x, top, x - 2.6, top + 4), fill=bc, outline=(60, 40, 20))
        if key.endswith("pst"):
            d.rectangle(S(x - 3.2, top + 9, x + 3.2, top + 10.5), fill=(30, 30, 30))   # the black ring: steel core
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- .357 Magnum / .38 Special (3 rimmed straight cases)
WHEELGUN = {"357_jhp": ((184, 115, 51), "hollow", 38), "357_jsp": ((184, 115, 51), "soft", 38), "357_fmj": ((184, 115, 51), "flat", 38),
            "38_lrn": ((120, 115, 110), "round", 32), "38_jhpp": ((160, 160, 165), "hollow_p", 32), "38_wc": ((120, 115, 110), "wad", 32)}
for key, (bc, shape, case_len) in WHEELGUN.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((15, 32, 49)):
        base = 58
        top = base - case_len - 10 + (i % 2) * 3
        ct = top + 10                                   # case mouth
        d.rectangle(S(x - 5, ct, x + 5, base - 2), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)
        d.rectangle(S(x - 6.5, base - 3, x + 6.5, base), fill=(180, 140, 55), outline=(90, 70, 20))   # the rim
        if shape == "wad":                              # flush, flat-fronted
            d.rectangle(S(x - 5, ct - 2, x + 5, ct + 1), fill=bc, outline=(60, 50, 40))
        elif shape == "flat":
            d.polygon(S(x - 5, ct, x - 4, top + 3, x + 4, top + 3, x + 5, ct), fill=bc, outline=(60, 40, 20))
        elif shape in ("hollow", "hollow_p"):
            d.polygon(S(x - 5, ct, x - 4, top + 2, x + 4, top + 2, x + 5, ct), fill=bc, outline=(60, 40, 20))
            d.ellipse(S(x - 2.5, top + 1, x + 2.5, top + 5), fill=(30, 30, 30))
            if shape == "hollow_p":
                d.rectangle(S(x - 5, ct + 4, x + 5, ct + 6), fill=(170, 30, 30))
        else:
            d.chord(S(x - 5, top, x + 5, top + 16), 180, 360, fill=bc, outline=(60, 40, 20), width=SS)
            d.rectangle(S(x - 5, top + 8, x + 5, ct + 1), fill=bc)
            if shape == "soft":
                d.chord(S(x - 3.5, top, x + 3.5, top + 9), 180, 360, fill=(130, 125, 120))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- .44 Magnum / .44 Special, .50 AE (2 fat straight cases)
# The .44s are rimmed; the .50 AE has a rebated rim and a taper to its mouth.
BIG = {"44_jhp": ((184, 115, 51), "hollow", 36, True), "44_jsp": ((184, 115, 51), "soft", 36, True),
       "44s_lrn": ((120, 115, 110), "round", 31, True), "44s_jhp": ((160, 160, 165), "hollow", 31, True),
       "50_jhp": ((184, 115, 51), "hollow", 37, False), "50_jsp": ((184, 115, 51), "soft", 37, False)}
for key, (bc, shape, case_len, rimmed) in BIG.items():
    img, d = canvas(1, 1)
    hw = 7.0 if rimmed else 8.5
    for i, x in enumerate((19, 45)):
        base = 59
        top = base - case_len - 13 + i * 3
        ct = top + 13
        d.polygon(S(x - hw, base - 2, x + hw, base - 2, x + hw - (0 if rimmed else 1), ct, x - hw + (0 if rimmed else 1), ct), fill=(205, 165, 70),
                  outline=(90, 70, 20))
        if rimmed:
            d.rectangle(S(x - hw - 1.6, base - 3, x + hw + 1.6, base), fill=(180, 140, 55), outline=(90, 70, 20))
        else:
            d.rectangle(S(x - hw + 1.5, base - 3, x + hw - 1.5, base), fill=(180, 140, 55), outline=(90, 70, 20))
            d.line(S(x - hw, base - 4, x + hw, base - 4), fill=(90, 70, 20), width=SS)
        w = hw - (0 if rimmed else 1)
        if shape == "hollow":
            d.polygon(S(x - w, ct, x - w + 1.5, top + 2, x + w - 1.5, top + 2, x + w, ct), fill=bc, outline=(60, 40, 20))
            d.ellipse(S(x - 3.5, top, x + 3.5, top + 6), fill=(30, 30, 30))
        else:
            d.chord(S(x - w, top, x + w, top + 22), 180, 360, fill=bc, outline=(60, 40, 20), width=SS)
            d.rectangle(S(x - w, top + 11, x + w, ct + 1), fill=bc)
            if shape == "soft":
                d.chord(S(x - 4.5, top, x + 4.5, top + 11), 180, 360, fill=(130, 125, 120))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- 5.7x28mm and 4.6x30mm (4 small bottlenecked rounds)
# tip: the coloured point (SS197's blue plastic); core: a black tip for the steel loads;
# copper: a solid copper hollow point.
PDW = {"57_ss190": ((184, 115, 51), (25, 25, 25), 28, 4.2, 2.3), "57_ss197": ((184, 115, 51), (40, 90, 200), 28, 4.2, 2.3),
       "46_dm11": ((196, 130, 80), (25, 25, 25), 30, 4.4, 2.0), "46_action": ((196, 110, 60), None, 30, 4.4, 2.0),
       "46_fmj": ((184, 115, 51), None, 30, 4.4, 2.0)}
for key, (bc, tip, case_len, hw, nw) in PDW.items():
    img, d = canvas(1, 1)
    for i, x in enumerate((11, 25, 39, 53)):
        base = 58
        top = base - case_len - 14 + (i % 2) * 3
        neck = top + 14
        sh = neck + 5
        d.rectangle(S(x - hw, sh + 3, x + hw, base), fill=(205, 165, 70), outline=(90, 70, 20), width=SS)
        d.polygon(S(x - hw, sh + 3, x + hw, sh + 3, x + nw, sh, x - nw, sh), fill=(205, 165, 70), outline=(90, 70, 20))
        d.rectangle(S(x - nw, neck, x + nw, sh), fill=(205, 165, 70))
        d.rectangle(S(x - hw, base - 3, x + hw, base), fill=(170, 130, 50))
        d.polygon(S(x - nw, neck, x + nw, neck, x + nw * 0.8, top + 6, x, top, x - nw * 0.8, top + 6), fill=bc, outline=(60, 40, 20))
        if tip:
            d.polygon(S(x - nw * 0.75, top + 5.5, x + nw * 0.75, top + 5.5, x, top), fill=tip)
        if key == "46_action":
            d.ellipse(S(x - 1.2, top, x + 1.2, top + 3), fill=(30, 30, 30))
    save(img, "ammo_" + key)

# ---------------------------------------------------------------- armour plates (2x3: 10 x 12 in, shooter's cut)
# Front view: the top corners cut away for the arms; colour by material; level and
# material marked on the label. Soft IIIA is a quilted fabric panel.
from PIL import ImageFont  # noqa: E402
PLATES = {
    "plate_iiia": ((52, 54, 58), (90, 92, 98), "IIIA", "SOFT", True),
    "plate_iii": ((70, 74, 80), (120, 125, 132), "III", "STEEL", False),
    "plate_iiip": ((200, 196, 182), (230, 226, 212), "III+", "PE", False),
    "plate_iv": ((38, 38, 40), (80, 80, 84), "IV", "CERAMIC", False),
}
try:
    _font_big = ImageFont.truetype("DejaVuSans-Bold.ttf", 26 * SS)
    _font_small = ImageFont.truetype("DejaVuSans-Bold.ttf", 11 * SS)
except OSError:
    _font_big = _font_small = ImageFont.load_default()
for key, (body, edge, level, mat, soft) in PLATES.items():
    img, d = canvas(2, 3)
    W, H = 2 * CELL, 3 * CELL
    x0, y0, x1, y1 = 14, 10, W - 14, H - 10
    cut = 24
    outline = [(x0, y0 + cut), (x0 + cut, y0), (x1 - cut, y0), (x1, y0 + cut), (x1, y1 - 8), (x1 - 8, y1), (x0 + 8, y1), (x0, y1 - 8)]
    d.polygon([(x * SS, y * SS) for x, y in outline], fill=body + (255,), outline=(15, 15, 15, 255), width=3 * SS)
    inset = [(x + (4 if x < W / 2 else -4), y + (4 if y < H / 2 else -4)) for x, y in outline]
    d.line([(x * SS, y * SS) for x, y in inset + inset[:1]], fill=edge + (255,), width=2 * SS)
    if soft:
        for yy in range(y0 + 22, y1 - 6, 16):            # quilting
            d.line(S(x0 + 6, yy, x1 - 6, yy), fill=edge + (255,), width=SS)
    d.rounded_rectangle(S(W / 2 - 34, H / 2 - 8, W / 2 + 34, H / 2 + 42), radius=4 * SS, fill=(235, 232, 220, 255), outline=(20, 20, 20, 255), width=SS)
    d.text((W / 2 * SS, (H / 2 + 12) * SS), level, font=_font_big, fill=(20, 20, 20, 255), anchor="mm")
    d.text((W / 2 * SS, (H / 2 + 33) * SS), mat, font=_font_small, fill=(70, 70, 70, 255), anchor="mm")
    save(img, key)
