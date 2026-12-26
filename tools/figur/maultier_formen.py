"""Das Packtier (26.12., Max: „so realistisch es geht, mit irgendeiner Besonderheit“): blindes Maultier aus Formeln (form.py).
Nur der Schädel kommt von einer Vorlage: „horse_head“ von Poly Haven (CC0), eine Hälfte gespiegelt, Ohren und Mähne neu.
Aufruf: python tools/figur/maultier_formen.py <horse_head.gltf> [trage]   (dazu trimesh), danach maultier_bauen.gd."""
import os, sys
import trimesh
from form import *
from gegner_formen import painter, BONE

HERE = os.path.dirname(os.path.abspath(__file__))
OUT, TEX = HERE + "/quelle/maultier", HERE + "/../../assets/look/maultier"

# Skelett: Name → (Eltern, Gelenk, Ende, Reichweite der Gewichte). Links ist x > 0, rechts wird gespiegelt.
MID = {"pelvis": (None, (0, 1.16, -.30), (0, 1.12, -.62), .24), "chest": ("pelvis", (0, 1.14, -.12), (0, 1.12, .34), .28),
       "neck1": ("chest", (0, 1.12, .42), (0, 1.27, .66), .15), "neck2": ("neck1", (0, 1.27, .66), (0, 1.44, .87), .12),
       "head": ("neck2", (0, 1.45, .90), (0, 1.18, 1.30), .12),
       "tail1": ("pelvis", (0, 1.19, -.73), (0, .98, -.83), .05), "tail2": ("tail1", (0, .98, -.83), (0, .76, -.85), .05), "tail3": ("tail2", (0, .76, -.85), (0, .45, -.84), .05),
       "bell": ("neck1", (0, 1.06, .735), (0, .95, .745), .001), "lamp": ("chest", (.20, 1.52, -.245), (.20, 1.34, -.245), .001)}   # hängen frei
SIDE = {"ear": ("head", (.052, 1.50, .925), (.105, 1.80, .90), .04),
        "fa": ("chest", (.13, .98, .47), (.135, .80, .30), .12), "fb": ("fa", (.135, .80, .30), (.13, .455, .335), .07),
        "fc": ("fb", (.13, .455, .335), (.13, .165, .325), .05), "fd": ("fc", (.13, .165, .325), (.13, .03, .385), .05),
        "ha": ("pelvis", (.12, 1.05, -.52), (.145, .80, -.33), .14), "hb": ("ha", (.145, .80, -.33), (.13, .53, -.69), .09),
        "hc": ("hb", (.13, .53, -.69), (.13, .175, -.645), .05), "hd": ("hc", (.13, .175, -.645), (.13, .03, -.575), .05)}


class Quad:
    """Vierbeiner-Skelett mit denselben Feldern wie form.Bones; Gewichte nach Abstand zu den Knochen."""
    def __init__(self):
        b = dict(MID)
        for s, k in (("l", 1), ("r", -1)):
            for n, (p, a, e, r) in SIDE.items():
                b[f"{n}_{s}"] = (f"{p}_{s}" if p in SIDE else p, (a[0] * k, *a[1:]), (e[0] * k, *e[1:]), r)
        self.names = list(b)
        self.idx = {n: i for i, n in enumerate(b)}
        self.par = [self.idx[p] if p else -1 for p, *_ in b.values()]
        self.pos, self.end, self.rad = (np.array([v[i] for v in b.values()], float) for i in (1, 2, 3))
        self.J = dict(zip(b, self.pos))

    def weights(self, p):
        w = np.zeros((len(p), len(self.names)))
        for i, (a, e) in enumerate(zip(self.pos, self.end)):
            h = np.clip((p - a) @ (e - a) / ((e - a) @ (e - a)), 0, 1)
            w[:, i] = 1 / (np.linalg.norm(p - a - h[:, None] * (e - a), axis=1) / self.rad[i] + .12) ** 6
            if self.names[i][-2:] in ("_l", "_r"):
                w[:, i] *= smooth(-.02, .03, p[:, 0] * (1 if self.names[i][-1] == "l" else -1))
        return w / w.sum(1, keepdims=True)


def flat(prim, sx):
    """Form seitlich schmaler oder breiter ziehen (Hals, Beine sind nicht rund)."""
    lo, hi, g = prim
    s = A(sx, 1, 1)
    return lo * s, hi * s, lambda p: g(p / s) * min(sx, 1)


POLL, SCALE = A(0, 1.485, .93), 3.45      # Genick im Spiel, Größe gegenüber der Vorlage


def skull(path):
    m = trimesh.load(path, force="mesh")
    q, f = trimesh.sample.sample_surface(m, 500000, seed=1)
    n = m.face_normals[f]
    ok = (q[:, 0] > -.004) & (q[:, 1] > .2)
    T, n = cKDTree(q[ok]), n[ok]
    q = q[ok]
    poll = A(0, .390, .098)
    def g(p):
        h = (p - POLL) / SCALE + poll
        h[..., 0] = np.abs(h[..., 0])
        s = h.reshape(-1, 3)
        d, i = T.query(s, 24, workers=-1)
        w = np.exp(-((d - d[:, :1]) / .0016) ** 2)                                                 # weich über die Facetten der Vorlage
        sg = (np.einsum("ijk,ijk->ij", s[:, None] - q[i], n[i]) * w).sum(1) / w.sum(1)
        d = np.where(d[:, 0] < .004, sg, np.copysign(d[:, 0], sg)).reshape(h.shape[:-1])
        back = (.074 + (h[..., 1] - .28) * .16) - h[..., 2]                                       # Hals der Vorlage ab
        throat = np.minimum(.275 - h[..., 1], .100 - h[..., 2])
        return np.maximum(np.maximum(d, back), throat) * SCALE
    lo, hi = (A(-.055, .245, .068) - poll) * SCALE + POLL, (A(.055, .425, .226) - poll) * SCALE + POLL
    return lo, hi, g


def ribs(p):
    """Rippen und Muskelstränge unter der Haut: mager, aber zäh."""
    s = p[..., 2] + (1.1 - p[..., 1]) * .38
    m = smooth(-.33, -.20, p[..., 2]) * smooth(.34, .16, p[..., 2]) * smooth(.78, .9, p[..., 1]) * smooth(1.28, 1.14, p[..., 1])
    return m * (.0035 + .005 * noise(p, 5)) * np.sin(s * 2 * np.pi / .066 + 1.2 * noise(p, 3)) + .005 * fbm(p, 12, 3)


def body(o, path):
    f = lambda pr, k=.05, m=True, **kw: o.add("fell", pr, k=k, m=m, **kw)
    # Rumpf: tonnig, eingefallene Flanke, Widerrist und Rückgrat stehen vor
    f(ell((0, 1.045, .06), (.225, .275, .42)), m=False)
    f(ell((0, 1.02, -.18), (.235, .235, .36)), .08, False)
    f(ell((0, 1.10, -.50), (.185, .20, .24)), .08, False)
    f(tube([A(0, 1.345, .34), A(0, 1.315, .12), A(0, 1.265, -.15), A(0, 1.29, -.42), A(0, 1.22, -.68)], [.05, .042, .035, .04, .045], 20), .06, False)
    f(ell((.085, 1.165, -.47), (.11, .13, .20), rot(12)), .06)                                    # Kruppe
    f(ell((.165, 1.215, -.315), (.030, .034, .042)), .075)                                          # Hüfthöcker
    f(ell((.095, 1.0, -.60), (.095, .20, .13), rot(-8)), .06)                                      # Hinterbacke
    f(ell((.125, 1.16, .30), (.052, .20, .10), rot(-22)), .08)                                      # Schulterblatt
    f(ell((.145, .98, .42), (.064, .10, .115), rot(-35)), .08)                                     # Buggelenk
    f(ell((.065, .95, .52), (.08, .12, .09)), .05)                                                 # Brustmuskel
    o.carve("fell", ell((.30, 1.13, -.24), (.075, .10, .07)), k=.09, m=True)                       # Hungergrube
    # Hals: Kamm schmal, unten Luftröhre und Drosselrinne
    f(flat(tube([A(0, 1.14, .36), A(0, 1.23, .58), A(0, 1.36, .78), A(0, 1.43, .92)], [.215, .178, .142, .118], 16), .57), .07, False)
    f(tube([A(0, 1.30, .38), A(0, 1.42, .60), A(0, 1.53, .80), A(0, 1.545, .92)], [.035, .034, .034, .03], 14), .05, False)
    f(tube([A(0, .98, .56), A(0, 1.09, .70), A(0, 1.23, .86)], [.05, .042, .045], 12), .045, False)
    f(tube([A(.05, 1.02, .55), A(.066, 1.20, .70), A(.055, 1.36, .86)], [.05, .036, .03], 12), .035)
    # Kopf
    o.add("fell", skull(path), k=.045)
    for s in (1, -1):                                                                              # Ohren der Vorlage ab
        o.carve("fell", cap(POLL + A(s * .105, .000, -.012), POLL + A(s * .10, .16, .02), .046, .07), k=.025)
    f(ell(POLL + A(0, .008, .015), (.060, .045, .075)), .04, False)
    for i, s in enumerate((1, -1)):
        a, tip = A(s * .054, 1.475, .925), A(s * .112, 1.815, .905)
        d = unit(tip - a); side = unit(np.cross(d, unit(A(s * .55, 0, .85)))); R = np.stack([side, d, np.cross(side, d)], 1)
        out = R[:, 2] if R[2, 2] > 0 else -R[:, 2]
        lo, hi, g = ell(a + d * .165, (.050, .185, .040), R)
        inner = ell(a + d * .185 + out * .020, (.040, .165, .037), R)[2]
        c = a + d * .27 + side * .055
        ear = (lo, hi, (lambda p, g=g, inner=inner, c=c, cut=i == 0: np.maximum(np.maximum(g(p), -inner(p)), (.030 - np.linalg.norm(p - c, axis=-1)) if cut else -1)))
        o.add("fell", ear, "ear_l" if s > 0 else "ear_r", k=.012)
        o.add("fell", cap(a - d * .02, a + d * .05, .034, .028), k=.02)
    # Vorderbein: Unterarm mit Muskeln, trockenes Karpalgelenk, Röhre mit Sehne, Fessel, Huf
    J = o.b.J
    f(flat(cap(J["fa_l"], J["fb_l"] + A(0, .02, .02), .085, .07), .85), .05)
    f(flat(tube([A(.137, .86, .325), A(.137, .70, .335), A(.132, .50, .335)], [.080, .062, .040], 12), .74), .04)
    f(ell((.148, .72, .365), (.032, .10, .035)), .025)
    f(ell((.137, .845, .245), (.028, .035, .030)), .025)                                           # Ellbogenhöcker
    f(ell((.13, .458, .342), (.040, .056, .042)), .022)
    f(ell((.13, .455, .300), (.022, .040, .022)), .02)
    f(cap((.13, .43, .340), (.13, .19, .333), .0265, .0255), .02)
    f(cap((.13, .42, .302), (.13, .19, .296), .0135, .015), .012)
    f(ell((.13, .168, .322), (.034, .038, .040)), .02)
    f(cap((.13, .165, .328), (.13, .085, .365), .029, .034), .015)
    # Hinterbein: Oberschenkel, Knie, Achillessehne, Sprunggelenk mit Fersenhöcker
    f(flat(cap(J["ha_l"], J["hb_l"], .155, .085), .72), .06)
    f(ell((.15, .815, -.315), (.045, .06, .055)), .035)
    f(flat(tube([A(.145, .83, -.38), A(.14, .70, -.49), A(.131, .555, -.655)], [.115, .090, .046], 12), .66), .05)
    f(cap((.125, .80, -.545), (.129, .595, -.732), .060, .016), .05)
    f(ell((.13, .54, -.688), (.036, .058, .046)), .022)
    f(ell((.13, .590, -.735), (.021, .034, .022)), .016)
    f(cap((.13, .51, -.690), (.13, .20, -.648), .0295, .0270), .02)
    f(cap((.13, .50, -.732), (.13, .20, -.688), .0145, .016), .012)
    f(ell((.13, .178, -.652), (.036, .040, .043)), .02)
    f(cap((.13, .175, -.648), (.13, .085, -.600), .031, .035), .015)
    for z in (.385, -.578):                                                                        # Hufe: schmal und steil wie beim Esel
        hoof = cut(flat(cap((.13 / .86, .115, z - .022), (.13 / .86, .0, z + .006), .036, .060), .86), ((0, .0, 0), (0, -1, 0)), ((0, .095, z), (0, 1, -.35)))
        o.add("horn", hoof, "fd_l" if z > 0 else "hd_l", m=True, bump=lambda p: .0016 * np.sin(p[:, 1] * 520) + .003 * fbm(p, 40, 2))
        f(ell((.13, .098, z - .016), (.036, .017, .043)), .01)
    f(tube([A(0, 1.21, -.68), A(0, 1.17, -.76), A(0, .98, -.83), A(0, .76, -.85), A(0, .62, -.85)], [.05, .036, .024, .018, .010], 18), .025, False)
    o.roughen("fell", ribs)


def gear(o):
    """Packzeug: Filzdecke, Sattelbock, Gurte, Körbe, Laterne, Halsglocke, Augenbinde."""
    pad = lambda p: np.minimum.reduce([.205 - np.abs(p[:, 2] + .01), p[:, 1] - .93 - .03 * np.sin(p[:, 2] * 9 + 2) - .05 * noise(p, 9)])
    o.wrap("stoff", "fell", lambda p: .016 + .007 * fbm(p, 12, 3) + .003 * np.sin(p[:, 2] * 60), pad)
    strap = lambda c, w=.018: lambda p: np.minimum(w - np.abs(c(p)), 1)
    o.wrap("leder", "fell", .020, lambda p: np.minimum(.026 - np.abs(p[:, 2] - .115 + .10 * (1.05 - p[:, 1]) * 0), 1.10 - p[:, 1]))          # Bauchgurt
    o.wrap("leder", "fell", .019, lambda p: np.minimum(.022 - np.abs(p[:, 1] - 1.03 + (p[:, 2] - .2) * .10), np.minimum(p[:, 2] - .17, .66 - p[:, 2] + 0 * p[:, 0])))  # Vorderzeug
    o.wrap("leder", "fell", .019, lambda p: np.minimum(.022 - np.abs(p[:, 1] - 1.01), np.minimum(-.19 - p[:, 2], p[:, 2] + .725)))   # Hinterzeug
    o.wrap("leder", "fell", .017, lambda p: np.minimum(.016 - np.abs(p[:, 2] + .47 + (p[:, 1] - 1.2) * .2), p[:, 1] - 1.0))
    # Halfter und Augenbinde
    h = lambda p: ((p - POLL) @ unit(A(0, -.62, .78)), (p - POLL) @ unit(A(0, .78, .62)))         # längs der Nase, über dem Nasenrücken
    head = lambda p: smooth(.0, .02, p[:, 2] - .90)
    o.wrap("leder", "fell", .009, lambda p: np.where((p[:, 2] > 1.0) & (p[:, 1] > .9), .013 - np.abs(h(p)[0] - .325), -1))
    o.wrap("leder", "fell", .009, lambda p: np.where((p[:, 2] > .93) & (p[:, 1] > .9) & (np.abs(p[:, 0]) > .03), .011 - np.abs(h(p)[1] + .085 + .12 * (h(p)[0] - .15)), -1) - 9 * (h(p)[0] > .33))
    rag = lambda p: .044 + .010 * np.sin(p[:, 0] * 45) + .014 * (noise(p, 26) - .5)
    o.wrap("binde", "fell", lambda p: .011 + .006 * np.sin(h(p)[0] * 210 + 5 * noise(p, 10)) + .004 * noise(p, 40),
           lambda p: np.where((p[:, 1] > 1.25), rag(p) - np.abs(h(p)[0] - .125 - .10 * np.clip(-h(p)[1], 0, 1)), -1) + 0 * p[:, 0])
    for x, l, s in ((.105, .20, 1), (.112, .13, 2)):                                               # lose Enden links
        o.add("binde", tube([A(x, 1.33, .985), A(x + .022, 1.27, .965), A(x + .012 * s, 1.33 - l, .955)], [.017, .013, .009], 9), "head", bump=lambda p: .007 * (noise(p, 60) - .5))
    # Sattelbock: zwei gekreuzte Bretterpaare auf Auflagen
    for z in (.10, -.13):
        for s in (1, -1):
            a, b = A(s * .20, 1.20, z), A(-s * .075, 1.50, z + s * .022)
            d = unit(b - a); w = unit(np.cross(A(0, 0, 1), d))
            o.add("holz", box((a + b) / 2, (.030, np.linalg.norm(b - a) / 2, .013), np.stack([w, d, A(0, 0, 1)], 1), .008), "chest", bump=lambda p: .004 * fbm(p * A(1, .3, 1), 50, 2))
    for s in (1, -1):
        o.add("holz", box((s * .185, 1.235, -.015), (.012, .050, .215), rot(z=s * 28), .008), "chest", bump=lambda p: .004 * fbm(p * A(1, 1, .2), 50, 2))
    # Weidenkörbe an den Seiten: hohl, geflochten
    for s in (1, -1):
        c = A(s * .355, 1.035, -.015)
        def basket(p, c=c):
            q = p - c
            t = np.clip((q[..., 1] + .20) / .40, 0, 1)
            r = np.maximum(np.abs(q[..., 0]) - .058 - .040 * t, np.abs(q[..., 2]) - .165 - .035 * t)
            e = np.stack([np.maximum(np.abs(q[..., 0]) - .010 - .045 * t, 0), np.maximum(np.abs(q[..., 2]) - .070 - .080 * t, 0)], -1)
            r = np.linalg.norm(e, axis=-1) - .046
            a = np.where(np.abs(q[..., 2]) > .13 + .03 * t, q[..., 0], q[..., 2])
            weave = .0045 * (.6 + .8 * noise(p, 14)) * np.sin(q[..., 1] * 2 * np.pi / .036) * np.sign(np.sin(a * 2 * np.pi / .062)) + .004 * np.cos(a * 4 * np.pi / .062)
            shell = np.abs(r + weave * (r > -.012)) - .011
            return np.maximum(np.where(q[..., 1] < -.17, np.maximum(r, -.2 - q[..., 1]), shell), np.maximum(q[..., 1] - .20, -.20 - q[..., 1]))
        o.add("korb", (c - A(.14, .22, .23), c + A(.14, .22, .23), basket), "chest")
        rim = [c + A(x, .20, z) for x, z in ((.095, -.12), (.095, .12), (.05, .20), (-.05, .20), (-.095, .12), (-.095, -.12), (-.05, -.20), (.05, -.20), (.095, -.12), (.095, .12))]
        o.add("korb", tube(rim, [.015, .015], 44), "chest", bump=lambda p: .005 * np.sin((p[:, 2] + p[:, 0] + p[:, 1]) * 190))
        for z in (.10, -.13):                                                                      # Trageriemen über den Bock
            o.add("leder", tube([A(s * .04, 1.43, z), A(s * .19, 1.33, z), A(s * .30, 1.22, z), A(s * .40, 1.24, z), A(s * .465, 1.16, z), A(s * .475, .98, z)], [.014, .014], 22), "chest")
    # Glocke am Halsriemen
    c0, c1 = A(0, 1.235, .60), unit(A(0, .55, .83))
    o.wrap("leder", "fell", .015, lambda p: np.where(p[:, 1] > .9, .019 - np.abs((p - c0) @ c1), -1))
    b = A(0, .985, .745)
    bell = lambda p: (lambda y, r: np.maximum(np.abs(r - (.030 + .030 * smooth(.0, -.085, y) + .012 * smooth(-.07, -.095, y))) - .006, np.maximum(y - .02, -.095 - y)))(p[..., 1] - b[1], np.hypot(p[..., 0], p[..., 2] - b[2]))
    o.add("bronze", (b - A(.09, .11, .09), b + A(.09, .05, .09), bell), "bell")
    o.add("bronze", ell(b + A(0, .018, 0), (.034, .014, .034)), "bell")
    o.add("eisen", tube([b + A(.0, .02, 0), b + A(.022, .045, 0), b + A(0, .068, 0), b + A(-.022, .045, 0), b + A(0, .02, 0)], [.007, .007], 14), "bell")
    o.add("leder", cap(b + A(0, .06, 0), b + A(0, .105, -.025), .014, .016), "neck1")
    o.add("eisen", tube([b + A(0, .0, 0), b + A(0, -.09, .0)], [.005, .005], 4), "bell")
    o.add("eisen", ell(b + A(0, -.098, 0), (.015, .017, .015)), "bell")
    # Laterne hinten links am Bock
    c = A(.20, 1.40, -.245)
    o.add("holz", tube([A(.06, 1.44, -.10), A(.15, 1.51, -.19), c + A(0, .12, 0)], [.013, .010], 10), "chest")
    o.add("eisen", tube([c + A(0, .125, 0), c + A(.0, .10, .0)], [.005, .005], 3), "lamp")
    o.add("eisen", cut(cap(c + A(0, .062, 0), c + A(0, .108, 0), .048, .008), (c + A(0, .055, 0), (0, -1, 0))), "lamp")
    o.add("eisen", box(c + A(0, -.060, 0), (.042, .010, .042)), "lamp")
    for x in (-.034, .034):
        for z in (-.034, .034):
            o.add("eisen", cap(c + A(x, -.055, z), c + A(x, .06, z), .0055), "lamp")
    o.add("glut", ell(c + A(0, -.008, 0), (.024, .038, .024)), "lamp")


def wood_load():
    """Last: Knüppelholz quer über dem Bock verschnürt."""
    o = Body(Quad(), (-.36, 1.28, -.60), (.36, 1.86, .56), .005)
    r = np.random.default_rng(5)
    for y, n in ((1.50, 5), (1.575, 4), (1.645, 3)):
        for i in range(n):
            x, l, k = (i - (n - 1) / 2) * .088 + r.uniform(-.01, .01), r.uniform(.34, .47), r.uniform(.034, .046)
            z = r.uniform(-.06, .06) - .02
            a, b = A(x + r.uniform(-.02, .02), y + r.uniform(-.008, .008), z - l), A(x + r.uniform(-.02, .02), y + r.uniform(-.008, .008), z + l)
            m = (a + b) / 2 + A(r.uniform(-.012, .012), .008, 0)
            log = cut(tube([a, m, b], [k * 1.08, k, k * .92], 7), (a + A(0, 0, .03), (r.uniform(-.2, .2), .1, -1)), (b - A(0, 0, .03), (r.uniform(-.2, .2), .1, 1)))
            o.add("rinde", log, "chest", bump=lambda p, i=i: .009 * (np.abs(fbm(p * A(1, 1, .18) + i, 34, 3)) - .3))
            if i % 2:
                o.add("rinde", cap(m + A(0, .02, .1), m + A(.02, .075, .14), .013, .010), "chest", k=.012)
    for z in (.13, -.17):
        ring = [A(np.cos(a) * .245, 1.565 + np.sin(a) * .155, z) for a in np.linspace(0, 2 * np.pi, 13)]
        o.add("seil", tube(ring, [.011, .011], 40), "chest", bump=lambda p: .003 * np.sin((p[:, 0] + p[:, 1] + p[:, 2]) * 300))
    return o


def sack_load():
    """Last: zwei prall gefüllte Säcke in den Körben, Steine dazwischen."""
    o = Body(Quad(), (-.54, .98, -.30), (.54, 1.50, .28), .005)
    fold = lambda c: lambda p: .010 * np.sin(np.arctan2(p[:, 0] - c[0], p[:, 2] - c[2]) * 8 + 5 * noise(p, 8)) * smooth(c[1] - .02, c[1] + .12, p[:, 1]) + .016 * (noise(p, 15) - .5)
    r = np.random.default_rng(2)
    for s in (1, -1):
        c = A(s * .36, 1.255, .06 * s)
        o.add("sack", ell(c, (.088, .105, .115)), "chest", bump=fold(c))
        o.add("sack", tube([c + A(0, .07, 0), c + A(.01, .125, .0), c + A(.015, .165, .01)], [.045, .016, .036], 9), "chest", k=.03, bump=fold(c))
        o.add("seil", tube([c + A(.01 + .021 * np.cos(a), .125, .021 * np.sin(a)) for a in np.linspace(0, 2 * np.pi, 9)], [.007, .007], 14), "chest")
        for i in range(7):
            q = A(s * .36 + r.uniform(-.05, .05), 1.225 + r.uniform(0, .05), -.11 * s + r.uniform(-.06, .06))
            o.add("stein", box(q, r.uniform(.028, .050, 3), rot(*r.uniform(0, 90, 3)), .012), "chest", bump=lambda p: .007 * fbm(p, 30, 3))
    return o


def back_frame():
    """Rückengestell des Helden (Technik „Pack Frame“), im Raum seiner Ruhehaltung: Stangen, Sprossen, Trageboden, Riemen."""
    o = Body(Quad(), (-.30, .88, -.62), (.30, 1.86, .16), .0045)
    grain = lambda p: .004 * fbm(p * A(1, .25, 1), 50, 2)
    for s in (1, -1):
        o.add("holz", tube([A(s * .175, .95, -.30), A(s * .165, 1.35, -.275), A(s * .135, 1.76, -.33)], [.017, .013], 14), "chest", bump=grain)
        o.add("holz", tube([A(s * .15, .985, -.28), A(s * .145, .97, -.42), A(s * .13, 1.0, -.53)], [.014, .010], 9), "chest", bump=grain)
        o.add("leder", tube([A(s * .10, 1.60, -.29), A(s * .125, 1.60, -.10), A(s * .13, 1.52, .06), A(s * .15, 1.36, .10), A(s * .19, 1.20, -.04), A(s * .17, 1.10, -.28)], [.015, .015], 26), "chest")
    for y, w, z in ((1.02, .20, -.298), (1.24, .19, -.280), (1.46, .18, -.288), (1.68, .165, -.318)):
        o.add("holz", tube([A(-w, y, z), A(0, y + .012, z - .012), A(w, y, z)], [.012, .012], 8), "chest", bump=grain)
        for s in (1, -1):
            o.add("seil", ell((s * (w - .025), y, z), (.022, .024, .024)), "chest", bump=lambda p: .003 * np.sin(p[:, 1] * 420))
    for x in (-.09, 0, .09):
        o.add("holz", cap((x, .985, -.29), (x, .985, -.50), .010), "chest", bump=grain)
    return o


def back_wood():
    """Last auf dem Rückengestell: Scheite längs, zweimal verschnürt."""
    o = Body(Quad(), (-.34, .96, -.64), (.34, 1.92, -.22), .0045)
    r = np.random.default_rng(8)
    for z, xs in ((-.355, (-.115, -.035, .045, .125)), (-.435, (-.08, .0, .08)), (-.50, (-.04, .045))):
        for i, x in enumerate(xs):
            k = r.uniform(.036, .044); a, b = A(x, 1.02, z), A(x + r.uniform(-.03, .03), r.uniform(1.62, 1.86), z + r.uniform(-.01, .015))
            log = cut(tube([a, (a + b) / 2 + A(r.uniform(-.01, .01), 0, 0), b], [k, k * .92], 7), (a + A(0, .02, 0), (0, -1, 0)), (b - A(0, .03, 0), (r.uniform(-.25, .25), 1, .1)))
            o.add("rinde", log, "chest", bump=lambda p, i=i: .009 * (np.abs(fbm(p * A(1, .18, 1) + i, 34, 3)) - .3))
    for y in (1.20, 1.50):
        o.add("seil", tube([A(np.cos(a) * .185, y, -.42 + np.sin(a) * .135) for a in np.linspace(0, 2 * np.pi, 13)], [.010, .010], 36), "chest", bump=lambda p: .003 * np.sin((p[:, 0] + p[:, 1] + p[:, 2]) * 300))
    return o


def flow(p):
    """Haarstrich: am Rumpf nach hinten unten, am Hals vom Kamm hinab, an den Beinen abwärts, am Kopf von der Nase hinauf."""
    leg = smooth(.86, .70, p[:, 1])[:, None]
    neck = (smooth(.38, .56, p[:, 2]) * (1 - leg[:, 0]))[:, None]
    head = (smooth(.94, 1.0, p[:, 2]))[:, None]
    d = A(0, -.45, -1) * (1 - leg) + A(0, -1, -.12) * leg
    d = d * (1 - neck) + A(0, -1, -.55) * neck
    return unit(d * (1 - head) + A(0, .10, -1) * head + .35 * np.stack([fbm(p, 5, 2), fbm(p + 9, 5, 2), fbm(p + 4, 5, 2)], -1))


COAT, DARK, MEAL = A(.185, .162, .142), A(.052, .045, .043), A(.44, .40, .345)


def coat(p, n, cur):
    """Fellfarbe: Aalstrich, Schulterkreuz, mehliges Maul, heller Bauch, Zebrastreifen an den Beinen, Asche auf dem Rücken."""
    x, y, z = np.abs(p[:, 0]), p[:, 1], p[:, 2]
    n1, n2 = fbm(p, 7, 4), fbm(p + 3, 30, 3)
    mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[:, None]
    f = flow(p); side = unit(np.cross(f, n))
    strand = np.zeros(len(p))
    for fr, w in ((150, .55), (75, .45)):                                                          # Strähnen längs des Haarstrichs
        strand += w * (noise(np.stack([(p * side).sum(1), (p * f).sum(1) * .16 + n1 * .02, p @ n.mean(0) * 0], -1) + p * .12, fr) - .5) * 2
    c = np.tile(COAT, (len(p), 1)) * (1 + .22 * n1 + .16 * n2)[:, None]
    ax = (p - POLL) @ unit(A(0, -.62, .78))
    head = smooth(.93, 1.0, z)
    c = mix(c, MEAL, smooth(.30, .41, ax + .03 * n1) * head * .92)                                 # Maul
    c = mix(c, MEAL, smooth(.96, .80, y + .05 * n1) * smooth(.74, .80, y) * smooth(.14, .02, x - .04) * smooth(.45, .25, np.abs(z + .05)) * .6)
    c = mix(c, MEAL * .8, smooth(.10, .02, x) * smooth(.45, .75, y) * smooth(.80, .70, y) * .5)    # Beine innen
    c = mix(c, DARK, smooth(.032, .014, x + .006 * n2) * (n[:, 1] > .2) * smooth(1.1, 1.2, y) * (z < .45) * .9)
    c = mix(c, DARK, smooth(.034, .016, np.abs(z - .34 + (1.35 - y) * .12) + .006 * n2) * smooth(1.04, 1.16, y) * .85)
    low = smooth(.62, .36, y)
    c = mix(c, DARK * 1.3, low * .75)
    c = mix(c, DARK, smooth(.35, .75, np.sin(y * 88 + 3 * n1)) * smooth(.36, .46, y) * smooth(.84, .70, y) * .65)
    c = mix(c, DARK * .8, smooth(1.53, 1.60, y) * smooth(1.70, 1.80, y))                           # Ohrspitzen
    c = c * (1 + .75 * strand)[:, None]
    c = mix(c, c * .42, smooth(.05, -.35, cur[:, 1]) * .8 + smooth(0, -.3, cur[:, 0]) * .3)
    c = mix(c, A(.40, .385, .37), smooth(.45, 1., n[:, 1]) * smooth(-.1, .6, fbm(p + 13, 11, 4)) * .45)   # Asche liegt oben auf
    c = mix(c, A(.12, .098, .082), smooth(.45, .10, y + .10 * n1) * .55)                           # Schlamm
    scar = smooth(.008, .003, np.abs(z + .56 + .5 * (y - 1.05) + .012 * np.sin(y * 60))) * smooth(.11, .08, np.abs(y - 1.05)) * (p[:, 0] > 0)
    c = mix(c, A(.36, .25, .22), scar * .9)
    nose = smooth(.485, .515, ax) * head
    c = mix(c, A(.13, .105, .10), nose * .85)
    return np.clip(c, .012, 1), .84 - .30 * nose + .08 * n2


def paint(p, n, mat, cur):
    col, rough, met, glow = painter(cloth=A(.205, .135, .105), bone=BONE)(p, n, mat, cur)
    n1, n2, n3 = fbm(p, 9, 4), fbm(p + 5, 38, 3), noise(p, 160) - .5
    mix = lambda a, b, t: a + (b - a) * np.clip(t, 0, 1)[:, None]
    i = mat == "fell"
    if i.any():
        col[i], rough[i] = coat(p[i], n[i], cur[i])
    for m, base, r in (("korb", A(.200, .145, .090), .85), ("bronze", A(.30, .20, .10), .42), ("rinde", A(.115, .092, .078), .95), ("sack", A(.275, .225, .160), .95), ("stein", A(.19, .185, .185), .9)):
        i = mat == m
        if not i.any():
            continue
        c = base * (1 + .35 * n1 + .25 * n2 + .45 * n3)[:, None]
        if m == "rinde":                                                                           # Schnittflächen hell mit Ringen
            end = smooth(.75, .9, np.abs(n[:, 2 if np.ptp(p[:, 2]) > .8 else 1]))
            c = mix(c, A(.36, .26, .165) * (1 + .5 * n3 + .3 * n1)[:, None], end)
        c = mix(c, base * .25, smooth(.05, -.35, cur[:, 1]) * .85 + smooth(.0, -.3, cur[:, 0]) * .4)
        c = mix(c, base * 1.7 + .02, smooth(.10, .45, cur[:, 0]) * .55)
        if m == "bronze":
            c = mix(c, A(.12, .17, .14), smooth(.0, .6, n1) * .7)
            met[i] = .85
        col[i], rough[i] = c[i], r
    return col, rough, met, glow


# --- Haarbüschel ---------------------------------------------------------------------------------------------------------
def tuft_atlas(path, cols=8, w=128, h=256, s=3):
    """Acht Büschel nebeneinander, Wurzel oben: Helligkeit + Deckung."""
    from PIL import ImageDraw
    r = np.random.default_rng(4)
    im = Image.new("LA", (cols * w * s, h * s), (110, 0))
    dr = ImageDraw.Draw(im)
    for c in range(cols):
        for k in range(46):
            x0 = r.normal(.5, .13); x1 = .5 + (x0 - .5) * r.uniform(.9, 2.3) + r.normal(0, .05); l = r.uniform(.55, .98) * (1 - abs(x0 - .5) * .7)
            b = r.normal(0, .07); tone = r.uniform(135, 225)
            t = np.linspace(0, 1, 14)
            xs = np.clip(x0 + (x1 - x0) * t ** 1.4 + b * np.sin(t * np.pi), .03, .97)
            for j in range(13):
                dr.line([((c + xs[j]) * w * s, t[j] * l * h * s), ((c + xs[j + 1]) * w * s, t[j + 1] * l * h * s)],
                        fill=(int(tone * (.78 + .22 * t[j])), 255), width=max(1, int((4.2 - 3.2 * t[j]) * s * .9)))
    im = im.resize((cols * w, h), Image.LANCZOS)
    a = np.array(im).astype(float)
    solid = a[..., 1] > 40                                                                         # Farbe über den Rand ziehen
    ix = ndi.distance_transform_edt(~solid, return_indices=True)[1]
    g = a[..., 0][ix[0], ix[1]]
    Image.fromarray(np.dstack([g, g, g, a[..., 1]]).astype(np.uint8)).save(path)


def hair(hi, bones, name):
    """Büschel auf dem Fell: kurz am Rumpf, zottig an Bauch, Brust, Backen und Fesseln; Stehmähne; Schweifquaste."""
    r = np.random.default_rng(9)
    V, N, F = hi["v"], hi["n"], hi["f"]
    F = F[(hi["mat"][F] == "fell").all(1)]
    P, A_ = V[F].mean(1), np.linalg.norm(np.cross(V[F[:, 1]] - V[F[:, 0]], V[F[:, 2]] - V[F[:, 0]]), axis=1)
    x, y, z = np.abs(P[:, 0]), P[:, 1], P[:, 2]
    face, ear = z > .955, (y > 1.52) & (z < .97) & (x > .035)
    shag = np.maximum.reduce([smooth(.92, .78, y) * (y > .72) * (np.abs(z) < .45) * smooth(.2, .1, x), smooth(.50, .62, z) * smooth(1.30, 1.0, y) * (y > .8) * .8,
                              smooth(.24, .15, y) * (y > .10) * 1.0, ((z > .9) & (z < 1.10) & (y < 1.33)) * .55])
    L = (.050 + .075 * shag) * np.where(y < .7, .75, 1) * np.where(ear, .55, 1)
    L[(y < .24)] = .048
    dens = A_ * np.where(face & (shag < .2), .25, 1) * np.where(ear, .8, 1) * (1 + shag) * np.where((z > 1.2), 0, 1) * np.where((y < .70) & (y > .24), .8, 1) * (y > .10)
    pick = r.choice(len(F), 3600, p=dens / dens.sum())
    p, n, l = P[pick], unit(N[F[pick]].mean(1)), L[pick] * r.uniform(.75, 1.3, len(pick))
    d = flow(p); d = unit(d - n * (d * n).sum(1, keepdims=True))
    col = coat(p, n, np.zeros((len(p), 3)))[0]
    w = l * r.uniform(.55, .85, len(l))
    lift = np.where(y[pick] < .24, .16, .10 + .20 * shag[pick])
    sets = [(p - n * .004, d, n, l, w, lift, col, np.full(len(p), -1))]
    q = np.linspace(0, 1, 74)                                                                      # Stehmähne vom Widerrist bis zur Stirn
    c = spline([A(0, 1.355, .36), A(0, 1.445, .60), A(0, 1.555, .80), A(0, 1.565, .92), A(0, 1.50, 1.01)], 74)
    for k in range(4):
        m = c + r.normal(0, .007, c.shape) * A(1, .4, 1)
        up = unit(A(0, 1, -.22) + r.normal(0, .16, c.shape) + A(.18, 0, 0) * (k - 1.5))
        nn = unit(np.stack([np.ones(74) * (1 if k % 2 else -1), np.zeros(74), r.normal(0, .5, 74)], -1))
        nn = unit(nn - up * (nn * up).sum(1, keepdims=True))
        ln = (.075 + .035 * np.sin(q * np.pi)) * r.uniform(.8, 1.2, 74)
        sets.append((m, up, nn, ln, ln * .75, np.full(74, .05), np.tile(DARK * 1.2, (74, 1)) * r.uniform(.7, 1.6, (74, 1)), np.full(74, -1)))
    t = r.uniform(.35, 1, 150) ** .7                                                               # Schweif
    c = spline([A(0, 1.17, -.76), A(0, .98, -.83), A(0, .76, -.85), A(0, .62, -.85)], 100)[(t * 99).astype(int)]
    a = r.uniform(0, 2 * np.pi, 150); nn = np.stack([np.sin(a), np.zeros(150), np.cos(a)], -1)
    sets.append((c + nn * .010, unit(A(0, -1, 0) + nn * .07), nn, r.uniform(.17, .32, 150) * (.5 + .5 * t), np.full(150, .055), np.full(150, .06),
                 np.tile(DARK * 1.1, (150, 1)) * r.uniform(.7, 1.7, (150, 1)), np.full(150, -1)))
    Vs, Ns, Ts, Us, Cs, Ws, Fs, base = [], [], [], [], [], [], [], 0
    for p, d, n, l, w, lift, col, _ in sets:
        s = unit(np.cross(d, n)); W = bones.weights(p); u = r.integers(0, 8, len(p)) / 8
        for j, t in enumerate((0, .5, 1)):                                                         # drei Reihen: hebt sich ab und hängt über
            q = p + d * (l * t)[:, None] + n * (l * lift * np.sin(t * 2.2))[:, None] - A(0, 1, 0) * (l * .12 * t * t)[:, None]
            for e in (-1, 1):
                Vs.append(q + s * (e * w * .5)[:, None]); Ns.append(unit(n + d * .15 * t)); Ts.append(s)
                Us.append(np.stack([u + .125 * (.5 + e * .48), np.full(len(p), .01 + .98 * t)], -1)); Cs.append(col); Ws.append(W)
        k = len(p); i = np.arange(k)
        for j in (0, 2):
            v = [base + (j + o) * k + i for o in range(4)]
            Fs += [np.stack([v[0], v[1], v[2]], -1), np.stack([v[1], v[3], v[2]], -1)]
        base += 6 * k
    V, N, T, U, C, W, F = (np.concatenate(a) for a in (Vs, Ns, Ts, Us, Cs, Ws, Fs))
    top = np.argsort(-W, 1)[:, :4]; w4 = np.take_along_axis(W, top, 1); w4 /= w4.sum(1, keepdims=True)
    with open(f"{OUT}/{name}.bin", "wb") as o:
        for a, ty in ((V, "f4"), (N, "f4"), (T, "f4"), (U, "f4"), (top, "i4"), (w4, "f4"), (F, "i4"), (np.hstack([C, np.ones((len(C), 1))]), "f4")):
            o.write(a.astype(ty).tobytes())
    json.dump({"skelett": True, "farbe": True, "punkte": len(V), "dreiecke": len(F), "knochen": bones.names, "eltern": bones.par, "pos": bones.pos.tolist()}, open(f"{OUT}/{name}.json", "w"))
    print(name, "Büschel", len(F) // 4)


def part(o, *mats):
    """Nur diese Schichten als Netz."""
    keep = o.f
    o.f = {m: keep[m] for m in keep if m in mats}
    hi = o.mesh()
    o.f = keep
    return hi


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True); os.makedirs(TEX, exist_ok=True)
    B = Quad()
    if "trage" in sys.argv:                                                                        # nur das Rückengestell
        for name, l in (("trage", back_frame()), ("trage_holz", back_wood())):
            export(name, l.mesh(), B, paint, 1800, {}, OUT, TEX, "starr", 2)
        sys.exit()
    o = Body(B, (-.56, -.02, -.98), (.56, 1.90, 1.42), .0062)
    body(o, sys.argv[1])
    gear(o)
    hi = part(o, "fell", "horn")
    gr = part(o, *[m for m in o.f if m not in ("fell", "horn")])
    if "vorschau" in sys.argv:
        sys.path.insert(0, "/tmp")
        from pv import view
        c = [paint(h["v"], h["n"], h["mat"], h["cur"])[0] for h in (hi, gr)]
        al = join([hi, gr])
        S = 760
        im = Image.new("RGB", (S * 3, S * 2))
        for i, y in enumerate((1.5708, .75, 0)):
            im.paste(view(hi["v"], hi["f"], y, S), (i * S, 0))
            im.paste(view(al["v"], al["f"], y, S, np.vstack(c) ** .6), (i * S, S))
        im.save("/tmp/tier.png"); sys.exit()
    rigid = lambda v, m, W, b: W
    export("maultier", hi, B, paint, 9000, {}, OUT, TEX, rigid, 1)
    hair(hi, B, "haar")
    tuft_atlas(TEX + "/haar.png")
    export("packzeug", gr, B, paint, 11000, {}, OUT, TEX, rigid, 1)
    for name, l in (("last_holz", wood_load()), ("last_sack", sack_load()), ("trage", back_frame()), ("trage_holz", back_wood())):
        export(name, l.mesh(), B, paint, 2200, {}, OUT, TEX, "starr", 2)
