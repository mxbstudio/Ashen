"""Erzeugt die Konzeptgrafik „Spielfläche mit Mauer“ als SVG (isometrische Blockmauer rechts).
Aufruf: python3 tools/svg/mauer_svg.py [seed] > docs/konzept/spielflaeche_mauer.svg"""
import math, random, sys

rnd = random.Random(int(sys.argv[1]) if len(sys.argv) > 1 else 8630)
W, H, L = 2000, 1125, 44                      # Bildgröße, Kantenlänge einer Zelle in px
C, S = L * math.cos(math.pi / 6), L * 0.5
OX, OY = 330, -330                            # Bildlage des Weltursprungs

# --- Blöcke: Abschnitte entlang x, je Abschnitt Bänder von vorn (Spielfläche) nach hinten ---
vox, bid = {}, 0
def box(x0, x1, y0, y1, z0, z1):
    global bid
    bid += 1
    for x in range(x0, x1):
        for y in range(y0, y1):
            for z in range(z0, z1):
                vox[x, y, z] = bid

x = -20
while x < 52:
    w = rnd.choice((2, 2, 3, 3, 4))
    front = round(0.22 * x + rnd.uniform(-1.2, 1.2))
    y, band = front, 0
    while y > front - 16:
        d = rnd.choice((2, 2, 3, 3, 4))
        h = 3 + band * 2 + rnd.randint(0, 3 + band)       # hinten höher, vorn Stufen
        box(x, x + w, y - d, y, 0, h)
        if h > 3 and rnd.random() < 0.45 and w > 1 and d > 1:   # aufgesetzte, eingerückte Stufe
            box(x, x + w - 1, y - d, y - 1, h, h + rnd.randint(2, 5))
        y -= d; band += 1
    x += w

# --- sichtbare Flächen (oben, +x rechts, +y links), Zeichenreihenfolge hinten → vorn ---
def P(x, y, z):
    return OX + (x - y) * C, OY + (x + y) * S - z * L
FACES = {  # Normale, Eckpunkte (Einheitswürfel)
    "t": ((0, 0, 1), ((0, 0, 1), (1, 0, 1), (1, 1, 1), (0, 1, 1))),
    "r": ((1, 0, 0), ((1, 0, 1), (1, 1, 1), (1, 1, 0), (1, 0, 0))),
    "l": ((0, 1, 0), ((0, 1, 1), (1, 1, 1), (1, 1, 0), (0, 1, 0))),
}
# Kante i verbindet Ecke i und i+1; Nachbarzelle in derselben Fläche über dieser Kante:
EDGE_NB = {"t": [(0, -1, 0), (1, 0, 0), (0, 1, 0), (-1, 0, 0)],
           "r": [(0, 0, 1), (0, 1, 0), (0, 0, -1), (0, -1, 0)],
           "l": [(0, 0, 1), (1, 0, 0), (0, 0, -1), (-1, 0, 0)]}

def exposed(v, n):
    return (v[0] + n[0], v[1] + n[1], v[2] + n[2]) not in vox

def f(p):
    return f"{p[0]:.1f},{p[1]:.1f}"

out = []
for v in sorted(vox, key=lambda v: (v[0] + v[1] + v[2], v[2])):
    b = vox[v]
    for k, (n, corners) in FACES.items():
        if not exposed(v, n):
            continue
        pts = [P(v[0] + a, v[1] + c, v[2] + e) for a, c, e in corners]
        out.append(f'<path class="{k}" d="M{" L".join(f(p) for p in pts)}Z"/>')
        thick = []
        for i, d in enumerate(EDGE_NB[k]):
            nb = (v[0] + d[0], v[1] + d[1], v[2] + d[2])
            if vox.get(nb) != b or not exposed(nb, n):
                thick.append(f"M{f(pts[i])} L{f(pts[(i + 1) % 4])}")
        if thick:
            out.append(f'<path class="k" d="{" ".join(thick)}"/>')

print(f'''<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}">
<defs>
<linearGradient id="bg" x1="0" y1="0" x2="1" y2="1"><stop offset="0" stop-color="#f4f5f7"/><stop offset="1" stop-color="#dfe1e5"/></linearGradient>
<linearGradient id="sh" x1="0" y1="0" x2="1" y2="0"><stop offset="0.45" stop-color="#9aa0ab" stop-opacity="0"/><stop offset="1" stop-color="#9aa0ab" stop-opacity="0.18"/></linearGradient>
<style>
.t{{fill:#eef0f2;stroke:#8a8f99;stroke-width:1}}
.l{{fill:#e1e3e7;stroke:#8a8f99;stroke-width:1}}
.r{{fill:#c4c8cf;stroke:#7d828d;stroke-width:1}}
.k{{fill:none;stroke:#4b505c;stroke-width:3;stroke-linecap:round}}
</style>
</defs>
<rect width="{W}" height="{H}" fill="url(#bg)"/>
<rect width="{W}" height="{H}" fill="url(#sh)"/>
<g stroke-linejoin="round">
{chr(10).join(out)}
</g>
</svg>''')
