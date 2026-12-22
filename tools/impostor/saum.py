"""Nach bake.gd: Ränder auffüllen (durchsichtige Pixel bekommen die Werte der Nachbarn, gegen dunkle Säume in den
Mipmaps) und als WebP ins Spiel legen. Aufruf: python3 saum.py <bake-ordner> <ziel-ordner> <name>
-> <name>_farbe.webp, <name>_normale.webp, <name>_tiefe.webp (Alpha nur in der Farbe)."""
import sys
import numpy as np
from PIL import Image

src, dst, name = sys.argv[1:4]
alpha = np.array(Image.open(f"{src}/col.png"))[..., 3] > 127
for key, out in (("col", "farbe"), ("nrm", "normale"), ("dep", "tiefe")):
    rgb = np.array(Image.open(f"{src}/{key}.png"))[..., :3].astype(np.float32)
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
    rgb = rgb.astype(np.uint8)
    if key == "col":
        img = Image.fromarray(np.dstack([rgb, np.where(alpha, 255, 0).astype(np.uint8)]), "RGBA")
    else:
        img = Image.fromarray(rgb, "RGB")
    img.save(f"{dst}/{name}_{out}.webp", quality=92, method=6)
