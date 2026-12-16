"""Max' Midjourney-Bilder der Skill-Zeichen (16.12.) zuschneiden → assets/ui/skills/<skill>.png, <skill>_a.png, <skill>_b.png
Jedes Bild zeigt drei Zeichen nebeneinander: links Grundzeichen, Mitte Abzweigung A, rechts Abzweigung B.
Ausgabe: weiße Silhouette mit Alpha (das Spiel tönt sie in der Farbe der Skillart).
Aufruf: python3 tools/ui/skill_zeichen.py <Ordner mit den Bildern>  (liegen im Projektordner look/skillkarten/bilder/)
"""
import os, sys
import numpy as np
from PIL import Image, ImageFilter

OUT = os.path.join(os.path.dirname(__file__), "..", "..", "assets", "ui", "skills")
SIZE = 160
# Bildnummer (Ende des Dateinamens) → Skill
MAP = {9287: "sickle", 9288: "scythe", 9289: "bow", 9290: "ember", 9291: "bell", 9292: "hook", 9293: "ashstorm", 9294: "seeds",
       9295: "purge", 9296: "lance", 9297: "bind", 9298: "rift", 9299: "scream",
       9301: "mend", 9302: "echo", 9303: "sacrifice", 9304: "kindle", 9305: "mirror", 9306: "oath", 9307: "vigil",
       9308: "haste", 9309: "splinter", 9310: "pact", 9311: "bloodmoon",
       9313: "convert", 9314: "knell",
       9316: "rally", 9317: "lay", 9318: "ward", 9319: "torchbearer", 9320: "laststand"}


def mask(rgb):
    a = rgb.astype(np.float32)
    sat = a.max(2) - a.min(2)                       # farbig = Zeichen, grau = Staub und Kratzer
    m = np.clip((sat - 50.0) / 70.0, 0.0, 1.0)
    img = Image.fromarray((m * 255).astype(np.uint8))
    core = img.filter(ImageFilter.MinFilter(5)).filter(ImageFilter.MaxFilter(9))   # kleine Spritzer weg
    return np.minimum(np.asarray(img), np.asarray(core))


def save(m, name):
    ys, xs = np.where(m > 60)
    if len(xs) == 0:
        print("leer:", name); return
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    side = int(max(x1 - x0, y1 - y0) * 1.1)
    cx, cy = (x0 + x1) // 2, (y0 + y1) // 2
    sq = np.zeros((side, side), np.uint8)
    sx, sy = cx - side // 2, cy - side // 2
    src = m[max(sy, 0):sy + side, max(sx, 0):sx + side]
    sq[max(-sy, 0):max(-sy, 0) + src.shape[0], max(-sx, 0):max(-sx, 0) + src.shape[1]] = src
    al = Image.fromarray(sq).resize((SIZE, SIZE), Image.LANCZOS)
    thick = np.asarray(al.filter(ImageFilter.MaxFilter(3)), np.float32) * 0.85   # dünne Striche klein lesbar
    al = Image.fromarray(np.maximum(np.asarray(al, np.float32), thick).astype(np.uint8))
    out = Image.merge("LA", (Image.new("L", al.size, 255), al))
    out.save(os.path.join(OUT, name + ".png"), optimize=True)


def main(folder):
    os.makedirs(OUT, exist_ok=True)
    for f in sorted(os.listdir(folder)):
        num = int(os.path.splitext(f)[0].split("-")[-1])
        if num not in MAP:
            continue
        rgb = np.asarray(Image.open(os.path.join(folder, f)).convert("RGB").resize((1904, 640)))
        m = mask(rgb)
        w = m.shape[1] // 3
        for i, suf in enumerate(["", "_a", "_b"]):
            part = m[:, i * w:(i + 1) * w].copy()
            part[:, :12] = 0; part[:, -12:] = 0
            save(part, MAP[num] + suf)


if __name__ == "__main__":
    main(sys.argv[1])
