#!/usr/bin/env python3
"""Maler: setzt Bilder in deckende Pinselstriche um (Concept-Art-Look, 22.12.). Nur Vorarbeit, kostet im Spiel nichts.
Grobe Striche zuerst, feinere nur dort, wo das Bild noch zu weit vom Vorbild abweicht (nach Hertzmann 1998).
Aufruf: maler.py bild QUELLE ZIEL [breiten]        gemaltes Einzelbild, Umriss (Alpha) bleibt
        maler.py boden FARBE RELIEF ZIEL_FARBE ZIEL_RELIEF   kachelbar, dazu Relief aus den Borsten
        maler.py kachel QUELLE ZIEL | atlas FARBE NORMALE ZIEL_FARBE ZIEL_NORMALE
        maler.py striche ZIEL                       Strichkarte: R/G Weg zur Strichmitte, B Zufall je Strich, A Borsten"""
import sys
import cv2
import numpy as np

ANGLES = 32
rng = np.random.default_rng(7)


def brushes(w, ratio):
    """Gedrehte Pinselstempel (Deckung) der Breite w; Borsten laufen längs und fransen am Ende aus."""
    out = []
    ln = int(w * ratio)
    for _ in range(3):
        hh, ww = max(3, int(w)), max(5, ln)
        x = np.linspace(-1, 1, ww)[None, :]
        y = np.linspace(-1, 1, hh)[:, None]
        hair = cv2.GaussianBlur(rng.random((hh, 1)).astype(np.float32), (1, 3), 0.6)
        hair = (hair - hair.min()) / max(float(np.ptp(hair)), 1e-6)
        end = 0.98 - 0.35 * hair - 0.12 * np.abs(y) ** 2
        body = np.clip((end - np.abs(x)) * ww / 5.0, 0, 1) * np.clip((1.0 - np.abs(y)) * hh / 2.5, 0, 1)
        drag = np.clip(1.15 - 0.55 * hair * (x * 0.5 + 0.5) ** 2 * 1.6, 0, 1)
        pad = int(np.hypot(hh, ww) / 2) + 2
        for lay, img in (("a", body * drag), ("h", body * (0.35 + 0.65 * hair))):
            c = np.zeros((2 * pad + 1, 2 * pad + 1), np.float32)
            y0, x0 = pad - hh // 2, pad - ww // 2
            c[y0:y0 + hh, x0:x0 + ww] = img
            out.append((lay, c, pad))
    pairs = []
    for i in range(0, len(out), 2):
        pad = out[i][2]
        rot = []
        for k in range(ANGLES):
            m = cv2.getRotationMatrix2D((pad, pad), -180.0 * k / ANGLES, 1.0)
            rot.append(tuple(cv2.warpAffine(o[1], m, o[1].shape[::-1]) for o in (out[i], out[i + 1])))
        pairs.append((pad, rot))
    return pairs


def flow(gray, sigma, wrap):
    """Strichrichtung: entlang der Kanten; wo keine sind, langsam drehend."""
    b = cv2.BORDER_WRAP if wrap else cv2.BORDER_REFLECT
    gx, gy = cv2.Sobel(gray, cv2.CV_32F, 1, 0), cv2.Sobel(gray, cv2.CV_32F, 0, 1)
    p = int(sigma * 3)
    g = lambda i: cv2.GaussianBlur(cv2.copyMakeBorder(i, p, p, p, p, b), (0, 0), sigma)[p:-p, p:-p]
    jxx, jyy, jxy = g(gx * gx), g(gy * gy), g(gx * gy)
    ang = 0.5 * np.arctan2(2 * jxy, jxx - jyy) + np.pi / 2
    coh = np.sqrt((jxx - jyy) ** 2 + 4 * jxy ** 2) / (jxx + jyy + 1e-4)
    return ang, coh


def paint(src, widths, thresholds, ratio=3.6, wrap=False, jitter=0.035, base_ang=0.5, extra=None):
    """src: H×W×3 (0…1). extra: weitere Kanäle, die mit denselben Strichen gemalt werden."""
    h, w = src.shape[:2]
    full = src if extra is None else np.dstack([src, extra])
    border = cv2.BORDER_WRAP if wrap else cv2.BORDER_REFLECT
    canvas, relief = None, np.zeros((h, w), np.float32)
    gray = cv2.cvtColor(src.astype(np.float32), cv2.COLOR_RGB2GRAY)
    for li, (bw, th) in enumerate(zip(widths, thresholds)):
        p = int(bw * 2)
        blur = lambda i, s: cv2.GaussianBlur(cv2.copyMakeBorder(i, p, p, p, p, border), (0, 0), s)[p:-p, p:-p]
        ref = blur(full.astype(np.float32), max(bw * 0.4, 0.6))
        if canvas is None:
            canvas = ref.copy()
            err = np.full((h, w), 9.0, np.float32)
        else:
            err = blur(np.abs(ref[..., :3] - canvas[..., :3]).sum(2), bw * 0.5)
        ang, coh = flow(gray, bw * 0.8, wrap)
        br = brushes(bw, ratio)
        step = bw * (0.62 if li == 0 else 0.8)
        ys, xs = np.mgrid[0:h:step, 0:w:step]
        pts = np.stack([ys.ravel(), xs.ravel()], 1) + rng.uniform(-step, step, (ys.size, 2)) * 0.6
        rng.shuffle(pts)
        for y, x in pts:
            iy, ix = int(y) % h, int(x) % w
            if err[iy, ix] < th:
                continue
            c = coh[iy, ix]
            free = base_ang + 0.9 * np.sin(ix * 6.283 / w + 1.3) * np.cos(iy * 6.283 / h)
            a = ang[iy, ix] if c > 0.25 else free
            a += rng.normal(0, 0.12 if c > 0.25 else 0.35)
            pad, rot = br[rng.integers(len(br))]
            sa, sh = rot[int(round(a / np.pi * ANGLES)) % ANGLES]
            col = ref[iy, ix].copy()
            col[:3] = col[:3] * (1 + rng.normal(0, jitter)) + rng.normal(0, jitter * 0.05, 3)
            y0, x0 = iy - pad, ix - pad
            n = 2 * pad + 1
            if wrap:
                yy, xx = np.arange(y0, y0 + n) % h, np.arange(x0, x0 + n) % w
                sel = np.ix_(yy, xx)
                st, hh = sa, sh
            else:
                a0, b0, a1, b1 = max(y0, 0), max(x0, 0), min(y0 + n, h), min(x0 + n, w)
                sel = np.s_[a0:a1, b0:b1]
                st, hh = sa[a0 - y0:a1 - y0, b0 - x0:b1 - x0], sh[a0 - y0:a1 - y0, b0 - x0:b1 - x0]
            k = (st * 0.94)[..., None]
            canvas[sel] = canvas[sel] * (1 - k) + col * k
            relief[sel] = relief[sel] * (1 - st) + (hh * 0.7 + rng.random() * 0.3) * st
    return np.clip(canvas, 0, 1), relief


def load(p):
    i = cv2.imread(p, cv2.IMREAD_UNCHANGED)
    if i.ndim == 2:
        i = cv2.cvtColor(i, cv2.COLOR_GRAY2BGR)
    i = i.astype(np.float32) / 255
    return i[..., [2, 1, 0, 3]] if i.shape[2] == 4 else i[..., ::-1]


def save(p, i):
    i = (np.clip(i, 0, 1) * 255 + 0.5).astype(np.uint8)
    cv2.imwrite(p, i[..., [2, 1, 0, 3]] if i.shape[2] == 4 else i[..., ::-1])


def spread(rgb, a):
    """Farbe über den Umriss hinaus ziehen, damit Striche am Rand kein Schwarz aufnehmen."""
    out, w = rgb * a[..., None], a.copy()
    for s in (3, 9, 30, 120):
        bw = cv2.GaussianBlur(w, (0, 0), s)
        bc = cv2.GaussianBlur(out, (0, 0), s) / np.maximum(bw, 1e-4)[..., None]
        m = np.clip(w * 4, 0, 1)[..., None]
        out, w = (out / np.maximum(w, 1e-4)[..., None]) * m + bc * (1 - m), np.maximum(w, np.clip(bw * 8, 0, 1))
        out = out * w[..., None]
    return np.clip(out / np.maximum(w, 1e-4)[..., None], 0, 1)


def bild(src, dst, widths=(26, 12, 5)):
    i = load(src)
    a = i[..., 3] if i.shape[2] == 4 else np.ones(i.shape[:2], np.float32)
    rgb = spread(i[..., :3], (a > 0.5).astype(np.float32))
    out, _ = paint(rgb, widths, (0, 0.1, 0.17)[:len(widths)], jitter=0.045)
    save(dst, np.dstack([out, a]) if i.shape[2] == 4 else out)


def kachel(src, dst):
    """kachelbares Bild ohne Relief (Wege, Basalt)"""
    out, _ = paint(load(src)[..., :3], (24, 11), (0, 0.16), wrap=True, jitter=0.05)
    save(dst, out)


def atlas(farbe, normale, dst, dst_nrm):
    """Baum-Atlas: Farbe und Normale mit denselben Strichen, damit das Licht je Strich umspringt"""
    c, n = load(farbe), load(normale)[..., :3]
    a = c[..., 3]
    m = (a > 0.5).astype(np.float32)
    out, _ = paint(spread(c[..., :3], m), (11, 5), (0, 0.1), jitter=0.09, extra=spread(n, m))
    save(dst, np.dstack([out[..., :3], a]))
    save(dst_nrm, out[..., 3:])


def boden(src, nrm, dst, dst_nrm, widths=(46, 20), calm=0.4, th=0.2):
    i, n = load(src)[..., :3], load(nrm)[..., :3]
    p = 256
    low = cv2.GaussianBlur(cv2.copyMakeBorder(i, p, p, p, p, cv2.BORDER_WRAP), (0, 0), 70)[p:-p, p:-p]
    i = i * (1 - calm) + low * calm          # ruhige große Flächen statt Kies
    out, rel = paint(i, widths, (0, th), wrap=True, jitter=0.055, extra=n)
    rel = cv2.GaussianBlur(rel, (0, 0), 1.2)
    dx = (np.roll(rel, -1, 1) - np.roll(rel, 1, 1)) * 1.6
    dy = (np.roll(rel, -1, 0) - np.roll(rel, 1, 0)) * 1.6
    v = (out[..., 3:] * 2 - 1) * np.array([0.8, 0.8, 1.0], np.float32)
    v[..., 0] -= dx
    v[..., 1] += dy
    v /= np.linalg.norm(v, axis=2, keepdims=True)
    save(dst, out[..., :3])
    save(dst_nrm, v * 0.5 + 0.5)


def striche(dst, n=1024, bw=34):
    br = brushes(bw, 4.0)
    out = np.zeros((n, n, 4), np.float32)
    out[..., :2] = 0.5
    step = bw * 0.55
    ys, xs = np.mgrid[0:n:step, 0:n:step]
    pts = np.stack([ys.ravel(), xs.ravel()], 1) + rng.uniform(-step, step, (ys.size, 2))
    rng.shuffle(pts)
    for y, x in pts:
        a = 0.6 + 0.9 * np.sin(x * 6.283 / n) * np.cos(y * 6.283 / n) + rng.normal(0, 0.3)
        pad, rot = br[rng.integers(len(br))]
        sa, sh = rot[int(round(a / np.pi * ANGLES)) % ANGLES]
        r = np.arange(-pad, pad + 1)
        sel = np.ix_((r + int(y)) % n, (r + int(x)) % n)
        m = sa > 0.45
        t = out[sel]
        val = np.dstack([np.broadcast_to(-r[None, :], m.shape) / 256.0 + 0.5, np.broadcast_to(-r[:, None], m.shape) / 256.0 + 0.5,
                         np.full(m.shape, rng.random()), sh])
        t[m] = val[m]
        out[sel] = t
    save(dst, out)


if __name__ == "__main__":
    a = sys.argv[1:]
    if a[0] == "bild":
        bild(a[1], a[2], *([tuple(int(v) for v in a[3].split(","))] if len(a) > 3 else []))
    elif a[0] == "boden":
        boden(*a[1:5])
    elif a[0] in ("kachel", "atlas"):
        globals()[a[0]](*a[1:])
    else:
        striche(a[1])
