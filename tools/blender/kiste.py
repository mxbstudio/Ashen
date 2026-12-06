"""Warenkiste in drei Varianten (ca. 0,7 × 0,5 × 0,5 m)."""
import math
from lib import *


def planks(w, d, h, m, n=4, gap=0.012, z0=0.0):
    p = []
    ph = (h - gap * (n - 1)) / n
    for i in range(n):
        z = z0 + ph / 2 + i * (ph + gap)
        p.append(box(w + R.uniform(-0.01, 0.01), d, ph, (R.uniform(-0.005, 0.005), 0, z),
                     rot=(0, R.uniform(-0.015, 0.015), 0), m=m, bevel=0.006))
    return p


def corners(w, d, h, m, s=0.07, t=0.012):
    p = []
    for sx in (-1, 1):
        for sy in (-1, 1):
            for z in (s / 2, h - s / 2):
                p.append(box(s, t, s, (sx * (w / 2 - s / 2 + 0.003), sy * (d / 2 + t / 2), z), m=m, bevel=0))
                p.append(box(t, s, s, (sx * (w / 2 + t / 2), sy * (d / 2 - s / 2 + 0.003), z), m=m, bevel=0))
    return p


# A: dunkles Holz, Eisenbänder, Brandzeichen, Asche obenauf
def kiste_a():
    wood = mat("KA_Holz", (0.075, 0.05, 0.035), rough=0.9, dirt=0.7)
    iron = mat("KA_Eisen", (0.1, 0.095, 0.09), rough=0.5, metal=0.8, dirt=0.7)
    mark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)
    W, D, H = 0.72, 0.5, 0.5
    p = planks(W, D, H, wood)
    p.append(box(W + 0.02, D + 0.02, 0.04, (0, 0, H + 0.02), m=wood))                  # Deckel
    for x in (-0.25, 0.25):
        p.append(box(0.05, D + 0.03, H + 0.05, (x, 0, H / 2 + 0.01), m=iron, bevel=0))  # Bänder
    p += corners(W, D, H, iron)
    p.append(box(0.16, 0.005, 0.16, (0, -D / 2 - 0.003, 0.26), rot=(0, 0.785, 0), m=mark, bevel=0))
    p.append(box(0.06, 0.005, 0.06, (0, -D / 2 - 0.006, 0.26), rot=(0, 0.785, 0), m=wood, bevel=0))
    return group("Kiste_A", {"Kiste": ((0, 0, 0), p)})


# B: angekohlt, Risse mit Glut, rauchend
def kiste_b():
    char = mat("KB_Kohle", (0.025, 0.022, 0.02), rough=0.95, dirt=0.4)
    wood = mat("KB_Holz", (0.07, 0.045, 0.03), rough=0.9, dirt=0.75)
    iron = mat("KB_Eisen", (0.08, 0.06, 0.05), rough=0.7, metal=0.6, dirt=0.8)
    ember = mat("KB_Glut", (1, 0.3, 0.1), emit=(1.0, 0.28, 0.04), estr=1.5)
    W, D, H = 0.72, 0.5, 0.5
    p = [box(W - 0.1, D - 0.1, H - 0.08, (0, 0, H / 2 - 0.02), m=ember, bevel=0)]         # Glut im Inneren
    ph = 0.11
    for i in range(4):
        z = ph / 2 + i * 0.128
        for side in (-1, 1):  # Bretter vorn/hinten mit Lücken (verbrannt)
            seg = 3
            for j in range(seg):
                if R.random() < 0.22 and i > 0:
                    continue
                w = W / seg - 0.01 - R.uniform(0, 0.04)
                x = -W / 2 + (j + 0.5) * W / seg
                p.append(box(w, 0.03, ph, (x, side * (D / 2 - 0.015), z), rot=(0, R.uniform(-0.04, 0.04), 0),
                             m=char if R.random() < 0.6 else wood, bevel=0.006))
        for side in (-1, 1):
            p.append(box(0.03, D, ph, (side * (W / 2 - 0.015), 0, z), m=char, bevel=0.006))
    # Deckel halb weggebrannt, schief
    p.append(box(W * 0.65, D + 0.02, 0.035, (-0.13, 0, H + 0.03), rot=(0.05, 0.08, 0), m=char))
    p += corners(W, D, H, iron)
    light_point((0, -0.4, 0.3), (1.0, 0.35, 0.08), 8, radius=0.2, name="KistenGlut")
    return group("Kiste_B", {"Kiste": ((0, 0, 0), p)})


# C: in Ketten geschlagen, Schloss, Wachskerzen, Totenschädel – „verflucht“
def kiste_c():
    wood = mat("KC_Holz", (0.06, 0.04, 0.03), rough=0.9, dirt=0.75)
    iron = mat("KC_Eisen", (0.1, 0.09, 0.085), rough=0.5, metal=0.8, dirt=0.7)
    wax = mat("KC_Wachs", (0.55, 0.5, 0.4), rough=0.6, dirt=0.5)
    flame = mat("KC_Flamme", (1, 0.7, 0.3), emit=(1.0, 0.55, 0.2), estr=40)
    bone = mat("Knochen", (0.45, 0.41, 0.34), rough=0.7, dirt=0.7)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)
    W, D, H = 0.72, 0.5, 0.5
    p = planks(W, D, H, wood)
    p.append(box(W + 0.03, D + 0.03, 0.05, (0, 0, H + 0.025), m=wood))
    p += corners(W, D, H, iron)
    # Ketten kreuzweise
    for x0, ang in ((-0.18, 0.5), (0.18, -0.5)):
        for i in range(8):
            t = (i + 0.5) / 8
            z = t * (H + 0.06)
            p.append(cyl(0.035, 0.016, (x0 + (t - 0.5) * math.tan(ang) * H * 0.9, -D / 2 - 0.02, z),
                         rot=(math.pi / 2, (i % 2) * 1.57, 0), m=iron, n=6))
    p.append(box(0.1, 0.04, 0.12, (0, -D / 2 - 0.04, 0.24), m=iron))                   # Schloss
    p.append(cyl(0.035, 0.012, (0, -D / 2 - 0.04, 0.32), rot=(math.pi / 2, 0, 0), m=iron, n=8))
    # Totenschädel obenauf
    p.append(ball(0.1, (0.12, 0.0, H + 0.14), m=bone, sub=2, scale=(0.9, 1.05, 0.9)))
    p.append(box(0.1, 0.07, 0.05, (0.12, -0.07, H + 0.08), m=bone, taper=(0.8, 1)))
    for s in (-1, 1):
        p.append(ball(0.025, (0.12 + s * 0.035, -0.09, H + 0.15), m=dark, sub=1))
    # Kerzen mit herabgelaufenem Wachs
    for i, (x, y, hh) in enumerate(((-0.22, 0.1, 0.18), (-0.13, -0.08, 0.11), (-0.28, -0.1, 0.07))):
        p.append(cyl(0.025, hh, (x, y, H + 0.05 + hh / 2), m=wax, n=7))
        p.append(cyl(0.04, 0.015, (x, y, H + 0.058), m=wax, n=7))
        p.append(ball(0.012, (x, y, H + 0.07 + hh), m=flame, sub=1, scale=(1, 1, 2.2)))
        light_point((x, y, H + 0.12 + hh), (1.0, 0.55, 0.2), 3, radius=0.02, name="Kerze")
    for i in range(4):  # Wachstropfen an der Seite
        p.append(cyl(0.01, 0.08 + i * 0.02, (-0.3 + i * 0.05, -D / 2 - 0.016, H - 0.03 - i * 0.01), m=wax, n=5))
    return group("Kiste_C", {"Kiste": ((0, 0, 0), p)})
