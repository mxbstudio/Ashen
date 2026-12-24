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
    o.carve("haut", tube([h + A(-.018, -.060, .078) * s, h + A(0, -.061, .092) * s, h + A(.018, -.060, .078) * s], [.0018 * s, .0034 * s, .0018 * s], 7), k=.004)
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


def crop(o, s=1.1, seed=4, t=.010, back=-.02):
    """Kurzes, strubbeliges Haar als Kappe."""
    h = top(o)
    f = lambda p: np.minimum((p - h) @ unit(A(0, .75, -.66)) - back + .012 * (noise(p, 60) - .5), 1)
    o.wrap("haar", "haut", lambda p: t + .010 * (noise(p * A(1, .3, 1), 120) - .3), lambda p: np.minimum(f(p), p[:, 1] - h[1] + .075))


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
           lambda p: np.minimum.reduce([p[:, 1] - y0, neck - p[:, 1], sleeve - np.abs(p[:, 0]) + .012 * noise(p, 30)]))


def trousers(o, y=.30, t=.013, mat="stoff"):
    o.wrap(mat, "haut", lambda p: t + .007 * np.sin(p[:, 1] * 48 + 10 * noise(p, 5)) * noise(p, 8), lambda p: np.minimum.reduce([p[:, 1] - y - .02 * noise(p, 25), 1.04 - p[:, 1], .35 - np.abs(p[:, 0])]))


def belt(o, y=1.02, w=.026, t=.026, tilt=.06, buckle=True):
    o.wrap("leder", "haut", lambda p: t + .004 * smooth(.008, 0, np.abs(np.abs(p[:, 1] - y + p[:, 0] * tilt) - w + .008)), lambda p: np.minimum(w - np.abs(p[:, 1] - y + p[:, 0] * tilt), .3 - np.abs(p[:, 0])))
    if buckle:
        z = .118 + t
        o.add("eisen", tube([(np.cos(a) * .026, y + np.sin(a) * .026, z) for a in np.linspace(0, 2 * np.pi, 9)], [.006] * 3, 16), "pelvis")


def sash(o, y, r, c=-.02, squash=.9, w=.030, t=.020, mat="leder", tilt=0.):
    """Breite Schärpe über dem Rockbund."""
    lo, hi = A(-r - t * 2, y - w - .03, c - r - t * 2), A(r + t * 2, y + w + .03, c + r + t * 2)
    f = lambda p: np.maximum(np.abs(np.hypot(p[..., 0], (p[..., 2] - c) / squash) - r + .008) - t, np.abs(p[..., 1] - y + tilt * p[..., 0]) - w) * .8
    o.add(mat, (lo, hi, f), "pelvis", k=.004, bump=lambda p: .003 * np.sin(p[..., 1] * 230 + 4 * noise(p, 14)))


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
    crop(o, s, t=.012, back=-.035)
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


def loose(o, l=.26, n=34, seed=7, w=.009):
    """Offenes Haar bis auf die Schultern."""
    h, g = top(o), np.random.default_rng(seed)
    crop(o, 1.03, t=.012, back=-.03)
    for i in range(n):
        a = g.uniform(1.05, 5.23)
        d = A(np.sin(a), 0, np.cos(a))
        ll = l * g.uniform(.65, 1.1)
        o.add("haar", tube([h + d * .05 + A(0, .075, -.02), h + d * A(.088, 0, .100) + A(0, .0, -.015), h + d * A(.092, 0, .115) + A(0, -ll * .55, -.01), h + d * A(.080, 0, .120) + A(0, -ll, -.01)],
                           [w, w * 1.25, w, .001], 11), "Head", k=.003)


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


def strap(o, n, w=.024, t=.022, mat="leder", y0=1.02, y1=1.58, at=.05):
    n, c = unit(A(*n)), o.b.J["spine_02"] + A(0, at, 0)
    twist = (lambda p: .005 * np.sin((p[:, 0] + p[:, 1] * 1.6 + p[:, 2]) * 210)) if mat == "seil" else lambda p: 0
    o.wrap(mat, "haut", lambda p: t + twist(p), lambda p: np.minimum.reduce([w - np.abs((p - c) @ n), .20 - np.abs(p[:, 0]), p[:, 1] - y0, y1 - p[:, 1]]))


def candle(o, at, l, r=.017, bone="spine_03", seed=0):
    g = np.random.default_rng(seed)
    at = A(*at)
    o.add("wachs", cap(at - A(0, .02, 0), at + A(0, l, 0), r * 1.12, r), bone, k=.004)
    for i in range(5):                                                                                      # Wachs läuft herab
        a = g.uniform(0, 6.28)
        d = A(np.sin(a), 0, np.cos(a)) * r
        o.add("wachs", tube([at + d + A(0, l, 0), at + d * 1.12 + A(0, l * .5, 0), at + d * 1.2 - A(0, g.uniform(.0, .05), 0)], [.004, .006, .007], 7), bone, k=.005)
    o.add("flamme", tube([at + A(0, l + .008, 0), at + A(0, l + .030, 0), at + A(.003, l + .066, 0)], [.006, .0125, .001], 8), bone)


# --- Bemalung ---------------------------------------------------------------------------------------------------------------
def dress(skin=SKIN, hair=A(.10, .075, .06), dirt=.6, **kw):
    """painter der Gegner ohne Wunden, dazu Auge, Wachs, Flamme, Fell; Saum und Hände schmutzig."""
    base = painter(skin, torn=-1., veins=.12, **kw)
    alias = {"auge": "horn", "wachs": "knochen", "flamme": "glut", "fell": "haar"}
    def paint(P, N, mat, cur):
        col, rough, met, glow = base(P, N, np.array([alias.get(m, m) for m in mat]), cur)
        n1, n2 = fbm(P + 3, 11, 3), noise(P * A(1, .2, 1), 150) - .5
        i = mat == "haar"
        col[i] *= hair / A(.055, .048, .045); rough[i] = .72
        i = mat == "fell"
        col[i] = A(.15, .115, .09) * (1 + .5 * n1[i] + 1.1 * n2[i])[:, None]; rough[i] = .95
        i = mat == "auge"
        col[i] = A(.07, .055, .05); rough[i] = .16
        i = mat == "wachs"
        col[i] = A(.50, .42, .31) * (1 + .15 * n1[i])[:, None]; rough[i] = .45
        i = mat == "flamme"
        col[i] = A(.9, .5, .2); glow[i] = 1.
        i = np.isin(mat, ("stoff", "umhang", "leder"))
        col[i] *= (.62 + .22 * smooth(.5, 1.5, P[i, 1]) + .30 * n1[i])[:, None]
        mud = np.maximum(smooth(.42, .02, P[:, 1] + .10 * n1), smooth(.62, .80, np.abs(P[:, 0])) * .5) * dirt
        mud = np.where(np.isin(mat, ("glut", "flamme", "eisen")), 0, mud)
        col = col + (A(.075, .058, .046) - col) * (mud * .8)[:, None]
        return np.clip(col, 0, 1), rough, met, glow
    return paint


def start(st=None, lo=(-1.05, -.02, -.44), hi=(1.05, 1.96, .42), h=.0048):
    B = Bones(SRC, st or {})
    return Body(B, lo, hi, h), B, st or {}


# --- Die Bewohner -----------------------------------------------------------------------------------------------------------
def ox(w):
    """Strong: Lastträger. Breite nackte Arme, Fell auf den Schultern, Glatze und Bart, Seilrolle quer über der Brust."""
    o, B, st = start({"clavicle_l": 1.0, "upperarm_l": 1.16, "upperarm_r": 1.16, "neck_01": 1.0})
    J = B.J
    folk(o, w, 1.26, 1.12, .96, 1.06, 1.05, 1.18, 1.08, 1.15, nose=1.2)
    if w:
        combed(o, 1.05); braid(o, .30, .02)
    else:
        beard(o, .15, 1.08, n=42, wide=1.1)
    shirt(o, .98, .20, .012, 1.47, "leder", .004)
    trousers(o, .34)
    r = np.random.default_rng(6)                                                                            # Fell über Schultern und Nacken
    for i in range(150):
        a = r.uniform(-np.pi, np.pi); k = r.uniform(0, 1)
        out = A(np.sin(a), 0, np.cos(a))
        p = A(0, 1.545 - .055 * k, -.03) + out * A(.10 + .155 * k, 0, .095 + .075 * k)
        if np.cos(a) > .72:
            continue
        l = r.uniform(.07, .13)
        o.add("fell", tube([p, p + out * l * .55 + A(0, .012, 0), p + out * l * .85 - A(0, l * .8, 0)], [.024, .018, .001], 7), "spine_03", k=.006)
    for i in range(3):
        strap(o, (.80, .60 + i * .012, .0), .013, .024 + i * .007, "seil", at=.02 + i * .034)
    belt(o, 1.02, .042, .030, .03)
    bracer(o, .55, .76, "binde", .008, 28)
    o.add("stoff", cape(1.0, .60, .11, .10, [(0, .16), (2, .15)], .03, 3, .010, .10, .008, 4., 0, 1), "pelvis")
    boots(o, "leder", .38)
    shoes(o)
    return o.part_legs().mesh(), B, st, dress(A(.45, .325, .255), A(.17, .085, .045), cloth=A(.17, .145, .12)), 6500, cloth_weights(1.0)


def kettle(o, h, s=1.):
    """Eisenhut mit breiter Krempe und Kamm."""
    c = h + A(0, .072, -.016)
    o.add("eisen", cut(ell(c, A(.100, .105, .118) * s), (c, (0, -1, 0))), "Head")
    o.add("eisen", (c - A(.21, .05, .22) * s, c + A(.21, .03, .22) * s, lambda p: np.maximum(np.abs(p[..., 1] - c[1] + .30 * np.maximum(np.hypot(p[..., 0], (p[..., 2] - c[2]) * .93) - .09 * s, 0)) - .0055,
                     np.hypot(p[..., 0], (p[..., 2] - c[2]) * .93) - .185 * s) * .9), "Head", k=.008)
    o.add("eisen", tube([c + A(np.sin(a) * .185, -.0285, np.cos(a) * .199) * s for a in np.linspace(0, 2 * np.pi, 17)], [.0075] * 3, 34), "Head", k=.004)
    o.add("eisen", tube([c + A(*q) * s for q in ((0, .01, .118), (0, .082, .075), (0, .108, 0), (0, .082, -.08), (0, .01, -.12))], [.008] * 3, 16), "Head", k=.006)


def veteran(w):
    """Tough: alter Kriegsknecht. Breiter Eisenhut, Steppwams, Binde über dem Auge."""
    o, B, st = start()
    J = B.J
    folk(o, w, 1.06, .92, fs=1.05, hs=1.08, jaw=1.12, gaunt=.6, nose=1.15)
    if w:
        loose(o, .20)
    else:
        beard(o, .045, 1.08, 9, 34)
    h = top(o)
    q = lambda p: .024 - .010 * smooth(.10, .0, np.abs(((np.where(np.abs(p[:, 0]) > .24, np.abs(p[:, 0]) * 17, np.arctan2(p[:, 0], p[:, 2] + .02) * 3.2)) % 1) - .5) * 2)
    o.wrap("stoff", "haut", q, lambda p: np.minimum.reduce([p[:, 1] - .98, 1.535 - p[:, 1], .68 - np.abs(p[:, 0])]))
    o.add("stoff", skirt(1.05, .66, .165, .235, (0, -.02), .86, 12, .010, .05, .012, .4, (0, 9)))
    trousers(o, .30)
    n = unit(A(.45, .88, .0))                                                                                # Augenbinde schräg
    o.wrap("binde", "haut", lambda p: .006 + .003 * noise(p, 60), lambda p: np.minimum(.019 - np.abs((p - h - A(.0, .022, 0)) @ unit(A(-.35, 1, 0))), p[:, 1] - h[1] + .06))
    o.add("binde", ell(h + A(.030, .008, .088), (.024, .018, .012)), "Head", k=.008)
    kettle(o, h)
    strap(o, (.72, -.69, 0), .022, .034, at=.06)
    belt(o, 1.03, .028, .040, -.05)
    bracer(o, .54, .73, "leder", .016)
    o.add("leder", box((-.15, .95, .115), (.045, .05, .028), rot(0, -25)), "pelvis", k=.01)
    boots(o, "leder", .46)
    shoes(o)
    return o.part_legs().mesh(), B, st, dress(A(.42, .32, .27), A(.26, .245, .23), cloth=A(.155, .135, .125), metal=A(.30, .30, .31)), 6500, cloth_weights(1.03)


def preacher(w):
    """Preacher: Kerzenträger. Bodenlange Kutte, tiefe Kapuze, brennende Kerzen auf beiden Schultern, Buch an der Kette."""
    o, B, st = start({"neck_01": 1.06, "spine_02": 1.05, "spine_03": 1.05})
    J = B.J
    folk(o, w, .92, .95, belly=.95, hs=1.05, jaw=.95, gaunt=1., nose=1.2)
    if w:
        for sd in (1, -1):
            strands(o, [top(o) + A(sd * .05, .03, .05), top(o) + A(sd * .072, -.05, .06), top(o) + A(sd * .062, -.16, .10), top(o) + A(sd * .055, -.30, .125)], 8, .007, 4 + sd, spread=.008)
    else:
        beard(o, .24, 1.05, 3, 40, .8)
    o.add("stoff", skirt(1.14, .035, .128, .29, (0, -.02), .88, 10, .022, .05, .008, 1.3))
    shirt(o, 1.02, .64, .016)
    for sd in (1, -1):                                                                                       # weite Ärmel
        a, b = J["lowerarm_l"] * A(sd, 1, 1), J["hand_l"] * A(sd, 1, 1)
        o.add("stoff", hollow(cut(cap(a, b + A(sd * .05, -.035, 0), .050, .095), (b - A(sd * .02, 0, 0), (sd, 0, 0))), .006), "lowerarm_l" if sd > 0 else "lowerarm_r")
    hood(o, .30, 1.0, .02, 1.22, .27)
    h = top(o)
    o.wrap("stola", "stoff", .010, lambda p: np.minimum.reduce([.034 + .012 * (1.1 - p[:, 1]) - np.abs(np.abs(p[:, 0]) - .058 - .03 * (1.1 - p[:, 1])), p[:, 1] - .30 - .07 * noise(p, 26), p[:, 2] - .03, 1.12 - p[:, 1]]))   # Stola
    r = np.random.default_rng(5)
    for sd in (1, -1):
        o.add("eisen", ell(J["upperarm_l"] * A(sd, 1, 1) + A(-sd * .030, .098, .0), (.085, .010, .085)), "spine_03")
        for i, (x, z, l) in enumerate(((.0, .0, .15), (.040, .030, .085), (-.040, .035, .105), (.035, -.040, .115), (-.035, -.040, .06))):
            l = l * (1 if sd > 0 else (.6, 1.3, .8, .7, 1.7)[i])
            candle(o, J["upperarm_l"] * A(sd, 1, 1) + A(-sd * .030 + x, .108, z), l, .0165 + .003 * (i == 0), seed=i + 5 * (sd > 0))
    sash(o, 1.12, .137, squash=.88, w=.034)
    b = A(-.165, .86, .175)                                                                                  # Buch
    o.add("leder", box(b, (.062, .082, .026), rot(0, -28, 8), .008), "pelvis"); o.add("binde", box(b + A(.006, .0, -.002), (.063, .074, .019), rot(0, -28, 8)), "pelvis")
    for y in (.06, -.06):
        o.add("eisen", box(b + A(-.004, y, .003), (.064, .007, .029), rot(0, -28, 8)), "pelvis")
    chain(o, [A(-.12, 1.05, .15), A(-.15, 1.0, .18), b + A(0, .08, .0)], "pelvis", 5, r=.013)
    boots(o, "leder", .2)
    shoes(o)
    return o.part_legs().mesh(), B, st, stole(dress(A(.40, .33, .29), A(.36, .34, .32), cloth=A(.105, .095, .092), cape=A(.115, .10, .095))), 8500, cloth_weights(1.08)


def stole(paint):
    def f(P, N, mat, cur):
        m = mat == "stola"
        col, rough, met, glow = paint(P, N, np.where(m, "umhang", mat), cur)
        col[m] = A(.21, .045, .035) * (.8 + .6 * noise(P[m], 40) + .5 * (noise(P[m] * A(1, .15, 1), 230) - .5))[:, None]
        return col, rough, met, glow
    return f


def shrouded(w):
    """Sickly: die Verbundene. Ausgemergelt, Kopf bis auf ein Auge in Binden, zerschlissene Decke um die Schultern."""
    o, B, st = start({"neck_01": 1.05})
    J = B.J
    folk(o, w, .80, .84, .84, .80, .95, .90, 1.04, .9, 1., .9)
    h = top(o)
    strands(o, [h + A(-.05, .02, -.05), h + A(-.085, -.05, -.02), h + A(-.08, -.16, .05), h + A(-.07, -.27, .08)], 9, .007, 1)
    strands(o, [h + A(.05, .02, -.07), h + A(.085, -.06, -.05), h + A(.09, -.17, .0), h + A(.08, -.25, .05)], 7, .007, 2)
    turn = lambda p: ((p[:, 1] * 30 + p[:, 0] * 9 + 1.2 * noise(p, 9)) % 1)
    o.wrap("binde", "haut", lambda p: .007 + .006 * turn(p),
           lambda p: np.minimum.reduce([p[:, 1] - h[1] + .17, np.linalg.norm((p - h - A(-.032, .004, .10)) * A(1, 1.4, 1), axis=1) - .034, h[1] + .115 + .02 * noise(p, 20) - p[:, 1]]))
    o.wrap("binde", "haut", lambda p: .006 + .005 * (((np.abs(p[:, 0]) + p[:, 2] * .5 + p[:, 1] * .35 + .03 * noise(p, 12)) * 26) % 1), lambda p: np.minimum(np.abs(p[:, 0]) - .40, .81 - np.abs(p[:, 0])))
    o.wrap("binde", "haut", lambda p: .006 + .005 * (((p[:, 1] + p[:, 0] * .4) * 24) % 1), lambda p: .42 - p[:, 1] - .05 * noise(p, 20))
    o.add("stoff", skirt(1.12, .16, .115, .225, (0, -.02), .9, 9, .020, .16, .007, 2.6))
    shirt(o, 1.02, .42, .012)
    o.add("umhang", skirt(1.555, .92, .085, .315, (.0, -.015), .80, 7, .034, .20, .010, 5.0, (14, 13)), None)      # Decke
    o.add("umhang", tube([J["neck_01"] + A(np.sin(a) * .105, .045 - .035 * np.cos(a), np.cos(a) * .105 - .01) for a in np.linspace(0, 2 * np.pi, 13)], [.030, .036, .030], 24), "spine_03", k=.03,
          bump=lambda p: .008 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 9))
    sash(o, 1.10, .115, w=.026, mat="binde", tilt=.12)
    hood(o, .10, 1.0, -.008, None)                                                                          # über den Kopf gezogen
    blood = lambda p: np.maximum(ball(p, h + A(.035, .0, .09), .05), ball(p, J["lowerarm_l"] + A(.12, 0, 0), .07) * .9)
    return o.part_legs().mesh(), B, st, dress(A(.50, .43, .37), A(.20, .17, .14), cloth=A(.16, .145, .13), cape=A(.185, .165, .14), blood=blood), 7000, cloth_weights(1.08)


def huntress(w):
    """Good Shot: Jägerin. Krähenfedern über einer Schulter, Köcher, langer Zopf, Tuch vor Mund und Nase."""
    o, B, st = start()
    J = B.J
    folk(o, w, .94, .95, .98, .86, .98, .96, 1.05, .95)
    h = top(o)
    combed(o)
    if w:
        braid(o, .33, .012)
    o.wrap("umhang", "haut", lambda p: .011 + .005 * np.sin(p[:, 1] * 120 + 8 * noise(p, 9)), lambda p: np.minimum.reduce([h[1] - .022 - p[:, 1] + (p[:, 2] - h[2]) * .12, p[:, 1] - J["neck_01"][1] - .03, .16 - np.abs(p[:, 0])]), "Head")
    o.add("umhang", skirt(1.55, 1.37, .085, .185, (0, -.015), .85, 8, .014, .07, .008, 1.0), "spine_03")
    shirt(o, .98, .60, .011)
    o.wrap("leder", "haut", lambda p: .021 + .004 * smooth(.006, 0, np.abs(np.abs(p[:, 0]) - .035)), lambda p: np.minimum.reduce([p[:, 1] - .95, 1.46 - p[:, 1], .20 - np.abs(p[:, 0])]))
    for a in np.linspace(-150, 150, 9):                                                                      # Schoß aus Lederlappen
        R = rot(0, a)
        c = A(0, .925, -.02) + R @ A(0, 0, .128)
        o.add("leder", box(c, (.052, .110, .006), R @ rot(-13), .005), "pelvis")
    trousers(o, .40, .010)
    g = np.random.default_rng(8)                                                                             # Federmantel nur links
    for row in range(5):
        for i in range(10):
            a = np.radians(-150 + i * 33 + g.uniform(-7, 7) + row * 15)
            out = A(np.sin(a), 0, np.cos(a))
            at = J["upperarm_l"] + A(.075 - .035 * (4 - row) + .01, .085 - .012 * row, .01) + out * A(.030, 0, .035 + .009 * row)
            d = unit(out * A(.45, 0, .75) + A(.35 + .05 * row, -.75 - .07 * row, 0))
            sd = unit(np.cross(d, unit(out + A(.2, .8, 0))))
            l = g.uniform(.12, .19)
            o.add("feder", slab([(0, -.010), (l * .45, -.027), (l * .85, -.016), (l, 0), (l * .85, .016), (l * .45, .027), (0, .010)], at, d, sd, .0055), "upperarm_l" if row > 1 else "clavicle_l")
    q0, q1 = A(-.13, 1.52, -.20), A(.10, 1.08, -.165)                                                        # Köcher
    ax = unit(q0 - q1)
    o.add("leder", cut(cap(q1, q0 + ax * .06, .046, .058), (q0, ax)), "spine_03")
    for t in (.12, .5, .93):
        c = q1 + (q0 - q1) * t; u = unit(np.cross(ax, A(0, 0, 1))); w = np.cross(ax, u)
        o.add("eisen" if t > .9 else "leder", tube([c + (u * np.cos(a) + w * np.sin(a)) * (.050 + .012 * t) for a in np.linspace(0, 2 * np.pi, 11)], [.007] * 3, 20), "spine_03")
    for i in range(6):
        d = (u * np.cos(i * 1.05) + w * np.sin(i * 1.05)) * (.030 if i else 0)
        e = q0 + d + ax * g.uniform(.13, .18)
        o.add("holz", cap(q0 + d - ax * .05, e, .0055), "spine_03")
        for k in range(3):
            f = np.cos(k * 2.09) * u + np.sin(k * 2.09) * w
            o.add("feder", slab([(0, 0), (.02, .024), (.065, .022), (.075, 0)], e - ax * .075, ax, f, .004), "spine_03")
    strap(o, (.78, .62, 0), .017, .030, at=.06)
    sash(o, 1.02, .118, w=.026, tilt=.08)
    bracer(o, .50, .72, "leder", .014)
    boots(o, "leder", .52)
    shoes(o)
    return o.part_legs().mesh(), B, st, dress(A(.45, .345, .29), A(.085, .06, .05), cloth=A(.15, .145, .13), cape=A(.17, .055, .042)), 8000, cloth_weights(.98)


def firekeeper(w):
    """Firekeeper: trägt Glut im Eisenkorb auf dem Rücken. Kopftuch, bodenlange Lederschürze, verkohlte Unterarme mit Glutrissen."""
    o, B, st = start(None, (-1.05, -.02, -.56))
    J = B.J
    folk(o, w, 1.02, 1.0, .95, .92, fs=1.03, hs=1.06)
    h = top(o)
    scarf(o)
    if not w:
        beard(o, .10, 1.06, 5, 38)
    strands(o, [h + A(.066, .03, .045), h + A(.080, -.02, .046), h + A(.072, -.07, .050), h + A(.064, -.11, .05)], 5, .006, 4, spread=.006)
    shirt(o, .98, .47, .013)
    o.add("stoff", skirt(1.10, .10, .125, .245, (0, -.02), .9, 10, .020, .08, .007, .7))
    o.wrap("leder", "haut", .026, lambda p: np.minimum.reduce([p[:, 1] - 1.0, 1.40 - p[:, 1], .125 - np.abs(p[:, 0]) - .25 * np.maximum(p[:, 1] - 1.25, 0), p[:, 2] - .02]))
    o.wrap("schurz", "stoff", .012, lambda p: np.minimum.reduce([.115 + .10 * (1.08 - p[:, 1]) - np.abs(p[:, 0]), p[:, 1] - .24 - .03 * noise(p, 22), p[:, 2] - .01, 1.12 - p[:, 1]]))
    strap(o, (.86, .5, 0), .014, .030, y0=1.3, at=.12); strap(o, (-.86, .5, 0), .014, .030, y0=1.3, at=.12)
    sash(o, 1.08, .125, w=.028)
    c = J["spine_03"] + A(0, -.02, -.285)                                                                    # Glutkorb
    ring = lambda y, r, t=.0105: o.add("eisen", tube([c + A(np.sin(a) * r, y, np.cos(a) * r) for a in np.linspace(0, 2 * np.pi, 13)], [t] * 3, 24), "spine_03")
    for y, r in ((-.20, .085), (-.05, .120), (.10, .125), (.21, .105)):
        ring(y, r, .013 if y == .10 else .0105)
    for a in np.arange(9) * 2 * np.pi / 9:
        q = lambda r, y: c + A(np.sin(a) * r, y, np.cos(a) * r)
        o.add("eisen", tube([q(.02, -.23), q(.085, -.20), q(.122, -.05), q(.127, .10), q(.105, .21), q(.03, .30)], [.0085] * 3, 18), "spine_03")
    ring(.335, .028, .008)
    o.add("eisen", ell(c + A(0, .30, 0), (.036, .014, .036)), "spine_03")
    r = np.random.default_rng(3)
    for i in range(44):
        a, k = r.uniform(0, 6.28), r.uniform(0, 1) ** .5
        o.add("glut" if i % 3 else "kohle", ell(c + A(np.sin(a) * .085 * k, r.uniform(-.19, .10), np.cos(a) * .085 * k), A(1, .8, 1) * r.uniform(.026, .042), rot(*r.uniform(0, 90, 3))), "spine_03")
    o.add("holz", box(c + A(0, .02, .135), (.105, .20, .010)), "spine_03")
    for sd in (1, -1):                                                                                       # Zange am Gürtel
        o.add("eisen", tube([A(-.175, 1.04, .06), A(-.20 + sd * .012, .92, .075), A(-.21 - sd * .010, .80, .085), A(-.215 + sd * .008, .70, .09)], [.0075, .0085, .007, .006], 10), "pelvis")
    boots(o, "leder", .35)
    shoes(o)
    pt = dress(A(.42, .315, .255), A(.23, .10, .05), cloth=A(.135, .115, .105), cape=A(.19, .075, .05), char=lambda p: smooth(.50, .70, np.abs(p[:, 0])), ember=1.)
    def paint(P, N, mat, cur):
        return pt(P, N, np.where(mat == "schurz", "leder", mat), cur)
    def cloth(v, mat, W, b):
        return cloth_weights(1.06)(v, np.where(mat == "schurz", "stoff", mat), W, b)
    return o.part_legs().mesh(), B, st, paint, 9000, cloth


def glutton(w):
    """Glutton: Wanst über dem Gürtel, fleckige Schürze, Kessel auf dem Rücken, Kelle und Hackbeil am Gurt."""
    o, B, st = start({"thigh_l": 1.12, "thigh_r": 1.12, "upperarm_l": 1.1, "upperarm_r": 1.1, "neck_01": .96}, (-1.05, -.02, -.52), (1.05, 1.92, .44))
    J = B.J
    folk(o, w, 1.21, 1.02, 1.0, 1.22, 1.05, 1.12, 1.08, 1.2, nose=1.3, fat=1.0)
    o.add("haut", ell(J["spine_01"] + A(0, .035, .085), (.205, .200, .185)), k=.05)
    o.add("haut", ell(J["spine_01"] + A(0, -.06, .095), (.195, .12, .165)), k=.05)
    h = top(o)
    if w:
        scarf(o)
    else:
        beard(o, .035, 1.08, 12, 30, 1.25)
        o.wrap("leder", "haut", lambda p: .012 + .003 * noise(p, 30), lambda p: np.minimum((p - h) @ unit(A(0, .90, -.43)) - .022, p[:, 1] - h[1] + .10), "Head")    # Lederkappe
    shirt(o, .98, .44, .012, 1.47)
    trousers(o, .26)
    o.wrap("schurz", "haut", lambda p: .025 + .004 * np.sin(p[:, 0] * 60 + 6 * noise(p, 6)), lambda p: np.minimum.reduce([p[:, 1] - .95, 1.36 - p[:, 1], .185 - np.abs(p[:, 0]) - .35 * np.maximum(p[:, 1] - 1.2, 0), p[:, 2] + .01]))
    o.add("schurz", cape(1.02, .42, .20, .19, [(0, .235), (.7, .255), (.98, .285), (1.1, .290)], .10, 4, .012, .06, .008, 2., 0, 1), None)
    strap(o, (.92, .39, 0), .018, .028, at=.07); strap(o, (-.92, .39, 0), .018, .028, at=.07)
    belt(o, 1.0, .026, .034, .0, False)
    c = J["spine_03"] + A(0, -.05, -.275)                                                                    # Kessel, Öffnung nach hinten
    R = rot(-80)
    k = cut(ell(c, (.185, .175, .185), R), (c + A(0, .02, -.095), (0, .17, -1)))
    o.add("eisen", (k[0], k[1], lambda p: np.maximum(k[2](p), -(np.linalg.norm((p - c) / A(.17, .17, .16), axis=-1) - 1) * .16)), "spine_03", bump=lambda p: fbm(p, 20, 2) * .002)
    w = c + A(0, .017, -.098)
    o.add("eisen", tube([w + A(np.sin(a) * .158, np.cos(a) * .156, .0 + .02 * np.cos(a)) for a in np.linspace(0, 2 * np.pi, 15)], [.012] * 3, 30), "spine_03", k=.004)
    o.add("eisen", tube([w + A(-.165, 0, 0), w + A(-.13, .15, -.03), w + A(0, .215, -.035), w + A(.13, .15, -.03), w + A(.165, 0, 0)], [.0075] * 3, 18), "spine_03")
    a = A(.235, 1.0, .09)                                                                                    # Kelle, Hackbeil
    o.add("holz", tube([a, a + A(.02, -.12, .02), a + A(.03, -.22, .03)], [.009, .008, .008], 8), "pelvis")
    o.add("eisen", hollow(cut(ell(a + A(.032, -.255, .055), (.040, .038, .040)), (a + A(0, -.245, 0), (0, 1, .2))), .004), "pelvis")
    a = A(-.235, .99, .08)
    o.add("holz", cap(a, a + A(-.012, -.10, .02), .013), "pelvis")
    o.add("eisen", slab([(0, -.03), (.15, -.045), (.155, .05), (.0, .045)], a + A(-.014, -.10, .02), (-.08, -1, .12), (0, .1, 1), .006), "pelvis")
    boots(o, "leder", .30)
    shoes(o)
    pt = dress(A(.47, .33, .265), A(.12, .075, .05), cloth=A(.19, .165, .135), cape=A(.13, .12, .105), blood=lambda p: np.maximum(ball(p, (.04, .82, .30), .17), ball(p, (-.08, 1.12, .28), .11)) * .85)
    def paint(P, N, mat, cur):
        m = mat == "schurz"
        col, rough, met, glow = pt(P, N, np.where(m, "umhang", mat), cur)
        i = m & (col[:, 0] < col[:, 1] * 4)
        col[i] = A(.27, .235, .19) * (1 + .5 * fbm(P[i], 10, 4) + .4 * (noise(P[i] * A(1, .15, 1), 230) - .5))[:, None]
        st = smooth(.05, .45, fbm(P * A(1, .6, 1) + 8, 8, 3)) * m                                          # Fett und Ruß
        col = col + (A(.09, .055, .04) - col) * (st * .75)[:, None]
        return col, rough, met, glow
    def cloth(v, mat, W, b):
        return cloth_weights(.99)(v, np.where((mat == "schurz") & (v[:, 1] < .95), "stoff", mat), W, b)
    return o.part_legs().mesh(), B, st, paint, 8500, cloth


def widow(w):
    """Fearful: Trauernde unter schwarzem Schleier, hochgeschlossenes Kleid, Knochen-Amulette und Glöckchen gegen das Dunkel."""
    o, B, st = start({"neck_01": 1.04})
    J = B.J
    folk(o, w, .85, .90, .87, .85, .95, .92, 1.03, .9, .5, .9)
    h = top(o)
    o.wrap("haar", "haut", .012, lambda p: (p - h) @ unit(A(0, .62, -.78)) - .012, "Head")
    if not w:
        beard(o, .07, 1.03, 8, 30)
    shirt(o, 1.0, .70, .011, 1.555)
    o.add("stoff", skirt(1.13, .02, .115, .315, (0, -.03), .95, 12, .020, .05, .007, 3.7))
    o.add("stoff", skirt(1.10, .62, .125, .235, (0, -.02), .92, 9, .018, .12, .007, 1.7))
    # Schleier: über den Kopf, seitlich und hinten bis zur Hüfte, vorn offen
    o.add("umhang", hollow(cut(ell(h + A(0, .012, -.018), (.103, .130, .124)), (h + A(0, -.03, 0), (0, -1, -.1))), .006), "Head")
    o.add("umhang", skirt(h[1] + .01, .84, .104, .285, (0, -.025), .92, 9, .024, .16, .007, 6.3, (0, 41)), None)
    o.carve("umhang", ell(h + A(0, -.030, .100), (.070, .098, .085)), k=.012)
    for i in range(11):                                                                                      # Dornenreif hält ihn
        a = 2 * np.pi * i / 11
        p = h + A(np.sin(a) * .100, .070 + .014 * np.cos(a), np.cos(a) * .118 - .018)
        o.add("eisen", tube([p, p + A(np.sin(a) * .012, .030, np.cos(a) * .012)], [.008, .001], 4), "Head", k=.003)
    o.add("eisen", tube([h + A(np.sin(a) * .102, .068 + .014 * np.cos(a), np.cos(a) * .120 - .018) for a in np.linspace(0, 2 * np.pi, 13)], [.0062] * 3, 26), "Head", k=.003)
    r = np.random.default_rng(2)
    for y, z, w in ((1.335, .125, .085), (1.235, .130, .105)):                                                # zwei Schnüre mit Amuletten
        P = [A(-w, 1.47, .085), A(-w * .7, (1.47 + y) / 2 - .02, z + .005), A(0, y, z + .010), A(w * .7, (1.47 + y) / 2 - .02, z + .005), A(w, 1.47, .085)]
        o.add("seil", tube(P, [.005] * 3, 18), "spine_03")
        c = spline(P, 9)
        for i in range(1, 8):
            p = c[i] + A(0, -.022, .006)
            if i % 3 == 1:
                o.add("knochen", tube([p + A(0, .018, 0), p, p - A(.004, .042, 0)], [.008, .009, .001], 6), "spine_03")
            elif i % 3 == 2:
                o.add("knochen", ell(p, (.013, .016, .009)), "spine_03")
            else:
                o.add("eisen", ell(p, (.012, .014, .012)), "spine_03")
    s = A(0, 1.195, .150)                                                                                     # Vogelschädel in der Mitte
    o.add("knochen", ell(s, (.024, .024, .022)), "spine_02"); o.add("knochen", tube([s, s + A(0, -.035, .018), s + A(0, -.075, .012)], [.018, .011, .001], 7), "spine_02", k=.008)
    o.carve("knochen", ell(s + A(.013, .002, .016), (.008, .008, .012)), m=True)
    sash(o, 1.10, .116, squash=.93, w=.022)
    for i, x in enumerate((-.10, -.05, .06, .115)):
        l = (.16, .24, .20, .13)[i]
        z = .135 - x * x * 2
        o.add("seil", tube([A(x, 1.06, z), A(x * 1.1, 1.06 - l * .5, z + .03), A(x * 1.2, 1.06 - l, z + .055)], [.004] * 3, 7), "pelvis")
        o.add("eisen" if i % 2 else "knochen", ell((x * 1.2, 1.045 - l, z + .058), (.015, .020, .015)), "pelvis")
    boots(o, "leder", .2)
    shoes(o)
    return o.part_legs().mesh(), B, st, dress(A(.52, .43, .37), A(.075, .06, .055), cloth=A(.085, .078, .082), cape=A(.062, .058, .064), dirt=.8), 8000, veil


def runner(w):
    """Swift: Bote. Sehnig, kurzer Kittel, lange flatternde Schalenden, gewickelte Beine, Tasche mit Schriftrollen."""
    o, B, st = start({"thigh_l": 1.0, "calf_l": 1.04, "calf_r": 1.04, "foot_l": 1.04, "foot_r": 1.04})
    J = B.J
    folk(o, w, .88, .92, 1.0, .82, .95, .95, 1.04, .9, .5)
    h = top(o)
    if w:
        combed(o, 1.02, 5); braid(o, .20, .0, 6)
    else:
        crop(o, 1.05, back=-.03)
    shirt(o, .98, .33, .012)
    o.add("stoff", skirt(1.05, .74, .125, .185, (0, -.02), .90, 9, .014, .10, .008, 3.1, (0, 7)))
    sash(o, 1.03, .126, w=.030, mat="umhang", tilt=-.10)
    for q in (0, 1):                                                                                        # Schal, zweimal um den Hals
        o.add("umhang", tube([J["neck_01"] + A(np.sin(a) * (.092 + q * .012), .050 - q * .038 + .012 * np.cos(a + q), np.cos(a) * (.098 + q * .014) - .004) for a in np.linspace(0, 2 * np.pi, 13)], [.024, .028, .024], 24),
              "neck_01", k=.012, bump=lambda p: .005 * np.sin(np.arctan2(p[..., 0], p[..., 2]) * 11 + p[..., 1] * 90))
    for x, l, sd in ((-.055, .62, 1.), (.045, .82, 4.)):                                                     # lange Enden über den Rücken
        o.add("umhang", cape(1.52, 1.52 - l, .036, .062, [(1.52 - l, -.27), (1.2, -.20), (1.42, -.155), (1.52, -.095)], .010, 3, .014, .12, .007, sd, x, -1), None)
    o.wrap("binde", "haut", lambda p: .006 + .005 * (((p[:, 1] + p[:, 0] * .4) * 22) % 1), lambda p: np.minimum(.56 - p[:, 1] - .03 * noise(p, 20), p[:, 1] - .09))
    trousers(o, .50, .010)
    bracer(o, .56, .72, "binde", .006, 26)
    strap(o, (.80, .60, 0), .015, .026, at=.05)
    b = A(-.185, .97, .02)                                                                                   # Tasche mit Rollen
    o.add("leder", box(b, (.040, .085, .100), rot(0, 0, 6), .014), "pelvis", k=.006)
    o.add("leder", box(b + A(-.010, .035, 0), (.040, .055, .104), rot(0, 0, 6), .012), "pelvis")
    for z in (-.05, .0, .045):
        o.add("binde", cap(b + A(.0, .06, z), b + A(-.01, .15 - abs(z) * .4, z * 1.2), .016), "pelvis")
    shoes(o, .94)
    return o.part_legs().mesh(), B, st, dress(A(.44, .335, .275), A(.13, .085, .055) if w else A(.10, .08, .065), cloth=A(.165, .15, .13), cape=A(.20, .05, .038)), 6500, runner_cloth


def runner_cloth(v, mat, W, b):
    """Schalenden folgen dem Rücken, nicht den Beinen."""
    keep = (mat == "umhang") & (v[:, 1] > 1.40)
    old = W[keep].copy()
    W = cloth_weights(1.02)(v, mat, W, b)
    W[keep] = old
    return W


def builder(w):
    """Diligent: Handwerker. Balken und Bretter auf dem Rücken, hochgekrempelte Ärmel, Werkzeug rundum am Gürtel."""
    o, B, st = start(None, (-1.05, -.02, -.44), (1.05, 2.06, .42))
    J = B.J
    folk(o, w, 1.02, 1.04, .97, .94, 1.0, 1.05)
    h = top(o)
    if w:
        combed(o); bun(o)
    else:
        crop(o, 1.06, back=-.015); beard(o, .06, 1.06, 6, 34)
    o.wrap("leder", "haut", .013, lambda p: .013 - np.abs((p - h - A(0, .040, 0)) @ unit(A(0, 1, -.15))), "Head")   # Stirnband
    shirt(o, .98, .40, .013)
    for sd in (1, -1):                                                                                       # gekrempelte Ärmel
        o.add("stoff", tube([A(sd * .405, 1.441 + np.cos(a) * .056, -.069 + np.sin(a) * .056) for a in np.linspace(0, 2 * np.pi, 11)], [.015] * 3, 18), "upperarm_l" if sd > 0 else "upperarm_r", k=.006)
    trousers(o, .32)
    o.wrap("leder", "haut", .026, lambda p: np.minimum.reduce([p[:, 1] - .98, 1.38 - p[:, 1], .130 - np.abs(p[:, 0]) - .2 * np.maximum(p[:, 1] - 1.2, 0), p[:, 2] - .02]))
    o.add("leder", cape(1.02, .56, .135, .140, [(0, .165), (.8, .160), (1.02, .145)], .05, 3, .008, .03, .008, 2., 0, 1), "pelvis")
    strap(o, (.92, .39, 0), .016, .030, at=.08); strap(o, (-.92, .39, 0), .016, .030, at=.08)
    sash(o, 1.01, .140, w=.030, t=.022)
    g = np.random.default_rng(12)
    S = "spine_03"
    bark = lambda p: .008 * (noise(p, 34) - .5)
    for x, y0, y1, hw, hd, tl in ((-.10, 1.00, 1.86, .042, .014, 5), (-.01, .94, 1.96, .040, .016, -3), (.075, 1.02, 1.80, .036, .013, -8)):   # Bretter
        c = A(x, (y0 + y1) / 2, -.185 - .02 * (x > 0))
        o.add("holz", box(c, (hw, (y1 - y0) / 2, hd), rot(4, 0, tl), .004), S, bump=bark)
    o.add("holz", tube([A(-.21, 1.10, -.235), A(.0, 1.46, -.245), A(.20, 1.84, -.24)], [.034, .032, .029], 9), S, bump=bark)
    for y in (1.18, 1.42):                                                                                   # Verschnürung
        o.add("seil", tube([A(-.165, y, -.165), A(-.10, y + .01, -.235), A(.0, y, -.262), A(.09, y + .01, -.235), A(.135, y, -.165)], [.010] * 3, 18), S, bump=lambda p: .003 * np.sin((p[..., 0] + p[..., 1] * 2) * 260))
    a = A(-.185, 1.00, .045)                                                                                 # Hammer
    o.add("holz", cap(a + A(0, .05, 0), a + A(-.015, -.20, .02), .011), "pelvis"); o.add("eisen", box(a + A(.0, .062, 0), (.020, .020, .052), rot(0, 0, 4)), "pelvis")
    a = A(.190, .98, .02)                                                                                    # Säge
    o.add("holz", box(a + A(0, .02, 0), (.011, .045, .030), rot(0, 0, -5), .008), "pelvis")
    o.add("eisen", slab([(0, -.034), (.30, -.012), (.30, .012), (0, .038)], a + A(.004, -.02, 0), (.09, -1, 0), (0, 0, 1), .0045), "pelvis")
    for x in (-.075, -.040, .060):                                                                           # Meißel vorn
        o.add("holz", cap((x, 1.045, .140), (x, 1.085, .138), .010), "pelvis"); o.add("leder", cap((x, .95, .150), (x, 1.035, .142), .013), "pelvis")
    boots(o, "leder", .36)
    shoes(o)
    return o.part_legs().mesh(), B, st, dress(A(.45, .335, .27), A(.19, .115, .07) if w else A(.13, .10, .08), cloth=A(.175, .16, .14)), 7500, cloth_weights(.98)


def ascetic(w):
    """Frugal: Asket. Geflickter Sack statt Kleid, Strick als Gürtel, Holzschale, Deckenrolle quer über dem Rücken, barfuß."""
    o, B, st = start()
    J = B.J
    folk(o, w, .84, .88, .88, .80, .95, .94, 1.04, .92, .9)
    h = top(o)
    if w:
        o.wrap("haar", "haut", lambda p: .005 + .004 * noise(p, 90), lambda p: np.minimum((p - h) @ unit(A(0, .78, -.62)) - .010, p[:, 1] - h[1] + .06), "Head")   # geschoren
    else:
        beard(o, .19, 1.04, 13, 38, .9)
        o.wrap("haar", "haut", .010, lambda p: np.minimum.reduce([.026 - np.abs((p - h)[:, 1] - .018), .05 - (p - h)[:, 2]]), "Head")                            # Haarkranz
    o.add("stoff", skirt(1.12, .22, .118, .215, (0, -.02), .9, 8, .016, .14, .008, 1.9))
    shirt(o, 1.0, .40, .016, 1.52)
    o.roughen("stoff", lambda p: .0045 * (smooth(.10, .16, cells(p, 6.5, 9)) - .5))                            # Flicken
    for i in range(3):                                                                                       # Strick
        o.add("seil", tube([A(np.sin(a) * .118, 1.075 + i * .018 + .010 * np.sin(a * 2 + i), np.cos(a) * .108 - .02) for a in np.linspace(0, 2 * np.pi, 13)], [.0115] * 3, 26), "pelvis", bump=lambda p: .003 * np.sin((p[..., 0] + p[..., 1] * 2 + p[..., 2]) * 250))
    for x, l in ((.045, .36), (.070, .28)):
        o.add("seil", tube([A(x, 1.09, .095), A(x * 1.1, 1.09 - l * .5, .135), A(x * 1.2, 1.09 - l, .165)], [.010, .010, .014], 9), "pelvis")
    o.add("holz", hollow(cut(ell((-.135, .96, .100), (.062, .050, .062)), ((-.135, .972, .100), (-.2, 1, .3))), .0045), "pelvis")    # Schale
    c, ax = J["spine_03"] + A(0, .03, -.185), unit(A(1, .28, 0))                                             # Deckenrolle
    o.add("umhang", cap(c - ax * .235, c + ax * .235, .070), "spine_03", bump=lambda p: .005 * np.sin(np.arctan2(p[..., 1] - c[1], p[..., 2] - c[2]) * 9 + 12 * noise(p, 7)))
    for sd in (1, -1):
        q = c + ax * sd * .13
        o.add("seil", tube([q + A(0, np.cos(a) * .078, np.sin(a) * .078) for a in np.linspace(0, 2 * np.pi, 11)], [.0085] * 3, 18), "spine_03")
    strap(o, (.86, .51, 0), .010, .026, "seil", at=.06)
    return o.part_legs().mesh(), B, st, dress(A(.43, .33, .27), A(.24, .22, .20), cloth=A(.20, .175, .145), cape=A(.115, .105, .10), dirt=.9), 6500, cloth_weights(1.06)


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
        trousers(o, .34, .014)
    o.add("umhang", skirt(1.545, 1.33, .090, .215, (0, -.015), .85, 7, .018, .09, .010, 2.0), "spine_03")
    return o.part_legs().mesh(), B, st, dress(A(.50, .385, .315), A(.21, .12, .065) if w else A(.14, .10, .07), cloth=A(.185, .16, .135), cape=A(.15, .07, .052), dirt=.75), 5000, cloth_weights(1.08)


def veil(v, mat, W, b):
    """Kleid wie sonst; der Schleier folgt oben dem Kopf, dann dem Rücken."""
    keep = mat == "umhang"
    W = cloth_weights(1.08)(v, mat, W, b)
    y = v[keep, 1]
    a, c = smooth(1.50, 1.60, y), smooth(1.10, .90, y)
    w = np.zeros((keep.sum(), W.shape[1]))
    w[:, b.idx["Head"]] = a; w[:, b.idx["spine_03"]] = (1 - a) * (1 - c); w[:, b.idx["pelvis"]] = (1 - a) * c
    W[keep] = w
    return W


def rank(forged):
    """Aufsatz für jeden Körper: Proven = eine geschmiedete Schulterplatte; Emberforged = beide mit Dornen und ein Brusteisen, durch
    deren Risse die Glut bricht."""
    o, B, st = start(None, (-.62, .95, -.36), (.62, 1.95, .36), .0042)
    J = B.J
    pauldron(o, 1.16 if forged else 1.04, 4 if forged else 3, .15 if forged else 0, m=forged, lift=.040, bone="clavicle_l")
    c = J["spine_03"] + A(0, -.01, .125)
    if forged:
        o.add("eisen", ell(c, (.098, .125, .062)), "spine_03")
        for k in range(3):
            o.add("eisen", tube([c + A(np.sin(a) * (.100 - .012 * k), .055 - .055 * k, np.cos(a) * .064) for a in np.linspace(-1.5, 1.5, 9)], [.010] * 3, 16), "spine_03", k=.004)
        for sd in (1, -1):
            chain(o, [c + A(sd * .075, .085, .035), c + A(sd * .125, .150, .010), J["upperarm_l"] * A(sd, 1, 1) + A(-sd * .02, .085, .085)], "spine_03", 5, r=.016)
    base = dress(metal=A(.13, .13, .14) if forged else A(.30, .30, .31), dirt=0.)
    def paint(P, N, mat, cur):
        col, rough, met, glow = base(P, N, mat, cur)
        if forged:
            q = cells(P + .012 * np.stack([fbm(P + k, 30, 2) for k in range(3)], -1), 15)
            w = np.clip(.45 + .95 * fbm(P, 8, 3) + .25 * (mat == "eisen") * ball(P, c, .13), 0, 1) * (mat == "eisen")
            glow = smooth(.10 * w + 1e-4, .0, q) * smooth(.25, .6, w) * .8
            col = col * (1 - .7 * smooth(.35, .05, q))[:, None]
        return col, rough, met, glow
    return o.mesh(), B, st, paint, 3200 if forged else 900, None


# --- Wachausrüstung (Aufsatz für jeden Körper) -----------------------------------------------------------------------------
IRON2 = dict(metal=A(.17, .17, .18), dirt=0.)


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


KINDS = {"kraeftig": ox, "zaeh": veteran, "prediger": preacher, "kraenklich": shrouded, "schuetze": huntress, "feuerhueter": firekeeper,
         "vielfrass": glutton, "aengstlich": widow, "flink": runner, "fleissig": builder, "genuegsam": ascetic, "kind": child}
ALL = {f"{k}_{s}": (lambda f=f, s=s: f(s == "w")) for k, f in KINDS.items() for s in "mw"}
ALL.update(proven=lambda: rank(False), emberforged=lambda: rank(True), wachhelm=watch_helm, schild=watch_shield, lederwams=watch_vest)

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    os.makedirs(TEX, exist_ok=True)
    for name in sys.argv[1:] or ALL:
        hi, B, st, paint, tris, cloth = ALL[name]()
        export(name, hi, B, paint, tris, st, OUT, TEX, cloth)
