"""Original seamless textures for the movie theater texture pool.

Same approach as make_textures.py (tileable noise + simple geometry, so the
output is ours to ship): the loud lobby carpets cinemas are known for (neon
confetti on navy or black, a burgundy and gold lattice), a plain auditorium
carpet, pleated stage drapes for the auditorium walls (red, charcoal, navy) and
fabric-wrapped acoustic panels. Writes PNGs (+ *_normal maps) with size tags
into assets/textures/theater/<category>/. The theater also borrows the school's
and the bank's folders.

Usage: python3 tools/textures/make_theater_textures.py [out_root] [--only name,...]
Re-running gives identical files (fixed seeds).
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import make_textures as mt  # noqa: E402
from make_textures import N, coords, fractal, hexc, mix, rng, save, shade, smooth  # noqa: E402

mt.ROOT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else "assets/textures/theater"


def flat_col(col):
    return np.broadcast_to(np.array(hexc(col)), (N, N, 3)).copy()


def _wrap_d(a, b):
    """Shortest distance on the unit torus (so shapes tile across the edges)."""
    d = np.abs(a - b)
    return np.minimum(d, 1.0 - d)


def pile(seed):
    """Cut-pile carpet texture: fine fibre noise and soft clumps."""
    return 0.55 * fractal(N, 0.3, seed) + 0.45 * fractal(N, 2.2, seed + 1)


# ---------------------------------------------------------------- carpets

def confetti(name, ground, colours, seed):
    """The classic cinema lobby carpet: neon rings, squiggles, triangles and
    dots scattered over a dark ground."""
    x, y = coords()
    r = rng(seed)
    c = flat_col(ground)
    paint = np.zeros((N, N))
    col_idx = np.full((N, N), -1)
    for i in range(70):
        cx, cy = r.random(2)
        kind = r.integers(0, 4)
        dx = _wrap_d(x, cx)
        dy = _wrap_d(y, cy)
        sx = np.where(((x - cx) % 1.0) < 0.5, dx, -dx)
        sy = np.where(((y - cy) % 1.0) < 0.5, dy, -dy)
        if kind == 0:          # ring
            rad = r.uniform(0.018, 0.04)
            d = np.abs(np.sqrt(dx * dx + dy * dy) - rad)
            m = d < 0.0045
        elif kind == 1:        # squiggle: a short sine stroke
            ang = r.uniform(0, np.pi)
            u = sx * np.cos(ang) + sy * np.sin(ang)
            v = -sx * np.sin(ang) + sy * np.cos(ang)
            m = (np.abs(u) < 0.05) & (np.abs(v - 0.012 * np.sin(u * 120)) < 0.004)
        elif kind == 2:        # triangle outline
            rad = r.uniform(0.02, 0.035)
            ang = r.uniform(0, 2 * np.pi)
            th = np.arctan2(sy, sx) - ang
            rr = np.sqrt(dx * dx + dy * dy)
            edge = rad * 0.5 / np.cos(((th % (2 * np.pi / 3)) - np.pi / 3))
            m = np.abs(rr - edge) < 0.004
            m &= rr < rad * 1.05
        else:                  # dot
            m = (dx * dx + dy * dy) < r.uniform(0.006, 0.011) ** 2
        k = r.integers(0, len(colours))
        col_idx = np.where(m, k, col_idx)
        paint = np.maximum(paint, m.astype(float))
    for k, col in enumerate(colours):
        sel = col_idx == k
        c[sel] = hexc(col)
    h = pile(seed + 100)
    c = shade(c, 0.85 + 0.25 * h)
    save("floors/carpet", name + "@6ft", c, h * 0.6 + paint * 0.15, 2.0)


def lattice(name, ground, line, accent, seed):
    """Burgundy carpet with a gold diamond lattice and a small medallion in each diamond."""
    x, y = coords()
    n = 4
    u = (x + y) * n
    v = (x - y) * n
    fu = u % 1.0
    fv = v % 1.0
    lines = (np.minimum(fu, 1 - fu) < 0.035) | (np.minimum(fv, 1 - fv) < 0.035)
    du = fu - 0.5
    dv = fv - 0.5
    med = (np.abs(du) + np.abs(dv)) < 0.12
    ring = np.abs(np.sqrt(du * du + dv * dv) - 0.22) < 0.025
    c = flat_col(ground)
    c[lines] = hexc(line)
    c[ring] = hexc(line)
    c[med] = hexc(accent)
    h = pile(seed)
    c = shade(c, 0.86 + 0.22 * h)
    save("floors/carpet", name + "@4ft", c, h * 0.6, 2.0)


def plain(name, col, seed):
    h = pile(seed)
    fleck = (fractal(N, 0.1, seed + 3) > 0.82) * 0.1
    c = shade(flat_col(col), 0.85 + 0.25 * h - fleck)
    save("floors/carpet", name + "@2ft", c, h, 2.0)


def carpets():
    confetti("cinema_confetti_navy", "#141a3a", ["#e8327a", "#2fd0e8", "#f2c230", "#7a4ae0", "#3ad46a"], 1201)
    confetti("cinema_confetti_black", "#101012", ["#ff3b6b", "#38c8ff", "#ffd23a", "#b062ff"], 1202)
    confetti("cinema_confetti_purple", "#2a1238", ["#ff5a9a", "#44e0d8", "#ffcf40", "#5a8cff"], 1203)
    lattice("cinema_lattice_burgundy", "#5a1420", "#c9a34a", "#1d2a4a", 1211)
    plain("cinema_plain_charcoal", "#2a2a2e", 1221)
    plain("cinema_plain_burgundy", "#4a1219", 1222)


# ---------------------------------------------------------------- walls

def drapes():
    """Pleated stage drape running floor to ceiling: soft vertical folds with a
    little sag, dark in the valleys."""
    x, y = coords()
    for name, col, seed in [("drape_red", "#8e1420", 1301), ("drape_charcoal", "#2c2c31", 1302),
                            ("drape_navy", "#1a2246", 1303), ("drape_burgundy", "#5c1220", 1304)]:
        wob = smooth(fractal(N, 3.0, seed, sx=0.25, sy=1.0), 3) - 0.5
        folds = 8
        ph = (x + wob * 0.03) * folds * 2 * np.pi
        fold = 0.5 + 0.5 * np.sin(ph) + 0.15 * np.sin(ph * 2.0 + 1.0)
        fold = np.clip(fold, 0, 1.2) / 1.2
        weave = fractal(N, 0.2, seed + 5, sx=1.0, sy=3.0)
        h = fold * 0.9 + weave * 0.1
        c = shade(flat_col(col), 0.45 + 0.7 * fold ** 0.8 + 0.08 * weave)
        save("walls", name + "@4ft", c, h, 4.0)


def acoustic():
    """Fabric-wrapped acoustic panels, 4 ft wide, with dark reveals between them."""
    x, y = coords()
    for name, col, seed in [("acoustic_grey", "#5a5c62", 1311), ("acoustic_black", "#1e1e22", 1312),
                            ("acoustic_blue", "#26344e", 1313), ("acoustic_maroon", "#4a1a22", 1314)]:
        weave = 0.5 * fractal(N, 0.2, seed) + 0.5 * (0.5 + 0.5 * np.sin(x * 2 * np.pi * 160) * np.sin(y * 2 * np.pi * 160))
        fx = x % 1.0
        fy = (y * 2) % 1.0
        reveal = (np.minimum(fx, 1 - fx) < 0.008) | (np.minimum(fy, 1 - fy) < 0.008)
        edge = np.clip(np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) / 0.03, 0, 1)
        c = shade(flat_col(col), 0.85 + 0.15 * weave)
        c = shade(c, 0.8 + 0.2 * edge)
        c[reveal] *= 0.35
        h = np.where(reveal, 0.0, 0.6 + 0.4 * edge) + weave * 0.05
        save("walls", name + "@4ft", c, h, 3.0)


# ---------------------------------------------------------------- lobby finishes (added later; new
# functions go at the end so the files above stay byte-identical)

def _speckle(seed, density):
    f = fractal(N, 0.0, seed)
    return f > np.quantile(f, 1.0 - density)


def lobby_floors():
    """Terrazzo for the lobby (black with gold, oxblood with cream) and polished concrete."""
    x, y = coords()
    for name, base, chips, seed in [("theater_terrazzo_black_gold", "#1d1c1f", [("#c9a25a", 0.05), ("#6f6a62", 0.08), ("#e9e2d2", 0.03)], 1201),
                                    ("theater_terrazzo_oxblood", "#5a1c1e", [("#e4d6c0", 0.06), ("#2a1012", 0.08), ("#a06a4c", 0.04)], 1202)]:
        c = shade(flat_col(base), 0.94 + 0.1 * fractal(N, 1.4, seed))
        for i, (h, d) in enumerate(chips):
            c[_speckle(seed + 10 + i, d)] = hexc(h)
        strip = ((x % 0.5) < 0.005) | ((y % 0.5) < 0.005)
        c[strip] = hexc("#b8923f")
        save("floors/terrazzo", name + "@8ft", c, strip.astype(float) * 0.2, 1.0)
    cloud = fractal(N, 2.4, 1203)
    agg = _speckle(1204, 0.03)
    c = shade(flat_col("#8e8c88"), 0.9 + 0.15 * cloud)
    c[agg] = hexc("#b3b0aa")
    cut = ((x % 0.5) < 0.003) | ((y % 0.5) < 0.003)
    c[cut] *= 0.7
    save("floors/tile", "theater_polished_concrete@10ft", c)


def lobby_walls():
    """Art deco fluted panels (gold on brown, silver on black), deco wallpaper (teal,
    burgundy), crushed velvet (red, blue), dark wood slats and glossy black panels."""
    x, y = coords()
    for name, a, b, seed in [("deco_fluted_gold", "#3b2a1c", "#c39a52", 1211), ("deco_fluted_silver", "#151517", "#9da0a6", 1212)]:
        n = 12
        fx = (x * n) % 1.0
        flute = np.cos((fx - 0.5) * np.pi) ** 2
        band = (np.abs(((y * 2) % 1.0) - 0.5) < 0.02)
        c = mix(hexc(a), hexc(b), np.clip(flute * 0.85, 0, 1))
        c[band] = hexc(b)
        save("walls", name + "@4ft", c, flute, 2.5)
    for name, ground, line, seed in [("deco_wallpaper_teal", "#1d4f50", "#d3b26a", 1213), ("deco_wallpaper_burgundy", "#4c1520", "#d3b26a", 1214)]:
        u, v = (x * 4) % 1.0, (y * 3) % 1.0
        fan = np.zeros((N, N), bool)
        for k in range(5):
            ang = np.arctan2(v - 0.0, u - 0.5)
            r = np.sqrt((u - 0.5) ** 2 + v ** 2)
            fan |= (np.abs(r - (0.2 + 0.12 * k)) < 0.012) & (v < 0.85)
        rays = (np.abs(np.sin(np.arctan2(v, u - 0.5) * 9)) < 0.06) & (np.sqrt((u - 0.5) ** 2 + v ** 2) < 0.75)
        c = shade(flat_col(ground), 0.96 + 0.05 * fractal(N, 1.2, seed))
        c[fan | rays] = hexc(line)
        save("walls", name + "@2ft", c)
    for name, a, b, seed in [("velvet_red", "#5d0c14", "#86202b", 1215), ("velvet_blue", "#132046", "#283a72", 1216)]:
        crush = fractal(N, 1.6, seed, sx=0.6, sy=1.8)
        nap = fractal(N, 0.4, seed + 1)
        c = mix(hexc(a), hexc(b), np.clip(crush * 1.3 - 0.2 + 0.15 * nap, 0, 1))
        save("walls", name + "@4ft", c, crush * 0.5, 1.0)
    n = 18
    fx = (x * n) % 1.0
    slat = (fx > 0.15) & (fx < 0.85)
    grain = mt.wood_grain(N, 1217, rings=14.0).T
    c = mix(hexc("#2e1f15"), hexc("#46301f"), grain)
    c[~slat] = hexc("#0b0b0c")
    save("walls", "lobby_slat_dark@4ft", c, slat.astype(float), 3.0)
    rows = 3
    fy = (y * rows) % 1.0
    fx2 = (x * 2) % 1.0
    gloss = 0.08 + 0.05 * fractal(N, 2.6, 1218)
    c = np.broadcast_to(gloss[..., None], (N, N, 3)).copy()
    c[(fy < 0.01) | (fx2 < 0.006)] = hexc("#3a3a3e")
    save("walls", "lobby_glossy_black@6ft", c)


def lobby_ceilings_and_counters():
    """A starfield ceiling for the auditorium, dark acoustic tile and a coffered lobby
    ceiling; concession counter laminates (red, black sparkle)."""
    x, y = coords()
    stars = fractal(N, 0.0, 1221)
    c = shade(flat_col("#0a0b14"), 0.9 + 0.2 * fractal(N, 2.8, 1222))
    big = stars > np.quantile(stars, 0.9985)
    small = stars > np.quantile(stars, 0.995)
    c[small] = hexc("#8f93ad")
    c[big] = hexc("#fff6d8")
    save("ceilings", "aud_starfield@8ft", c)
    fx, fy = (x * 2) % 1.0, (y * 2) % 1.0
    f = np.clip(np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) / 0.01, 0, 1)
    pin = _speckle(1223, 0.05)
    c = shade(flat_col("#26262a"), 1.0 - 0.15 * pin)
    c = mix(flat_col("#151517"), c, f)
    save("ceilings", "acoustic_black_tile@4ft", c, smooth(f), 1.5)
    fx, fy = (x * 2) % 1.0, (y * 2) % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    depth = np.clip((edge - 0.08) / 0.08, 0, 1)
    c = mix(hexc("#5b4130"), hexc("#2b2320"), depth)
    rim = (edge > 0.07) & (edge < 0.09)
    c[rim] = hexc("#c39a52")
    save("ceilings", "coffer_walnut_gold@8ft", c, 1.0 - depth, 3.0)
    for name, col, fleck, seed in [("concession_laminate_red", "#a3121d", "#d43a45", 1224), ("concession_laminate_black_sparkle", "#151517", "#b9b6ad", 1225)]:
        c = shade(flat_col(col), 0.95 + 0.06 * fractal(N, 1.4, seed))
        c[_speckle(seed + 1, 0.02)] = hexc(fleck)
        save("counters", name + "@2ft", c)


if __name__ == "__main__":
    for fn in [carpets, drapes, acoustic, lobby_floors, lobby_walls, lobby_ceilings_and_counters]:
        fn()
