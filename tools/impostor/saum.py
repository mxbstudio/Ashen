"""Nach bake.gd: Ränder auffüllen (durchsichtige Pixel bekommen die Werte der Nachbarn, gegen dunkle Säume in den
Mipmaps) und als WebP ins Spiel legen. Aufruf: python3 saum.py <bake-ordner> <ziel-ordner> <name>
-> <name>_farbe.webp, <name>_normale.webp, <name>_tiefe.webp (Alpha nur in der Farbe)."""
import sys
import numpy as np
from PIL import Image

src, dst, name = sys.argv[1:4]


def halb(img):
    """Auf halbe Größe mitteln (bake.gd OVERSAMPLE). Durchsichtig ist schwarz, darum Farbe / Deckkraft."""
    a = np.array(img).astype(np.uint16)
    a = (a[0::2, 0::2] + a[1::2, 0::2] + a[0::2, 1::2] + a[1::2, 1::2]).astype(np.float32) / 4.0
    rgb = a[..., :3] * 255.0 / np.maximum(a[..., 3:], 1.0)
    return np.clip(rgb, 0, 255), a[..., 3]


alpha = halb(Image.open(f"{src}/col.png"))[1] > 110
for key, out in (("col", "farbe"), ("nrm", "normale"), ("dep", "tiefe")):
    rgb = halb(Image.open(f"{src}/{key}.png"))[0]
    have = alpha.copy()
    for _ in range(16):
        acc = np.zeros_like(rgb)
        cnt = np.zeros(have.shape, np.float32)
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1), (1, 1), (-1, -1), (1, -1), (-1, 1)):
            h = np.roll(have, (dy, dx), (0, 1))
            acc += np.roll(rgb, (dy, dx), (0, 1)) * h[..., None]
            cnt += h
        new = (~have) & (cnt > 0)
        rgb[new] = acc[new] / cnt[new][:, None]
        have |= new
    if key == "dep":   # halbe Größe, wieder Stufe (R) und Rest (B, 4 mm). Verlustfrei: Die Aschewelt rechnet daraus Flächen,
        # Bildkompression sähe man als Blöcke auf der Rinde
        d = rgb[..., 0] + rgb[..., 2] / 255.0
        d = d[: d.shape[0] // 2 * 2, : d.shape[1] // 2 * 2].reshape(d.shape[0] // 2, 2, d.shape[1] // 2, 2).mean((1, 3))
        d = np.round(d * 8.0) / 8.0
        glow = np.array(Image.fromarray(rgb[..., 1].astype(np.uint8)).resize(d.shape[::-1], Image.BOX))
        Image.fromarray(np.dstack([np.floor(d), glow, (d % 1.0) * 255.0]).astype(np.uint8), "RGB").save(
            f"{dst}/{name}_{out}.webp", lossless=True, method=6)
        continue
    rgb = rgb.astype(np.uint8)
    if key == "col":
        img = Image.fromarray(np.dstack([rgb, np.where(alpha, 255, 0).astype(np.uint8)]), "RGBA")
    else:
        img = Image.fromarray(rgb, "RGB")
    img.save(f"{dst}/{name}_{out}.webp", quality=92 if key == "col" else 86, method=6)
