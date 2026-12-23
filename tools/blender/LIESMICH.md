# Blender-Modelle per Skript (27. Chat)

Einrichtung (einmal je Container, ~430 MB):

    python3 -m venv /tmp/bvenv && /tmp/bvenv/bin/pip install bpy pillow

Rendern (Probebilder + glb nach `out/`), Liste der Varianten am Ende:

    cd tools/blender && SPIEL=1 /tmp/bvenv/bin/python run.py -- out kiste_a,kiste_b,kiste_c
    /tmp/bvenv/bin/python labels.py   # Übersichtsbilder nach docs/stilprobe_blender/

- `lib.py`: Grundformen, Materialien (Grundfarbe × Vertex-Farbe „Col“ für Schmutz/Asche – exportiert nach glTF),
  Umhang/Lumpen, Bühne, Licht (Glut warm, Mond kalt), Rendern, glb-Export.
- `kiste.py`: drei Varianten A/B/C; im Spiel ist B.
