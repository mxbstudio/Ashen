"""Gezeichneter Boden für Ashen V2 (shaders/tusche.gdshader), nahtlos kachelbar, in Bildachsen (rechts, von der Kamera weg).
boden.webp  Moos und rotes Laub, 24 m · weg.webp  Erde mit Trittspuren, 12 m · pflaster.webp  Steine, 8 m (Alpha: Stein)
striche.png  Tuschestriche für Stein (R), Holz (G), Laub (B), einmal gezeichnet
Aufruf: python3 tools/look/tusche_boden.py (braucht numpy, scipy, opencv)"""
import cv2, numpy as np
from scipy.spatial import Voronoi

OUT = "assets/look/tusche/"
SH = 4
MOOS = [(97, 115, 111), (86, 105, 103), (108, 125, 118)]
LAUB = [(112, 63, 57), (97, 55, 52), (127, 75, 64)]
ERDE = [(92, 79, 73), (80, 69, 66), (101, 88, 80)]
STEIN = (112, 122, 121)
TUSCHE = np.array([26, 25, 32], np.float32)


class Blatt:
    def __init__(s, n, meter, seed):
        s.n, s.m, s.s = n, meter, n / meter
        s.rng = np.random.default_rng(seed)
        s.img = np.zeros((n, n, 3), np.float32)
        s.ink = np.zeros((n, n), np.float32)

    def noise(s, freq, octaves=5, stretch=1.35):
        """Rauschen, das sich an den Rändern fortsetzt (gefiltertes Spektrum), 0 … 1. freq = Wellen je Meter."""
        n = s.n
        fy, fx = np.meshgrid(np.fft.fftfreq(n) * n, np.fft.rfftfreq(n) * n, indexing="ij")
        r = np.hypot(fx, fy / stretch) / (freq * s.m)
        amp = sum(0.5 ** o * np.exp(-((np.log2(np.maximum(r, 1e-6)) - o) / 0.45) ** 2) / np.maximum(r, 1e-6) for o in range(octaves))
        amp[0, 0] = 0
        x = np.fft.irfft2(np.fft.rfft2(s.rng.normal(size=(n, n))) * amp, s=(n, n))
        rank = (x - x.mean()) / x.std()
        return (1 / (1 + np.exp(-1.7 * rank))).astype(np.float32)

    def warp(s, x, a, b, k):
        gx, gy = np.meshgrid(np.arange(s.n, dtype=np.float32), np.arange(s.n, dtype=np.float32))
        return cv2.remap(x, gx + (a - .5) * k * s.s, gy + (b - .5) * k * s.s, cv2.INTER_LINEAR, borderMode=cv2.BORDER_WRAP)

    def _put(s, pts, fn):
        q = np.asarray(pts, np.float64) * s.s
        lo, hi = q.min(0), q.max(0)
        for dx in (-s.n, 0, s.n):
            for dy in (-s.n, 0, s.n):
                if hi[0] + dx > -4 and lo[0] + dx < s.n + 4 and hi[1] + dy > -4 and lo[1] + dy < s.n + 4:
                    fn(np.round((q + [dx, dy]) * 2 ** SH).astype(np.int32).reshape(-1, 1, 2))

    def poly(s, pts, col, line=.75, th=1):
        def fn(q):
            cv2.fillPoly(s.img, [q], tuple(map(float, col)), cv2.LINE_AA, SH)
            cv2.fillPoly(s.ink, [q], 0., cv2.LINE_AA, SH)
            if line:
                cv2.polylines(s.ink, [q], True, float(line), th, cv2.LINE_AA, SH)
        s._put(pts, fn)

    def linie(s, pts, st, th=1):
        s._put(pts, lambda q: cv2.polylines(s.ink, [q], False, float(st), th, cv2.LINE_AA, SH))

    def strich(s, u, w, l, a, bow, st, th=1):
        t = np.linspace(-.5, .5, 6)
        x, y = t * l, bow * (1 - (2 * t) ** 2) * l
        s.linie(np.c_[u + x * np.cos(a) - y * np.sin(a), w + x * np.sin(a) + y * np.cos(a)], st, th)

    def fleck(s, u, w, r, a, col, line):
        g = s.rng
        t = np.arange(7) / 7 * 6.283
        q = 1 + .5 * (g.random(7) - .5)
        x, y = np.cos(t) * r * q, np.sin(t) * r * q * g.uniform(.38, .62)
        s.poly(np.c_[u + x * np.cos(a) - y * np.sin(a), w + (x * np.sin(a) + y * np.cos(a)) * .85], col, line)

    def raender(s, label, dick):
        """Tuschelinien an Flächenrändern, stückweise unterbrochen."""
        d = np.zeros(label.shape, bool)
        for ax in (0, 1):
            d |= label != np.roll(label, 1, ax)
        s.ink = np.maximum(s.ink, d * (dick > .47) * .62)
        s.ink = np.maximum(s.ink, cv2.dilate(d.astype(np.uint8), np.ones((2, 2), np.uint8)) * (dick > .62) * .7).astype(np.float32)

    def at(s, x, u, w):
        return x[int(w * s.s) % s.n, int(u * s.s) % s.n]

    def fertig(s):
        k = np.clip(s.ink, 0, 1)[..., None] * .88
        return np.clip(s.img * (1 - k) + TUSCHE * k, 0, 255).astype(np.uint8)[::-1, :, ::-1]   # Zeile 0 = von der Kamera weg


def boden():
    b = Blatt(2048, 24., 5)
    g = b.rng
    wx, wy = b.noise(.3, 3), b.noise(.3, 3)
    f = lambda k, o=5: b.warp(b.noise(k, o), wx, wy, 2.2)
    fein = f(3.4, 3)
    n1, n2, n3 = f(.10, 4), f(.12, 4), f(.7, 3)
    z1, z2 = n1 + .08 * (fein - .5), n2 + .10 * (fein - .5)
    b.img[:] = MOOS[0]
    b.img[z1 > .66] = MOOS[2]
    b.img[z1 < .34] = MOOS[1]
    laub = (z2 > .60) & ~(z1 > .74)
    b.img[laub] = LAUB[0]
    b.img[laub & (n3 > .62)] = LAUB[1]
    b.img[laub & (n3 < .34)] = LAUB[2]
    b.raender((z1 > .66) + 2 * (z1 < .34) + 4 * laub + 8 * (laub & (n3 > .62)) + 16 * (laub & (n3 < .34)), f(1.1, 3))
    A = b.m ** 2
    for _ in range(int(A * 7)):
        u, w = g.uniform(0, b.m, 2)
        q = g.random()
        if b.at(laub, u, w):
            col = np.array(LAUB[g.integers(3)]) * g.uniform(.72, 1.3) if q < .75 else np.array(MOOS[1]) * g.uniform(.75, 1.1)
        else:
            col = np.array(MOOS[g.integers(3)]) * g.uniform(.74, 1.12) if q < .78 else np.array(LAUB[g.integers(3)]) * g.uniform(.9, 1.2)
        b.fleck(u, w, g.uniform(.05, .13) * (1.7 if g.random() < .1 else 1), g.uniform(-.7, .7), col, .62 if g.random() < .55 else 0)
    kiesel(b, 170, .62, .95)
    an = b.noise(1.1, 3)
    for _ in range(int(A * 3)):
        u, w = g.uniform(0, b.m, 2)
        if b.at(an, u, w) > .42:
            a, l = g.normal() * .22, g.uniform(.10, .34)
            for j in range(g.integers(1, 4)):
                b.strich(u + j * .05, w - j * .06, l * g.uniform(.6, 1.1), a + g.normal() * .08, g.uniform(-.22, .22), g.uniform(.45, .85), 2 if g.random() < .16 else 1)
    b.img *= 1 + (fein[..., None] - .5) * .09
    cv2.imwrite(OUT + "boden.webp", b.fertig(), [cv2.IMWRITE_WEBP_QUALITY, 88])


def kiesel(b, n, lo, hi):
    g = b.rng
    for _ in range(n):
        u, w = g.uniform(0, b.m, 2)
        for _ in range(g.integers(2, 7)):
            r = g.uniform(.03, .09)
            t = np.arange(8) / 8 * 6.283
            b.poly(np.c_[u + g.normal() * .22 + np.cos(t) * r, w + g.normal() * .14 + np.sin(t) * r * .7], np.array(STEIN) * g.uniform(lo, hi), .85)


def weg():
    b = Blatt(1024, 12., 8)
    g = b.rng
    wx, wy = b.noise(.5, 4), b.noise(.5, 4)
    n1, fein = b.warp(b.noise(.4), wx, wy, 1.6), b.noise(3.4, 3)
    b.img[:] = ERDE[0]
    b.img[n1 > .64] = ERDE[1]
    b.img[n1 < .26] = ERDE[2]
    b.raender((n1 > .64) + 2 * (n1 < .26), b.noise(1.1, 3))
    A = b.m ** 2
    for _ in range(int(A * 5)):
        u, w = g.uniform(0, b.m, 2)
        b.fleck(u, w, g.uniform(.03, .10), g.uniform(-.5, .5), np.array(ERDE[0]) * g.uniform(.72, 1.3), .55)
    kiesel(b, 60, .6, .85)
    for _ in range(int(A * 3)):
        u, w = g.uniform(0, b.m, 2)
        b.strich(u, w, g.uniform(.15, .7), g.normal() * .5, g.uniform(-.15, .15), g.uniform(.4, .8), 2 if g.random() < .2 else 1)
    b.img *= 1 + (fein[..., None] - .5) * .1
    cv2.imwrite(OUT + "weg.webp", b.fertig(), [cv2.IMWRITE_WEBP_QUALITY, 88])


def pflaster():
    b = Blatt(1024, 8., 3)
    g = b.rng
    nx, ny = 13, 14
    p = np.array([((x + .5 * (y % 2) + g.uniform(-.3, .3)) * b.m / nx, (y + g.uniform(-.28, .28)) * b.m / ny) for y in range(ny) for x in range(nx)])
    alle = np.concatenate([p + [dx, dy] for dx in (-b.m, 0, b.m) for dy in (-b.m, 0, b.m)])
    vo = Voronoi(alle)
    maske = np.zeros((b.n, b.n), np.float32)
    k0 = 4 * len(p)
    for i in range(k0, k0 + len(p)):
        q = vo.vertices[vo.regions[vo.point_region[i]]]
        m = q.mean(0)
        q = m + (q - m) * g.uniform(.84, .92)
        e = np.concatenate([q * .8 + np.roll(q, -1, 0) * .2, q * .2 + np.roll(q, -1, 0) * .8], 1).reshape(-1, 2) + g.normal(size=(2 * len(q), 2)) * .008
        b.poly(e, np.array(STEIN) * g.uniform(.76, 1.02) * [1, .985, .97], .9, 2)
        b._put(e, lambda z: cv2.fillPoly(maske, [z], float(g.uniform(.45, 1.)), cv2.LINE_AA, SH))
        for _ in range(g.integers(0, 3)):
            b.strich(m[0] + g.normal() * .1, m[1] + g.normal() * .08, g.uniform(.08, .24), g.uniform(-.5, .5), g.uniform(-.2, .2), .45)
    rgb = b.fertig()
    a = np.maximum(maske, cv2.dilate((b.ink > .5).astype(np.uint8), np.ones((3, 3), np.uint8)) * .45)[::-1]   # Alpha: 0 Fuge, sonst je Stein verschieden
    cv2.imwrite(OUT + "pflaster.webp", np.dstack([rgb, (a * 255).astype(np.uint8)]), [cv2.IMWRITE_WEBP_QUALITY, 90])


boden(); weg(); pflaster()
