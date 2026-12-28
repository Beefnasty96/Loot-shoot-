"""The guns' shared finish textures: one small set that every gun's wood, steel and
polymer is drawn with (tools/weapons/apply_finishes.py maps them on).

Each is a pale, tileable detail texture that the material's colour multiplies, so one
"wood" serves walnut, birch laminate and an AK's orange shellac, and one "steel_matte"
serves parkerizing, black oxide, nitride and anodizing. The long direction of every
texture (u) runs along the barrel.

  wood          grain and pores, 512 x 128 (u: 240 mm, v: 60 mm)      + normal
  steel_blued   polished blue: faint streaks, holster wear, a few pits
  steel_matte   bead-blasted / phosphated: fine tooth                 + normal
  steel_brushed bolts, stainless, bare worn steel: strong streaks
  polymer       moulded plastic: stipple                              + normal
  bakelite      mottled swirls

Writes PNGs into assets/weapons/finish/. Re-running gives identical files.
Usage: python3 tools/weapons/make_finishes.py [out_dir]
"""
import os
import sys

import numpy as np
from PIL import Image

sys.path.insert(0, os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "textures"))
sys.argv, _argv = sys.argv[:1], sys.argv          # make_textures reads argv for its own options
from make_textures import fractal, smooth, wood_grain  # noqa: E402

sys.argv = _argv
OUT = sys.argv[1] if len(sys.argv) > 1 else os.path.join("assets", "weapons", "finish")


def save(name, rgb):
    Image.fromarray(np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB").save(os.path.join(OUT, name + ".png"))
    print("  ", name, rgb.shape[1], "x", rgb.shape[0])


def normal(name, h, strength):
    dx = (np.roll(h, -1, 1) - np.roll(h, 1, 1)) * strength
    dy = (np.roll(h, -1, 0) - np.roll(h, 1, 0)) * strength
    l = np.sqrt(dx * dx + dy * dy + 1.0)
    save(name, np.stack([-dx / l, dy / l, 1.0 / l], -1) * 0.5 + 0.5)


def grey(v, tint=(1.0, 1.0, 1.0)):
    return v[..., None] * np.array(tint)[None, None, :]


def main():
    os.makedirs(OUT, exist_ok=True)
    # Wood: grain along u. Made square, then squeezed to 4:1 so it still tiles.
    n = 512
    g = wood_grain(n, 7101, rings=18.0, wobble=1.2)
    pores = fractal(n, 0.4, 7102, sx=10.0, sy=0.4)
    fig = fractal(n, 2.6, 7103, sx=3.0, sy=1.0)
    v = 0.74 + 0.17 * g + 0.09 * fig
    v -= 0.09 * (pores > np.quantile(pores, 0.9))
    rgb = grey(v) * (1.0 - 0.1 * (1.0 - g)[..., None] * np.array([0.0, 0.5, 1.0]))      # the dark of the grain runs redder
    img = Image.fromarray(np.clip(rgb * 255.0 + 0.5, 0, 255).astype(np.uint8), "RGB").resize((512, 128), Image.LANCZOS)
    img.save(os.path.join(OUT, "wood.png"))
    print("   wood 512 x 128")
    h = np.asarray(Image.fromarray(((0.6 * g + 0.4 * (1.0 - (pores > np.quantile(pores, 0.9)))) * 255).astype(np.uint8)).resize((512, 128), Image.LANCZOS), np.float64) / 255.0
    normal("wood_n", h, 1.6)
    # Blued steel.
    n = 256
    streak = fractal(n, 0.8, 7201, sx=24.0, sy=0.2)
    fine = fractal(n, 0.2, 7202)
    wear = fractal(n, 2.6, 7203, sx=2.0, sy=0.8)
    wear = np.clip((wear - 0.7) / 0.2, 0, 1) ** 2.0
    v = 0.78 + 0.05 * (streak - 0.5) + 0.03 * (fine - 0.5)
    rgb = grey(v) + wear[..., None] * np.array([0.14, 0.13, 0.105])
    pits = fractal(n, 0.0, 7204)
    rgb[pits > np.quantile(pits, 0.992)] *= 0.72
    save("steel_blued", rgb)
    # Matte steel (parkerized, black oxide, anodized).
    n = 128
    tooth = fractal(n, 0.2, 7301)
    cloud = fractal(n, 2.4, 7302)
    save("steel_matte", grey(0.86 + 0.09 * (tooth - 0.5) + 0.05 * (cloud - 0.5)))
    normal("steel_matte_n", smooth(tooth, 1), 1.2)
    # Brushed steel.
    n = 256
    rows = fractal(n, 0.5, 7401, sx=40.0, sy=0.15)
    fine = fractal(n, 0.2, 7402)
    save("steel_brushed", grey(0.86 + 0.16 * (rows - 0.5) + 0.03 * (fine - 0.5)))
    # Polymer.
    n = 128
    stip = fractal(n, 0.7, 7501)
    save("polymer", grey(0.87 + 0.07 * (stip - 0.5)))
    normal("polymer_n", smooth(stip, 1), 2.2)
    # Bakelite.
    n = 256
    w1 = fractal(n, 3.0, 7601, sx=2.0, sy=0.7)
    w2 = fractal(n, 2.2, 7602)
    y, x = np.mgrid[0:n, 0:n] / float(n)
    swirl = 0.5 + 0.5 * np.sin(2 * np.pi * (2.0 * x + y) + 10.0 * (w1 - 0.5) + 3.0 * (w2 - 0.5))
    v = 0.8 + 0.12 * smooth(swirl, 3)
    save("bakelite", grey(v) * (1.0 - 0.08 * (1.0 - smooth(swirl, 3))[..., None] * np.array([0.0, 0.4, 0.8])))


if __name__ == "__main__":
    main()
