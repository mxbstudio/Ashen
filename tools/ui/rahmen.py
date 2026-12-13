"""Runder Knopf (Dash, Angriff …) aus dunklem Eisen mit Bronzering: python3 tools/ui/rahmen.py → assets/ui/knopf_rund.png"""
import os
import numpy as np
from PIL import Image

S = 192
rng = np.random.default_rng(7)
yy, xx = np.mgrid[0:S, 0:S].astype(float)
d = (S - 1) / 2 - np.hypot(xx - (S - 1) / 2, yy - (S - 1) / 2)   # Abstand zum Rand


def noise(cells, amp):
    g = rng.standard_normal((cells + 1, cells + 1))
    x = np.arange(S) * cells / S
    i = x.astype(int); f = x - i; f = f * f * (3 - 2 * f)
    rows = g[i] * (1 - f)[:, None] + g[i + 1] * f[:, None]
    return amp * (rows[:, i] * (1 - f)[None, :] + rows[:, i + 1] * f[None, :])


img = np.zeros((S, S, 4))
n = noise(6, 5) + noise(16, 3) + noise(48, 2)
for c, v in enumerate((26, 30, 32)):          # bläuliches Eisen wie Max' Knöpfe
    img[..., c] = v + n
img[..., 3] = np.where(d < 0, 0, 240)
br = np.array((150, 110, 60))
tl = xx + yy < S - 1


def ring(a, b, col, alpha=1.0):
    m = (d >= a) & (d < b)
    for c in range(3):
        img[..., c] = np.where(m, img[..., c] * (1 - alpha) + col[c] * alpha, img[..., c])


ring(0, 2, (0, 0, 0))
m = (d >= 2) & (d < 8)
for c in range(3):
    img[..., c] = np.where(m & tl, min(255, br[c] * 1.25), np.where(m, br[c] * 0.5, img[..., c]))
ring(8, 10, (5, 5, 5))
ring(13, 14, br, 0.4)
Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").save(
    os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "knopf_rund.png"))
