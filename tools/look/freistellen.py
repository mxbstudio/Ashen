"""Stellt die KI-Bilder aus docs/konzept/ki/ frei und legt sie für Godot in assets/look/ ab.

Aufruf (im Repo):  python3 tools/look/freistellen.py [name …]   (mit Namen: Bilder der 3D-Modelle, siehe model_image)
- Hintergrund = helle, ungesättigte Fläche, die mit dem Bildrand verbunden ist (inkl. Schlagschatten auf Weiß).
- Eingemaltes Licht (sattes Orange) wird abgedunkelt: das Licht kommt aus Godot.
- Sammelbilder (Felsen, Geröll) werden in Einzelstücke zerlegt: <name>_<n>.png
- Texturen (Basalt, Weg, Gras) werden nur nachgefärbt und verkleinert.
"""
import os
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

SRC = "docs/konzept/ki"
DST = "assets/look"


def hsv(a):
    r, g, b = a[..., 0], a[..., 1], a[..., 2]
    mx, mn = a[..., :3].max(-1), a[..., :3].min(-1)
    s = np.where(mx > 0, (mx - mn) / np.maximum(mx, 1e-6), 0)
    d = np.maximum(mx - mn, 1e-6)
    h = np.where(mx == r, ((g - b) / d) % 6, np.where(mx == g, (b - r) / d + 2, (r - g) / d + 4)) / 6.0
    return h, s, mx


def dim_glow(a, strength):
    """Sattes Orange/Gelb (eingemaltes Feuerlicht) Richtung dunkles Grau-Braun ziehen."""
    h, s, v = hsv(a)
    glow = ((h < 0.13) | (h > 0.97)) * np.clip((s - 0.35) / 0.4, 0, 1) * np.clip((v - 0.3) / 0.4, 0, 1)
    k = (glow * strength)[..., None]
    grey = a[..., :3].mean(-1, keepdims=True) * np.array([0.75, 0.72, 0.72])
    a[..., :3] = a[..., :3] * (1 - k) + grey * k
    return a


def cutout(a, v_min=0.38, s_max=0.32):
    h, s, v = hsv(a)
    light = (v > v_min) & (s < s_max)
    lab, _ = ndimage.label(light)
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    bg = np.isin(lab, edge[edge > 0])
    fg = ~bg
    fg = ndimage.binary_opening(fg, iterations=2)
    holes = ndimage.binary_fill_holes(fg) & ~fg & light
    a[holes, :3] = 0.08                      # weiße Löcher (z. B. Fenster) dunkel statt Hintergrund
    fg = ndimage.binary_fill_holes(fg)
    fg = ndimage.binary_erosion(fg, iterations=1)
    a[fg & (v > 0.85) & (s < 0.1), :3] = 0.08   # weiße Stellen im Objekt (offene Fenster) dunkel
    alpha = ndimage.gaussian_filter(fg.astype(float), 0.7)
    return np.clip(alpha * 1.4 - 0.2, 0, 1)


def save(a, alpha, name, size=None):
    out = np.dstack([np.clip(a[..., :3], 0, 1), alpha]) if alpha is not None else np.clip(a[..., :3], 0, 1)
    im = Image.fromarray((out * 255).astype(np.uint8))
    if size:
        im = im.resize(size, Image.LANCZOS)
    im.save(os.path.join(DST, name + ".png"), optimize=True)
    print(name, im.size)


def load(name):
    return np.asarray(Image.open(os.path.join(SRC, name + ".png")).convert("RGB"), dtype=float) / 255.0


def sheet(name, min_px=4000):
    a = dim_glow(load(name), 0.8)
    alpha = cutout(a)
    lab, n = ndimage.label(alpha > 0.5)
    k = 0
    for i, sl in enumerate(ndimage.find_objects(lab), 1):
        if (lab[sl] == i).sum() < min_px:
            continue
        y0, y1 = max(sl[0].start - 4, 0), sl[0].stop + 4
        x0, x1 = max(sl[1].start - 4, 0), sl[1].stop + 4
        part = alpha[y0:y1, x0:x1] * ndimage.binary_dilation(lab[y0:y1, x0:x1] == i, iterations=3)
        k += 1
        f = min(1.0, 512 / max(y1 - y0, x1 - x0))
        save(a[y0:y1, x0:x1], part, f"{name}_{k}", (round((x1 - x0) * f), round((y1 - y0) * f)))


def model_image(name, img=None):
    """41. Chat: Max' Midjourney-Bild eines 3D-Modells (docs/konzept/ki/3d/<name>.png) → assets/look/3d/<name>.png.
    Strenger Schwellwert nimmt den eingemalten Schlagschatten mit, heller Staub am Rand läuft weich aus."""
    img = img or Image.open(os.path.join(SRC, "3d", name + ".png"))
    a = np.asarray(img.convert("RGB").resize((1024, 1024), Image.LANCZOS)) / 255.0
    alpha = cutout(a.copy(), 0.55, 0.08)
    h, s, v = hsv(a)
    pale = (v > 0.62) & (s < 0.22)
    lab, _ = ndimage.label(pale | (alpha < 0.5))
    edge = np.unique(np.concatenate([lab[0], lab[-1], lab[:, 0], lab[:, -1]]))
    fade = ndimage.gaussian_filter(np.clip((v - 0.62) / 0.2, 0, 1) * (np.isin(lab, edge[edge > 0]) & pale), 1.5)
    Image.fromarray((np.dstack([a, alpha * (1 - fade)]) * 255).astype(np.uint8)).save(
            os.path.join(DST, "3d", name + ".png"), optimize=True)


def model_sheet(sheet, rows):
    """Max malt alle Stufen auf ein Bild (Vorlagen nebeneinander, Zeilen mit / getrennt) → in gleich große Felder
    schneiden. Blätter mit mehreren Zeilen haben je Feld einen Rand von 30/800 (Tor-Blatt, 48. Chat)."""
    img = Image.open(os.path.join(SRC, "3d", sheet + ".png"))
    pad = 30 / 800 if len(rows) > 1 else 0.0
    h = img.height / len(rows)
    for r, names in enumerate(rows):
        w = img.width / len(names)
        for i, n in enumerate(names):
            x, y = i * w + pad * w, r * h + pad * h
            model_image(n, img.crop((round(x), round(y), round(x + w * (1 - 2 * pad)), round(y + h * (1 - 2 * pad)))))


def main():
    if len(sys.argv) > 1:   # … kochstelle kochstelle_2 …  oder Blatt: kirche_stufen=kirche,kirche_2,kirche_3 (Zeilen: a,b/c,d)
        for arg in sys.argv[1:]:
            if "=" in arg:
                model_sheet(arg.split("=")[0], [r.split(",") for r in arg.split("=")[1].split("/")])
            else:
                model_image(arg)
        return
    os.makedirs(DST, exist_ok=True)
    # Texturen: Licht raus, 512 px reichen im Spielabstand (Web-Download klein halten)
    save(dim_glow(load("1_basalt_seite"), 0.6), None, "basalt_seite", (512, 1024))
    save(dim_glow(load("2_basalt_kopf"), 0.6), None, "basalt_kopf", (512, 512))
    save(load("3_weg"), None, "weg", (512, 512))
    save(load("4_gras"), None, "gras", (512, 512))
    for name in ("5_huette", "6_feuerstelle"):
        a = dim_glow(load(name), 0.9)
        save(a, cutout(a), name[2:], (512, 512))
    sheet("7_felsbrocken")
    sheet("8_geroell")


if __name__ == "__main__":
    main()
