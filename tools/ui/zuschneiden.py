"""Max' Midjourney-Bilder (docs/konzept/ki/ui/) für die Bedienung zuschneiden → assets/ui/
skillarten.png: 2×2 runde Rahmen (Angriff, Modifikator, Aura, Segen) → skill_<art>.png
"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
SRC = os.path.join(ROOT, "docs", "konzept", "ki", "ui")
OUT = os.path.join(ROOT, "assets", "ui")


def alpha_mask(rgb, bg, thr):
    d = np.abs(rgb.astype(int) - bg).sum(2) > thr
    m = Image.fromarray((d * 255).astype(np.uint8)).filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.MinFilter(5))
    ImageDraw.floodfill(m, (0, 0), 128)                        # alles, was von außen erreichbar ist
    m = m.point(lambda v: 0 if v == 128 else 255)              # Löcher innen (dunkle Stellen im Rahmen) füllen
    return np.asarray(m.filter(ImageFilter.GaussianBlur(1.2)))


def bbox(mask, y0=0, y1=None, x0=0, x1=None, frac=0.5):
    sub = mask[y0:y1, x0:x1] > 128
    ys = np.where(sub.mean(1) > frac)[0]; xs = np.where(sub.mean(0) > frac)[0]
    return x0 + xs[0], y0 + ys[0], x0 + xs[-1] + 1, y0 + ys[-1] + 1


def skillarten():
    im = Image.open(os.path.join(SRC, "skillarten.png")).convert("RGB")
    rgb = np.asarray(im); bg = rgb[:20, :20].reshape(-1, 3).mean(0)
    a = alpha_mask(rgb, bg, 70)
    H, W = a.shape
    for i, name in enumerate(("angriff", "modifikator", "aura", "segen")):
        qx, qy = (i % 2) * W // 2, (i // 2) * H // 2
        x0, y0, x1, y1 = bbox(a, qy, qy + H // 2, qx, qx + W // 2, 0.04)
        s = max(x1 - x0, y1 - y0); cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
        box = (cx - s // 2, cy - s // 2, cx - s // 2 + s, cy - s // 2 + s)
        rgba = Image.fromarray(np.dstack([rgb, a]).astype(np.uint8), "RGBA").crop(box)
        rgba.resize((256, 256), Image.LANCZOS).save(os.path.join(OUT, "skill_%s.png" % name))


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    skillarten()
