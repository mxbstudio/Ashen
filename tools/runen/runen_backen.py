"""Runensteine, Symbole und Siegelring backen. Braucht numpy, scipy, pillow.
python3 tools/runen/runen_backen.py  ->  assets/look/runen/   (3x3 Felder, Reihenfolge RuneData.ORDER)
Vorlage: docs/konzept/ki/runen.webp (Max' Midjourney-Bild, 24.12.), daraus die Steine; die Symbole sind ihren Motiven nachgezeichnet.
stein.webp   Farbe, A = Umriss des Steins
kerbe.png    R was am Stein glüht, G davon schon im Bild glühend, B Füllrichtung
symbol.png   R feiner Strich, G enger Schein, B weiter Schein
siegel.png   R Abstand zur Ringkerbe, G Bodenrisse, B verkohlter Fleck, A Umlauf 0..1"""
import os
import numpy as np
from PIL import Image, ImageDraw
from scipy.interpolate import splprep, splev
from scipy.ndimage import (gaussian_filter as blur, distance_transform_edt as edt, label, binary_fill_holes, binary_opening,
                           binary_closing)

ROOT = os.path.join(os.path.dirname(__file__), "../..")
OUT = os.path.join(ROOT, "assets/look/runen")
CELL = 256
SIGN = 384    # Feld eines Symbols, samt Rand für den Schein
PAD = 1.5     # so viel größer als das Symbol ist sein Feld
N = 1536      # Zeichenfläche der Symbole
SCRIPT = [    # Zeichen der Inschrift im Siegelring: Striche im Feld 0..1
    [[0.5, 0.0, 0.15, 0.5], [0.15, 0.5, 0.5, 1.0], [0.5, 1.0, 0.85, 0.5], [0.85, 0.5, 0.5, 0.0]],
    [[0.2, 1.0, 0.5, 0.0], [0.5, 0.0, 0.8, 1.0], [0.35, 0.5, 0.8, 0.5]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.5, 0.8, 0.5]],
    [[0.15, 0.0, 0.15, 1.0], [0.15, 0.2, 0.55, 0.0], [0.15, 0.55, 0.55, 0.35], [0.85, 0.0, 0.85, 1.0]],
    [[0.3, 0.0, 0.3, 1.0], [0.3, 0.2, 0.75, 0.45], [0.75, 0.45, 0.3, 0.7]],
    [[0.5, 0.25, 0.5, 1.0], [0.5, 0.25, 0.3, 0.0], [0.5, 0.25, 0.7, 0.0], [0.3, 1.0, 0.7, 1.0]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.0, 0.8, 0.0], [0.5, 0.35, 0.5, 1.0]],
    [[0.2, 0.0, 0.2, 1.0], [0.8, 0.0, 0.8, 1.0], [0.2, 0.25, 0.8, 0.75]],
    [[0.15, 0.0, 0.85, 1.0], [0.85, 0.0, 0.15, 1.0], [0.15, 0.0, 0.15, 1.0], [0.85, 0.0, 0.85, 1.0]],
]


def noise(rng, size, n, octaves=5):
    """Wolkenrauschen, Mittel 0, Streuung 1; size = größte Flecken in Bildanteilen. Kachelt."""
    out = np.zeros((n, n))
    for o in range(octaves):
        s = blur(rng.standard_normal((n, n)), size * n / 2 ** o / 2.5, mode="wrap")
        out += s / s.std() * 0.55 ** o
    return out / out.std()


def strokes(glyph, x, y, w, rng=None):
    """Abstand (innen > 0) zu den Meißelstrichen und Schreibrichtung. Striche: Keil mit gespreizten Enden."""
    d = np.full(x.shape, -9.0)
    order = np.zeros(x.shape)
    ln = [np.hypot(g[2] - g[0], g[3] - g[1]) for g in glyph]
    run = 0.0
    for g, l in zip(glyph, ln):
        a, b = np.array(g[:2]) - 0.5, np.array(g[2:]) - 0.5
        if rng is not None:
            a, b = a + rng.normal(0, 0.012, 2), b + rng.normal(0, 0.012, 2)
        u = (b - a) / l
        t = (x - a[0]) * u[0] + (y - a[1]) * u[1]
        q = np.abs(-(x - a[0]) * u[1] + (y - a[1]) * u[0])
        k = np.clip(t / l, 0, 1)
        wide = w * (1.0 - 0.34 * k + 0.75 * np.exp(-k * l / 0.045) * (1 - k) + 0.55 * np.exp(-(1 - k) * l / 0.05))
        s = np.minimum(wide - q, np.minimum(t, l - t) + w * 0.9 - q * 0.8)   # Enden schräg angeschnitten
        new = s > d
        d = np.where(new, s, d)
        order = np.where(new, (run + k * l) / sum(ln), order)
        run += l
    return d, order


def ember(rgb):
    """Wie stark ein Pixel im Bild glüht: 0..1"""
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    return np.clip((r - 0.46) / 0.22, 0, 1) * np.clip((r - b - 0.30) / 0.2, 0, 1)


def backdrop(sheet):
    """Helligkeit des Hintergrunds: glatte Fläche durch die Gassen zwischen den Steinen"""
    s = sheet.shape[0]
    y, x = np.mgrid[0:s, 0:s] / s * 2 - 1
    lum = blur(sheet.max(2), 3)
    gap = lambda v: (v < 0.045) | (np.abs(v - 0.347) < 0.012) | (np.abs(v - 0.657) < 0.012) | (v > 0.955)
    u = (x + 1) / 2, (y + 1) / 2
    on = gap(u[0]) | gap(u[1])
    f = np.stack([x ** a * y ** b for a in range(5) for b in range(5 - a)], -1)
    k = np.linalg.lstsq(f[on][::7], lum[on][::7], rcond=None)[0]
    return f @ k


def stone(sheet, ground, i):
    """Feld i freistellen (Hintergrund und Schlagschatten sind dunkler als der Stein), auf das Feld einpassen."""
    s = sheet.shape[0]
    cy, cx = int(s * [0.189, 0.504, 0.803][i // 3]), int(s * [0.194, 0.500, 0.803][i % 3])
    h = int(s * 0.160)
    cut = np.s_[max(cy - h, 0):cy + h, max(cx - h, 0):cx + h]
    im = sheet[cut]
    crown = i == 4
    lum = blur(im.max(2), 0.6 if crown else 1.2)
    m = lum - ground[cut] > 0.06
    if not crown:   # die Schattenseite ist so dunkel wie der Schlagschatten, aber rau
        raw = im.max(2)
        m = lum - ground[cut] > 0.042
        m |= np.sqrt(np.clip(blur(raw ** 2, 1.6) - blur(raw, 1.6) ** 2, 0, 1)) > 0.0125
        m = binary_fill_holes(binary_closing(m, iterations=4))
        m = binary_opening(m, iterations=6)
    lab, _ = label(m, np.ones((3, 3)))
    m = lab == np.bincount(lab.ravel())[1:].argmax() + 1
    m = edt(m) > 2.2 if not crown else m
    if crown:   # dünn: bekommt einen dunklen Saum, damit er auch klein lesbar bleibt
        m = edt(~m) < 1.6
    yy, xx = np.nonzero(m)
    side = max(np.ptp(yy), np.ptp(xx)) + 8
    y0, x0 = (yy.min() + yy.max() - side) // 2, (xx.min() + xx.max() - side) // 2
    im = np.pad(im, ((h, h), (h, h), (0, 0)), mode="edge")[y0 + h:y0 + h + side, x0 + h:x0 + h + side]
    m = np.pad(m, h)[y0 + h:y0 + h + side, x0 + h:x0 + h + side]
    fit = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((CELL, CELL), Image.LANCZOS)) / 255.0
    rgb, a = fit(im), fit(blur(m.astype(float), 0.7))
    if crown:
        rgb = np.clip(rgb * 1.25, 0, 1)
    lit = ember(rgb) * (i not in (7, 8))   # Rost und Knochen zählen nicht
    if i == 5:
        lit[:] = 0
    # Motive, die im Bild nicht glühen, glimmen im wachen Stein: Kranz, Kerze, Mondsichel, Sonne
    y, x = np.mgrid[0:CELL, 0:CELL] / CELL
    lu = rgb.mean(2)
    candle = (np.abs(x - 0.5) < 0.085) & (y > 0.27)
    more = np.zeros_like(lu)
    if crown:
        more = np.clip((blur(lu, 1.0) - 0.22) / 0.2, 0, 1) * 0.8
    elif i == 5:
        more = np.clip((lu - 0.42) / 0.15, 0, 1) * candle * np.clip((0.75 - y) / 0.35, 0, 1)
    elif i == 7:
        dark = blur((lu < 0.25).astype(float), 1.0) > 0.5
        lab, _ = label(dark & (np.hypot(x - 0.42, y - 0.5) < 0.36))
        dark = binary_closing(lab == np.bincount(lab.ravel())[1:].argmax() + 1, iterations=3)
        more = np.clip(1.2 - edt(dark) / 9.0, 0.12, 1) * blur(dark.astype(float), 0.8)
    elif i == 8:
        more = np.clip((blur(rgb[..., 0], 0.7) - 0.52) / 0.16, 0, 1) 
        lab, _ = label(more > 0.05)
        more *= lab == np.bincount(lab.ravel())[1:].argmax() + 1
    return np.dstack([rgb, a]), np.maximum(lit, more) * a, lit * a


# --- Symbole: feine Pinselstriche auf einer Zeichenfläche −1..1 (y nach unten) ----------------------------

class Pen:
    def __init__(self):
        self.im = Image.new("L", (N, N), 0)
        self.d = ImageDraw.Draw(self.im)

    def fill(self, p):
        self.d.polygon([tuple((np.array(q) / PAD * 0.92 + 1) * N / 2) for q in p], fill=255)

    def line(self, p, w, peak=0.5, thin=0.12):
        """Geschwungener Strich durch die Punkte p: läuft an beiden Enden fein aus, am breitesten (Halbmaß w) bei peak"""
        p = np.array(p, float)
        if len(p) < 30:
            u = np.r_[0, np.cumsum(np.hypot(*np.diff(p, axis=0).T))]
            p = np.stack(splev(np.linspace(0, 1, 90), splprep(p.T, u=u / u[-1], s=0, k=min(3, len(p) - 1))[0]), 1)
        k = np.linspace(0, 1, len(p))
        k = np.where(k < peak, k / max(peak, 1e-6), (1 - k) / max(1 - peak, 1e-6))
        n = np.gradient(p, axis=0)
        n = np.stack([-n[:, 1], n[:, 0]], 1) / (np.linalg.norm(n, axis=1, keepdims=True) + 1e-9)
        n *= (w * (thin + (1 - thin) * np.sin(np.clip(k, 0, 1) * np.pi / 2) ** 1.5))[:, None]
        self.fill(np.concatenate([p + n, (p - n)[::-1]]))

    def arc(self, c, r, a0, a1, w, peak=0.5, thin=0.12):
        a = np.radians(np.linspace(a0, a1, 160))
        self.line(np.stack([c[0] + np.cos(a) * r, c[1] + np.sin(a) * r], 1), w, peak, thin)

    def dot(self, c, r):
        a = np.linspace(0, 2 * np.pi, 60)
        self.fill(np.stack([c[0] + np.cos(a) * r, c[1] + np.sin(a) * r], 1))

    def spark(self, c, r, s=0.13):
        """vierzackiger Funke mit eingezogenen Seiten"""
        a = np.linspace(0, 2 * np.pi, 160)
        q = r / (np.abs(np.cos(a)) ** 0.5 + np.abs(np.sin(a)) ** 0.5) ** 2 * (1 + s)
        self.fill(np.stack([c[0] + np.cos(a) * q * 0.8, c[1] + np.sin(a) * q], 1))


def draw(i):
    p = Pen()
    turn = lambda q, a: [(x * np.cos(a) - y * np.sin(a), x * np.sin(a) + y * np.cos(a)) for x, y in q]
    HAIR, BODY = 0.010, 0.027
    if i == 0:      # Ember: Raute aus vier Schwüngen, die sich an den Spitzen kreuzen, darin die Flamme
        for k in range(4):
            a = k * np.pi / 2
            p.line(turn([(-.09, -1.04), (.40, -.42), (1.04, .09)], a), BODY, .45)
            p.line(turn([(.0, -.72), (.24, -.24), (.72, .0)], a), HAIR)
        p.line([(.02, .34), (-.17, .10), (-.05, -.13), (.05, -.38)], BODY, .35)
        p.line([(.02, .34), (.18, .12), (.10, -.06)], BODY * .8, .35)
    elif i == 1:    # Swift: gebogene Klinge aus zwei Schwüngen, dahinter der Luftzug
        p.line([(-.62, .86), (-.10, .42), (.36, -.16), (.66, -1.0)], BODY * 1.15, .55)
        p.line([(-.30, .92), (.28, .52), (.62, -.10), (.66, -1.0)], BODY * .8, .4)
        p.line([(-.36, .80), (.12, .42), (.46, -.14), (.60, -.66)], HAIR)
        for x, y, l, w in ((-.70, .42, .95, .020), (-.78, .10, .80, .015), (-.70, -.24, .55, .012)):
            p.line([(x, y), (x + l * .45, y - l * .36), (x + l * .78, y - l * .92)], w, .7)
    elif i == 2:    # Stone: sechs Kanten, die übereinander hinausschießen, innerer Kristall
        for k in range(6):
            a = k * np.pi / 3
            p.line(turn([(-.62, -.80), (0, -.82), (.56, -.80)], a), BODY, .4)
            p.line(turn([(-.27, -.44), (0, -.455), (.27, -.44)], a), HAIR * 1.2)
            if k % 2:
                p.line(turn([(0, -.10), (0, -.30), (0, -.70)], a), HAIR * 1.3, .2)
        p.spark((0, 0), .17)
    elif i == 3:    # Echo: drei fallende Kettenringe in den offenen Flanken einer Glocke, außen verklingt der Schlag
        p.line([(0, -1.06), (0, -.85), (0, -.68)], HAIR * 1.3, .9)
        for y, r, w in ((-.36, .31, BODY), (.20, .22, BODY * .8), (.61, .155, BODY * .65)):
            p.arc((0, y), r, 100, 445, w, .5, .25)
        p.line([(0, .80), (0, .90), (0, 1.06)], HAIR * 1.4, .2)
        for s in (-1, 1):
            p.line([(s * .20, -.80), (s * .47, -.42), (s * .56, .28), (s * .98, .80)], BODY * .9, .6)
            p.line([(s * .44, -.74), (s * .66, -.30), (s * .75, .20), (s * 1.06, .56)], .017, .5)
            p.line([(s * .70, -.62), (s * .86, -.24), (s * .94, .12)], .011, .5)
    elif i == 4:    # Thorn: drei verschlungene Ranken mit gebogenen Dornen
        a = np.linspace(0, 2 * np.pi, 500)
        for ph, w in ((0, .022), (2.1, .016), (4.2, .011)):
            r = .64 + .062 * np.sin(a * 7 + ph * 2) + .018 * np.sin(a * 3 + ph)
            p.line(np.stack([np.cos(a) * r, np.sin(a) * r], 1), w, .5, .45)
        for k in range(13):
            b = 2 * np.pi * k / 13
            s = 1 if k % 3 else -1
            l = (1.06, .93, .99)[k % 3]
            p.line([(np.cos(b + s * o) * r, np.sin(b + s * o) * r) for o, r in ((0, .62), (.05, .78), (.20, l))], .027, .12, .05)
            if k % 2:
                p.line([(np.cos(b + o) * r, np.sin(b + o) * r) for o, r in ((.2, .64), (.25, .54), (.36, .44))], .016, .12, .05)
    elif i == 5:    # Wick: schlanke Flamme über dem Docht, tropfendes Wachs, seitlich zwei Knochen
        p.line([(0, -.18), (-.22, -.42), (-.07, -.72), (.03, -1.08)], BODY, .35)
        p.line([(0, -.18), (.20, -.38), (.13, -.60), (.03, -1.08)], BODY * .75, .3)
        p.line([(0, -.42), (.01, -.28), (0, -.02)], HAIR * 1.3, .5)
        p.line([(-.17, .02), (0, .07), (.17, .0)], HAIR * 1.4)
        p.line([(-.17, .0), (-.155, .45), (-.18, .98)], BODY * .7, .3)
        p.line([(.17, -.02), (.16, .30), (.175, .74)], BODY * .7, .3)
        p.line([(.03, .16), (.02, .36), (.03, .60)], HAIR * 1.3, .8)
        for s in (-1, 1):
            p.line([(s * .66, -.66), (s * .52, .0), (s * .66, .70)], BODY * .7, .5, .35)
            for y in (-1, 1):
                p.line([(s * .655, y * .62), (s * .66, y * .78), (s * .80, y * .84)], .024, .4)
                p.line([(s * .655, y * .62), (s * .60, y * .78), (s * .47, y * .82)], .024, .4)
    elif i == 6:    # Watch: Spitzbogen, darin das gesenkte Schwert
        for s in (-1, 1):
            p.line([(s * .62, .98), (s * .64, .10), (s * .44, -.56), (s * -.05, -1.05)], BODY, .4)
            p.line([(s * .50, .86), (s * .51, .12), (s * .35, -.44), (0, -.83)], HAIR, .5)
            p.line([(s * .86, 1.0), (s * .55, .97), (s * .26, .99)], HAIR * 1.4)
            p.line([(0, -.20), (s * .16, -.19), (s * .31, -.29)], .024, .2)
        p.line([(0, -.24), (0, .20), (0, .96)], BODY * 1.1, .12)
        p.line([(0, -.24), (0, -.34), (0, -.46)], .020, .5, .6)
        p.dot((0, -.52), .042)
    elif i == 7:    # Night: Sichel aus zwei Schwüngen, Schraffur im Schatten, fallende Tropfen
        p.arc((-.04, 0), .94, 52, 312, BODY * 1.2, .5)
        p.arc((.20, -.03), .74, 60, 306, HAIR * 1.6, .5)
        for k in range(9):
            a = np.radians(118 + k * 15.5)
            o, q = np.array([-.04 + np.cos(a) * .88, np.sin(a) * .88]), np.array([.20 + np.cos(a + .1) * .80, -.03 + np.sin(a + .1) * .80])
            p.line([o, (o + q) / 2 + [.0, .02], o + (q - o) * (.9 if k % 2 else .55)], .011, .1)
        p.arc((-.04, 0), .94, -40, 44, .010)
        for k, q in enumerate((.050, .036, .026, .018)):
            p.dot((.34 + k * .035, -.34 + k * .23), q)
    else:           # Dawn: offener Ring, gewundene Strahlen, jeder dritte lang
        p.arc((0, 0), .33, -70, 262, BODY * .8, .5, .2)
        p.arc((0, 0), .22, 110, 420, HAIR, .5)
        for k in range(18):
            a = 2 * np.pi * k / 18 - np.pi / 2
            l = (1.06, .70, .82)[k % 3]
            f = np.linspace(0, 1, 40)
            r, w = .42 + (l - .42) * f, a + .13 * np.sin(f * np.pi * 1.7) * (0.4 + f * .5)
            p.line(np.stack([np.cos(w) * r, np.sin(w) * r], 1), (.030, .014, .021)[k % 3], .22, .05)
    return np.asarray(p.im) / 255.0


def symbol(i):
    """Strich, enger und weiter Schein. Alles weich vorgerechnet, damit im Spiel keine Kante flimmert."""
    m = draw(i)
    k = N // SIGN
    m = m.reshape(SIGN, k, SIGN, k).mean((1, 3))
    near, far = blur(m, SIGN * 0.011), blur(m, SIGN * 0.040)
    return np.dstack([blur(m, 0.5), near / 0.55, far / 0.32])


def seal():
    n = 1024
    y, x = np.mgrid[0:n, 0:n] / n * 2 - 1 + 1 / n
    rng = np.random.default_rng(7)
    warp = noise(rng, 0.10, n) * 0.006
    r = np.hypot(x, y) + warp
    a = np.arctan2(y, x) / (2 * np.pi) + 0.5
    d = np.full((n, n), -9.0)
    # zwei geschlagene Ringe, Breite schwankt, stellenweise abgerissen
    gap = noise(rng, 0.22, n, 3)
    for rad, w, cut in ((0.655, 0.0095, 1.25), (0.50, 0.0062, 0.7), (0.672 + 0.012, 0.0035, 0.2)):
        d = np.maximum(d, w * (1 + 0.35 * noise(rng, 0.08, n, 3)) - np.abs(r - rad) - np.clip(gap * (1 if w > 0.007 else -1) - cut, 0, 1) * 0.06)
    # Inschrift zwischen den Ringen: 26 Zeichen, unterschiedlich groß
    m = 26
    for k in range(m):
        th = 2 * np.pi * (k + 0.5) / m - np.pi
        g = SCRIPT[(k * 5 + k // 9) % len(SCRIPT)]
        s = rng.uniform(0.098, 0.112)
        dx, dy = x - np.cos(th) * 0.578, y - np.sin(th) * 0.578
        u = (-np.sin(th) * dx + np.cos(th) * dy) / s / 0.72
        v = -(np.cos(th) * dx + np.sin(th) * dy) / s
        q, _ = strokes(g, u, v, 0.075, rng)
        d = np.maximum(d, q * s)
    d += noise(rng, 0.012, n, 3) * 0.0011
    # Risse: verästelte Grate, vom Ring nach außen dünner
    wx = noise(rng, 0.16, n) * 0.05
    wy = noise(rng, 0.16, n) * 0.05
    sites = np.concatenate([rng.uniform(-1.1, 1.1, (230, 2))])
    best = np.full((n, n), 9.0)
    sec = np.full((n, n), 9.0)
    for p in sites:
        dd = np.hypot(x + wx - p[0], y + wy - p[1])
        new = dd < best
        sec = np.where(new, best, np.minimum(sec, dd))
        best = np.where(new, dd, best)
    ridge = sec - best
    keep = np.clip(noise(rng, 0.14, n, 3) * 0.55 + 0.45, 0, 1)
    crack = np.clip(1 - ridge / (0.004 + 0.011 * keep), 0, 1) * keep * (blur(ridge, 5) > 0.008)
    fall = np.clip((r - 0.40) / 0.2, 0, 1) * np.clip((0.99 - r) / 0.28, 0, 1)
    crack *= fall
    ray = noise(rng, 0.03, n, 4)
    char = np.clip((0.80 + 0.055 * noise(rng, 0.09, n, 4) + 0.02 * ray - r) / 0.24, 0, 1)
    out = np.dstack([np.clip(0.5 + d * 7.0, 0, 1), crack ** 0.8, char, a])
    s = out.reshape(512, 2, 512, 2, 4)
    o = s.mean((1, 3))
    o[..., 3] = s[:, 0, :, 0, 3]
    return o


def save(a, name, **kw):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    im.save(os.path.join(OUT, name), **kw)


if __name__ == "__main__":
    from multiprocessing import Pool
    sheet = np.asarray(Image.open(os.path.join(ROOT, "docs/konzept/ki/runen.webp")).convert("RGB")) / 255.0
    ground = backdrop(sheet)
    with Pool() as pool:
        ring = pool.apply_async(seal)
        syms = pool.map(symbol, range(9))
        A, B = np.zeros((CELL * 3, CELL * 3, 4)), np.zeros((CELL * 3, CELL * 3, 3))
        y, x = np.mgrid[0:CELL, 0:CELL] / CELL * 2 - 1
        for i in range(9):
            c = np.s_[i // 3 * CELL:(i // 3 + 1) * CELL, i % 3 * CELL:(i % 3 + 1) * CELL]
            A[c], glow, lit = stone(sheet, ground, i)
            B[c] = np.dstack([glow, lit, np.clip(0.5 - y * 0.42 + x * 0.08, 0, 1)])   # füllt sich von unten
        save(A, "stein.webp", quality=92, exact=True, alpha_quality=100)
        save(B, "kerbe.png")
        save(np.concatenate([np.concatenate(syms[k:k + 3], 1) for k in (0, 3, 6)]), "symbol.png")
        save(ring.get(), "siegel.png")
