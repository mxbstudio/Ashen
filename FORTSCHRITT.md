# Aschen – Fortschritt

**Stand (32. Chat, 8.12.): Umbau zu „Die Mauer“ (v0.7) läuft.** Im 32. Chat: **Feuerstellen draußen in einem
Wabenraster** (schwache Sechseck-Linien statt Kreis, Licht bleibt rund) und **Palisaden nur als ganze Sechseck-Seite**.
Davor (31. Chat): Palisaden-Ring (jetzt ersetzt), weniger Zeichenaufrufe, „Grafik: Auflösung 3D“, Spalt an der Mauer.
Als Nächstes (33. Chat): Ruckeln, Helligkeit, Palisaden/Gegner, Tag = Nacht (siehe „Nächster Chat“), danach Blender-Modelle. Ältere Chats, Etappen und Versionen (v0.1–v0.6, Chats 1–30)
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
**Geplant für den 33. Chat: Max' Rückmeldung zu #265 (8.12.), sechs Punkte** – wörtlich: „es ruckelt schon sehr. es ist
mir irgendwie doch zu dunkel. die palisaden werden dauernd von gegnern angegriffen und die bewohner müssen sie ständig
reparieren. die wachtürme schießen nicht hinter die palisade. die nacht muss genauso lang sein wie der tag. tagsüber sind
die gegner dafür sehr defensiv.“ Vorher mit Max klären (Fragen kurz, mit Empfehlung):
1. **Ruckeln:** erst messen (FPS-Zeile antippen: Bildgröße, 3D-Anteil, Skript-ms, Zeichenaufrufe – Max soll die Werte
   schicken: PC oder Handy? wie viele Bewohner?). Verdacht: Miniatur-Look (`miniature.gdshader`, volle Auflösung, ~17
   Abtastungen je Bildpunkt), Dunkelheits-Shader (48 Lichter je Bildpunkt), neue Palisaden-Stücke (je Stück eigener
   StaticBody + Sperrflächen-Neuberechnung `palisade_changed` → `paths.refresh`), viele Feuerstellen (bis 12 Lichter).
2. **Zu dunkel:** wo genau – draußen, im Dorf, nachts, tags? Stellschrauben: `day_sight`/„Tag: Sichtfeld hell“,
   `hero_behind_dark`, Grund-Dunkelheit im `darkness.gdshader`, Lichtradien. Ggf. neuer Wert „Helligkeit“ im Werte-Menü.
3. **Palisaden dauernd angegriffen:** Heute schlagen Gegner nach `palisade_patience` 2 s Drücken zu (`enemy_base._pal_bash`),
   auch einzelne Streuner am Tag. Vorschlag: nur Belagerungstrupps (bzw. nur nachts) schlagen zu, sonst drehen sie ab;
   oder deutlich mehr Geduld. Reparatur evtl. erst bei Tag/nach der Nacht.
4. **Wachtürme schießen nicht hinter die Palisade:** Sichtlinie prüfen (Palisaden-Kollision Ebene 1, 3 m hoch –
   blockiert Strahlen von Türmen/Schützen?). Vorschlag: Palisaden blockieren keine Schüsse (eigene Kollisionsebene, die
   nur Laufen sperrt) – Licht/Schatten getrennt prüfen.
5. **Nacht so lang wie Tag:** jetzt `day_length` 300 s, `work_share` 0,7 (Arbeit), `free_share` 0,2 (Dämmerung/Freizeit),
   Rest Nacht (~10 % + Morgengrauen `dawn_share` 0,07). Ziel 50/50 – Frage: gleiche Tageslänge (150 s Tag +
   150 s Nacht = 300 s, Arbeitszeit kürzer) oder Tag gleich lassen und Nacht dazu (→ ~500 s)? Folgen: Arbeitszeit, Essen, Schlaf,
   Brennholz der Feuer, Belagerungsdauer (`siege_night_hold`), Partie-Länge 50 Nächte.
6. **Gegner tags sehr defensiv:** heute scheuen sie Licht (greifen im Hellen nur gereizt an). Frage: tagsüber gar nicht
   angreifen / sich zurückziehen in die Dunkelheit, oder nur weniger? Gilt auch für das Zuschlagen an Palisaden (Punkt 3).
- Danach noch offen: Waben/Palisaden aus #264 (Vorschau-Wabe störend?), Boss-Beute prüfen, Blender-Modelle.
- Gegner, die sich verlaufen? Boss-Beute (Rottenführer 25 %, große Bosse 50 %) im Spiel prüfen.
- Später: Blender-Modelle (Schildträger, Schleuderer, Brecher, Krähe, Rottenführer/Boss; `tools/blender/`).
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/hex32.tscn` (Waben: Einrasten, gemeinsame Seite, Weg bleibt
  frei, gemeinsame Leben, Speichern/Laden – headless), `tests/show32.tscn` (Bild; Umgebungsvariablen `RA` = Deckkraft
  der Linien, `CW` = Kamerabreite), `tests/prof31.tscn` (Stoppuhr je Skript, Zahl der Meshes).
  Bilder: `xvfb-run` + Lavapipe (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`).
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`. **Achtung:** fehlende `Config.xxx` meldet der
  Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen `config.gd` prüfen.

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

**31. Chat (7.12.):** Max zu #255: „Palisadenwall sehr umständlich zu bauen … der Rest ist nice! Aber etwas wenig FPS
(selbst am PC).“ Gebaut:
1. **Palisade per Knopf** (`place_buttons.gd`, Taste **P**; der Ring ist im 32. Chat durch Sechseck-Seiten ersetzt). Nach Max' zweitem Wunsch im selben Chat: **nur auf dem vollen
   Lichtkreis einer Feuerstelle draußen** (8 m, `Config.firepit_light_radius`; nicht Hauptfeuer, nicht Fackelpfähle).
   Der Ring hat 25 Stücke à ~2 m Bogen (2 Holz), jedes leicht gebogen (6 Pfähle, 2 Riegel/Kollisionen entlang der
   Krümmung). Steht der Held auf dem Kreis (±1,4 m), erscheint rechts der Knopf „Palisade“ (sonst nicht): setzt das Stück
   unter ihm, nochmal drücken nimmt es weg (fertiges Stück: „abreißen“, +1 Holz). „(nicht hier)“ + Grund z. B. an der
   Mauer, auf Wegen, vor dem Tor. Das Ziehen als Linie und das Raster sind entfernt (`fortress.pal_ring_at`,
   `palisade_on`, `add_palisade`; Gebäude merkt sich `pal_c/pal_r/pal_k/pal_n`, gespeichert als `pal`). **Alte
   Spielstände:** Raster-Palisaden verschwinden, ihr Holz kommt ins Lager.
2. **Roden** (`building._clear_work`, `fortress.palisade_obstacle`): Steht auf dem Bauplatz ein Baum/Stumpf oder Fels, gehen
   Bauleute sofort hin (auch ohne Holz) und roden zuerst: je **2 s** Arbeit 1 Holz/Stein (Werte-Menü „Palisade: s Roden
   je Holz/Stein“; normales Sammeln 6 s). Holz geht zuerst in die eigene Baustelle, der Rest ins Lager. Ein voller Baum
   (40 + 2 Holz) braucht so ~84 s Arbeit (zwei Bauleute ~42 s). Auf Palisaden wachsen Bäume und Felsen nicht nach.
3. **FPS** – gemessen (headless): die Skripte kosten nur ~2,5 ms pro Bild (auch mit 49 Bewohnern), die Bremse ist das
   Zeichnen. Deshalb:
   - **Weniger Zeichenaufrufe** (`scripts/mesh_merge.gd`): feste Teile von Gebäuden, Palisaden, Mauerstücken, Tortürmen,
     Ruinen und Torlampe werden zu einem Mesh je Material zusammengefasst (Testdorf: Gebäude 123 → 39 Teile, Welt 658 →
     384). Palisaden teilen sich jetzt ein Material (vorher je Stück neu).
   - **Werte-Menü „Grafik: Auflösung 3D“** (`Config.render_scale`, 0,3–1, Standard 1): die 3D-Welt kleiner zeichnen,
     Bedienung bleibt scharf. Hilft bei großen Bildschirmen (Dunkelheit wird je Bildpunkt gerechnet).
   - **FPS-Zeile antippen** zeigt jetzt: Bildgröße, 3D-Anteil, Skript-Zeit (ms), Zeichenaufrufe. Viel Zeit, aber wenig
     Skript-ms → die Grafikkarte bremst.
- **Lücken:** Der **Miniatur-Look** (Unschärfe oben/unten, `miniature.gdshader`) kopiert jedes Bild und tastet es je
  Bildpunkt ~17-mal ab – in voller Auflösung, die 3D-Auflösung hilft dort nicht; er ist nicht im Werte-Menü. Falls die
  FPS am PC weiter niedrig sind: Miniatur-Look vereinfachen oder abschaltbar machen. Die Welt hat noch ~110 einzelne
  Bodenflecken/Hindernisse (nicht zusammengefasst, sonst fällt das Wegschneiden außerhalb des Bilds weg). Ob die
  Auflösung 3D im Browser (Compatibility-Renderer) wirkt, war im Container nicht messbar – bitte am PC ausprobieren.
  Palisade: Der Held kann im Bauplatz stehen, wenn er fertig wird (wird wie bei Häusern herausgeschoben). Ein ganzer
  Ring sperrt Bewohner aus bzw. ein – Lücke lassen! Wird die Feuerstelle entfernt, bleibt der Ring stehen. Zwei Ringe, die
  sich überschneiden, werden nicht gegeneinander geprüft. Sperrflächen für Bewohner sind Rechtecke um jedes Stück
  (an schrägen Stellen etwas breiter als die Palisade).

**Nachtrag 31. Chat (8.12.), Max: „hänge zwischen Mauer und Werkstattruine fest“:** Zwischen Mauerinnenseite (z = −10,5)
und den drei Ruinen (Lager, Schmiede, Wachhaus) bzw. den reparierten Gebäuden blieb ein Spalt von 0,75–0,8 m – der Held
(0,8 m breit) quetschte sich hinein. Jetzt reicht die Kollision von Ruine und repariertem Gebäude bis an die Mauer
(`World.wall_gap`); steht der Held beim Laden in so einem Spalt, wird er vor die Ruine gesetzt. Test `tests/gap32.tscn`.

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
