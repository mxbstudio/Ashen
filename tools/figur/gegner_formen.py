"""Gegner-Figuren (22.12., Max: „richtig nice modern und brutal“): jede Art als eigener Körper aus Formeln (form.py).
Aufruf: python tools/figur/gegner_formen.py [name …]   (braucht numpy scipy scikit-image xatlas fast-simplification pillow;
tools/figur/quelle/puppe.json schreibt gegner_bauen.gd), danach gegner_bauen.gd."""
import os, sys
from form import *

HERE = os.path.dirname(os.path.abspath(__file__))
SRC, OUT, TEX = HERE + "/quelle/puppe.json", HERE + "/quelle/gegner", HERE + "/../../assets/look/gegner"

# Farben (sRGB 0–1)
ASH, PALE, ROT = A(.50, .47, .44), A(.62, .57, .51), A(.36, .31, .27)
CHAR, RAW, BLOOD = A(.075, .068, .066), A(.40, .075, .055), A(.20, .018, .016)
BONE, IRON, EDGE, RUST = A(.60, .53, .42), A(.17, .17, .18), A(.56, .55, .54), A(.30, .15, .08)
LEATHER, CLOTH = A(.16, .105, .075), A(.17, .145, .135)


# --- Bausteine am Körper ----------------------------------------------------------------------------------------------
def fleshy(p):
    fib = np.where(np.abs(p[..., 0]) > .3, noise(p * A(.25, 1, 1), 95), noise(p * A(1, .25, 1), 95))
    return fbm(p, 26, 3) * .004 + (fib - .5) * .007


def limbs(o, b=1.0, arm=1.0, leg=1.0, mat="haut"):
    """Arme und Beine mit Muskeln; b = Masse."""
    J = o.b.J
    sh, el, wr = J["upperarm_l"], J["lowerarm_l"], J["hand_l"]
    r = b * arm
    q = lambda t, p, s: p + (s - p) * t
    o.add("haut", cap(sh, el, .047 * r, .036 * r), k=.03, m=True)
    o.add("haut", ell(sh + A(.01, .012, 0), A(.075, .062, .064) * r), k=.035, m=True)                       # Schulter
    o.add("haut", ell(q(.52, sh, el) + A(0, .012, .022 * r), A(.09, .035 * r, .034 * r)), k=.02, m=True)     # Bizeps
    o.add("haut", ell(q(.5, sh, el) + A(0, -.008, -.026 * r), A(.10, .034 * r, .032 * r)), k=.02, m=True)    # Trizeps
    o.add("haut", cap(el, wr, .036 * r, .024 * r), k=.025, m=True)
    o.add("haut", ell(q(.28, el, wr) + A(0, .008, 0), A(.095, .042 * r, .046 * r)), k=.025, m=True)          # Unterarm
    o.add("haut", ell(el + A(.0, 0, -.03 * r), A(.022, .02, .018)), k=.012, m=True)
    hp, kn, an, ba = J["thigh_l"], J["calf_l"], J["foot_l"], J["ball_l"]
    r = b * leg
    o.add("haut", cap(hp, kn, .072 * r, .046 * r), k=.03, m=True)
    o.add("haut", ell(q(.4, hp, kn) + A(.014, 0, .03 * r), A(.058 * r, .15, .05 * r)), k=.03, m=True)        # Oberschenkel
    o.add("haut", ell(q(.45, hp, kn) + A(0, 0, -.03 * r), A(.052 * r, .14, .044 * r)), k=.03, m=True)
    o.add("haut", ell(kn + A(0, .01, .032 * r), A(.032 * r, .04, .024 * r)), k=.012, m=True)                 # Kniescheibe
    o.add("haut", cap(kn, an, .042 * r, .028 * r), k=.025, m=True)
    o.add("haut", ell(q(.3, kn, an) + A(.004, 0, -.03 * r), A(.046 * r, .105, .042 * r)), k=.025, m=True)    # Wade
    o.add("haut", cap(an + A(0, -.03, 0), ba + A(0, .022, -.01), .036, .032), k=.02, m=True)
    o.add("haut", ell(an + A(0, -.06, -.02), A(.032, .04, .036)), k=.02, m=True)
    for i in range(4):
        x = .02 * (i - 1.4)
        o.add("haut", cap(ba + A(x, .018, 0), ba + A(x * 1.5, .008, .07 - abs(i - .8) * .01), .015, .011), k=.008, m=True)
        o.add("horn", cap(ba + A(x * 1.5, .012, .065 - abs(i - .8) * .01), ba + A(x * 1.7, .002, .105 - abs(i - .8) * .012), .009, .002), "ball_l", m=True)


def trunk(o, b=1.0, belly=1.0, chest=1.0):
    J = o.b.J
    pe, s1, s2, s3, ne = (J[n] for n in ("pelvis", "spine_01", "spine_02", "spine_03", "neck_01"))
    o.add("haut", ell(pe + A(0, .01, .03), A(.135, .10, .095) * b), k=.03)
    o.add("haut", ell(pe + A(.06, -.03, -.02), A(.075, .085, .075) * b), k=.03, m=True)
    o.add("haut", ell((s1 + s2) / 2 + A(0, 0, .01), A(.112, .12, .085) * b * A(belly, 1, belly)), k=.04)
    o.add("haut", ell((s2 + s3) / 2 + A(0, .06, .0), A(.155 * chest, .15, .112 * chest) * A(b, 1, b)), k=.04)
    o.add("haut", ell(s3 + A(.085, .035, .055 * b), A(.082, .06, .045) * b * chest), k=.025, m=True)          # Brust
    o.add("haut", ell(s3 + A(.10, -.02, -.06 * b), A(.07, .13, .05) * b * chest), k=.03, m=True)              # Rücken
    o.add("haut", cap(J["clavicle_l"] + A(.02, .02, -.04), J["upperarm_l"] + A(0, .015, 0), .05 * b, .055 * b), k=.035, m=True)
    o.add("haut", cap(ne + A(0, -.05, 0), J["Head"] + A(0, .03, .01), .062 * b, .05 * b), k=.03)
    o.add("haut", cap(ne + A(.02, .05, -.02), J["upperarm_l"] + A(-.05, .04, -.01), .035 * b, .035 * b), k=.04, m=True)


def claws(o, n=1.0, mat="horn", m=True):
    """Klauenhand, Finger halb geschlossen, lange Krallen."""
    w = o.b.J["hand_l"]
    o.add("haut", ell(w + A(.055, -.005, 0), A(.06, .024, .046)), "hand_l", k=.02, m=m)
    for i, z in enumerate((.036, .012, -.013, -.036)):
        a = w + A(.09, .0, z)
        l = (1.05, 1.15, 1.08, .9)[i] * n
        c, d = a + A(.05 * l, .016, z * .35), a + A(.085 * l, -.018 * l, z * .55)
        o.add("haut", tube([a, c, d], [.016, .0145, .0115], 7), "hand_l", k=.01, m=m)
        o.add("haut", ell(c, A(.0165, .0165, .0165)), "hand_l", k=.006, m=m)
        o.add(mat, tube([d + A(-.008, .008, 0), d + A(.03 * l, -.028 * l, z * .1), d + A(.022 * l, -.085 * l, z * .12)], [.012, .0095, .001], 8), "hand_l", m=m)
    a = w + A(.035, -.01, .04)
    o.add("haut", tube([a, a + A(.03, -.012, .035), a + A(.055, -.035, .045)], [.018, .015, .012], 7), "hand_l", k=.01, m=m)
    o.add(mat, tube([a + A(.05, -.03, .045), a + A(.07, -.06, .045), a + A(.062, -.10, .035)], [.012, .009, .001], 7), "hand_l", m=m)


GRIP = A(.083, -.012, 0)      # Mitte der Faust ab Handgelenk; was sie hält, liegt entlang z


def fist(o, m=True, mat="haut", s=1.0):
    """Geschlossene Faust um einen Stiel entlang z."""
    w = o.b.J["hand_l"]
    o.add(mat, ell(w + A(.05, .008, 0), A(.055, .026, .046) * s), "hand_l", k=.015, m=m)
    for i, z in enumerate((.036, .012, -.013, -.036)):
        c = w + GRIP + A(0, 0, z * s)
        o.add(mat, tube([c + A(-.005, .03, 0) * s, c + A(.03, .02, 0) * s, c + A(.032, -.02, 0) * s, c + A(-.002, -.032, 0) * s], [.0145 * s] * 4, 9), "hand_l", k=.005, m=m)
    c = w + GRIP
    o.add(mat, tube([c + A(-.045, -.01, .05) * s, c + A(-.01, -.034, .045) * s, c + A(.022, -.034, .03) * s], [.017 * s, .015 * s, .013 * s], 7), "hand_l", k=.01, m=m)


def skull(o, s=1.0, jaw=.05, mat="haut", fangs=1.0, tilt=0.0):
    """Totenkopf mit offenem Maul, schmaler Schädel nach hinten gezogen; jaw = wie weit (m), tilt = Kiefer schief (m)."""
    h = o.b.J["Head"] + A(0, .085, .012) * s
    e = lambda c, r, R=np.eye(3): ell(h + A(*c) * s, A(*r) * s, R)
    o.add(mat, e((0, .028, -.034), (.066, .064, .098), rot(-16)), "Head", k=.02)
    o.add(mat, e((0, .018, .035), (.055, .050, .062)), "Head", k=.02)
    o.add(mat, e((0, -.030, .055), (.044, .052, .050)), "Head", k=.02)
    o.add(mat, e((.050, -.020, .050), (.022, .017, .036), rot(0, -18)), "Head", k=.012, m=True)              # Jochbein
    for sd in (1, -1):                                                                                      # Brauen, tief und zornig
        o.add(mat, tube([h + A(sd * .008, .016, .098) * s, h + A(sd * .036, .032, .088) * s, h + A(sd * .062, .026, .050) * s], [.011 * s, .015 * s, .009 * s], 7), "Head", k=.01)
    o.carve(mat, e((.030, -.004, .092), (.021, .017, .036), rot(0, 0, 14)), k=.008, m=True)                  # Augenhöhle
    o.carve(mat, e((0, -.034, .108), (.010, .018, .022)), k=.006)                                           # Nasenloch
    o.carve(mat, e((.060, -.050, .030), (.018, .026, .030)), k=.012, m=True)                                 # eingefallene Wange
    j = h + A(tilt, -.080 - jaw, .030 - jaw * .25) * s
    o.carve(mat, e((tilt * .5, -.078 - jaw * .45, .072), (.044, .020 + jaw * .55, .062)), k=.01)
    for sd in (1, -1):
        o.add(mat, tube([h + A(sd * .058, -.03, -.005) * s, h + A(sd * .054 + tilt * .5, -.078 - jaw * .6, .010) * s, j + A(sd * .032, -.005, .055) * s, j + A(0, -.006, .072) * s],
                        [.012 * s, .013 * s, .015 * s, .017 * s], 10), "Head", k=.012)
        for t in (.3, .55, .8):                                                                             # Sehnen spannen im Maulwinkel
            o.add(mat, tube([h + A(sd * (.050 - t * .012), -.055, .02 + t * .05) * s, j + A(sd * (.046 - t * .010), .004, .010 + t * .035) * s], [.0055 * s, .0028 * s, .0055 * s], 6), "Head", k=.004)
    o.add("glut", e((tilt * .4, -.058 - jaw * .4, .008), (.032, .022 + jaw * .42, .040)), "Head")
    o.add("glut", e((.030, -.002, .066), (.0135, .0115, .012)), "Head", m=True)
    for i in range(5):
        x = .006 + i * .0088
        l = (.019, .018, .034, .017, .014)[i] * fangs
        for sd in (1, -1):
            z = .098 - (i * .0095) ** 2 * 11
            o.add("zahn", cap(h + A(sd * x, -.064, z) * s, h + A(sd * x * 1.02, -.064 - l, z + .002) * s, .0062 * s, .0012), "Head")
            z = .064 - (i * .0095) ** 2 * 10
            o.add("zahn", cap(j + A(sd * x * .95, .004, z) * s, j + A(sd * x * .95, .004 + l * .9, z + .003) * s, .0058 * s, .0012), "Head")


def hair(o, n=26, l=.30, s=1.0, seed=1, top=.02):
    """Nasse, verfilzte Strähnen vom Scheitel nach hinten und zur Seite."""
    r = np.random.default_rng(seed)
    h = o.b.J["Head"] + A(0, .085, .012) * s
    for i in range(n):
        a = np.radians(r.uniform(-150, 150))
        out = A(np.sin(a), 0, -np.cos(a))
        a0 = h + (out * .035 + A(0, .085 + top, -.03)) * s
        a1 = h + (out * A(.080, 0, .118) + A(0, .035, -.02)) * s
        ll = l * r.uniform(.45, 1.1)
        a2 = a1 + out * .018 + A(0, -ll * .5, r.uniform(-.02, .01))
        a3 = a2 + out * r.uniform(-.01, .03) + A(r.uniform(-.02, .02), -ll * .5, 0)
        w = r.uniform(.006, .013) * s
        o.add("haar", tube([a0, a1, a2, a3], [w, w * 1.15, w * .8, .001], 12), "Head", k=.003)


def ribs(o, n=6, mat="knochen", r=1.0, broken=(), open_=.03):
    """Rippen, die aus der Haut stehen; broken = (Nummer, Seite) abgebrochen und nach außen gebogen."""
    J = o.b.J
    for i in range(n):
        y = J["spine_03"][1] + .075 - i * .042
        w = (.115, .138, .150, .150, .142, .126, .108)[i] * r
        z = (.098, .112, .120, .118, .108, .092, .080)[i] * r
        for sd in (1, -1):
            P = [A(sd * .02, y + .035, -.105 * r), A(sd * w, y + .018, -.055 * r), A(sd * w * 1.02, y - .012, .035 * r),
                 A(sd * w * .66, y - .035, z), A(sd * open_, y - .03, z + .012)]
            if (i, sd) in broken:
                P = P[:3] + [A(sd * w * .95, y - .02, z + .035), A(sd * w * .62, y - .012, z + .085)]
            b = "spine_03" if i < 3 else "spine_02"
            o.add(mat, tube(P, [.009, .011, .011, .0105, .004 if (i, sd) in broken else .008], 14), b, k=.004)


def spikes(o, pts, mat="knochen", bone=None):
    """Dornen: (Fuß, Spitze, Dicke, Krümmung nach oben, Knochen)."""
    for a, t, r, bend, b in pts:
        a, t = A(*a), A(*t)
        o.add(mat, tube([a, (a + t) / 2 + A(0, bend, 0), t], [r, r * .72, .0012], 9), b or bone, k=.004)


# --- Bemalung -------------------------------------------------------------------------------------------------------------
def painter(skin=ASH, dark=CHAR, char=.0, blood=None, wounds=None, cloth=CLOTH, cape=A(.13, .035, .03), metal=IRON, veins=.5, ember=1.0, bone=BONE, torn=.35):
    """char(P) = verkohlt 0–1, torn = wie viel Haut in Fetzen ab ist, blood(P) = Blut 0–1, wounds = [(Mitte, Radius)] rohes Fleisch."""
    def paint(P, N, mat, cur):
        n = len(P)
        fine, mid, wide = cur.T
        col = np.tile(skin, (n, 1)); rough = np.full(n, .78); met = np.zeros(n); glow = np.zeros(n)
        n1, n2, n3 = fbm(P, 9, 4), fbm(P + 5, 38, 3), noise(P, 160) - .5
        mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[:, None]
        # Haut: fleckig, Vertiefungen dunkel und rötlich, Kanten ausgeblichen
        h = mat == "haut"
        c = col * (.92 + .42 * n1 + .26 * n2 + .34 * n3)[:, None]
        c = mix(c, A(.33, .17, .15), smooth(.05, .9, n1) * .55)
        c = mix(c, A(.20, .10, .09), smooth(.0, -.35, mid) * .8 + smooth(0, -.25, fine) * .45)
        c = mix(c, skin * 1.45, smooth(.12, .5, mid) * .45 + smooth(.1, .4, fine) * .25)
        v = smooth(.10, .0, np.abs(fbm(P + 2, 17, 3))) * smooth(-.2, .5, fbm(P, 6, 2))
        c = mix(c, A(.16, .13, .16), v * veins)
        off = fbm(P * A(1, .7, 1) + 31, 8, 4) + n2 * .15                                                       # Haut in Fetzen ab: rohes Fleisch
        t = smooth(.62 - torn, .68 - torn, off)
        c = mix(c, A(.24, .055, .045) * (.5 + 1.0 * noise(P * A(1, .3, 1), 170))[:, None], t * .9)
        c = mix(c, A(.09, .03, .025), smooth(.05, .0, np.abs(off - .64 + torn)) * .8)
        ch = np.zeros(n) if callable(char) is False else np.clip(char(P) + n1 * .35 * (char(P) > .02), 0, 1)
        crack = smooth(.09, .0, cells(P[h], 30)) if h.any() else np.zeros(0)
        c = mix(c, dark * (1 + .5 * n2 + .8 * np.clip(fine, 0, 1))[:, None], smooth(.3, .7, ch))
        g = np.zeros(n); g[h] = crack * smooth(.45, .8, ch[h]) * smooth(-.15, .5, fbm(P[h] + 9, 7, 3)) * ember
        rr = .66 - .15 * smooth(0, .5, mid) + .25 * ch - .25 * t
        for w, r in wounds or []:
            d = np.linalg.norm(P - A(*w), axis=1) / r + n1 * .35 + n2 * .12
            t = smooth(1.05, .8, d)
            fib = noise(P * A(1, .25, 1), 190)
            c = mix(c, RAW * (.45 + 1.1 * fib)[:, None], t * h)
            c = mix(c, BLOOD * .6, smooth(.25, .0, np.abs(d - .95)) * h * .85)
            rr = np.where(t > .4, .36, rr)
        col[h], rough[h], glow[h] = c[h], rr[h], g[h]
        # Knochen, Zähne, Krallen
        for m, base in (("knochen", bone), ("zahn", bone * .95), ("horn", A(.13, .11, .10)), ("geweih", A(.21, .165, .125)), ("kohle", A(.06, .055, .055))):
            i = mat == m
            if i.any():
                c = base * (1 + .25 * n1 + .25 * n2 + .2 * n3)[:, None]
                c = mix(c, base * A(.36, .24, .17), smooth(.1, -.3, mid) + smooth(.02, -.2, fine) * .6)
                c = mix(c, base * 1.3 + .04, smooth(.25, .6, fine) * .6)
                col[i], rough[i] = c[i], .52
        # Eisen: schwarz geschmiedet, Kanten blank, Rost in den Fugen, Kratzer
        i = mat == "eisen"
        if i.any():
            c = metal * (1 + .35 * n1 + .25 * n2)[:, None]
            rust = smooth(.1, .8, n1 * .7 + n2 * .5 - mid * 1.2)
            c = mix(c, RUST * (1 + .5 * n3)[:, None], rust * .65)
            scr = smooth(.035, .0, np.abs(noise(P @ rot(20, 35, 50) * A(1, .12, 1), 60) - .5)) * smooth(.1, .6, n2)
            wear = np.clip(smooth(.10, .45, fine) + smooth(.12, .45, mid) * .5 + scr * .5, 0, 1) * (1 - rust * .5)
            c = mix(c, EDGE, wear * .85)
            c = mix(c, A(.03, .025, .022), smooth(0, -.35, mid) * .9)
            col[i], rough[i], met[i] = c[i], (.62 - .28 * wear + .25 * rust)[i], (.75 - .6 * rust)[i]
        for m, base in (("leder", LEATHER), ("stoff", cloth), ("umhang", cape), ("binde", A(.40, .35, .28)), ("haar", A(.055, .048, .045)), ("feder", A(.050, .046, .052)),
                        ("holz", A(.125, .092, .068)), ("seil", A(.185, .145, .10))):
            i = mat == m
            if i.any():
                weave = noise(P * A(1, .15, 1), 230) - .5 if m in ("stoff", "umhang", "holz", "haar", "feder") else n3
                c = base * (1 + .35 * n1 + .22 * n2 + .55 * weave)[:, None]
                c = mix(c, base * .30, smooth(.05, -.35, mid) * .9)
                c = mix(c, base * 1.9 + .02, smooth(.1, .45, mid) * .5 + smooth(.15, .4, fine) * .35)
                col[i], rough[i] = c[i], {"leder": .6, "haar": .35, "feder": .72}.get(m, .92)
                if m == "feder" and callable(char):                                                              # verkohlte Spitzen glimmen
                    glow[i] = smooth(.35, .9, char(P[i]) + n1[i] * .3) * smooth(.16, .02, cells(P[i], 34)) * ember
        i = mat == "stein"                                                                                       # Basalt: Kanten hell, oben Asche
        if i.any():
            c = A(.125, .125, .135) * (1 + .4 * n1 + .35 * n2 + .5 * n3)[:, None]
            c = mix(c, A(.38, .38, .39), smooth(.10, .5, mid) * .55 + smooth(.1, .4, fine) * .5)
            c = mix(c, A(.33, .31, .29), smooth(.45, .9, N[:, 1] + n1 * .4) * .65)
            c = mix(c, A(.03, .02, .02), smooth(0, -.4, mid) * .8)
            col[i], rough[i] = c[i], .82
            glow[i] = (smooth(-.12, -.5, mid) * smooth(-.3, .4, n1))[i] * .45 * ember
        if blood is not None:
            b = np.clip(blood(P), 0, 1)
            run = noise(P * A(1, .12, 1) + 4, 60) - .5                                                        # Spritzer und Laufspuren
            t = smooth(.46, .60, b * .85 + n1 * .38 + n2 * .24 + run * .5 - .02) * (b > .02) * (mat != "glut")
            old = smooth(-.2, .6, n2)
            col = mix(col, BLOOD * (.75 + .9 * old)[:, None], t * .92)
            rough = np.where(t > .5, .36 + .3 * old, rough); met = met * (1 - t); glow *= 1 - t
        i = mat == "glut"
        col[i] = A(.16, .03, .01); glow[i] = np.clip(.8 + .5 * n2, .35, 1.0)[i] * ember; rough[i] = .9
        return np.clip(col, 0, 1), np.clip(rough, .05, 1), met, glow
    return paint


ball = lambda p, c, r: np.clip(1.3 - np.linalg.norm(p - A(*c), axis=1) / r, 0, 1)


# --- Die Gegner --------------------------------------------------------------------------------------------------------------
def crawler():
    """Kriecher: ausgeweidet, lange Arme, verkohlte Glieder, Wirbel als Dornen, viel zu weites Maul."""
    st = {"lowerarm_l": 1.35, "lowerarm_r": 1.35, "hand_l": 1.35, "hand_r": 1.35, "spine_02": 1.1, "spine_03": 1.1, "neck_01": 1.05, "Head": 1.5}
    B = Bones(SRC, st)
    o = Body(B, (-1.32, -.02, -.32), (1.32, 1.98, .36), .005)
    J = B.J
    limbs(o, .78, 1.0, .92); trunk(o, .84, .62, 1.0); claws(o, 1.45); skull(o, 1.18, .066, fangs=1.4); hair(o, 20, .26, 1.18)
    o.carve("haut", ell(J["spine_01"] + A(0, .055, .10), (.085, .12, .085)), k=.02)                                  # aufgerissener Bauch
    o.add("glut", ell(J["spine_01"] + A(0, .07, .0), (.055, .10, .035)), "spine_02")
    ribs(o, 7, r=.93, broken={(4, 1), (5, -1), (6, 1)}, open_=.035)
    for i, t in enumerate(np.linspace(0, 1, 9)):                                                                      # Wirbel-Dornen
        ch = [J["pelvis"], J["spine_01"], J["spine_02"], J["spine_03"], J["neck_01"], J["Head"]]
        p = spline(ch, 40)[int(t * 38)] + A(0, 0, -.075 - .03 * np.sin(t * 3.0))
        l = .05 + .075 * np.sin(t * np.pi) ** 1.5
        o.add("knochen", tube([p + A(0, 0, .03), p + A(0, .005, -l * .5), p + A(0, -.03, -l)], [.02, .013, .001], 7),
              ["pelvis", "spine_01", "spine_01", "spine_02", "spine_02", "spine_03", "spine_03", "neck_01", "Head"][i], k=.006)
    el = J["lowerarm_l"]                                                                                               # Knochen durch den Ellbogen
    o.add("knochen", tube([el + A(.03, 0, -.01), el + A(-.03, .01, -.06), el + A(-.10, .03, -.10)], [.018, .015, .001], 8), "lowerarm_l", k=.005, m=True)
    for a, b in ((.05, .3), (-.05, .32), (.0, .27)):                                                                   # Fetzen am Becken
        o.add("stoff", cape(J["pelvis"][1] + .04, J["pelvis"][1] - b, .06, .05, [(0, .085), (2, .078)], .02, 3, .01, .14, .006, a * 40, a * 1.3, 1), "pelvis")
    o.add("stoff", cape(J["pelvis"][1] + .04, J["pelvis"][1] - .34, .12, .09, [(0, -.12), (2, -.105)], .02, 5, .012, .2, .006, 3, 0, -1), "pelvis")
    o.roughen("haut", fleshy)
    o.wrap("seil", "haut", lambda p: .010 + .004 * np.sin((p[:, 0] + p[:, 1] * 1.5 + p[:, 2]) * 230), lambda p: .016 - np.abs(p[:, 1] - J["pelvis"][1] - .04 + p[:, 0] * .15))
    dist = lambda p: np.maximum(smooth(.42, .72, np.abs(p[:, 0])), smooth(.55, .25, p[:, 1]))
    return o.part_legs().mesh(), B, st, painter(
        PALE * .92, char=dist, veins=.75,
        blood=lambda p: np.maximum.reduce([ball(p, J["Head"] + A(0, -.03, .10), .16), ball(p, J["spine_01"] + A(0, -.02, .10), .15),
                                           smooth(1.18, 1.30, np.abs(p[:, 0])) * .8, ball(p, J["spine_03"] + A(0, .06, .1), .10) * .8]),
        wounds=[(J["spine_01"] + A(0, .05, .06), .15), (J["Head"] + A(0, .0, .1), .10), (J["upperarm_l"] + A(.1, .03, .02), .09),
                (J["thigh_r"] + A(0, -.15, .06), .10)]), 7000, None


def cloth_weights(top, knee=.5, hem=.9):
    """Rock/Kutte: oben am Becken, nach unten mehr an den Beinen."""
    def f(v, mat, W, b):
        i = (mat == "stoff") & (v[:, 1] < top)
        y, x = v[i, 1], v[i, 0]
        k = smooth(top, top - .38, y) * hem
        l = smooth(-.13, .13, x)
        c = smooth(knee + .10, knee - .15, y)
        w = np.zeros((i.sum(), W.shape[1]))
        w[:, b.idx["pelvis"]] = 1 - k
        for sd, q in (("_l", l), ("_r", 1 - l)):
            w[:, b.idx["thigh" + sd]] = k * q * (1 - c)
            w[:, b.idx["calf" + sd]] = k * q * c
        W[i] = w
        i = mat == "umhang"
        y = v[i, 1]
        w = np.zeros((i.sum(), W.shape[1]))
        a, c = smooth(1.12, 1.32, y), smooth(1.05, .75, y)
        w[:, b.idx["spine_03"]] = a; w[:, b.idx["spine_01"]] = (1 - a) * (1 - c); w[:, b.idx["pelvis"]] = (1 - a) * c
        W[i] = w
        return W
    return f


def boots(o, mat="leder", y=.40):
    o.wrap(mat, "haut", lambda p: .010 + .006 * smooth(.10, .0, np.abs(p[:, 1] - y + .03)) + .004 * np.sin(p[:, 1] * 130) * (p[:, 1] > .12), lambda p: y - p[:, 1] + .01 * noise(p, 30))


def restless():
    """Wiedergänger: verwester Bewohner, Kleider in Fetzen, eine Brustseite offen, Kiefer schief ausgerenkt, Strick am Hals."""
    st = {"hand_l": 1.1, "hand_r": 1.1, "lowerarm_r": 1.08, "lowerarm_l": 1.08}
    B = Bones(SRC, st)
    o = Body(B, (-1.12, -.02, -.30), (1.12, 1.86, .34), .0045)
    J = B.J
    limbs(o, .90, .95, .95); trunk(o, .95, .85); claws(o, 1.05); skull(o, 1.12, .058, fangs=.8, tilt=.018); hair(o, 24, .24, 1.12, 5)
    o.carve("haut", ell(J["spine_02"] + A(.085, .05, .10), (.075, .13, .075)), k=.015)
    o.add("glut", ell(J["spine_02"] + A(.05, .06, .03), (.05, .09, .03)), "spine_02")
    for i in range(5):
        y = J["spine_03"][1] + .06 - i * .042
        w = (.14, .152, .152, .145, .13)[i]
        out = (0, .02, 0, .035, .01)[i]
        o.add("knochen", tube([A(w * .9, y + .02, -.06), A(w * 1.02, y, .03), A(w * .75, y - .02, .105 + out), A(.03 + out, y - .025, .125 + out)],
                              [.009, .011, .0105, .004 if out else .008], 12), "spine_03" if i < 3 else "spine_02", k=.004)
    o.roughen("haut", fleshy)
    hole = lambda p, y: fbm(p * A(1, .55, 1) + 3, 8, 3) * .16 + .035
    o.wrap("stoff", "haut", lambda p: .011 + .006 * np.sin(p[:, 1] * 60 + 9 * noise(p, 5)) * noise(p, 9),                 # Hemd
           lambda p: np.minimum.reduce([p[:, 1] - 1.0 + .12 * noise(p, 14), 1.47 - p[:, 1], .40 - np.abs(p[:, 0]) + .14 * noise(p, 13) - .06,
                                        hole(p, 0), np.linalg.norm(p - (J["spine_02"] + A(.09, .05, .13)), axis=1) - .15 + .05 * noise(p, 20)]))
    o.wrap("stoff", "haut", lambda p: .012 + .006 * np.sin(p[:, 1] * 45 + 11 * noise(p, 5)) * noise(p, 9),                # Hose
           lambda p: np.minimum.reduce([p[:, 1] - .24 - .22 * noise(p, 13), 1.02 - p[:, 1], .4 - np.abs(p[:, 0]), hole(p + 7, 0) + .03]))
    for i, (x, l) in enumerate(((.10, .34), (-.09, .42), (-.02, .26))):
        o.add("stoff", cape(1.03, 1.03 - l, .07, .055, [(0, .125), (2, .072)], .03, 3, .012, .16, .006, i * 7., x, 1), "pelvis")
    o.add("stoff", cape(1.03, .60, .15, .13, [(0, -.155), (2, -.095)], .03, 5, .014, .22, .006, 5, 0, -1), "pelvis")
    o.wrap("leder", "haut", .024, lambda p: .022 - np.abs(p[:, 1] - 1.025 + p[:, 0] * .10))
    n = J["neck_01"]                                                                                                     # Strick, Ende hängt vorn herab
    for q in (0, 1):
        o.add("seil", tube([n + A(np.sin(a) * .066, .028 + q * .022 + .01 * np.cos(a), .012 + np.cos(a) * .070) for a in np.linspace(0, 2 * np.pi, 9)], [.0125] * 3, 22), "neck_01",
              bump=lambda p: .004 * np.sin((p[:, 0] + p[:, 1] * 2 + p[:, 2]) * 260))
    o.add("seil", tube([n + A(.01, .03, .08), n + A(.02, -.06, .125), n + A(.01, -.20, .145), n + A(.03, -.30, .14)], [.0125, .012, .012, .016], 14), "spine_03",
          bump=lambda p: .004 * np.sin((p[:, 0] + p[:, 1] * 2) * 260))
    return o.part_legs().mesh(), B, st, painter(
        A(.44, .43, .38), char=lambda p: smooth(.24, .02, p[:, 1]) * .7 + smooth(.62, .85, np.abs(p[:, 0])) * .75, cloth=A(.20, .165, .13), torn=.42,
        blood=lambda p: np.maximum.reduce([ball(p, J["Head"] + A(0, -.05, .10), .17), ball(p, J["spine_02"] + A(.09, .0, .12), .19), smooth(.80, .95, np.abs(p[:, 0])),
                                           ball(p, J["pelvis"] + A(.05, 0, .1), .16) * .8, ball(p, J["spine_03"] + A(-.05, .02, -.12), .13)]),
        wounds=[(J["spine_02"] + A(.09, .05, .08), .16), (J["lowerarm_l"] + A(.08, .02, 0), .10), (J["Head"] + A(.07, .06, .06), .07)]), 7500, cloth_weights(1.0)


def plate(o, y0, y1, xmax, lames, t=.022, bone=None, off=0.):
    """Harnisch aus überlappenden Schienen über der Haut."""
    def th(p):
        k = ((p[:, 1] + off - .10 * p[:, 2]) * lames) % 1
        return t + .010 * (1 - k) - .012 * smooth(.10, .0, k) + fbm(p, 16, 2) * .0022
    o.wrap("eisen", "haut", th, lambda p: np.minimum.reduce([p[:, 1] - y0, y1 - p[:, 1], xmax - np.abs(p[:, 0])]), bone)


def pauldron(o, s=1.0, n=3, spike=0., m=True, lift=.0):
    """Schulterplatte aus n Schienen, wahlweise mit Dornen."""
    sh = o.b.J["upperarm_l"]
    for i in range(n):
        c = sh + A(.012 + i * .042, .024 + lift - i * .020, .0) * s
        R = rot(0, 0, -14 - 15 * i)
        r = A(.105 - i * .006, .088 - i * .005, .115 - i * .008) * s
        nrm = R @ A(0, -1, 0)
        o.add("eisen", cut(ell(c, r, R), (c + A(0, -.008, 0) * s, nrm)), "upperarm_l", m=m, bump=lambda p: fbm(p, 18, 2) * .002)
        o.add("eisen", tube([c + R @ (A(np.sin(a) * r[0], -.006, np.cos(a) * r[2])) for a in np.linspace(-.35, np.pi + .35, 11)], [.0085 * s] * 3, 20), "upperarm_l", m=m)
    if spike:
        for x, z, l in ((.0, .0, 1.), (-.035, .062, .72), (-.035, -.062, .72), (.055, .03, .6), (.055, -.03, .6)):
            a = sh + A(x, .085 + lift - abs(z) * .3 - max(x, 0) * .5, z) * s
            o.add("eisen", tube([a, a + A(.03 + x, .55, z * 1.5) * spike * l * .5, a + A(.10 + x * 2, 1., z * 3) * spike * l], [.024 * s, .015 * s, .001], 9), "upperarm_l", k=.006, m=m)


def chain(o, pts, bone, n, mat="eisen", r=.016):
    """Kette aus n Gliedern entlang einer Kurve."""
    c = spline(pts, n + 1)
    for i in range(n):
        a, d = (c[i] + c[i + 1]) / 2, unit(c[i + 1] - c[i])
        s = unit(np.cross(d, A(.3, .2, 1) if i % 2 else A(1, .3, -.3)))
        l = np.linalg.norm(c[i + 1] - c[i]) * .68
        o.add(mat, tube([a + d * l * np.cos(t) + s * r * np.sin(t) for t in np.linspace(0, 2 * np.pi, 9)], [r * .36] * 3, 14), bone)


def helm(o, s=1.0, horns=None, slit=.012):
    """Topfhelm: vorn spitz zulaufend, Sehschlitz glüht, Atemlöcher."""
    h = o.b.J["Head"] + A(0, .075, .012) * s
    e = lambda c, r, R=np.eye(3): ell(h + A(*c) * s, A(*r) * s, R)
    o.add("eisen", cut(e((0, .015, 0), (.092, .125, .112)), (h + A(0, -.085, 0) * s, (0, -1, .25))), "Head", k=.01)
    o.add("eisen", cut(e((0, -.045, .035), (.074, .12, .098)), (h + A(0, -.125, 0) * s, (0, -1, .1))), "Head", k=.02)
    o.add("eisen", slab([(-.125, -.13), (.13, -.01), (.115, .06), (.02, .150), (-.06, .152), (-.125, .10), (-.10, .02)], h + A(0, 0, .0) * s, (0, 0, 1), (0, 1, 0), .008 * s), "Head", k=.012)
    o.carve("eisen", box(h + A(.045, .018, .10) * s, A(.040, slit * .55, .06) * s, rot(0, 0, 10)), m=True)
    for i in range(3):
        for j in range(2):
            o.carve("eisen", cap(h + A(.026 + j * .020, -.045 - i * .022, .02) * s, h + A(.030 + j * .034, -.045 - i * .022, .17) * s, .0058 * s), m=True)
    o.add("glut", e((0, .015, .032), (.062, .035, .045)), "Head")
    for r in (horns or []):
        o.add("geweih", tube([h + A(*q) * s for q in r], [.030 * s, .026 * s, .017 * s, .001], 14), "Head", k=.006, m=True,
              bump=lambda p: .0025 * np.sin(np.linalg.norm(p - h, axis=1) * 330))


def shield():
    """Schildträger: gefallener Wächter in schwarzem Eisen, Dornenschultern, Turmschild aus Eisen mit aufgespießtem Schädel, Streitkolben."""
    st = {}
    B = Bones(SRC, st)
    o = Body(B, (-1.05, -.02, -.62), (1.20, 1.95, .74), .0055)
    J = B.J
    limbs(o, 1.10, 1.05, 1.02); trunk(o, 1.12, 1.0, 1.05)
    o.roughen("haut", fleshy)
    o.wrap("leder", "haut", .012, lambda p: np.where(np.abs(p[:, 0]) > .24, .75 - np.abs(p[:, 0]), 1.5 - p[:, 1]))
    plate(o, 1.06, 1.46, .215, 9.5, .026)
    o.add("eisen", slab([(-.13, .0), (.13, .0), (.10, -.16), (0, -.24), (-.10, -.16)], J["spine_03"] + A(0, .09, .165), (1, 0, 0), (0, 1, .12), .012), "spine_03", k=.02)
    for i in range(3):                                                                                                    # Schoß aus Schienen
        o.add("eisen", hollow(cut(ell((0, 1.03 - i * .045, -.01), (.172 + i * .012, .10, .142 + i * .012)), ((0, 1.02 - i * .045, 0), (0, -1, 0)), ((0, 1.075 - i * .045, 0), (0, 1, 0))), .007), "pelvis")
    kn, an, wr, el = J["calf_l"], J["foot_l"], J["hand_l"], J["lowerarm_l"]
    o.wrap("eisen", "haut", lambda p: .020 + .010 * smooth(.06, 0, np.abs(p[:, 1] - .42)), lambda p: np.minimum(.44 - p[:, 1], p[:, 2] + .05 - (p[:, 1] < .1) * .05))
    o.add("eisen", ell(kn + A(0, .01, .045), (.058, .068, .045)), "calf_l", k=.01, m=True)
    o.add("eisen", tube([kn + A(0, .01, .07), kn + A(0, .03, .13)], [.022, .001], 5), "calf_l", k=.01, m=True)
    o.wrap("eisen", "haut", lambda p: .018 + .012 * smooth(.05, 0, np.abs(np.abs(p[:, 0]) - .52)), lambda p: np.minimum(np.abs(p[:, 0]) - .50, .745 - np.abs(p[:, 0])))
    o.add("eisen", ell(el + A(0, 0, -.045), (.05, .05, .035)), "lowerarm_l", k=.01, m=True)
    fist(o, True, "eisen", 1.12)
    pauldron(o, 1.12, 3, .15)
    helm(o, 1.14, [[(.055, .10, -.01), (.13, .13, -.02), (.17, .20, .0), (.145, .29, .035)]])
    o.add("stoff", cape(1.0, .42, .105, .13, [(0, .19), (.8, .185), (1.1, .15)], .03, 4, .014, .22, .006, 2, 0, 1))
    o.add("stoff", cape(1.0, .38, .15, .18, [(0, -.19), (.8, -.185), (1.1, -.13)], .04, 5, .016, .24, .006, 6, 0, -1))
    o.add("umhang", cape(1.45, .62, .17, .25, [(.5, -.24), (1.2, -.205), (1.5, -.13)], .06, 6, .02, .3, .007, 1, 0, -1))
    chain(o, [A(-.17, 1.02, .10), A(-.05, .95, .19), A(.09, .96, .185), A(.18, 1.03, .08)], "pelvis", 13)
    # Turmschild: Ebene liegt in der T-Haltung über der linken Hand, lange Seite entlang z (oben = +z)
    c = wr + A(.05, .10, .02)
    P = [(-.24, .54), (-.33, .40), (-.30, .28), (-.33, .05), (-.29, -.22), (-.13, -.45), (0, -.58), (.13, -.45), (.29, -.22), (.33, .05), (.30, .28), (.33, .40), (.24, .54), (.10, .44), (0, .52), (-.10, .44)]
    lo, hi, g = slab([(x, z) for x, z in P], c, (1, 0, 0), (0, 0, 1), .016, 1.)
    bend = lambda f: (lambda p: f(p + ((p[..., 0] - c[0]) ** 2 * 1.1)[..., None] * A(0, 1, 0)))
    o.add("eisen", (lo - A(0, .14, 0), hi + .01, bend(g)), "hand_l", bump=lambda p: fbm(p, 14, 3) * .004)
    on = lambda x, z, y=0.: c + A(x, .018 + y - x * x * 1.1, z)
    for a, b in (((-.31, .26), (.31, .26)), ((-.31, -.08), (.31, -.08)), ((0, .50), (0, -.54))):
        o.add("eisen", tube([on(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t) for t in np.linspace(0, 1, 7)], [.017] * 3, 14), "hand_l", k=.004)
    for x in (-.25, -.12, .12, .25):
        for z in (.26, -.08):
            o.add("eisen", tube([on(x, z), on(x * 1.05, z + .01, .085)], [.018, .001], 5), "hand_l", k=.004)
    q = on(0, .10, .045)                                                                                                  # Schädel in der Mitte
    o.add("knochen", ell(q + A(0, .0, .03), (.068, .055, .080)), "hand_l", k=.01)
    o.add("knochen", ell(q + A(0, .0, -.045), (.045, .040, .045)), "hand_l", k=.015)
    o.carve("knochen", ell(q + A(.027, .042, -.002), (.018, .025, .018)), k=.005, m=False)
    o.carve("knochen", ell(q + A(-.027, .042, -.002), (.018, .025, .018)), k=.005, m=False)
    o.carve("knochen", ell(q + A(0, .04, -.036), (.008, .02, .012)), k=.004)
    for x in np.linspace(-.028, .028, 6):
        o.add("zahn", cap(q + A(x, .022, -.075), q + A(x, .024, -.105), .006, .003), "hand_l")
    o.add("eisen", tube([q + A(.01, -.02, .05), q + A(.02, .10, .07)], [.013, .001], 5), "hand_l")
    # Streitkolben in der rechten Hand
    g = J["hand_r"] + GRIP * A(-1, 1, 1)
    o.add("holz", cap(g + A(0, 0, -.16), g + A(0, 0, .40), .015), "hand_r")
    o.add("eisen", ell(g + A(0, 0, -.17), (.024, .024, .024)), "hand_r")
    o.add("eisen", ell(g + A(0, 0, .46), (.056, .056, .070)), "hand_r")
    for z in (.42, .46, .51):
        for t in np.arange(6) * np.pi / 3 + z * 9:
            d = A(np.cos(t), np.sin(t), (z - .46) * 6)
            o.add("eisen", tube([g + A(0, 0, z) + d * .035, g + A(0, 0, z) + d * .125], [.021, .001], 5), "hand_r", k=.005)
    o.add("eisen", tube([g + A(0, 0, .50), g + A(0, 0, .63)], [.026, .001], 5), "hand_r")
    return o.part_legs().mesh(), B, st, painter(
        ROT, cloth=A(.15, .13, .125), cape=A(.17, .035, .03), metal=A(.15, .15, .16),
        blood=lambda p: np.maximum.reduce([ball(p, g + A(0, 0, .48), .17), ball(p, c + A(.05, .02, -.25), .26), ball(p, c + A(-.18, .02, .35), .15), ball(p, (0, 1.2, .2), .11), ball(p, (0, .5, .2), .18)])), 9500, cloth_weights(1.0)


def slinger():
    """Schleuderin: ausgemergelte Hexe, tiefe Kapuze, Knochenmaske mit Schnabel, Glutkorb auf dem Rücken, glühende Hand."""
    st = {"neck_01": 1.15, "Head": 1.25, "lowerarm_l": 1.15, "lowerarm_r": 1.15, "hand_l": 1.1, "hand_r": 1.1}
    B = Bones(SRC, st)
    o = Body(B, (-1.18, -.02, -.52), (1.18, 1.98, .42), .005)
    J = B.J
    limbs(o, .74, .9, .85); trunk(o, .80, .8); claws(o, 1.15)
    o.roughen("haut", fleshy)
    o.wrap("binde", "haut", lambda p: .006 + .005 * (((np.abs(p[:, 0]) + p[:, 2] * .5 + p[:, 1] * .35 + .03 * noise(p, 12)) * 26) % 1),
           lambda p: np.minimum.reduce([np.abs(p[:, 0]) - .36, .80 - np.abs(p[:, 0]) - .05 * noise(p, 25), fbm(p + 4, 9, 3) * .08 + .035]))
    o.add("stoff", skirt(1.12, .06, .100, .30, (0, -.02), .9, 10, .026, .26, .007, 1.3, (18, 11)))                        # Kutte, vorn geschlitzt
    o.wrap("leder", "haut", lambda p: .034 + .004 * np.sin(p[:, 1] * 240), lambda p: .040 - np.abs(p[:, 1] - 1.085 + p[:, 0] * .08))
    o.add("stoff", skirt(1.06, .46, .125, .25, (0, -.02), .9, 8, .022, .26, .007, 4.1))
    o.wrap("stoff", "haut", lambda p: .014 + .008 * np.sin(p[:, 1] * 50 + 8 * noise(p, 5)) * noise(p, 7), lambda p: np.minimum.reduce([p[:, 1] - 1.0, 1.50 - p[:, 1], .34 + .06 * noise(p, 14) - np.abs(p[:, 0])]))
    o.add("umhang", skirt(1.545, 1.10, .085, .30, (0, -.02), .78, 9, .022, .20, .008, 2.2), "spine_03")                     # Schulterkragen
    h = J["Head"] + A(0, .085, .012)
    o.add("umhang", ell(h + A(0, .015, -.035), (.112, .135, .135)), "Head", k=.03)
    o.add("umhang", tube([h + A(0, .11, -.05), h + A(0, .13, -.13), h + A(.01, .07, -.22)], [.085, .055, .004], 10), "Head", k=.04)
    o.add("umhang", ell(h + A(0, -.09, -.03), (.10, .09, .10)), "neck_01", k=.03)
    o.carve("umhang", ell(h + A(0, -.015, .095), (.082, .108, .12)), k=.015)
    o.add("umhang", tube([h + A(np.sin(a) * .088, .0 + np.cos(a) * .118, .075 - .02 * np.cos(a)) for a in np.linspace(-2.5, 2.5, 11)], [.009] * 3, 22), "Head", k=.02)
    o.add("knochen", ell(h + A(0, .0, .03), (.060, .080, .060)), "Head", k=.01)                                            # Maske
    o.add("knochen", tube([h + A(0, .005, .07), h + A(0, -.02, .15), h + A(0, -.075, .215)], [.036, .024, .002], 10), "Head", k=.02)
    o.carve("knochen", ell(h + A(.029, .018, .088), (.019, .014, .030), rot(0, 0, 18)), k=.005, m=True)
    o.add("glut", ell(h + A(.029, .017, .066), (.016, .013, .012)), "Head", m=True)
    for i, (x, l) in enumerate(((.075, .20), (.045, .28), (.015, .33))):                                                  # Knochenkrone
        for sd in (1, -1):
            a = h + A(sd * x, .115 - x * .5, -.01)
            o.add("knochen", tube([a, a + A(sd * x * .8, l * .5, -.01), a + A(sd * x * .9, l * .8, .03)], [.013, .010, .001], 8), "Head", k=.004)
    c = J["spine_03"] + A(0, .02, -.26)                                                                                   # Glutkorb
    for y, r in ((-.17, .075), (.0, .115), (.13, .105)):
        o.add("eisen", tube([c + A(np.sin(a) * r, y, np.cos(a) * r) for a in np.linspace(0, 2 * np.pi, 13)], [.0105] * 3, 24), "spine_03")
    for a in np.arange(8) * np.pi / 4:
        q = lambda r, y: c + A(np.sin(a) * r, y, np.cos(a) * r)
        o.add("eisen", tube([q(.02, -.21), q(.075, -.17), q(.118, .0), q(.105, .13), q(.135, .20)], [.009, .009, .009, .009, .001], 14), "spine_03")
    r = np.random.default_rng(3)
    for i in range(26):
        p = c + A(r.uniform(-.06, .06), r.uniform(-.14, .10), r.uniform(-.06, .06))
        o.add("glut" if i % 2 else "kohle", ell(p, A(1, .8, 1) * r.uniform(.026, .042), rot(*r.uniform(0, 90, 3))), "spine_03")
    for sd in (1, -1):
        o.add("leder", tube([c + A(sd * .08, .08, .10), J["clavicle_l"] * A(sd * 5.5, 1, 1) + A(0, .055, .0), J["spine_03"] + A(sd * .085, -.02, .125)], [.012] * 3, 12), "spine_03")
    g = J["hand_r"] + A(-.10, -.055, 0)                                                                                   # Glutklumpen in der Hand
    o.add("glut", ell(g, (.042, .038, .044)), "hand_r", bump=lambda p: fbm(p, 40, 2) * .008)
    for i in range(3):
        x = (-.13, .14, .10)[i]
        o.add("leder", tube([A(x, 1.03, .10), A(x * 1.1, .93, .13)], [.004, .004], 4), "pelvis")
        o.add("knochen", ell((x * 1.1, .90, .135), (.026, .034, .03)), "pelvis")
    return o.part_legs().mesh(), B, st, painter(
        A(.46, .41, .37), char=lambda p: smooth(-.62, -.88, p[:, 0]) + smooth(.75, .95, p[:, 0]) * .7, cloth=A(.125, .11, .115), cape=A(.15, .05, .04), torn=.3,
        blood=lambda p: np.maximum.reduce([ball(p, h + A(0, -.05, .17), .09), ball(p, (0, .3, .2), .20), smooth(.85, 1.0, p[:, 0])])), 8500, cloth_weights(1.05)


HANG = [A(-.455, 1.76, .47), A(-.46, 1.62, -.47)]      # hier hängt die Ramme am Gerüst (vorn, hinten): auch in breaker.gd


def rig(B):
    """Traggerüst des Brechers, zusammengeschustert: Joch quer über den Buckel, rechts ein Ausleger für die Ramme, hinten gekreuzte
    Pfähle, links ein Gegengewicht aus Stein, Eisen und Schädeln. Alles mit Seil verzurrt."""
    o = Body(B, (-.98, .70, -.86), (1.0, 2.12, .86), .0055)
    bark = lambda p: .012 * (noise(p * 1., 34) - .5) + .006 * fbm(p, 22, 2)
    S = "spine_03"
    def beam(pts, r0, r1=None, mat="holz"):
        o.add(mat, tube(pts, [r0, (r0 + (r1 or r0)) / 2 * 1.05, r1 or r0], 12), S, bump=bark)
    def lash(c, d, r, n=4):                                                                                                # Seilwicklung um einen Balken
        c, d = A(*c), unit(A(*d))
        u = unit(np.cross(d, A(.2, .9, .3))); w = np.cross(d, u)
        for i in range(n):
            q = c + d * (i - (n - 1) / 2) * .016
            o.add("seil", tube([q + (u * np.cos(t) + w * np.sin(t)) * r + d * .008 * np.sin(t) for t in np.linspace(0, 2 * np.pi, 9)], [.009] * 3, 16), S)
        for sd in (-1, 1):
            o.add("seil", tube([c + u * r, c + u * (r + .03) + w * .02 * sd, c + u * (r + .02) + w * .05 * sd - A(0, .09, 0)], [.009, .008, .003], 7), S)
    def skull_at(q, s=1.0):
        o.add("knochen", ell(q + A(0, .01, -.005) * s, A(.055, .058, .066) * s), S, k=.01)
        o.add("knochen", ell(q + A(0, -.042, .032) * s, A(.034, .036, .032) * s), S, k=.012)
        for sd in (1, -1):
            o.carve("knochen", ell(q + A(sd * .021, -.006, .058) * s, A(.0155, .0145, .024) * s), k=.004)
        o.carve("knochen", ell(q + A(0, -.03, .068) * s, A(.007, .011, .016) * s), k=.003)
    beam([(-.80, 1.63, -.12), (-.1, 1.71, -.17), (.84, 1.70, -.07)], .052, .042)                                            # Joch
    beam([(-.66, 1.70, -.03), (.0, 1.66, -.09), (.52, 1.78, -.13)], .030, .022)
    beam([(-.44, 1.55, -.78), (-.47, 1.70, -.05), (-.45, 1.86, .76)], .046, .038)                                           # Ausleger
    beam([(-.52, 1.68, -.55), (-.42, 1.76, .10), (-.49, 1.83, .55)], .028, .020)
    beam([(.17, .98, -.25), (-.06, 1.46, -.33), (-.33, 2.04, -.30)], .036, .014)                                            # gekreuzte Pfähle im Rücken
    beam([(-.19, .98, -.25), (.08, 1.46, -.36), (.27, 2.08, -.38)], .034, .010)
    beam([(-.17, 1.06, -.27), (-.34, 1.36, -.46), (-.46, 1.64, -.62)], .026, .024)                                          # Streben
    beam([(-.12, 1.70, -.10), (-.32, 1.80, .24), (-.45, 1.84, .60)], .026, .022)
    beam([(.30, 1.66, -.12), (.50, 1.52, -.10), (.70, 1.66, -.08)], .020, .020)
    o.add("eisen", tube([(-.47, 1.98, .02), (-.50, 1.76, .10), (-.40, 1.52, .03)], [.012, .016, .001], 9), S)                 # krumme Eisen, durchgeschlagen
    for q in ((.12, 1.71, -.16), (-.28, 1.69, -.15), (-.45, 1.82, .42), (-.46, 1.60, -.40)):
        o.add("eisen", tube([A(*q) + A(-.02, -.09, .03), A(*q), A(*q) + A(.03, .13, -.02)], [.001, .013, .017], 7), S)
    for c, d, r in (((-.46, 1.665, -.13), (0, .2, 1), .064), ((-.46, 1.665, -.13), (1, .1, 0), .062), ((-.12, 1.69, -.17), (1, .1, 0), .064), ((.14, 1.71, -.18), (1, 0, 0), .062),
                    ((-.05, 1.47, -.335), (-.3, 1, 0), .052), (HANG[0], (0, .2, 1), .056), (HANG[1], (0, .2, 1), .058), ((.70, 1.70, -.08), (1, 0, 0), .054), ((-.45, 1.62, -.60), (0, .2, 1), .056)):
        lash(c, d, r)
    for c in HANG:                                                                                                         # Eisenbügel, an denen die Ketten hängen
        o.add("eisen", tube([c + A(np.sin(t) * .062, np.cos(t) * .062 - .008, 0) for t in np.linspace(0, 2 * np.pi, 11)], [.0135] * 3, 18), S)
    chain(o, [A(.72, 1.66, -.08), A(.73, 1.45, -.08), A(.71, 1.24, -.08)], S, 11, r=.021)                                    # Gegengewicht
    o.add("stein", box((.71, 1.07, -.08), (.115, .135, .105), rot(6, 20, 8), .02), S, bump=lambda p: fbm(p, 14, 3) * .014 - .02 * smooth(.10, .02, cells(p.reshape(-1, 3), 9).reshape(p.shape[:-1])))
    for a in ((1, 0), (0, 1)):
        o.add("eisen", tube([A(.71, 1.07, -.08) + (A(np.cos(t), 0, 0) * a[0] + A(0, 0, np.cos(t)) * a[1]) * .150 + A(0, np.sin(t) * .165, 0) for t in np.linspace(0, 2 * np.pi, 13)], [.013] * 3, 22), S)
    o.add("eisen", ell((.84, 1.0, .03), (.062, .062, .062)), S); chain(o, [A(.80, 1.70, -.07), A(.86, 1.40, .02), A(.84, 1.06, .03)], S, 15, r=.015)
    skull_at(A(.62, .93, .07)); o.add("seil", tube([(.66, 1.70, -.06), (.66, 1.3, .08), (.62, .99, .06)], [.008] * 3, 10), S)
    skull_at(A(-.45, 1.55, .72), .95); o.add("seil", tube([(-.45, 1.85, .72), (-.45, 1.61, .71)], [.008] * 2, 5), S)          # Schädel am Ausleger, auf den Pfählen
    skull_at(A(-.31, 1.97, -.295), 1.05); skull_at(A(.245, 1.99, -.375), 1.0)
    for x, l, w in ((.36, .38, .06), (-.62, .30, .05), (.02, .26, .06)):                                                     # Lumpen
        o.add("stoff", cape(1.70, 1.70 - l, w, w * .8, [(0, -.17), (3, -.13)], .02, 3, .014, .16, .007, x * 9, x, -1), S)
    return o.mesh()


def breaker():
    """Brecher: aufgedunsener Koloss, zugenähter Bauch platzt auf, Eisenmaske ohne Augen, Blutschürze. Auf Buckel und Gurten
    ein Gerüst (rig), an dem die Ramme hängt."""
    st = {"clavicle_l": 1.0, "upperarm_l": 1.42, "upperarm_r": 1.42, "thigh_l": 1.25, "thigh_r": 1.25, "neck_01": .92, "Head": .7}
    B = Bones(SRC, st)
    o = Body(B, (-1.16, -.02, -.42), (1.16, 1.92, .52), .0055)
    J = B.J
    limbs(o, 1.62, 1.12, 1.02); trunk(o, 1.42, 1.25, 1.12); fist(o, True, "haut", 1.45)
    o.add("haut", ell(J["spine_01"] + A(0, .02, .10), (.235, .225, .205)), k=.05)                                          # Wanst
    o.add("haut", ell(J["spine_01"] + A(0, -.10, .12), (.215, .12, .17)), k=.05)
    o.add("haut", ell(J["spine_03"] + A(0, .06, -.09), (.24, .15, .13)), k=.06)                                            # Buckel
    be = J["spine_01"] + A(.03, .02, .30)
    o.carve("haut", ell(be, (.028, .15, .06), rot(0, 0, 12)), k=.015)                                                      # aufgeplatzte Naht
    o.add("glut", ell(be + A(0, 0, -.045), (.035, .14, .035), rot(0, 0, 12)), "spine_01")
    o.roughen("haut", lambda p: fleshy(p) * 1.4 + smooth(.45, .7, noise(p, 24)) * .006)
    for i, t in enumerate(np.linspace(-.13, .13, 7)):
        c = be + A(-t * .2, t, -.010 - t * t * 1.2)
        o.add("eisen", tube([c + A(-.06, .012, -.02), c + A(-.02, -.004, .012), c + A(.03, .004, .010), c + A(.065, -.012, -.025)], [.0065] * 3, 8), "spine_01")
    h = J["Head"] + A(0, .075, .015)
    o.add("haut", ell(h + A(0, .0, -.02), (.085, .105, .095)), "Head", k=.04)
    o.add("eisen", cut(ell(h + A(0, .01, .0), (.098, .122, .112)), (h + A(0, 0, -.015), (0, 0, -1))), "Head")               # Eisenmaske, festgenietet
    o.add("eisen", cut(ell(h + A(0, -.055, .055), (.066, .075, .062)), (h + A(0, -.13, 0), (0, -1, 0))), "Head", k=.015)
    for i in range(4):
        o.carve("eisen", box(h + A(-.030 + i * .020, -.068, .11), (.0048, .030, .03)))
    o.add("glut", ell(h + A(0, -.065, .062), (.045, .035, .025)), "Head")
    o.carve("eisen", box(h + A(-.036, .03, .10), (.026, .006, .04), rot(0, 0, -8)))
    o.add("glut", ell(h + A(-.036, .03, .072), (.03, .012, .015)), "Head")
    for t in np.linspace(-1.2, 1.2, 7):
        o.add("eisen", ell(h + A(np.sin(t) * .095, .055 * np.cos(t * 1.2) + .055, np.cos(t) * .088), (.011, .011, .011)), "Head")
    o.add("eisen", tube([h + A(0, .125, .01), h + A(0, .15, -.03), h + A(0, .19, -.03)], [.03, .018, .001], 6), "Head", k=.01)
    for n, w in (((.80, .60, 0), .034), ((-.80, .60, 0), .034)):                                                            # Gurte über Kreuz halten das Gerüst
        n = unit(A(*n))
        o.wrap("leder", "haut", lambda p, n=n: .017 + .005 * smooth(.012, .0, np.abs(np.abs((p - J["spine_02"] - A(0, .06, 0)) @ n) - .026)),
               lambda p, n=n: np.minimum.reduce([w - np.abs((p - J["spine_02"] - A(0, .06, 0)) @ n), .30 - np.abs(p[:, 0]), p[:, 1] - 1.0, 1.60 - p[:, 1]]))
    pauldron(o, 1.5, 4, .13, m=False, lift=.02)
    el, wr = J["lowerarm_l"], J["hand_l"]
    o.wrap("leder", "haut", lambda p: .016 + .006 * np.sin(np.abs(p[:, 0]) * 160), lambda p: np.minimum(np.abs(p[:, 0]) - wr[0] + .20, wr[0] - .01 - np.abs(p[:, 0])))
    for i in range(3):
        for a in np.arange(5) * 1.256:
            d = A(0, np.cos(a), np.sin(a))
            c = wr + A(-.16 + i * .055, 0, 0) + d * .05
            o.add("eisen", tube([c, c + d * .075], [.013, .001], 5), "lowerarm_l", k=.003, m=True)
    o.wrap("leder", "haut", lambda p: .016 + .004 * np.sin(p[:, 1] * 70), lambda p: np.minimum(.075 - np.abs(p[:, 1] - 1.0 + p[:, 2] * .12), .34 - np.abs(p[:, 0])))
    o.add("leder", cape(1.0, .38, .19, .17, [(0, .24), (.7, .27), (.95, .30), (1.1, .30)], .10, 4, .016, .20, .009, 3, 0, 1), "pelvis")
    o.add("stoff", cape(1.02, .42, .22, .2, [(0, -.24), (.8, -.20), (1.1, -.135)], .08, 5, .018, .22, .008, 8, 0, -1))
    chain(o, [A(-.30, 1.30, .10), A(-.12, 1.20, .29), A(.10, 1.26, .27), A(.22, 1.45, .14)], "spine_02", 18, r=.021)
    boots(o, "leder", .36)
    return join([o.part_legs().mesh(), rig(B)]), B, st, painter(
        A(.50, .42, .36), char=lambda p: smooth(.70, .95, np.abs(p[:, 0])) * .5, veins=.9, torn=.24, cloth=A(.16, .13, .11),
        blood=lambda p: np.maximum.reduce([ball(p, be + A(0, -.05, 0), .17), ball(p, (0, .72, .30), .26), ball(p, h + A(0, -.12, .1), .11), smooth(.86, 1.0, np.abs(p[:, 0])), ball(p, J["spine_03"] + A(0, .15, -.12), .14), ball(p, (.70, 1.0, -.08), .16), ball(p, (-.46, 1.8, .6), .22) * .9, ball(p, (-.31, 1.95, -.3), .14), ball(p, (.25, 1.95, -.37), .13), ball(p, (-.1, 1.7, -.17), .2) * .8]),
        wounds=[(be, .11), (J["upperarm_r"] + A(-.05, .05, .05), .12), (J["spine_03"] + A(.04, .16, -.14), .16)]), 13000, cloth_weights(1.0)


def ram():
    """Ramme des Brechers: Eichenstamm mit Eisenbändern, vorn ein gegossener Schädel mit Hörnern. Liegt entlang z."""
    B = Bones(SRC, {})
    o = Body(B, (-.52, -.50, -.95), (.52, .56, 2.42), .0085)
    bark = lambda p: .022 * (noise(p * A(1, 1, .12), 26) - .5) + .012 * fbm(p, 9, 2)
    o.add("holz", cap((0, 0, -.72), (0, 0, 1.75), .20, .215), "root", bump=bark)
    o.carve("holz", box((0, 0, -.98), (.5, .5, .16)))
    for i, (x, y, z) in enumerate(((.16, .14, .1), (-.18, .06, .9), (.05, -.2, .5))):
        d = unit(A(x, y, 0))
        o.add("holz", tube([d * .15 + A(0, 0, z), d * .30 + A(0, 0, z + .05)], [.055, .04], 5), "root", k=.03, bump=bark)
    for z in (-.55, -.1, .62, 1.25, 1.62):
        o.add("eisen", (A(-.27, -.27, z - .05), A(.27, .27, z + .05), lambda p, z=z: np.maximum(np.abs(np.hypot(p[..., 0], p[..., 1]) - .232) - .014, np.abs(p[..., 2] - z) - .042)), "root")
        for a in np.arange(8) * np.pi / 4:
            d = A(np.cos(a), np.sin(a), 0)
            l = .15 if z > 1 else .03
            o.add("eisen", tube([d * .235 + A(0, 0, z), d * (.245 + l) + A(0, 0, z + l * .7)], [.026, .002 if l > .1 else .02], 5), "root", k=.004)
    o.add("eisen", tube([(0, .19, .30), (0, .31, .33), (0, .335, .47), (0, .31, .61), (0, .19, .64)], [.021] * 3, 18), "root", k=.006)   # Griff
    o.add("leder", cap((0, .333, .39), (0, .333, .55), .031), "root")
    for z in (-.1, 1.25):                                                                                                    # Ösen für die Ketten
        for sd in (1, -1):
            o.add("eisen", tube([A(sd * .235, .06, z) + A(np.sin(t) * .045 * sd, np.cos(t) * .05, 0) for t in np.linspace(0, 2 * np.pi, 9)], [.013] * 3, 14), "root")
    c = A(0, .03, 1.92)
    o.add("eisen", ell(c, (.27, .27, .26)), "root", k=.03)
    o.add("eisen", ell(c + A(0, -.13, .17), (.17, .17, .17)), "root", k=.05)
    o.add("eisen", ell(c + A(.15, -.05, .15), (.07, .055, .12)), "root", k=.03, m=True)
    o.add("eisen", tube([c + A(0, .06, .27), c + A(.11, .11, .23), c + A(.22, .08, .10)], [.04, .05, .03], 8), "root", k=.02, m=True)
    o.carve("eisen", ell(c + A(.095, .0, .27), (.062, .052, .11), rot(0, 0, 14)), k=.02, m=True)
    o.carve("eisen", ell(c + A(0, -.09, .33), (.03, .05, .07)), k=.015)
    o.carve("eisen", ell(c + A(0, -.25, .25), (.12, .055, .14)), k=.02)
    o.add("glut", ell(c + A(.095, .0, .18), (.045, .038, .04)), "root", m=True)
    o.add("glut", ell(c + A(0, -.23, .13), (.09, .06, .08)), "root")
    for i in range(4):
        x = .02 + i * .032
        for sd in (1, -1):
            o.add("zahn", cap(c + A(sd * x, -.20, .30 - i * i * .012), c + A(sd * x, -.29 - (i == 2) * .03, .31 - i * i * .012), .018, .002), "root")
    o.add("eisen", tube([c + A(.20, .13, .0), c + A(.36, .22, .08), c + A(.42, .24, .26), c + A(.33, .20, .42)], [.075, .06, .038, .002], 14), "root", k=.02, m=True)
    o.roughen("eisen", lambda p: fbm(p, 12, 3) * .005)
    return o.mesh(), B, {}, painter(cloth=CLOTH, blood=lambda p: np.maximum.reduce([smooth(1.75, 2.15, p[:, 2]) * .9, ball(p, (0, .2, 1.5), .3) * .8])), 4500, "starr"


def link_chain():
    """Kette der Ramme: 1 m, hängt vom Ursprung nach unten."""
    B = Bones(SRC, {})
    o = Body(B, (-.06, -1.06, -.06), (.06, .06, .06), .004)
    chain(o, [A(0, 0, 0), A(.004, -.5, 0), A(0, -1, 0)], "root", 13, r=.030)
    return o.mesh(), B, {}, painter(), 1300, "starr"


def boss():
    """Der verwandelte Hauptmann: schwarze Prunkrüstung, gesprengt von innerer Glut, Hornkrone, zerrissener Umhang, gezacktes Großschwert."""
    st = {"upperarm_l": 1.14, "upperarm_r": 1.14, "neck_01": 1.0, "Head": .95}
    B = Bones(SRC, st)
    o = Body(B, (-1.10, -.02, -.52), (1.10, 2.16, 1.46), .0062)
    J = B.J
    limbs(o, 1.22, 1.10, 1.04); trunk(o, 1.28, .92, 1.16)
    o.roughen("haut", fleshy)
    sp = J["spine_03"]
    o.wrap("leder", "haut", .010, lambda p: np.where(np.abs(p[:, 0]) > .26, .82 - np.abs(p[:, 0]), 1.5 - p[:, 1]))
    plate(o, 1.07, 1.47, .24, 8.0, .030)
    o.add("eisen", ell(sp + A(.088, .025, .085), (.105, .092, .075), rot(0, 22)), "spine_03", k=.02, m=True)                 # Brustplatten
    o.add("eisen", tube([sp + A(0, .13, .11), sp + A(0, .0, .19), sp + A(0, -.17, .165)], [.018, .026, .012], 9), "spine_03", k=.02)
    cr = [[(-.02, .10, .20), (-.055, .03, .22), (-.02, -.04, .22), (-.06, -.12, .20), (-.03, -.20, .18)], [(-.055, .03, .22), (-.12, .05, .19), (-.17, .0, .14)],
          [(-.02, -.04, .22), (.05, -.06, .21), (.10, -.12, .17)], [(-.06, -.12, .20), (-.13, -.15, .15)]]                    # Panzer von innen gesprengt
    for c in cr:
        o.carve("eisen", tube([sp + A(*q) for q in c], [.010, .019, .017, .007], 14), k=.006)
        o.add("glut", tube([sp + A(*q) + A(0, 0, -.034) for q in c], [.018, .026, .024, .014], 14), "spine_03")
    for i in range(4):
        r = .185 + i * .014
        o.add("eisen", hollow(cut(ell((0, 1.04 - i * .05, -.01), (r, .11, r * .84)), ((0, 1.02 - i * .05, 0), (0, -1, 0)), ((0, 1.082 - i * .05, 0), (0, 1, 0))), .008), "pelvis")
    kn, wr, el = J["calf_l"], J["hand_l"], J["lowerarm_l"]
    for x, l, a in ((.155, .30, 16), (-.155, .30, -16)):                                                                   # Beintaschen
        o.add("eisen", slab([(-.085, .05), (.085, .05), (.095, -.12), (.05, -l), (-.02, -l + .05), (-.095, -.14)], (x, .90, .125), (1, 0, -.35 * np.sign(x)), (0, 1, .02), .012), "thigh_l" if x > 0 else "thigh_r")
    o.wrap("eisen", "haut", lambda p: .022 + .012 * smooth(.07, 0, np.abs(p[:, 1] - .44)) + .008 * smooth(.012, 0, np.abs(p[:, 0]) * 0 + np.abs(((p[:, 1] * 9) % 1) - .5) * .06), lambda p: .47 - p[:, 1])
    o.add("eisen", ell(kn + A(0, .02, .05), (.066, .078, .05)), "calf_l", k=.01, m=True)
    o.add("eisen", tube([kn + A(0, .03, .08), kn + A(0, .09, .13), kn + A(0, .17, .14)], [.028, .018, .001], 7), "calf_l", k=.01, m=True)
    o.add("eisen", tube([J["ball_l"] + A(0, .03, .02), J["ball_l"] + A(0, .015, .10), J["ball_l"] + A(0, .03, .15)], [.045, .03, .002], 7), "ball_l", k=.02, m=True)
    o.wrap("eisen", "haut", lambda p: .020 + .014 * smooth(.06, 0, np.abs(np.abs(p[:, 0]) - el[0] - .07)), lambda p: np.minimum(np.abs(p[:, 0]) - el[0] - .035, wr[0] + .005 - np.abs(p[:, 0])))
    o.add("eisen", ell(el + A(0, 0, -.05), (.055, .056, .04)), "lowerarm_l", k=.01, m=True)
    for i in range(3):                                                                                                     # Klingen am Unterarm
        c = el + A(.09 + i * .055, .02, -.045)
        o.add("eisen", tube([c, c + A(-.03, .03, -.06), c + A(-.08, .05, -.12 + i * .02)], [.02, .013, .001], 7), "lowerarm_l", k=.006, m=True)
    fist(o, True, "eisen", 1.2)
    pauldron(o, 1.42, 4, .24, lift=.015)
    helm(o, 1.18, [[(.05, .10, -.02), (.12, .17, -.04), (.17, .29, .0), (.12, .43, .06)], [(.075, .03, -.03), (.15, .02, -.05), (.21, .06, -.02), (.235, .15, .03)]], .017)
    h = J["Head"] + A(0, .16, .03)
    for x, l in ((0, .20), (.035, .13)):
        o.add("eisen", tube([h + A(x, .03, .07 - x), h + A(x * 1.5, .09, .08 - x), h + A(x * 2.0, .10 + l * .7, .05)], [.019, .013, .001], 7), "Head", k=.005, m=True)
    o.add("umhang", cape(1.50, .10, .20, .40, [(0, -.42), (.5, -.36), (1.15, -.245), (1.35, -.215), (1.55, -.12)], .11, 7, .032, .42, .009, 2, 0, -1))
    r = np.random.default_rng(4)
    for i in range(34):                                                                                                    # Fellkragen
        a = r.uniform(-2.4, 2.4)
        q = A(np.sin(a) * .20, 1.49 + .035 * np.abs(np.sin(a)) + r.uniform(-.01, .02), -.04 - np.cos(a) * .125)
        o.add("haar", tube([q, q + A(np.sin(a) * .05, .035, -np.cos(a) * .05), q + A(np.sin(a) * .12, -.02 - r.uniform(0, .05), -np.cos(a) * .12)], [.022, .019, .001], 7), "spine_03", k=.008)
    o.add("stoff", cape(1.0, .30, .09, .12, [(0, .23), (.8, .225), (1.1, .17)], .03, 4, .016, .24, .007, 2, 0, 1))
    o.add("knochen", ell((0, 1.02, .185), (.043, .046, .038)), "pelvis", k=.01)                                             # Gürtelschädel
    o.add("knochen", ell((0, .985, .20), (.028, .026, .025)), "pelvis", k=.01)
    for sd in (1, -1):
        o.carve("knochen", ell((sd * .017, 1.018, .222), (.0115, .011, .016)), k=.003)
    chain(o, [A(.05, 1.01, .19), A(.13, .92, .17), A(.20, .93, .06), A(.21, 1.02, -.03)], "pelvis", 12, r=.02)
    # Großschwert: vom Griff nach vorn (+z), Schneiden links und rechts (y)
    g = J["hand_r"] + GRIP * A(-1, 1, 1)
    o.add("leder", cap(g + A(0, 0, -.22), g + A(0, 0, .10), .019), "hand_r", bump=lambda p: .003 * np.sin(p[:, 2] * 240))
    o.add("eisen", ell(g + A(0, 0, -.25), (.034, .034, .034)), "hand_r")
    for sd in (1, -1):
        o.add("eisen", tube([g + A(0, 0, .11), g + A(.77, .64, 0) * sd * .09 + A(0, 0, .10), g + A(.77, .64, 0) * sd * .17 + A(0, 0, .14), g + A(.77, .64, 0) * sd * .19 + A(0, 0, .21)], [.028, .024, .018, .001], 10), "hand_r", k=.01)
    up = [(.12, .062), (.20, .080), (.27, .060), (.31, .105), (.44, .072), (.50, .070), (.55, .112), (.70, .076), (.76, .074), (.82, .108), (.96, .070), (1.04, .080), (1.24, .0)]
    dn = [(1.05, -.062), (.90, -.078), (.86, -.104), (.72, -.070), (.62, -.074), (.57, -.110), (.45, -.068), (.36, -.072), (.30, -.100), (.20, -.062), (.12, -.060)]
    o.add("eisen", slab(up + dn, g, (0, 0, 1), (.77, .64, 0), .021, .45), "hand_r")
    fu = [g + A(.77, .64, 0) * .012 * np.sin(z * 23) + A(0, 0, z) for z in np.linspace(.18, .98, 9)]
    for sd in (1, -1):
        o.carve("eisen", tube([q + A(.64, -.77, 0) * sd * .026 for q in fu], [.012, .015, .012, .015, .004], 18), k=.003)
    o.add("glut", tube(fu, [.012, .015, .012, .015, .004], 18), "hand_r")
    return o.part_legs().mesh(), B, st, painter(
        ROT * .7, char=lambda p: np.ones(len(p)), cloth=A(.11, .09, .09), cape=A(.19, .028, .024), metal=A(.115, .115, .125),
        blood=lambda p: np.maximum.reduce([smooth(.75, 1.15, p[:, 2]) * .85, ball(p, (0, .45, .22), .2)])), 12000, cloth_weights(1.0)


def colossus():
    """Verlorener: Koloss aus Basaltbrocken, in den Fugen glüht der Kern, Basaltsäulen im Rücken, Gesicht tief zwischen den Schultern."""
    st = {"upperarm_l": 1.45, "upperarm_r": 1.45, "lowerarm_l": 1.12, "lowerarm_r": 1.12, "hand_l": 1.15, "hand_r": 1.15, "thigh_l": 1.3, "thigh_r": 1.3, "neck_01": .8, "Head": .5}
    B = Bones(SRC, st)
    o = Body(B, (-1.32, -.03, -.62), (1.32, 1.98, .42), .006)
    J = B.J
    limbs(o, 1.55, 1.05, 1.05); trunk(o, 1.5, 1.05, 1.15)
    o.add("haut", ell(J["spine_03"] + A(0, .06, -.07), (.29, .17, .16)), k=.06)
    el, wr = J["lowerarm_l"], J["hand_l"]
    o.add("haut", ell((el + wr) / 2 + A(.05, 0, 0), (.17, .10, .11)), k=.04, m=True)                                        # Unterarme wie Keulen
    o.add("haut", ell(wr + A(.10, -.01, 0), (.115, .10, .115)), "hand_l", k=.03, m=True)
    h = J["Head"] + A(0, .09, .05)
    o.add("haut", ell(h, (.085, .10, .09)), "Head", k=.02)
    o.f["glut"], o.w["glut"] = o.f.pop("haut"), o.w.pop("haut")                                                              # der Körper selbst ist der Glutkern
    def crust(p):
        big, small = cells(p, 7.5, 5), cells(p, 19., 9)
        return .030 + .030 * noise(p, 7) + .012 * np.minimum(big, .5) - .11 * smooth(.10, .02, big) * smooth(.22, .45, noise(p + 3, 5)) - .010 * smooth(.10, .0, small)
    o.wrap("stein", "glut", crust, lambda p: np.full(len(p), 1.))
    o.carve("stein", ell(h + A(.036, .018, .115), (.027, .015, .05), rot(0, 0, 16)), k=.006, m=True)
    o.carve("stein", ell(h + A(0, -.055, .115), (.045, .024, .05)), k=.008)
    r = np.random.default_rng(11)
    for i in range(13):                                                                                                      # Basaltsäulen
        x = r.uniform(-.26, .26)
        a = J["spine_03"] + A(x, .06 - abs(x) * .25 + r.uniform(-.16, .06), -.10)
        d = unit(A(x * 1.4, .85 + r.uniform(-.2, .2), -.62))
        u = unit(np.cross(d, A(0, 0, 1))); w = np.cross(d, u)
        l, q = r.uniform(.16, .40) * (1.15 - abs(x)), r.uniform(.036, .056)
        pl = [(a + (u * np.cos(t) + w * np.sin(t)) * q, u * np.cos(t) + w * np.sin(t)) for t in np.arange(6) * np.pi / 3 + r.uniform(0, 1)]
        o.add("stein", cut(cap(a, a + d * (l + .06), q * 1.3), *pl, (a + d * l, unit(d + u * r.uniform(-.4, .4)))), "spine_03")
    for i in range(3):                                                                                                       # Zacken an Schultern, Unterarmen
        for z in (-.05, .05):
            c = el + A(.03 + i * .075, .06, z)
            o.add("stein", tube([c, c + A(-.03, .05, z * .6), c + A(-.085, .10 - i * .012, z * 1.2)], [.040, .026, .003], 6), "lowerarm_l", k=.01, m=True)
        c = J["upperarm_l"] + A(-.02 + i * .05, .10, (i - 1) * .06)
        o.add("stein", tube([c, c + A(.02, .07, (i - 1) * .03), c + A(.06, .16, (i - 1) * .06)], [.050, .032, .003], 6), "upperarm_l", k=.012, m=True)
    o.roughen("stein", lambda p: fbm(p, 15, 3) * .006)
    return o.part_legs().mesh(), B, st, painter(), 8500, None


def eater():
    """Lichtfresser: schwebender Leib aus Rippen und Sehnen, Schlund voller Zahnringe, Beine baumeln wie Haken. Mitte = Ursprung."""
    B = Bones(SRC, {})
    o = Body(B, (-.42, -.85, -.66), (.42, .46, .62), .0045)
    o.add("haut", ell((0, .02, .02), (.17, .19, .24)), k=.03)
    o.add("haut", ell((0, .10, -.10), (.15, .15, .18)), k=.05)
    o.add("haut", tube([A(0, .0, -.12), A(0, -.16, -.26), A(0, -.40, -.30), A(0, -.60, -.20), A(0, -.72, -.02)], [.13, .092, .060, .034, .004], 22), k=.05,
          bump=lambda p: .010 * np.sin(p[:, 1] * 95))
    o.carve("haut", ell((0, -.01, .24), (.115, .125, .22)), k=.03)
    o.add("glut", ell((0, .0, .0), (.10, .11, .07)))
    for q, (z, r, n, l) in enumerate(((.225, .135, 17, .105), (.165, .125, 14, .085), (.10, .105, 11, .06))):
        for a in np.arange(n) / n * 2 * np.pi + q * .3:
            d = A(np.sin(a), np.cos(a) * 1.08, 0)
            ll = l * (1 + .5 * (np.sin(a * 5) > .5))
            o.add("zahn", tube([d * r + A(0, 0, z), d * (r - ll * .35) + A(0, 0, z + .05), d * (r - ll) + A(0, 0, z + .035)], [.013, .010, .001], 7), k=.003)
    for i, (x, y, r) in enumerate(((.10, .15, .022), (.055, .20, .017), (.145, .09, .016), (.02, .225, .012))):                # Augen über dem Schlund
        o.add("haut", ell((x, y, .14), (r * 1.7, r * 1.6, r * 1.6)), k=.012, m=True)
        o.add("glut", ell((x * 1.04, y * 1.03, .14 + r * 1.25), (r, r, r)), m=True)
    for i in range(6):
        z = .06 - i * .062
        o.add("knochen", tube([A(0, .235 - i * .018, z - .03), A(.13, .17 - i * .018, z - .01), A(.185 - i * .010, .0 - i * .03, z), A(.13 - i * .01, -.15 - i * .03, z + .02)], [.012, .014, .012, .002], 12), k=.005, m=True)
        o.add("knochen", tube([A(0, .215 - i * .02, z), A(0, .29 - i * .028, z - .05), A(0, .33 - i * .035, z - .13)], [.022, .013, .001], 7), k=.006)
    for i, (z, l) in enumerate(((.06, .46), (-.06, .52), (-.17, .40))):                                                       # Hakenbeine
        o.add("horn", tube([A(.09, -.12, z), A(.20 + i * .02, -.20, z + .06), A(.17, -.20 - l * .55, z + .02), A(.12, -.18 - l, z + .10)], [.022, .015, .013, .001], 15), k=.008, m=True)
    o.roughen("haut", fleshy)
    return o.mesh(), B, {}, painter(A(.44, .42, .47), char=lambda p: smooth(-.25, -.6, p[:, 1]), veins=1., torn=.36, ember=1.0,
                                    blood=lambda p: ball(p, (0, -.03, .27), .19)), 6000, "starr"


def wing():
    """Flügel des Lichtfressers (links, Gelenk im Ursprung): Fingerknochen, dazwischen zerfressene Haut."""
    B = Bones(SRC, {})
    o = Body(B, (-.08, -.14, -.62), (1.10, .24, .40), .005)
    y = lambda x: .10 * np.sin(np.clip(x, 0, 1.1) * 2.6)
    P = lambda x, z: A(x, y(x), z)
    tips = [(1.02, .06), (.98, -.20), (.78, -.42), (.50, -.52), (.20, -.46)]
    o.add("knochen", tube([P(0, 0), P(.22, .14), P(.46, .20)], [.026, .020, .018], 10), k=.004)
    o.add("horn", tube([P(.45, .20), P(.50, .29), P(.47, .36)], [.016, .012, .001], 6), k=.004)
    for a, b in tips:
        o.add("knochen", tube([P(.46, .20), P(.46 + (a - .46) * .55, .20 + (b - .20) * .45 + .02), P(a, b)], [.016, .011, .002], 14), k=.004)
    edge = [(0, .02), (.22, .15), (.46, .21), (.76, .17), (1.0, .06), (.93, -.05), (.95, -.19), (.82, -.27), (.76, -.40), (.63, -.38), (.50, -.50), (.36, -.37), (.20, -.44), (.10, -.26), (0, -.16)]
    lo, hi, g = slab(edge, (0, 0, 0), (1, 0, 0), (0, 0, 1), .0065, 2.)
    def f(p):
        q = p - np.stack([p[..., 0] * 0, y(p[..., 0]), p[..., 0] * 0], -1)
        hole = .055 - np.abs(fbm(p * A(1, 0, 1) + 2, 5.5, 3) - .55) * .25
        return np.maximum(g(q), hole * smooth(.12, .3, np.hypot(p[..., 0], p[..., 2])))
    o.add("haut", (lo - A(0, .02, 0), hi + A(0, .12, 0), f))
    return o.mesh(), B, {}, painter(A(.34, .30, .33), char=lambda p: smooth(.45, 1.0, p[:, 0] - p[:, 2]) * .9, veins=1.2, torn=.40), 2600, "starr"


def feather(o, at, d, side, l, w, t=.0055, ragged=.0):
    """Feder: ab at in Richtung d, side = quer dazu, zur Spitze hin schmal, eingerissene Fahne."""
    n = 9
    r = np.random.default_rng(int(abs(at[0] * 977 + at[2] * 3331 + l * 7919) * 100))
    x = np.linspace(0, 1, n)
    b = w * np.interp(x, [0, .18, .6, .86, 1], [.30, .85, 1, .62, .02])
    lo, hi = (b * (1 - ragged * r.random(n) * (np.arange(n) % 2)) for _ in range(2))
    poly = [(a * l, q) for a, q in zip(x, lo)] + [(a * l - .012 * (k > 1), -q) for k, (a, q) in reversed(list(enumerate(zip(x, hi))))]
    o.add("feder", slab(poly, at, d, side, t, .8))
    if l > .3:                                                                                                   # Kiel; an kleinen Federn flimmert er nur
        o.add("feder", tube([at, at + unit(d) * l * .55, at + unit(d) * l * .93], [.0085, .0065, .001], 6), k=.003)


def crow():
    """Aschkrähe: Leib in struppigen Federn, Rücken bis auf Wirbel und Rippen aufgerissen (Glut darin), nackter Schädel. Mitte = Ursprung, Blick +z."""
    B = Bones(SRC, {})
    o = Body(B, (-.24, -.40, -.78), (.24, .32, .62), .004)
    r = np.random.default_rng(4)
    o.add("feder", ell((0, 0, 0), (.115, .115, .23)), k=.02)
    o.add("feder", ell((0, .03, .16), (.085, .085, .13)), k=.05)
    o.carve("feder", ell((0, .115, -.02), (.062, .075, .155)), k=.015)                                          # aufgerissener Rücken
    o.add("glut", ell((0, .03, -.02), (.055, .035, .14)))
    for i, z in enumerate(np.linspace(.13, -.17, 8)):
        o.add("knochen", ell((0, .098 - .012 * abs(i - 3), z), (.017, .016, .015)), k=.006)
        o.add("knochen", tube([A(0, .11 - .012 * abs(i - 3), z), A(0, .155 - .012 * abs(i - 3), z - .035)], [.010, .001], 4))
        if 0 < i < 7:
            o.add("knochen", tube([A(0, .095, z), A(.045, .105, z - .008), A(.082, .066, z - .012)], [.008, .0085, .006], 7), m=True)
    for z in np.linspace(.19, -.19, 6):                                                                         # Deckfedern, nach hinten gelegt
        for a in np.linspace(40, 180, 6) + r.uniform(-8, 8, 6):
            for s in (-1, 1):
                q = np.radians(a) * s
                rad = A(np.sin(q), np.cos(q), 0)
                k = np.sqrt(max(.15, 1 - (z / .25) ** 2))
                d = unit(A(0, 0, -1) + rad * r.uniform(.22, .55))
                feather(o, rad * .100 * k + A(0, .008, z), d, np.cross(d, rad), r.uniform(.15, .22), .036, ragged=.4)
    for a in np.arange(0, 360, 30):                                                                             # struppige Halskrause
        rad = A(np.sin(np.radians(a)), np.cos(np.radians(a)), 0)
        d = unit(A(0, 0, -.55) + rad * r.uniform(.7, 1.1))
        feather(o, rad * .05 + A(0, .045, .215), d, np.cross(d, rad), r.uniform(.14, .20), .030, ragged=.5)
    for i, a in enumerate((-30, -19, -9, 0, 9, 19, 30)):                                                        # Schwanz, gefächert und zerfetzt
        d = A(np.sin(np.radians(a)), -.10, -np.cos(np.radians(a)))
        feather(o, A(a * .0012, .01 + .005 * (i % 2), -.17), d, A(np.cos(np.radians(a)), 0, np.sin(np.radians(a))), .50 - .004 * abs(a) - .10 * (i in (1, 4)), .050, .0065, .4)
    o.add("haut", tube([A(0, .04, .16), A(0, .075, .25), A(0, .085, .33)], [.052, .036, .034], 9), k=.01, bump=lambda p: .005 * np.sin(p[:, 2] * 210))
    o.add("knochen", ell((0, .10, .365), (.049, .050, .066)), k=.01)                                            # Schädel
    o.add("knochen", ell((0, .118, .405), (.036, .026, .045)), k=.015)
    o.carve("knochen", ell((.043, .108, .388), (.021, .020, .024)), k=.004, m=True)
    o.add("glut", ell((.031, .107, .388), (.015, .015, .017)), m=True)
    o.add("horn", tube([A(0, .108, .40), A(0, .108, .49), A(0, .085, .565), A(0, .040, .60)], [.034, .025, .014, .001], 14), k=.008)   # Schnabel, offen
    o.add("horn", tube([A(0, .068, .39), A(0, .045, .47), A(0, .022, .545)], [.025, .016, .001], 10), k=.006)
    o.add("glut", ell((0, .078, .425), (.016, .012, .035)))
    for q in np.linspace(.44, .54, 5):
        o.add("zahn", tube([A(.014, .092, q), A(.013, .070, q + .004)], [.005, .001], 3), m=True)
    for i in range(5):                                                                                          # Federstoppeln am Hinterkopf
        d = unit(A((i - 2) * .22, .62, -.8))
        feather(o, A((i - 2) * .016, .135, .345), d, A(1, 0, 0), .10 + .02 * (i % 2), .013, .005, .3)
    o.add("haut", cap((.055, -.07, -.06), (.065, -.15, -.03), .030, .017), k=.02, m=True)                       # Beine und Fänge
    o.add("horn", tube([A(.065, -.14, -.03), A(.068, -.22, -.055), A(.068, -.265, -.02)], [.013, .011, .013], 8), k=.004, m=True)
    for x, z in ((-.035, .055), (.0, .075), (.035, .055), (.0, -.055)):
        a = A(.068, -.265, -.02)
        o.add("horn", tube([a, a + A(x * .7, .004, z * .8), a + A(x * 1.1, -.028, z * 1.2), a + A(x * 1.0, -.075, z * .95)], [.011, .011, .009, .001], 10), k=.004, m=True)
    return o.mesh(), B, {}, crow_paint(lambda p: smooth(-.42, -.68, p[:, 2]), lambda p: np.maximum(ball(p, (0, .05, .56), .12), ball(p, (0, -.30, .02), .12))), 3600, "starr"


def crow_paint(char, blood=None):
    return painter(A(.30, .20, .18), char=char, blood=blood, veins=1., torn=.45, bone=A(.66, .59, .47))


def crow_wing(outer):
    """Krähenflügel links, Gelenk im Ursprung: innen Arm mit Armschwingen (bis x = .40), außen Hand mit gespreizten Schwungfedern."""
    B = Bones(SRC, {})
    o = Body(B, (-.10, -.10, -.66), (.86, .12, .22), .0042)
    if outer:
        o.add("feder", tube([A(0, 0, .02), A(.12, .004, .035), A(.23, 0, .0)], [.026, .022, .010], 9), k=.01)
        o.add("horn", tube([A(.03, .01, .04), A(.055, .022, .095), A(.035, .010, .135)], [.013, .010, .001], 7), k=.004)
        for i, a in enumerate((4, 17, 30, 44, 58, 72, 86)):
            d = A(np.cos(np.radians(a)), .06 - .02 * i, -np.sin(np.radians(a)))
            at = A(.21 - .032 * i, .010 - .0045 * i, .01 - .004 * i)
            feather(o, at, d, A(np.sin(np.radians(a)), 0, np.cos(np.radians(a))), (.50, .58, .60, .55, .49, .43, .39)[i], .050, .0065, .45 if i != 3 else .7)
        for i in range(7):                                                                                      # kurze Deckfedern
            a = np.radians(15 + i * 12)
            feather(o, A(.21 - .033 * i, .020, .02), A(np.cos(a), .03, -np.sin(a)), A(np.sin(a), 0, np.cos(a)), .22, .040, .006, .35)
        return o.mesh(), B, {}, crow_paint(lambda p: smooth(.40, .72, np.hypot(p[:, 0], p[:, 2]))), 1700, "starr"
    o.add("feder", tube([A(-.03, 0, 0), A(.17, .012, -.035), A(.40, 0, .02)], [.044, .030, .026], 12), k=.01)
    o.add("knochen", tube([A(.05, .030, -.01), A(.18, .038, -.030), A(.36, .024, .015)], [.012, .010, .012], 9), k=.003)     # Knochen liegt oben frei
    for row, (n, l, w, y, z) in enumerate(((8, .40, .050, -.006, -.01), (7, .24, .048, .012, .0), (6, .13, .042, .026, .015))):
        for i in range(n):
            x = -.03 + .45 * i / (n - 1)
            a = np.radians(100 - 18 * i / n)
            feather(o, A(x, y + .004 * (i % 2), z - .035 * np.sin(np.clip(x / .4, 0, 1) * np.pi)), A(np.cos(a), -.05 + .03 * row, -np.sin(a)), A(np.sin(a), 0, np.cos(a)),
                    l * (1 - .22 * (i in (2, 6)) * (row == 0)), w, .0058, .45)
    return o.mesh(), B, {}, crow_paint(lambda p: smooth(-.33, -.50, p[:, 2]) * .7), 1700, "starr"


def crow_sack():
    """Beute der Krähe: zugeschnürtes Bündel, hängt vom Ursprung."""
    B = Bones(SRC, {})
    o = Body(B, (-.16, -.32, -.16), (.16, .06, .16), .004)
    fold = lambda p: .013 * np.sin(np.arctan2(p[:, 0], p[:, 2]) * 9 + 6 * noise(p, 7)) * smooth(-.24, -.08, p[:, 1]) + .022 * (noise(p, 18) - .5)
    o.add("stoff", ell((.01, -.17, 0), (.095, .085, .082)), k=.0, bump=fold)
    o.add("stoff", ell((-.035, -.19, .02), (.065, .062, .070)), k=.03, bump=fold)
    o.add("stoff", cap((0, -.10, 0), (0, -.03, 0), .046, .018), k=.04, bump=fold)
    o.add("stoff", cap((0, -.03, 0), (0, .02, 0), .018, .045), k=.01, bump=lambda p: .02 * (noise(p, 60) - .5))
    for y in (-.045, -.033):
        o.add("seil", tube([A(.026 * np.cos(a), y, .026 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 9)], [.007, .007], 14))
    return o.mesh(), B, {}, painter(cloth=A(.27, .21, .15), blood=lambda p: ball(p, (.03, -.24, .05), .10)), 500, "starr"


def horde():
    """Kriecher für die Horde (look/schwarm.gd): derselbe Körper, grob, weil Hunderte zugleich im Bild sind."""
    return *crawler()[:4], 1100, None


ALL = {"crawler": crawler, "horde": horde, "wiedergaenger": restless, "schild": shield, "schleuderin": slinger, "brecher": breaker, "ramme": ram, "kette": link_chain, "boss": boss,
       "koloss": colossus, "lichtfresser": eater, "fluegel": wing,
       "kraehe": crow, "kraehe_arm": lambda: crow_wing(False), "kraehe_hand": lambda: crow_wing(True), "kraehe_sack": crow_sack}

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    for name in sys.argv[1:] or ALL:
        hi, B, st, paint, tris, cloth = ALL[name]()
        export(name, hi, B, paint, tris, st, OUT, TEX, cloth, {"boss": 1, "horde": 4}.get(name, 2))
