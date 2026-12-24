"""Runensteine, Symbole und Siegelring backen. Braucht numpy, scipy, pillow.
python3 tools/runen/runen_backen.py  ->  assets/look/runen/   (3x3 Felder, Reihenfolge RuneData.ORDER)
Vorlage: docs/konzept/ki/runen.webp (Max' Midjourney-Bild, 24.12.), daraus die Steine; die Symbole sind ihren Motiven nachgezeichnet.
stein.webp   Farbe, A = Umriss des Steins
kerbe.png    R was am Stein glüht, G davon schon im Bild glühend, B Abstand zum Symbol (0,5 = Rand, heller = innen), A Schreibrichtung
siegel.png   R Abstand zur Ringkerbe, G Bodenrisse, B verkohlter Fleck, A Umlauf 0..1"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import (gaussian_filter as blur, distance_transform_edt as edt, label, binary_fill_holes, binary_opening,
                           binary_closing)

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/look/runen")
CELL = 256
N = 1024      # Zeichenfläche der Symbole
SCRIPT = [    # Zeichen der Inschrift im Siegelring: Striche im Feld 0..1
    [[0.5, 0.0, 0.15, 0.5], [0.15, 0.5, 0.5, 1.0], [0.5, 1.0, 0.85, 0.5], [0.85, 0.5, 0.5, 0.0]],
    [[0.2, 1.0, 0.5, 0.0], [0.5, 0.0, 0.8, 1.0], [0.35, 0.5, 0.8, 0.5]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.5, 0.8, 0.5]],
    [[0.15, 0.0, 0.15, 1.0], [0.15, 0.2, 0.55, 0.0], [0.15, 0.55, 0.55, 0.35], [0.85, 0.0, 0.85, 1.0]],
    [[0.3, 0.0, 0.3, 1.0], [0.3, 0.2, 0.75, 0.45], [0.75, 0.45, 0.3, 0.7]],
    [[0.5, 0.25, 0.5, 1.0], [0.5, 0.25, 0.3, 0.0], [0.5, 0.25, 0.7, 0.0], [0.3, 1.0, 0.7, 1.0]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.0, 0.8, 0.0], [0.5, 0.35, 0.5, 1.0]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.25, 0.8, 0.75]],
    [[0.15, 0.0, 0.85, 1.0], [0.85, 0.0, 0.15, 1.0], [0.15, 0.0, 0.15, 1.0], [0.85, 0.0, 0.85, 1.0]],
]


def noise(rng, size, n=N, octaves=5):
    """Wolkenrauschen, Mittel 0, Streuung 1; size = größte Flecken in Bildanteilen. Kachelt."""
    out = np.zeros((n, n))
    for o in range(octaves):
        s = blur(rng.standard_normal((n, n)), size * n / 2 ** o / 2.5, mode="wrap")
        out += s / s.std() * 0.55 ** o
    return out / out.std()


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


def ember(rgb):
    """Wie stark ein Pixel im Bild glüht: 0..1"""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return np.clip((r - 0.46) / 0.22, 0, 1) * np.clip((r - b - 0.30) / 0.2, 0, 1)


def backdrop(sheet):
    """Helligkeit des Hintergrunds: glatte Fläche durch die Gassen zwischen den Steinen"""
    s = sheet.shape[0]
    y, x = np.mgrid[0:s, 0:s] / s * 2 - 1
    lum = blur(sheet.max(2), 3)
    gap = lambda v: (v < 0.045) | (np.abs(v - 0.347) < 0.012) | (np.abs(v - 0.657) < 0.012) | (v > 0.955)
    u = (x + 1) / 2, (y + 1) / 2
    on = gap(u[0]) | gap(u[1])
    f = np.stack([x ** a * y ** b for a in range(5) for b in range(5 - a)], -1)
    k = np.linalg.lstsq(f[on][::7], lum[on][::7], rcond=None)[0]
    return f @ k


def stone(sheet, ground, i):
    """Feld i freistellen (Hintergrund und Schlagschatten sind dunkler als der Stein), auf das Feld einpassen."""
    s = sheet.shape[0]
    cy, cx = int(s * [0.189, 0.504, 0.803][i // 3]), int(s * [0.194, 0.500, 0.803][i % 3])
    h = int(s * 0.160)
    cut = np.s_[max(cy - h, 0):cy + h, max(cx - h, 0):cx + h]
    im = sheet[cut]
    crown = i == 4
    lum = blur(im.max(2), 0.6 if crown else 1.2)
    m = lum - ground[cut] > 0.06
    if not crown:   # die Schattenseite ist so dunkel wie der Schlagschatten, aber rau
        raw = im.max(2)
        m = lum - ground[cut] > 0.042
        m |= np.sqrt(np.clip(blur(raw ** 2, 1.6) - blur(raw, 1.6) ** 2, 0, 1)) > 0.0125
        m = binary_fill_holes(binary_closing(m, iterations=4))
        m = binary_opening(m, iterations=6)
    lab, _ = label(m, np.ones((3, 3)))
    m = lab == np.bincount(lab.ravel())[1:].argmax() + 1
    m = edt(m) > 2.2 if not crown else m
    if crown:   # dünn: bekommt einen dunklen Saum, damit er auch klein lesbar bleibt
        m = edt(~m) < 1.6
    yy, xx = np.nonzero(m)
    side = max(np.ptp(yy), np.ptp(xx)) + 8
    y0, x0 = (yy.min() + yy.max() - side) // 2, (xx.min() + xx.max() - side) // 2
    im = np.pad(im, ((h, h), (h, h), (0, 0)), mode="edge")[y0 + h:y0 + h + side, x0 + h:x0 + h + side]
    m = np.pad(m, h)[y0 + h:y0 + h + side, x0 + h:x0 + h + side]
    fit = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((CELL, CELL), Image.LANCZOS)) / 255.0
    rgb, a = fit(im), fit(blur(m.astype(float), 0.7))
    if crown:
        rgb = np.clip(rgb * 1.25, 0, 1)
    lit = ember(rgb) * (i not in (7, 8))   # Rost und Knochen zählen nicht
    if i == 5:
        lit[:] = 0
    # Motive, die im Bild nicht glühen, glimmen im wachen Stein: Kranz, Kerze, Mondsichel, Sonne
    y, x = np.mgrid[0:CELL, 0:CELL] / CELL
    lu = rgb.mean(2)
    candle = (np.abs(x - 0.5) < 0.085) & (y > 0.27)
    more = np.zeros_like(lu)
    if crown:
        more = np.clip((blur(lu, 1.0) - 0.22) / 0.2, 0, 1) * 0.8
    elif i == 5:
        more = np.clip((lu - 0.42) / 0.15, 0, 1) * candle * np.clip((0.75 - y) / 0.35, 0, 1)
    elif i == 7:
        dark = blur((lu < 0.25).astype(float), 1.0) > 0.5
        lab, _ = label(dark & (np.hypot(x - 0.42, y - 0.5) < 0.36))
        dark = binary_closing(lab == np.bincount(lab.ravel())[1:].argmax() + 1, iterations=3)
        more = np.clip(1.2 - edt(dark) / 9.0, 0.12, 1) * blur(dark.astype(float), 0.8)
    elif i == 8:
        more = np.clip((blur(rgb[..., 0], 0.7) - 0.52) / 0.16, 0, 1) 
        lab, _ = label(more > 0.05)
        more *= lab == np.bincount(lab.ravel())[1:].argmax() + 1
    return np.dstack([rgb, a]), np.maximum(lit, more) * a, lit * a


# --- Symbole: Flächen und Striche auf einer Zeichenfläche −1..1 (y nach unten) ---------------------------

class Pen:
    def __init__(self):
        self.im = Image.new("L", (N, N), 0)
        self.d = ImageDraw.Draw(self.im)

    def px(self, p):
        return [((x * 0.92 + 1) * N / 2, (y * 0.92 + 1) * N / 2) for x, y in p]

    def fill(self, p, on=1):
        self.d.polygon(self.px(p), fill=255 * on)

    def line(self, p, w0, w1=None, on=1):
        """Strich mit laufender Breite (Halbmaß w0 -> w1), Enden angeschnitten"""
        w1 = w0 if w1 is None else w1
        p = np.array(p, float)
        t = np.gradient(p, axis=0)
        t /= np.linalg.norm(t, axis=1, keepdims=True) + 1e-9
        n = np.stack([-t[:, 1], t[:, 0]], 1) * np.linspace(w0, w1, len(p))[:, None]
        self.fill(np.concatenate([p + n, (p - n)[::-1]]), on)

    def arc(self, c, r, a0, a1, w0, w1=None, sy=1.0):
        a = np.radians(np.linspace(a0, a1, 60))
        self.line(np.stack([c[0] + np.cos(a) * r, c[1] + np.sin(a) * r * sy], 1), w0, w1)

    def dot(self, c, r, on=1):
        a = np.linspace(0, 2 * np.pi, 60)
        self.fill(np.stack([c[0] + np.cos(a) * r, c[1] + np.sin(a) * r], 1), on)


def curve(a, b, c, n=40):
    t = np.linspace(0, 1, n)[:, None]
    return (1 - t) ** 2 * np.array(a) + 2 * t * (1 - t) * np.array(b) + t * t * np.array(c)


def flame(p, c, h):
    x, y = c
    p.fill(np.concatenate([curve((x, y + h * 0.5), (x - h * 0.62, y + h * 0.25), (x - h * 0.08, y - h * 0.62)),
                           curve((x - h * 0.08, y - h * 0.62), (x + h * 0.62, y + h * 0.12), (x, y + h * 0.5))]))


def draw(i):
    p = Pen()
    if i == 0:      # Ember: gesprungene Raute mit brennendem Kern
        for a, b in (((0, -.98), (.98, 0)), ((.98, 0), (0, .98)), ((0, .98), (-.98, 0)), ((-.98, 0), (0, -.98))):
            a, b = np.array(a), np.array(b)
            p.line([a + (b - a) * k for k in np.linspace(0.05, 0.93, 20)], .085, .045)
        p.dot((0, 0), .27)
        for k in range(4):
            c, s = np.cos(k * np.pi / 2), np.sin(k * np.pi / 2)
            p.line([(c * r, s * r) for r in np.linspace(.36, .68, 8)], .05, .012)
    elif i == 1:    # Swift: schmale Klinge im Flug, zwei Schweife
        r = lambda q: [((x - y) * .72, (x + y) * .72) for x, y in q]   # 45 Grad gekippt
        p.fill(r(np.concatenate([curve((0, -1.32), (-.36, -.55), (-.27, .40)), [(0, .22)], curve((.27, .40), (.36, -.55), (0, -1.32))])))
        p.line(r([(0, -1.05), (0, .0), (0, .34)]), .012, .05, 0)
        p.line(r([(0, .42), (0, .85), (0, 1.25)]), .075, .006)
        for s in (-1, 1):
            p.line(r([(s * .30, .58), (s * .30, .8), (s * .27, 1.05)]), .055, .006)
    elif i == 2:    # Stone: schwere Platte, darin ein Kern
        q = [(np.cos(a) * .97, np.sin(a) * .97) for a in np.radians(np.arange(0, 361, 60))]
        p.fill(q)
        p.fill([(x * .80, y * .80) for x, y in q], 0)
        for k in (1, 3, 5):
            a = np.radians(k * 60 - 30 + 60)
            p.line([(np.cos(a) * r, np.sin(a) * r) for r in np.linspace(.32, 1.1, 8)], .035, .035, 0)
        p.fill([(x * .52, y * .52) for x, y in q])
        p.dot((0, 0), .16, 0)
    elif i == 3:    # Echo: Glocke, Klang
        p.fill(np.concatenate([curve((0, -.80), (-.42, -.80), (-.44, -.15)), curve((-.44, -.15), (-.46, .25), (-.72, .52)),
                               curve((.72, .52), (.46, .25), (.44, -.15)), curve((.44, -.15), (.42, -.80), (0, -.80))]))
        p.fill([(-.8, .33), (.8, .33), (.8, .40), (-.8, .40)], 0)
        p.arc((0, -.88), .10, 180, 360, .04)
        p.dot((0, .72), .13)
        for s in (0, 180):
            p.arc((0, -.1), .92, s - 26, s + 26, .012, .012)
            p.arc((0, -.1), .92, s - 22, s + 22, .038)
    elif i == 4:    # Thorn: Dornenkranz
        for ph in (0, np.pi):
            a = np.linspace(0, 2 * np.pi, 300)
            r = .62 + .065 * np.sin(a * 5 + ph)
            p.line(np.stack([np.cos(a) * r, np.sin(a) * r], 1), .048)
        for k in range(11):
            a = 2 * np.pi * k / 11 + .1
            b = a + (.24 if k % 2 else -.24)
            p.line([(np.cos(a) * .64, np.sin(a) * .64), (np.cos(b) * (1.0 if k % 2 else .92), np.sin(b) * (1.0 if k % 2 else .92))], .075, .004)
    elif i == 5:    # Wick: Kerze zwischen Knochen
        flame(p, (0, -.52), .62)
        p.fill([(-.17, -.08), (.15, -.14), (.17, .82), (.03, .74), (-.06, .95), (-.18, .78)])
        for s in (-1, 1):
            p.line(curve((s * .60, -.62), (s * .44, .1), (s * .62, .68)), .055)
            for y in (-.70, .76):
                p.dot((s * .54, y), .095)
                p.dot((s * .72, y), .095)
    elif i == 6:    # Watch: Grabstein mit Schwert
        a = np.radians(np.linspace(180, 360, 50))
        o = np.concatenate([[(-.70, .95)], np.stack([np.cos(a) * .70, np.sin(a) * .68 - .28], 1), [(.70, .95)]])
        p.fill(o)
        p.fill([(x * .84, (y + .02) * .87) for x, y in o], 0)
        p.line([(0, -.62), (0, -.2), (0, .70)], .10, .015)
        p.line([(-.36, -.24), (.36, -.24)], .065)
        p.dot((0, -.64), .13)
    elif i == 7:    # Night: Mondsichel
        p.dot((-.06, 0), .94)
        p.dot((.33, -.10), .76, 0)
        p.fill([(.42, -.34), (.50, -.12), (.72, -.04), (.50, .04), (.42, .26), (.34, .04), (.12, -.04), (.34, -.12)])
    else:           # Dawn: zackige Sonne
        p.dot((0, 0), .34)
        for k in range(12):
            a = 2 * np.pi * k / 12 - np.pi / 2
            l = 1.0 if k % 3 == 0 else (.72 if k % 3 == 1 else .80)
            t = np.linspace(0, 1, 30)
            r = .40 + (l - .40) * t
            w = a + .10 * np.sin(t * np.pi * 2) * t
            p.line(np.stack([np.cos(w) * r, np.sin(w) * r], 1), .085, .004)
    return np.asarray(p.im) > 127


def symbol(i):
    """Abstand zum Rand (Bildanteil, innen > 0) mit ausgebrochener Kante, dazu die Schreibrichtung"""
    rng = np.random.default_rng(60 + i)
    m = draw(i)
    d = (edt(m) - edt(~m)) / N + noise(rng, 0.02, N, 3) * 0.0016 + np.minimum(noise(rng, 0.05, N, 3) + 1.4, 0) * 0.01
    y, x = np.mgrid[0:N, 0:N] / N * 2 - 1
    order = np.clip(0.5 - y * 0.42 + x * 0.08, 0, 1)   # füllt sich von unten
    k = N // CELL
    box = lambda a: a.reshape(CELL, k, CELL, k).mean((1, 3))
    return np.clip(0.5 + box(d) * 3.2, 0, 1), 1 - box(1 - order)


def seal():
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
        g = SCRIPT[(k * 5 + k // 9) % len(SCRIPT)]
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
    sheet = np.asarray(Image.open(os.path.join(ROOT, "docs/konzept/ki/runen.webp")).convert("RGB")) / 255.0
    ground = backdrop(sheet)
    with Pool() as pool:
        ring = pool.apply_async(seal)
        syms = pool.map(symbol, range(9))
        A, B = np.zeros((CELL * 3, CELL * 3, 4)), np.zeros((CELL * 3, CELL * 3, 4))
        for i, (sdf, order) in enumerate(syms):
            c = np.s_[i // 3 * CELL:(i // 3 + 1) * CELL, i % 3 * CELL:(i % 3 + 1) * CELL]
            A[c], glow, lit = stone(sheet, ground, i)
            B[c] = np.dstack([glow, lit, sdf, order])
        save(A, "stein.webp", quality=92, exact=True, alpha_quality=100)
        save(B, "kerbe.png")
        save(ring.get(), "siegel.png")
