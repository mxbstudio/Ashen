# Umgebungs-Pipeline (35. Chat, Etappe 1)

Ziel: gemalter Look in echter 3D-Welt (Skill `iso-2d-in-3d-game-pipeline`). Diese Datei hält die **festen Maße** fest –
ändert sich eins davon, passt keine Illustration mehr.

## Kamera-Vertrag (`scripts/camera_rig.gd`, `Config.camera_width`)
- **Orthografisch**, Neigung **−35,264°**, Drehung **45°**, Abstand 40 m, near 1 / far 100.
- Sichtfenster **14 m** (Querformat: Höhe, Hochformat: Breite). Das Spiel zeigt also nur ~14 m × 25 m am Handy –
  ein Modul von 6 m füllt einen großen Teil des Bildes.
- Die Kamera sieht von **+x/+z** nach −x/−z. „Hinten“ (verdeckt nichts) liegt bei x + z < 0.

## Raster = die Wabe aus dem Dorf (nicht 2 × 2 m)
- Wabe `Hex` / `Config.hex_radius` = **6 m** Ecken-Halbmesser, Kantenlänge 6 m, Höhe 10,39 m. Eine Seite liegt
  parallel zur x-Achse. Alle Bodenmodule sind **eine Wabe**, Wandmodule sind **eine Kante (6 m)**, Säulen stehen auf
  den **Ecken**. Dadurch passen Dungeon-Module zum Dorf und zur Wegsuche.
- Wandhöhe **3 m**, Dicke 0,5 m, Maßfigur (Held) 1,8 m.
- Illustrierte Teile ab hier: Boden (3 Varianten) · gerade Wand · Innen-/Außenecke · Wandende · Durchgang · Säule ·
  Treppe · kaputte Wand · 10–15 Props. **Erst wenn der Testraum steht**, mehr bauen.

## Ablauf je Modul
1. `tools/blender/vorlage.py` → `vorlage.blend`: Spielkamera, Wabenraster, Maßfigur, Beispielwand.
2. Graubox (Proxy) in die Mitte-Wabe bauen, aus **SpielKamera** rendern (ohne Perspektive – die Kamera ist ortho).
3. Render als Bildvorlage für Midjourney/Übermalen (feste Stilreferenz), freistellen.
4. Per „Project from View“ aus **derselben Kamera** zurück aufs Proxy projizieren, `.glb` nach `assets/…`.
5. In Godot: Alpha-Scissor-Material, Kollision aus dem Proxy.

## Erste Bildvorlagen (`docs/vorlagen/`, erzeugt mit `vorlage.py -- out module`)
Je Modul ein transparentes 1024-px-Bild aus der Spielkamera (der Ausschnitt steht im Dateinamen, Boden 13 m, Wand 8 m):
`vorlage_boden_13m.png`, `vorlage_wand_150_8m.png`, `…_210_8m.png`, `…_270_8m.png`. **Wand = drei Bilder**, weil die drei
Rückwand-Richtungen (Kanten-Normale 150°/210°/270°) aus der Kamera verschieden aussehen – 150° steht fast kantig zur
Kamera, 210° fast frontal, 270° schräg. Eine Illustration lässt sich nicht einfach spiegeln/drehen; die Bilder sollten
**dieselbe Stein-Art** zeigen (feste `--sref`) und werden je Richtung neu gemalt oder aus einem Wandbild verzerrt.
Midjourney-Prompt-Vorschlag: Vorlage als Bildreferenz (`--iw`), „dark fantasy ruined stone wall, hand painted,
desaturated, no perspective change, isolated on plain background“, Winkel bleibt durch die Vorlage.

## Testraum
`scenes/look_testraum.tscn` (`scripts/look_testraum.gd`): 7 Waben, Wände auf der Rückseite, Säulen, Fackel (Licht mit
Schatten), Fässer, Kiste, Knochen, Held mit **Kante** (`shaders/outline.gdshader`). Texturen sind **Rauschen als Platzhalter**. Starten im Editor mit F6 oder
`godot --path . scenes/look_testraum.tscn`. **Im Web-Build:** Adresse `…/Ashen/?raum` (main.gd). Bedienung per Finger:
halten = laufen; unten Knöpfe **Kante / Schatten / Fackel** zum Vergleichen der Leistung (FPS oben links).

## Grenzen (offen)
- Projektion stimmt nur aus **diesem** Blickwinkel; Kamera drehen geht nicht (Rückseiten verzerrt).
- **Wände vor dem Helden** (Süd-/Ostseite) fehlen im Testraum noch: dafür braucht es Ausblenden/Cutaway.
- Midjourney-Bilder entstehen bei Max (kein Zugang aus dem Container); der Stil muss mit `--sref` fest bleiben.
- Web-Export des Testraums und Handy-Leistung (Schatten, Omni-Licht, Kante) sind **noch nicht gemessen**.
