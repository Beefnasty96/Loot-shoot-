"""More original seamless textures for every map type's pool (the third pack).

Same approach as make_textures.py (tileable FFT noise + simple geometry, so the
output is ours to ship). One set of builders (sheet vinyl, terrazzo, tile grids,
planks, parquet, marble, carpets, wallcoverings, paneling, slats, stone, brick,
siding, shingles, ceilings, stucco, laminate, steel plate, drapes, velvet), and a
table per pool of what to make with them:

  hospital        its own pool for the first time (it borrowed the school's and bank's)
  bank, theater, mall, school, suburban_house     more of everything they pick from

The names carry the words each map picks by (see the _materials() of each map).
Writes PNGs (+ *_normal maps for the bumpy ones) with size tags into
assets/textures/<pool>/<category>/. tools/textures/set_density.py sizes them to
the texture rule (68 px per foot).

Usage: python3 tools/textures/make_more_textures.py [out_root] [--pool=name] [--only name,...]
With no --pool it makes every pool's into assets/textures/<pool>/ (out_root is then
the textures folder; default assets/textures). Re-running gives identical files.
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import numpy as np  # noqa: E402

import make_textures as mt  # noqa: E402
from make_textures import N, coords, fractal, hexc, mix, rng, save, shade, smooth, wood_grain  # noqa: E402

POOL = None
for _a in sys.argv[1:]:
    if _a.startswith("--pool="):
        POOL = _a.split("=", 1)[1]
OUT = sys.argv[1] if len(sys.argv) > 1 and not sys.argv[1].startswith("--") else None


# ---------------------------------------------------------------- helpers

def flat_col(col):
    return np.broadcast_to(np.array(hexc(col)), (N, N, 3)).copy()


def joints(fx, fy, wx, wy):
    """1 inside a tile, falling to 0 in its grout lines (fx, fy: position in the tile 0..1)."""
    ex = np.minimum(fx, 1.0 - fx) / wx
    ey = np.minimum(fy, 1.0 - fy) / wy
    return np.clip(np.minimum(ex, ey), 0, 1)


def wrapd(a, c):
    """Signed distance from c along a wrapping 0..1 axis."""
    return ((a - c + 0.5) % 1.0) - 0.5


def chips(c, seed, spec, beta=0.0):
    """Scatter chips over c: spec is [(hex, share of the area)], beta 0 = sharp grit, 1+ = blobs."""
    for i, (h, d) in enumerate(spec):
        f = fractal(N, beta, seed + i)
        c[f > np.quantile(f, 1.0 - d)] = hexc(h)
    return c


def pile(seed, amount=0.14):
    """Carpet pile: a brightness field and a height field."""
    fine = fractal(N, 0.3, seed)
    clumps = fractal(N, 2.4, seed + 50)
    h = 0.5 * fine + 0.5 * clumps
    return 1.0 - amount / 2.0 + amount * h, h


# ---------------------------------------------------------------- floors

def sheet_vinyl(cat, name, base, spec, seed, seam=True):
    """Speckled sheet vinyl with a welded seam every repeat."""
    x, y = coords()
    c = shade(flat_col(base), 0.96 + 0.07 * fractal(N, 2.2, seed))
    c = chips(c, seed + 10, spec)
    if seam:
        s = np.abs(wrapd(x, 0.0)) < 0.003
        c[s] = np.array(hexc(base)) * 0.8
    save(cat, name, c)


def terrazzo(cat, name, base, spec, seed, strip=None):
    """Poured terrazzo: marble chips of a few sizes in a matrix, zinc or brass strips between panels."""
    x, y = coords()
    c = shade(flat_col(base), 0.95 + 0.08 * fractal(N, 1.6, seed))
    c = chips(c, seed + 10, spec[:2], beta=1.1)
    c = chips(c, seed + 20, spec[2:], beta=0.5)
    h = None
    if strip:
        s = (np.abs(wrapd(x, 0.0)) < 0.004) | (np.abs(wrapd(y, 0.0)) < 0.004)
        c[s] = hexc(strip)
        h = s.astype(float) * 0.2
    save(cat, name, c, h, 1.0)


def tile_grid(cat, name, nx, ny, cols, grout, seed, jw=0.02, offset=0.0, pattern="random", tone=0.06, cloud=0.05, bump=2.5):
    """A grid of nx x ny tiles: cols is one hex or a list; pattern random / checker / rows.
    offset slides every other course (0.5 = running bond)."""
    x, y = coords()
    r = rng(seed)
    cy = np.floor(y * ny).astype(int)
    u = (x + (cy % 2) * offset / nx) % 1.0
    cx = np.floor(u * nx).astype(int)
    fx, fy = (u * nx) % 1.0, (y * ny) % 1.0
    if isinstance(cols, str):
        cols = [cols]
    pal = np.array([hexc(h) for h in cols])
    if pattern == "checker":
        pick = (cx + cy) % len(cols)
    elif pattern == "rows":
        pick = cy % len(cols)
    else:
        pick = r.integers(0, len(cols), (ny, nx))[cy, cx]
    t = r.random((ny, nx))[cy, cx]
    c = pal[pick] * (1.0 - tone / 2.0 + tone * t)[..., None]
    c = shade(c, 1.0 - cloud / 2.0 + cloud * fractal(N, 1.6, seed + 1))
    f = joints(fx, fy, jw, jw * nx / ny if nx != ny else jw)
    c = mix(flat_col(grout), c, f)
    save(cat, name, c, smooth(f, 2), bump)


def planks(cat, name, rows, light, dark, seed, lengths=(0.5, 1.0 / 3.0), groove=0.45, bump=1.5):
    """Plank floor: strip hardwood or luxury vinyl plank, random end joints."""
    x, y = coords()
    r = rng(seed)
    row = np.floor(y * rows).astype(int)
    offs = r.random(rows)
    u = (x + offs[row]) % 1.0
    length = r.choice(list(lengths), rows)[row]
    idx = np.floor(u / length).astype(int)
    tone = r.random(rows * 8 + 8)[row * 8 + idx]
    grain = wood_grain(N, seed, rings=rows * 1.6)
    t = np.clip(0.35 + 0.65 * grain, 0, 1)
    c = mix(hexc(dark), hexc(light), t * (0.75 + 0.25 * tone))
    c *= (0.88 + 0.12 * tone)[..., None]
    fy = (y * rows) % 1.0
    fu = (u / length) % 1.0
    g = (fy < 0.03) | (fy > 0.97) | (fu < 0.006) | (fu > 0.994)
    c[g] *= groove
    h = grain * 0.25
    h[g] -= 0.8
    save(cat, name, c, smooth(h), bump)


def parquet(cat, name, n, strips, light, dark, seed):
    """Parquet blocks of `strips` strips, the grain turning from one block to the next."""
    x, y = coords()
    r = rng(seed)
    cx, cy = np.floor(x * n).astype(int), np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    turn = ((cx + cy) % 2).astype(bool)
    g0 = wood_grain(N, seed, rings=n * strips * 1.5)
    grain = np.where(turn, g0.T, g0)
    across = np.where(turn, fx, fy)
    sid = np.floor(across * strips).astype(int)
    tone = r.random((n, n, strips))[cy, cx, sid]
    c = mix(hexc(dark), hexc(light), np.clip(0.3 + 0.7 * grain, 0, 1) * (0.7 + 0.3 * tone))
    sf = (across * strips) % 1.0
    g = (sf < 0.035) | (fx < 0.012) | (fy < 0.012)
    c[g] *= 0.5
    h = grain * 0.2
    h[g] -= 0.7
    save(cat, name, c, smooth(h), 1.5)


def herringbone(cat, name, n, light, dark, seed):
    """Herringbone: planks 1 x 3 laid at right angles in a stepped zigzag."""
    x, y = coords()
    r = rng(seed)
    gx, gy = np.floor(x * n).astype(int), np.floor(y * n).astype(int)
    k = (gx - gy) % 6                      # which plank a unit square belongs to
    horiz = k < 3
    # Plank id: horizontal planks span three squares along x, vertical ones three along y.
    pid = np.where(horiz, (gy * 31 + (gx - k)) % 997, (gx * 17 + (gy + (k - 3))) % 991)
    tone = r.random(1000)[pid % 1000]
    g0 = wood_grain(N, seed, rings=n * 2.0)
    grain = np.where(horiz, g0, g0.T)
    c = mix(hexc(dark), hexc(light), np.clip(0.3 + 0.7 * grain, 0, 1) * (0.7 + 0.3 * tone))
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    side = np.where(horiz, np.minimum(fy, 1 - fy), np.minimum(fx, 1 - fx)) < 0.04
    end = np.where(horiz, ((k == 0) & (fx < 0.04)) | ((k == 2) & (fx > 0.96)), ((k == 3) & (fy > 0.96)) | ((k == 5) & (fy < 0.04)))
    g = side | end
    c[g] *= 0.5
    h = grain * 0.2
    h[g] -= 0.7
    save(cat, name, c, smooth(h), 1.5)


def marble_veins(seed, freq=2.0, sharp=14.0, sx=1.4, sy=0.7):
    x, y = coords()
    t1 = fractal(N, 3.2, seed, sx=sx, sy=sy)
    t2 = fractal(N, 2.4, seed + 1)
    v = np.sin(2 * np.pi * (freq * x + y) + 9.0 * (t1 - 0.5) + 2.5 * (t2 - 0.5))
    return np.exp(-sharp * np.abs(v)), fractal(N, 1.8, seed + 2)


def marble_field(base, base2, vein, seed, strength=0.7, **kw):
    v, cloud = marble_veins(seed, **kw)
    return mix(mix(hexc(base), hexc(base2), np.clip(cloud, 0, 1)), flat_col(vein), np.clip(v * strength, 0, 1))


def marble(cat, name, n, stones, seed, seam="#8a8478", pattern="checker"):
    """n x n marble tiles: stones is [(base, base2, vein)], one or two (a checker)."""
    x, y = coords()
    cx, cy = np.floor(x * n).astype(int), np.floor(y * n).astype(int)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    fields = [marble_field(b, b2, v, seed + 7 * i) for i, (b, b2, v) in enumerate(stones)]
    c = fields[0]
    if len(fields) > 1:
        c = np.where((((cx + cy) % 2) == 1)[..., None], fields[1], fields[0])
    # Each tile cut from a different part of the slab: flip alternate tiles.
    f = joints(fx, fy, 0.006, 0.006)
    c = mix(flat_col(seam), c, f)
    save(cat, name, c)


# ---------------------------------------------------------------- carpets

def carpet_plain(cat, name, col, seed, fleck=None):
    t, h = pile(seed)
    c = shade(flat_col(col), t)
    if fleck:
        f = fractal(N, 0.1, seed + 9)
        c[f > np.quantile(f, 0.93)] = np.array(hexc(fleck))
    save(cat, name, c, h, 2.5)


def carpet_motif(cat, name, ground, motif, seed, n=6, kind="trellis", accent=None):
    """Woven office carpet: a small repeating motif (trellis, pindot, fleur, ogee) n to a repeat."""
    x, y = coords()
    t, h = pile(seed, 0.12)
    c = flat_col(ground)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    if kind == "trellis":
        u, v = ((x + y) * n) % 1.0, ((x - y) * n) % 1.0
        m = (np.minimum(u, 1 - u) < 0.07) | (np.minimum(v, 1 - v) < 0.07)
        dot = ((fx - 0.5) ** 2 + (fy - 0.5) ** 2) < 0.012
    elif kind == "pindot":
        row = np.floor(y * n * 2).astype(int)
        gx = ((x * n * 2) + (row % 2) * 0.5) % 1.0
        gy = (y * n * 2) % 1.0
        m = ((gx - 0.5) ** 2 + (gy - 0.5) ** 2) < 0.02
        dot = np.zeros_like(m)
    elif kind == "fleur":
        dx, dy = fx - 0.5, fy - 0.5
        rad = np.sqrt(dx * dx + dy * dy)
        ang = np.arctan2(dy, dx)
        m = rad < 0.36 * np.abs(np.cos(2 * ang)) ** 0.7
        dot = rad < 0.07
        cx2, cy2 = (fx + 0.5) % 1.0 - 0.5, (fy + 0.5) % 1.0 - 0.5
        m |= (np.abs(cx2) + np.abs(cy2)) < 0.09
    else:  # ogee
        s = np.sin(2 * np.pi * fy) * 0.22
        m = (np.abs(wrapd(fx, 0.5 + s)) < 0.045) | (np.abs(wrapd(fx, 0.5 - s)) < 0.045)
        dot = ((fx - 0.5) ** 2 + ((fy * 2) % 1.0 - 0.5) ** 2 * 0.25) < 0.006
    c[m] = hexc(motif)
    if accent is not None:
        c[dot] = hexc(accent)
    save(cat, name, shade(c, t), h, 2.0)


def carpet_cinema(cat, name, ground, colours, seed, kind="confetti", count=46):
    """Loud cinema carpet: confetti shapes, starbursts, planets or a diamond lattice."""
    x, y = coords()
    t, h = pile(seed, 0.12)
    c = flat_col(ground)
    r = rng(seed)
    if kind in ("lattice", "diamond"):
        n = 4
        u, v = ((x + y) * n) % 1.0, ((x - y) * n) % 1.0
        du, dv = np.minimum(u, 1 - u), np.minimum(v, 1 - v)
        if kind == "lattice":
            c[(du < 0.06) | (dv < 0.06)] = hexc(colours[0])
            c[(du < 0.018) | (dv < 0.018)] = hexc(colours[1])
            c[(np.abs(u - 0.5) < 0.1) & (np.abs(v - 0.5) < 0.1)] = hexc(colours[2 % len(colours)])
        else:
            chk = ((np.floor(u * 1) + np.floor(((x + y) * n)) + np.floor(((x - y) * n))) % 2).astype(bool)
            c[chk] = hexc(colours[0])
            c[(du < 0.03) | (dv < 0.03)] = hexc(colours[1])
            c[(np.abs(u - 0.5) < 0.07) & (np.abs(v - 0.5) < 0.07)] = hexc(colours[2 % len(colours)])
        save(cat, name, shade(c, t), h, 2.0)
        return
    for i in range(count):
        cx, cy = r.random(), r.random()
        col = hexc(colours[i % len(colours)])
        dx, dy = wrapd(x, cx), wrapd(y, cy)
        rad = np.sqrt(dx * dx + dy * dy)
        ang = np.arctan2(dy, dx) + r.random() * 6.28
        size = r.uniform(0.018, 0.045)
        shape = r.integers(0, 4)
        if kind == "starburst":
            rays = int(r.choice([8, 12, 16]))
            m = (rad < size * 2.2) & (np.cos(ang * rays) > 0.55) & (rad > size * 0.5)
            m |= rad < size * 0.35
        elif kind == "arcade":
            if shape == 0:      # a ringed planet
                m = (rad < size) | ((np.abs((dx * np.cos(0.5) + dy * np.sin(0.5)) ** 2 / (size * 2.2) ** 2 + (-dx * np.sin(0.5) + dy * np.cos(0.5)) ** 2 / (size * 0.5) ** 2 - 1.0)) < 0.25)
            elif shape == 1:    # a four-point star
                m = (np.abs(dx) ** 0.5 + np.abs(dy) ** 0.5) < (size * 1.3) ** 0.5
            elif shape == 2:    # a zigzag
                rx = dx * np.cos(ang[0, 0]) + dy * np.sin(ang[0, 0])
                ry = -dx * np.sin(ang[0, 0]) + dy * np.cos(ang[0, 0])
                m = (np.abs(rx) < size * 2.0) & (np.abs(ry - size * 0.6 * (2 * np.abs(((rx / size) % 2.0) - 1.0) - 1.0)) < size * 0.22)
            else:               # a dot
                m = rad < size * 0.4
        else:
            if shape == 0:      # a squiggle
                rx = dx * np.cos(ang[0, 0]) + dy * np.sin(ang[0, 0])
                ry = -dx * np.sin(ang[0, 0]) + dy * np.cos(ang[0, 0])
                m = (np.abs(rx) < size * 1.8) & (np.abs(ry - size * 0.5 * np.sin(rx / size * 3.5)) < size * 0.2)
            elif shape == 1:    # a triangle
                m = (rad < size * 1.2) & (np.cos(((ang % (2 * np.pi / 3)) - np.pi / 3)) * rad < size * 0.55)
            elif shape == 2:    # a ring
                m = np.abs(rad - size * 0.8) < size * 0.2
            else:               # a dash
                rx = dx * np.cos(ang[0, 0]) + dy * np.sin(ang[0, 0])
                ry = -dx * np.sin(ang[0, 0]) + dy * np.cos(ang[0, 0])
                m = (np.abs(rx) < size * 1.2) & (np.abs(ry) < size * 0.25)
        c[m] = col
    save(cat, name, shade(c, t), h, 2.0)


# ---------------------------------------------------------------- walls

def paint(cat, name, col, seed):
    """Orange-peel painted drywall."""
    peel = smooth(fractal(N, 1.0, seed), 1)
    c = shade(flat_col(col), 0.97 + 0.05 * peel + 0.02 * fractal(N, 2.6, seed + 1))
    save(cat, name, c, peel, 1.2)


def wallcover(cat, name, col, seed, kind="linen", col2=None, n=8):
    """Wallcovering: linen weave, grasscloth, stripes, a mini print, or a damask."""
    x, y = coords()
    base = hexc(col)
    if kind == "linen":
        warp = fractal(N, 0.6, seed, sx=0.12, sy=6.0)
        weft = fractal(N, 0.6, seed + 1, sx=6.0, sy=0.12)
        h = 0.5 * warp + 0.5 * weft
        c = shade(flat_col(col), 0.9 + 0.18 * h)
        seam = np.abs(wrapd(x, 0.0)) < 0.002
        c[seam] *= 0.9
    elif kind == "grasscloth":
        fib = fractal(N, 1.0, seed, sx=10.0, sy=0.2)
        knots = fractal(N, 0.4, seed + 1, sx=3.0, sy=0.5)
        h = 0.7 * fib + 0.3 * knots
        c = mix(np.array(base) * 0.8, np.array(base) * 1.08, h)
        seam = np.abs(wrapd(x, 0.0)) < 0.003
        c[seam] *= 0.82
    elif kind == "stripe":
        f = (x * n) % 1.0
        wide = f < 0.5
        pin = (np.abs(f - 0.75) < 0.04)
        c = flat_col(col)
        c[wide] = hexc(col2)
        c[pin] = np.array(hexc(col2)) * 0.8
        h = fractal(N, 0.8, seed)
        c = shade(c, 0.96 + 0.06 * h)
    elif kind == "mini":
        fx = (x * n + 0.5 * (np.floor(y * n) % 2)) % 1.0
        fy = (y * n) % 1.0
        dx, dy = fx - 0.5, fy - 0.5
        rad = np.sqrt(dx * dx + dy * dy)
        ang = np.arctan2(dy, dx)
        m = (rad < 0.26 * (0.6 + 0.4 * np.cos(5 * ang))) | (rad < 0.06)
        c = flat_col(col)
        c[m] = hexc(col2)
        c[(np.abs(dx - 0.02) < 0.025) & (dy > 0.22) & (dy < 0.42)] = np.array(hexc(col2)) * 0.7
        h = fractal(N, 0.8, seed)
        c = shade(c, 0.96 + 0.06 * h)
    else:  # damask
        fx = (x * n + 0.5 * (np.floor(y * n) % 2)) % 1.0
        fy = (y * n) % 1.0
        dx, dy = np.abs(fx - 0.5), fy - 0.5
        ady = np.abs(dy)
        # A medallion: a pointed oval with an open centre, a leaf curling out each side,
        # a bud above and below, and a small diamond where four medallions meet.
        oval = (dx / 0.17) ** 1.4 + (ady / 0.36) ** 1.4
        m = (oval < 1.0) & ~((dx / 0.09) ** 2 + (ady / 0.2) ** 2 < 1.0)
        m |= (dx / 0.035) ** 2 + (ady / 0.1) ** 2 < 1.0
        for sy in (-1.0, 1.0):
            lx, ly = dx - 0.27, dy - sy * 0.12
            rx = lx * 0.77 + ly * sy * 0.64
            ry = -lx * sy * 0.64 + ly * 0.77
            m |= (rx / 0.13) ** 2 + (ry / 0.05) ** 2 < 1.0
            m |= (dx / 0.05) ** 2 + ((dy - sy * 0.43) / 0.05) ** 2 < 1.0
        cx2, cy2 = np.abs((fx + 0.5) % 1.0 - 0.5), np.abs((fy + 0.5) % 1.0 - 0.5)
        m |= (cx2 + cy2) < 0.06
        h = fractal(N, 0.8, seed)
        c = flat_col(col)
        c[m] = hexc(col2)
        c = shade(c, 0.95 + 0.08 * h)
    save(cat, name, c, h if kind in ("linen", "grasscloth") else None, 1.0)


def panel_wood(cat, name, light, dark, seed, cols=2, rows=1, raised=True):
    """Wood wainscot paneling: stiles and rails round raised (or flat) panels."""
    x, y = coords()
    fx, fy = (x * cols) % 1.0, (y * rows) % 1.0
    g = wood_grain(N, seed, rings=10.0).T          # grain up the wall
    gr = wood_grain(N, seed + 3, rings=10.0)       # across, for the rails
    stile = (fx < 0.12) | (fx > 0.88)
    rail = ((fy < 0.1) | (fy > 0.9)) & ~stile
    grain = np.where(rail, gr, g)
    c = mix(hexc(dark), hexc(light), np.clip(0.25 + 0.75 * grain, 0, 1))
    inner = joints(np.clip((fx - 0.12) / 0.76, 0, 1), np.clip((fy - 0.1) / 0.8, 0, 1), 0.1, 0.07)
    frame = stile | rail
    h = np.where(frame, 1.0, 0.55 + (0.45 * inner if raised else 0.0))
    edge = (~frame) & (inner < 0.25)
    c[edge] *= 0.72
    seam = (np.abs(fx - 0.12) < 0.006) | (np.abs(fx - 0.88) < 0.006) | ((np.abs(fy - 0.1) < 0.006) | (np.abs(fy - 0.9) < 0.006)) & ~stile
    c[seam] *= 0.6
    save(cat, name, c, smooth(h, 2) + grain * 0.05, 2.0)


def slats(cat, name, light, dark, n, seed, gap="#141312"):
    """Vertical timber slats with dark gaps between."""
    x, y = coords()
    f = (x * n) % 1.0
    sid = np.floor(x * n).astype(int)
    tone = rng(seed).random(n)[sid]
    g = wood_grain(N, seed, rings=8.0).T
    c = mix(hexc(dark), hexc(light), np.clip(0.3 + 0.7 * g, 0, 1) * (0.75 + 0.25 * tone))
    gapm = f < 0.22
    c[gapm] = hexc(gap)
    rnd = np.clip(np.minimum(f - 0.22, 1.0 - f) / 0.12, 0, 1)
    c = shade(c, np.where(gapm, 1.0, 0.8 + 0.2 * rnd))
    save(cat, name, c, np.where(gapm, 0.0, 0.6 + 0.4 * rnd), 2.5)


def stone_blocks(cat, name, rows, cols, base, base2, seed, joint="#8d8778", jw=0.012, rustic=False, speck=None, offset=0.5):
    """Ashlar: courses of cut stone, every other course half a block along. rustic: deep
    chamfered joints and a rough face."""
    x, y = coords()
    r = rng(seed)
    cy = np.floor(y * rows).astype(int)
    u = (x + (cy % 2) * offset / cols) % 1.0
    cx = np.floor(u * cols).astype(int)
    fx, fy = (u * cols) % 1.0, (y * rows) % 1.0
    tone = r.random((rows, cols))[cy, cx]
    grainf = fractal(N, 2.2, seed, sx=2.0, sy=0.6)
    c = mix(hexc(base), hexc(base2), np.clip(0.5 * tone + 0.5 * grainf, 0, 1))
    if speck:
        c = chips(c, seed + 30, speck)
    w = jw * (3.0 if rustic else 1.0)
    f = joints(fx, fy, w * cols, w * rows)
    c = mix(flat_col(joint), c, np.clip(f * (1.0 if rustic else 4.0), 0, 1) if not rustic else f ** 0.5)
    rough = fractal(N, 1.2, seed + 5)
    h = smooth(f, 2) + (0.35 if rustic else 0.08) * rough
    save(cat, name, shade(c, 0.94 + 0.08 * rough), h, 3.5 if rustic else 2.0)


def brick(cat, name, colours, mortar, seed, rows=12, cols=4, flash=0.0):
    """Running bond brick: a blend of colours, some bricks flashed dark."""
    x, y = coords()
    r = rng(seed)
    cy = np.floor(y * rows).astype(int)
    u = (x + (cy % 2) * 0.5 / cols) % 1.0
    cx = np.floor(u * cols).astype(int)
    fx, fy = (u * cols) % 1.0, (y * rows) % 1.0
    pal = np.array([hexc(h) for h in colours])
    pick = r.integers(0, len(colours), (rows, cols))[cy, cx]
    tone = r.random((rows, cols))[cy, cx]
    c = pal[pick] * (0.9 + 0.2 * tone)[..., None]
    if flash > 0.0:
        dark = r.random((rows, cols))[cy, cx] < flash
        c[dark] *= 0.62
    face = fractal(N, 0.8, seed + 1)
    c = shade(c, 0.9 + 0.18 * face)
    f = joints(fx, fy, 0.03, 0.1)
    c = mix(flat_col(mortar), c, np.clip(f * 2.0, 0, 1))
    save(cat, name, c, smooth(np.clip(f * 2.0, 0, 1), 1) + 0.15 * face, 2.5)


def lap_siding(cat, name, col, seed, laps=12, batten=False):
    """Lap siding (4 in exposure) or board and batten."""
    x, y = coords()
    emboss = fractal(N, 1.0, seed, sx=10.0, sy=0.3)
    if batten:
        f = (x * 4) % 1.0
        bat = np.abs(f - 0.5) > 0.42
        emb = fractal(N, 1.0, seed, sx=0.3, sy=10.0)
        c = shade(flat_col(col), 0.94 + 0.08 * emb)
        edge = (np.abs(np.abs(f - 0.5) - 0.42) < 0.012)
        c[edge] *= 0.7
        c[bat] *= 1.03
        save(cat, name, np.clip(c, 0, 1), np.where(bat, 1.0, 0.5) + emb * 0.1, 2.0)
        return
    f = (y * laps) % 1.0
    c = shade(flat_col(col), 0.94 + 0.08 * emboss)
    c = shade(c, 0.86 + 0.14 * np.clip(f / 0.25, 0, 1))        # the shadow under the lap above
    c[f > 0.965] *= 0.6
    save(cat, name, c, f + emboss * 0.08, 2.0)


def shingles(cat, name, col, seed, courses=8, tabs=4, architectural=False):
    """Asphalt shingles: three-tab, or architectural (random tab widths and thickness)."""
    x, y = coords()
    r = rng(seed)
    cy = np.floor(y * courses).astype(int)
    fy = (y * courses) % 1.0
    off = r.random(courses) if architectural else (np.arange(courses) % 2) * 0.5 / tabs
    u = (x + off[cy]) % 1.0
    cx = np.floor(u * tabs).astype(int)
    fx = (u * tabs) % 1.0
    tone = r.random((courses, tabs))[cy, cx]
    gran = fractal(N, 0.1, seed)
    blend = fractal(N, 1.8, seed + 1)
    c = shade(flat_col(col), (0.72 + 0.3 * gran) * (0.9 + 0.12 * blend) * (0.86 + (0.28 if architectural else 0.12) * tone))
    slot = (fx < 0.03) & (fy > (0.15 if architectural else 0.4))
    butt = fy > 0.94
    c[slot | butt] *= 0.45
    lift = np.where(architectural, 0.4 * tone, 0.0)
    save(cat, name, c, fy * 0.6 + lift + gran * 0.25 - (slot | butt) * 0.6, 2.5)


def stucco(cat, name, col, seed, coarse=False):
    """Sand-finish stucco / EIFS."""
    sand = fractal(N, 0.6 if coarse else 0.3, seed)
    cloud = fractal(N, 2.6, seed + 1)
    c = shade(flat_col(col), 0.9 + 0.12 * sand + 0.05 * cloud)
    save(cat, name, c, smooth(sand, 1 if coarse else 0), 2.5 if coarse else 1.5)


def steel_plate(cat, name, col, seed, n=2):
    """Brushed steel plates with seams and a rivet at each corner."""
    x, y = coords()
    brush = fractal(N, 1.0, seed, sx=14.0, sy=0.2)
    c = shade(flat_col(col), 0.88 + 0.2 * brush)
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    f = joints(fx, fy, 0.008, 0.008)
    c = mix(np.array(hexc(col)) * 0.45 + np.zeros((N, N, 3)), c, f)
    h = smooth(f, 1) * 0.6
    for px in (0.06, 0.5, 0.94):
        for py in (0.06, 0.94):
            for a, b in ((px, py), (py, px)):
                d = np.sqrt((fx - a) ** 2 + (fy - b) ** 2)
                riv = d < 0.022
                c[riv] = np.array(hexc(col)) * (1.15 - 6.0 * d[riv])[..., None]
                h = np.maximum(h, np.clip(1.0 - d / 0.022, 0, 1) * 1.2)
    save(cat, name, np.clip(c, 0, 1), h, 2.5)


# ---------------------------------------------------------------- ceilings, counters, fabric

def act(cat, name, nx, ny, col, seed, kind="fissured", grid="#dcdcda"):
    """Lay-in ceiling tile nx x ny to a repeat: fissured, fine, smooth (washable) or tegular."""
    x, y = coords()
    fx, fy = (x * nx) % 1.0, (y * ny) % 1.0
    c = flat_col(col)
    h = np.ones((N, N))
    if kind == "fissured":
        fis = fractal(N, 0.9, seed, sx=4.0, sy=0.7)
        m = fis > np.quantile(fis, 0.9)
        c[m] *= 0.72
        h -= m * 0.6
    if kind in ("fissured", "fine", "tegular"):
        pin = fractal(N, 0.0, seed + 1)
        m = pin > np.quantile(pin, 0.95 if kind != "fine" else 0.9)
        c[m] *= 0.82 if kind != "fine" else 0.88
        h -= m * 0.3
    c = shade(c, 0.97 + 0.03 * fractal(N, 2.4, seed + 2))
    f = joints(fx, fy, 0.014 * nx / 2.0, 0.014 * ny / 2.0)
    if kind == "tegular":
        rev = joints(fx, fy, 0.045 * nx / 2.0, 0.045 * ny / 2.0)
        c = shade(c, 0.86 + 0.14 * rev)
        h *= 0.5 + 0.5 * rev
    c = mix(flat_col(grid), c, np.clip(f * 3.0, 0, 1))
    save(cat, name, c, smooth(h * np.clip(f * 3.0, 0, 1) + (1 - np.clip(f * 3.0, 0, 1)) * 0.9, 1), 1.5)


def coffer(cat, name, beam, panel, line, seed, n=2, wood=False):
    """Coffered ceiling: beams round recessed panels, a fine line of gilt inside each."""
    x, y = coords()
    fx, fy = (x * n) % 1.0, (y * n) % 1.0
    d = np.minimum(np.minimum(fx, 1 - fx), np.minimum(fy, 1 - fy))
    is_beam = d < 0.11
    g = wood_grain(N, seed, rings=9.0) if wood else fractal(N, 2.2, seed)
    c = np.where(is_beam[..., None], mix(np.array(hexc(beam)) * 0.8, hexc(beam), g), flat_col(panel) * (0.95 + 0.05 * fractal(N, 2.0, seed + 1))[..., None])
    step = (d >= 0.11) & (d < 0.16)
    c[step] *= 0.78
    c[(d >= 0.175) & (d < 0.19)] = hexc(line)
    h = np.where(is_beam, 1.0, np.where(step, 0.5, 0.2))
    save(cat, name, c, smooth(h, 2), 3.0)


def laminate(cat, name, base, spec, seed, boomerang=None):
    """Countertop laminate: fine speckle, or the 50s boomerang print."""
    x, y = coords()
    c = shade(flat_col(base), 0.97 + 0.05 * fractal(N, 2.0, seed))
    c = chips(c, seed + 10, spec)
    if boomerang:
        r = rng(seed)
        for i in range(26):
            cx, cy, a = r.random(), r.random(), r.random() * 6.28
            dx, dy = wrapd(x, cx), wrapd(y, cy)
            rx = dx * np.cos(a) + dy * np.sin(a)
            ry = -dx * np.sin(a) + dy * np.cos(a)
            m = (np.abs(ry - 9.0 * rx * rx) < 0.008) & (np.abs(rx) < 0.05)
            c[m] = hexc(boomerang[i % len(boomerang)])
    save(cat, name, c)


def granite(cat, name, base, spec, seed):
    c = shade(flat_col(base), 0.9 + 0.14 * fractal(N, 1.6, seed))
    c = chips(c, seed + 10, spec, beta=0.7)
    c = chips(c, seed + 20, [(spec[0][0], 0.05)], beta=0.0)
    save(cat, name, c)


def fabric_panel(cat, name, col, seed, n=2, ribbed=False):
    """Fabric-wrapped acoustic wall panels, n to a repeat."""
    x, y = coords()
    warp = fractal(N, 0.5, seed, sx=0.15, sy=5.0)
    weft = fractal(N, 0.5, seed + 1, sx=5.0, sy=0.15)
    h = 0.5 * warp + 0.5 * weft
    c = shade(flat_col(col), 0.86 + 0.24 * h)
    if ribbed:
        rib = 0.5 + 0.5 * np.sin(2 * np.pi * x * 48)
        c = shade(c, 0.85 + 0.15 * rib)
        h = h * 0.4 + rib * 0.6
    fx = (x * n) % 1.0
    seam = np.minimum(fx, 1 - fx) < 0.012
    c[seam] *= 0.45
    save(cat, name, c, h * (~seam), 2.0)


def drape(cat, name, col, seed, folds=7):
    """A pleated curtain: soft vertical folds."""
    x, y = coords()
    wob = fractal(N, 3.0, seed, sx=0.4, sy=3.0)
    f = 0.5 + 0.5 * np.sin(2 * np.pi * (x * folds + 0.35 * (wob - 0.5)))
    f2 = 0.5 + 0.5 * np.sin(2 * np.pi * (x * folds * 2.0 + 1.3 + 0.5 * (wob - 0.5)))
    fold = 0.75 * f + 0.25 * f2
    weave = fractal(N, 0.4, seed + 1)
    c = shade(flat_col(col), (0.45 + 0.75 * fold) * (0.95 + 0.08 * weave))
    save(cat, name, np.clip(c, 0, 1), fold, 3.0)


def velvet(cat, name, col, seed):
    """Crushed velvet wall panels: a soft sheen that shifts across the pile."""
    nap = fractal(N, 2.6, seed)
    fine = fractal(N, 0.5, seed + 1)
    c = shade(flat_col(col), 0.7 + 0.5 * nap ** 1.5 + 0.06 * fine)
    x, y = coords()
    tuft = np.minimum(np.minimum((x * 2) % 1.0, 1 - (x * 2) % 1.0), np.minimum((y * 2) % 1.0, 1 - (y * 2) % 1.0)) < 0.01
    c[tuft] *= 0.5
    save(cat, name, np.clip(c, 0, 1), nap * 0.5 - tuft * 0.5, 1.5)


def deco_fan(cat, name, ground, fan, line, seed, n=4):
    """Art deco scallops: overlapping fans in rows, each ribbed, outlined in gilt."""
    x, y = coords()
    c = flat_col(ground)
    best = np.full((N, N), -1.0)
    for row in range(-1, n * 2 + 1):
        cy = row / (n * 2.0)
        offx = 0.5 / n if row % 2 else 0.0
        dy = y - cy
        dy = np.where(dy > 0.5, dy - 1.0, np.where(dy < -0.5, dy + 1.0, dy))
        dx = ((x - offx) * n + 0.5) % 1.0 - 0.5
        rad = np.sqrt((dx / n) ** 2 + dy ** 2) * n
        inside = (rad < 0.62) & (dy <= 0.0)
        newer = inside & (cy > best)
        ang = np.arctan2(-dy * n, dx)
        rib = (np.cos(ang * 14) > 0.55)
        fill = np.where(rib[..., None], np.array(hexc(fan)) * 0.82, np.array(hexc(fan)))
        ring = np.abs(rad - 0.59) < 0.03
        ring2 = np.abs(rad - 0.3) < 0.02
        fill = np.where((ring | ring2)[..., None], np.array(hexc(line)), fill)
        c = np.where(newer[..., None], fill, c)
        best = np.where(newer, cy, best)
    save(cat, name, shade(c, 0.95 + 0.08 * fractal(N, 1.0, seed)))


def starfield(cat, name, sky, seed, nebula=None):
    """A black auditorium ceiling with fibre-optic stars."""
    x, y = coords()
    c = shade(flat_col(sky), 0.8 + 0.4 * fractal(N, 2.4, seed))
    if nebula:
        cloud = fractal(N, 3.0, seed + 3)
        c = mix(c, flat_col(nebula), np.clip((cloud - 0.55) * 1.6, 0, 0.5))
    r = rng(seed)
    for i in range(150):
        dx, dy = wrapd(x, r.random()), wrapd(y, r.random())
        d2 = dx * dx + dy * dy
        s = r.uniform(0.0008, 0.0026)
        c += np.exp(-d2 / (s * s))[..., None] * np.array([1.0, 0.97, 0.88]) * r.uniform(0.4, 1.0)
    save(cat, name, np.clip(c, 0, 1))


# ---------------------------------------------------------------- the pools

def hospital():
    V, W = "floors/vinyl", "walls"
    sheet_vinyl(V, "hosp_sheet_vinyl_blue@4ft", "#a9bccb", [("#e6edf2", 0.1), ("#6f8799", 0.07), ("#c9d6de", 0.12)], 2001)
    sheet_vinyl(V, "hosp_sheet_vinyl_sand@4ft", "#d2c4a8", [("#efe7d6", 0.1), ("#a8956f", 0.07), ("#c0ae8c", 0.1)], 2002)
    sheet_vinyl(V, "hosp_sheet_vinyl_sage@4ft", "#b4c4b0", [("#e3ebdf", 0.1), ("#7e947a", 0.07), ("#cdd9c8", 0.1)], 2003)
    sheet_vinyl(V, "hosp_sheet_vinyl_speckle_grey@4ft", "#b9bab8", [("#eeeeec", 0.12), ("#7d7f80", 0.08), ("#5c6f84", 0.03)], 2004)
    terrazzo("floors/terrazzo", "hosp_terrazzo_cream_blue@4ft", "#e2dccd", [("#8fa3b8", 0.07), ("#f7f4ec", 0.08), ("#5f7186", 0.04), ("#b8ae98", 0.08)], 2011, strip="#a9a9a4")
    terrazzo("floors/terrazzo", "hosp_terrazzo_grey_green@4ft", "#c4c5c1", [("#7f9a86", 0.07), ("#efefec", 0.08), ("#4f6657", 0.04), ("#8e908d", 0.08)], 2012, strip="#a9a9a4")
    tile_grid("floors/tile", "hosp_porcelain_ivory@4ft", 2, 2, "#e4decf", "#a8a294", 2021, jw=0.006, tone=0.04)
    tile_grid("floors/tile", "hosp_porcelain_pewter@4ft", 2, 2, "#a9abaa", "#7a7c7b", 2022, jw=0.006, tone=0.04)
    sheet_vinyl("floors/tile", "hosp_epoxy_quartz_grey@4ft", "#a4a8a8", [("#e3e5e4", 0.2), ("#6a6f70", 0.18), ("#3c4042", 0.06)], 2031, seam=False)
    sheet_vinyl("floors/tile", "hosp_epoxy_quartz_blue@4ft", "#8ea3b2", [("#dfe8ee", 0.2), ("#586d7d", 0.18), ("#2e3d49", 0.06)], 2032, seam=False)
    planks("floors/wood", "hosp_lvp_maple@4ft", 8, "#d9c19a", "#b79b70", 2041, groove=0.7, bump=0.8)
    planks("floors/wood", "hosp_lvp_ash_grey@4ft", 8, "#bdb5a7", "#938b7d", 2042, groove=0.7, bump=0.8)
    act("ceilings", "hosp_act_2x2_fine@4ft", 2, 2, "#f0efeb", 2051, kind="fine")
    act("ceilings", "hosp_act_2x4_clean@4ft", 2, 1, "#f4f4f1", 2052, kind="smooth")
    tile_grid("walls/tile", "hosp_ceramic_seafoam_4in@2ft", 6, 6, ["#b5d2c6", "#aecdc0", "#bcd7cc"], "#e4e6e2", 2061, jw=0.035, tone=0.03, cloud=0.02)
    tile_grid("walls/tile", "hosp_ceramic_white_stack@2ft", 4, 8, "#eeeeea", "#c5c7c4", 2062, jw=0.03, tone=0.02, cloud=0.02)
    tile_grid("walls/tile", "hosp_ceramic_blue_band@2ft", 6, 6, ["#e9ebe8", "#e9ebe8", "#7fa3c0"], "#d3d5d2", 2063, jw=0.035, pattern="rows", tone=0.02, cloud=0.02)
    for nm, col, sd in [("oat", "#d8cfbb", 2071), ("mist", "#c3ced1", 2072), ("sage", "#c2cdbb", 2073), ("blush", "#dcc8bf", 2074)]:
        wallcover(W, "hosp_wallcover_linen_%s@4ft" % nm, col, sd, kind="linen")
    slats(W, "hosp_feature_slat_maple@4ft", "#d7bb8c", "#b3925f", 12, 2081, gap="#3a3128")
    stone_blocks(W, "hosp_feature_stone_ledge@4ft", 8, 2, "#b5a890", "#8f846f", 2082, joint="#5f584b", jw=0.01, rustic=True)
    panel_wood(W, "hosp_feature_panel_birch@4ft", "#dcc7a0", "#bea77c", 2083, cols=2, rows=1, raised=False)
    brick("exterior/brick", "hosp_brick_tan_blend@32in", ["#b99873", "#c7a987", "#a98560", "#bfa27e"], "#c9c3b5", 2091)
    brick("exterior/brick", "hosp_brick_cream_ironspot@32in", ["#d6c6a4", "#cdbc98", "#dccfb0"], "#bdb7a8", 2092, flash=0.12)
    stucco("exterior/stucco", "hosp_eifs_white@4ft", "#e8e6df", 2095)
    stucco("exterior/stucco", "hosp_eifs_sand@4ft", "#d6c8ac", 2096)


def bank():
    marble("floors/marble", "bank_marble_checker_verde@4ft", 2, [("#ece8df", "#d9d3c6", "#9c968a"), ("#2f4a3a", "#1f3529", "#9fb5a4")], 2101)
    marble("floors/marble", "bank_marble_carrara_gold@4ft", 2, [("#efece6", "#dedad2", "#b79a5c")], 2102)
    marble("floors/marble", "bank_marble_crema_rosso@4ft", 2, [("#e6d8bd", "#d6c5a4", "#b89c74"), ("#7a2f2a", "#5e221f", "#d8b9a8")], 2103)
    carpet_motif("floors/carpet", "bank_carpet_trellis_navy@2ft", "#1f2c48", "#7f8db0", 2111, n=4, kind="trellis", accent="#c2a85a")
    carpet_motif("floors/carpet", "bank_carpet_pindot_burgundy@2ft", "#5a1f26", "#b08a62", 2112, n=6, kind="pindot")
    carpet_motif("floors/carpet", "bank_carpet_fleur_green@2ft", "#1f3b2e", "#b7a25e", 2113, n=4, kind="fleur", accent="#7a2f2a")
    carpet_motif("floors/carpet", "bank_carpet_ogee_charcoal@2ft", "#2c2d31", "#8a8d94", 2114, n=4, kind="ogee", accent="#b7a25e")
    panel_wood("walls/paneling", "bank_panel_mahogany_raised@4ft", "#7a3b26", "#4a1f14", 2121, cols=2, rows=1, raised=True)
    panel_wood("walls/paneling", "bank_panel_oak_golden@4ft", "#b98a4e", "#8a6232", 2122, cols=2, rows=2, raised=True)
    panel_wood("walls/paneling", "bank_panel_cherry_flat@4ft", "#8f4a2c", "#5e2c18", 2123, cols=3, rows=1, raised=False)
    stone_blocks("walls", "bank_travertine_vein_cut@4ft", 2, 1, "#dccbad", "#c5b08a", 2131, joint="#a8987a", jw=0.004, offset=0.0)
    stone_blocks("walls", "bank_travertine_silver@4ft", 2, 2, "#c9c5ba", "#aeaa9f", 2132, joint="#8c897f", jw=0.004)
    coffer("ceilings", "bank_plaster_coffer@4ft", "#efebe0", "#e3ddcf", "#c2a85a", 2141, n=1)
    coffer("ceilings", "bank_plaster_coffer_oak@4ft", "#8a6232", "#ebe6da", "#c2a85a", 2142, n=1, wood=True)
    stone_blocks("exterior/stone", "bank_granite_ashlar@8ft", 6, 3, "#9c9a98", "#868482", 2151, joint="#5f5d5b", speck=[("#3a3a3c", 0.12), ("#d8d6d2", 0.1)])
    stone_blocks("exterior/stone", "bank_limestone_rusticated_deep@8ft", 6, 3, "#d2c8b2", "#beb49c", 2152, joint="#6f6858", rustic=True)
    stone_blocks("exterior/stone", "bank_marble_ashlar_white@8ft", 5, 2, "#e6e3dc", "#d4d0c7", 2153, joint="#9c998f")
    stucco("exterior/stucco", "eifs_buff@4ft", "#d9c9a3", 2161)
    tile_grid("floors/tile", "bank_porcelain_slate_24@4ft", 2, 2, "#5c6066", "#3e4146", 2171, jw=0.006, tone=0.08, cloud=0.12)
    steel_plate("walls", "vault_steel_plate@4ft", "#9a9c9c", 2181, n=2)
    steel_plate("walls", "vault_steel_plate_blued@4ft", "#6c7480", 2182, n=2)


def theater():
    C, W = "floors/carpet", "walls"
    carpet_cinema(C, "cinema_arcade_planets@6ft", "#14102e", ["#ff3e8a", "#2fd6e0", "#f6d53a", "#8a4bff", "#39e07a"], 2201, kind="arcade")
    carpet_cinema(C, "cinema_arcade_cosmic_blue@6ft", "#0c1c3a", ["#ff7a2e", "#f6d53a", "#ff3e8a", "#7fe0ff"], 2202, kind="arcade")
    carpet_cinema(C, "cinema_starburst_teal@3ft", "#0f3b40", ["#f2c14e", "#e9e2c8", "#e0582e"], 2203, kind="starburst", count=18)
    carpet_cinema(C, "cinema_starburst_plum@3ft", "#3a1638", ["#f2c14e", "#f08a9c", "#e9e2c8"], 2204, kind="starburst", count=18)
    carpet_cinema(C, "cinema_confetti_gold@6ft", "#3a2a10", ["#f2c14e", "#e0582e", "#f4ead0", "#8a2f2a"], 2205, kind="confetti")
    carpet_cinema(C, "cinema_lattice_emerald@4ft", "#103428", ["#c2a85a", "#f0e2ae", "#7a1f26"], 2206, kind="lattice")
    carpet_cinema(C, "cinema_diamond_navy_gold@4ft", "#162548", ["#22386a", "#c2a85a", "#c2a85a"], 2207, kind="diamond")
    carpet_plain(C, "cinema_plain_wine@2ft", "#4a1422", 2211, fleck="#6a2a3a")
    carpet_plain(C, "cinema_plain_midnight@2ft", "#161a2e", 2212, fleck="#2c3352")
    deco_fan(W, "deco_fan_teal@4ft", "#0f3b40", "#1d6a6e", "#c2a85a", 2221)
    deco_fan(W, "deco_fan_black_gold@4ft", "#141416", "#2a2a2e", "#c9aa55", 2222)
    velvet(W, "velvet_emerald@4ft", "#145238", 2231)
    velvet(W, "velvet_gold@4ft", "#9a7524", 2232)
    slats(W, "lobby_slat_walnut@4ft", "#7a5234", "#4f3220", 14, 2241)
    panel_wood(W, "lobby_mahogany_panel@8ft", "#7a3b26", "#4a1f14", 2242, cols=4, rows=2, raised=True)
    fabric_panel(W, "acoustic_wine@4ft", "#5a1c2a", 2251)
    fabric_panel(W, "acoustic_midnight@4ft", "#1c2440", 2252)
    fabric_panel(W, "acoustic_ribbed_plum@4ft", "#40203e", 2253, ribbed=True)
    drape(W, "drape_teal@4ft", "#0f5a5e", 2261)
    drape(W, "drape_royal_blue@4ft", "#1c3a8a", 2262)
    coffer("ceilings", "coffer_black_gold@8ft", "#1a1a1c", "#26262a", "#c9aa55", 2271, n=4)
    coffer("ceilings", "coffer_oxblood_gold@8ft", "#5a1c20", "#efe6d2", "#c9aa55", 2272, n=4)
    starfield("ceilings", "aud_starfield_deep_blue@8ft", "#060a1a", 2273, nebula="#1a1440")
    terrazzo("floors/terrazzo", "theater_terrazzo_plum_brass@8ft", "#4a2a44", [("#c9a9c2", 0.06), ("#f0e6ee", 0.05), ("#2a1626", 0.06), ("#b8923f", 0.03)], 2281, strip="#b8923f")
    laminate("counters", "concession_laminate_teal_boomerang@2ft", "#1d6a6e", [("#2a8286", 0.1)], 2291, boomerang=["#f4ead0", "#f2c14e", "#141416"])


def mall():
    M, W = "floors/marble", "walls"
    granite(M, "mall_granite_rose@4ft", "#b98f86", [("#5a3f3c", 0.14), ("#ead8d2", 0.12), ("#8a625c", 0.16)], 2301)
    granite(M, "mall_granite_green@4ft", "#3f5a4c", [("#1c2a24", 0.16), ("#a9bfb0", 0.08), ("#5f7a6a", 0.14)], 2302)
    marble(M, "mall_marble_checker_nero@4ft", 2, [("#ece8df", "#d9d3c6", "#9c968a"), ("#1d1d20", "#2a2a2e", "#c9c6c0")], 2303)
    marble(M, "mall_marble_crema_tile@4ft", 2, [("#e9dcc2", "#d9c9a8", "#b89c74")], 2304)
    stone_blocks(M, "mall_travertine_noce@54in", 3, 3, "#b89a72", "#a2835c", 2305, joint="#7c6648", jw=0.003, offset=0.0)
    tile_grid("floors/tile", "mall_porcelain_24_white@4ft", 2, 2, "#e9e8e3", "#a9a8a2", 2311, jw=0.005, tone=0.03)
    tile_grid("floors/tile", "mall_porcelain_12x24_slate@4ft", 2, 4, "#6a6e73", "#45484c", 2312, jw=0.005, offset=0.5, tone=0.08, cloud=0.1)
    tile_grid("floors/tile", "mall_porcelain_checker_sand@4ft", 4, 4, ["#dccfb4", "#b9a785"], "#8f8672", 2313, jw=0.008, pattern="checker", tone=0.04)
    tile_grid("floors/tile", "mall_quarry_charcoal@4ft", 6, 6, ["#4a4744", "#55514d", "#403d3a"], "#2a2826", 2314, jw=0.03, tone=0.1)
    terrazzo("floors/terrazzo", "mall_terrazzo_brass_teal@8ft", "#bcd0cc", [("#5f8a84", 0.08), ("#f2f6f4", 0.07), ("#2f5a55", 0.04), ("#c2a85a", 0.02)], 2321, strip="#b8923f")
    terrazzo("floors/terrazzo", "mall_terrazzo_zinc_grey@8ft", "#c9c8c4", [("#77797a", 0.08), ("#f4f3ef", 0.08), ("#3f4244", 0.04), ("#a39a88", 0.05)], 2322, strip="#9a9b9a")
    herringbone("floors/wood", "mall_oak_herringbone_dark@4ft", 12, "#7a5636", "#4f3420", 2331)
    parquet("floors/wood", "mall_oak_parquet_honey@4ft", 4, 5, "#c79a5c", "#9a7038", 2332)
    planks("floors/wood", "mall_lvp_driftwood@8ft", 12, "#b9ad9a", "#8f8370", 2333, groove=0.65, bump=0.8)
    carpet_motif("floors/carpet", "mall_carpet_tile_teal@4ft", "#2f5a5e", "#3f7074", 2341, n=2, kind="ogee")
    carpet_motif("floors/carpet", "mall_carpet_tile_plum@4ft", "#4a2f4a", "#604060", 2342, n=4, kind="pindot")
    for nm, col, sd in [("sage", "#c5cfbc", 2351), ("blush", "#e2cdc4", 2352), ("sky", "#c6d6de", 2353)]:
        c = shade(flat_col(col), 0.93 + 0.1 * fractal(N, 2.8, sd) + 0.03 * fractal(N, 1.0, sd + 1))
        save(W, "mall_plaster_%s@6ft" % nm, c, smooth(fractal(N, 2.0, sd + 2), 2), 0.8)
    stone_blocks(W, "mall_stone_sandstone@8ft", 6, 3, "#d6bf96", "#c2a87c", 2361, joint="#9c8562")
    stone_blocks(W, "mall_stone_slate_ledge@4ft", 10, 2, "#5f646a", "#484c52", 2362, joint="#2c2e31", jw=0.008, rustic=True)
    slats(W, "mall_slat_ash@4ft", "#d9cfba", "#b5a98f", 14, 2363, gap="#2a2824")
    slats(W, "mall_slat_ebony@4ft", "#3a302a", "#241c18", 14, 2364, gap="#0c0b0a")
    brick(W, "mall_brick_painted_charcoal@32in", ["#3c3d40", "#434447", "#38393c"], "#303134", 2365)
    wallcover(W, "mall_wallpaper_stripe_navy@2ft", "#e9e4d6", 2371, kind="stripe", col2="#26365a", n=8)
    wallcover(W, "mall_wallpaper_damask_gold@2ft", "#e6d6a8", 2372, kind="damask", col2="#c9aa55", n=3)
    wallcover(W, "mall_wallpaper_grasscloth@4ft", "#b9a983", 2373, kind="grasscloth")
    tile_grid("walls/tile", "mall_mosaic_green@2ft", 24, 24, ["#2f7a5a", "#3f9070", "#5aa888", "#9ccdb6", "#225f45"], "#d8d4cc", 2381, jw=0.12, tone=0.0, cloud=0.0, bump=1.5)
    tile_grid("walls/tile", "mall_subway_black@2ft", 4, 8, "#1e1e20", "#8a8a88", 2382, jw=0.03, offset=0.5, tone=0.05)
    act("ceilings", "mall_act_tegular@4ft", 2, 2, "#f0efeb", 2391, kind="tegular")
    x, y = coords()
    fy2 = (y * 24) % 1.0
    gap = fy2 < 0.25
    for nm, col, sd in [("bronze", "#7a6248", 2392), ("white", "#eeeeec", 2393)]:
        c = shade(flat_col(col), 0.94 + 0.06 * np.sin(2 * np.pi * fy2))
        c[gap] = hexc("#1c1c1e")
        save("ceilings", "mall_metal_linear_%s@4ft" % nm, c, (~gap).astype(float), 2.0)
    stucco("exterior/stucco", "eifs_cream_coarse@4ft", "#e3d8bd", 2395, coarse=True)
    stucco("exterior/stucco", "eifs_tan_warm@4ft", "#cdb690", 2396)


def school():
    V = "floors/vinyl"
    tile_grid(V, "vct_scatter_red@4ft", 4, 4, ["#d8d0be"] * 6 + ["#9a2f2a"], "#b5ad9c", 2401, jw=0.004, tone=0.05, cloud=0.08, bump=0.3)
    tile_grid(V, "vct_scatter_royal@4ft", 4, 4, ["#cfd0cc"] * 6 + ["#24468a"], "#a9aaa6", 2402, jw=0.004, tone=0.05, cloud=0.08, bump=0.3)
    tile_grid(V, "vct_green_gold_checker@4ft", 4, 4, ["#2f5a40", "#c9a84e"], "#6f6a50", 2403, jw=0.004, pattern="checker", tone=0.05, cloud=0.08, bump=0.3)
    tile_grid(V, "vct_stripe_navy@4ft", 4, 4, ["#d9d6cc", "#d9d6cc", "#d9d6cc", "#1f2f55"], "#aaa79d", 2404, jw=0.004, pattern="rows", tone=0.05, cloud=0.08, bump=0.3)
    tile_grid(V, "vct_charcoal@4ft", 4, 4, ["#4a4c4e", "#55575a"], "#333537", 2405, jw=0.004, tone=0.06, cloud=0.1, bump=0.3)
    terrazzo("floors/terrazzo", "terrazzo_maroon@4ft", "#7a3238", [("#c9a9a4", 0.07), ("#f0e6e2", 0.06), ("#4a1a20", 0.05), ("#a8963f", 0.03)], 2411)
    terrazzo("floors/terrazzo", "terrazzo_navy@4ft", "#2f3f5f", [("#9aa9c4", 0.07), ("#eef0f4", 0.06), ("#1a2438", 0.05), ("#c2a85a", 0.03)], 2412)
    brick("exterior/brick", "brick_orange_flashed@32in", ["#b5663a", "#c27646", "#a85a32"], "#c2bcae", 2421, flash=0.18)
    brick("exterior/brick", "brick_chocolate@32in", ["#5a3a2c", "#684434", "#4f3226"], "#a8a294", 2422)
    brick("exterior/brick", "brick_buff_blend@32in", ["#c9ae82", "#d4bc92", "#b99a6c", "#c2a67a"], "#cfc9ba", 2423)
    tile_grid("walls/tile", "glazed_4in_orange@2ft", 6, 6, "#d9803a", "#e6e2d8", 2431, jw=0.035, tone=0.04, cloud=0.02)
    tile_grid("walls/tile", "glazed_4in_sky@2ft", 6, 6, "#9cc4dc", "#e6e2d8", 2432, jw=0.035, tone=0.04, cloud=0.02)
    tile_grid("walls/tile", "mosaic_1in_green@2ft", 24, 24, ["#2f7a5a", "#3f9070", "#5aa888", "#e6ece8"], "#d8d4cc", 2433, jw=0.12, tone=0.0, cloud=0.0, bump=1.5)
    tile_grid("walls/tile", "subway_3x6_blue@2ft", 4, 8, "#7fa3c0", "#e2e4e2", 2434, jw=0.03, offset=0.5, tone=0.04)
    tile_grid("floors/tile", "quarry_charcoal_6in@2ft", 4, 4, ["#4a4744", "#55514d"], "#2a2826", 2441, jw=0.03, tone=0.1)
    tile_grid("floors/tile", "ceramic_2in_green@2ft", 12, 12, ["#7fa890", "#8ab49a", "#75a087"], "#d8d6ce", 2442, jw=0.07, tone=0.03)
    carpet_motif("floors/carpet", "carpet_tile_green@4ft", "#2f4a3a", "#3a5a48", 2451, n=2, kind="ogee")
    carpet_plain("floors/carpet", "loop_gold@2ft", "#9a7a2e", 2452, fleck="#6a5420")
    act("ceilings", "act_2x4_smooth_white@4ft", 2, 1, "#f1f0ec", 2461, kind="smooth")
    stone_blocks("walls", "cmu_split_face_grey@32in", 4, 2, "#a9a8a4", "#96958f", 2471, joint="#7c7b76", jw=0.012, rustic=True)
    stone_blocks("walls", "cmu_ground_face_buff@32in", 4, 2, "#cdbf9f", "#bfb08e", 2472, joint="#a39a82", jw=0.01, speck=[("#8a8068", 0.1), ("#e6dcc4", 0.08)])


def suburban_house():
    W = "walls"
    wallcover(W, "wallpaper_navy_stripe@2ft", "#e6e0d0", 2501, kind="stripe", col2="#2a3a5c", n=6)
    wallcover(W, "wallpaper_mini_floral_blue@2ft", "#ecebdf", 2502, kind="mini", col2="#5f7fa8", n=8)
    wallcover(W, "wallpaper_mini_floral_rose@2ft", "#f0e6dc", 2503, kind="mini", col2="#b0606a", n=8)
    wallcover(W, "wallpaper_damask_sage@2ft", "#cdd6c2", 2504, kind="damask", col2="#aebba0", n=3)
    wallcover(W, "wallpaper_grasscloth_tan@4ft", "#c2b08a", 2505, kind="grasscloth")
    for nm, col, sd in [("sage", "#c3cdb8", 2511), ("taupe", "#cfc4b4", 2512), ("dusty_rose", "#dcc3c0", 2513), ("antique_white", "#e8e2d2", 2514)]:
        paint(W, "paint_%s@2ft" % nm, col, sd)
    panel_wood(W, "paneling_oak_wainscot@4ft", "#b98a4e", "#8a6232", 2521, cols=3, rows=1, raised=False)
    C = "floors/carpet"
    carpet_plain(C, "plush_sage@2ft", "#7f8f72", 2531)
    carpet_plain(C, "plush_beige@2ft", "#b8a88a", 2532)
    carpet_plain(C, "berber_fleck_grey@2ft", "#9a9892", 2533, fleck="#5f5d58")
    carpet_plain(C, "plush_burgundy@2ft", "#6a2a30", 2534)
    planks("floors/wood", "pine_wide_plank@4ft", 6, "#d2a868", "#a67a3e", 2541, lengths=(1.0, 0.5))
    planks("floors/wood", "walnut_strip@4ft", 12, "#6a4630", "#3f2618", 2542)
    parquet("floors/wood", "oak_parquet_block@4ft", 4, 5, "#b98a4e", "#8a6232", 2543)
    tile_grid("floors/vinyl", "vinyl_checker_green@3ft", 4, 4, ["#e6e0cf", "#7f9a80"], "#b9b3a0", 2551, jw=0.004, pattern="checker", tone=0.03, bump=0.3)
    tile_grid("floors/vinyl", "vinyl_stone_look@3ft", 3, 3, ["#b9b0a0", "#a89f8f", "#c4bbab"], "#8a8274", 2552, jw=0.012, tone=0.08, cloud=0.14, bump=0.3)
    tile_grid("floors/tile", "ceramic_terracotta_8in@4ft", 6, 6, ["#b5663a", "#c27646", "#a85a32"], "#cfc6b4", 2561, jw=0.03, tone=0.1)
    tile_grid("floors/tile", "ceramic_slate_blue_12in@4ft", 4, 4, ["#6f7f8f", "#7a8a9a"], "#a9a9a4", 2562, jw=0.02, tone=0.08, cloud=0.1)
    S = "exterior/siding"
    lap_siding(S, "lap_barn_red@4ft", "#8a3a30", 2571)
    lap_siding(S, "lap_grey@4ft", "#a9aba8", 2572)
    lap_siding(S, "lap_forest_green@4ft", "#4a5f4a", 2573)
    lap_siding(S, "board_batten_cream@4ft", "#e3dcc6", 2574, batten=True)
    brick(S, "brick_painted_white@4ft", ["#e6e3da", "#dedbd2", "#eceae2"], "#d2cfc6", 2575, rows=18, cols=6)
    brick(S, "brick_brown_blend@4ft", ["#7a4a36", "#8a5a42", "#6a3e2c", "#94664a"], "#b9b2a2", 2576, rows=18, cols=6, flash=0.1)
    shingles("roofs", "architectural_charcoal@4ft", "#4a4a4c", 2581, architectural=True)
    shingles("roofs", "architectural_driftwood@4ft", "#8a7c6a", 2582, architectural=True)
    shingles("roofs", "three_tab_forest_green@4ft", "#3f5244", 2583)
    shingles("roofs", "three_tab_barn_red@4ft", "#6f3a32", 2584)
    laminate("counters", "laminate_boomerang_aqua@2ft", "#a9d6d0", [("#bfe2dc", 0.1)], 2591, boomerang=["#f4f2e8", "#e6b84a", "#3a3a3c"])
    laminate("counters", "laminate_butcher_look@2ft", "#c9a06a", [("#b98e58", 0.2), ("#d9b47e", 0.15)], 2592)
    granite("counters", "granite_santa_cecilia@2ft", "#c9b58a", [("#5a4634", 0.1), ("#eadfc4", 0.12), ("#8a2f2a", 0.02)], 2593)
    x, y = coords()
    sw = fractal(N, 1.4, 2595, sx=2.0, sy=2.0)
    sweep = 0.5 + 0.5 * np.sin(2 * np.pi * (6 * np.sqrt(wrapd(x, 0.5) ** 2 + wrapd(y, 0.5) ** 2) * 2 + sw))
    save("ceilings", "swirl_plaster_white@2ft", shade(flat_col("#eeece6"), 0.95 + 0.06 * sweep), smooth(sweep, 1), 1.5)
    pick = fractal(N, 1.0, 2596, sx=0.3, sy=8.0)
    c = mix(hexc("#8a6a48"), hexc("#b08a60"), pick)
    f = (x * 8) % 1.0
    c[(f < 0.04)] *= 0.4
    save("fences", "stockade_brown@4ft", c, pick * 0.3 - (f < 0.04) * 0.7, 2.0)
    c = shade(flat_col("#f0efea"), 0.96 + 0.04 * fractal(N, 2.0, 2597))
    f = (x * 12) % 1.0
    c[np.abs(f - 0.5) > 0.36] *= 0.9
    save("fences", "vinyl_white_picket@4ft", c, (np.abs(f - 0.5) < 0.36).astype(float), 2.0)


POOLS = {"hospital": hospital, "bank": bank, "theater": theater, "mall": mall, "school": school, "suburban_house": suburban_house}

if __name__ == "__main__":
    if POOL:
        mt.ROOT = OUT if OUT else os.path.join("assets", "textures", POOL)
        POOLS[POOL]()
    else:
        for pool, fn in POOLS.items():
            mt.ROOT = os.path.join(OUT if OUT else os.path.join("assets", "textures"), pool)
            print(pool)
            fn()
