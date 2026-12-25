"""Give every floor and wall texture the same detail: PX_PER_FT pixels per foot
(68 in the game: about a third of the texture memory of the old 512 px everywhere,
and no visible loss at play distances).

The pools' textures are all 512 px whatever they cover, so a 2 ft wallpaper had
256 px a foot and an 8 ft stone wall 64. This re-renders each floor, wall and
outside-wall texture (folders floors/, walls/, exterior/) with its generator at a
bigger size (TEX_N, see make_textures.py), then scales it to exactly
PX_PER_FT x its tile size (from the @2ft / @32in tag in the name), so small tiles
come out smaller and big ones bigger. Normal maps go along and are re-normalised.
Ceilings, counters, roofs, ground, fences and fabrics are left as they are.

Usage: python3 tools/textures/set_density.py [px_per_ft=68] [pool ...]
Pools: suburban_house school mall bank theater (default: all).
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
PX_PER_FT = int(sys.argv[1]) if len(sys.argv) > 1 and sys.argv[1].isdigit() else 68
POOLS = {
    "suburban_house": "make_textures.py",
    "school": "make_school_textures.py",
    "mall": "make_mall_textures.py",
    "bank": "make_bank_textures.py",
    "theater": "make_theater_textures.py",
}
CATEGORIES = ("floors", "walls", "exterior")
RENDER = 1024                      # render size for anything that ends up at 1024 or less


def tile_ft(name: str) -> float:
    m = re.search(r"@(\d+(?:\.\d+)?)(ft|in)\.png$", name)
    if not m:
        return 0.0
    v = float(m.group(1))
    return v if m.group(2) == "ft" else v / 12.0


def target_px(ft: float) -> int:
    return max(64, int(round(ft * PX_PER_FT / 4.0)) * 4)      # a multiple of 4 for GPU compression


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
    cmd = [sys.executable, "-I", os.path.join(HERE, POOLS[pool]), out_root, "--only=" + ",".join(stems)]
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


def main() -> None:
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
