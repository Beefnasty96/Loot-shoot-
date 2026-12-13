"""Water-stain decals for drop ceilings: irregular tide-mark rings, brown in the middle,
a darker crust at the edge, each one a different shape. RGBA, transparent outside.
Usage: python3 tools/textures/make_stain_decals.py  (writes assets/textures/common/decals)"""
import os
import numpy as np
from PIL import Image

OUT = "assets/textures/common/decals"
N = 256


def noise(seed, beta=2.2):
    r = np.random.default_rng(seed)
    f = np.fft.fftfreq(N)
    k = np.sqrt(f[None, :] ** 2 + f[:, None] ** 2)
    k[0, 0] = 1.0
    spec = (r.normal(size=(N, N)) + 1j * r.normal(size=(N, N))) / k ** (beta / 2.0)
    spec[0, 0] = 0
    a = np.real(np.fft.ifft2(spec))
    return (a - a.min()) / (a.max() - a.min())


def stain(seed):
    r = np.random.default_rng(seed)
    y, x = (np.mgrid[0:N, 0:N] / N - 0.5) * 2.0
    # One to three overlapping blobs (a spreading leak, sometimes a drip line).
    dist = np.full((N, N), 9.0)
    for i in range(r.integers(1, 4)):
        cx, cy = r.uniform(-0.25, 0.25, 2) * (i > 0)
        sx, sy = r.uniform(0.55, 1.0), r.uniform(0.4, 0.9)
        ang = r.uniform(0, np.pi)
        u = (x - cx) * np.cos(ang) + (y - cy) * np.sin(ang)
        v = -(x - cx) * np.sin(ang) + (y - cy) * np.cos(ang)
        d = np.sqrt((u / sx) ** 2 + (v / sy) ** 2) * (1.0 + 0.4 * i)
        dist = np.minimum(dist, d)
    wob = noise(seed * 7 + 1, 3.4) - 0.5
    d = dist + wob * 0.5 + (noise(seed * 7 + 2, 2.4) - 0.5) * 0.04
    edge = 0.78
    inside = np.clip((edge - d) * 6.0, 0, 1)
    ring = np.exp(-((d - edge) ** 2) / 0.0016) * (0.7 + 0.3 * noise(seed * 7 + 4, 2.8))
    # Older, fainter rings inside the newest one.
    rings = sum(np.exp(-((d - edge * f) ** 2) / 0.0009) * 0.5 for f in r.uniform(0.35, 0.9, r.integers(1, 3)))
    blot = noise(seed * 7 + 3, 1.8)
    alpha = inside * (0.18 + 0.25 * blot) + ring * 0.85 + rings * inside * 0.6
    alpha *= np.clip((0.98 - np.sqrt(x * x + y * y)) * 8, 0, 1)      # nothing at the image edge
    alpha = np.clip(alpha * r.uniform(0.6, 1.0), 0, 1)
    tint = np.array([0.62, 0.47, 0.27]) * (0.9 + 0.2 * r.random())
    dark = np.array([0.42, 0.29, 0.15])
    t = np.clip(ring + rings * 0.5, 0, 1)[..., None]
    rgb = tint * (1 - t) + dark * t
    img = np.dstack([np.clip(rgb * 255, 0, 255), alpha[..., None] * 255]).astype(np.uint8)
    return img


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    for i in range(6):
        Image.fromarray(stain(100 + i), "RGBA").save(os.path.join(OUT, "ceiling_stain_%d.png" % i))
    print("wrote", OUT)
