# Aschen – Fortschritt

**Stand (34. Chat, 8.12.): Umbau zu „Die Mauer“ (v0.7) läuft.** Im 34. Chat: **Waben auch im Dorf** – ein Gebäude je
Wabe, alle Waben 6 m (drinnen und draußen, bis an die Mauer), jedes Gebäude hat Stufen und füllt damit seine Wabe,
**Wohnwaben** (2–6 Häuser im Kreis), **Lagerfeuer mit Festring** (6 freie Waben), **Wege wachsen durch Benutzung**
(Trampelpfad → Kies). **Alte Spielstände starten neu.**
**Hinweis (9.12.):** PR #42 mit dem Wabendorf war nicht gemergt; danach liefen #43/#44 (Skill, Ressourcen) nach `main`,
und der Web-Build zeigte wieder das alte Dorf. Im Branch `ccr-eaf7e24e-qf59fw` ist beides zusammengeführt – **diesen
PR mergen** (enthält #42, der dann geschlossen werden kann).
Davor (33. Chat): 3 min Tag + 2 min Nacht, Gegner tags defensiv, Palisaden nur nachts angegriffen, „Helligkeit“.
Ältere Chats, Etappen und Versionen (v0.1–v0.6, Chats 1–33) stehen im **Archiv `docs/FORTSCHRITT_ARCHIV.md`** – nur bei
Bedarf lesen. v0.6 „Überlebe 10 Nächte“ ist gesichert (Branch `aschen-v0.6`, spielbar unter `/v06/`).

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
**Geplant für den 35. Chat:** Max' Test der Dorf-Waben (Build aus dem 34. Chat) – was passt, was fehlt (Wabengröße,
Stufen-Kosten, Deko, Wege). Danach weiter offen: **Skript-Zeit** (Max am PC: 15,9 ms Skript bei 73 Bewohnern –
mit `tests/prof31.tscn` messen; die Kanten-Wege machen die Wegsuche etwas teurer), Boss-Beute prüfen,
Blender-Modelle (Schildträger, Schleuderer, Brecher, Krähe, Rottenführer/Boss).
- **Messung Skript-Zeit (9.12., 35. Chat, noch nichts umgebaut):** `tests/prof31.tscn` neu angelegt (headless, 73 Bewohner,
  fester Seed, Modi `base`/`roads`/`scan`). Ergebnis: **eigene A*-Suche in `paths.gd` ist nicht der Engpass** – ≈ 0,01 ms je
  Bild (30 Suchen/min à ~1 ms, Cache + Budget 1/Bild) bei 6–10 ms Median Process-Zeit (95 %: 20–30 ms). Ohne Wege und
  Hindernisse sucht `route()` gar nicht (Geradeaus-Abkürzung). `AStarGrid2D` bringt daher fast nichts; Gewichte müssten
  alle 2 s nachgezogen werden. Der echte Hotspot ist noch unbekannt (Kandidat: Bewohner-Skripte, z. B. Gruppenabfragen je
  Wegpunkt).
  **Nachmessung (headless, 73 Bewohner):** Bewohner-`_process` gesamt nur ≈ 1,5 ms/Bild (größte Posten: Zustand HOME 0,4,
  Balken 0,3, Namensschild 0,2). Einzelne Skripte abgeschaltet (an/aus im Wechsel): keins über ±1 ms (Rauschen). Auch bei
  stillgelegtem ganzem Spielbaum bleiben 7–9 ms – `TIME_PROCESS` (auch im Debug-Overlay „Skripte“) ist offenbar die ganze
  Bildzeit und enthält mehr als Skripte (Zeichnen/Server-Arbeit?). Headless lässt sich das nicht trennen. **Nächster Schritt:**
  im echten Browser messen – **Overlay (Tipp auf die Build-Zeile → Details) zeigt jetzt „Bildzeit = Zeichnen CPU + Rest
  (Skripte/Engine) · Physik · GPU“** (`debug_overlay.gd`, Messung nur bei offenen Details). Max liest die Werte am PC/Handy
  ab; bis dahin keinen Skript-Umbau. GPU kann im Browser 0 zeigen.
  **Max' Messung (9.12., Build #285, Chrome, 3440×1271):** zeitweise 7–13 FPS bei Bildzeit nur 12–16 ms (Zeichnen CPU ≈ 3, Rest ≈ 8–13),
  GPU nur ≈ 25 % ausgelastet, Spiel-Tab 103 % CPU (ein Kern voll), 3D-Auflösung 0,3 brachte kaum etwas, Schatten aus/Helligkeit 1 nichts.
  Inkognito und Firefox liefen gut (Firefox bei 120 Bewohnern ≈ 80 FPS, schlechtester Wert 40), v0.6 100 FPS (v0.6 hat noch keine
  Dunkelheits-Maske). Später ohne Eingriff wieder 70–100 FPS; **wurde wieder langsam, als es Nacht wurde.** Verdacht (nicht bewiesen):
  Hauptthread-Arbeit außerhalb der Bildzeit, z. B. **Audio-Mischen** (Web-Export ohne Threads, `thread_support=false`; nachts mehr
  Schleifen: Wind, Trommel, Feuer). Headless lässt sich Tag/Nacht nicht als 10-facher Unterschied nachstellen. Nächster Schritt
  (wartet auf Max' Ja): Schalter „Klänge ganz aus“ im Werte-Menü, nachts in Chrome gegentesten.
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/t.tscn` (34. Chat, headless: alle Dorf-Waben mit Grund,
  Wohnwabe 1→5, Farm-Keile, Kanten-Wege, Wegsuche um Waben, Turm auf Ecke, Speichern/Laden, alter Stand → Neustart,
  2 Spieltage), `tests/s.tscn` (Bilder: Dorf von oben, Wohnwabe, Farm, Stall, Setzen im Baumenü).
  Bilder: `xvfb-run` + Lavapipe (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`), für helle Bilder `Config.brightness = 0.9`.
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`.
  **Achtung:** fehlende `Config.xxx` meldet der Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen
  `config.gd` prüfen.

**34. Chat (8.12.): Waben im Dorf** (Max' Antworten: alle Waben 6 m, auch draußen; Wohnwabe wie vorgeschlagen;
Felder/Ställe füllen die ganze Wabe; 3 Stufen für alle, 5 für die Wohnwabe; Kanten = Kieswege; Kern wie vorgeschlagen;
Neustart; „die Waben müssen bis an die Kante der großen Mauer reichen – außen und innen“).
1. **Raster** (`hex.gd`, neu, `class_name Hex`): Sechsecke mit **6 m** Ecken-Halbmesser (`Config.hex_radius`), eine Seite
   parallel zur Mauer, Spalten 9 m auseinander, die Spalte x = 0 geht durchs Tor. Drinnen und draußen reicht das Raster
   bis an die Mauer: drinnen haben die Spalten x = ±9, ±27, ±45 dort **halbe Randwaben** (Mitte auf der Mauerseite),
   die anderen (auch die Tor-Spalte) liegen mit einer ganzen Seite an. Draußen (Feuerstellen, Palisaden) halbe Randwaben
   bei x = 0, ±18, ±36.
2. **Ein Gebäude je Wabe** (`fortress.place_blocker/place_pos`): rastet in die Wabe ein (Randwabe: in die Hälfte).
   **Kern (Nachtrag Max: „Start-Lagerfeuer in ein Hexagon und einen kompletten Kreis an leeren Hexagons drumherum,
   dort soll später das Fest stattfinden“):** Das **Lagerfeuer steht 5 m weiter südlich** (`world.FIRE_POS` z = 5,09,
   vorher 0 – sonst passt der Ring nicht vor die Mauer) in einer eigenen Wabe, die **6 Waben drumherum bleiben frei**
   (`fortress.is_ring_hex`; die nördliche ist zugleich der Torplatz). Lagerplatz (+Torverstärkung) in der Randwabe
   rechts neben dem Tor, Übungsplatz, Wehrgang-Baustelle und Gräber in der links. **Ruinen** liegen in den Randwaben
   x = ±27, das Wachhaus auf der Ecke (12, −5,3). **Wachtürme stehen auf Ecken** (3 m Abstand, nicht im Tor-Weg).
   Wohnhäuser, Farm und Kirche brauchen eine ganze Wabe; Mine und Steinbruch nur in Waben an der Mauer.
   Frei: 30 ganze Waben + Randwaben.
3. **Wohnwabe** (`"house"`, ersetzt Unterstand/Hütte/Fachwerkhaus und die festen Hüttenplätze): Brunnen in der Mitte,
   Stufe 1–5 = **2 / 3 / 4 / 5 / 6 Häuser** im Kreis, Tür zum Brunnen, Garten dahinter; **4 Erwachsene je Haus**
   (`hut_places` 2 → 4), Kinder dazu. Ab Stufe 4 alle Häuser **Fachwerk** (+Stimmung, braucht Zimmerei).
   Kosten: Bau **10 Holz**, je Stufe **6 Holz**, ab Stufe 3 +3 Stein, ab 4 +6 Bretter. Bewohner bauen sich kein eigenes
   Haus mehr; Neue ziehen in freie Plätze, Paare zusammen.
4. **Stufen für alle** (`building.can_improve/improve_cost`): 3 Stufen für jedes Dorf-Gebäude. Stufe 2 kostet den
   Baupreis, Stufe 3 das 1,5-Fache + **3 Stein** (`upgrade3_stone`). Sichtbar je Stufe (`building._build_deco`):
   Stufe 2 zwei passende Anbauten (Holzstapel, Fässer, Säcke, Karren …), Stufe 3 vier + Zaun und Laterne.
   **Farm:** Felder als Keile um den Hof, **2 / 4 / 6 Keile** (8/16/24 Beete). **Ställe:** Pferch wächst (1,8/2,6/3,3 m).
5. **Wege wachsen durch Benutzung** (`paths.gd`; Nachtrag Max: Kies von Anfang an „gar nicht gut“): wo Bewohner
   laufen, nutzt sich der Boden ab (`trample_gain` 0,02 je m): nach ≈ 25 Durchgängen eines 2-m-Feldes ein
   **Trampelpfad** (+5 %), ab Abnutzung **2,0** (≈ 50 Durchgänge, `gravel_wear`) **Kies** (+10 %). Ungenutzt verblasst
   es (`trample_fade` 0,0011/s): Trampelpfad in ≈ 2 Tagen, Kies (höchstens 3,0, `trample_max`) wird nach ≈ 4 Tagen
   wieder Erde (unter 70 % von `gravel_wear`). Quer durch eine Wabe mit Gebäude kostet die Wegsuche das **1,8-Fache**
   (`hex_cross_cost`, ab 1,6 m von der Kante) – Bewohner laufen lieber auf den Kanten, dort entstehen die Wege. Feuer und
   Festring sind frei begehbar. **Wege malen gibt es im Dorf nicht mehr**; draußen malt man weiter Kies/Pflaster.
6. **Baumenü:** zeigt beim Setzen alle Waben (frei = Linie, belegt = rot), Pfeiltasten springen eine Wabe weiter.
7. **Alte Spielstände** (`save_game.LAYOUT` 35): werden nicht geladen, gelöscht, Hinweis „Das Dorf steht jetzt in
   Waben …“. Damit sind die Umrechnungen alter Stände in `save_game.gd` entfallen (alte Gebäude-Namen, Häuser,
   Vorrat, Tiere, Rüstung, Pfeile, Bewohner ohne Namen; `arrows_old_save` gestrichen).
- **Geänderte Werte:** `hex_radius` 6 (draußen vorher 8), Palisade je Seite **3 Stücke = 6 Holz** (vorher 4 = 8),
  `hut_places` 4, neu `house_levels` 5, `house_fine_level` 4, `cost_house` 10, `cost_house_level` 6,
  `house_fine_boards` 6, `upgrade3_stone` 3, `hex_road_width` 1,2 (Rand, den Felder frei lassen),
  `hex_cross_cost` 1,8, `gravel_wear` 2,0, `trample_max` 3,0. Gestrichen: Unterstand, Hütte, Fachwerkhaus (+ ihre
  Kosten/Betten/Schlafwerte), `house_wood`, `mine_max_z`, `upgrade_cost_2/3`, `arrows_old_save`.
- Test: `tests/t.tscn` 0 Fehler (2 Spieltage, 9 von 10 Bewohnern im Haus, 2 Gärten, Speichern/Laden 6/6 Häuser);
  Bilder angesehen.
- **Lücken:** Das Licht der Feuerstellen draußen bleibt rund mit 8 m – größer als die 6-m-Wabe (Nachbarwaben bekommen
  Licht ab). Für 80 Bewohner braucht es ~4 volle Wohnwaben (+6 am Feuer). Bewohner *bevorzugen* die Kanten (Kosten),
  sie werden nicht gezwungen – kurze Gänge (< 6 m) gehen weiter geradeaus. Mit wenigen Bewohnern entstehen Wege
  langsam (nach 4 Spieltagen mit ~10 Bewohnern nur die Hauptwege). Draußen gibt es keine Trampelpfade (nur gemalte Wege).
  Der Festring ist nur frei – noch kein Fest darin. Gräber ohne Friedhof stehen eng in der Randwabe links vom Tor.
  Die Deko-Teile je Stufe sind einfache Klötzchen (später Blender). Skript-Zeit und Handy-Leistung nicht neu gemessen.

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
- **Ressourcen-Vorrat** (Max, 9.12.): `docs/RESSOURCEN.md` – kostenlose Repos, Skills, Klänge, Assets (MIT/CC0) und
  Steam-Hinweise. Nur Vorrat, nichts eingebaut. Claudes Bewertung steht oben in der Datei (was zu welcher Etappe passt).
- **Beakman-Methode als Skill** (Max, 9.12.): `.claude/skills/iso-2d-in-3d-game-pipeline/SKILL.md` (gemalte Assets auf
  Proxy-Meshes, Outline, Dissolve-Tod, Input Queue, modulare Abilities, Ground-Effekte). Noch nicht umgesetzt – bei Bedarf
  als eigene Etappe mit Look-Prototyp zuerst.
- **Fest im Festring** (Max, 34. Chat: „dort soll später das Fest stattfinden“): das Dorffest in den sechs freien
  Waben rund ums Lagerfeuer feiern (Festplatz-Gebäude dann streichen oder als Ausbau des Rings?).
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
