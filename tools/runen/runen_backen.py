"""Runensteine und Siegelring backen (24.12.): gemeißelte Zeichen in gebrochenem Basalt. Braucht numpy, scipy, pillow.
python3 tools/runen/runen_backen.py  ->  assets/look/runen/
stein.webp   Farbe mit Verdeckung, A = Umriss des Steins                       (3x3 Felder, Reihenfolge RuneData.ORDER)
kerbe.png    RG Normale, B Abstand zur Kerbe (0,5 = Rand, heller = innen), A Schreibrichtung 0..1
siegel.png   R Abstand zur Ringkerbe, G Bodenrisse, B verkohlter Fleck, A Umlauf 0..1"""
import re, sys, os
import numpy as np
from PIL import Image
from scipy.ndimage import gaussian_filter as blur, distance_transform_edt as edt, map_coordinates

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/look/runen")
CELL, SS = 256, 2
N = CELL * SS
Y, X = np.mgrid[0:N, 0:N] / N - 0.5 + 0.5 / N


def noise(rng, size, n=N, octaves=5):
    """Wolkenrauschen, Mittel 0, Streuung 1; size = größte Flecken in Bildanteilen. Kachelt."""
    out = np.zeros((n, n))
    for o in range(octaves):
        s = blur(rng.standard_normal((n, n)), size * n / 2 ** o / 2.5, mode="wrap")
        out += s / s.std() * 0.55 ** o
    return out / out.std()


def runes():
    """Name und Striche aus rune_data.gd."""
    src = open(os.path.join(ROOT, "scripts/rune_data.gd"), encoding="utf8").read()
    order = re.findall(r'"(\w+)"', re.search(r"const ORDER := \[(.*?)\]", src, re.S)[1])
    out = []
    for r in order:
        g = re.search(r'"%s": \{.*?"glyph": (\[\[.*?\]\])' % r, src, re.S)[1]
        out.append((r, eval(g)))
    return out


def strokes(glyph, x, y, w, rng=None):
    """Abstand (innen > 0) zu den Meißelstrichen und Schreibrichtung. Striche: Keil mit gespreizten Enden."""
    d = np.full(x.shape, -9.0)
    order = np.zeros(x.shape)
    ln = [np.hypot(g[2] - g[0], g[3] - g[1]) for g in glyph]
    run = 0.0
    for g, l in zip(glyph, ln):
        a, b = np.array(g[:2]) - 0.5, np.array(g[2:]) - 0.5
        if rng is not None:
            a, b = a + rng.normal(0, 0.012, 2), b + rng.normal(0, 0.012, 2)
        u = (b - a) / l
        t = (x - a[0]) * u[0] + (y - a[1]) * u[1]
        q = np.abs(-(x - a[0]) * u[1] + (y - a[1]) * u[0])
        k = np.clip(t / l, 0, 1)
        wide = w * (1.0 - 0.34 * k + 0.75 * np.exp(-k * l / 0.045) * (1 - k) + 0.55 * np.exp(-(1 - k) * l / 0.05))
        s = np.minimum(wide - q, np.minimum(t, l - t) + w * 0.9 - q * 0.8)   # Enden schräg angeschnitten
        new = s > d
        d = np.where(new, s, d)
        order = np.where(new, (run + k * l) / sum(ln), order)
        run += l
    return d, order


def stone(i, glyph):
    rng = np.random.default_rng(40 + i)
    sx, sy = X / 0.335, Y / 0.425
    # Umriss: gebrochene Platte aus wenigen großen Schnitten
    wob = noise(rng, 0.10) * 0.004 + noise(rng, 0.03) * 0.002
    edge = np.full((N, N), 9.0)
    angles = np.linspace(0, 2 * np.pi, 8, endpoint=False) + rng.normal(0, 0.13, 8)
    for a in angles:
        r = rng.uniform(0.93, 1.06)
        c, s = np.cos(a), np.sin(a)
        ext = 1 / max(abs(c) / 0.98, abs(s) / 1.0)
        edge = np.minimum(edge, (ext * r * 0.93 - sx * c - sy * s) * 0.38)
    edge += wob
    alpha = np.clip(edge * N / 1.6, 0, 1)
    # Höhe: Bruchflächen am Rand, Abplatzer, Körnung
    h = np.minimum(edge * 1.1, 0.055 + noise(rng, 0.30, octaves=2) * 0.004)
    for _ in range(9):
        a = rng.uniform(0, 2 * np.pi)
        lean = rng.uniform(0.25, 0.7)
        off = rng.uniform(0.27, 0.36)
        cut = (off - X * np.cos(a) - Y * 0.8 * np.sin(a)) * lean
        h = np.minimum(h, cut + noise(rng, 0.05, octaves=3) * 0.0012)
    pts = rng.uniform(-0.5, 0.5, (90, 2))                       # muschelige Abschläge
    for p in pts:
        r = rng.uniform(0.02, 0.07)
        dd = np.hypot(X - p[0], (Y - p[1]) * rng.uniform(0.7, 1.4))
        rim = np.clip(1 - np.abs(edge) / 0.09, 0, 1)
        h -= np.clip(1 - dd / r, 0, 1) ** 0.6 * 0.007 * rim
    h += noise(rng, 0.05) * 0.0011 + noise(rng, 0.012, octaves=3) * 0.0007
    crack = np.abs(noise(rng, 0.32, octaves=4))
    crack = np.clip(1 - crack / 0.035, 0, 1) * np.clip(noise(rng, 0.25, octaves=2) - 0.35, 0, 1)
    h -= crack * 0.006
    # Zeichen: V-Kerbe, Kante leicht ausgebrochen
    g = 0.52
    rag = noise(rng, 0.02, octaves=3) * 0.0022
    d, order = strokes(glyph, X / g, Y / g, 0.049, rng)
    d = d * g + rag
    h -= np.clip(d + 0.004, 0, 0.022) * 1.35
    gy, gx = np.gradient(blur(h, 0.8), 1 / N)
    k = 1.5
    nrm = np.dstack([-gx * k, gy * k, np.ones_like(h)])
    nrm /= np.linalg.norm(nrm, axis=2, keepdims=True)
    ao = np.ones_like(h)
    for s in (3, 8, 20):
        ao -= np.clip((blur(h, s * SS) - h) * (34 / s ** 0.5), 0, 0.33)
    wear = np.clip((h - blur(h, 5 * SS)) * 190, 0, 1)           # abgestoßene Kanten heller
    tone = 0.058 + noise(rng, 0.18) * 0.009 + noise(rng, 0.02, octaves=3) * 0.008
    base = tone[..., None] * np.array([1.0, 0.97, 0.98]) + wear[..., None] * np.array([0.13, 0.125, 0.12])
    rust = np.clip(noise(rng, 0.14) - 0.9, 0, 1) * 0.5
    base = base * (1 - rust[..., None]) + rust[..., None] * np.array([0.10, 0.045, 0.025])
    soot = np.clip(1 + d / 0.035, 0, 1) ** 2                    # verkohlt um die Kerbe
    col = base * (1 - 0.55 * soot[..., None]) * np.clip(ao, 0.12, 1)[..., None]
    rgba = np.dstack([np.clip(col, 0, 1) ** (1 / 2.2), alpha])
    sdf = np.clip(0.5 + d * 3.2, 0, 1)
    carve = np.dstack([nrm[..., 0] * 0.5 + 0.5, nrm[..., 1] * 0.5 + 0.5, sdf, order])
    return rgba, carve


def small(a):
    return a.reshape(a.shape[0] // SS, SS, a.shape[1] // SS, SS, -1).mean((1, 3))


def seal(all_runes):
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n * 2 - 1 + 1 / n
    rng = np.random.default_rng(7)
    warp = noise(rng, 0.10, n) * 0.006
    r = np.hypot(x, y) + warp
    a = np.arctan2(y, x) / (2 * np.pi) + 0.5
    d = np.full((n, n), -9.0)
    # zwei geschlagene Ringe, Breite schwankt, stellenweise abgerissen
    gap = noise(rng, 0.22, n, 3)
    for rad, w, cut in ((0.655, 0.0095, 1.25), (0.50, 0.0062, 0.7), (0.672 + 0.012, 0.0035, 0.2)):
        d = np.maximum(d, w * (1 + 0.35 * noise(rng, 0.08, n, 3)) - np.abs(r - rad) - np.clip(gap * (1 if w > 0.007 else -1) - cut, 0, 1) * 0.06)
    # Inschrift zwischen den Ringen: 26 Zeichen, unterschiedlich groß
    m = 26
    for k in range(m):
        th = 2 * np.pi * (k + 0.5) / m - np.pi
        g = all_runes[(k * 5 + k // 9) % len(all_runes)][1]
        s = rng.uniform(0.098, 0.112)
        dx, dy = x - np.cos(th) * 0.578, y - np.sin(th) * 0.578
        u = (-np.sin(th) * dx + np.cos(th) * dy) / s / 0.72
        v = -(np.cos(th) * dx + np.sin(th) * dy) / s
        q, _ = strokes(g, u, v, 0.075, rng)
        d = np.maximum(d, q * s)
    d += noise(rng, 0.012, n, 3) * 0.0011
    # Risse: verästelte Grate, vom Ring nach außen dünner
    wx = noise(rng, 0.16, n) * 0.05
    wy = noise(rng, 0.16, n) * 0.05
    sites = np.concatenate([rng.uniform(-1.1, 1.1, (230, 2))])
    best = np.full((n, n), 9.0)
    sec = np.full((n, n), 9.0)
    for p in sites:
        dd = np.hypot(x + wx - p[0], y + wy - p[1])
        new = dd < best
        sec = np.where(new, best, np.minimum(sec, dd))
        best = np.where(new, dd, best)
    ridge = sec - best
    keep = np.clip(noise(rng, 0.14, n, 3) * 0.55 + 0.45, 0, 1)
    crack = np.clip(1 - ridge / (0.004 + 0.011 * keep), 0, 1) * keep * (blur(ridge, 5) > 0.008)
    fall = np.clip((r - 0.40) / 0.2, 0, 1) * np.clip((0.99 - r) / 0.28, 0, 1)
    crack *= fall
    ray = noise(rng, 0.03, n, 4)
    char = np.clip((0.80 + 0.055 * noise(rng, 0.09, n, 4) + 0.02 * ray - r) / 0.24, 0, 1)
    out = np.dstack([np.clip(0.5 + d * 7.0, 0, 1), crack ** 0.8, char, a])
    s = out.reshape(512, 2, 512, 2, 4)
    o = s.mean((1, 3))
    o[..., 3] = s[:, 0, :, 0, 3]
    return o


def save(a, name, **kw):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA")
    im.save(os.path.join(OUT, name), **kw)


if __name__ == "__main__":
    from multiprocessing import Pool
    rs = runes()
    with Pool() as pool:
        done = pool.starmap(stone, [(i, g) for i, (_, g) in enumerate(rs)])
    A, B = np.zeros((CELL * 3, CELL * 3, 4)), np.zeros((CELL * 3, CELL * 3, 4))
    for i, (a, b) in enumerate(done):
        yy, xx = i // 3 * CELL, i % 3 * CELL
        A[yy:yy + CELL, xx:xx + CELL], B[yy:yy + CELL, xx:xx + CELL] = small(a), small(b)
    save(A, "stein.webp", quality=92, exact=True, alpha_quality=100)
    save(B, "kerbe.png")
    save(seal(rs), "siegel.png")
