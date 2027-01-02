"""Runensteine, Symbole und Siegelring backen. Braucht numpy, scipy, pillow.
python3 tools/runen/runen_backen.py  ->  assets/look/runen/   (3x5 Felder, Reihenfolge RuneData.ORDER)
Vorlagen: docs/konzept/ki/runen.webp (24.12., neun) und runen2.webp (31.12., sechs), Max' Midjourney-Bilder; daraus die Steine, die
Symbole sind ihren Motiven nachgezeichnet.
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


def stone2(sheet, i):
    """Stein i (9 bis 14) aus dem zweiten Bild: Der Grund ist schwarz, die Umrisse sind klar."""
    h = 215
    cy, cx = (222, 668)[(i - 9) // 3], (250, 674, 1093)[(i - 9) % 3]
    im = sheet[max(cy - h, 0):cy + h, cx - h:cx + h]
    m = blur(im.max(2), 1.0) > 0.055
    if i != 11:   # durch die Kettenglieder sieht man hindurch
        m = binary_fill_holes(binary_closing(m, iterations=3))
    lab, _ = label(m)
    n = np.bincount(lab.ravel())
    m = (n > 60)[lab] & (lab > 0)
    yy, xx = np.nonzero(m)
    side = max(np.ptp(yy), np.ptp(xx)) + 8
    y0, x0 = (yy.min() + yy.max() - side) // 2 + h, (xx.min() + xx.max() - side) // 2 + h
    fit = lambda a: np.asarray(Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).resize((CELL, CELL), Image.LANCZOS)) / 255.0
    rgb = fit(np.pad(im, ((h, h), (h, h), (0, 0)))[y0:y0 + side, x0:x0 + side])
    a = fit(blur(np.pad(m, h)[y0:y0 + side, x0:x0 + side].astype(float), 0.7))
    r, g, b = rgb[..., 0], rgb[..., 1], rgb[..., 2]
    lit = np.clip((r - 0.40) / 0.25, 0, 1) * np.clip((r - b - 0.28) / 0.2, 0, 1) * np.clip((0.68 - g / (r + 1e-3)) / 0.12, 0, 1)   # Knochen und Rost nicht
    if i > 12:    # Glut und Flamme brennen bis ins Gelbe
        lit = np.maximum(lit, ember(rgb))
    return np.dstack([rgb, a]), lit * a, lit * a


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
    HAIR, BODY = H, W = 0.0055, 0.0115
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
        for x, y, l, w in ((-.70, .42, .95, .009), (-.78, .10, .80, .007), (-.70, -.24, .55, .0055)):
            p.line([(x, y), (x + l * .45, y - l * .36), (x + l * .78, y - l * .92)], w, .7)
    elif i == 2:    # Stone: sechs Kanten, die übereinander hinausschießen, innerer Kristall
        for k in range(6):
            a = k * np.pi / 3
            p.line(turn([(-.62, -.80), (0, -.82), (.56, -.80)], a), BODY, .4)
            p.line(turn([(-.27, -.44), (0, -.455), (.27, -.44)], a), HAIR * 1.2)
            if k % 2:
                p.line(turn([(0, -.10), (0, -.30), (0, -.70)], a), HAIR * 1.3, .2)
        p.spark((0, 0), .11)
    elif i == 3:    # Echo: drei fallende Kettenringe in den offenen Flanken einer Glocke, außen verklingt der Schlag
        p.line([(0, -1.06), (0, -.85), (0, -.68)], HAIR * 1.3, .9)
        for y, r, w in ((-.36, .31, BODY), (.20, .22, BODY * .8), (.61, .155, BODY * .65)):
            p.arc((0, y), r, 100, 445, w, .5, .25)
        p.line([(0, .80), (0, .90), (0, 1.06)], HAIR * 1.4, .2)
        for s in (-1, 1):
            p.line([(s * .20, -.80), (s * .47, -.42), (s * .56, .28), (s * .98, .80)], BODY * .9, .6)
            p.line([(s * .44, -.74), (s * .66, -.30), (s * .75, .20), (s * 1.06, .56)], .008, .5)
            p.line([(s * .70, -.62), (s * .86, -.24), (s * .94, .12)], .0055, .5)
    elif i == 4:    # Thorn: drei verschlungene Ranken mit gebogenen Dornen
        a = np.linspace(0, 2 * np.pi, 500)
        for ph, w in ((0, .0095), (2.1, .0075), (4.2, .0055)):
            r = .64 + .062 * np.sin(a * 7 + ph * 2) + .018 * np.sin(a * 3 + ph)
            p.line(np.stack([np.cos(a) * r, np.sin(a) * r], 1), w, .5, .45)
        for k in range(13):
            b = 2 * np.pi * k / 13
            s = 1 if k % 3 else -1
            l = (1.06, .93, .99)[k % 3]
            p.line([(np.cos(b + s * o) * r, np.sin(b + s * o) * r) for o, r in ((0, .62), (.05, .78), (.20, l))], .0125, .12, .05)
            if k % 2:
                p.line([(np.cos(b + o) * r, np.sin(b + o) * r) for o, r in ((.2, .64), (.25, .54), (.36, .44))], .008, .12, .05)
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
                p.line([(s * .655, y * .62), (s * .66, y * .78), (s * .80, y * .84)], .0105, .4)
                p.line([(s * .655, y * .62), (s * .60, y * .78), (s * .47, y * .82)], .0105, .4)
    elif i == 6:    # Watch: Spitzbogen, darin das gesenkte Schwert
        for s in (-1, 1):
            p.line([(s * .62, .98), (s * .64, .10), (s * .44, -.56), (s * -.05, -1.05)], BODY, .4)
            p.line([(s * .50, .86), (s * .51, .12), (s * .35, -.44), (0, -.83)], HAIR, .5)
            p.line([(s * .86, 1.0), (s * .55, .97), (s * .26, .99)], HAIR * 1.4)
            p.line([(0, -.20), (s * .16, -.19), (s * .31, -.29)], .0105, .2)
        p.line([(0, -.24), (0, .20), (0, .96)], BODY * 1.1, .12)
        p.line([(0, -.24), (0, -.34), (0, -.46)], .009, .5, .6)
        p.dot((0, -.52), .024)
    elif i == 7:    # Night: Sichel aus zwei Schwüngen, Schraffur im Schatten, fallende Tropfen
        p.arc((-.04, 0), .94, 52, 312, BODY * 1.2, .5)
        p.arc((.20, -.03), .74, 60, 306, HAIR * 1.6, .5)
        for k in range(9):
            a = np.radians(118 + k * 15.5)
            o, q = np.array([-.04 + np.cos(a) * .88, np.sin(a) * .88]), np.array([.20 + np.cos(a + .1) * .80, -.03 + np.sin(a + .1) * .80])
            p.line([o, (o + q) / 2 + [.0, .02], o + (q - o) * (.9 if k % 2 else .55)], .0055, .1)
        p.arc((-.04, 0), .94, -40, 44, .0055)
        for k, q in enumerate((.026, .020, .015, .011)):
            p.dot((.34 + k * .035, -.34 + k * .23), q)
    elif i == 8:    # Dawn: offener Ring, gewundene Strahlen, jeder dritte lang
        p.arc((0, 0), .33, -70, 262, BODY * .8, .5, .2)
        p.arc((0, 0), .22, 110, 420, HAIR, .5)
        for k in range(18):
            a = 2 * np.pi * k / 18 - np.pi / 2
            l = (1.06, .70, .82)[k % 3]
            f = np.linspace(0, 1, 40)
            r, w = .42 + (l - .42) * f, a + .13 * np.sin(f * np.pi * 1.7) * (0.4 + f * .5)
            p.line(np.stack([np.cos(w) * r, np.sin(w) * r], 1), (.0125, .0065, .009)[k % 3], .22, .05)
    elif i == 9:   # Bone: Brustkorb, unten gebrochen
        p.line([(0,-1.04),(.02,-.4),(-.02,.2),(0,.74)],W,.4)
        for k,(y,w,d) in enumerate(((-.74,.40,.34),(-.46,.60,.46),(-.16,.72,.52),(.16,.70,.50),(.42,.54,.40))):
            for s in(-1,1):
                if s==1 and k==3:
                    p.line([(.04,y),(.30,y+.02),(.50,y+.12)],W*.9,.3); p.line([(.66,y+.24),(.68,y+.40),(.56,y+.58)],W*.8,.3); continue
                p.line([(s*.04,y),(s*w*.70,y+.03),(s*w,y+d*.45),(s*w*.80,y+d)],W*(1.1-.06*k),.35,.05)
                p.line([(s*.05,y+.06),(s*w*.62,y+.10),(s*w*.86,y+d*.42)],H,.4)
        p.line([(-.20,1.06),(0,.90),(.22,1.08)],W*.8,.5); p.spark((0,.86),.07)
    elif i == 10:   # Maw: Schlund, gebogene Zähne nach innen
        p.arc((0,0),.98,-60,215,W,.5); p.arc((0,0),.90,20,300,H,.5)
        for k in range(11):
            a=2*np.pi*k/11+.2; f=np.linspace(0,1,40); L=(.52,.36,.44)[k%3]
            r=.95-L*f; w=a+.62*f**1.6
            p.line(np.stack([np.cos(w)*r,np.sin(w)*r],1),.017,.10,.04)
            r=.95-L*.7*f; w=a+.10+.55*f**1.3
            p.line(np.stack([np.cos(w)*r,np.sin(w)*r],1),H,.2,.05)
        f=np.linspace(0,1,120); w=f*7.6; r=.30*(1-f)+.02
        p.line(np.stack([np.cos(w)*r,np.sin(w)*r],1),W*.8,.3)
    elif i == 11:   # Chain: zwei schwere Glieder, das dritte gerissen
        t=np.linspace(0,2*np.pi,220)
        def link(c,a,rx,ry,w,lo=0,hi=1):
            q=t[int(lo*219):int(hi*219)+1]; x,y=np.cos(q)*rx,np.sin(q)*ry
            x=np.sign(x)*np.abs(x)**.8*rx**.2
            p.line(np.stack([c[0]+x*np.cos(a)-y*np.sin(a),c[1]+x*np.sin(a)+y*np.cos(a)],1),w,.5,.5)
        a=-.78
        link((-.42,.42),a,.44,.25,W); link((-.42,.42),a,.34,.155,H,.05,.9)
        link((.06,-.06),a,.44,.25,W*.95); link((.06,-.06),a,.34,.155,H,.1,.95)
        link((.54,-.54),a,.44,.25,W*.9,.16,.80)
        for q in((.94,-.60,1.04,-.42),(.72,-.98,.60,-1.08),(.98,-.92,1.08,-1.02)): p.line([(q[0],q[1]),((q[0]+q[2])/2+.01,(q[1]+q[3])/2),(q[2],q[3])],.009,.3)
        p.line([(-1.0,.72),(-.86,.92),(-.66,1.02)],H*1.3); p.line([(-1.06,.88),(-.98,1.0),(-.86,1.08)],H)
    elif i == 12:   # Hush: geschlossenes Lid mit Wimpern, darüber der Schleier
        p.line([(-1.0,-.12),(-.5,.24),(0,.35),(.5,.24),(1.0,-.12)],W*1.25,.5)
        p.line([(-.84,-.12),(-.4,.12),(0,.19),(.4,.12),(.84,-.12)],H,.5)
        for k in range(9):
            x=-.80+k*.2; y=.35-.45*abs(x)**1.7; l=(.40,.26)[k%2]*(1.15-.4*abs(x))
            p.line([(x,y+.02),(x*1.10,y+l*.55),(x*1.24,y+l)],.012 if k%2==0 else .008,.12,.05)
        for y,w,q in((-.40,.80,W*.8),(-.62,.60,H*1.3),(-.82,.40,H)): p.line([(-w,y+.24*w),(-w*.5,y-.10),(0,y-.17),(w*.5,y-.10),(w,y+.24*w)],q,.5)
        p.line([(0,.80),(.02,.92),(0,1.08)],H*1.5,.3)
    elif i == 13:   # Hoard: zwei Hände halten Glut
        for s in(-1,1):
            p.line([(s*.98,-.24),(s*.86,.34),(s*.42,.70),(0,.76)],W*1.1,.45)
            p.line([(s*.80,-.32),(s*.68,.22),(s*.34,.50),(s*.02,.56)],H*1.2,.45)
            p.line([(s*.86,-.30),(s*.60,-.08),(s*.36,.20)],W*.7,.3); p.line([(s*.92,-.10),(s*.66,.10),(s*.44,.30)],H,.3)
            p.line([(s*.20,.78),(s*.26,.92),(s*.22,1.08)],W*.7,.3)
        p.spark((0,.10),.25); p.spark((-.26,-.24),.15); p.spark((.27,-.30),.17); p.spark((.02,-.60),.12)
        p.dot((-.20,-.74),.018); p.dot((.18,-.92),.014); p.dot((-.04,-1.02),.010)
    else:          # Oath: oben die Flamme des Hüters, unten das Haus, ein Faden bindet beide
        p.line([(0,-.24),(-.26,-.48),(-.10,-.76),(.04,-1.08)],W,.35); p.line([(0,-.24),(.24,-.44),(.16,-.66),(.04,-1.08)],W*.8,.3)
        f=np.linspace(0,1,120)
        for s in(-1,1): p.line(np.stack([s*.17*np.sin(f*np.pi*2.0)*(.6+.4*np.cos(f*3)),-.22+f*.56],1),W*.7,.5,.3)
        p.line([(-.70,.66),(-.32,.46),(0,.30)],W,.6); p.line([(.70,.66),(.32,.46),(0,.30)],W,.6)
        for s in(-1,1): p.line([(s*.52,.60),(s*.51,.84),(s*.53,1.04)],W*.8,.3)
        p.line([(-.60,1.04),(0,1.02),(.60,1.05)],H*1.4)
        p.line([(-.12,1.02),(-.12,.80),(0,.68),(.12,.80),(.12,1.02)],H*1.4,.5)
        p.arc((0,-.06),.92,118,205,W*.8,.4); p.arc((0,-.06),.92,-25,62,W*.8,.6); p.arc((0,-.06),1.0,-14,40,H); p.arc((0,-.06),1.0,140,194,H)
    return np.asarray(p.im) / 255.0


def symbol(i):
    """Strich, enger und weiter Schein. Alles weich vorgerechnet, damit im Spiel keine Kante flimmert."""
    m = draw(i)
    k = N // SIGN
    m = m.reshape(SIGN, k, SIGN, k).mean((1, 3))
    near, far = blur(m, SIGN * 0.009), blur(m, SIGN * 0.034)
    return np.dstack([blur(m, 0.35) * 1.15, near / 0.28, far / 0.13])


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
    for rad, w, cut in ((0.655, 0.0026, 1.25), (0.50, 0.0018, 0.7), (0.684, 0.0013, 0.2)):
        d = np.maximum(d, w * (1 + 0.35 * noise(rng, 0.08, n, 3)) - np.abs(r - rad) - np.clip(gap * (1 if w > 0.002 else -1) - cut, 0, 1) * 0.06)
    # Inschrift zwischen den Ringen: 26 Zeichen, unterschiedlich groß
    m = 26
    for k in range(m):
        th = 2 * np.pi * (k + 0.5) / m - np.pi
        g = SCRIPT[(k * 5 + k // 9) % len(SCRIPT)]
        s = rng.uniform(0.098, 0.112)
        dx, dy = x - np.cos(th) * 0.578, y - np.sin(th) * 0.578
        u = (-np.sin(th) * dx + np.cos(th) * dy) / s / 0.72
        v = -(np.cos(th) * dx + np.sin(th) * dy) / s
        q, _ = strokes(g, u, v, 0.017, rng)
        d = np.maximum(d, q * s)
    d += noise(rng, 0.012, n, 3) * 0.0003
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
    crack = np.clip(1 - ridge / (0.0025 + 0.0035 * keep), 0, 1) * keep * (blur(ridge, 5) > 0.008)
    fall = np.clip((r - 0.40) / 0.2, 0, 1) * np.clip((0.99 - r) / 0.28, 0, 1)
    crack *= fall
    ray = noise(rng, 0.03, n, 4)
    char = np.clip((0.80 + 0.055 * noise(rng, 0.09, n, 4) + 0.02 * ray - r) / 0.24, 0, 1)
    return np.dstack([np.clip(0.5 + d * 14.0, 0, 1), crack ** 0.8, char, a])


def save(a, name, **kw):
    im = Image.fromarray((np.clip(a, 0, 1) * 255 + 0.5).astype(np.uint8))
    im.save(os.path.join(OUT, name), **kw)


if __name__ == "__main__":
    from multiprocessing import Pool
    sheet = np.asarray(Image.open(os.path.join(ROOT, "docs/konzept/ki/runen.webp")).convert("RGB")) / 255.0
    more = np.asarray(Image.open(os.path.join(ROOT, "docs/konzept/ki/runen2.webp")).convert("RGB")) / 255.0
    ground = backdrop(sheet)
    with Pool() as pool:
        ring = pool.apply_async(seal)
        syms = pool.map(symbol, range(15))
        A, B = np.zeros((CELL * 5, CELL * 3, 4)), np.zeros((CELL * 5, CELL * 3, 3))
        y, x = np.mgrid[0:CELL, 0:CELL] / CELL * 2 - 1
        for i in range(15):
            c = np.s_[i // 3 * CELL:(i // 3 + 1) * CELL, i % 3 * CELL:(i % 3 + 1) * CELL]
            A[c], glow, lit = stone(sheet, ground, i) if i < 9 else stone2(more, i)
            B[c] = np.dstack([glow, lit, np.clip(0.5 - y * 0.42 + x * 0.08, 0, 1)])   # füllt sich von unten
        save(A, "stein.webp", quality=92, exact=True, alpha_quality=100)
        save(B, "kerbe.png")
        save(np.concatenate([np.concatenate(syms[k:k + 3], 1) for k in range(0, 15, 3)]), "symbol.png")
        save(ring.get(), "siegel.png")
