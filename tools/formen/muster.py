## Reichweiten-Formen mit Schadensfarben (16.12., Wunsch Max): erzeugt scripts/form_patterns.gd.
## Aufruf: python3 tools/formen/muster.py
## Waben in Achsen-Koordinaten (q, r), flache Oberseite, Held bei (0, 0), (0, -1) = vorn.
## Jede Wabe bekommt eine Stufe 1–4 (Gelb 25 %, Orange 50 %, Rot 75 %, Lila 100 %). Je Form-Stufe hat jede Form etwa
## dasselbe Budget an Punkten (BUD), angepasst um FAC (selbst zielend weniger, mitten hinein mehr).
import math, random
S3 = math.sqrt(3)
DIRS = [(0, -1), (1, -1), (1, 0), (0, 1), (-1, 1), (-1, 0)]  # N NE SE S SW NW (flache Oberseite)


def dist(a, b=(0, 0)):
    dq, dr = a[0] - b[0], a[1] - b[1]
    return (abs(dq) + abs(dr) + abs(dq + dr)) // 2


def px(c):
    q, r = c
    return 1.5 * q, S3 * (r + q / 2)


def add(a, b, k=1):
    return (a[0] + b[0] * k, a[1] + b[1] * k)


def disc(c, rad):
    return {(c[0] + q, c[1] + r) for q in range(-rad, rad + 1) for r in range(-rad, rad + 1)
            if dist((q, r)) <= rad}


def ring(c, rad):
    return {x for x in disc(c, rad) if dist(x, c) == rad}


def line(start, d, n):
    return {add(start, DIRS[d], k) for k in range(1, n + 1)}


def front(c):  # vorn = Winkel zu Norden <= 60.5°
    x, y = px(c)
    if x == 0 and y == 0:
        return False
    return math.degrees(math.acos(-y / math.hypot(x, y))) <= 60.5


O = (0, 0)
P = {}
P["ring"] = ("Nova (Kreis um dich)", "alle Waben um dich", [disc(O, L) - {O} for L in (1, 2, 3)], O)
P["line"] = ("Linie", "gerade nach vorn, vorn stark, hinten schwächer", [line(O, 0, n) for n in (7, 9, 11)], O)   # 20.12. Max: richtig lang
P["cone"] = ("Fächer", "Bogen vor dir", [{c for c in disc(O, L) if front(c)} for L in (2, 3, 4)], O)
P["far"] = ("Ferner Kreis", "Einschlag auf die dichteste Gruppe", [disc((0, -5), 1), disc((0, -6), 2), disc((0, -6), 2)], O)
P["star"] = ("Stern", "6 Strahlen um dich", [set().union(*[line(O, d, n) for d in range(6)]) for n in (2, 3, 4)], O)
P["outer"] = ("Außenring", "trifft nur auf Abstand", [ring(O, 2), ring(O, 2), ring(O, 2) | ring(O, 3)], O)


def wall(rows, half):
    out = set()
    for c in disc(O, 6):
        x, y = px(c)
        for k in range(rows):
            yy = -S3 * (1.25 + k)
            if abs(y - yy) <= S3 * 0.5 + 0.01 and abs(x) <= 1.5 * half + 0.01:
                out.add(c)
    return out


P["wall"] = ("Querriegel", "Wand quer vor dir, stößt zurück", [wall(1, 2), wall(1, 3), wall(2, 3)], O)
TRAIL = [(0, 1), (-1, 2), (-1, 3), (-2, 4), (-2, 5), (-3, 6), (-3, 7)]
P["trail"] = ("Spur", "brennende Waben, über die du gelaufen bist", [set(TRAIL[:n]) for n in (3, 5, 7)], O)
CHAIN = [(1, -3), (3, -5), (1, -6), (-2, -5), (-3, -8)]
P["chain"] = ("Sprungkette", "springt von Gegner zu Gegner", [set(CHAIN[:n]) for n in (3, 4, 5)], O)
P["roll"] = ("Wandernder Kreis", "ein Kreis rollt nach vorn", [set().union(*[disc((0, -k), 1) for k in range(1, n + 1)]) - {O} for n in (2, 3, 4)], O)
# neu
P["trident"] = ("Dreizack (neu)", "drei Linien nach vorn", [line(O, 0, n) | line(O, 1, n) | line(O, 5, n) for n in (2, 3, 4)], O)
P["crescent"] = ("Halbmond (neu)", "Sichelschnitt mit Lücke vor dir", [{c for c in ring(O, 2) if front(c)}, {c for c in ring(O, 2) | ring(O, 3) if front(c)}, {c for c in ring(O, 2) | ring(O, 3) | ring(O, 4) if front(c)}], O)
random.seed(7)
pool = sorted(c for c in disc((0, -4), 3))
random.shuffle(pool)
P["rain"] = ("Streuregen (neu)", "Einschläge verstreut vor dir", [set(pool[:n]) for n in (4, 7, 11)], O)
P["ripple"] = ("Echo (neu)", "Nova, die nachhallt", [ring(O, 1), ring(O, 1) | ring(O, 3), ring(O, 1) | ring(O, 3)], O)
P["charge"] = ("Ansturm (neu)", "vorstürmen, am Ende Aufprall", [line(O, 0, n) | {c for c in ring((0, -n), 1) if px(c)[1] <= px((0, -n))[1] + 0.01} for n in (2, 3, 4)], O)


TIER = [None, (232, 180, 23), (224, 86, 10), (178, 30, 24), (138, 58, 196)]
BUD = [14, 26, 42]
FAC = {"ring": 1.0, "line": 1.0, "cone": 1.0, "far": 0.8, "star": 1.0, "outer": 0.9, "wall": 0.85,
       "trail": 1.15, "chain": 0.8, "roll": 0.95, "trident": 1.0, "crescent": 0.95, "rain": 0.85, "ripple": 1.0, "charge": 1.1}


def weight(key, c, cells):
    d = dist(c)
    if key in ("cone", "star"): return 1.0 / d
    if key == "ripple": return 1.0 / d
    if key == "far":
        m = (0, -5) if (0, -5) in cells and len(cells) == 7 else (0, -6)
        return 1.0 / (1 + dist(c, m))
    if key == "chain": return 1.0 / (1 + CHAIN.index(c) * 0.35)
    if key in ("trident", "crescent", "wall"): return 1.0 / (1 + abs(px(c)[0]) * 0.4)
    if key == "charge": return 1.0 if c[0] != 0 or c not in line(O, 0, 6) or d >= max(dist(x) for x in cells) - 0 else 0.45
    if key == "rain": return 0.8 + 0.4 * ((c[0] * 7 + c[1] * 13) % 5) / 4
    if key == "ring": return 1.0 / (d ** 0.5)
    if key == "line": return 1.0 / (d ** 0.8)
    if key == "roll": return 1.0 + 0.25 * (-px(c)[1] / S3)
    if key == "outer": return 1.0 if d == 2 else 0.7
    return 1.0


def tiers(key, cells, lvl, prev):
    T = BUD[lvl] * FAC[key]
    ws = {c: weight(key, c, cells) for c in cells}
    best = None
    for i in range(1, 4000):
        k = i * 0.005
        t = {c: min(4, max(prev.get(c, 1), round(w * k))) for c, w in ws.items()}
        sm = sum(t.values())
        if best is None or abs(sm - T) < abs(best[0] - T):
            best = (sm, t)
    return best[1], T


lines = ["## Erzeugt von tools/formen/muster.py – nicht von Hand ändern.", "## Waben je Form und Form-Stufe: [q, r, Farbe 1–4], Held bei (0, 0), (0, -1) = vorn.",
         "## Sprungkette und Spur: in der Reihenfolge der Treffer. Ferner Kreis: FAR_MID ist die Mitte des Einschlags.",
         "class_name FormPatterns", "", "const CELLS := {"]
for key, (name, desc, levels, hero) in P.items():
    prev, out = {}, []
    for i, cells in enumerate(levels):
        tr, _ = tiers(key, cells, i, prev)
        prev = tr
        order = {"chain": CHAIN, "trail": TRAIL}.get(key)
        cs = sorted(cells, key=order.index) if order else sorted(cells, key=lambda c: (c[1], c[0]))
        out.append("[" + ", ".join("[%d, %d, %d]" % (c[0], c[1], tr[c]) for c in cs) + "]")
    lines.append('\t"%s": [%s],' % (key, ",\n\t\t".join(out)))
lines += ["}", "const FAR_MID := [[0, -5], [0, -6], [0, -6]]", ""]
open("scripts/form_patterns.gd", "w").write("\n".join(lines))
