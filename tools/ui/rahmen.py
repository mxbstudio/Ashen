"""Rahmen-Bilder (9-Slice) für Knöpfe und Menüs, dazu ein runder Knopf:
python3 tools/ui/rahmen.py <stil> → assets/ui/<stil>/rahmen.png, rahmen_aktiv.png, knopf.png"""
import sys, os
import numpy as np
from PIL import Image, ImageFilter

S, M = 96, 24          # Bildgröße, Rand (9-Slice)
rng = np.random.default_rng(7)


def noise(cells, amp=1.0):
    """Kachelbares Rauschen (wrap-bilinear), Werte um 0."""
    g = rng.standard_normal((cells, cells))
    x = np.arange(S) * cells / (S / 2)   # Periode = Mitte des 9-Slice (48 px), damit sie nahtlos kachelt
    i0 = np.floor(x).astype(int) % cells; i1 = (i0 + 1) % cells; f = x - np.floor(x)
    f = f * f * (3 - 2 * f)
    rows = g[i0] * (1 - f)[:, None] + g[i1] * f[:, None]
    return amp * (rows[:, i0] * (1 - f)[None, :] + rows[:, i1] * f[None, :])


def fbm(*cells_amp):
    return sum(noise(c, a) for c, a in cells_amp)


yy, xx = np.mgrid[0:S, 0:S].astype(float)
SQUARE = np.minimum(np.minimum(xx, yy), np.minimum(S - 1 - xx, S - 1 - yy))   # Abstand zum Rand (Rahmen)
ROUND = (S - 1) / 2 - np.hypot(xx - (S - 1) / 2, yy - (S - 1) / 2)          # Abstand zum Rand (runder Knopf)
d_edge = SQUARE


def ring(a, b):
    return (d_edge >= a) & (d_edge < b)


def put(img, mask, rgb, alpha=1.0):
    for c in range(3):
        img[..., c] = np.where(mask, img[..., c] * (1 - alpha) + rgb[c] * alpha, img[..., c])


def bevel(img, mask, light, dark):
    """oben/links hell, unten/rechts dunkel"""
    tl = xx + yy < S - 1
    put(img, mask & tl, light); put(img, mask & ~tl, dark)


def eisen(active):
    # Diablo-4-artig: fast schwarzer Stein, Bronzerahmen mit Fase, Nieten in den Ecken
    img = np.zeros((S, S, 4)); n = fbm((6, 5), (12, 3), (24, 2))
    for c, v in enumerate((20, 17, 15)):
        img[..., c] = v + n
    img[..., 3] = np.where(d_edge < 0, 0, 235)
    put(img, ring(0, 1), (0, 0, 0))
    br = (190, 150, 90) if active else (128, 98, 58)
    bevel(img, ring(1, 4), tuple(min(255, v * 1.25) for v in br), tuple(v * 0.5 for v in br))
    put(img, ring(4, 5), (5, 4, 3))
    put(img, ring(6, 7), br, 0.35)
    for cx, cy in ((10, 10), (S - 11, 10), (10, S - 11), (S - 11, S - 11)) if d_edge is SQUARE else ():   # Nieten
        m = (abs(xx - cx) + abs(yy - cy)) <= 4
        put(img, m, (40, 30, 18)); put(img, (abs(xx - cx) + abs(yy - cy)) <= 2, br)
    if active:
        glow = np.clip(1 - (d_edge - 5) / 18, 0, 1) * (d_edge >= 5)
        for c, v in enumerate((150, 30, 12)):
            img[..., c] += glow * v * 0.7
    return img


def glut(active):
    # Verkohltes Holz: grobe Maserung, ausgefranster Rand, glühende Unterkante
    img = np.zeros((S, S, 4))
    grain = noise(3, 6)[:, :] + np.sin(yy * 2 * np.pi / 6 + noise(4, 2.5)) * 3 + fbm((10, 3), (30, 2))
    for c, v in enumerate((22, 16, 13)):
        img[..., c] = v + grain
    rough = d_edge + noise(16, 1.1) + noise(32, 0.6)
    img[..., 3] = np.where(rough < 1.0, 0, 240)
    edge = (rough >= 1.0) & (rough < 3.5)
    put(img, edge, (8, 6, 5))
    bottom = np.clip(1 - (S - 1 - yy) / 26, 0, 1) ** 2
    heat = 1.0 if active else 0.55
    ember = bottom * heat * np.clip(0.6 + noise(24, 0.5), 0, 1.3)
    for c, v in enumerate((255, 95, 25)):
        img[..., c] += ember * v
    put(img, (rough >= 3.5) & (rough < 4.5) & (yy < S * 0.5), (70, 62, 56), 0.5)   # Asche oben
    put(img, (rough >= 3.5) & (rough < 5.0) & (yy > S * 0.5), (230, 100, 30), 0.55 * heat)
    if active:
        g = np.clip(1 - (d_edge - 4) / 20, 0, 1) * (d_edge >= 4)
        for c, v in enumerate((200, 70, 15)):
            img[..., c] += g * v * 0.45
    return img


def basalt(active):
    # Kühler Basalt mit gemeißelter Fase, abgeschrägte Ecken (Waben), feine Linie in Blaugrün
    img = np.zeros((S, S, 4)); n = fbm((5, 6), (14, 4), (40, 3))
    for c, v in enumerate((30, 35, 37)):
        img[..., c] = v + n
    cut = np.minimum(np.minimum(xx + yy, (S - 1 - xx) + yy), np.minimum(xx + (S - 1 - yy), (S - 1 - xx) + (S - 1 - yy)))
    oct_d = np.minimum(d_edge, (cut - 10) / 1.414) if d_edge is SQUARE else d_edge   # abgeschrägte Ecken
    img[..., 3] = np.where(oct_d < 0, 0, 238)

    def oring(a, b):
        return (oct_d >= a) & (oct_d < b)
    put(img, oring(0, 1), (4, 5, 6))
    bevel(img, oring(1, 4), (98, 108, 108), (12, 14, 15))
    acc = (120, 220, 200) if active else (70, 140, 128)
    put(img, oring(6, 7), acc, 0.8 if active else 0.5)
    if active:
        g = np.clip(1 - (oct_d - 7) / 16, 0, 1) * (oct_d >= 7)
        for c, v in enumerate((40, 150, 130)):
            img[..., c] += g * v * 0.45
    return img


def save(img, path):
    Image.fromarray(np.clip(img, 0, 255).astype(np.uint8), "RGBA").save(path)


if __name__ == "__main__":
    style = sys.argv[1]
    fn = {"eisen": eisen, "glut": glut, "basalt": basalt}[style]
    out = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", style)
    os.makedirs(out, exist_ok=True)
    save(fn(False), os.path.join(out, "rahmen.png"))
    save(fn(True), os.path.join(out, "rahmen_aktiv.png"))
    d_edge = ROUND
    save(fn(False), os.path.join(out, "knopf.png"))
