"""Bäckt assets/look/asche_duenen.png (24.12., Max: Boden „noch smoother“): weiche Verwehungen, eine Kachel = 21 m.
RG = Neigung der Asche nach x und z (0,5 = eben, Spanne ±0,4), B = Höhe. Die Neigung liegt fertig im Bild, weil sie sich
aus einer Höhe mit 256 Stufen nur mit sichtbarem Webmuster ausrechnen lässt. Aufruf: python3 tools/look/asche_duenen.py"""
import numpy as np
from PIL import Image

N, KACHEL, SPANNE = 512, 21.0, 0.8
f = np.fft.fftfreq(N, KACHEL / N)            # Schwingungen je Meter
FX, FZ = np.meshgrid(f, f)
R = np.hypot(FX, FZ)
rng = np.random.default_rng(24)


def filtern(h, k):
    return np.fft.ifft2(np.fft.fft2(h) * k).real


def wellen(laenge, streuung, quer):          # Windwellen quer zum Wind, ungleich lang
    w = np.deg2rad(62.0)
    a, b = FX * np.cos(w) + FZ * np.sin(w), -FX * np.sin(w) + FZ * np.cos(w)
    k = np.exp(-((np.abs(a) - 1 / laenge) * laenge / streuung) ** 2 - (b * laenge * quer) ** 2)
    h = filtern(rng.standard_normal((N, N)), k)
    return h / h.std()


alt = Image.open("assets/look/asche.png").getchannel("R").resize((N, N), Image.BOX)
duenen = filtern(np.asarray(alt) / 255.0, np.exp(-2 * (np.pi * R * 0.17) ** 2)) * 0.34     # Kämme rund, 17 cm weich
wo = filtern(rng.standard_normal((N, N)), np.exp(-(R * 3.0) ** 2))
wo = np.clip(0.5 + 0.6 * wo / wo.std(), 0, 1)                                                 # Wellen nur in Feldern
h = duenen + wo * (0.017 * wellen(1.1, 0.35, 2.6) + 0.0055 * wellen(0.42, 0.35, 2.2))
sx = np.fft.ifft2(np.fft.fft2(h) * 2j * np.pi * FX).real
sz = np.fft.ifft2(np.fft.fft2(h) * 2j * np.pi * FZ).real
print("Neigung 99,9 %%: %.2f" % np.quantile(np.abs([sx, sz]), 0.999))
hoehe = (h - h.min()) / (h.max() - h.min())
bild = np.stack([sx / SPANNE + 0.5, sz / SPANNE + 0.5, hoehe], -1)
bild = bild * 255 + rng.random((N, N, 3)) - 0.5
Image.fromarray(np.clip(bild + 0.5, 0, 255).astype(np.uint8)).save("assets/look/asche_duenen.png")
