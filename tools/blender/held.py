"""Held in drei Varianten. Blick nach −Y. Starre Teile: Rumpf, Kopf, ArmL/ArmR, BeinL/BeinR, Umhang, Waffe, Laterne."""
import math
from lib import *


def lantern(loc, m_iron, glow=(1.0, 0.55, 0.2), power=25, scale=1.0):
    s = scale
    x, y, z = loc
    parts = []
    parts.append(box(0.16 * s, 0.16 * s, 0.03 * s, (x, y, z + 0.13 * s), m=m_iron))
    parts.append(box(0.18 * s, 0.18 * s, 0.03 * s, (x, y, z - 0.13 * s), m=m_iron))
    parts.append(cyl(0.07 * s, 0.08 * s, (x, y, z + 0.18 * s), m=m_iron, n=6, r2=0.02 * s))
    for dx in (-1, 1):
        for dy in (-1, 1):
            parts.append(box(0.02 * s, 0.02 * s, 0.26 * s, (x + dx * 0.075 * s, y + dy * 0.075 * s, z), m=m_iron, bevel=0))
    parts.append(ball(0.06 * s, (x, y, z - 0.01), m=mat("Glut", (1, 0.6, 0.3), emit=glow, estr=30), sub=1))
    parts.append(cyl(0.005, 0.25 * s, (x, y, z + 0.32 * s), m=m_iron, n=4))  # Bügel
    light_point((x, y, z), glow, power, radius=0.05, name="LaternenLicht")
    return parts


def sword(m_steel, m_grip, loc=(0, 0, 0), length=1.0):
    x, y, z = loc
    p = [box(0.07, 0.015, length, (x, y, z - length / 2 - 0.12), m=m_steel, bevel=0.004, taper=None)]
    tip = cyl(0.035, 0.12, (x, y, z - length - 0.18), rot=(math.pi, 0, 0), m=m_steel, n=4, r2=0.0)
    tip.scale = (1, 0.25, 1)
    p.append(tip)
    p.append(box(0.3, 0.04, 0.04, (x, y, z - 0.1), m=m_grip))
    p.append(cyl(0.022, 0.18, (x, y, z), m=m_grip, n=6))
    p.append(ball(0.04, (x, y, z + 0.1), m=m_grip, sub=1))
    return p


# ------------------------------------------------------------------ A: Aschenritter
def held_a():
    iron = mat("A_Eisen", (0.22, 0.21, 0.2), rough=0.5, metal=0.7, dirt=0.75)
    rust = mat("A_Rost", (0.09, 0.045, 0.03), rough=0.9, metal=0.2, dirt=0.6)
    cloth_m = mat("A_Stoff", (0.06, 0.045, 0.04), rough=0.95, dirt=0.6)
    tabard = mat("A_Waffenrock", (0.07, 0.012, 0.01), rough=0.95, dirt=0.7)
    leather = mat("A_Leder", (0.1, 0.06, 0.035), rough=0.75, dirt=0.5)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.14
        p = [
            box(0.17, 0.2, 0.45, (x, 0, 0.72), m=iron, taper=(1.15, 1.1)),   # Oberschenkel
            ball(0.09, (x, -0.07, 0.5), m=iron, sub=1, scale=(1, 0.8, 0.9)),  # Knie
            box(0.14, 0.16, 0.38, (x, 0, 0.3), m=iron, taper=(1.2, 1.15)),    # Schiene
            box(0.16, 0.28, 0.1, (x, -0.05, 0.05), m=rust),                  # Stiefel
        ]
        legs[nm] = ((x, 0, 0.95), p)

    torso = [
        box(0.48, 0.3, 0.42, (0, 0, 1.25), m=iron, taper=(1.15, 1.05), bevel=0.03),   # Brust
        box(0.4, 0.26, 0.16, (0, 0, 0.99), m=leather),                                  # Gürtel
        box(0.42, 0.28, 0.14, (0, 0, 0.9), m=iron, taper=(0.9, 0.9)),                   # Hüftplatten
        box(0.24, 0.02, 0.45, (0, -0.16, 0.86), m=tabard, bevel=0, taper=(0.85, 1)),
        box(0.07, 0.02, 0.32, (-0.08, -0.161, 0.5), rot=(0, 0.05, 0), m=tabard, bevel=0),
        box(0.07, 0.02, 0.22, (0.0, -0.161, 0.56), m=tabard, bevel=0),
        box(0.07, 0.02, 0.36, (0.08, -0.161, 0.48), rot=(0, -0.06, 0), m=tabard, bevel=0),
        box(0.32, 0.22, 0.1, (0, 0, 1.5), m=rust),                                     # Halsberge
    ]
    # Rost-Streifen auf der Brust
    torso.append(box(0.05, 0.02, 0.3, (0.08, -0.155, 1.22), m=rust, bevel=0))
    # Laterne am Gürtel (links)
    torso += lantern((-0.3, -0.1, 0.88), iron, power=18, scale=0.8)

    head = [
        cyl(0.15, 0.3, (0, 0, 1.72), m=iron, n=8, r2=0.13, bevel=0.01),
        half_ball(0.13, (0, 0, 1.86), m=iron, seg=8),
        box(0.2, 0.02, 0.025, (0, -0.15, 1.74), m=dark, bevel=0),       # Sehschlitz
        box(0.025, 0.02, 0.12, (0, -0.15, 1.68), m=dark, bevel=0),       # senkrechter Schlitz
        box(0.02, 0.2, 0.18, (0, 0.02, 1.98), m=rust, bevel=0),          # Kamm
    ]

    arms = {}
    for side, nm in ((-1, "ArmL"), (1, "ArmR")):
        x = side * 0.33
        p = [
            half_ball(0.17, (x, 0, 1.45), rot=(0, side * 0.35, 0), m=iron, scale=(1.1, 1, 0.8)),   # Schulter
            half_ball(0.14, (x + side * 0.03, 0, 1.38), rot=(0, side * 0.5, 0), m=rust, scale=(1, 1, 0.7)),
            box(0.12, 0.13, 0.32, (x + side * 0.03, 0, 1.2), m=iron),
            ball(0.07, (x + side * 0.03, 0.02, 1.02), m=iron, sub=1),
            box(0.11, 0.12, 0.28, (x + side * 0.03, -0.05, 0.86), rot=(0.25, 0, 0), m=iron, taper=(1.25, 1.2)),
            box(0.1, 0.12, 0.1, (x + side * 0.03, -0.1, 0.7), m=leather),
        ]
        for k in range(3):
            p.append(spike(0.035, 0.2, (x + side * (0.05 + k * 0.05), 0.02 - k * 0.04, 1.58 - k * 0.03),
                           (0, side * (0.5 + k * 0.25), 0), rust))
        arms[nm] = ((x, 0, 1.42), p)

    weapon = sword(mat("A_Klinge", (0.2, 0.2, 0.21), rough=0.35, metal=1, dirt=0.6), leather,
                   loc=(0.36, -0.1, 0.72), length=0.95)

    cape = [cloth(0.7, 1.25, 1.5, (0, 0.06, 1.52), arc_top=2.8, arc_bot=3.4, m=cloth_m, tatter=0.4, depth=0.14, lean=0.22, name="Umhang")]

    return group("Held_A", {
        "Rumpf": ((0, 0, 1.0), torso), "Kopf": ((0, 0, 1.55), head),
        **legs, **arms, "Waffe": ((0.36, -0.1, 0.72), weapon), "Umhang": ((0, 0.06, 1.5), cape)})


# ------------------------------------------------------------------ B: Laternenträger in Kapuze
def held_b():
    cloth_m = mat("B_Mantel", (0.045, 0.04, 0.038), rough=0.98, dirt=0.6)
    leather = mat("B_Leder", (0.09, 0.055, 0.035), rough=0.7, dirt=0.6)
    iron = mat("B_Eisen", (0.1, 0.1, 0.1), rough=0.5, metal=0.85, dirt=0.7)
    wood = mat("B_Holz", (0.07, 0.045, 0.03), rough=0.85, dirt=0.6)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)
    bone = mat("Knochen", (0.5, 0.46, 0.38), rough=0.7, dirt=0.6)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.13
        legs[nm] = ((x, 0, 0.95), [
            box(0.15, 0.17, 0.5, (x, 0, 0.7), m=leather, taper=(1.1, 1.1)),
            box(0.13, 0.15, 0.42, (x, 0, 0.27), m=cloth_m, taper=(1.15, 1.1)),
            box(0.15, 0.27, 0.1, (x, -0.05, 0.05), m=leather),
            box(0.15, 0.03, 0.06, (x, -0.08, 0.42), m=iron, bevel=0),   # Schienen-Riemen
        ])

    torso = [
        box(0.44, 0.28, 0.5, (0, 0, 1.22), m=leather, taper=(1.15, 1.0), bevel=0.03),
        box(0.42, 0.3, 0.08, (0, 0, 1.08), m=iron),                                   # Gürtel
        box(0.03, 0.31, 0.5, (0.1, 0, 1.25), rot=(0, 0.6, 0), m=iron, bevel=0),          # Schräggurt
        cloth(0.5, 0.75, 0.9, (0, 0, 1.08), arc_top=6.0, arc_bot=6.1, m=cloth_m, tatter=0.4, depth=0.1,
              lean=0.02, name="Rock"),                                                   # Mantel-Schoß rundum
    ]
    # Knochen-Talismane am Gürtel
    for i, dx in enumerate((-0.12, -0.04, 0.05)):
        torso.append(cyl(0.012, 0.14 + i * 0.03, (dx, -0.17, 0.95 - i * 0.02), m=bone, n=5))

    head = [
        ball(0.12, (0, -0.02, 1.68), m=dark, sub=1),
        cloth(0.34, 0.46, 0.4, (0, 0.0, 1.93), arc_top=4.4, arc_bot=4.7, rows=4, cols=10, tatter=0.05,
              m=cloth_m, depth=0.25, lean=0.0, name="Kapuze"),
        ball(0.17, (0, 0.04, 1.86), m=cloth_m, sub=1, scale=(1.0, 1.1, 1.0)),
        cyl(0.12, 0.3, (0, 0.14, 1.98), rot=(-1.0, 0, 0), m=cloth_m, n=6, r2=0.0),   # Zipfel
        box(0.1, 0.03, 0.04, (0, -0.15, 1.7), m=dark, bevel=0),
    ]
    # Schulterumhang (Gugel)
    head.append(cloth(0.5, 0.7, 0.38, (0, 0.0, 1.55), arc_top=5.6, arc_bot=5.9, rows=3, cols=14, tatter=0.3,
                      m=cloth_m, depth=0.12, lean=0.0, name="Gugel"))

    arms = {}
    # Linker Arm hebt den Stab mit der Laterne
    xl = -0.38
    arms["ArmL"] = ((xl, 0, 1.42), [
        box(0.13, 0.14, 0.32, (xl - 0.06, -0.04, 1.27), rot=(0.4, -0.4, 0), m=cloth_m),
        box(0.12, 0.13, 0.28, (xl - 0.12, -0.2, 1.1), rot=(1.0, 0, 0), m=leather, taper=(1.2, 1.2)),
        box(0.1, 0.1, 0.1, (xl - 0.14, -0.33, 1.02), m=leather),
    ])
    xr = 0.3
    arms["ArmR"] = ((xr, 0, 1.42), [
        box(0.13, 0.14, 0.32, (xr, 0, 1.25), m=cloth_m),
        box(0.12, 0.13, 0.28, (xr + 0.02, -0.06, 0.98), rot=(0.3, 0, 0), m=leather, taper=(1.2, 1.2)),
        box(0.1, 0.1, 0.1, (xr + 0.02, -0.13, 0.83), m=leather),
    ])
    sx = xl - 0.14
    staff = [cyl(0.025, 2.1, (sx, -0.33, 1.05), m=wood, n=6),
             box(0.34, 0.03, 0.03, (sx - 0.12, -0.33, 2.02), m=iron),
             spike(0.02, 0.15, (sx, -0.33, 2.15), (0, 0, 0), iron),
             cyl(0.005, 0.12, (sx - 0.26, -0.33, 1.96), m=iron, n=4)]
    staff += lantern((sx - 0.26, -0.33, 1.78), iron, power=45, scale=1.0)
    weapon = sword(mat("B_Klinge", (0.18, 0.18, 0.19), rough=0.4, metal=1, dirt=0.7), leather,
                   loc=(0.33, -0.13, 0.83), length=0.75)
    return group("Held_B", {
        "Rumpf": ((0, 0, 1.0), torso), "Kopf": ((0, 0, 1.55), head), **legs, **arms,
        "Laterne": ((sx, -0.33, 1.02), staff), "Waffe": ((0.33, -0.13, 0.83), weapon)})


# ------------------------------------------------------------------ C: Wächter mit Schild
def held_c():
    mail = mat("C_Kette", (0.09, 0.09, 0.09), rough=0.55, metal=0.8, dirt=0.8)
    iron = mat("C_Eisen", (0.12, 0.115, 0.11), rough=0.45, metal=0.9, dirt=0.7)
    cloth_m = mat("C_Stoff", (0.07, 0.06, 0.05), rough=0.95, dirt=0.7)
    leather = mat("C_Leder", (0.08, 0.05, 0.03), rough=0.75, dirt=0.6)
    wood = mat("C_Holz", (0.06, 0.04, 0.028), rough=0.9, dirt=0.8)
    fur = mat("C_Fell", (0.07, 0.06, 0.055), rough=1, dirt=0.5)
    dark = mat("Schwarz", (0.01, 0.01, 0.01), rough=1, dirt=0)
    sigil = mat("C_Zeichen", (0.25, 0.04, 0.02), rough=0.9, dirt=0.8)

    legs = {}
    for side, nm in ((-1, "BeinL"), (1, "BeinR")):
        x = side * 0.15
        legs[nm] = ((x, 0, 0.95), [
            box(0.18, 0.2, 0.5, (x, 0, 0.7), m=cloth_m, taper=(1.1, 1.1)),
            box(0.15, 0.17, 0.42, (x, 0, 0.27), m=leather, taper=(1.25, 1.1)),
            box(0.17, 0.3, 0.1, (x, -0.05, 0.05), m=leather),
        ])
    torso = [
        box(0.52, 0.32, 0.55, (0, 0, 1.2), m=mail, taper=(1.12, 1.0), bevel=0.03),
        box(0.54, 0.34, 0.3, (0, 0, 0.85), m=mail, taper=(0.9, 0.95)),                 # Kettenhemd-Schoß
        box(0.5, 0.34, 0.08, (0, 0, 1.0), m=leather),
        box(0.3, 0.02, 0.6, (0, -0.18, 1.05), m=cloth_m, bevel=0),                       # Wappenrock
        box(0.12, 0.022, 0.2, (0, -0.19, 1.22), m=sigil, bevel=0, taper=(0.2, 1)),       # verbranntes Zeichen
    ]
    # Fellkragen
    for i in range(10):
        a = -math.pi * 0.95 + i * (math.pi * 1.9 / 9)
        torso.append(ball(0.11, (math.sin(a) * 0.26, -math.cos(a) * 0.18 + 0.02, 1.52), m=fur, sub=1,
                          scale=(1, 1, 0.7), jitter=0.02))
    head = [
        ball(0.13, (0, -0.01, 1.7), m=mat("C_Haut", (0.25, 0.19, 0.16), rough=0.7, dirt=0.6), sub=2,
             scale=(0.9, 1, 1.1)),
        half_ball(0.16, (0, 0, 1.76), m=iron, scale=(1, 1, 1.05), seg=10),                # Kesselhelm
        cyl(0.25, 0.08, (0, 0, 1.75), m=iron, n=10, r2=0.15),                              # Krempe schräg
        box(0.03, 0.03, 0.15, (0, -0.15, 1.7), m=iron, bevel=0),                           # Nasal
        box(0.2, 0.02, 0.03, (0, -0.12, 1.71), m=dark, bevel=0),                           # Augenschatten
        box(0.18, 0.12, 0.08, (0, -0.06, 1.57), m=fur),                                    # Bart
    ]
    arms = {}
    for side, nm in ((-1, "ArmL"), (1, "ArmR")):
        x = side * 0.34
        arms[nm] = ((x, 0, 1.42), [
            half_ball(0.16, (x, 0, 1.43), rot=(0, side * 0.3, 0), m=iron, scale=(1.1, 1, 0.7)),
            box(0.14, 0.15, 0.32, (x + side * 0.02, 0, 1.2), m=mail),
            box(0.13, 0.14, 0.28, (x + side * 0.02, -0.08, 0.94), rot=(0.4, 0, 0), m=leather, taper=(1.2, 1.2)),
            box(0.11, 0.12, 0.11, (x + side * 0.02, -0.16, 0.79), m=leather),
        ])
    # Rundschild am linken Arm
    shield = [cyl(0.33, 0.05, (-0.46, -0.22, 1.02), rot=(math.pi / 2, 0, -0.6), m=wood, n=12),
              cyl(0.35, 0.03, (-0.45, -0.21, 1.02), rot=(math.pi / 2, 0, -0.6), m=iron, n=12),
              spike(0.07, 0.16, (-0.5, -0.27, 1.02), (math.pi / 2, 0, -0.6), iron)]
    # Kratzer/Brandspuren auf dem Schild
    for i in range(3):
        shield.append(box(0.24, 0.01, 0.025, (-0.48 + i * 0.03, -0.25, 0.92 + i * 0.09),
                          rot=(0, R.uniform(-0.6, 0.6), -0.6), m=dark, bevel=0))
    # Axt in der Rechten
    axe = [cyl(0.025, 0.9, (0.4, -0.16, 0.55), m=wood, n=6),
           box(0.04, 0.22, 0.2, (0.4, -0.27, 0.92), m=iron, taper=(1, 1.6)),
           box(0.04, 0.04, 0.06, (0.4, -0.12, 0.92), m=iron)]
    return group("Held_C", {
        "Rumpf": ((0, 0, 1.0), torso), "Kopf": ((0, 0, 1.55), head), **legs, **arms,
        "Schild": ((-0.36, 0, 1.42), shield), "Waffe": ((0.4, -0.16, 0.79), axe)})
