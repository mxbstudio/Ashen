"""Verlorener (groß, langsam, ~2,6 m) in drei Varianten. Blick nach −Y."""
import math
from lib import *

EYE = (1.0, 0.2, 0.08)


def eyes(z, y, spread, size, name="Augen"):
    m = mat("Augen", (1, 0.3, 0.1), emit=EYE, estr=60)
    p = [ball(size, (s * spread, y, z), m=m, sub=1) for s in (-1, 1)]
    light_point((0, y - 0.15, z), EYE, 6, radius=0.05, name="AugenLicht")
    return p


def claw_hand(x, y, z, m_skin, m_nail, side=1, fingers=4, length=0.28):
    p = [box(0.16, 0.14, 0.16, (x, y, z), m=m_skin)]
    for i in range(fingers):
        dx = (i - (fingers - 1) / 2) * 0.045
        p.append(cyl(0.02, length, (x + dx, y - 0.04, z - 0.08 - length / 2), rot=(0.25, 0, 0), m=m_skin, n=5,
                     r2=0.012))
        p.append(spike(0.014, 0.1, (x + dx, y - 0.1, z - 0.1 - length), (math.pi - 0.3, 0, 0), m_nail))
    return p


# ------------------------------------------------------------------ A: Der Ausgezehrte
def lost_a():
    skin = mat("LA_Haut", (0.2, 0.2, 0.18), rough=0.65, dirt=0.75)
    bone = mat("Knochen", (0.45, 0.41, 0.34), rough=0.7, dirt=0.7)
    rag = mat("LA_Lumpen", (0.06, 0.05, 0.04), rough=1, dirt=0.6)
    nail = mat("LA_Nagel", (0.05, 0.04, 0.035), rough=0.4, dirt=0.2)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.2
        legs[nm] = ((x, 0, 1.15), [
            cyl(0.1, 0.62, (x, -0.06, 0.86), rot=(-0.25, 0, 0), m=skin, n=6, r2=0.08, smooth=True),
            ball(0.08, (x, -0.13, 0.57), m=bone, sub=1),
            cyl(0.07, 0.58, (x, 0.0, 0.28), rot=(0.25, 0, 0), m=skin, n=6, r2=0.05, smooth=True),
            box(0.13, 0.3, 0.06, (x, -0.06, 0.03), m=skin, taper=(0.8, 0.7)),
        ])
    # Gebeugter, hagerer Rumpf mit Rippen
    torso = [
        cyl(0.17, 0.35, (0, 0.0, 1.22), m=skin, n=7, r2=0.22, smooth=True),                   # Becken
        cyl(0.24, 0.75, (0, -0.2, 1.65), rot=(-0.65, 0, 0), m=skin, n=8, r2=0.36, smooth=True),  # Brustkorb (vorgebeugt)
        cloth(0.5, 0.62, 0.55, (0, 0.0, 1.32), arc_top=6.0, arc_bot=6.1, rows=4, cols=12, tatter=0.6,
              m=rag, depth=0.12, lean=0.0, name="Lendentuch"),
    ]
    # Rippen
    for i in range(5):
        z = 1.5 + i * 0.09
        y = -0.33 - i * 0.07
        for s in (-1, 1):
            torso.append(cyl(0.022, 0.32 - i * 0.02, (s * 0.15, y - 0.06, z), rot=(0, s * 1.3, s * 0.4), m=bone, n=5))
    # Wirbelsäule (Höcker)
    for i in range(6):
        torso.append(spike(0.05, 0.16, (0, 0.2 - i * 0.1, 1.45 + i * 0.12), (-0.9, 0, 0), bone))
    head = [
        ball(0.2, (0, -0.68, 2.0), m=skin, sub=2, scale=(0.85, 1.15, 1.0), jitter=0.015),
        box(0.22, 0.14, 0.12, (0, -0.84, 1.86), m=bone, taper=(0.6, 1.0)),                     # Kiefer
        box(0.24, 0.06, 0.06, (0, -0.86, 2.04), m=dark, bevel=0),                              # Augenhöhlen
    ]
    for i in range(5):  # Zähne
        head.append(spike(0.014, 0.07, (-0.08 + i * 0.04, -0.9, 1.9), (math.pi, 0, 0), bone))
    head += eyes(2.04, -0.9, 0.065, 0.028)
    # strähnige Haare
    for i in range(7):
        a = R.uniform(-1.3, 1.3)
        head.append(cyl(0.012, R.uniform(0.3, 0.6), (math.sin(a) * 0.15, -0.6 + math.cos(a) * 0.05, 1.95),
                        rot=(0.3, a * 0.3, 0), m=rag, n=4))
    arms = {}
    for side, nm in ((-1, "ArmL"), (1, "ArmR")):
        x = side * 0.42
        p = [
            ball(0.12, (x, -0.42, 1.9), m=bone, sub=1, scale=(1, 1, 0.8)),
            cyl(0.085, 0.8, (x + side * 0.05, -0.48, 1.5), rot=(0.15, -side * 0.12, 0), m=skin, n=6, r2=0.06, smooth=True),
            ball(0.07, (x + side * 0.08, -0.56, 1.12), m=bone, sub=1),
            cyl(0.07, 0.72, (x + side * 0.07, -0.64, 0.78), rot=(0.25, side * 0.05, 0), m=skin, n=6, r2=0.05, smooth=True),
        ]
        p += claw_hand(x + side * 0.06, -0.75, 0.42, skin, nail, side, length=0.3)
        arms[nm] = ((x, -0.42, 1.9), p)
    return group("Verlorener_A", {"Rumpf": ((0, 0, 1.15), torso), "Kopf": ((0, -0.55, 1.95), head), **legs, **arms})


# ------------------------------------------------------------------ B: Der Gefallene (Ritterleiche mit Sackkapuze)
def lost_b():
    skin = mat("LB_Haut", (0.15, 0.14, 0.13), rough=0.7, dirt=0.75)
    iron = mat("LB_Eisen", (0.16, 0.13, 0.11), rough=0.6, metal=0.6, dirt=0.85)
    rust = mat("LB_Rost", (0.14, 0.06, 0.035), rough=0.9, metal=0.2, dirt=0.7)
    sack = mat("LB_Sack", (0.12, 0.1, 0.075), rough=1, dirt=0.75)
    rag = mat("LB_Lumpen", (0.05, 0.04, 0.035), rough=1, dirt=0.6)
    chain = mat("LB_Kette", (0.12, 0.11, 0.1), rough=0.5, metal=0.8, dirt=0.6)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.27
        legs[nm] = ((x, 0, 1.1), [
            box(0.3, 0.32, 0.6, (x, 0, 0.8), m=rag, taper=(1.1, 1.1)),
            box(0.26, 0.28, 0.55, (x, 0, 0.3), m=iron, taper=(1.25, 1.2)),
            ball(0.13, (x, -0.13, 0.55), m=rust, sub=1, scale=(1, 0.8, 0.9)),
            box(0.3, 0.42, 0.14, (x, -0.06, 0.07), m=rust),
        ])
    torso = [
        box(0.95, 0.6, 0.85, (0, 0.05, 1.55), rot=(-0.2, 0, 0), m=skin, taper=(1.25, 1.1), bevel=0.05),
        box(0.85, 0.55, 0.35, (0, 0.0, 1.1), m=rag),
        box(0.7, 0.1, 0.6, (0.06, -0.3, 1.5), rot=(-0.2, 0.15, 0), m=iron, bevel=0.02),        # zerbrochene Brustplatte
        box(0.3, 0.12, 0.35, (-0.25, -0.3, 1.62), rot=(-0.2, -0.3, 0.2), m=rust, bevel=0.01),
        cloth(0.85, 1.0, 0.65, (0, 0.0, 1.2), arc_top=6.0, arc_bot=6.1, rows=4, cols=14, tatter=0.55,
              m=rag, depth=0.12, lean=0.0, name="Fetzen"),
    ]
    # Ketten über der Brust
    for i in range(9):
        t = i / 8
        torso.append(cyl(0.04, 0.02, (-0.4 + t * 0.8, -0.38 + math.sin(t * 3.1) * -0.05, 1.85 - t * 0.55),
                         rot=(math.pi / 2, 0, 0.6 + (i % 2) * 1.57), m=chain, n=6, r2=0.04))
    # Pfeile/Speerstücke im Rücken
    for i in range(3):
        torso.append(cyl(0.014, 0.7, (-0.2 + i * 0.18, 0.4, 1.9 + i * 0.05), rot=(-0.7 - i * 0.2, 0.3 - i * 0.3, 0),
                         m=mat("LB_Holz", (0.08, 0.05, 0.03), rough=0.9, dirt=0.6), n=4))
    head = [
        ball(0.27, (0, -0.25, 2.12), m=sack, sub=2, scale=(1, 1, 1.15), jitter=0.025),
        cyl(0.2, 0.1, (0, -0.22, 1.9), m=mat("LB_Strick", (0.2, 0.15, 0.09), rough=1, dirt=0.5), n=8),
        box(0.06, 0.03, 0.3, (0, -0.5, 2.1), m=dark, bevel=0),      # Naht
    ]
    for i in range(5):
        head.append(box(0.08, 0.02, 0.015, (0, -0.51, 2.0 + i * 0.05), m=mat("LB_Strick", (0.2, 0.15, 0.09)), bevel=0))
    head += eyes(2.18, -0.5, 0.1, 0.035)
    # Hörner/Äste aus dem Sack
    head.append(cyl(0.04, 0.5, (0.18, -0.15, 2.4), rot=(0.4, 0.6, 0), m=rag, n=5, r2=0.0))
    head.append(cyl(0.04, 0.4, (-0.17, -0.18, 2.38), rot=(0.3, -0.7, 0), m=rag, n=5, r2=0.0))
    arms = {}
    for side, nm in ((-1, "ArmL"), (1, "ArmR")):
        x = side * 0.62
        p = [
            ball(0.24, (x, 0, 1.95), m=skin, sub=1, scale=(1, 1, 0.9), jitter=0.02),
            box(0.24, 0.24, 0.6, (x + side * 0.05, -0.05, 1.55), m=skin, taper=(0.85, 0.85)),
            box(0.22, 0.22, 0.6, (x + side * 0.08, -0.12, 0.98), rot=(0.2, 0, 0), m=skin, taper=(1.2, 1.2)),
            box(0.26, 0.26, 0.24, (x + side * 0.09, -0.2, 0.62), m=skin),
        ]
        if side < 0:  # rostige Schulterplatte nur links
            p.append(half_ball(0.3, (x, 0, 2.0), rot=(0, -0.4, 0), m=rust, scale=(1.1, 1.1, 0.8)))
            for k in range(3):
                p.append(spike(0.04, 0.22, (x - 0.05 - k * 0.06, 0.05 - k * 0.07, 2.15 - k * 0.04), (0, -0.6 - k * 0.2, 0), iron))
        else:  # Kette ums Handgelenk, hängt runter
            for i in range(6):
                p.append(cyl(0.035, 0.018, (x + 0.12, -0.2, 0.5 - i * 0.07), rot=(0, (i % 2) * 1.57, 0), m=chain, n=6))
        arms[nm] = ((x, 0, 1.95), p)
    # riesiges, schartiges Hackmesser in der Rechten, schleift am Boden
    blade = [cyl(0.04, 0.45, (0.71, -0.22, 0.5), m=mat("LB_Holz", (0.08, 0.05, 0.03)), n=6),
             box(0.08, 0.5, 1.05, (0.71, -0.42, -0.05 + 0.4), rot=(-0.35, 0, 0), m=iron, bevel=0.0, taper=(1, 1.25))]
    for i in range(4):  # Scharten
        blade.append(box(0.1, 0.08, 0.06, (0.71, -0.72 + i * 0.03, 0.05 + i * 0.25), rot=(-0.35, 0, 0.0), m=dark, bevel=0))
    return group("Verlorener_B", {"Rumpf": ((0, 0, 1.1), torso), "Kopf": ((0, -0.2, 1.95), head), **legs, **arms,
                                  "Waffe": ((0.71, -0.22, 0.6), blade)})


# ------------------------------------------------------------------ C: Der Aschekoloss (Glut in den Rissen)
def lost_c():
    ash = mat("LC_Asche", (0.12, 0.115, 0.11), rough=0.95, dirt=0.8)
    coal = mat("LC_Kohle", (0.03, 0.028, 0.027), rough=0.6, dirt=0.4)
    ember = mat("LC_Glut", (1, 0.35, 0.1), emit=(1.0, 0.3, 0.05), estr=3.5)
    ember_hot = mat("LC_GlutHeiss", (1, 0.5, 0.2), emit=(1.0, 0.45, 0.12), estr=12)

    def lump(r, loc, sc=(1, 1, 1), m=ash):
        return ball(r, loc, m=m, sub=1, scale=sc, jitter=r * 0.18)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.32
        legs[nm] = ((x, 0, 1.0), [
            ball(0.2, (x, 0, 0.75), m=ember, sub=1, scale=(0.9, 0.9, 1.5)),
            lump(0.25, (x, 0, 0.85), (1, 1, 1.2)),
            lump(0.22, (x + side * 0.02, -0.02, 0.38), (1, 1, 1.3), m=coal),
            lump(0.24, (x, -0.08, 0.1), (1.1, 1.4, 0.5)),
        ])
    torso = [
        ball(0.46, (0, 0, 1.65), m=ember, sub=2, scale=(1.1, 0.8, 1.0)),         # glühender Kern
        ball(0.35, (0, 0, 1.15), m=ember, sub=1, scale=(1, 0.8, 0.8)),
    ]
    # Schollen um den Kern – Lücken lassen die Glut durch
    for i in range(24):
        a = i * 2.4
        z = 1.2 + (i % 6) * 0.16
        rr = 0.47 + 0.06 * math.sin(i)
        torso.append(lump(R.uniform(0.24, 0.32), (math.sin(a) * rr * 1.05, -math.cos(a) * rr * 0.8, z),
                          (1.2, 0.9, 0.8), m=coal if i % 3 == 0 else ash))
    for i in range(6):  # Schulter-Buckel, Felsauswüchse
        torso.append(spike(R.uniform(0.07, 0.12), R.uniform(0.3, 0.55),
                           (R.uniform(-0.5, 0.5), R.uniform(0.0, 0.35), 2.0 + R.uniform(0, 0.2)),
                           (R.uniform(-0.5, 0.1), R.uniform(-0.5, 0.5), 0), coal))
    light_point((0, -0.6, 1.6), (1.0, 0.35, 0.08), 15, radius=0.4, name="KernLicht")
    head = [
        lump(0.22, (0, -0.32, 2.15), (1, 1, 0.9), m=coal),
        ball(0.12, (0, -0.42, 2.12), m=ember_hot, sub=1, scale=(1.2, 1, 0.5)),     # glühender Schlund
        lump(0.16, (0, -0.4, 2.27), (1.4, 1, 0.45), m=ash),                          # Stirn
    ]
    head += eyes(2.2, -0.5, 0.08, 0.032)
    arms = {}
    for side, nm in ((-1, "ArmL"), (1, "ArmR")):
        x = side * 0.72
        p = [
            lump(0.3, (x, 0, 1.95), (1.1, 1, 0.9)),
            ball(0.14, (x + side * 0.08, -0.05, 1.55), m=ember, sub=1, scale=(1, 1, 1.6)),
            lump(0.2, (x + side * 0.08, -0.05, 1.6), (1, 1, 1.3), m=coal),
            lump(0.19, (x + side * 0.1, -0.15, 1.15), (1, 1, 1.4)),
            lump(0.28, (x + side * 0.1, -0.25, 0.7), (1.1, 1, 1.1), m=coal),             # Keulenfaust
        ]
        for k in range(3):
            p.append(spike(0.06, 0.22, (x + side * 0.1 + (k - 1) * 0.12, -0.45, 0.62), (1.9, 0, 0), coal))
        arms[nm] = ((x, 0, 1.95), p)
    return group("Verlorener_C", {"Rumpf": ((0, 0, 1.0), torso), "Kopf": ((0, -0.2, 2.0), head), **legs, **arms})
