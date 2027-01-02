# Klangschleifen für zwei Gruft-Räume (1.1.), gerechnet statt gekauft: choir = Orgel, die von selbst atmet, roost = Wind im Turm,
# Flügel, ferne Krähen. Alles läuft im Kreis (FFT), darum ist die Naht unhörbar. Aufruf: python3 tools/klang/gruft_klang.py
import numpy as np, subprocess, wave, os
SR, T = 32000, 14
N = SR * T
t = np.arange(N) / SR
rng = np.random.default_rng(4)
root = os.path.join(os.path.dirname(__file__), "../../sounds/")

def noise(lo, hi, tilt=1.0):            # Rauschen in einem Band
    f = np.fft.rfftfreq(N, 1 / SR)
    a = np.where((f > lo) & (f < hi), 1.0 / np.maximum(f, 20) ** tilt, 0) * np.exp(-((f / hi) ** 4))
    x = np.fft.irfft(a * np.exp(2j * np.pi * rng.random(len(f))), N)
    return x / np.abs(x).max()

def load(name):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", root + name, "-ac", "1", "-ar", str(SR), "-f", "f32le", "-"], capture_output=True).stdout
    return np.frombuffer(raw, np.float32).astype(float)

def put(x, s, at, gain):
    i = (int(at * SR) + np.arange(len(s))) % N
    np.add.at(x, i, s * gain)

def hall(x, secs, wet, dark=2500):      # Nachhall, im Kreis gefaltet
    ir = rng.standard_normal(N) * np.exp(-t / secs * 6.9)
    f = np.fft.rfftfreq(N, 1 / SR)
    H = np.fft.rfft(ir) / (1 + (f / dark) ** 2)
    w = np.fft.irfft(np.fft.rfft(x) * H, N)
    return x * (1 - wet) + w / np.abs(w).max() * np.abs(x).max() * wet * 1.3

def swell(k, ph, deep):                 # k Atemzüge je Schleife
    return 1 - deep * (0.5 + 0.5 * np.cos(2 * np.pi * (k * t / T + ph)))

def write(name, x, peak):
    x = x - x.mean(); x = x / np.abs(x).max() * peak
    p = "/tmp/" + name + ".wav"
    with wave.open(p, "wb") as w:
        w.setnchannels(1); w.setsampwidth(2); w.setframerate(SR); w.writeframes((x * 32767).astype("<i2").tobytes())
    subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", p, "-c:a", "libvorbis", "-q:a", "2", root + name + ".ogg"], check=True)

def choir():
    x = np.zeros(N)
    air = noise(150, 2600, 0.8)
    for k, (note, g, br, ph) in enumerate([(55.0, 1.0, 1, 0.0), (82.41, .55, 2, .3), (110.0, .5, 1, .55), (130.81, .42, 2, .8), (123.47, .22, 1, .25), (196.0, .16, 3, .1)]):
        for det in (0.0, 0.17):            # zwei Pfeifen je Ton, leicht verstimmt: schwebt
            for h, a in enumerate([1, .55, .34, .2, .13, .08, .05], 1):
                f = round((note * (1 + det / 60)) * h * T) / T
                x += g * a * np.sin(2 * np.pi * f * t + rng.random() * 6.28 + 0.25 * np.sin(2 * np.pi * round(4.7 * T) / T * t)) * swell(br, ph, .8)
    x = x / np.abs(x).max() + 0.05 * air * swell(1, .0, .6)
    for at in rng.random(7) * T:           # Tropfen auf schwarzes Wasser
        n = np.arange(int(.09 * SR)) / SR; f0 = rng.uniform(650, 1250)
        put(x, np.sin(2 * np.pi * (f0 * n + 2600 * n * n)) * np.exp(-n * 55), at, .22)
    write("gruft_choir", hall(x, 4.5, .55), .38)

def roost():
    x = .5 * noise(60, 420, 1.0) * swell(1, .1, .7) + .28 * noise(300, 1100, 1.2) * swell(2, .6, .9)
    x += .12 * noise(520, 640, 0) * swell(1, .35, .97)          # der Turm pfeift
    crow = load("crow_1.ogg")
    for at, g, slow in [(2.1, .16, 1.25), (6.4, .10, 1.5), (6.9, .07, 1.35), (11.2, .13, 1.15)]:
        put(x, np.interp(np.arange(0, len(crow), 1 / slow), np.arange(len(crow)), crow), at, g / max(np.abs(crow).max(), 1e-6))
    for at in (.8, 4.6, 8.7, 9.3, 12.9):   # Flügelschläge
        n = np.arange(int(.9 * SR)) / SR
        put(x, rng.standard_normal(len(n)) * np.maximum(np.sin(2 * np.pi * 8.5 * n), 0) ** 3 * np.exp(-n * 2.6) * np.sin(np.pi * n / .9) , at, .05)
    write("gruft_roost", hall(x, 2.8, .45, 1800), .47)

choir(); roost()
