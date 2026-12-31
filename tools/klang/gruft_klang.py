"""Raumklänge der Gruft (31.12.), nur gerechnet: je Raum eine nahtlose Schleife, Grundton D wie die Combos.
Aufruf: python3 tools/klang/gruft_klang.py  ->  sounds/gruft_<raum>.ogg (braucht numpy und ffmpeg)
Alles läuft im Kreis (Rauschen im Frequenzraum, Ereignisse über das Ende hinweg), deshalb hört man keinen Schnitt."""
import os, subprocess, sys
import numpy as np

R = 32000
rng = np.random.default_rng(7)
OUT = os.path.join(os.path.dirname(__file__), "..", "..", "sounds")


def noise(n, lo, hi, slope=0.0):
    """Rauschen zwischen lo und hi Hz mit weichen Rändern; slope = Abfall je Oktave (dB)."""
    f = np.fft.rfftfreq(n, 1 / R)
    g = 1 / (1 + (lo / np.maximum(f, 1e-3)) ** 6) / (1 + (f / hi) ** 6)
    g *= np.maximum(f, 20) ** (slope / 6.02)
    x = np.fft.irfft(g * np.exp(1j * rng.uniform(0, 2 * np.pi, len(f))), n)
    return x / np.sqrt(np.mean(x ** 2))


def slow(n, k, lo=0.0, hi=1.0):
    """Langsames Auf und Ab, höchstens k Wellen je Schleife."""
    t = np.arange(n) / n
    x = sum(np.sin(2 * np.pi * (i * t + rng.random())) / i ** 0.5 for i in range(1, k + 1))
    x = (x - x.min()) / (x.max() - x.min())
    return lo + (hi - lo) * x


def tone(n, f):
    """Sinus, dessen Frequenz genau in die Schleife passt."""
    k = max(1, round(f * n / R))
    return np.sin(2 * np.pi * k * np.arange(n) / n + rng.uniform(0, 6))


def put(x, at, s, vol=1.0):
    np.add.at(x, (int(at * R) + np.arange(len(s))) % len(x), s * vol)


def hall(x, sec, wet, lo=120, hi=3500):
    """Nachhall: Faltung mit verklingendem Rauschen, im Kreis."""
    n = len(x)
    m = min(n, int(sec * 1.4 * R))
    ir = np.zeros(n)
    ir[:m] = noise(n, lo, hi, -3)[:m] * np.exp(-6.9 * np.arange(m) / (sec * R))
    ir /= np.sqrt(np.sum(ir ** 2))
    return x + wet * np.fft.irfft(np.fft.rfft(x) * np.fft.rfft(ir), n)


def ping(f, dur, parts=((1, 1, 1), (2.76, 0.5, 1.7), (5.4, 0.3, 2.6))):
    t = np.arange(int(dur * R)) / R
    return sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * d * 5 / dur) for k, a, d in parts) * np.minimum(t * 900, 1)


def crackles(x, rate, vol):
    for _ in range(int(rate * len(x) / R)):
        m = int(R * rng.uniform(0.002, 0.012))
        put(x, rng.random() * len(x) / R, rng.normal(size=m) * np.exp(-np.arange(m) / m * 5), vol * rng.random() ** 2)


def chain(x, at, n, vol, f=(900, 2300)):
    for _ in range(n):
        put(x, at + rng.exponential(0.09), ping(rng.uniform(*f), rng.uniform(0.12, 0.4)), vol * rng.uniform(0.3, 1))


def well(n):
    x = noise(n, 28, 90, -4) * slow(n, 5, 0.5, 1) * 0.5 + (tone(n, 36.71) + 0.6 * tone(n, 73.42)) * 0.2
    x += noise(n, 150, 700, -5) * slow(n, 9, 0.06, 0.4)   # auch am Handy-Lautsprecher zu hören
    for _ in range(16):   # zähe Blasen platzen
        t = np.arange(int(R * 0.24)) / R
        f = rng.uniform(55, 120)
        put(x, rng.random() * n / R, np.sin(2 * np.pi * f * (t + 2.2 * t ** 2)) * np.exp(-t * 17) * np.minimum(t * 200, 1), rng.uniform(0.2, 0.6))
    crackles(x, 9, 0.5)
    return hall(x, 1.4, 0.3)


def span(n):
    x = np.zeros(n)
    for f, a in ((73.42, 0.6), (146.8, 0.55), (220.0, 0.35), (293.7, 0.25), (440.0, 0.1)):   # Wind pfeift über den Abgrund
        x += noise(n, f * 0.965, f * 1.035) * slow(n, 6) ** 2 * a
    x += noise(n, 60, 500, -5) * slow(n, 4, 0.15, 0.5)
    for at in (2.4, 7.9, 11.3):
        chain(x, at, 5, 0.05, (500, 1400))
    return hall(x, 3.5, 0.5)


def nave(n):
    x = noise(n, 90, 420, -6) * slow(n, 3, 0.05, 0.16)
    for f, a in ((146.83, 0.05), (174.61, 0.035), (220.0, 0.04)):
        x += (tone(n, f) + tone(n, f * 1.004)) * slow(n, 3) ** 2 * a
    for at in (0.7, 3.1, 4.0, 6.6, 9.2, 9.75, 12.8):   # Tropfen ins stehende Wasser
        t = np.arange(int(R * 0.11)) / R
        f = rng.uniform(850, 1500)
        put(x, at, np.sin(2 * np.pi * f * (t + 1.6 * t ** 2)) * np.exp(-t * 48), rng.uniform(0.35, 0.7))
    return hall(x, 4.5, 0.85, 200, 5000)


def vigil(n):
    x = np.zeros(n)
    for v in range(4):   # vier Stimmen flüstern
        at = v * 0.9
        while at < n / R + v * 0.9 - 0.4:
            for _ in range(rng.integers(3, 9)):
                m = int(R * rng.uniform(0.07, 0.2))
                f1, f2 = [(520, 1100), (320, 2100), (620, 1700), (400, 800)][rng.integers(4)]
                env = np.sin(np.pi * np.linspace(0, 1, m)) ** 1.5
                s = noise(m, f1 * 0.85, f1 * 1.2) + 0.7 * noise(m, f2 * 0.9, f2 * 1.12)
                if rng.random() < 0.35:
                    s = s * 0.5 + noise(m, 3500, 7000) * 0.4   # Zischlaut
                put(x, at, s * env, 0.07 * rng.uniform(0.4, 1))
                at += m / R * rng.uniform(0.75, 1.1)
            at += rng.uniform(0.5, 1.8)
    for f, a in ((73.42, 0.16), (110.0, 0.08), (146.83, 0.06), (174.61, 0.035)):   # leises Summen in d-Moll
        x += (tone(n, f) + 0.8 * tone(n, f * 1.006)) * slow(n, 4, 0.3, 1) * a
    crackles(x, 3, 0.16)
    return hall(x, 2.6, 0.55)


def gibbets(n):
    """Schleife = zwei volle Schwünge der Glutschale (Censer: 1,05 rad/s)."""
    x = noise(n, 50, 260, -5) * slow(n, 4, 0.08, 0.2) + tone(n, 73.42) * 0.05
    half = n / R / 4
    for k in range(4):   # an jedem Umkehrpunkt ächzt die Aufhängung
        t = np.arange(int(R * 1.1)) / R
        hit = (rng.random(len(t)) < (55 + 60 * np.sin(np.pi * t / 1.1)) / R) * rng.uniform(0.4, 1, len(t))
        for f, q in ((410 + 60 * (k % 2), 0.0045), (980 + 90 * (k % 2), 0.003), (1730, 0.002)):
            r = np.arange(int(R * 0.03)) / R
            put(x, k * half + rng.uniform(-0.06, 0.06), np.convolve(hit, np.sin(2 * np.pi * f * r) * np.exp(-r / q))[:len(t)] * np.sin(np.pi * t / 1.1), 0.2)
        chain(x, k * half + 0.5, 6, 0.09)
        put(x, k * half + half * 0.5, noise(int(R * 1.2), 120, 600, -4) * np.sin(np.pi * np.linspace(0, 1, int(R * 1.2))) ** 2, 0.14)   # Fauchen beim Durchschwung
    crackles(x, 7, 0.3)
    return hall(x, 1.8, 0.4)


def ashfall(n):
    x = noise(n, 1800, 7000, -5) * slow(n, 7, 0.05, 0.2)   # Asche rieselt
    x += noise(n, 70, 330, -5) * slow(n, 3, 0.1, 0.42)      # Wind hoch oben
    for at in (3.3, 8.7, 11.9):                              # ein paar Steine lösen sich
        for k in range(rng.integers(3, 7)):
            put(x, at + k * 0.13 * rng.uniform(0.7, 1.3), ping(rng.uniform(700, 1700), 0.05, ((1, 1, 1), (1.7, 0.6, 1.4))), 0.16 * 0.8 ** k)
    return hall(x, 1.1, 0.35)


def guard(n):
    x = noise(n, 40, 160, -4) * slow(n, 3, 0.05, 0.13)      # fast Stille …
    for at, lang in ((0.4, 1.7), (2.8, 2.3), (7.2, 1.7), (9.7, 2.4)):   # … aber jemand atmet hinter Eisen
        m = int(R * lang)
        env = np.sin(np.pi * np.linspace(0, 1, m) ** 0.7) ** 2
        s = noise(m, 260, 520) + 0.6 * noise(m, 900, 1500) + 0.25 * noise(m, 2500, 4200)
        put(x, at, s * env, 0.13 if lang < 2 else 0.17)
    chain(x, 5.9, 3, 0.05, (1400, 2600))
    chain(x, 12.6, 2, 0.04, (1400, 2600))
    return hall(x, 2.0, 0.4, 150, 2500)


ROOMS = {"well": 12, "span": 14, "nave": 14, "vigil": 13, "gibbets": 4 * np.pi / 1.05, "ashfall": 13, "guard": 14}
LEVEL = {"well": -17, "span": -20, "nave": -22, "vigil": -21, "gibbets": -20, "ashfall": -23, "guard": -25}   # dB im Mittel

for name, sec in ROOMS.items():
    x = globals()[name](int(round(sec * R)))
    x -= x.mean()
    x *= 10 ** (LEVEL[name] / 20) / np.sqrt(np.mean(x ** 2))
    x = np.tanh(x * 1.1) / 1.1
    assert np.abs(x).max() < 1.0
    raw = (x * 32000).astype("<i2").tobytes()
    out = os.path.join(OUT, "gruft_%s.ogg" % name)
    subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(R), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "2", "-map_metadata", "-1", out], input=raw, check=True)
    print("%-8s %5.2f s  Spitze %.2f  Sprung am Schnitt %.4f  %d KB" % (name, sec, np.abs(x).max(), abs(x[0] - x[-1]), os.path.getsize(out) // 1024))
