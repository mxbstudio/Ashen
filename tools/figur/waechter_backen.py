#!/usr/bin/env python3
"""Held „Wächter“, Schritt 1 von 2 (Schritt 2: waechter_bauen.gd): bereitet Max' Bild-zu-3D-Modell auf (22.12.).
Quelle (quelle/): waechter_weiss.glb (weiß, ohne Skelett) und drei Ansichten des Helden (vorn, hinten, links).
- Bodenplatte und Fäden weg, auf 1,83 m; Rumpf, Kutte, Ärmel und Beine werden getrennt (im Modell verwachsen)
- Bettrolle auf dem Rücken als echte Form (im Modell fehlt sie)
- Ansichten per Passpunkten aufs Modell verzogen, nur wo die Stelle in der Ansicht wirklich zu sehen ist; Rest gefüllt
- gebacken: Farbe (Glanzlichter entfernt), Relief (Normalen), Rauheit/Verdeckung/Glut
- Gewichte: Kutte und Ärmel hängen an eigenen Stoff-Knochen (Figur.CLOTH)
Ergebnis: assets/look/figur/waechter_{farbe,normal,orm}.png und quelle/waechter_teile.bin/.json für Schritt 2.
Aufruf: pip install trimesh embreex scipy opencv-python-headless xatlas; python3 tools/figur/waechter_backen.py"""
import json, os
import cv2, numpy as np, trimesh, xatlas
from scipy import ndimage as ndi
from scipy.interpolate import RBFInterpolator
from scipy.sparse import coo_matrix, diags
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT = HERE + "/quelle/", HERE + "/../../assets/look/figur/"
HEIGHT, PX, FOOT = 1.83, 511.0, 982.0     # m; Bildpunkte je Meter; Bildzeile der Sohlen
SIZE = 2048
rng = np.random.default_rng(7)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)

# --- Skelett (Ruhehaltung der Puppe, m) und Bindehaltung: Arme gesenkt und leicht vor, Beine gespreizt wie im Modell
REST = {"pelvis": (0, .9167, -.0501), "spine_01": (0, 1.0505, -.0156), "spine_02": (0, 1.1736, -.0004),
        "spine_03": (0, 1.3148, -.0049), "neck_01": (0, 1.4876, -.0105), "Head": (0, 1.5687, .0051)}
for sd, k in (("l", 1), ("r", -1)):
    for b, p in {"clavicle": (.0188, 1.4579, .0714), "upperarm": (.1919, 1.4408, -.0654),
                 "lowerarm": (.4663, 1.4408, -.0701), "hand": (.7389, 1.4408, -.0654), "thigh": (.089, .9321, .0014),
                 "calf": (.089, .5318, -.0014), "foot": (.089, .1037, -.0358), "ball": (.089, .0152, .1132)}.items():
        REST[f"{b}_{sd}"] = (p[0] * k, p[1], p[2])
REST = {b: np.array(p, float) for b, p in REST.items()}


def rot(axis, ang, at):
    return trimesh.transformations.rotation_matrix(ang, axis, at)


delta = {b: np.eye(4) for b in REST}      # Knochen → Verschiebung Ruhe → Bindehaltung
for sd, k in (("l", 1), ("r", -1)):
    up = rot((1, 0, 0), -.09, REST["upperarm_" + sd]) @ rot((0, 0, 1), -1.13 * k, REST["upperarm_" + sd])
    elbow = (up @ np.append(REST["lowerarm_" + sd], 1))[:3]
    lo = rot((1, 0, 0), -.12, elbow) @ up
    leg = rot((0, 0, 1), (.105 if k > 0 else .07) * k, REST["thigh_" + sd])
    delta |= {"upperarm_" + sd: up, "lowerarm_" + sd: lo, "hand_" + sd: lo, "thigh_" + sd: leg, "calf_" + sd: leg}
    ankle = (leg @ np.append(REST["foot_" + sd], 1))[:3]
    foot = np.eye(4)
    foot[:3, 3] = ankle - REST["foot_" + sd]    # Fuß steht gerade
    delta |= {"foot_" + sd: foot, "ball_" + sd: foot}
J = {b: (delta[b] @ np.append(p, 1))[:3] for b, p in REST.items()}

# Stoff-Knochen: Name → (Eltern, Gelenke in der Bindehaltung; das letzte ist nur das Ende)
CLOTH = {}
for i in range(8):
    a = i * np.pi / 4
    CLOTH[f"kutte{i}"] = ("pelvis", [np.array([np.sin(a) * r, y, np.cos(a) * r * .85 - .01])
                          for y, r in ((.95, .19), (.71, .215), (.47, .24), (.21, .27))])
CLOTH["aermel_l"] = ("lowerarm_l", [np.array(p) for p in ((.345, 1.12, -.05), (.325, .98, -.10), (.30, .82, -.13))])
CLOTH["aermel_r"] = ("upperarm_r", [np.array(p) for p in ((-.265, 1.2, -.08), (-.27, 1.0, -.11), (-.28, .81, -.11))])
BONES = list(J) + [f"{c}_{k}" for c, (_, p) in CLOTH.items() for k in range(len(p) - 1)]
BI = {b: i for i, b in enumerate(BONES)}


# --- Form -------------------------------------------------------------------------------------------------------------
def load():
    m = trimesh.load(SRC + "waechter_weiss.glb").to_geometry()
    v = m.vertices
    f = m.faces[v[m.faces][:, :, 1].mean(1) > v[:, 1].min() + .02]
    foot = v[f][:, :, 1].min()
    s = HEIGHT / (v[:, 1].max() - foot)
    y = (v[:, 1] - foot) * s
    c = v[(y > 1.0) & (y < 1.3)].mean(0)
    v = np.c_[(v[:, 0] - c[0]) * s, y, (v[:, 2] - c[2]) * s + REST["spine_02"][2]]
    used, inv = np.unique(f, return_inverse=True)
    return v[used], inv.reshape(-1, 3)


def comps(f, n):
    a, b = np.r_[f[:, 0], f[:, 1]], np.r_[f[:, 1], f[:, 2]]
    return connected_components(coo_matrix((np.ones(len(a)), (a, b)), shape=(n, n)), directed=False)[1][f[:, 0]]


def split(V, F):
    """Teil je Dreieck: 0 Rumpf/Kutte, ±1 Ärmel/Arm, ±2 Bein. Schnitt dort, wo das Modell nur verwachsen ist."""
    P = V[F]
    E = np.linalg.norm(P - np.roll(P, 1, 1), axis=2).max(1)
    x, y, z = P.mean(1).T
    thin = trimesh.triangles.area(P) / E ** 2 < .04
    keep = ~((E > .05) & (thin | (E > .1)) & (np.abs(x) > .24) & (y > .5) & (y < .88))        # Fäden zwischen Händen und Kutte
    arm = np.where((x < np.interp(y, [.80, .85, .9, 1, 1.1, 1.2, 1.3], [-.28, -.24, -.23, -.215, -.2, -.19, -.185])) & (y > .72), -1,
          np.where((x > np.interp(y, [.72, .80, .85, .9, 1, 1.1, 1.2, 1.3], [.37, .31, .262, .262, .255, .243, .245, .205])) & (y > .7), 1, 0))
    arm[y > 1.42] = 0
    keep &= ~((x > .285) & (x < .395) & (y > .65) & (y < .815))       # Seilschlaufe zwischen Hand und Kutte
    hs = [0, .15, .3, .45, .6, .7, .8, .9]
    cx = np.where(x > 0, np.interp(y, hs, [.185, .185, .165, .15, .135, .125, .115, .10]),
                  -np.interp(y, hs, [.15, .15, .14, .13, .12, .11, .10, .09]))
    r = np.interp(y, [0, .12, .2, .3, .45, .6, .75, .85], [.3, .12, .095, .098, .108, .115, .118, .118])
    near = np.where((np.hypot(x - cx, z) < r) & (y < .84) & keep)[0]
    lab = comps(F[near], len(V))
    leg = np.zeros(len(F), int)
    for s in (1, -1):
        m = np.bincount(lab[(y[near] < .1) & (np.sign(x[near]) == s)]).argmax()
        leg[near[lab == m]] = 1
    part = np.where(leg == 1, np.where(x > 0, 2, -2), arm)
    for p in (0, 1, -1, 2, -2):                                          # lose Krümel weg
        i = np.where((part == p) & keep)[0]
        lab = comps(F[i], len(V))
        c = np.bincount(lab)
        keep[i[(c[lab] < 150)]] = False
    return F[keep], part[keep]


def bedroll():
    """Gerollte Decke: Walze mit Falten, leicht schräg, Enden als Schnecke eingedrückt; zwei Seile drumherum."""
    n, m, L, R = 56, 30, .205, .068
    v, f = [], []
    for i in range(m + 1):
        t = i / m * 2 - 1
        for j in range(n):
            a = j / n * 2 * np.pi
            r = R * (1 + .035 * np.sin(3 * a + 5 * t) + .025 * np.sin(7 * a - 9 * t)) * (1 - .10 * abs(t) ** 6)
            r *= 1 - .16 * sum(np.exp(-((t - q) / .05) ** 2) for q in (-.42, .42))      # vom Seil eingeschnürt
            v.append((t * L + .006 * np.sin(4 * a), r * np.sin(a), r * np.cos(a)))
    for i in range(m):
        for j in range(n):
            a, b = i * n + j, i * n + (j + 1) % n
            f += [(a, a + n, b), (b, a + n, b + n)]
    for e, row in ((-1, 0), (1, m)):
        prev = [row * n + j for j in range(n)]
        for k in range(1, 9):
            q = 1 - k / 8.5
            cur = []
            for j in range(n):
                a = j / n * 2 * np.pi
                cur.append(len(v))
                v.append((e * (L - .012 * (.5 + .5 * np.cos(2 * np.pi * (q * 4 + a / 2 / np.pi))) * (k > 1)), R * .9 * q * np.sin(a), R * .9 * q * np.cos(a)))
            for j in range(n):
                a, b, c, d = prev[j], prev[(j + 1) % n], cur[j], cur[(j + 1) % n]
                f += [(a, b, c), (b, d, c)] if e < 0 else [(a, c, b), (b, c, d)]
            prev = cur
    ms = [trimesh.Trimesh(v, f, process=False)]
    for q in (-.42, .42):                                               # Seile
        ring = trimesh.creation.torus(R * .93, .0085, major_sections=30, minor_sections=7)
        ring.apply_transform(trimesh.transformations.rotation_matrix(np.pi / 2, (0, 1, 0)))
        ring.apply_translation((q * L, 0, 0))
        ms.append(ring)
    b = trimesh.util.concatenate(ms)
    b.apply_transform(trimesh.transformations.rotation_matrix(-.19, (0, 0, 1)))
    b.apply_translation((.012, 1.135, -.222))
    if b.volume < 0:
        b.invert()
    return np.array(b.vertices), np.array(b.faces)


def assemble():
    V, F = load()
    F, part = split(V, F)
    v, f, p, base = [], [], [], 0
    for q in (0, 1, -1, 2, -2):
        used, inv = np.unique(F[part == q], return_inverse=True)
        v.append(V[used]); f.append(inv.reshape(-1, 3) + base); p.append(np.full(len(used), q)); base += len(used)
    rv, rf = bedroll()
    v.append(rv); f.append(rf + base); p.append(np.full(len(rv), 3))
    return np.vstack(v), np.vstack(f), np.concatenate(p)


# --- Gewichte -----------------------------------------------------------------------------------------------------------
def weights(V, F, part):
    n = len(V)
    W = np.zeros((n, len(BONES)))
    x, y, z = V.T

    def put(sel, bone, w):
        W[sel, BI[bone]] += np.broadcast_to(w, sel.shape)[sel] if np.ndim(w) else w
    body = (part == 0) | (part == 3)
    # Rumpf: nach Höhe zwischen Becken und Hals überblenden
    chain, hs = ["pelvis", "spine_01", "spine_02", "spine_03"], [.98, 1.10, 1.23, 1.36]
    for i, b in enumerate(chain):
        put(body, b, np.interp(y, hs, np.eye(4)[i]))
    head = smooth(.115, .085, np.hypot(x - .01, z - .02)) * smooth(1.50, 1.60, y)
    head = np.maximum(head, smooth(1.655, 1.68, y)) * (part == 0)
    W[body] *= (1 - head[body])[:, None]
    put(body, "Head", head * smooth(1.5, 1.62, y)); put(body, "neck_01", head * (1 - smooth(1.5, 1.62, y)))
    for sd, k in (("l", 1), ("r", -1)):
        s = part == 0
        sh = smooth(.15, .235, x * k) * smooth(1.24, 1.3, y) * s                     # Schulter
        W[s] *= (1 - sh[s])[:, None]
        up = smooth(1.5, 1.42, y)
        put(s, "upperarm_" + sd, sh * (.35 + .65 * up)); put(s, "clavicle_" + sd, sh * .65 * (1 - up))
        s = part == k
        el, wr, so = J["lowerarm_" + sd], J["hand_" + sd], J["upperarm_" + sd]
        d1 = unit(wr - el)
        t = (V - el) @ d1
        lo = smooth(-.05, .05, t)
        ha = smooth(-.02, .03, (V - wr) @ d1)
        # Abstand vom Arm: was weit weg hängt, ist Ärmelstoff
        ax = np.where((t > 0)[:, None], el + t[:, None] * d1, so + ((V - so) @ unit(el - so))[:, None] * unit(el - so))
        far = np.linalg.norm(V - ax, axis=1)
        inner = -(x - ax[:, 0]) * k - (z - ax[:, 2])                                  # nach innen/hinten
        c = "aermel_" + sd
        cl = smooth(.055, .10, far) * smooth(0, .05, inner) * smooth(1.28, 1.14, y)
        if k > 0:
            cl = np.maximum(cl, smooth(.075, .12, far) * smooth(1.2, 1.05, y))
        pts = CLOTH[c][1]
        k1 = smooth(pts[1][1] + .06, pts[1][1] - .06, y)
        put(s, "upperarm_" + sd, (1 - cl) * (1 - lo)); put(s, "lowerarm_" + sd, (1 - cl) * lo * (1 - ha))
        put(s, "hand_" + sd, (1 - cl) * lo * ha)
        put(s, c + "_0", cl * (1 - k1)); put(s, c + "_1", cl * k1)
        s = part == 2 * k
        kn = smooth(.60, .46, y); an = smooth(.17, .08, y); ba = smooth(.05, .10, z) * smooth(.12, .05, y)
        put(s, "thigh_" + sd, (1 - kn)); put(s, "calf_" + sd, kn * (1 - an))
        put(s, "foot_" + sd, an * (1 - ba)); put(s, "ball_" + sd, an * ba)
    # Kutte: zwei Nachbar-Ketten nach Winkel, darin nach Höhe
    s = part == 0
    skirt = smooth(1.0, .88, y) * s
    W[s] *= (1 - skirt[s])[:, None]
    a = (np.arctan2(x, z / .85) / (np.pi / 4)) % 8
    i0 = np.floor(a).astype(int) % 8
    fr = smooth(.1, .9, a - np.floor(a))
    lev = [np.interp(-y, [-.80, -.66], [1, 0]), None, np.interp(-y, [-.54, -.40], [0, 1])]
    lev[1] = 1 - lev[0] - lev[2]
    for q in range(3):
        for i in range(8):
            put(s, f"kutte{i}_{q}", skirt * lev[q] * ((i0 == i) * (1 - fr) + ((i0 + 1) % 8 == i) * fr))
    W /= W.sum(1, keepdims=True)
    e = np.r_[F[:, [0, 1]], F[:, [1, 2]], F[:, [2, 0]]]
    A = coo_matrix((np.ones(len(e)), (e[:, 0], e[:, 1])), shape=(n, n)).tocsr()
    A = ((A + A.T) > 0).astype(float)
    A = diags(1 / np.maximum(np.asarray(A.sum(1)).ravel(), 1)) @ A
    rigid = part == 3
    for _ in range(10):
        W2 = .4 * W + .6 * (A @ W)
        W = np.where(rigid[:, None], W, W2)
    W[rigid] = 0
    W[rigid, BI["spine_02"]] = .5; W[rigid, BI["spine_01"]] = .5
    top = np.argsort(-W, 1)[:, :4]
    w = np.take_along_axis(W, top, 1)
    return top, w / w.sum(1, keepdims=True)


# --- Ansichten ---------------------------------------------------------------------------------------------------------
# Passpunkte: Stelle im weißen Modell (Bildpunkte) → dieselbe Stelle in der Ansicht
MARKS = {
    "vorne": [(515, 47, 503, 48), (471, 95, 462, 100), (567, 95, 548, 100), (517, 102, 504, 101), (516, 124, 503, 130),
              (515, 143, 503, 147), (515, 166, 503, 178), (480, 150, 471, 155), (552, 150, 537, 152), (360, 245, 357, 243),
              (664, 213, 640, 218), (430, 170, 418, 172), (605, 170, 580, 172), (622, 340, 598, 340), (415, 340, 403, 340),
              (725, 360, 690, 360), (775, 500, 744, 498), (700, 300, 662, 300), (640, 500, 612, 500), (632, 350, 606, 350),
              (312, 400, 308, 400), (290, 480, 290, 480), (300, 583, 297, 585), (737, 583, 708, 587), (420, 430, 405, 425),
              (410, 478, 395, 482), (447, 440, 430, 440), (387, 440, 380, 440), (620, 410, 595, 410), (455, 612, 443, 608),
              (558, 612, 528, 608), (435, 560, 422, 560), (489, 560, 477, 560), (588, 550, 575, 548), (545, 760, 525, 760),
              (532, 860, 512, 860), (385, 885, 372, 878), (640, 878, 620, 860), (690, 880, 665, 865), (632, 700, 615, 700),
              (410, 700, 397, 700), (408, 900, 400, 900), (465, 900, 450, 900), (383, 976, 372, 976), (464, 976, 450, 976),
              (572, 900, 557, 900), (635, 900, 610, 900), (580, 976, 558, 976), (660, 976, 636, 976), (375, 480, 368, 480),
              (490, 380, 476, 378)],
    "hinten": [(505, 47, 523, 48), (457, 100, 478, 108), (553, 100, 563, 108), (505, 135, 522, 142), (360, 212, 383, 218),
               (665, 245, 668, 243), (305, 360, 334, 355), (250, 500, 281, 498), (405, 350, 428, 350), (605, 350, 618, 340),
               (283, 583, 315, 585), (722, 583, 723, 585), (727, 440, 722, 440), (690, 340, 690, 335), (425, 190, 442, 185),
               (500, 290, 512, 285), (404, 445, 408, 430), (597, 361, 624, 385), (398, 390, 405, 390), (605, 420, 632, 420),
               (500, 402, 516, 407), (435, 700, 450, 700), (575, 700, 577, 700), (440, 860, 430, 865), (568, 860, 568, 870),
               (328, 885, 358, 870), (375, 880, 410, 872), (650, 700, 646, 700), (668, 880, 665, 870), (360, 700, 378, 700),
               (395, 900, 417, 900), (448, 900, 468, 900), (555, 900, 574, 900), (615, 900, 625, 900), (362, 976, 390, 976),
               (445, 976, 466, 976), (562, 976, 574, 976), (640, 976, 655, 976)],
    "links": [(505, 47, 475, 48), (443, 122, 413, 122), (452, 85, 422, 85), (556, 90, 516, 90), (510, 105, 480, 108),
              (448, 165, 435, 178), (545, 135, 512, 141), (565, 135, 543, 144), (610, 250, 582, 250), (417, 300, 403, 300),
              (412, 400, 405, 400), (497, 350, 466, 350), (485, 450, 452, 450), (463, 490, 440, 485), (550, 480, 540, 470),
              (575, 330, 548, 330), (505, 215, 492, 212), (470, 550, 434, 560), (515, 550, 480, 560), (493, 583, 455, 588),
              (627, 402, 598, 412), (662, 402, 630, 412), (627, 367, 598, 377), (627, 437, 598, 447), (592, 402, 566, 412),
              (620, 700, 588, 700), (640, 870, 610, 880), (413, 600, 403, 600), (415, 700, 402, 700), (395, 890, 398, 882),
              (397, 976, 406, 976), (556, 976, 560, 976), (487, 900, 488, 900), (553, 900, 545, 900), (500, 750, 478, 750),
              (560, 750, 540, 750)],
}
VIEWS = {"vorne": ((1, 0, 0), (0, 0, 1)), "hinten": ((-1, 0, 0), (0, 0, -1)), "links": ((0, 0, -1), (1, 0, 0))}
K = 2                     # Ansichten doppelt so fein rechnen


def view(name):
    """Ansicht im Raum des Modells: Farbe (linear, entglänzt), Relief-Steigung, Maske."""
    im = cv2.imread(SRC + f"ansicht_{name}.png")[:, :, ::-1]
    ink = im.min(2) < 125
    lab, _ = ndi.label(ndi.binary_closing(ink, iterations=2))
    mask = lab == np.bincount(lab[lab > 0]).argmax()
    ys, xs = np.where(mask[:120])                               # Schädel samt Glanz: konvexe Hülle
    hull = np.zeros(mask.shape, np.uint8)
    cv2.fillConvexPoly(hull, cv2.convexHull(np.c_[xs, ys].astype(np.int32)), 1)
    mask |= hull > 0
    mask[480:] &= ndi.binary_erosion(im.min(2) < 100)[480:]     # helle Löcher im Saum nicht
    mask[976:] &= False
    hi = (im.astype(float) / 255) ** 2.2
    lum = hi.mean(2) + 1e-4
    # Glanzlichter (Schädel, Riemen) stauchen, eingebackene große Schatten halb herausrechnen
    m = mask.astype(float)
    blur = lambda a, s: ndi.gaussian_filter(a * m, s) / np.maximum(ndi.gaussian_filter(m, s), 1e-3)
    low, wide = np.exp(blur(np.log(lum), 9)), np.exp(blur(np.log(lum), 60))
    new = lum * (wide / low) ** .45
    skin = np.zeros_like(lum); skin[:140] = 1
    c2 = np.where(skin > 0, .055, .12)
    new = np.where(new > c2, c2 * (1 + .35 * np.log(new / c2)), new)
    head = ndi.gaussian_filter(skin, 4)                       # Kopf: alle Ansichten gleich hell, nur das Relief bleibt
    shine = smooth(.05, .13, lum)
    new = new * (1 - head) + head * .024 * (np.clip(lum / np.exp(blur(np.log(lum), 13)), .35, 1.6) ** .85 * (1 - shine) + shine)
    chroma = hi / lum[..., None]
    col = chroma * new[..., None]
    # außerhalb der Figur mit der nächsten Farbe füllen, damit am Rand nichts Weißes hereinblutet
    core = ndi.binary_erosion(mask, iterations=2)
    ix = ndi.distance_transform_edt(~core, return_indices=True)[1]
    col = col[ix[0], ix[1]]
    P = np.array(MARKS[name], float)
    corners = np.array([(0, 0), (1024, 0), (0, 1024), (1024, 1024)], float)
    a, b = np.r_[P[:, :2], corners], np.r_[P[:, 2:], corners]
    g = np.stack(np.meshgrid(np.arange(0, 1025, 16), np.arange(0, 1025, 16)), -1).reshape(-1, 2).astype(float)
    d = RBFInterpolator(a, b - a, kernel="thin_plate_spline", smoothing=20)(g).reshape(65, 65, 2)
    yy, xx = np.mgrid[0:1024 * K, 0:1024 * K] / K
    off = [ndi.map_coordinates(d[..., i], [yy / 16, xx / 16], order=1) for i in (0, 1)]
    mx, my = (xx + off[0]).astype(np.float32), (yy + off[1]).astype(np.float32)
    col = cv2.remap(col.astype(np.float32), mx, my, cv2.INTER_CUBIC, borderMode=cv2.BORDER_REPLICATE).clip(1e-4, 1)
    ok = cv2.remap(core.astype(np.float32), mx, my, cv2.INTER_LINEAR)
    h = np.log(col.mean(2))
    h = .7 * (ndi.gaussian_filter(h, 1.2) - ndi.gaussian_filter(h, 10)) + .6 * (ndi.gaussian_filter(h, 3) - ndi.gaussian_filter(h, 16))
    h = np.tanh(h * 1.2)
    gx, gy = ndi.sobel(h, 1) / 8, ndi.sobel(h, 0) / 8
    col = col * np.exp(.5 * h)[..., None]                     # Falten und Nähte auch aus der Ferne lesbar
    return col, ok, gx, gy


def depth(mesh, r, d):
    n = 1024 * K
    u, v = np.meshgrid(np.arange(n) / K, np.arange(n) / K)
    o = ((u[..., None] - 512) / PX * r + (FOOT - v[..., None]) / PX * np.array([0, 1, 0]) + d * 3).reshape(-1, 3)
    z = np.full(n * n, -9.)
    loc, ir, _ = mesh.ray.intersects_location(o, np.tile(-d, (len(o), 1)), multiple_hits=False)
    z[ir] = loc @ d
    return z.reshape(n, n)


# --- Backen ------------------------------------------------------------------------------------------------------------
def raster(uv, F):
    """Je Texel: Dreieck und Gewichte."""
    tri = np.full((SIZE, SIZE), -1)
    bc = np.zeros((SIZE, SIZE, 3), np.float32)
    T = uv[F] * SIZE - .5
    for i, t in enumerate(T):
        x0, y0 = np.floor(t.min(0)).astype(int).clip(0); x1, y1 = np.ceil(t.max(0)).astype(int).clip(None, SIZE - 1)
        gx, gy = np.meshgrid(np.arange(x0, x1 + 1), np.arange(y0, y1 + 1))
        a, b, c = t
        den = (b[1] - c[1]) * (a[0] - c[0]) + (c[0] - b[0]) * (a[1] - c[1])
        if abs(den) < 1e-12:
            continue
        w0 = ((b[1] - c[1]) * (gx - c[0]) + (c[0] - b[0]) * (gy - c[1])) / den
        w1 = ((c[1] - a[1]) * (gx - c[0]) + (a[0] - c[0]) * (gy - c[1])) / den
        w2 = 1 - w0 - w1
        s = (w0 >= -.02) & (w1 >= -.02) & (w2 >= -.02)
        tri[gy[s], gx[s]] = i
        bc[gy[s], gx[s]] = np.stack([w0[s], w1[s], w2[s]], -1)
    return tri, bc


def main():
    V, F, part = assemble()
    mesh = trimesh.Trimesh(V, F, process=False)
    N = unit(np.array(mesh.vertex_normals))
    bo, we = weights(V, F, part)
    at = xatlas.Atlas()
    at.add_mesh(V.astype(np.float32), F.astype(np.uint32), N.astype(np.float32))
    co = xatlas.ChartOptions(); co.max_iterations = 2; co.normal_deviation_weight = 1.0; co.max_cost = 6.0
    po = xatlas.PackOptions(); po.resolution = SIZE; po.padding = 3; po.bilinear = True
    at.generate(co, po)
    vm, F, uv = at[0]
    F = F.astype(int)
    print("Atlas", at.width, at.height, "Karten", at.chart_count, "Füllung", at.utilization, "Punkte", len(V), "→", len(vm))
    uv = uv * [at.width, at.height] / max(at.width, at.height)
    V, N, part, bo, we = V[vm], N[vm], part[vm], bo[vm], we[vm]
    # Tangente = Richtung wachsender u; Binormale immer cross(N, T) (w = 1)
    P, U = V[F], uv[F]
    e1, e2, d1, d2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0], U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
    det = d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1]
    tf = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * np.sign(det)[:, None]
    T = np.zeros_like(V)
    for k in range(3):
        np.add.at(T, F[:, k], tf)
    T = unit(T - N * (T * N).sum(1, keepdims=True))

    tri, bc = raster(uv, F)
    S = tri >= 0
    b, ids = bc[S].astype(float), F[tri[S]]
    mix = lambda a: (a[ids] * b[..., None]).sum(1)
    p, n, t = mix(V), unit(mix(N)), mix(T)
    t = unit(t - n * (t * n).sum(1, keepdims=True))
    pt = part[ids[:, 0]]
    print("Texel", S.sum())
    col, wsum, bump = np.zeros((len(p), 3)), np.zeros(len(p)), np.zeros((len(p), 3))
    for name, sides in (("vorne", (1,)), ("hinten", (1,)), ("links", (1, -1))):
        c, ok, gx, gy = view(name)
        for s in sides:
            r, d = np.array(VIEWS[name][0], float), np.array(VIEWS[name][1], float) * s
            z = depth(mesh, r, d)                     # s = -1: Blick von rechts, Bild von links gespiegelt
            jump = ndi.maximum_filter(z, 7) - z         # knapp hinter einer Kante? (dort liegt oft falsche Farbe)
            u, v = (p @ r * PX + 512) * K, (FOOT - p[:, 1] * PX) * K
            at_ = lambda a, o=1: ndi.map_coordinates(a, [v, u], order=o, mode="nearest")
            vis = (np.abs(at_(z, 0) - p @ d) < .012) & (at_(jump, 0) < .035)
            f = np.clip(n @ d, 0, 1)
            w = vis * at_(ok) ** 2 * np.maximum(f - .12, 0) ** 2.5
            if name == "links":
                w *= np.where(pt == 0, .8, 1.0) * np.where(p[:, 1] > 1.5, 2.5, 1)
                if s < 0:                               # rechter Arm ist bandagiert, nicht im Ärmel
                    w *= np.where(pt == -1, .02, 1)
            for i in range(3):
                col[:, i] += w * at_(c[..., i])
            bump += (w * at_(gx))[:, None] * r - (w * at_(gy))[:, None] * np.array([0, 1, 0])
            wsum += w
    good = (wsum > .004) & ~((np.abs(pt) == 2) & (p[:, 1] > .2))     # Beine unter der Kutte: Bilder zeigen nur Schatten
    col[good] /= wsum[good, None]; bump[good] /= wsum[good, None]
    print("gesehen", good.mean())
    # Verdecktes: Farbe ähnlicher Stellen desselben Teils (nah und möglichst gleich hoch), verwischt
    grp = np.where(np.abs(pt) == 2, 2, np.where(pt == 3, 3, np.where(pt == 0, 0, pt * 1 + 5)))
    for g in np.unique(grp):
        a, h = np.where((grp == g) & good)[0], np.where((grp == g) & ~good)[0]
        a = a[::5]
        if g == 2:                                       # Bandagen nach oben fortsetzen (gespiegelt wiederholt)
            def q(i):
                y = p[i, 1]
                t = np.abs((y - .09) % .22 - .11) + .09
                return np.c_[np.where(y < .09, y, t), n[i] * .05, np.sign(p[i, 0]) * .1]
            k = cKDTree(q(a)).query(q(h))[1]
            col[h], bump[h] = col[a[k]], bump[a[k]]
            continue
        lm = col[a].mean(1)
        a = a[(lm > np.percentile(lm, 25)) & (lm < np.percentile(lm, 85))
              & (((col[a, 0] - col[a, 2]) / lm < .35) | (g == 3))]            # weder Schattenlöcher noch Riemen und Glut
        q = lambda i: np.c_[p[i] * [1, 1, .7], n[i] * .02]
        _, k = cKDTree(q(a)).query(q(h) + rng.normal(0, .012, (len(h), 6)) * [1, 1, 1, 0, 0, 0], k=6)
        col[h] = np.exp(np.log(col[a[k]]).mean(1))
    bump[~good & (np.abs(pt) != 2)] = 0

    # Werkstoffe aus der Farbe: Leder, Haut, Glut, Stoff
    lum = col.mean(1)
    red = (col[:, 0] - col[:, 2]) / (lum + 1e-4)
    y = p[:, 1]
    skin = 1.0 * ((pt == 0) & (y > 1.52) & (np.hypot(p[:, 0] - .01, p[:, 2] - .02) < .115)) * np.maximum(smooth(.05, .3, red), smooth(1.62, 1.68, y))
    beard = skin * smooth(1.70, 1.66, y) * smooth(.03, .06, p[:, 2]) * smooth(.75, .45, red)
    tone = np.array([1.42, .94, .64])                          # Schädel: die Bilder spiegeln dort nur kaltes Licht
    k = (skin * (1 - beard) * .8)[:, None]
    col = col * (1 - k) + lum[:, None] * tone * k
    leather = smooth(.7, 1.2, red) * (y > .75) * (1 - skin) * (np.abs(pt) != 2)
    ember = smooth(.9, 2.0, red) * smooth(.012, .07, lum) * smooth(.62, .45, y) * (pt == 0)
    cloth = (1 - skin) * (1 - leather) * (1 - ember) * smooth(.75, .35, red)
    rope = (1 - skin) * (1 - leather) * (1 - ember) * (1 - cloth)
    # Farbabstimmung: Stoff aus dem Schwarz holen (kühles Kohlegrau), Leder satt, Bandagen fahl
    gain = 2.0 * cloth + 2.3 * leather + .8 * rope + 1.55 * skin + 1.6 * ember
    out = col * gain[:, None]
    tint = np.array([1.04, 1.0, .95])
    sat = (.45 * cloth + 1.0 * leather + 1.15 * rope + 1.05 * skin + 1.0 * ember)[:, None]
    m = out.mean(1, keepdims=True)
    out = (m + (out - m) * sat) * np.where(cloth[:, None] > .5, tint, 1)
    out += cloth[:, None] * np.array([.0055, .0055, .006])
    rough = .92 * cloth + .52 * leather + .88 * rope + (.72 + .2 * beard) * skin + .95 * ember

    # Verdeckung (AO): 64 Strahlen je Punkt, auf die Texel verteilt
    dirs = unit(rng.normal(size=(64, 3)))
    ao = np.zeros(len(V))
    for d in dirs:
        dd = np.where((N @ d)[:, None] < 0, -d, d)
        dd = unit(dd + N * .15)
        ao += ~mesh.ray.intersects_any(V + N * .004, dd) | 0
    ao = mix((ao / 64)[:, None])[:, 0]
    ao = np.clip(.3 + ao, 0, 1)                               # nicht zu dunkel: Ärmel und Kutte bewegen sich

    # Relief: Steigung aus den Bildern, in den Tangentenraum
    amp = 2.0 * cloth + 1.7 * leather + 1.9 * rope + 1.2 * skin + 1.8 * ember
    nn = n - bump * amp[:, None]
    nn = unit(nn)
    bt = np.cross(n, t)
    tn = np.stack([(nn * t).sum(1), (nn * bt).sum(1), np.maximum((nn * n).sum(1), .25)], -1)
    tn = unit(tn)

    def image(a):
        im = np.zeros((SIZE, SIZE, a.shape[1])); im[S] = a
        ix = ndi.distance_transform_edt(~S, return_indices=True)[1]
        return im[ix[0], ix[1]]
    srgb = lambda a: np.where(a < .0031308, a * 12.92, 1.055 * np.clip(a, 1e-6, 1) ** (1 / 2.4) - .055)
    save = lambda name, a: cv2.imwrite(OUT + name, (np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)[:, :, ::-1])
    save("waechter_farbe.png", image(srgb(np.clip(out, 0, 1))))
    save("waechter_normal.png", image(tn * .5 + .5))
    save("waechter_orm.png", image(np.stack([ao, rough, ember], -1)))

    f32, i32 = np.float32, np.int32
    with open(SRC + "waechter_teile.bin", "wb") as fh:
        for a in (V.astype(f32), N.astype(f32), T.astype(f32), uv.astype(f32), bo.astype(i32), we.astype(f32), F[:, ::-1].astype(i32)):
            fh.write(a.tobytes())
    json.dump({"punkte": len(V), "dreiecke": len(F), "knochen": BONES,
               "delta": {k: np.round(v[:3].T, 6).ravel().tolist() for k, v in delta.items()},   # Basis x, y, z, Ursprung
               "stoff": {c: {"eltern": q, "gelenke": [np.round(j, 4).tolist() for j in js]} for c, (q, js) in CLOTH.items()}},
              open(SRC + "waechter_teile.json", "w"), indent=1)


main()
