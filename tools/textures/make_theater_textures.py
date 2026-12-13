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



# ---------------------------------------------------------------- the second pack (appended)

def more_carpets():
    """More lobby carpets: teal and red confetti, an 80s neon arcade pattern of
    triangles and squiggles, a gold-on-red diamond, a starburst; more auditorium plains."""
    confetti("cinema_confetti_teal", "#0e3a3e", ["#ff5a9a", "#f2c230", "#ffffff", "#7a4ae0"], 1231)
    confetti("cinema_confetti_red", "#4a0e16", ["#f2c230", "#2fd0e8", "#ff8a3a", "#ffffff"], 1232)
    x, y = coords()
    h = pile(1233)
    c = shade(flat_col("#0c0c1a"), 0.85 + 0.25 * h)
    cols = ["#ff3b9a", "#2fe0e8", "#ffe03a", "#8a5aff", "#3ae070"]
    r = np.random.default_rng(1234)
    for k in range(70):
        cx, cy, sz = r.random(), r.random(), r.uniform(0.02, 0.05)
        col = hexc(cols[k % len(cols)])
        dx, dy = _wrap_d(x, cx), _wrap_d(y, cy)
        if k % 2 == 0:      # an outlined triangle
            ang = r.uniform(0, 2 * np.pi)
            u = dx * np.cos(ang) + dy * np.sin(ang)
            v = -dx * np.sin(ang) + dy * np.cos(ang)
            inside = (v > -sz) & (v < sz * 0.8) & (np.abs(u) < (sz * 0.8 - v) * 0.6)
            inner = (v > -sz * 0.6) & (v < sz * 0.55) & (np.abs(u) < (sz * 0.55 - v) * 0.6 - 0.002)
            c[inside & ~inner] = col
        else:               # a squiggle
            ang = r.uniform(0, 2 * np.pi)
            u = dx * np.cos(ang) + dy * np.sin(ang)
            v = -dx * np.sin(ang) + dy * np.cos(ang)
            wave = np.abs(v - 0.012 * np.sin(u / sz * 3 * np.pi)) < 0.0035
            c[wave & (np.abs(u) < sz * 1.4)] = col
    save("floors/carpet", "cinema_arcade_neon@6ft", c, h, 2.0)
    fx, fy = (x * 8) % 1.0, (y * 8) % 1.0
    d = np.abs(fx - 0.5) + np.abs(fy - 0.5)
    h = pile(1235)
    c = shade(flat_col("#6a1018"), 0.85 + 0.25 * h)
    c[np.abs(d - 0.42) < 0.03] = hexc("#c9a34a")
    c[d < 0.08] = hexc("#1d2a4a")
    save("floors/carpet", "cinema_diamond_red_gold@4ft", c, h, 2.0)
    fx, fy = (x * 3) % 1.0 - 0.5, (y * 3) % 1.0 - 0.5
    ang = np.arctan2(fy, fx)
    rad = np.sqrt(fx ** 2 + fy ** 2)
    h = pile(1236)
    c = shade(flat_col("#141a3a"), 0.85 + 0.25 * h)
    ray = (np.abs(np.sin(ang * 8)) < 0.12) & (rad > 0.06) & (rad < 0.3)
    c[ray] = hexc("#f2c230")
    c[rad < 0.05] = hexc("#e8327a")
    save("floors/carpet", "cinema_starburst_navy@3ft", c, h, 2.0)
    for name, col, seed in [("cinema_plain_navy", "#1c2240", 1237), ("cinema_plain_forest", "#1c3324", 1238), ("cinema_plain_plum", "#36182e", 1239)]:
        plain(name, col, seed)


def more_walls():
    """More drapes (gold, purple, green), acoustic panels (purple, teal, tan, a ribbed
    charcoal), and lobby walls: deco sunburst panels, gold deco wallpaper, purple
    velvet, green marble panels, cherry wood panelling, a mirror-and-chrome strip wall."""
    x, y = coords()
    for name, col, seed in [("drape_gold", "#9a7a2a", 1321), ("drape_purple", "#3a1648", 1322), ("drape_green", "#14382a", 1323)]:
        wob = smooth(fractal(N, 3.0, seed, sx=0.25, sy=1.0), 3) - 0.5
        ph = (x + wob * 0.03) * 8 * 2 * np.pi
        fold = np.clip(0.5 + 0.5 * np.sin(ph) + 0.15 * np.sin(ph * 2.0 + 1.0), 0, 1.2) / 1.2
        weave = fractal(N, 0.2, seed + 5, sx=1.0, sy=3.0)
        c = shade(flat_col(col), 0.45 + 0.7 * fold ** 0.8 + 0.08 * weave)
        save("walls", name + "@4ft", c, fold * 0.9 + weave * 0.1, 4.0)
    for name, col, seed in [("acoustic_purple", "#35204a", 1331), ("acoustic_teal", "#18383c", 1332), ("acoustic_tan", "#6e6250", 1333)]:
        weave = 0.5 * fractal(N, 0.2, seed) + 0.5 * (0.5 + 0.5 * np.sin(x * 2 * np.pi * 160) * np.sin(y * 2 * np.pi * 160))
        fx, fy = x % 1.0, (y * 2) % 1.0
        reveal = (np.minimum(fx, 1 - fx) < 0.008) | (np.minimum(fy, 1 - fy) < 0.008)
        edge = np.clip(np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy)) / 0.03, 0, 1)
        c = shade(shade(flat_col(col), 0.85 + 0.15 * weave), 0.8 + 0.2 * edge)
        c[reveal] *= 0.35
        save("walls", name + "@4ft", c, np.where(reveal, 0.0, 0.6 + 0.4 * edge) + weave * 0.05, 3.0)
    rib = (x * 24) % 1.0
    ribh = np.sin(rib * np.pi) ** 0.6
    c = shade(flat_col("#26262b"), 0.55 + 0.5 * ribh + 0.05 * fractal(N, 0.3, 1334))
    save("walls", "acoustic_ribbed_charcoal@4ft", c, ribh, 3.0)
    # Deco sunburst panels: rays from the bottom centre of each 2 ft panel, gold on black.
    u, v = (x * 2) % 1.0, (y * 1) % 1.0
    ang = np.arctan2(1.0 - v, u - 0.5)
    rays = np.abs(np.sin(ang * 14)) ** 3
    c = mix(hexc("#121214"), hexc("#b8923f"), rays * 0.8)
    frame = (np.minimum(u, 1 - u) < 0.02) | (np.minimum(v, 1 - v) < 0.012)
    c[frame] = hexc("#d8b46a")
    save("walls", "deco_sunburst_gold@4ft", c, rays * 0.6 + frame * 0.4, 2.0)
    u, v = (x * 4) % 1.0, (y * 4) % 1.0
    dd = np.abs(u - 0.5) + np.abs(v - 0.5)
    c = shade(flat_col("#1a1a1c"), 0.96 + 0.05 * fractal(N, 1.2, 1335))
    c[(np.abs(dd - 0.35) < 0.014) | (np.abs(dd - 0.2) < 0.01) | (dd < 0.04)] = hexc("#c9a34a")
    save("walls", "deco_wallpaper_gold@2ft", c)
    crush = fractal(N, 1.6, 1336, sx=0.6, sy=1.8)
    nap = fractal(N, 0.4, 1337)
    c = mix(hexc("#2e0e3e"), hexc("#55246c"), np.clip(crush * 1.3 - 0.2 + 0.15 * nap, 0, 1))
    save("walls", "velvet_purple@4ft", c, crush * 0.5, 1.0)
    # Green marble panels, 2 x 4 ft, with brass joints.
    vein = np.abs(np.sin((x * 3 + 1.8 * fractal(N, 2.4, 1338)) * np.pi * 2))
    c = mix(hexc("#0f3a2c"), hexc("#2f6a52"), fractal(N, 2.0, 1339))
    c = mix(c, hexc("#d8e8dc"), np.clip((0.06 - vein) / 0.06, 0, 1) * 0.8)
    joint = ((x * 2) % 1.0 < 0.006) | ((y * 1) % 1.0 < 0.004)
    c[joint] = hexc("#b8923f")
    save("walls", "lobby_marble_green@8ft", c)
    # Cherry panelling: raised panels with a chair rail.
    grain = mt.wood_grain(N, 1340, rings=10.0).T
    c = mix(hexc("#4a1c12"), hexc("#7a3420"), grain)
    u, v = (x * 3) % 1.0, y % 1.0
    panel = (np.minimum(u, 1 - u) > 0.08) & (v > 0.08) & (v < 0.58)
    bev = np.clip(np.minimum(np.minimum(u, 1 - u) - 0.08, np.minimum(v - 0.08, 0.58 - v)) / 0.02, 0, 1)
    c = shade(c, np.where(panel, 0.9 + 0.15 * bev, 0.8))
    rail = np.abs(v - 0.66) < 0.02
    c[rail] = c[rail] * 1.25
    save("walls", "lobby_cherry_panel@8ft", c, np.where(panel, bev, 0.0) + rail * 0.8, 3.0)
    # Mirror strips between chrome fins.
    fx = (x * 10) % 1.0
    fin = fx < 0.12
    sky = 0.25 + 0.3 * (1 - y) + 0.1 * fractal(N, 3.0, 1341, sx=0.2, sy=1.0)
    c = np.dstack([sky * 0.9, sky * 0.95, sky])
    c[fin] = shade(flat_col("#b6b9be"), 0.8 + 0.4 * np.sin(fx * np.pi / 0.12))[fin]
    save("walls", "lobby_mirror_chrome@4ft", c, fin.astype(float), 2.0)


def more_floors_ceilings_counters():
    """Teal and cream-and-brass terrazzo, a black-and-white checker and black penny tile; a blue
    nebula starfield, a white-and-gold coffer, a purple sparkle laminate."""
    x, y = coords()
    for name, base, chips, seed in [("theater_terrazzo_teal", "#1d4a4c", [("#e9e2d2", 0.05), ("#0f2a2c", 0.08), ("#c9a25a", 0.03)], 1251),
                                    ("theater_terrazzo_cream_brass", "#d8cdb6", [("#8a6a3a", 0.05), ("#4a4440", 0.06), ("#f4efe4", 0.04)], 1252)]:
        c = shade(flat_col(base), 0.94 + 0.1 * fractal(N, 1.4, seed))
        for i, (h, d) in enumerate(chips):
            c[_speckle(seed + 10 + i, d)] = hexc(h)
        strip = ((x % 0.25) < 0.004) | ((y % 0.25) < 0.004)
        c[strip] = hexc("#b8923f")
        save("floors/terrazzo", name + "@8ft", c, strip.astype(float) * 0.2, 1.0)
    fx, fy = (x * 4) % 1.0, (y * 4) % 1.0
    chk = ((x * 4).astype(int) + (y * 4).astype(int)) % 2 == 0
    c = np.where(chk[..., None], hexc("#eeeae2"), hexc("#141416")) * (0.95 + 0.06 * fractal(N, 1.8, 1253))[..., None]
    grout = (np.minimum(fx, 1 - fx) < 0.01) | (np.minimum(fy, 1 - fy) < 0.01)
    c[grout] = hexc("#6a6864")
    save("floors/tile", "theater_checker@4ft", c, (~grout).astype(float), 1.0)
    # Hexagon tile, black with white rims.
    s3 = np.sqrt(3.0)
    q = x * 8
    r = y * 8 * 2 / s3
    gx = q - np.round(q)
    hexd = np.zeros((N, N))
    best = np.full((N, N), 9.0)
    for ox in range(-1, 2):
        for oy in range(-1, 2):
            cxp = np.floor(x * 8) + ox + ((np.floor(y * 8 * 2 / s3) + oy) % 2) * 0.5
            cyp = (np.floor(y * 8 * 2 / s3) + oy) * s3 / 2
            d = np.sqrt((x * 8 - cxp) ** 2 + (y * 8 - cyp) ** 2)
            best = np.minimum(best, d)
    edge = best > 0.5
    c = np.where(edge[..., None], hexc("#d9d6ce"), hexc("#1a1a1d")) * (0.95 + 0.05 * fractal(N, 1.5, 1254))[..., None]
    save("floors/tile", "theater_penny_black@3ft", c, (~edge).astype(float), 1.0)
    stars = fractal(N, 0.0, 1255)
    neb = fractal(N, 2.8, 1256)
    c = mix(hexc("#07091a"), hexc("#1c2a6a"), np.clip(neb * 1.4 - 0.5, 0, 1))
    c = mix(c, hexc("#5a2a7a"), np.clip(fractal(N, 2.6, 1257) * 1.5 - 0.9, 0, 1) * 0.6)
    c[stars > np.quantile(stars, 0.995)] = hexc("#9aa0c0")
    c[stars > np.quantile(stars, 0.9985)] = hexc("#fff6d8")
    save("ceilings", "aud_starfield_nebula@8ft", c)
    fx, fy = (x * 2) % 1.0, (y * 2) % 1.0
    edge = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    depth = np.clip((edge - 0.08) / 0.08, 0, 1)
    c = mix(hexc("#efece4"), hexc("#d8d3c6"), depth)
    rim = (edge > 0.07) & (edge < 0.09)
    c[rim] = hexc("#c39a52")
    save("ceilings", "coffer_white_gold@8ft", c, 1.0 - depth, 3.0)
    c = shade(flat_col("#2a1238"), 0.95 + 0.06 * fractal(N, 1.4, 1258))
    c[_speckle(1259, 0.025)] = hexc("#d9b6ff")
    save("counters", "concession_laminate_purple_sparkle@2ft", c)


if __name__ == "__main__":
    for fn in [carpets, drapes, acoustic, lobby_floors, lobby_walls, lobby_ceilings_and_counters, more_carpets, more_walls, more_floors_ceilings_counters]:
        fn()
