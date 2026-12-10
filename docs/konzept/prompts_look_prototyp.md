# Midjourney-Prompts für den Look-Prototyp

**Vorbereitung:** Max' Basalt-Bild (10.12.) in Midjourney als **Style-Referenz** einsetzen (Bild in die Zeile ziehen
→ „Style Reference“, oder `--sref <Bild-Link>` anhängen). Mit `--sw 200` wirkt der Stil stärker.

**Regeln für alle Bilder**
- **Kein eingemaltes Licht:** gleichmäßig hell, keine Schlagschatten, keine Nacht. Nachtblau und Feuerschein macht Godot.
- **Einzelstücke** auf weißem Hintergrund, schräg über eine Ecke von oben (wie die Hütte im Vorbild).
- **Texturen** mit `--tile` (nahtlos kachelbar).
- Das beste Bild mit „Upscale (Subtle)“ vergrößern und als PNG laden. Freistellen übernimmt Claude.
- Ablage: am besten auf GitHub in `docs/konzept/ki/` hochladen (volle Qualität); im Chat geht auch, wird aber komprimiert.

## Texturen (nahtlos)
1. **Basalt-Seite**
   `seamless texture of a basalt cliff face, tall vertical basalt columns side by side, deep vertical cracks, chipped edges, dark grey stone, viewed straight on, orthographic, even flat lighting, hand-painted, ink outlines --tile --ar 1:2 --no shadows, sky, ground, plants`
2. **Basalt-Köpfe (oben)**
   `seamless texture of rough weathered dark grey stone surface seen from directly above, cracks, chips, small patches of moss, top-down orthographic, even flat lighting, hand-painted, ink outlines --tile --ar 1:1 --no shadows, plants`
3. **Weg**
   `seamless texture of a trampled dirt path with sunken flat cobblestones and pebbles, top-down orthographic view, muted brown grey, even flat lighting, hand-painted, ink outlines --tile --ar 1:1 --no shadows, grass`
4. **Boden mit Gras**
   `seamless texture of sparse dark grass and moss on rocky soil with small pebbles, top-down orthographic view, muted green grey, even flat lighting, hand-painted, ink outlines --tile --ar 1:1 --no shadows, flowers`

## Einzelstücke (weißer Hintergrund)
5. **Hütte**
   `a small log cabin with a thick dark thatched roof, weathered timber walls, open front, single object centered, isometric view from a corner, three-quarter top-down, isolated on a plain white background, even flat lighting, hand-painted dark fantasy, ink outlines --ar 1:1 --no shadows, ground, grass, people`
6. **Feuerstelle (ohne Flammen)**
   `a campfire pit, ring of blackened stones around charred logs and grey ash, not burning, no flames, single object centered, isometric view from a corner, three-quarter top-down, isolated on a plain white background, even flat lighting, hand-painted dark fantasy, ink outlines --ar 1:1 --no shadows, fire, smoke, ground`
7. **Felsbrocken (Bogen)**
   `sprite sheet of six separate dark basalt boulders and broken basalt column fragments of different sizes, arranged in a grid with white space between them, isometric view from a corner, three-quarter top-down, isolated on a plain white background, even flat lighting, hand-painted dark fantasy, ink outlines --ar 3:2 --no shadows, ground, plants`
8. **Geröll am Klippenfuß (Bogen)**
   `sprite sheet of six separate small piles of rubble and broken grey stones, arranged in a grid with white space between them, isometric view from a corner, three-quarter top-down, isolated on a plain white background, even flat lighting, hand-painted dark fantasy, ink outlines --ar 3:2 --no shadows, ground, plants`
