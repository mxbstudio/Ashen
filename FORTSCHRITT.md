# Aschen – Fortschritt

**Stand (33. Chat, 8.12.): Umbau zu „Die Mauer“ (v0.7) läuft.** Im 33. Chat: **3 min Tag + 2 min Nacht**, **Gegner
tags defensiv**, Palisaden nur nachts von Belagerern angegriffen (Reparatur bei Tag), Türme treffen Gegner hinter der
Palisade, **„Helligkeit“** im Werte-Menü. Davor (32. Chat): Feuerstellen im Wabenraster, Palisaden als Sechseck-Seite.
Max zu #268: „passt soweit“. Als Nächstes (34. Chat): **Waben auch im Dorf** (siehe „Nächster Chat“), danach Skript-Zeit und Blender-Modelle. Ältere Chats, Etappen und Versionen (v0.1–v0.6, Chats 1–31)
stehen im **Archiv `docs/FORTSCHRITT_ARCHIV.md`** – nur bei Bedarf lesen. v0.6 „Überlebe 10 Nächte“ ist gesichert (Branch
`aschen-v0.6`, spielbar unter `/v06/`).

## Sicherung von v0.6 (vor dem Umbau)
- **Branch `aschen-v0.6`** = Stand von v0.6 „Überlebe 10 Nächte“ (Commit `03c801b`, vorher auf
  `claude/inspiring-hopper-ct8n3b`). Wird nicht mehr verändert, dient zum Wiederherstellen.
  (Ein Git-Tag ließ sich aus der Claude-Umgebung nicht pushen, der Branch reicht. Der Branch `aschen-v0.4`
  ist eine versehentlich angelegte ältere Sicherung und kann gelöscht werden.)
- **Spielbar unter https://mxbstudio.github.io/Ashen/v06/**: Die Action „Web-Export“ übernimmt den Ordner `v06/`
  bei jedem Build aus `gh-pages` (oder baut ihn einmalig aus dem Branch neu). Pushes auf die Sicherungs-Branches
  lösen keinen Build aus.
- **Achtung Speicherstand:** Beide Versionen laufen auf derselben Seite und teilen sich den Browser-Speicher
  (`user://spielstand.json`). Die neue Version muss deshalb **einen eigenen Dateinamen** bekommen
  (z. B. `user://mauer_spielstand.json`), sonst überschreibt sie den Spielstand von v0.6.

## Nächster Chat
**Geplant für den 34. Chat: Waben auch im Dorf** (Max, 8.12., nach #268 „passt soweit“) – wörtlich: „im neuen chat
möchte ich auch im dorf die hexagons. pro hexagon ein gebäude. man soll jedes gebäude upgraden können, damit das
hexagon nicht zu leer wird gegen ende. die kanten dienen als wege. auch die häuser sollen in den hexagons schön
angeordnet werden. die ställe und anderen gebäude sollen das hexagon mit ihren stufen immer weiter ausfüllen und schön
machen.“ Große Etappe – **vor dem Bauen Entwurf + Fragen an Max** (kurz, mit Empfehlung):
1. **Wabengröße im Dorf:** gleiches Raster wie draußen (8 m Ecken-Halbmesser, ~166 m²)? Das Dorf (x ±48, z −10,5 … 46)
   fasst dann nur ~25–30 Waben, minus Kern (Lagerplatz, Ruinen an der Mauer, Weg vom Tor). Reicht das für alle
   Gebäudearten + Häuser für bis zu 80 Bewohner? Sonst kleinere Waben im Dorf (z. B. 6 m) – passt dann nicht ans Außenraster.
2. **Häuser:** mehrere Häuser je Wabe (z. B. Stufe 1 = 2 Häuser, bis 6 im Kreis um einen Platz)? Wie viele Bewohner je Stufe?
3. **Felder, Gärten, Weiden:** eine ganze Wabe je Feld (statt frei aufgezogen)? Was geschieht mit Feldgrößen/Erträgen?
4. **Stufen:** heute `MAX_LEVEL` 3 (nur manche Gebäude haben Stufen). Wie viele Stufen für alle, was kostet eine Stufe,
   was bringt sie (mehr Arbeitsplätze/Ertrag/Tiere) – und was kommt sichtbar dazu (Anbauten, Zäune, Tiere, Gärten …)?
5. **Kanten als Wege:** Bewohner/Träger laufen nur auf den Kanten (Wegnetz = Wabenkanten) oder dürfen auch quer?
   Die bisherigen Wege (`paths.gd`, Kies/Pflaster) dann entfernen oder auf Kanten beschränken?
6. **Kern und Sonderfälle:** Lagerplatz, Ruinen, Tor-Weg, Kirche (groß), Wachturm, Festplatz, Friedhof – eigene Waben?
7. **Alte Spielstände:** Gebäude auf die nächste freie Wabe setzen und überzählige erstatten – oder Neustart nötig?
- Lücken vorab nennen: Wegsuche/Sperrflächen (`paths.refresh`) müssen neu, Bau-Knöpfe/Vorschau am Handy, Leistung
  (mehr Deko-Teile je Wabe → `MeshMerge` nutzen), Balance der Ausbaustufen. Vorschlag: in Schritten bauen (1. Raster +
  ein Gebäude je Wabe, 2. Häuser-Anordnung, 3. Stufen-Ausbau sichtbar, 4. Wege auf Kanten).
- Danach weiter offen: **Skript-Zeit** (Max am PC: 40+ FPS, 1718×1270, **15,9 ms Skript**, 1142 Zeichenaufrufe,
  73 Bewohner – im 31. Chat ~2,5 ms bei 49 Bewohnern; mit `tests/prof31.tscn` messen). Max' Test von #268 („passt
  soweit“). Boss-Beute prüfen, Blender-Modelle (Schildträger, Schleuderer, Brecher, Krähe, Rottenführer/Boss).
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/hex32.tscn` (Waben: Einrasten, gemeinsame Seite, Weg bleibt
  frei, gemeinsame Leben, Speichern/Laden – headless), `tests/show32.tscn` (Bild; Umgebungsvariablen `RA` = Deckkraft
  der Linien, `CW` = Kamerabreite), `tests/prof31.tscn` (Stoppuhr je Skript, Zahl der Meshes).
  Bilder: `xvfb-run` + Lavapipe (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`).
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`. **Achtung:** fehlende `Config.xxx` meldet der
  Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen `config.gd` prüfen.


**34. Chat (9.12.): Probe „Beakman-Methode“ (Skill `iso-2d-in-3d-game-pipeline`)** – Max' Zeichnung (schwarzer Kopf)
als **Statue neben dem Lagerfeuer** (−3,7 / −3,7, hinter dem Feuer aus Kamerasicht, im Platz `CORE_AREAS`).
- Neu `scripts/painted_prop.gd` (`PaintedProp`, Knoten mit `texture`, `height` 2,4 m, `depth` 0,6, `base_size`
  Steinsockel 1,1 × 0,6 × 1,1): baut den Proxy **im Spiel aus dem Umriss der Zeichnung** (28 Höhenschnitte × 14 Ecken,
  je Schnitt ein Oval so breit wie die Zeichnung) und legt die Textur **aus Sicht der festen Kamera** darauf (statt
  Blender „Project from View“ – kein Blender nötig). Alpha-Scissor 0,5, echte Schatten, Kollision, Schattenwerfer
  in der Dunkelheits-Maske. Weitere Zeichnungen: PNG nach `assets/painted/`, Knoten in `main.tscn` anlegen.
- Bild `assets/painted/kopf.png`: freigestellt (Papier per Helligkeit weg, dünne Haare entfernt), Tonwerte angehoben
  (sonst im dunklen Dorf unsichtbar), Import ohne VRAM-Kompression (Umriss wird zur Laufzeit gelesen).
- Grenzen: gilt nur für den festen Kamerawinkel; Rückseite zeigt die Zeichnung gespiegelt (sieht man nie); hohe
  Statue liegt oft im unscharfen Tilt-Shift-Rand (`miniature`).

**33. Chat (8.12.): Max' sechs Punkte zu #265** („ruckelt, zu dunkel, Palisaden dauernd angegriffen/repariert,
Türme schießen nicht hinter die Palisade, Nacht so lang wie Tag, tags Gegner sehr defensiv“). Max' Antworten: FPS
passen gerade (siehe oben), dunkel „überall“, Palisaden nur Belagerer nachts + Reparatur nur tags, Türme ja,
**3 min Tag + 2 min Nacht**, Gegner tags gar nicht angreifen.
1. **Tag/Nacht** (`config.gd`): Tag bleibt 300 s, `work_share` 0,7 → **0,55** (165 s), `free_share` 0,2 → **0,15**
   (45 s), `dawn_share` 0,07 → **0,05** (15 s), Nachtruhe 30 → **75 s**. Hell (Nacht-Anteil < 0,5) = **180 s**, dunkel =
   **120 s**. Gebäude-Erträge je Tag bleiben gleich (laufen in der Arbeitszeit schneller); Sammeln, Bauen und Tragen
   haben ~21 % weniger Arbeitszeit. Essen je Tag unverändert, Schlaf länger. Belagerung beginnt mit der Nachtruhe.
2. **Gegner tags defensiv** (`enemy_base.day_calm/_calm_think`): solange es hell ist, greifen Gegner nicht an, jagen
   keine Bewohner, schlagen nicht zu. Sie weichen vor Held und Bewohnern draußen bis **16 m** (`day_calm_distance`)
   zurück, lieber nach Norden, und meiden Licht. Wer getroffen wird, ist gereizt (wie bisher, steckt Nachbarn an) und
   wehrt sich. Ausgenommen: Belagerer, Eindringlinge, Bosse. Krähen fliegen am Tag davon, Lichtfresser lassen los.
   **Keine Raubzüge auf Fackeln am Tag** (`raid_speed_day` gestrichen).
3. **Palisaden** (`enemy_base._pal_ready`): zuschlagen nur **Belagerer und nur nachts**; alle anderen weichen aus.
   **Reparatur erst bei hellem Tag** (`building.has_site_work`, Anzeige „Reparatur erst bei Tag“).
4. **Türme** (`building._spots`, `enemy_base.bashing/threatens`): Ursache war Sicht, nicht die Palisade (Pfeile fliegen
   frei): Gegner direkt hinter der Palisade stehen knapp außerhalb des Lichts. Jetzt gilt, wer an einer Palisade
   zuschlägt, als Bedrohung und als gesehen, wenn er bis 1,5 m außerhalb eines festen Lichtkreises steht (Wachturm im
   Dorf und Turmwachen draußen).
5. **Helligkeit** (`Config.brightness` **0,25**, Werte-Menü „Helligkeit“ ganz oben, 0 = wie bis #266): hellt die
   Dunkelheits-Maske überall gleichmäßig auf. Nur Bild – Sicht-Regeln (wer wen sieht) bleiben gleich.
6. **Ruckeln:** nichts geändert (Max: FPS passen gerade).
- Test `tests/day33.tscn` (headless): 180 s hell, Gegner weicht am Tag zurück und verletzt nicht, nach Treffer gereizt,
  Palisade: nachts nur Belagerer, tags niemand – 0 Fehler.
- **Lücken:** Gegner, die tags zurückweichen, können sich am Kartenrand sammeln und kommen nachts gesammelt. Am Tag
  verletzt nichts mehr – auch nicht beim Holzfällen draußen; das macht den Tag deutlich sicherer (evtl. Wahnsinn/Sicht
  als Gefahr am Tag übrig). Belagerer, die vor dem Morgen noch da sind, greifen bis zum Rückzug weiter an. Die Helligkeit
  hebt auch die Dunkelheit hinter dem Helden etwas an (Gegner dort bleiben trotzdem unsichtbar).

**32. Chat (8.12.): Feuerstellen als Sechsecke** (Max' Wunsch und Antworten: Ecken auf dem Lichtkreis, festes Raster,
auch einzeln, Werte wie vorgeschlagen, Licht unverändert, nur draußen, Wege bleiben frei, Fackelpfähle bleiben rund).
1. **Wabenraster draußen** (`fortress.hex_center/hex_corners/pit_blocker`): Sechsecke mit 8 m Ecken-Halbmesser
   (= `firepit_light_radius`), Seite 8 m, Mitten 13,9 m auseinander, eine Seite parallel zur Mauer; die Wabe vor dem Tor
   hat ihre Mitte bei x = 0, ihre obere Seite bei z = −16 (`HEX_TOP`). Die Feuerstelle rastet in die Wabe vor dem Helden
   ein; eine **schwache helle Vorschau** zeigt die Wabe, solange dort gebaut werden kann. Nicht: in besetzte Waben, Mitte
   zu nah an der Mauer (z > −12,5), außerhalb der Karte, < 4 m an einem Fackelpfahl. Höchstzahl **4 → 12**.
2. **Linien statt Kreis** (`fire_pit.hex_mesh`): schmale Linie (0,14 m) innen am Sechseck-Rand, Deckkraft wie vorher
   der Kreis (`range_ring_alpha` 0,06), bleibt gleich groß und auch sichtbar, wenn das Feuer aus ist. Licht, Sicht,
   Dunkelheit unverändert rund.
3. **Palisade = ganze Seite** (`fortress.pal_side_at/palisade_side/palisade_plan/add_palisade`, `building.pal_a/pal_b`):
   Held auf eine Seite stellen (±1,4 m) → Knopf „Palisade, 8 Holz“ setzt **4 gerade Stücke à 2 m** (je 2 Holz, 4 s Bau),
   nochmal drücken nimmt die ganze Seite weg (fertige Stücke +1 Holz je Stück). Gemeinsame Seite zweier Waben = eine
   Palisade. **Wege bleiben frei**: Stücke auf einem Weg (draußen) lässt die Seite aus (Lücke 2–4 m). Andere Gründe
   (Mauer, vor dem Tor, Gebäude) sperren die ganze Seite. **Leben 600 je Seite**: jeder Schlag trifft alle fertigen
   Stücke der Seite, sie brechen zusammen; Reparatur 1 Holz je Stück. Werte-Menü „Palisade: Leben je Seite“.
4. **Alte Spielstände:** Feuerstellen rasten in ihre Wabe ein; ist sie besetzt/an der Mauer, kommen 5 Stein + 1 Holz
   zurück. Ring-Palisaden (31. Chat) verschwinden, ihr Holz kommt ins Lager.
- Test: `tests/hex32.tscn` 0 Fehler; Bild mit kräftigen und normalen Linien angesehen.
- **Lücken:** Die Wabe vor dem Tor kann ihre obere Seite nicht bekommen („vor dem Tor muss der Weg frei bleiben“),
  Waben an der Mauer verlieren die mauernahen Seiten. Ecken der Waben liegen genau am Rand des Lichts (dort etwas
  dunkler). Ein voll umbauter Ring sperrt Bewohner aus – kein Hinweis eingebaut. Die Vorschau-Wabe ist draußen fast immer
  zu sehen, sobald man 5 Stein hat – falls störend: nur beim Drücken zeigen. Wird eine Feuerstelle entfernt, bleiben ihre
  Palisaden stehen. Wege, die später auf eine fertige Palisade gelegt werden, prüft niemand.

**Nachtrag 32. Chat, Max: „Stoffproduktion geht nicht, Kirche wird nicht fertig“:** Seit dem Verschlanken (28. Chat,
Weberei gestrichen, Schafe geben Stoff direkt) fehlte der Schafstall in der Arbeits-Schleife der Ställe
(`building._advance`) – Schäfer arbeiteten, aber es entstand kein Stoff. Behoben; Test `tests/wool32.tscn`: 4 Schafe
→ 8 Stoff in 2 Tagen, Träger bringen ihn ins Lager (dann auch zur Kirche/zum Festplatz).

## Die Mauer (v0.7) – Entscheidungen und Etappenplan
Max' Whiteboard „Aufbausimulation – Ausbaureihenfolge“: https://claude.ai/artifact/Afr561m4CJMBpXi3Z1Wyv4

**Entschieden mit Max (Chat vom 29.11.):**
- **Aschen wird umgebaut** (kein zweiter Modus). Festung → Lager/Dorf am Fuß der Mauer, Hüter → **Held**.
  v0.6 bleibt unter `/v06/` unverändert.
- **Ziel: die Anstürme überleben.** Ein voll ausgebautes Dorf hilft dabei, ist aber nicht selbst das Ziel.
  Die Anstürme werden mit der Zeit stärker, am Ende kommt ein letzter großer Sturm.
- **Bleibt:** Held selbst steuern + Kampf (Skills, Level), Licht und Dunkelheit, Wahnsinn, Tag und Nacht.
- **Bauen:** Kern fest (Tor, Ruinen, Lagerplatz an der Mauer), alles andere (Häuser, Werkstätten, Ställe,
  Felder) frei auf einem Raster.
- **Waren: alles wird sichtbar getragen** (wie bei Siedler).
- **Einwohnerzahlen verkleinert**, dafür ist jeder sichtbar:
  Stufe 1: 5–10 · 2: 10–18 · 3: 15–25 · 4: 20–32 · 5: 28–40 · 6: 35–50 · 7: 45–62 · 8: 55–80.
- **Partie ca. 3–4 Stunden** (40–50 Tage à 5 min), Spielstand bleibt erhalten.
- **Lage:** Das Dorf liegt **hinter** der Mauer (Süden), Gegner kommen von draußen (Norden) durchs Tor.
  Holz, Erz, Felder usw. gibt es auch **vor** der Mauer im Dunkeln – nur mit Licht und Begleitschutz.
- **Wachen** aus den Reservewaffen (Speere, Bögen) ab Stufe 2, sobald der Hauptzug da ist.
- **Hund** warnt vor Angriffen (Vorwarnung kommt früher).
- **Wahnsinn** steigt weiter im Dunkeln draußen vor der Mauer, Licht hilft dagegen.
- Speicherstand bekommt einen eigenen Namen: `user://mauer_spielstand.json`.

**Etappenplan (10 Etappen):**

| # | Etappe | Aufwand | Status |
|---|---|---|---|
| 1 | Schauplatz Mauer: riesige Mauer mit großem Tor, Lager dahinter, Ruinen, Held statt Hüter, eigener Speicherstand, Leistungstest am Handy (80 Träger) | groß | fertig, am Handy getestet (120 Träger: Ø 67 FPS) |
| 2 | Warensystem: ca. 15 Güter, Lager/Lagerplatz, Werkzeug nutzt sich ab | mittel | fertig, von Max getestet |
| 3 | Träger: Transportaufträge „bring X von A nach B“, Wege, Vorrang | groß | fertig, von Max getestet |
| 4 | Bauen: Raster am Handy, Baustellen (Material wird hingetragen), Ruinen reparieren | groß | fertig, von Max getestet |
| 5 | Trupps + Stufe 1: 3 Trupps mit Startgütern, Schonfrist, Essen/Hunger, Ausbaustufen-Anzeige, Gebäude Stufe 1 | mittel | zum Testen (Build #80) |
| 6 | Stufe 2 Felder: Felder frei aufziehen, säen/ernten, Saatgut, Scheune, Kornspeicher, Brei, Hausgarten | groß | zum Testen (Build #84) |
| 7 | Stufe 3 Vieh: Heu, Ställe, Mist → Ertrag, Ochsen pflügen, Zucht, Tiere als Reserve | groß | zum Testen (Build #86) |
| 8 | Stufen 4–5: Brot, Bier, Zimmerei, Köhlerei, Mine, Rennofen, Schmiede, Fachwerkhaus | groß | zum Testen |
| 9 | Stufen 6–7: Schlachter, Räucherkammer, Salz, Textil, Leder, Steinbruch → Mühle, Kirche, Vielfalt-Bonus | groß | zum Testen |
| 10 | Stufe 8 + Endsturm: Anstürme an Stufen/Tage gekoppelt, Wachen, Balance im Werte-Menü | mittel | zum Testen: 50 Nächte, Nacht-Bosse, Avatar, Tor ausbauen, Wachen (#104), Stufe 8 Vollversorgt (#108) |

**Erster Meilenstein = Etappen 1–5:** Ankunft an der Mauer spielbar (3 Trupps, getragene Waren, Stufe 1).
Bis die neuen Systeme stehen, laufen die alten Festungs-Systeme (Holz/Nahrung/Stein, Gebäude, Zonen)
übergangsweise weiter, damit jeder Build spielbar bleibt.

### Blender-Modelle im Spiel (27. Chat, Max' Wahl B / C / B)
- `assets/models/held_b.glb` (2 040 Dreiecke), `verlorener_c.glb` (1 136), `kiste_b.glb` (1 612) – erzeugt mit
  `tools/blender/export_spiel.py` (ohne Unterteilung). `scripts/blender_model.gd` (`BlenderModel`): lädt das glb,
  Schmutz als Vertex-Farbe, Glut gedämpft (Blender rechnet sie viel heller), bewegt die starren Teile: Beine/Arme
  pendeln beim Gehen, „attack“ (Schwertarm), „cast“ (Laterne heben), „windup“/„smash“ (Verlorener hebt beide Arme
  während der Vorwarnung und schlägt zu), Zucken bei Treffern.
- **Werte-Menü „Ansicht → Grafik: Blender-Modelle“** (`Config.blender_models`, Standard an; 0 = alte Formen).
  Held und Kisten schalten sofort um, Gegner ab dem nächsten.
- **Held:** Laternenträger mit Kapuze, Laterne am Stab (die alte Leuchtkugel ist dann aus, das Licht bleibt gleich).
- **Verlorener:** Aschekoloss mit glimmenden Rissen; Augen wie bisher (im Dunkeln nur die Augen). Der **Schildträger**
  behält vorerst die alten Formen (`blender_file = ""`).
- **Kisten:** am Lagerplatz und auf dem Rücken der Träger; die Bretter haben die Farbe des Guts, Kohle/Glut bleiben.
  Am Lagerplatz glimmen dadurch viele Kisten orange – evtl. zu unruhig, sag Bescheid.
- **Dunkelheit hinter dem Helden** (`Config.hero_behind_dark`, Werte-Menü, 0 … 1, Schritt 0,05): 1 = schwarz wie
  bisher, 0,5 = halb, 0 = wie vorn. Nur Bild: Gegner hinter dem Helden bleiben unsichtbar (Sicht-Regeln gleich).
  `shaders/darkness.gdshader` mischt jetzt gleichmäßig zwischen „hinten offen“ und „hinten schwarz“.
- **Lücken:** Teile bewegen sich steif (kein Skelett). Die Laterne am Modell wird nicht dunkler, wenn der Brennstoff
  ausgeht. Kisten-Farben der Güter sind schlechter zu unterscheiden als vorher.

### Stilprobe Blender (27. Chat)
- Skripte `tools/blender/` (`lib.py` Grundformen/Materialien/Licht, `held.py`, `lost.py`, `kiste.py`, `run.py`),
  Übersichtsbilder `docs/stilprobe_blender/held.jpg`, `lost.jpg`, `kiste.jpg` (beide Ordner mit `.gdignore`).
- Figuren aus **starren Teilen** mit Drehpunkten (Rumpf, Kopf, ArmL/ArmR, BeinL/BeinR, Waffe, Umhang, Laterne/Schild).
- **Schmutz/Asche als Vertex-Farben** (glTF-tauglich), keine gemalten Texturen. Glut/Augen/Laterne = leuchtende Teile.
- **Dreiecke je Modell:** Held 6,6–8,5 k, Verlorener 5,6–7,1 k, Kiste 1,9–6,6 k – für viele Gegner gleichzeitig am Handy
  eher viel; nach Max' Wahl ausdünnen (Kiste A ist schon schlank).
- **Lücken:** Die Bilder sind mit Cycles gerendert (weiche Schatten, Glut-Licht) – im Spiel (Godot, Handy-Renderer)
  wirkt es flacher. Feine Details (Kerzen, Rippen, Ketten) gehen im Spielabstand unter; zählt vor allem die Silhouette.

### Stilprobe Grafik: KayKit (26. Chat) – wieder entfernt
- Gebaut als Build #237: Held = KayKit-Ritter, Verlorener/Schildträger/Schleuderer = Skelette (mit Animationen),
  Lagerplatz mit Holzboden/Kisten/Fässern, umschaltbar im Werte-Menü. Quelle: freie KayKit-Pakete (CC0, GitHub).
- **Max: „Ich finde es nicht gut. Mach es wieder raus.“** → komplett zurückgenommen (Code und `assets/kaykit/`),
  Spiel wie Build #234. Im Git nachvollziehbar (Commit „Stilprobe Grafik: KayKit …“ und der Revert danach), falls
  einzelne Ideen später helfen (Waffen an Knochen, Augen am Kopf, Teile einzeln ausblenden in `enemy_sight.gd`).
- Stattdessen: eigene düstere Modelle per Blender (siehe „Nächster Chat“).

### Neue Klänge (25. Chat, Wunsch Max)
- **42 Splice-Credits** ausgegeben (Max hatte 48 freigegeben; das **Splice-Tageslimit** – 100 Downloads je 24 h, heute
  nur noch 43 frei – ließ nicht mehr zu). Je Klang 3 Kandidaten, bei Schleuder, Leiter, Falle, Amboss, Hahn, Trinken 2.
  **Max hat gewählt** (Kriegshorn K3, Schleuder K2, Leiter K2, Boss-Brüllen K2, Falle K2, Glut-Explosion K3, Chor K3,
  Hahn K2, Heulen K3, Flüstern K3, sonst K1); die übrigen sind gelöscht. Lautstärken unten = Max' Werte. Quellen: `sounds/QUELLEN.md`. Alle Klang-Dateien zusammen jetzt ca. 2,6 MB.
- **Wo sie spielen** (Standard-Lautstärke in Klammern):
  Kriegshorn (−8) – Trupp bricht auf (`siege.gd`, höchstens alle 15 s) · Marschtrommel (−10, Schleife) – solange ein
  Trupp anrückt, lauter je näher (`siege.marching_center()`, `sfx._loops_step`) · Zu Asche (−18) – jeder Gegner stirbt
  (`enemy_base._die`) · Schleuder (−14) – statt „Schuss“ · Leiter (−10) – statt „Holz-Schlag“ · Boss-Brüllen (−4) –
  Boss erscheint + ruft Kriecher (statt Grollen) · Falle (−6) – Stachelgrube/Fußangel · Segen (−10) – Schutzwall,
  Handauflegen, Letzter Wall, Fackelträger (statt „Aufheben“) · Kette (−8) – Kettenhaken · Glut-Explosion (−10) –
  Glutsaat, Aschesturm, Pechgraben · Chor (−8) – Morgengrauen (statt „Aufstieg“) · Amboss (−14) – Schmiede stellt ein
  Stück fertig · Hahn (−16) – Arbeitstag beginnt · Heulen (−20) – nachts alle 40–90 s, im Dorf leiser · Trinken (−8) –
  Trank (statt „Aufheben“) · Flüstern (−16) – mit dem Wahnsinns-Flüstern (statt leisem Grollen).
- **Lücken:** „Zu Asche“ kommt in Belagerungen sehr oft – evtl. leiser stellen. Die Marschtrommel-Datei ist kein
  nahtloser Loop (kleiner Sprung beim Wiederholen möglich). Getestet: alle Kandidaten laden, Trupp → Horn + Trommel
  (Lautstärke steigt beim Anmarsch), Ultimate ohne Fehler (`tests/sound25.gd`, `tests/siege25.gd`, nicht im Git).

## Für eine spätere Etappe gemerkt (Max)
*Aufgeräumt im 25. Chat (6.12.): oben was noch offen ist, unten kurz was erledigt ist.*

**Noch offen:**
- **Beakman-Methode als Skill** (Max, 9.12.): `.claude/skills/iso-2d-in-3d-game-pipeline/SKILL.md` (gemalte Assets auf
  Proxy-Meshes, Outline, Dissolve-Tod, Input Queue, modulare Abilities, Ground-Effekte). Noch nicht umgesetzt – bei Bedarf
  als eigene Etappe mit Look-Prototyp zuerst.
- **Jede Partie anders** (Max): zufällige Karte, klares Ziel, Fortschritt zwischen Partien (Herkünfte, „Asche“ zum
  Freischalten). Groß – zuerst Entwurf, eigener Chat. (Karte größer ist erledigt, zufällig noch nicht.)
- **Mehr Skills** (Max, 13. Chat: „sind eigentlich immer gut“). 11 neue + Ultimate kamen im 20. Chat – weitere nach Entwurf.
- **Feinschliff der Gegner mit Zahlen**: Schleuderer, Brecher, Krähen, Trupps – erst nach Max' Test.
- **Midjourney → 3D** (Max' Frage, 27. Chat): per Code nur mit Bild-zu-3D (TripoSR/TRELLIS/Hunyuan3D, braucht
  `huggingface.co` im Container-Netz, langsam ohne Grafikkarte) – oder Max erzeugt das Modell auf Tripo/Meshy und schickt die glb.
- **Ersatz für die Talente** (Max, 28. Chat: „dafür überlege ich mir etwas anderes“).
- **Runen neu gestalten** (Max, 28. Chat: „möchte ich in Zukunft etwas anders gestalten“).
- **Balance-Durchlauf über 50 Nächte** (Claude-Vorschlag): passen Essen, Holz, Belagerungen und Bosse über die ganze Partie?
- **Weitere Klänge (Splice)**: Max (25. Chat) – ja, Max gibt eine Gesamtzahl an Credits frei, nicht jeden Klang einzeln.
  Lizenz: Max hat entschieden, die Dateien trotz öffentlichem Repo in `sounds/` abzulegen (kleines Restrisiko).
- **Echte Grafik** – 26. Chat: KayKit ausprobiert und verworfen; weiter mit **eigenen, extrem düsteren Modellen per
  Blender** (siehe „Nächster Chat“).

**Erledigt:**
- ~~Bewohner mit eigenständigem Leben~~ (v0.4) · ~~Alchemist/Tränke~~ (8. Chat) · ~~Runen und Runenwörter~~ (10. Chat)
  · ~~Patrouillen~~ (11. Chat) · ~~Aura „Bekehren“ + Unterstützungs-Skills~~ (12. Chat) · ~~Klänge von Splice +
  Klang-Menü~~ (14. Chat; Claude lädt selbst über den Splice-Connector) · ~~Gebäudestufen abschaffen~~ (15. Chat,
  Freischalten nach Gebäuden) · ~~Patrouillen-Ausrüstung~~ (15. Chat) · ~~Mehr Gegner, abwechslungsreichere
  Belagerungen~~ (18. Chat, ohne Untergraben) · ~~Dunkelheits-Look~~ (19./20. Chat, inkl. kaltes Licht + Funken)
  · ~~Mehr Skills, Teil 1~~ (20. Chat) · ~~Karte größer, Totengräber, kleine Wachtürme besteigen~~ (21. Chat) · ~~Arbeit
  vor der Mauer, Wehrgang, Trank-Sorten, weitere Klänge~~ (22. Chat) · ~~Erz, Kies/Pflaster, Knopf „Angriff“, Sammeln
  per Knopf~~ (17./23. Chat) · ~~Belagerung als Trupp aus dem Dunkeln~~ (24. Chat) · ~~Holz pro Baum~~ (gestrichen, 23. Chat)
  · ~~Schutzwall-Schild weiß auf der Lebensleiste~~ (25. Chat)
