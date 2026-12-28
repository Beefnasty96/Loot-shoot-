"""Give every floor and wall texture the same detail: PX_PER_FT pixels per foot
(36 in the game: the texture rule. It was 68 at first; 36 is about a quarter of
that memory again).

The pools' textures were all 512 px whatever they cover, so a 2 ft wallpaper had
256 px a foot and an 8 ft stone wall 64. This re-renders every tiled texture in
the pools (floors, walls, exterior, ceilings, counters, roofs, ground, fences,
furniture) with its generator at a bigger size (TEX_N, see make_textures.py),
then scales it to exactly PX_PER_FT x its tile size (from the @2ft / @32in tag
in the name). Normal maps go along and are re-normalised.

The cabin's and the houses' own textures (assets/textures/cabin, /house) have no
tag: UNTAGGED says what one repeat covers (from cabin_kit.gd's surfaces and
furniture_kit.py's TILE; rugs and quilts stretch over the whole piece). They are
only ever made smaller, so they are scaled down from the files as they are.
Not tiled, so left alone: pictures and prints (atlases), posters, stains, the
mirror, guns, clothing and icons.

Usage: python3 tools/textures/set_density.py [px_per_ft=36] [pool ...] [--cats=a,b] [--gen=script.py] [--untagged]
Pools: suburban_house school mall bank theater hospital (default: all). --cats limits the
pools to those folders; --untagged does only the cabin's and houses' textures.
"""
import os
import re
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.abspath(os.path.join(HERE, "..", ".."))
PX_PER_FT = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 36
## Each pool's generators: its own, then the third pack (make_more_textures.py makes
## every pool's, told which with --pool).
POOLS = {
    "suburban_house": ["make_textures.py", "make_more_textures.py --pool=suburban_house"],
    "school": ["make_school_textures.py", "make_more_textures.py --pool=school"],
    "mall": ["make_mall_textures.py", "make_more_textures.py --pool=mall"],
    "bank": ["make_bank_textures.py", "make_more_textures.py --pool=bank"],
    "theater": ["make_theater_textures.py", "make_more_textures.py --pool=theater"],
    "hospital": ["make_more_textures.py --pool=hospital"],
}
## --gen=<script> runs only that generator (to size just its textures).
GEN = None
for _a in sys.argv[1:]:
    if _a.startswith("--gen="):
        GEN = _a.split("=", 1)[1]
CATEGORIES = ("floors", "walls", "exterior", "ceilings", "counters", "roofs", "ground", "fences", "furniture")
for _a in sys.argv[1:]:
    if _a.startswith("--cats="):
        CATEGORIES = tuple(_a.split("=", 1)[1].split(","))
## Metres one repeat covers, for textures without a size tag (smallest use wins).
UNTAGGED = {
    "cabin": {"ceiling_board": 1.15, "wood_walnut": 0.9, "wood_pine": 0.9, "wood_oak": 0.9, "stone_wall": 1.5, "log_wall": 1.1,
              "floor_plank": 1.7, "concrete_wall": 2.4, "concrete_floor": 2.6, "leather": 0.5, "weave": 0.24, "plaid_red": 0.34,
              "plaid_green": 0.42, "butcher": 0.7, "granite": 0.6, "stone": 0.8, "bark": 0.5, "pegboard": 0.1016,
              "rug_braided": 2.4, "rug_lodge": 2.4, "quilt": 2.0},
    "house": {"brick": 0.8, "wood_cherry": 0.9, "wood_white": 0.9, "sheet_kid": 0.4, "sheet_stripe": 0.4, "quilted": 2.0,
              "rug_geo": 2.4, "rug_navy": 2.4, "rug_persian": 2.4,
              **{"fab_%s_%s" % (k, c): 0.4 for k in ("floral", "plaid") for c in ("brown", "burgundy", "cream", "green", "navy")}},
}
RENDER = 1024                      # render size for anything that ends up at 1024 or less


def tile_ft(name: str) -> float:
    m = re.search(r"@(\d+(?:\.\d+)?)(ft|in)\.png$", name)
    if not m:
        return 0.0
    v = float(m.group(1))
    return v if m.group(2) == "ft" else v / 12.0


def target_px(ft: float) -> int:
    return max(32, int(ft * PX_PER_FT / 4.0 + 0.5) * 4)      # a multiple of 4 for GPU compression


def files_of(pool: str) -> list:
    out = []
    for cat in CATEGORIES:
        base = os.path.join(ROOT, "assets", "textures", pool, cat)
        for dirpath, _dirs, names in os.walk(base):
            for n in names:
                if n.endswith(".png") and "_normal" not in n and tile_ft(n) > 0.0:
                    out.append(os.path.relpath(os.path.join(dirpath, n), os.path.join(ROOT, "assets", "textures", pool)))
    return sorted(out)


def render(pool: str, size: int, stems: list, out_root: str) -> None:
    env = dict(os.environ, TEX_N=str(size))
    for gen in POOLS[pool]:
        script, *extra = gen.split()
        if GEN and script != GEN:
            continue
        cmd = [sys.executable, "-I", os.path.join(HERE, script), out_root] + extra + ["--only=" + ",".join(stems)]
        subprocess.run(cmd, env=env, check=True, cwd=HERE, stdout=subprocess.DEVNULL)


def resize(src: str, dst: str, px: int, normal: bool) -> None:
    im = Image.open(src).convert("RGB")
    if im.size != (px, px):
        im = im.resize((px, px), Image.LANCZOS)
    if normal:
        a = np.asarray(im).astype(np.float64) / 127.5 - 1.0
        a /= np.maximum(np.linalg.norm(a, axis=2, keepdims=True), 1e-6)
        im = Image.fromarray(np.clip((a + 1.0) * 127.5 + 0.5, 0, 255).astype(np.uint8), "RGB")
    im.save(dst)


def untagged() -> None:
    for folder, table in UNTAGGED.items():
        base = os.path.join(ROOT, "assets", "textures", folder)
        for stem, metres in sorted(table.items()):
            px = max(32, target_px(metres / 0.3048))
            for name, normal in ((stem, False), (stem + "_normal", True)):
                f = os.path.join(base, name + ".png")
                if not os.path.exists(f):
                    continue
                if Image.open(f).size[0] > px:
                    resize(f, f, px, normal)
            print("   %-60s %5.2f ft -> %4d px" % (folder + "/" + stem, metres / 0.3048, px))


def main() -> None:
    if "--untagged" in sys.argv:
        untagged()
        return
    pools = [a for a in sys.argv[1:] if a in POOLS] or list(POOLS)
    sys.path.insert(0, HERE)
    for pool in pools:
        rels = files_of(pool)
        groups = {}
        for rel in rels:
            px = target_px(tile_ft(rel))
            groups.setdefault(max(RENDER, px), []).append((rel, px))
        print("%s: %d textures" % (pool, len(rels)))
        for size, items in sorted(groups.items()):
            with tempfile.TemporaryDirectory() as tmp:
                stems = sorted({os.path.basename(rel).split("@")[0] for rel, _px in items})
                render(pool, size, stems, tmp)
                for rel, px in items:
                    dst = os.path.join(ROOT, "assets", "textures", pool, rel)
                    src = os.path.join(tmp, rel)
                    if not os.path.exists(src):
                        if not GEN:
                            print("   not made by the generator, left alone:", rel)
                        continue
                    resize(src, dst, px, False)
                    stem, _, tag = os.path.basename(rel).partition("@")
                    nrel = os.path.join(os.path.dirname(rel), stem + "_normal@" + tag)
                    if os.path.exists(os.path.join(tmp, nrel)) and os.path.exists(os.path.join(ROOT, "assets", "textures", pool, nrel)):
                        resize(os.path.join(tmp, nrel), os.path.join(ROOT, "assets", "textures", pool, nrel), px, True)
                    print("   %-60s %5.2f ft -> %4d px" % (rel, tile_ft(rel), px))


if __name__ == "__main__":
    main()
