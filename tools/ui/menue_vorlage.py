"""Max' Midjourney-Menü (docs/konzept/ki/ui/menue_vorlage.jpg, 17.12.) zuschneiden → assets/ui/
menue_rahmen.png: Gebäude-Menü als 9-Slice (oben Glut-Leiste, unten Leiste, Seitenränder, Steingrund)
karte.png: Hochformat-Karte mit Goldrand (Form- und Skillkarten zeichnen ihren Inhalt darauf)
Ränder des 9-Slice = RAND in UiStyle.panel().
"""
import os
import numpy as np
from PIL import Image, ImageDraw

ROOT = os.path.join(os.path.dirname(__file__), "..", "..")
src = Image.open(os.path.join(ROOT, "docs", "konzept", "ki", "ui", "menue_vorlage.jpg")).convert("RGB")
OUT = os.path.join(ROOT, "assets", "ui")
S = 0.7                         # Maßstab im Spiel
TOP, BOT = (172, 350), (2725, 2855)
L, R = 40, 55                   # Seitenränder (Pixel in der Vorlage)
MID = (1000, 0)       # ab dieser Zeile die Seitenränder

# Mitte: Seitenränder aus der Vorlage, dazwischen freier Stein (unter der oberen und über der unteren Leiste,
# weich übereinander geblendet). Wird im Spiel senkrecht gekachelt.
W = src.width
up = np.asarray(src.crop((150, 445, 1200, 575)).resize((W - L - R, 130)), float)
dn = np.asarray(src.crop((150, 2530, 1200, 2610)).resize((W - L - R, 80)), float)
o = 30
t = np.linspace(0, 1, o)[:, None, None]
stone = np.vstack([up[:-o], up[-o:] * (1 - t) + dn[:o] * t, dn[o:]])
glut = (stone[..., 0] - stone[..., 2]) > 25                       # Glutpunkte raus, sonst fällt das Kacheln auf
stone[glut] = np.median(stone.reshape(-1, 3), 0)
stone = np.vstack([stone, stone[::-1]])                            # gespiegelt: nahtlos kachelbar
h = stone.shape[0]
both = Image.new("RGB", (W, h))
both.paste(src.crop((0, MID[0], L, MID[0] + h)), (0, 0))
both.paste(src.crop((W - R, MID[0], W, MID[0] + h)), (W - R, 0))
both.paste(Image.fromarray(stone.astype(np.uint8)), (L, 0))
top = src.crop((0, TOP[0], W, TOP[1]))
bot = src.crop((0, BOT[0], W, BOT[1]))
img = Image.new("RGB", (W, top.height + both.height + bot.height))
img.paste(top, (0, 0)); img.paste(both, (0, top.height)); img.paste(bot, (0, top.height + both.height))
img = img.resize((round(W * S), round(img.height * S)), Image.LANCZOS)
img.save(os.path.join(OUT, "menue_rahmen.png"))
print("menue_rahmen", img.size, "oben", round(top.height * S), "unten", round(bot.height * S))

# Karte: runde Ecken freistellen
card = src.crop((81, 876, 622, 1656)).convert("RGBA")
m = Image.new("L", card.size, 0)
ImageDraw.Draw(m).rounded_rectangle((0, 0, card.width - 1, card.height - 1), radius=24, fill=255)
card.putalpha(m)
card = card.resize((360, round(360 * card.height / card.width)), Image.LANCZOS)
card.save(os.path.join(OUT, "karte.png"))
print("karte", card.size)
