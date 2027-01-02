"""Bewohner-Figuren (24.12.): je Eigenschaft (ResidentData.TRAITS) ein eigener Körper aus Formeln, je Mann (_m) und Frau
(_w), dazu Kinder. Baukasten wie bei den Gegnern. Aufruf: python tools/figur/bewohner_formen.py [name …], danach gegner_bauen.gd
(siehe gegner_formen.py)."""
from gegner_formen import *

OUT, TEX = HERE + "/quelle/bewohner", HERE + "/../../assets/look/bewohner"

_faust = fist


def fist(o, m=True, mat="haut", s=1.0):
    """Faust, innen zu (meist hält sie nichts)."""
    _faust(o, m, mat, s)
    o.add(mat, ell(o.b.J["hand_l"] + GRIP + A(.006, 0, 0), A(.035, .031, .048) * s), "hand_l", k=.006, m=m)


SKIN = A(.43, .32, .26)      # rußige Haut
top = lambda o: o.b.J["Head"] + A(0, .085, .012)


# --- Bausteine ------------------------------------------------------------------------------------------------------------
def head(o, s=1.1, jaw=1.0, gaunt=0.0, nose=1.0, fat=0.0, brow=1.0):
    """Menschenkopf: tiefe Augen, Brauen, Nase, Mund, Ohren. gaunt = eingefallen, fat = Backen und Doppelkinn."""
    h = top(o)
    e = lambda c, r, R=np.eye(3): ell(h + A(*c) * s, A(*r) * s, R)
    a = lambda pr, k=.012, m=False, mat="haut": o.add(mat, pr, "Head", k=k, m=m)
    a(e((0, .030, -.018), (.072, .080, .090)))
    a(e((0, -.012, .028), (.060, .078, .058)), .02)
    a(e((0, -.078, .036), (.044 * jaw, .032, .046)), .022)
    a(e((0, -.092, .070), (.020 * jaw, .017, .016)), .014)                                                 # Kinn
    a(e((.040, -.020, .058), (.020, .013, .024), rot(0, -20)), .012, True)                                 # Jochbein
    a(tube([h + A(0, .012, .080) * s, h + A(0, -.012, .094 + .013 * nose) * s, h + A(0, -.032, .095 + .021 * nose) * s, h + A(0, -.040, .088) * s],
           [.009 * s, .0095 * s * min(nose, 1.1), .0130 * s * nose, .009 * s], 9), .007)                                     # Nase
    a(e((.011, -.036, .094), (.009, .008, .010)), .005, True)
    for sd in (1, -1):
        a(tube([h + A(sd * .008, .022, .086) * s, h + A(sd * .032, .030, .080) * s, h + A(sd * .056, .018, .052) * s], [.009 * s * brow, .0105 * s * brow, .007 * s * brow], 7), .008)
    o.carve("haut", e((.029, .004, .092), (.019, .0125, .022)), k=.008, m=True)
    a(e((.028, .003, .066), (.0135, .0125, .0125)), 0, True, "auge")
    o.carve("haut", tube([h + A(-.018, -.066, .078) * s, h + A(0, -.061, .092) * s, h + A(.018, -.066, .078) * s], [.0018 * s, .0034 * s, .0018 * s], 7), k=.004)
    a(e((0, -.069, .080), (.018, .006, .010)), .005)                                                       # Unterlippe
    a(e((.073, -.004, -.010), (.010, .024, .015), rot(0, 20)), .006, True)                                 # Ohr
    if gaunt:
        o.carve("haut", e((.056, -.052, .040), (.016, .026, .026)), k=.018 * gaunt, m=True)
    if fat:
        a(e((.036, -.055, .036), (.034, .034, .036) * A(fat, fat, fat)), .02, True)
        a(e((0, -.105, .012), (.058 * fat, .034, .056)), .025)


def strands(o, pts, n, w, seed, mat="haar", spread=.012, bone="Head", k=.003):
    """Bündel aus Strähnen entlang einer Kurve."""
    r = np.random.default_rng(seed)
    for i in range(n):
        d = r.normal(0, spread, 3)
        P = [A(*p) + d * (.35 + j * .5) + r.normal(0, spread * .25, 3) for j, p in enumerate(pts)]
        o.add(mat, tube(P, [w, w * 1.1, w * .7, .001], 11), bone, k=k)


def beard(o, l=.12, s=1.1, seed=2, n=30, wide=1.0):
    h, r = top(o), np.random.default_rng(seed)
    for i in range(n):
        a = np.radians(r.uniform(-78, 78))
        x, z = np.sin(a) * .058 * wide, .030 + np.cos(a) * .046
        y = -.052 - .030 * np.cos(a) * r.uniform(.3, 1.)
        p = h + A(x, y, z) * s
        ll = l * (.45 + .75 * np.cos(a) ** 2) * r.uniform(.7, 1.1)
        o.add("haar", tube([p + A(0, .012, -.012), p + A(x * .10, -ll * .45, .012), p + A(-x * .35, -ll, .004)], [.011, .012, .0015], 8), "Head", k=.004)
    for sd in (1, -1):                                                                                      # Schnurrbart
        o.add("haar", tube([h + A(sd * .002, -.048, .101) * s, h + A(sd * .022, -.056, .092) * s, h + A(sd * .040, -.085, .070) * s], [.008, .010, .002], 8), "Head", k=.004)


def crop(o, s=1.07, l=.10, seed=4, n=110):
    """Struppiges Haar: Strähnen vom Wirbel aus, vorn kurz über der Stirn, hinten l lang."""
    h, g = top(o), np.random.default_rng(seed)
    o.wrap("haar", "haut", .008, lambda p: np.minimum((p - h) @ unit(A(0, .75, -.66)) - .012, p[:, 1] - h[1] + .06))
    for i in range(n):
        a = g.uniform(-np.pi, np.pi)
        d, f = A(np.sin(a), 0, np.cos(a)), .5 + .5 * np.cos(a)
        c = h + A(0, .012, -.018) * s
        q = lambda k, y: c + A(d[0] * .080, 0, d[2] * .098) * s * k + A(0, y, 0) + g.normal(0, .006, 3)
        end = (.052 - g.uniform(0, .028)) * f - (l * g.uniform(.55, 1.1) - .02) * (1 - f)
        o.add("haar", tube([c + A(0, .086, -.01) * s, q(.62, .074), q(1.02, .034), q(1.05, end)], [.010, .013, .011, .002], 9), "Head", k=.003)


def hood(o, tail=.22, wide=1.0, deep=.0, collar=1.13, r=.28):
    """Kapuze mit Zipfel und Schulterkragen; deep = Rand weiter vor dem Gesicht."""
    h = top(o)
    w = wide
    if collar:
        o.add("umhang", skirt(1.545, collar, .085, r, (0, -.02), .80, 9, .020, .10, .007, 2.2), "spine_03")
    o.add("umhang", ell(h + A(0, .020, -.028), A(.108 * w, .128, .130)), "Head", k=.03)
    o.add("umhang", tube([h + A(0, .10, -.05), h + A(0, .105, -.12), h + A(.015, .12 - tail * .6, -.10 - tail * .45)], [.08, .05, .004], 10), "Head", k=.04)
    o.add("umhang", ell(h + A(0, -.10, -.03), (.10 * w, .085, .10)), "neck_01", k=.03)
    o.carve("umhang", ell(h + A(0, -.022, .085), (.080 * w, .108, .125)), k=.012)
    o.add("umhang", tube([h + A(np.sin(a) * .088 * w, .004 + np.cos(a) * .118, .070 + deep - .03 * np.cos(a) ** 2 + deep * np.cos(a) * .6) for a in np.linspace(-2.5, 2.5, 11)], [.010] * 3, 22), "Head", k=.022)


def shirt(o, y0=.98, sleeve=.70, t=.012, neck=1.50, mat="stoff", fold=.007):
    o.wrap(mat, "haut", lambda p: t + fold * np.sin(np.where(np.abs(p[:, 0]) > .26, p[:, 0] * 95, p[:, 1] * 55) + 9 * noise(p, 5)) * noise(p, 8) + smooth(sleeve - .06, sleeve, np.abs(p[:, 0])) * .006,
           lambda p: np.minimum.reduce([p[:, 1] - y0, np.maximum(neck - p[:, 1], np.abs(p[:, 0]) - .095), sleeve - np.abs(p[:, 0]) + .012 * noise(p, 30)]))


def trousers(o, y=.30, t=.013, mat="hose"):
    o.wrap(mat, "haut", lambda p: t + .005 * np.sin(p[:, 1] * 48 + 10 * noise(p, 5)) * noise(p, 8), lambda p: np.minimum.reduce([p[:, 1] - y - .02 * noise(p, 25), 1.04 - p[:, 1], .35 - np.abs(p[:, 0])]))


def shoes(o, s=1.0, mat="leder"):
    """Schuh mit Sohle statt nackter Zehen."""
    an, ba = o.b.J["foot_l"], o.b.J["ball_l"]
    o.add(mat, cap(an + A(0, -.045, .0), ba + A(.004, .022, .045), .048 * s, .042 * s), k=.02, m=True)
    o.add(mat, ell(an + A(0, -.055, -.022), A(.042, .046, .044) * s), k=.02, m=True)
    o.add("horn", cut(cap(an + A(0, -.070, -.02), ba + A(.004, .018, .050), .044 * s, .046 * s), (ba + A(0, .004, 0), (0, 1, 0))), k=.0, m=True)


def bust(o, b=1.0):
    o.add("haut", ell(o.b.J["spine_03"] + A(.062, -.030, .078), A(.056, .056, .046) * b), k=.03, m=True)


def folk(o, w, b=1., arm=1., leg=1., belly=1., chest=1., fs=1., hs=1.06, jaw=1., gaunt=0., nose=1., fat=0.):
    """Grundkörper: Mann oder Frau (w)."""
    if w:
        limbs(o, b * .90, arm * .92, leg); trunk(o, b * .90, belly * .93, chest * .97); bust(o, b)
        fist(o, s=fs * .92); head(o, hs * .97, jaw * .86, gaunt * .7, nose * .6, fat, .75)
    else:
        limbs(o, b, arm, leg); trunk(o, b, belly, chest); fist(o, s=fs); head(o, hs, jaw, gaunt, nose, fat)
    o.roughen("haut", lambda p: fbm(p, 24, 3) * .0022)


def combed(o, s=1.03, seed=11):
    """Haar straff nach hinten gekämmt."""
    h, g = top(o), np.random.default_rng(seed)
    o.wrap("haar", "haut", .012, lambda p: np.minimum((p - h) @ unit(A(0, .75, -.66)) + .020, p[:, 1] - h[1] + .075))
    for i in range(46):
        a = g.uniform(-1.9, 1.9)
        q = lambda k, up: h + A(np.sin(a) * (.080 - .062 * k), up + np.cos(a) * (.078 - .05 * k), .055 - .165 * k)
        o.add("haar", tube([q(0, .030), q(.35, .036), q(.7, .024), q(1, -.005)], [.004, .010, .010, .008], 9), "Head", k=.002)


def braid(o, l=.33, x=.0, n=9):
    """Zopf über den Rücken."""
    h = top(o)
    strands(o, [h + A(0, .03, -.09), h + A(x, -.06, -.125), h + A(x, -l * .55, -.150), h + A(x, -l * .85, -.155)], 6, .015, 3, spread=.004)
    for i in range(n):
        t = i / (n - 1)
        o.add("haar", ell(h + A(x + .010 * np.sin(t * 3) + (.009 if i % 2 else -.009), -.035 - t * l, -.118 - .045 * np.sin(t * 2.2)), (.026 - t * .008, .028, .022 - t * .006),
                          rot(0, 0, 25 if i % 2 else -25)), "neck_01" if i < 3 else "spine_03", k=.004)


def bun(o):
    h = top(o)
    o.add("haar", ell(h + A(0, .035, -.125), (.040, .038, .034)), "Head", k=.012, bump=lambda p: .004 * np.sin(np.arctan2(p[..., 0], p[..., 1] - h[1] - .035) * 7 + 60 * np.hypot(p[..., 0], p[..., 1] - h[1] - .035)))


def scarf(o, back=-.020):
    """Kopftuch, hinten geknotet."""
    h = top(o)
    o.wrap("umhang", "haut", lambda p: .013 + .004 * np.sin(p[:, 1] * 90 + 12 * noise(p, 8)), lambda p: np.minimum((p - h) @ unit(A(0, .80, -.60)) + back, p[:, 1] - h[1] + .07), "Head")
    o.add("umhang", ell(h + A(0, -.005, -.115), (.034, .030, .026)), "Head", k=.012)
    for sd in (1, -1):
        o.add("umhang", cape(h[1], h[1] - .17, .012, .030, [(h[1] - .17, -.17), (h[1], -.115)], .004, 2, .006, .04, .006, sd, sd * .026, -1), "Head")


def bracer(o, x0=.52, x1=.71, mat="leder", t=.012, turns=0):
    o.wrap(mat, "haut", (lambda p: t + .005 * (((np.abs(p[:, 0]) + p[:, 2] * .5 + p[:, 1] * .35) * turns) % 1)) if turns else lambda p: t + .004 * np.sin(p[:, 0] * 190),
           lambda p: np.minimum(np.abs(p[:, 0]) - x0, x1 - np.abs(p[:, 0])))


def dress(skin=SKIN, hair=A(.10, .075, .06), dirt=.6, **kw):
    """painter der Gegner ohne Wunden, dazu Auge; Saum und Hände schmutzig."""
    base = painter(skin, torn=-1., veins=.12, **kw)
    def paint(P, N, mat, cur):
        col, rough, met, glow = base(P, N, np.where(mat == "auge", "horn", mat), cur)
        n1, n2 = fbm(P + 3, 11, 3), noise(P * A(1, .2, 1), 150) - .5
        i = mat == "haar"
        col[i] *= hair / A(.055, .048, .045); rough[i] = .72
        i = mat == "auge"
        col[i] = A(.07, .055, .05); rough[i] = .16
        i = np.isin(mat, ("stoff", "umhang", "leder"))
        col[i] *= (.62 + .22 * smooth(.5, 1.5, P[i, 1]) + .30 * n1[i])[:, None]
        mud = np.maximum(smooth(.42, .02, P[:, 1] + .10 * n1), smooth(.62, .80, np.abs(P[:, 0])) * .5) * dirt
        mud = np.where(np.isin(mat, ("glut", "eisen")), 0, mud)
        col = col + (A(.075, .058, .046) - col) * (mud * .8)[:, None]
        return np.clip(col, 0, 1), rough, met, glow
    return paint


def start(st=None, lo=(-1.05, -.02, -.44), hi=(1.05, 1.96, .42), h=.0048):
    B = Bones(SRC, st or {})
    return Body(B, lo, hi, h), B, st or {}


# --- Die Bewohner: gewöhnliche Dorfleute; je Eigenschaft ein, zwei Alltagsmerkmale, nichts Heldenhaftes (Max, 24.12.) -------
def villager(w, b=.92, arm=.90, leg=.94, belly=.95, chest=.92, hem=.70, r=.0, sleeve=.70, gown=False, narrow=.90, st=None, **kw):
    """Schmale Schultern, Kittel und Hose (Mann) oder knöchellanges Kleid (Frau, gown), Strick oder Riemen, flache Schuhe."""
    o, B, st = start({"upperarm_l": narrow, "upperarm_r": narrow, **(st or {})})
    folk(o, w, b, arm, leg, belly, chest, **{"fs": .93, "hs": 1.09, "nose": 1.05, **kw})
    long = w or gown
    shirt(o, .98, sleeve, .014, 1.515)
    o.add("stoff", ell(o.b.J["spine_02"] + A(0, .0, .005 + r * .5), A(.150, .30, .122) * b / .92 + r), k=.05,                       # locker statt körpernah
          bump=lambda p: .010 * (noise(p * A(1, .25, 1), 26) - .5) + .004 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 14 + 5 * noise(p, 6)))
    o.add("stoff", skirt(1.10, .15 if long else hem, .138 * b / .92 + r, (.215 if long else .185) + r, (0, -.02 + r * .6), .90, 9, .015, .035, .008, 1. + b * 9))
    trousers(o, .16, .012)
    boots(o, "leder", .17)
    shoes(o, .95)
    return o, B, st


def cord(o, b=.92, r=0., mat="seil", y=1.075):
    """Strick oder schmaler Riemen um den Kittel, Ende hängt herab."""
    q = .148 * b / .92 + r
    for i in range(2):
        o.add(mat, tube([A(np.sin(a) * q, y + i * .017 + .006 * np.sin(a * 2 + i), (np.cos(a) * q * .90) - .02 + r * .6) for a in np.linspace(0, 2 * np.pi, 15)], [.0095] * 3, 28), "pelvis")
    z = q * .9 - .01 + r * .6
    o.add(mat, tube([A(.045, y, z), A(.052, y - .09, z + .018), A(.055, y - .17, z + .030)], [.008, .008, .010], 8), "pelvis")


def apron(o, y1=.62, half=.105, bib=True, z=.150):
    """Schürze: Latz vor der Brust, Bahn bis zum Knie."""
    if bib:
        o.wrap("schurz", "stoff", .010, lambda p: np.minimum.reduce([p[:, 1] - .98, 1.36 - p[:, 1], half - np.abs(p[:, 0]), p[:, 2] - .02]))
        for sd in (1, -1):
            o.wrap("schurz", "stoff", .009, lambda p: np.minimum.reduce([.011 - np.abs(p[:, 0] - sd * (.078 - .10 * (p[:, 1] - 1.35))), p[:, 1] - 1.34, 1.56 - p[:, 1]]))
    o.add("schurz", cape(1.06, y1, half + .01, half + .045, [(y1, z + .055), (1.06, z)], .06, 3, .009, .02, .006, 2., 0, 1), None)


def coif(o, mat="umhang"):
    """Schlichte Leinenhaube."""
    h = top(o)
    o.wrap(mat, "haut", lambda p: .011 + .003 * noise(p, 26), lambda p: np.minimum((p - h) @ unit(A(0, .62, -.78)) - .004, p[:, 1] - h[1] + .085), "Head")


def shawl(o, y=1.27, r=.215, seed=2.):
    """Wolltuch um die Schultern."""
    o.add("umhang", skirt(1.555, y, .078, r, (0, -.012), .82, 7, .016, .06, .010, seed), "spine_03")
    o.add("umhang", tube([o.b.J["neck_01"] + A(np.sin(a) * .088, .030 - .022 * np.cos(a), np.cos(a) * .088 - .008) for a in np.linspace(0, 2 * np.pi, 13)], [.022, .026, .022], 24), "spine_03", k=.02)


def done(o, B, st, *a, schurz="umhang", tris=5500, **kw):
    """Fertig: Schürze malt wie schurz und schwingt unterhalb des Gürtels wie der Rock."""
    base, sway = dress(*a, **{"metal": A(.16, .155, .15), **kw}), cloth_weights(1.04)
    def cloth(v, mat, W, b):
        body = W.copy()
        W = sway(v, np.where((mat == "schurz") & (v[:, 1] < 1.0), "stoff", mat), W, b)
        W[mat == "schurz"] = np.where((v[mat == "schurz", 1] < 1.0)[:, None], W[mat == "schurz"], body[mat == "schurz"])
        return W
    return o.part_legs().mesh(), B, st, lambda P, N, mat, cur: base(P, N, np.where(mat == "schurz", schurz, np.where(np.isin(mat, ("hose", "wams")), "stoff", mat)), cur), tris, cloth


def ox(w):
    """Strong: kräftiger Knecht. Breiter gebaut, Ärmel hochgekrempelt, Lederweste."""
    o, B, st = villager(w, 1.06, 1.02, .96, 1.0, 1.0, sleeve=.40, narrow=1.0, fs=1.04, hs=1.10, jaw=1.12, nose=1.2)
    if w:
        combed(o, 1.05); bun(o)
    else:
        crop(o, 1.07); beard(o, .05, 1.08, n=40)
    o.wrap("leder", "stoff", .010, lambda p: np.minimum.reduce([p[:, 1] - 1.0, 1.50 - p[:, 1], .165 - np.abs(p[:, 0]), np.abs(p[:, 0]) - .035 + (p[:, 2] < 0) * 1.]))
    cord(o, 1.06, mat="leder")
    return done(o, B, st, A(.45, .325, .255), A(.15, .085, .05), cloth=A(.20, .165, .125))


def veteran(w):
    """Tough: zäher Alter. Graues Haar, Binde über einem Auge, gestepptes Wams."""
    o, B, st = villager(w, .95, .92, gaunt=.6, jaw=1.06, nose=1.15)
    h = top(o)
    if w:
        combed(o); bun(o)
    else:
        crop(o, 1.07); beard(o, .045, 1.08, 9, 34)
    o.wrap("wams", "stoff", lambda p: .013 - .008 * smooth(.10, .0, np.abs((np.arctan2(p[:, 0], p[:, 2] + .02) * 3.2) % 1 - .5) * 2), lambda p: np.minimum.reduce([p[:, 1] - .98, 1.52 - p[:, 1], .20 - np.abs(p[:, 0])]))
    o.wrap("binde", "haut", lambda p: .006 + .003 * noise(p, 60), lambda p: np.minimum(.015 - np.abs((p - h - A(.0, .022, 0)) @ unit(A(-.35, 1, 0))), p[:, 1] - h[1] + .06))
    o.add("binde", ell(h + A(.030, .008, .088), (.022, .017, .010)), "Head", k=.008)
    cord(o, .98, mat="leder")
    return done(o, B, st, A(.42, .32, .27), A(.24, .225, .21), cloth=A(.15, .135, .125))


def preacher(w):
    """Preacher: Laienbruder. Schlichte dunkle Kutte, Kapuze im Nacken, kleines Holzzeichen an der Schnur."""
    o, B, st = villager(w, .90, gown=True, gaunt=.6)
    h = top(o)
    if w:
        coif(o)
    else:
        o.wrap("haar", "haut", .011, lambda p: np.minimum.reduce([.030 - np.abs((p - h)[:, 1] - .016), .05 - (p - h)[:, 2]]), "Head")
        beard(o, .08, 1.07, 3, 36, .9)
    shawl(o, 1.38, .175, 3.)
    o.add("umhang", ell(o.b.J["neck_01"] + A(0, .005, -.105), (.085, .070, .050)), "spine_03", k=.03)
    P = [A(-.055, 1.50, .085), A(-.035, 1.38, .150), A(0, 1.30, .160), A(.035, 1.38, .150), A(.055, 1.50, .085)]
    o.add("seil", tube(P, [.0045] * 3, 14), "spine_03")
    for q in (A(.007, .034, .006), A(.022, .007, .006)):
        o.add("holz", box(A(0, 1.265 + (q[0] > .01) * .010, .163), q), "spine_03")
    cord(o, .92)
    return done(o, B, st, A(.41, .335, .29), A(.30, .28, .26), cloth=A(.108, .098, .092), cape=A(.115, .10, .092))


def sickly(w):
    """Sickly: blass und schmal, Wolldecke um die Schultern, eine Hand verbunden."""
    o, B, st = villager(w, .80, .82, .86, .84, .90, gaunt=1., fs=.88, hs=1.08)
    if w:
        combed(o); braid(o, .22)
    else:
        crop(o, 1.06, .16, 3)
    shawl(o, 1.06, .275, 5.)
    o.wrap("binde", "haut", lambda p: .006 + .004 * (((np.abs(p[:, 0]) + p[:, 2] * .5) * 26) % 1), lambda p: np.minimum(p[:, 0] - .66, .81 - p[:, 0]))
    cord(o, .82)
    return done(o, B, st, A(.50, .44, .39), A(.15, .125, .10), cloth=A(.19, .175, .14), cape=A(.165, .155, .145))


def hunter(w):
    """Good Shot: Fallensteller. Kurzer Schulterkragen, Armschutz, kleine Tasche am Gürtel."""
    o, B, st = villager(w, .90, leg=.96, hem=.76)
    if w:
        combed(o); braid(o, .30)
    else:
        crop(o, 1.07, .13, 8); beard(o, .025, 1.07, 9, 26)
    shawl(o, 1.35, .185, 1.)
    bracer(o, .56, .70, "leder", .017)
    o.add("leder", box((-.150, .985, .075), (.040, .050, .026), rot(0, -45), .010), "pelvis", k=.008)
    cord(o, .92, mat="leder")
    return done(o, B, st, A(.45, .345, .29), A(.10, .072, .055), cloth=A(.125, .14, .095), cape=A(.115, .11, .085))


def firekeeper(w):
    """Firekeeper: rußige Unterarme, Kopftuch, Lederschürze."""
    o, B, st = villager(w, .93, sleeve=.45)
    scarf(o)
    if not w:
        beard(o, .05, 1.07, 5, 34)
    apron(o)
    cord(o, .95, mat="leder", r=.012)
    return done(o, B, st, A(.42, .315, .255), A(.17, .085, .05), schurz="leder", cloth=A(.15, .135, .12), cape=A(.135, .085, .065),
                char=lambda p: smooth(.50, .72, np.abs(p[:, 0])) * .55, ember=0.)


def glutton(w):
    """Glutton: runder Bauch, Backen, fleckige Leinenschürze, Haube."""
    o, B, st = villager(w, 1.02, .98, .98, 1.18, 1.0, r=.028, sleeve=.44, narrow=.98, fs=1.0, hs=1.10, jaw=1.15, nose=1.2, fat=.9)
    o.add("haut", ell(o.b.J["spine_01"] + A(0, .02, .065), (.165, .165, .140)), k=.05)
    shirt(o, .98, .30, .014, 1.515)
    coif(o)
    if not w:
        beard(o, .03, 1.08, 12, 30, 1.2)
    apron(o, .60, .125, z=.215)
    cord(o, 1.02, .042)
    return done(o, B, st, A(.47, .335, .27), A(.12, .08, .055), cloth=A(.165, .14, .12), cape=A(.235, .21, .175), tris=6000,
                blood=lambda p: np.maximum(ball(p, (.04, .84, .25), .10), ball(p, (-.06, 1.12, .24), .07)) * .5)


def fearful(w):
    """Fearful: in sich gekehrt, dunkles Tuch über Kopf und Schultern, Knochenanhänger als Schutz."""
    o, B, st = villager(w, .84, .86, gaunt=.4, fs=.9)
    if w:
        combed(o); hood(o, .02, 1.0, -.012, 1.30, .195)
    else:
        crop(o, 1.07, .15, 6); shawl(o, 1.30, .195, 6.)
    o.add("seil", tube([A(-.045, 1.48, .100), A(0, 1.335, .160), A(.045, 1.48, .100)], [.0045] * 3, 12), "spine_03")
    o.add("knochen", tube([A(0, 1.335, .162), A(0, 1.29, .168)], [.009, .003], 5), "spine_03")
    cord(o, .85)
    return done(o, B, st, A(.49, .405, .35), A(.09, .072, .06), cloth=A(.10, .105, .125), cape=A(.092, .086, .088))


def runner(w):
    """Swift: Bote. Sehnig, kurzer Kittel, gewickelte Waden, Umhängetasche."""
    o, B, st = villager(w, .84, .86, .92, .86, .92, hem=.80)
    if w:
        combed(o, 1.05, 5); braid(o, .20, .0, 6)
    else:
        crop(o, 1.07)
    o.wrap("binde", "haut", lambda p: .015 + .004 * (((p[:, 1] + p[:, 0] * .4) * 22) % 1), lambda p: np.minimum(.46 - p[:, 1], p[:, 1] - .10))
    o.wrap("leder", "stoff", .007, lambda p: np.minimum.reduce([.011 - np.abs((p - o.b.J["spine_02"] - A(0, .05, 0)) @ A(.80, .60, 0)), .20 - np.abs(p[:, 0]), p[:, 1] - 1.05]))
    o.add("leder", box((-.160, .965, .02), (.026, .070, .080), rot(0, 0, 6), .012), "pelvis", k=.006)
    cord(o, .85, mat="leder")
    return done(o, B, st, A(.44, .335, .275), A(.13, .085, .055), cloth=A(.195, .13, .095))


def builder(w):
    """Diligent: Handwerker. Aufgekrempelte Ärmel, Arbeitsschürze, Hammer am Gürtel."""
    o, B, st = villager(w, .95, .95, sleeve=.40)
    if w:
        scarf(o)
    else:
        crop(o, 1.07); beard(o, .04, 1.07, 6, 34)
    for sd in (1, -1):
        o.wrap("stoff", "haut", .024, lambda p: .018 - np.abs(p[:, 0] - sd * .385))
    apron(o, .74, .095)
    a = A(-.170, 1.03, .045)
    o.add("holz", cap(a + A(0, .04, 0), a + A(-.015, -.19, .02), .010), "pelvis"); o.add("eisen", box(a + A(.0, .050, 0), (.017, .017, .042), rot(0, 0, 4)), "pelvis")
    cord(o, .97, mat="leder", r=.012)
    return done(o, B, st, A(.45, .335, .27), A(.13, .095, .07), cloth=A(.15, .15, .15), cape=A(.22, .18, .13))


def frugal(w):
    """Frugal: geflickter Kittel, Strick, Holzschale am Gürtel, schmales Tuch um den Hals."""
    o, B, st = villager(w, .86, .87, hem=.60, gaunt=.6)
    if w:
        coif(o)
    else:
        crop(o, 1.06); beard(o, .11, 1.06, 13, 36, .9)
    o.roughen("stoff", lambda p: .004 * (smooth(.10, .16, cells(p, 6.5, 9)) - .5))
    o.add("holz", hollow(cut(ell((-.135, .98, .090), (.050, .040, .050)), ((-.135, .990, .090), (-.2, 1, .3))), .0045), "pelvis")
    cord(o, .87)
    return done(o, B, st, A(.43, .33, .27), A(.20, .175, .15), cloth=A(.245, .22, .175), cape=A(.17, .155, .135), dirt=.9)


def child(w):
    """Kind (im Spiel auf 0,65 verkleinert): großer Kopf, viel zu weiter Kittel, barfuß."""
    o, B, st = start()
    J = B.J
    limbs(o, .84, .90, .92); trunk(o, .86, .98, .86); fist(o, s=.95); head(o, 1.32, .82, 0, .5, .55, .6)
    h = top(o)
    if w:
        o.wrap("haar", "haut", lambda p: .014 + .010 * noise(p * A(1, .3, 1), 110), lambda p: np.minimum((p - h) @ unit(A(0, .66, -.75)) - .026, p[:, 1] - h[1] + .10), "Head")
        for sd in (1, -1):                                                                                   # zwei Zöpfe
            for i in range(6):
                o.add("haar", ell(h + A(sd * (.098 + .012 * np.sin(i)), -.035 - i * .036, -.035 + .004 * i), (.022 - i * .002, .024, .021 - i * .002), rot(0, 0, 25 if i % 2 else -25)), "Head", k=.004)
    else:
        o.wrap("haar", "haut", lambda p: .014 + .018 * noise(p * A(1, .5, 1), 70), lambda p: np.minimum((p - h) @ unit(A(0, .80, -.60)) - .020 + .02 * noise(p, 40), p[:, 1] - h[1] + .08), "Head")
    o.add("stoff", skirt(1.16, .34 if w else .56, .125, .235, (0, -.02), .92, 8, .020, .10, .008, 2.4))
    shirt(o, 1.0, .58, .022, 1.50)
    for q in (0, 1):
        o.add("seil", tube([A(np.sin(a) * .130, 1.10 + q * .020 + .008 * np.sin(a * 2 + q), np.cos(a) * .120 - .02) for a in np.linspace(0, 2 * np.pi, 13)], [.011] * 3, 26), "pelvis")
    if not w:
        trousers(o, .34, .014, "stoff")
    o.add("umhang", skirt(1.545, 1.33, .090, .215, (0, -.015), .85, 7, .018, .09, .010, 2.0), "spine_03")
    return o.part_legs().mesh(), B, st, dress(A(.50, .385, .315), A(.21, .12, .065) if w else A(.14, .10, .07), cloth=A(.185, .16, .135), cape=A(.135, .10, .075), dirt=.75), 5000, cloth_weights(1.08)


def rank(forged):
    """Aufsatz für jeden Körper, bewusst schlicht: Proven = lederner Schulterkragen mit Schließe; Emberforged = derselbe Kragen
    angekohlt, der Saum glimmt, auf der Brust ein Stück Glut in einer Eisenfassung."""
    o, B, st = start(None, (-.36, 1.15, -.34), (.36, 1.70, .36), .0036)
    o.add("leder", skirt(1.565, 1.375, .082, .222, (0, -.012), .84, 7, .010, .018, .009, 4.), "spine_03")
    o.add("leder", tube([A(np.sin(a) * .090, 1.562 - .012 * np.cos(a), np.cos(a) * .084 - .012) for a in np.linspace(0, 2 * np.pi, 13)], [.013] * 3, 24), "spine_03", k=.008)
    c = A(0, 1.335, .185) if forged else A(0, 1.500, .105)
    if forged:
        for sd in (1, -1):
            chain(o, [A(sd * .060, 1.50, .110), A(sd * .040, 1.42, .165), c + A(sd * .014, .034, 0)], "spine_03", 6, r=.010)
        o.add("glut", ell(c, (.024, .029, .016)), "spine_03", bump=lambda p: .004 * noise(p, 60))
        o.add("eisen", tube([c + A(np.sin(a) * .030, np.cos(a) * .036, .002) for a in np.linspace(0, 2 * np.pi, 11)], [.0065] * 3, 20), "spine_03")
    else:
        o.add("eisen", ell(c, (.020, .016, .010)), "spine_03")
    base = dress(cloth=A(.12, .085, .06), metal=A(.18, .175, .17), dirt=0.)
    def paint(P, N, mat, cur):
        col, rough, met, glow = base(P, N, mat, cur)
        if forged:
            m = mat == "leder"
            edge = 1.405 + .035 * fbm(P, 14, 3)
            col = col * (1 - .75 * m * smooth(.07, .0, P[:, 1] - edge))[:, None]
            glow = np.maximum(glow, m * smooth(.012, .0, np.abs(P[:, 1] - edge + .012)) * smooth(-.15, .35, fbm(P + 7, 16, 3)) * .75)
        return col, rough, met, glow
    return o.mesh(), B, st, paint, 1300 if forged else 1000, None


# --- Wachausrüstung (Aufsatz für jeden Körper) -----------------------------------------------------------------------------
IRON2 = dict(metal=A(.17, .17, .18), dirt=0.)


def kettle(o, h, s=1.):
    """Eisenhut mit breiter Krempe und Kamm."""
    c = h + A(0, .072, -.016)
    o.add("eisen", cut(ell(c, A(.100, .105, .118) * s), (c, (0, -1, 0))), "Head")
    o.add("eisen", (c - A(.21, .05, .22) * s, c + A(.21, .03, .22) * s, lambda p: np.maximum(np.abs(p[..., 1] - c[1] + .30 * np.maximum(np.hypot(p[..., 0], (p[..., 2] - c[2]) * .93) - .09 * s, 0)) - .0055,
                     np.hypot(p[..., 0], (p[..., 2] - c[2]) * .93) - .185 * s) * .9), "Head", k=.008)
    o.add("eisen", tube([c + A(np.sin(a) * .185, -.0285, np.cos(a) * .199) * s for a in np.linspace(0, 2 * np.pi, 17)], [.0075] * 3, 34), "Head", k=.004)
    o.add("eisen", tube([c + A(*q) * s for q in ((0, .01, .118), (0, .082, .075), (0, .108, 0), (0, .082, -.08), (0, .01, -.12))], [.008] * 3, 16), "Head", k=.006)


def watch_helm():
    """Eisenhut mit Nackenschutz und Wangenklappen aus Leder; sitzt auch über Kapuze und Schleier."""
    o, B, st = start(None, (-.32, 1.35, -.34), (.32, 2.05, .34), .0036)
    h = top(o)
    kettle(o, h + A(0, .012, -.004), 1.20)
    e = lambda t: ell(h + A(0, -.02, -.022), A(.108, .150, .122) + t)
    o.add("leder", hollow(cut(e(0.), (h + A(0, .08, 0), (0, 1, 0)), (h + A(0, -.12, 0), (0, -1, 0)), (h + A(0, 0, .045), (0, 0, 1))), .006), "Head", bump=lambda p: .003 * np.sin(p[..., 1] * 260))
    return o.mesh(), B, st, dress(**IRON2), 1100, None


def watch_shield():
    """Rundschild aus Bohlen: Eisenrand, Buckel, Hiebspuren. Liegt in der T-Haltung über dem linken Unterarm."""
    J = Bones(SRC, {}).J
    c = (J["lowerarm_l"] + J["hand_l"]) / 2 + A(0, .085, .0)
    o, B, st = start(None, c - A(.36, .13, .36), c + A(.36, .13, .36), .0042)
    r = lambda p: np.hypot(p[..., 0] - c[0], p[..., 2] - c[2])
    dome = lambda p: p[..., 1] - c[1] + r(p) ** 2 * .55
    gash = lambda p: .010 * sum(smooth(.007, 0, np.abs((p[..., 0] - c[0]) * np.cos(a) + (p[..., 2] - c[2]) * np.sin(a) - q)) * smooth(.13, .08, np.abs((p[..., 2] - c[2]) * np.cos(a) - (p[..., 0] - c[0]) * np.sin(a) - m)) for a, q, m in ((.5, .09, .05), (2.1, .13, -.08), (1.2, -.12, .06)))
    planks = lambda p: .008 * smooth(.006, 0, np.abs(((p[..., 0] - c[0]) / .078) % 1 - .5) * .078)
    o.add("holz", (c - A(.29, .09, .29), c + A(.29, .04, .29), lambda p: np.maximum(np.abs(dome(p)) - .014, r(p) - .272) * .85), "lowerarm_l", bump=lambda p: -planks(p) - gash(p))
    at = lambda a, q, y=0.: c + A(np.sin(a) * q, y - q * q * .55, np.cos(a) * q)
    o.add("eisen", tube([at(a, .272) for a in np.linspace(0, 2 * np.pi, 25)], [.017] * 3, 40), "lowerarm_l")
    o.add("eisen", ell(c + A(0, .012, 0), (.082, .058, .082)), "lowerarm_l", k=.012)
    for a in np.arange(4) * np.pi / 2 + .785:
        o.add("eisen", tube([at(a, q, .013) for q in (.06, .16, .272)], [.018, .015, .020], 9), "lowerarm_l", k=.004)
        o.add("eisen", ell(at(a, .20, .024), (.013, .010, .013)), "lowerarm_l")
    return o.mesh(), B, st, dress(**IRON2), 1300, None


def watch_vest():
    """Wams aus gesottenem Leder: Schienen mit Nieten, offen an Hals und Armen."""
    o, B, st = start(None, (-.34, .92, -.34), (.34, 1.62, .36), .0042)
    trunk(o, 1.16, 1.12, 1.03)
    o.wrap("leder", "haut", lambda p: .022 + .009 * (1 - (p[:, 1] * 9.5) % 1) - .010 * smooth(.09, 0, (p[:, 1] * 9.5) % 1), lambda p: np.minimum.reduce([p[:, 1] - .99, 1.50 - p[:, 1], .185 - np.abs(p[:, 0])]))
    o.f["leder"] = np.maximum(o.f["leder"], -.004 - o.f["haut"])                                             # hohl, der Körper darunter fällt weg
    o.wrap("eisen", "haut", .034, lambda p: .0085 - np.hypot(((p[:, 0] + .02) / .052 % 1 - .5) * .052, ((p[:, 1] - .05) * 9.5 % 1 - .5) / 9.5) - .1 * (np.abs(p[:, 0]) > .17) - .1 * (np.abs(p[:, 1] - 1.23) > .22))
    del o.f["haut"], o.w["haut"]
    return o.mesh(), B, st, dress(cloth=A(.12, .085, .06), **IRON2), 1700, None


def iron_guard():
    """Rüstung der Iron Guard: geschlossener Helm mit Sehschlitz und Grat, geschichtete Schultern, Harnisch, Tassetten, Schienen
    an Armen und Beinen, zerrissener dunkelroter Waffenrock. Schwarzer Stahl mit blanken Kanten."""
    o, B, st = start(None, (-.92, .0, -.36), (.92, 2.02, .36), .0046)
    J, h = B.J, top(o)
    trunk(o, 1.20, 1.14, 1.05)
    o.wrap("eisen", "haut", lambda p: .040 + .006 * smooth(.035, 0, np.abs(p[:, 0])), lambda p: np.minimum.reduce([p[:, 1] - 1.10, 1.50 - p[:, 1], .19 - np.abs(p[:, 0])]))   # Harnisch mit Grat
    o.f["eisen"] = np.maximum(o.f["eisen"], -.012 - o.f["haut"])
    del o.f["haut"], o.w["haut"]
    for i, y in enumerate((1.11, 1.055, 1.0)):                                                                                    # Bauchreifen
        o.add("eisen", skirt(y + .035, y - .03, .165 + i * .008, .178 + i * .010, (0, 0), .80, 0, 0., 0., .009, 1.), "spine_01")
    o.add("eisen", skirt(1.575, 1.44, .092, .150, (0, -.012), .86, 0, 0., 0., .012, 1.), "spine_03")                              # Kragen
    e = lambda t: ell(h + A(0, -.012, .004), A(.112, .158, .132) + t)
    o.add("eisen", hollow(cut(e(0.), (h + A(0, -.150, 0), (0, -1, 0))), .008), "Head", bump=lambda p: .010 * smooth(.012, 0, np.abs(p[..., 0])) * (p[..., 2] > 0) + .008 * smooth(.010, 0, np.abs(p[..., 1] - h[1] - .055)))
    o.add("eisen", tube([h + A(0, .02, .145), h + A(0, .125, .085), h + A(0, .158, 0), h + A(0, .115, -.10), h + A(0, .02, -.140)], [.007, .012, .014, .012, .006], 16), "Head", k=.008)
    for sd in (1, -1):
        o.carve("eisen", box(h + A(sd * .044, .022, .125), (.030, .0075, .05)))                                                    # Sehschlitz
        for q in range(4):
            o.carve("eisen", box(h + A(sd * (.022 + .017 * q), -.065 - .010 * q, .125), (.0035, .016, .05)))                      # Luftlöcher
    sh, el, ha = J["upperarm_l"], J["lowerarm_l"], J["hand_l"]
    for i, t in enumerate((.02, .24, .44)):                                                                                       # Schulterplatten
        c = sh + (el - sh) * t + A(0, .020 - .008 * i, 0)
        r = .112 - .014 * i
        o.add("eisen", hollow(cut(ell(c, (.085, r, r + .008), rot(z=-14)), (c - A(0, .035, 0), (0, -1, 0))), .009), "upperarm_l", m=True)
    o.add("eisen", tube([sh + A(-.035, .095, .06), sh + A(-.03, .165, .02), sh + A(-.035, .150, -.06)], [.012, .016, .010], 9), "upperarm_l", m=True, k=.01)
    for a, b, bone, r0, r1 in ((el + (ha - el) * .10, el + (ha - el) * .86, "lowerarm_l", .060, .050),):
        o.add("eisen", cap(a, b, r0, r1), bone, m=True, bump=lambda p: .005 * smooth(.008, 0, np.abs((np.abs(p[..., 0]) * 12) % 1 - .5) / 12))
    o.add("eisen", ell(el, (.062, .066, .070)), "lowerarm_l", m=True)
    o.add("eisen", ell(ha + A(.055, 0, .005), (.068, .034, .056)), "hand_l", m=True, k=.012)
    kn, ft, th = J["calf_l"], J["foot_l"], J["thigh_l"]
    o.add("eisen", cap(th + (kn - th) * .30, th + (kn - th) * .86, .092, .078), "thigh_l", m=True)
    o.add("eisen", ell(kn + A(0, .0, .022), (.070, .072, .068)), "calf_l", m=True, k=.01)
    o.add("eisen", cap(kn + (ft - kn) * .16, kn + (ft - kn) * .88, .070, .058), "calf_l", m=True, bump=lambda p: .008 * smooth(.012, 0, np.abs(np.abs(p[..., 0]) - ft[0])) * (p[..., 2] > 0))
    o.add("eisen", ell(ft + A(.004, -.030, .070), (.054, .048, .125)), "foot_l", m=True, k=.01)
    for sd in (1, -1):                                                                                                            # Tassetten
        o.add("eisen", box((sd * .120, .880, .125), (.062, .100, .010), rot(x=-9, y=sd * 24), .008), "thigh_l" if sd > 0 else "thigh_r", bump=lambda p: .006 * smooth(.008, 0, np.abs((p[..., 1] * 15) % 1 - .5) / 15))
    o.add("umhang", box((0, .76, .158), (.068, .25, .006), rot(x=-3), .004), "pelvis", bump=lambda p: .010 * np.sin(p[..., 0] * 90 + 4 * noise(p, 7)))
    o.add("umhang", box((0, .72, -.150), (.105, .29, .006), rot(x=3), .004), "pelvis", bump=lambda p: .010 * np.sin(p[..., 0] * 80 + 4 * noise(p, 7)))
    for a in np.linspace(0, 2 * np.pi, 25)[:-1]:                                                                                  # Nieten am Gürtel
        o.add("eisen", ell((np.sin(a) * .192, 1.0, np.cos(a) * .155), (.008, .008, .008)), "spine_01")
    o.part_legs()
    base = dress(cloth=A(.12, .085, .06), metal=A(.125, .125, .135), dirt=.25)
    def paint(P, N, mat, cur):
        col, rough, met, glow = base(P, N, mat, cur)
        m = mat == "umhang"
        col = np.where(m[:, None], A(.16, .022, .018) * (.7 + .5 * noise(P, 22))[:, None] * (1 - .6 * smooth(.75, .5, P[:, 1]))[:, None], col)
        return np.clip(col, 0, 1), rough, met, glow
    return o.mesh(), B, st, paint, 5200, None


KINDS = {"kraeftig": ox, "zaeh": veteran, "prediger": preacher, "kraenklich": sickly, "schuetze": hunter, "feuerhueter": firekeeper,
         "vielfrass": glutton, "aengstlich": fearful, "flink": runner, "fleissig": builder, "genuegsam": frugal, "kind": child}
ALL = {f"{k}_{s}": (lambda f=f, s=s: f(s == "w")) for k, f in KINDS.items() for s in "mw"}
ALL.update(proven=lambda: rank(False), emberforged=lambda: rank(True), wachhelm=watch_helm, schild=watch_shield, lederwams=watch_vest, eisenwache=iron_guard)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    for name in sys.argv[1:] or ALL:
        hi, B, st, paint, tris, cloth = ALL[name]()
        export(name, hi, B, paint, tris, st, OUT, TEX, cloth)
