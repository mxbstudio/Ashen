# Aschen – Fortschritt

**Stand (29. Chat, 7.12.): Umbau zu „Die Mauer“ (v0.7) läuft.** Im 29. Chat die neuen Mechaniken aus dem Verschlanken
Teil B: **Farm** mit bis zu 8 Feldern (statt Getreidefeld + Scheune, kein Saatgut mehr), **Bäckerei mit Mühlen-Ausbau**, **Haus-Reihe**
Unterstand → Hütte → Fachwerkhaus, **größere Kirche**. Als Nächstes: Max' neue Wünsche (Maus-Blick, Tor-Licht,
Palisaden, Hover-Texte am PC, hellere Sicht am Tag), danach Blender-Modelle. Ältere Chats, Etappen und Versionen
(v0.1–v0.6, Chats 1–27) stehen im **Archiv `docs/FORTSCHRITT_ARCHIV.md`** – nur bei Bedarf lesen. v0.6 „Überlebe 10 Nächte“
ist gesichert (Branch `aschen-v0.6`, spielbar unter `/v06/`).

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
**Geplant für den 30. Chat: Max' neue Wünsche vom Ende des 29. Chats** (Stand: Build #252, Farm/Mühle/Haus-Reihe/Kirche drin).
- **Zuerst Max fragen, wie Farm (8 Felder), Mühle, Haus-Reihe und Kirche wirken** – und die offenen Fragen zur Palisade klären.
1. **Steuerung am PC:** WASD läuft, der Held schaut zum Mauszeiger (Handy bleibt wie es ist).
2. **Tor hell:** Fackeln/Laternen am Tor in der Mauer, es soll hell sein (echtes Licht → man sieht Angreifer am Tor).
3. **Palisadenwall** bauen – nur dort, wo Licht scheint (auch draußen vor der Mauer). **Vorher mit Max klären:**
   als Linie malen wie Wege oder Stück für Stück? Kosten (Holz je Stück)? Halten Gegner auf / werden sie zerschlagen
   (Leben, Reparatur)? Was passiert, wenn das Licht später ausgeht (Palisade bleibt – Regel nur beim Bauen)?
   **Lücke:** Gegner haben kein echtes Wegfinden (nur seitliches Ausweichen) – lange Wälle mit Lücken können sie
   schlecht umgehen; dann müssen sie sich durchschlagen. Bewohner-Wegsuche im Dorf muss die Palisaden kennen.
4. **Hover am PC:** Namen der Bewohner-Häuser nicht mehr im Bild, erst beim Drüberfahren mit der Maus. Gebäude: Name
   bleibt, die kleinen Details (zweite Zeile) erst beim Hovern. Am Handy vorerst alles wie bisher.
5. **Tag heller im Sichtfeld** (nur was man sieht, nicht allgemein) – etwa so hell wie bei der Ultimate „Morgengrauen“.
- Danach: Blender-Modelle (Schildträger, Schleuderer, Brecher, Krähe, Rottenführer/Boss; `tools/blender/`).
- **Boss-Beute** (Rottenführer 25 %, große Bosse 50 %) im Spiel prüfen.
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/farm29.tscn` (Farm, Mühle, Haus-Reihe, Kirche, Speichern),
  `tests/panel29.tscn` (Baumenü setzen), `tests/show29.tscn` (Gebäude bei Tageslicht als Bild, `xvfb-run` + Lavapipe:
  `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`). Ganze Spielszene mit Software-Grafik läuft nur mit ~2–6 FPS – lange
  Läufe dort nicht machen (headless testen). Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release).
  **Achtung:** fehlende `Config.xxx` meldet der Ladetest nicht – dafür das Python-Prüfskript.

**Max' Fragen (29. Chat), beantwortet:**
- *Modelle nur im Sichtfeld laden?* Godot zeichnet ohnehin nur, was im Kamerabild liegt. Zusätzlich alles im Dunkeln
  auszublenden (Gegner sind es schon) spart Zeichenarbeit, aber vermutlich wenig: am Handy kosten eher die Dunkelheit
  (Shader), Schatten und die Logik der Bewohner als die Modelle. Erst messen (FPS-Anzeige am Handy, z. B. 40 Bewohner),
  dann entscheiden. Als „Punkt“ weiterleben tun sie ohnehin – die Logik läuft unabhängig vom Bild.
- *Code schlank halten?* Ja, hilft als Richtschnur (steht jetzt in `CLAUDE.md`): Gestrichenes ganz entfernen, keine
  Schalter für Abgelehntes, lieber vorhandene Bausteine erweitern als Neues danebenbauen.

**29. Chat (7.12.):** Max: Rückmeldung zu #249 „passt alles“. Gebaut – die neuen Mechaniken aus Teil B:
- **Farm** (Baumenü → Felder und Vieh; 12 Holz; ersetzt Getreidefeld + Scheune): ein Hof (2 × 2 Rasterfelder) legt beim
  Setzen auf jedem freien Platz ringsum (4 Seiten + 4 Ecken, Max: „einmal ringsrum“) ein **Feld von 4 × 4 m**
  (2 × 2 Rasterfelder) an – bis zu **8** (12 × 12 m). Die Vorschau sucht eine Stelle mit möglichst vielen Feldern und
  zeigt sie gelb („6 von 8 Feldern passen hierher“); ist ringsum gar kein Platz, geht es nicht.
  Die Felder sind gesperrt (nichts darf darauf gebaut werden), man kann darüber laufen. Bauern säen (6 s je Rasterfeld),
  das Getreide wächst 600 s (auch nachts), Ernte **3 Getreide je Rasterfeld direkt am Hof** (volle Farm: 96 Getreide je
  2 Tage), Träger bringen es ins Lager oder direkt an Kochstelle/Bäckerei daneben. **Kein Saatgut, keine Garben** mehr
  (Waren entfernt; der Hauptzug bringt kein Saatgut mehr mit). Bauern: 1 je 8 Rasterfelder (volle Farm 4).
  Bauzeit: Hof + 5 s je Rasterfeld. Ställe, Bäckerei, Brauerei, Gasthaus brauchen jetzt die Farm statt des Felds.
- **Bäckerei** (vorher „Backhaus“): Stufe 1 wie bisher (Handmühle, 2 Getreide + 1 Holz → 3 Brot / 30 s). **Ausbau
  „Mühle“** (vor der Bäckerei stehen, Knopf; 10 Holz + 6 Stein + 4 Bretter, braucht Zimmerei) → „Bäckerei mit Mühle“:
  runder Mühlturm mit drehenden Flügeln; die Mühle mahlt am Gebäude 1 Getreide → 1 Mehl je 8 s, gebacken wird
  **2 Mehl + 1 Holz → 4 Brot / 20 s**, 2 Arbeitsplätze. Mehl ist keine Lagerware (bleibt in der Bäckerei).
- **Haus-Reihe** (Baumenü → neue Gruppe „Wohnen“): **Unterstand** 4 Plätze (8 Holz) · **Hütte** 5 Plätze (12 Holz + 4 Stein,
  braucht Holzfällerhütte; schläft besser 0,8, Stimmung +2) · **Fachwerkhaus** 6 Plätze (12 Holz + 8 Stein + 10 Bretter,
  braucht Zimmerei; Stimmung +5). Jedes direkt baubar **oder** ausbaubar (vor dem Haus stehen, Knopf „… ausbauen → …“):
  Kosten = Differenz (Unterstand → Hütte 4 Holz + 4 Stein, Hütte → Fachwerkhaus 4 Stein + 10 Bretter). Keine Stufen mehr
  (vorher Unterstand/Fachwerkhaus mit 3 Stufen à 4/6 Plätze). Belegt wird Fachwerkhaus → Hütte → Unterstand.
- **Kirche größer:** 6 × 8 m (vorher 4 × 4): Schiff mit Satteldach, Strebepfeiler, warm leuchtende Fenster, Portal,
  7 m hoher Turm mit Spitzhelm und Kreuz (~10,5 m). Kosten unverändert.
- Werte-Menü: „Farm: Getreide je Rasterfeld“, „Farm: Wachsen bis reif“, „Bäckerei mit Mühle: s je Backgang“.
- Test: alle Werte und Abläufe headless geprüft (`tests/farm29.tscn`, 0 Fehler); ein langer Lauf mit Grafik brach
  ab (Software-Grafik zu langsam) – im echten Spiel also noch nicht über Tage beobachtet.
- **Lücken:** Die Felder werden nur beim Setzen festgelegt – wird später Platz frei, kommt kein Feld dazu (Farm abreißen
  gibt es nicht). Alte Spielstände verlieren Getreidefelder und Scheunen. Ertrag/Kosten sind geschätzt – Balance im
  langen Spiel noch nicht geprüft.

**28. Chat (7.12.):** Max: „Die Monster bleiben manchmal an Bäumen, Feuerstellen, Steinen oder sonstigen Dingen hängen.“
- **Ursache:** Gegner laufen geradeaus aufs Ziel. Trifft einer ein rundes Hindernis genau mittig, rutscht er nicht
  seitlich ab und steht still (nur in der Belagerung wurde er nach 5 s vors Tor versetzt).
- **Ausweichen** (`enemy_base.gd` `_detour`, `_note_obstacles`): Stößt ein Gegner frontal gegen ein festes Hindernis,
  läuft er seitlich daran entlang (Seite: die, zu der er ohnehin schon neigt), bis der Weg frei ist. Er behält die
  Seite bei; kommt er 2 s lang kaum vom Fleck (Ecke zwischen zwei Häusern), versucht er die andere Seite.
  Gilt für alle Gegner und alle Ziele (Held, Tor, Bewohner, Lagerplatz, Trupp). **Nicht** an der großen Mauer, am Tor,
  am Kartenrand (Gruppe `no_detour` in `world.gd`) und nicht an anderen Gegnern – dort bleibt alles wie bisher.
- Getestet (`tests/detour28.tscn`, nicht im Git): Baum, Feuerstelle, Fels, Haus, Baumgruppe → vorher alle hängen
  geblieben, jetzt alle in 5–6 s am Ziel; Sackgasse zwischen zwei Häusern ~11 s. Spiel startet ohne Skriptfehler.
- **Lücken:** Kein echtes Wegfinden – in sehr verwinkelten Lagen (enge Gassen im Dorf) kann ein Gegner noch Umwege
  laufen; die bisherigen Notlösungen (Versetzen nach 5 s in Belagerung/Trupp) bleiben als letzte Sicherung. Die
  Lichtscheu (Gegner meiden Feuerkreise) ist unverändert – wer am Rand eines Lichtkreises „lauert“, hängt nicht,
  sondern will nicht hinein.

**Verschlanken, Teil A** (28. Chat, Max: „Ich möchte das Game ein wenig verschlanken“ – A komplett):
- **Angriffsformen entfernt** (Zange, Plünderzug, Schützenjagd, Rammnacht, Schwarm; waren seit dem 27. Chat aus): jede
  Belagerung ist der große Hauptzug, danach Trupps. Krähen kommen weiter manchmal mit (`crow_sturm_chance`).
- **Sturmleitern entfernt** (aus Teil B vorgezogen): `enemies/ladder.gd` gelöscht, Werte `ladder_*` weg.
- **Übungspuppe** (`dummy.gd`, unbenutzt) gelöscht.
- **Blender-Modelle fest an**: Umschalter „Grafik: Blender-Modelle“ weg (Held, Verlorener, Kisten). Der Schildträger
  nutzt weiter die alten Formen, bis er ein eigenes Modell bekommt.
- **Abgeschaltete Optik-Schalter entfernt**: „Look: Ranken“, „Kein Schleier, wenn Held im Licht“ (#201).
- **`FORTSCHRITT.md` ausgemistet**: 2.900 → ~220 Zeilen; Altes in `docs/FORTSCHRITT_ARCHIV.md`.

**Verschlanken, Teil B – Entfernen** (28. Chat, Max' Liste; Spielstände egal, Max fängt neu an):
- **Held:** Tränke, Alchemist und Talente ganz weg (Max überlegt sich Ersatz). Talismane, Runen/Runenwörter,
  Schmiede-Ausrüstung und Skills bleiben. Kräutergarten bleibt (für die Heiler).
- **Beute:** Runen und Talismane nur noch von Bossen (`rune_drops.gd`): Rottenführer **25 %**, Nacht-Bosse und Hauptmann
  **50 %** (`loot_mini_chance`, `loot_boss_chance`); Treffer = halb/halb Talisman (falls noch einer fehlt) oder Rune
  (Rottenführer mittel, große Bosse selten). Normale Gegner, Verlorene, Ruinen und das Ereignis „Amulett“ geben nichts mehr.
- **Weg:** Schreine, Runensteine, Leuchtfeuer (+ Schnellreise; die Zone dort heißt jetzt „Mittelfeld“ mit Fackelpfahl),
  Hundehütte/Hund (die Warnung bleibt: „Die Wache ruft – sie kommen!“ 5 s vorher, `watch_warning`), Fallen,
  Vogelscheuche, Sturmleitern, Lehmgrube, Lehmstich, Salzsiederei, Räucherkammer, Milchkammer, Wassermühle,
  Kornspeicher (Getreide-Platz wächst jetzt mit dem Vorratslager), Imkerei, Schlachter, Gemeinschaftslager, Wiese,
  Flachsfeld, Weberei, Töpferei, Alchemist.
- **Waren weg:** Lehm, Salz, Flachs, Wolle, Räucherfleisch, Käse, Honig, Mehl, Heu, Mist, Pflug, Töpfe, Mühlsteine, Tränke.
- **Statt Lehm Stein:** Rinderstall, Schweinestall, Brauerei, Köhlerei, Rennofen (12 Stein), Fachwerkhaus, Gerberei.
- **Ställe** brauchen kein Futter. Rinderstall: Milch, Fleisch, Häute · Schweinestall: Fleisch, Häute · Hühnerstall:
  Eier · **Schafstall bleibt** und liefert **Stoff** direkt. Überzählige Tiere schlachtet der Stall selbst
  (`butcher_seconds`), außer Hühner. **Gerberei:** 2 Häute → 2 Leder.
- **Bäckerei** backt (langsam) direkt aus Getreide (Mühlen-Ausbau kommt im nächsten Chat).
- **Essen:** alle Sorten sättigen gleich (Gemüse heilt nicht mehr, Milch lässt Kinder nicht schneller wachsen); Abwechslung
  (3+ Sorten in den letzten 5 Mahlzeiten) gibt **+3 Energie je Stufe und Mahlzeit** (`diet_energy`) statt Tempo/Stimmung.
  Vielfalt im Lager zählt nicht mehr. Stimmung (mit Trauer, Stolz), Übung, Energie, Eigenschaften bleiben.
- **Werte-Menü** auf **44 Werte** gekürzt (Ansicht, Held, Start, Bewohner, Waren, Belagerung, Sicht) – alle anderen
  Werte stehen weiter in `config.gd` und können bei Bedarf wieder ins Menü.
- Klänge Hund, Leiter, Falle, Trinken gelöscht (Dateien + `sounds/QUELLEN.md`).
- **Lücken:** Die verborgenen Runen gab es nur an Runensteinen – sie sind vorerst nicht mehr zu finden (Runen werden
  ohnehin neu gestaltet). Getreidefeld + Scheune bleiben bis zur Farm im nächsten Chat. Häuser/Wohnplätze unverändert
  bis zur Haus-Reihe. Alte Spielstände laden, verlieren aber gestrichene Waren/Gebäude.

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
