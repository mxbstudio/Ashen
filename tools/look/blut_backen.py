"""Blutflecken für scripts/blood.gd backen: 4 × 2 Felder, je 256 Punkte, als Abstandsfeld (0,5 = Rand, heller = dicker).
Reihe 1: Spritzer nach rechts (+x). Reihe 2: zwei Lachen, Tropfenschar, Schmierer. Braucht numpy, scipy, pillow.
Aufruf: python tools/look/blut_backen.py → assets/look/blut.png"""
import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates

N = 768            # gerechnet, dann auf 256 verkleinert
RANGE = 0.055      # so weit (Anteil des Felds) reicht das Abstandsfeld
Y, X = np.mgrid[0:N, 0:N] / N


def noise(rng, s):
    n = gaussian_filter(rng.standard_normal((N, N)), s * N, mode="wrap")
    return n / n.std()


def drop(m, x, y, r, stretch=1.0, a=0.0, tail=0.0):
    """Tropfen: Ellipse in Richtung a, hinten (zur Quelle hin) mit dünnem Schweif."""
    c, s = np.cos(a), np.sin(a)
    u, v = (X - x) * c + (Y - y) * s, -(X - x) * s + (Y - y) * c
    m |= (u / (r * stretch)) ** 2 + (v / r) ** 2 < 1
    if tail > 0:
        k = np.clip(-u / tail, 0, 1)
        m |= (u < 0) & (u > -tail) & (np.abs(v) < r * 0.75 * (1 - k) ** 1.4)


def spray(rng, spread, reach):
    m = np.zeros((N, N), bool)
    for i in range(13):                                     # Kern: ungleiche Kleckse
        t = rng.uniform(0, 1)
        drop(m, 0.14 + 0.32 * t, 0.5 + rng.normal(0, 0.02 + 0.05 * t), rng.uniform(0.012, 0.042) * (1.2 - 0.7 * t), rng.uniform(1.4, 2.8), rng.normal(0, 0.35))
    for i in range(rng.integers(5, 8)):                     # Zungen: lange Wischer mit Tropfen am Ende
        a = rng.normal(0, spread)
        l = rng.uniform(0.25, reach)
        w = rng.uniform(0.008, 0.024)
        drop(m, 0.2 + l * np.cos(a), 0.5 + l * np.sin(a), w, rng.uniform(1.5, 3.0), a, l * rng.uniform(0.7, 1.0))
        for j in range(3):
            l2 = l + rng.uniform(0.04, 0.2)
            b = a + rng.normal(0, 0.05)
            drop(m, 0.2 + l2 * np.cos(b), 0.5 + l2 * np.sin(b), w * rng.uniform(0.25, 0.6), rng.uniform(1.4, 3.5), b, w * 3)
    for i in range(70):                                     # feiner Sprühnebel, nach außen kleiner
        a = rng.normal(0, spread * 1.3)
        l = rng.beta(2, 2.2) * 0.76
        drop(m, 0.17 + l * np.cos(a), 0.5 + l * np.sin(a), rng.uniform(0.0025, 0.009) * (1.2 - 0.6 * l), rng.uniform(1.0, 2.6), a)
    return m, 0.007


def pool(rng, arms):
    m = np.zeros((N, N), bool)
    for i in range(26):
        a, r = rng.uniform(0, 6.28), 0.23 * rng.uniform() ** 0.6
        drop(m, 0.5 + r * np.cos(a), 0.5 + r * np.sin(a), rng.uniform(0.03, 0.1) * (1.25 - 2.6 * r), rng.uniform(1, 1.7), rng.uniform(0, 3))
    for i in range(arms):                                   # läuft in Rinnen davon
        a = rng.uniform(0, 6.28)
        x, y, w = 0.5 + 0.17 * np.cos(a), 0.5 + 0.17 * np.sin(a), rng.uniform(0.009, 0.02)
        for j in range(26):
            a += rng.normal(0, 0.16)
            x, y, w = x + 0.0095 * np.cos(a), y + 0.0095 * np.sin(a), w * 0.975
            drop(m, x, y, w)
    for i in range(60):
        a, l = rng.uniform(0, 6.28), rng.uniform(0.24, 0.45)
        drop(m, 0.5 + l * np.cos(a), 0.5 + l * np.sin(a), rng.uniform(0.003, 0.013) * (1.3 - l), rng.uniform(1, 2.2), a)
    return m, 0.017


def drips(rng):
    m = np.zeros((N, N), bool)
    for i in range(46):
        x, y = np.clip(rng.normal(0.5, 0.15, 2), 0.06, 0.94)
        drop(m, x, y, 0.004 + 0.034 * rng.uniform() ** 4, rng.uniform(1, 1.5), rng.uniform(0, 3))
    return m, 0.008


def smear(rng):
    m = np.zeros((N, N), bool)
    hair = gaussian_filter(rng.standard_normal((N, N)), (0.004 * N, 0.07 * N), mode="wrap")   # Borsten längs x
    hair /= hair.std()
    w = 0.13 * np.clip((X - 0.1) / 0.12, 0, 1) ** 0.5 * (1.1 - 0.6 * X)
    m |= (np.abs(Y - 0.5 - 0.05 * np.sin(X * 4)) < w) & (hair > -1.3 + 2.6 * np.clip((X - 0.2) / 0.68, 0, 1)) & (X < 0.92)
    for i in range(24):
        drop(m, rng.uniform(0.4, 0.94), rng.normal(0.5, 0.11), rng.uniform(0.003, 0.009), rng.uniform(1, 3))
    return m, 0.006


def field(rng, m, warp):
    n1, n2 = noise(rng, 0.028) * warp * N, noise(rng, 0.028) * warp * N    # Ränder verziehen
    m = map_coordinates(m.astype(np.float32), [Y * N + n1, X * N + n2], order=1) > 0.5
    edge = np.minimum.reduce([X, Y, 1 - X, 1 - Y])
    m &= edge > 0.03                                        # nie bis an den Feldrand
    d = (distance_transform_edt(m) - distance_transform_edt(~m)) / N
    d = np.clip(0.5 + d / RANGE * 0.5, 0, 1)
    return d.reshape(256, 3, 256, 3).mean((1, 3))


rng = np.random.default_rng(11)
shapes = [spray(rng, 0.30, 0.55), spray(rng, 0.20, 0.62), spray(rng, 0.42, 0.45), spray(rng, 0.13, 0.66),
          pool(rng, 2), pool(rng, 4), drips(rng), smear(rng)]
tiles = [field(rng, *s) for s in shapes]
img = np.vstack([np.hstack(tiles[:4]), np.hstack(tiles[4:])])
Image.fromarray((img * 255).astype(np.uint8)).save("assets/look/blut.png")
