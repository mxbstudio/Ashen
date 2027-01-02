"""Baukasten für Gegner-Figuren aus Formeln (22.12.): Körper aus Abstandsfeldern im Raster, daraus feines Netz,
ausgedünntes Spielnetz mit UV, Gewichte fürs Skelett der Puppe und gebackene Texturen. Benutzt von gegner_formen.py.
Raum = Ruhehaltung der Puppe (T-Haltung): x links, y oben, z vorn, in Metern."""
import json, os
import numpy as np
from scipy import ndimage as ndi
from scipy.spatial import cKDTree
from skimage.measure import marching_cubes
import fast_simplification, xatlas
from PIL import Image

A = lambda *v: np.array(v, float)
unit = lambda v: v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)
smooth = lambda a, b, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - a) / (b - a), 0, 1))
FAR = .08


# --- Rauschen -----------------------------------------------------------------------------------------------------------
_LAT = np.random.default_rng(7).random((48, 48, 48)).astype(np.float32)


def noise(p, f):
    q = np.asarray(p, np.float32) * f + 17.3
    return ndi.map_coordinates(_LAT, [q[..., i] % 47 for i in range(3)], order=1, mode="grid-wrap")


def fbm(p, f, n=4):
    """Mittel 0, etwa ±1."""
    return sum((noise(p * A(1, 1, 1), f * 2.03 ** i) - .5) * 2 / 1.7 ** i for i in range(n)) * .75


def cells(p, f, seed=3):
    """Abstand zur Zellgrenze (0 = Riss) eines Voronoi-Musters."""
    r = np.random.default_rng(seed)
    q = p * f
    lo = np.floor(q.min(0)) - 1
    n = (np.ceil(q.max(0)) + 1 - lo).astype(int)
    g = np.stack(np.meshgrid(*[np.arange(k) for k in n], indexing="ij"), -1).reshape(-1, 3)
    d = cKDTree(lo + g + r.random(g.shape)).query(q, 2)[0]
    return d[:, 1] - d[:, 0]


# --- Grundformen: (Kasten, Funktion(P)) ---------------------------------------------------------------------------------
def cap(a, b, ra, rb=None):
    a, b = A(*a), A(*b)
    rb = ra if rb is None else rb
    r, ba = max(ra, rb), b - a
    def f(p):
        h = np.clip(((p - a) @ ba) / max(ba @ ba, 1e-9), 0, 1)
        return np.linalg.norm(p - a - h[..., None] * ba, axis=-1) - (ra + (rb - ra) * h)
    return np.minimum(a, b) - r, np.maximum(a, b) + r, f


def rot(x=0, y=0, z=0):
    """Drehung in Grad (erst x, dann y, dann z)."""
    x, y, z = np.radians([x, y, z])
    X = A((1, 0, 0), (0, np.cos(x), -np.sin(x)), (0, np.sin(x), np.cos(x)))
    Y = A((np.cos(y), 0, np.sin(y)), (0, 1, 0), (-np.sin(y), 0, np.cos(y)))
    Z = A((np.cos(z), -np.sin(z), 0), (np.sin(z), np.cos(z), 0), (0, 0, 1))
    return Z @ Y @ X


def ell(c, r, R=np.eye(3)):
    c, r = A(*c), A(*r)
    def f(p):
        q = (p - c) @ R
        k = np.linalg.norm(q / r, axis=-1)
        return k * (k - 1) / np.maximum(np.linalg.norm(q / r ** 2, axis=-1), 1e-6)
    e = np.sqrt((R ** 2) @ (r ** 2))
    return c - e, c + e, f


def box(c, h, R=np.eye(3), rd=.004):
    c, h = A(*c), A(*h)
    def f(p):
        q = np.abs((p - c) @ R) - h + rd
        return np.linalg.norm(np.maximum(q, 0), axis=-1) + np.minimum(q.max(-1), 0) - rd
    e = np.abs(R) @ h
    return c - e, c + e, f


def spline(pts, n):
    p = np.array(pts, float)
    p = np.vstack([2 * p[0] - p[1], p, 2 * p[-1] - p[-2]])
    t = np.linspace(0, len(p) - 3 - 1e-6, n)
    i = t.astype(int); u = (t - i)[:, None]
    a, b, c, d = p[i], p[i + 1], p[i + 2], p[i + 3]
    return .5 * (2 * b + (c - a) * u + (2 * a - 5 * b + 4 * c - d) * u ** 2 + (3 * b - a - 3 * c + d) * u ** 3)


def tube(pts, rad, n=14):
    """Weiche Kurve mit wechselnder Dicke (Horn, Rippe, Sehne, Kralle)."""
    c = spline(pts, n)
    r = np.interp(np.linspace(0, 1, n), np.linspace(0, 1, len(rad)), rad)
    caps = [cap(c[i], c[i + 1], r[i], r[i + 1])[2] for i in range(n - 1)]
    m = r.max()
    return c.min(0) - m, c.max(0) + m, lambda p: np.min([g(p) for g in caps], 0)


def slab(poly, o, u, v, t, edge=1.0):
    """Vieleck (2D) als Platte mit Schneide: Ebene aus o + u·x + v·y, halbe Dicke t, zum Rand hin dünner (edge)."""
    o, u, v = A(*o), unit(A(*u)), unit(A(*v))
    w, P = np.cross(u, v), np.array(poly, float)
    Q = np.roll(P, -1, 0)
    def f(p):
        q = np.stack([(p - o) @ u, (p - o) @ v], -1)
        d, s = np.full(q.shape[:-1], 1e9), np.ones(q.shape[:-1])
        for a, b in zip(P, Q):
            e, k = b - a, q - a
            h = np.clip((k @ e) / (e @ e), 0, 1)
            d = np.minimum(d, ((k - h[..., None] * e) ** 2).sum(-1))
            c = np.stack([q[..., 1] >= a[1], q[..., 1] < b[1], e[0] * k[..., 1] > e[1] * k[..., 0]])
            s = np.where(c.all(0) | ~c.any(0), -s, s)
        d = np.sqrt(d) * s
        z = np.abs((p - o) @ w)
        return np.maximum(d, (z - np.clip(-d * edge + .003, .003, t)) * .8)
    c = np.array([o + u * a + v * b for a, b in poly])
    return c.min(0) - t, c.max(0) + t, f


def mirror(prim):
    lo, hi, g = prim
    return A(-hi[0], lo[1], lo[2]), A(-lo[0], hi[1], hi[2]), lambda p: g(p * A(-1, 1, 1))


def cut(prim, *planes):
    """Form an Ebenen (Punkt, Außenrichtung) abschneiden."""
    lo, hi, g = prim
    ps = [(A(*o), unit(A(*n))) for o, n in planes]
    return lo, hi, lambda p: np.max([g(p)] + [(p - o) @ n for o, n in ps], 0)


def hollow(prim, t):
    lo, hi, g = prim
    return lo - t, hi + t, lambda p: np.abs(g(p)) - t


def skirt(y0, y1, r0, r1, c=(0, 0), squash=1.0, folds=9, depth=.018, hem=.12, t=.006, seed=0., open_=None):
    """Stoffbahn rundum (Rock, Kutte): Radius r0 oben → r1 unten, Falten, ausgerissener Saum. open_ = (Winkel, Breite) Schlitz."""
    m = max(r0, r1) + depth * 2 + .02
    lo, hi = A(c[0] - m, y1 - hem * .3, c[1] - m), A(c[0] + m, y0, c[1] + m)
    def f(p):
        x, y, z = p[..., 0] - c[0], p[..., 1], (p[..., 2] - c[1]) / squash
        a = np.arctan2(x, z)
        k = np.clip((y0 - y) / (y0 - y1), 0, 1)
        ring = np.stack([np.sin(a) * 1.3, y * .8 + seed, np.cos(a) * 1.3], -1)
        w = np.sin(a * folds + 3.0 * noise(ring, 1.7) + seed) * .6 + (noise(ring, 4.) - .5) * 1.3
        d = np.abs(np.hypot(x, z) - (r0 + (r1 - r0) * k ** .8) - depth * w * k ** .6) - t
        rip = y1 + hem * (np.abs(((a * folds / 2.4 + seed + 2 * noise(ring, 2.2)) % 1) - .5) * 2 * .6 + noise(ring, 7.) * .7)
        d = np.maximum(d * .7, (rip - y) * .5)
        if open_:
            q = np.abs((a - np.radians(open_[0]) + np.pi) % (2 * np.pi) - np.pi)
            d = np.maximum(d, (np.radians(open_[1]) * (.25 + k) - q) * r1)
        return np.maximum(d, y - y0)
    return lo, hi, f


def cape(y0, y1, w0, w1, z, bulge=.05, folds=6, depth=.02, hem=.25, t=.006, seed=0., x0=0., sign=-1):
    """Umhang/Lappen: Bahn vor (sign 1) oder hinter (−1) dem Körper; z(y) als Stützpunkte [(y, z)…]."""
    ys, zs = zip(*sorted(z))
    m = max(w0, w1) + .03
    lo, hi = A(x0 - m, y1, min(zs) - bulge - depth * 2), A(x0 + m, y0, max(zs) + bulge + depth * 2)
    def f(p):
        x, y = p[..., 0] - x0, p[..., 1]
        k = np.clip((y0 - y) / (y0 - y1), 0, 1)
        w = w0 + (w1 - w0) * k
        q = np.stack([x * 6, y * 1.2 + seed, x * 0], -1)
        zz = np.interp(y, ys, zs) - sign * bulge * (x / w) ** 2 + depth * k ** .5 * (np.sin(x / w * folds * 2.2 + 3 * noise(q, 1.) + seed) * .7 + noise(q, 3.) - .5)
        rip = y1 + hem * (np.abs(((x / w * folds / 2 + seed) % 1) - .5) * 1.3 + noise(q, 5.) * .7)
        d = np.maximum((np.abs(p[..., 2] - zz) - t) * .7, (rip - y) * .5)
        return np.maximum(np.maximum(d, y - y0), np.abs(x) - w * (1 - .12 * noise(q, 4.)))
    return lo, hi, f


# --- Skelett ------------------------------------------------------------------------------------------------------------
class Bones:
    """Ruhehaltung der Puppe, Knochenlängen nach stretch (Knochen → Faktor auf den Abstand zum Eltern-Knochen)."""
    def __init__(self, src, stretch):
        d = json.load(open(src))
        self.names = list(d["bones"])
        par = [self.names.index(d["bones"][n][0]) if d["bones"][n][0] else -1 for n in self.names]
        old = np.array([d["bones"][n][1] for n in self.names], float)
        new, done = old.copy(), {-1}
        while len(done) <= len(par):
            for i, q in enumerate(par):
                if q in done and i not in done:
                    if q >= 0:
                        new[i] = new[q] + (old[i] - old[q]) * stretch.get(self.names[i], 1.0)
                    done.add(i)
        self.J = {n: new[i] for i, n in enumerate(self.names)}
        self.pos = new
        # Oberfläche der Puppe auf die neuen Längen gezogen: von ihr kommen die Gewichte
        v = np.array(d["v"]).reshape(-1, 3)
        b = np.array(d["b"]).reshape(-1, 4); w = np.array(d["w"]).reshape(-1, 4)
        self.idx = {n: i for i, n in enumerate(self.names)}
        glob = np.array([self.idx[n] for n in d["binds"]])[b]
        v = v + ((new - old)[glob] * w[..., None]).sum(1)
        F = np.array(d["i"]).reshape(-1, 3)
        W = np.zeros((len(v), len(self.names)))
        np.add.at(W, (np.arange(len(v))[:, None], glob), w)
        for i in range(len(self.names)):       # Finger gehören zur Hand (Krallen sind fest)
            n = self.names[i]
            if any(n.startswith(k) for k in ("index", "middle", "ring", "pinky", "thumb")):
                W[:, self.idx["hand_" + n[-1]]] += W[:, i]; W[:, i] = 0
        self.tree = cKDTree(np.vstack([v, v[F].mean(1)]))
        self.W = np.vstack([W, W[F].mean(1)])

    def weights(self, p):
        d, i = self.tree.query(p, 6)
        w = 1 / (d + .004) ** 2
        return (self.W[i] * (w / w.sum(1, keepdims=True))[..., None]).sum(1)


# --- Körper im Raster -----------------------------------------------------------------------------------------------------
class Body:
    def __init__(self, bones, lo, hi, h=.0045):
        self.b, self.h, self.lo = bones, h, A(*lo)
        self.n = np.ceil((A(*hi) - self.lo) / h).astype(int)
        self.f, self.w = {}, {}

    def _span(self, prim, m):
        a = np.clip(((prim[0] - m - self.lo) / self.h).astype(int), 0, self.n)
        b = np.clip(((prim[1] + m - self.lo) / self.h).astype(int) + 2, 0, self.n)
        s = tuple(slice(i, j) for i, j in zip(a, b))
        g = np.meshgrid(*[self.lo[i] + self.h * np.arange(a[i], b[i]) for i in range(3)], indexing="ij")
        return s, np.stack(g, -1).astype(np.float32)

    def add(self, mat, prim, bone=None, k=.0, m=False, bump=None):
        """Form anfügen. mat = Schicht, bone = fester Knochen (sonst Gewichte der Puppe), k = weiche Naht, m = auch gespiegelt
        ("r" = nur gespiegelt), bump(P) = Verschiebung nach außen."""
        if mat not in self.f:
            self.f[mat] = np.full(self.n, FAR, np.float32)
            self.w[mat] = np.full(self.n, -1, np.int8)
        if m:
            sw = bone[:-2] + "_r" if bone and bone.endswith("_l") else bone
            self.add(mat, mirror(prim), sw, k, bump=None if bump is None else (lambda p: bump(p * A(-1, 1, 1))))
            if m == "r":
                return self
        s, P = self._span(prim, k + .02)
        if P.size == 0:
            return self
        d = prim[2](P)
        if bump is not None:
            near = np.abs(d) < .03
            d[near] -= bump(P[near])
        F, Wb = self.f[mat][s], self.w[mat][s]
        win = d < F
        Wb[win] = -1 if bone is None else self.b.idx[bone]
        if k > 0:
            q = np.clip(.5 + .5 * (F - d) / k, 0, 1)
            F[...] = F * (1 - q) + d * q - k * q * (1 - q)
        else:
            np.minimum(F, d, out=F)
        return self

    def wrap(self, mat, src, t, keep, bone=None):
        """Schicht über eine andere ziehen (Hemd, Harnisch): t(P) = Dicke, keep(P) > 0 = hier vorhanden (m vom Rand)."""
        if mat not in self.f:
            self.f[mat] = np.full(self.n, FAR, np.float32)
            self.w[mat] = np.full(self.n, -1, np.int8)
        i = np.nonzero(np.abs(self.f[src]) < .07)
        P = self.lo + self.h * np.stack(i, -1)
        d = np.maximum(self.f[src][i] - (t(P) if callable(t) else t), -keep(P)).astype(np.float32)
        win = d < self.f[mat][i]
        j = tuple(q[win] for q in i)
        self.f[mat][j] = d[win]
        self.w[mat][j] = -1 if bone is None else self.b.idx[bone]
        return self

    def carve(self, mat, prim, k=.0, m=False):
        """Form herausschneiden (weich)."""
        s, P = self._span(prim, k + .02)
        d, F = -prim[2](P), self.f[mat][s]
        if k > 0:
            q = np.clip(.5 - .5 * (F - d) / k, 0, 1)
            F[...] = F * (1 - q) + d * q + k * q * (1 - q)
        else:
            np.maximum(F, d, out=F)
        if m:
            self.carve(mat, mirror(prim), k)
        return self

    def roughen(self, mat, fn, band=.02):
        """Oberfläche einer Schicht verschieben: fn(P) nach außen (m)."""
        i = np.nonzero(np.abs(self.f[mat]) < band)
        P = self.lo + self.h * np.stack(i, -1)
        self.f[mat][i] -= fn(P).astype(np.float32)
        return self

    def part_legs(self, y=.80, gap=.007):
        """Beine trennen, damit dicke Stiefel und Schienen nicht zusammenwachsen (nicht der Stoff)."""
        g = [self.lo[i] + self.h * np.arange(self.n[i]) for i in range(3)]
        s = np.s_[:, :np.searchsorted(g[1], y)]
        for m in set(self.f) - {"stoff", "umhang"}:
            np.maximum(self.f[m][s], (gap - np.abs(g[0]))[:, None, None], out=self.f[m][s])
        return self

    def mesh(self):
        """Feines Netz: Punkte, Normalen, Dreiecke, Schicht je Punkt, fester Knochen, Wölbung (fein, mittel, grob: >0 = Kante)."""
        mats = list(self.f)
        best, which = self.f[mats[0]].copy(), np.zeros(self.n, np.int8)
        for i, m in enumerate(mats[1:], 1):
            q = self.f[m] < best
            best[q] = self.f[m][q]; which[q] = i
        best = np.pad(best, 1, constant_values=FAR)
        v, f, _, _ = marching_cubes(best, 0.0)
        cc = ndi.label(best < 0)[0]                             # Krümel weg (unter 60 Zellen)
        size = np.bincount(cc.ravel())
        g = np.clip(np.round(v).astype(int), 1, np.array(best.shape) - 2)
        lab = np.max([cc[tuple((g + o).T)] for o in ((0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 1), (0, 0, -1))], 0)
        ok = size[lab] > 60
        f = f[ok[f].all(1)]
        used, inv = np.unique(f, return_inverse=True)
        v, f, g = v[used], inv.reshape(-1, 3), g[used] - 1
        solid = (best < 0).astype(np.float32)
        cur = []
        for sg in (1.6, 4., 11.):
            if sg > 3:
                z = 2 if sg < 6 else 4
                small = ndi.gaussian_filter(solid[::z, ::z, ::z], sg / z)
                cur.append((.5 - ndi.map_coordinates(small, (v / z).T, order=1)) * 2)
            else:
                cur.append((.5 - ndi.map_coordinates(ndi.gaussian_filter(solid, sg), v.T, order=1)) * 2)
        G = np.stack([ndi.map_coordinates(ndi.gaussian_filter(best, .7, order=o), v.T, order=1) for o in ((1, 0, 0), (0, 1, 0), (0, 0, 1))], -1)
        P = v[f]
        if (np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0]) * G[f[:, 0]]).sum() < 0:
            f = f[:, ::-1]
        t = tuple(g.T)
        mat = which[t]
        fix = np.array([self.w[m][t] for m in mats])[mat, np.arange(len(v))]
        return {"v": self.lo + (v - 1) * self.h, "n": unit(G), "f": f, "mat": np.array(mats)[mat], "fix": fix, "cur": np.array(cur).T}


def join(ms):
    base, F = 0, []
    for m in ms:
        F.append(m["f"] + base); base += len(m["v"])
    out = {k: np.concatenate([m[k] for m in ms]) for k in ("v", "n", "mat", "fix", "cur")}
    out["f"] = np.vstack(F)
    return out


# --- Spielnetz und Texturen ----------------------------------------------------------------------------------------------
def export(name, hi, bones, paint, tris, stretch, out, pics, cloth=None, half=2):
    """paint(P, N, Schicht, Wölbung) → Farbe (sRGB 0–1), Rauheit, Metall, Glut (0–1). cloth(P, Schicht, W) ändert Gewichte."""
    size = 1024              # gebacken wird fein, gespeichert halb so groß (half): mehr sieht man aus der Spielkamera nicht
    col, rough, metal, glow = paint(hi["v"], hi["n"], hi["mat"], hi["cur"])
    v, f = fast_simplification.simplify(hi["v"].astype(np.float32), hi["f"].astype(np.int32), 1 - tris / len(hi["f"]), agg=3)
    while len(f) > tris * 1.1:                                  # hört manchmal zu früh auf
        n = len(f)
        v, f = fast_simplification.simplify(v, f, 1 - tris / n, agg=8)
        if len(f) > n * .97:
            break
    f = f.astype(int)
    P = v[f]
    fn = np.cross(P[:, 1] - P[:, 0], P[:, 2] - P[:, 0])
    n = np.zeros_like(v)
    for k in range(3):
        np.add.at(n, f[:, k], fn)
    n = unit(n)
    T6 = cKDTree(np.hstack([hi["v"], hi["n"] * .02]))
    near = T6.query(np.hstack([v, n * .02]))[1]
    W = bones.weights(v)
    fix = hi["fix"][near]
    W[fix >= 0] = 0
    W[fix >= 0, fix[fix >= 0]] = 1
    if callable(cloth):
        W = cloth(v, hi["mat"][near], W, bones)
    W /= W.sum(1, keepdims=True)
    top = np.argsort(-W, 1)[:, :4]
    w4 = np.take_along_axis(W, top, 1); w4 /= w4.sum(1, keepdims=True)

    at = xatlas.Atlas()
    at.add_mesh(v.astype(np.float32), f.astype(np.uint32), n.astype(np.float32))
    co = xatlas.ChartOptions(); co.max_iterations = 2; co.max_cost = 4.0; co.normal_deviation_weight = 1.2
    po = xatlas.PackOptions(); po.resolution = size; po.padding = 5; po.bilinear = True
    at.generate(co, po)
    vm, F, uv = at[0]
    F = F.astype(int)
    uv = uv * [at.width, at.height] / max(at.width, at.height)
    V, N, top, w4 = v[vm], n[vm], top[vm], w4[vm]
    P, U = V[F], uv[F]
    e1, e2, d1, d2 = P[:, 1] - P[:, 0], P[:, 2] - P[:, 0], U[:, 1] - U[:, 0], U[:, 2] - U[:, 0]
    s = np.sign(d1[:, 0] * d2[:, 1] - d2[:, 0] * d1[:, 1])
    tf = (e1 * d2[:, 1:] - e2 * d1[:, 1:]) * s[:, None]
    T = np.zeros_like(V)
    for k in range(3):
        np.add.at(T, F[:, k], tf)
    T = unit(T - N * (T * N).sum(1, keepdims=True))

    tri, bc = raster(uv, F, size)
    S = tri >= 0
    ids, b = F[tri[S]], bc[S].astype(float)
    mix = lambda a: (a[ids] * b[..., None]).sum(1)
    p, nn = mix(V), unit(mix(N))
    t = mix(T); t = unit(t - nn * (t * nn).sum(1, keepdims=True))
    d, i = T6.query(np.hstack([p, nn * .02]), 4, workers=-1)
    w = 1 / (d + .0008) ** 2; w = (w / w.sum(1, keepdims=True))[..., None]
    get = lambda a: (a[i] * w).sum(1)
    hn = unit(get(hi["n"]))
    tn = np.stack([(hn * t).sum(1), (hn * np.cross(nn, t)).sum(1), np.maximum((hn * nn).sum(1), .2)], -1)
    ao = np.clip(1 + get(hi["cur"][:, 2:3])[:, 0] * 1.1 + get(hi["cur"][:, 1:2])[:, 0] * .5, .25, 1)
    ix = ndi.distance_transform_edt(~S, return_indices=True)[1]
    def tex(a, res, kind):
        im = np.zeros((size, size, a.shape[1])); im[S] = a
        im = (np.clip(im[ix[0], ix[1]], 0, 1) * 255 + .5).astype(np.uint8)
        im = Image.fromarray(im)
        (im if res == size else im.resize((res, res), Image.LANCZOS)).save(f"{pics}/{name}_{kind}.png")
    tex(get(col) * (.45 + .55 * ao[:, None]), size // half, "farbe")
    tex(unit(tn) * .5 + .5, size // half, "normal")
    tex(np.stack([ao, get(rough[:, None])[:, 0], get(metal[:, None])[:, 0]], -1), size // 2 // half, "orm")
    g = np.clip(get(glow[:, None]), 0, 1)
    tex(np.clip(np.hstack([g * 1.3, g ** 1.7 * .36, g ** 4 * .07]), 0, 1), size // 2 // half, "glut")
    with open(f"{out}/{name}.bin", "wb") as o:
        for a, ty in ((V, "f4"), (N, "f4"), (T, "f4"), (uv, "f4"), (top, "i4"), (w4, "f4"), (F[:, ::-1], "i4")):
            o.write(a.astype(ty).tobytes())
    json.dump({"skelett": cloth != "starr", "punkte": len(V), "dreiecke": len(F), "knochen": bones.names, "eltern": getattr(bones, "par", None), "stretch": stretch, "pos": bones.pos.tolist()}, open(f"{out}/{name}.json", "w"))
    print(name, "fein", len(hi["f"]), "Spiel", len(F), "Punkte", len(V), "Füllung %.2f" % (S.mean()), flush=True)


def raster(uv, F, size):
    tri = np.full((size, size), -1); bc = np.zeros((size, size, 3), np.float32)
    for i, t in enumerate(uv[F] * size - .5):
        x0, y0 = np.floor(t.min(0)).astype(int).clip(0); x1, y1 = np.ceil(t.max(0)).astype(int).clip(None, size - 1)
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
