# Aschen – Fortschritt

**Stand (39. Chat, 11.12.): Einzelstücke im neuen Look** (Hütten, Feuerstelle, Felsen als gemalte KI-Bilder) – Details
unter „Einzelstücke (39. Chat)“. 38. Chat: **Boden im neuen Look** (Gras im Grün der KI-Textur, Erde ums Feuer, Schotter am Klippenfuß).
37. Chat: **Die große Mauer ist eine Basalt-Klippe** (100 m, unregelmäßige Säulen, Wehrgang
gestrichen, Schützensteg über dem Tor) – Details unten unter „Basalt-Klippe (37. Chat)“. Von Max getestet (#301/#302:
„begeistert“), dazu Angreifer kurz sichtbar und Holz-Reserve 10.
36. Chat: Probe-Szene des Look-Prototyps (`?look`). 35. Chat: Zielbild, Plan, KI-Bilder. 34. Chat: **Waben auch im Dorf**.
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

## Look-Prototyp „2,5D“ (geplant, Max 35. Chat)
Ziel-Look (Max' Bild vom 10.12., `docs/konzept/zielbild_basalt.jpg`; Ordner hat `.gdignore`): düstere Nacht in Blaugrün, warmes Lagerfeuerlicht, gemalt mit Tusche-Kanten,
die Mauer als **Basalt-Klippe** (senkrechte Säulen, abgebrochene Köpfe, Geröll am Fuß). Methode: Skill
`iso-2d-in-3d-game-pipeline`. Bäume und Kleinkram erst später. **Zeichnungen per KI.**
- **Mauer:** echte Blöcke, am besten **sechseckige Basaltsäulen** (passt zu den Waben) in verschiedenen Höhen; darauf
  eine **kachelbare Basalt-Textur** (Seiten: Säulenrillen und Risse, oben: raue Köpfe) per Shader mit dunklen Kanten.
  Kein Projizieren eines Gesamtbilds: so bleibt jede Mauerform möglich und der Zoom scharf.
- **Einzelstücke** (Hütte, Feuerstelle, Felsbrocken): KI-Bild im Kamerawinkel (35,3°/45°, orthografisch) auf grobe
  Proxys projiziert (Blender, `.glb`).
- **Licht kommt aus Godot**, nicht aus den Bildern: KI-Bilder mit gleichmäßigem Licht, ohne Schlagschatten.
- Held mit Umrisslinie, Nebel und Farbkorrektur, alles im Web-Build prüfen (Handy und PC).
- Konzeptbild der Blockmauer: `docs/konzept/spielflaeche_mauer.svg` (`tools/svg/mauer_svg.py [seed]`).
- **Bilder:** Max erzeugt sie in Midjourney nach Claudes Prompts (`docs/konzept/prompts_look_prototyp.md`); sein
  Basalt-Bild vom 10.12. ist selbst erstellt (Stil-Referenz, darf nachgebaut werden).
- **Die 8 Bilder liegen in `docs/konzept/ki/`** (`1_basalt_seite` 1024×2048, `2_basalt_kopf`, `3_weg`, `4_gras` je 1024²,
  `5_huette`, `6_feuerstelle` 1024², `7_felsbrocken`, `8_geroell` 1344×896). Stil passt gut zum Zielbild.
  Befund: Texturen kacheln nahtlos, aber große Einzelstücke wiederholen sich sichtbar (Felsblock im Weg, abgebrochene
  Säulen in der Basalt-Seite) → mischen/drehen oder später neu erzeugen. Bilder haben teils eingemaltes Licht
  (orange Kanten, leuchtende Hüttenfenster) und Schlagschatten auf weißem Grund (Feuerstelle, Felsen) → beim
  Freistellen entfernen. Gras recht grün/satt → im Shader entsättigen. Hütte und Felsen in passender Schrägsicht.

### Probe-Szene (36. Chat)
- **Aufruf:** Web-Build mit `?look` hinter der Adresse (`main.gd` wechselt dann zu `scenes/look_probe.tscn`).
  Tippen/Klicken oder Pfeiltasten: Held läuft, Kamera folgt.
- **Bilder:** `tools/look/freistellen.py` → `assets/look/` (Hintergrund = helle Fläche am Rand, die Tusche-Kontur
  stoppt das Füllen; Schlagschatten fallen mit weg; sattes Orange abgedunkelt; weiße Fenster dunkel; Sammelbilder in
  Einzelstücke zerlegt; Texturen auf 512 px).
- **Mauer** (`scripts/look/probe.gd` `_wall`, `shaders/basalt.gdshader`): 5 Reihen Sechseck-Säulen (Halbmesser 0,85 m,
  hinten 9–20 m hoch, vorn 45 % abgebrochen 1,2–5,5 m, einzelne Stümpfe davor), Köpfe schräg abgebrochen, alles ein
  Mesh. Seiten = Textur 1, Köpfe = Textur 2, **Tusche-Kanten im Shader** an jeder Säulenkante (0,07 m).
- **Einzelstücke** (`shaders/look_prop.gdshader`): „Project from View“ in Echtzeit – das Bild wird entlang der festen
  Kamerarichtung auf eine Kiste (Iso-Achsen) gelegt, die die Zeichnung genau abdeckt; Proxy-Größe und Anker rechnet
  `_prop` aus der Bildbreite (m). **Kein Blender nötig.** Licht teils flach (`flatten` 0,6), damit Kistenkanten nicht auffallen.
- **Boden** (`look_ground.gdshader`): Gras entsättigt (20 %), blaugrün, zwei gedrehte Lagen gegen das Kachelmuster;
  Weg grau entlang eines Linienzugs; dunkler Schotter am Mauerfuß.
- **Licht:** Mond blaugrün mit Schatten, Lagerfeuer orange (18 m, Schatten an), Nebel, Filmic, Kontrast 1,12.
  Flamme = Billboard mit Rauschen in harten Farbstufen + Funken. Held = `held_b.glb` + Umrisslinie (`shaders/outline.gdshader`, Inverted Hull).
- **Kamera wie im Spiel** (orthografisch 35,3°/45°) – die KI-Bilder sind in diesem Winkel gemalt, steiler würde sie verzerren.
- Vergleich mit dem Zielbild: ähnliche Farben und Stimmung, Säulen lesen sich als Basalt. **Lücken:** Säulen
  regelmäßiger und schmaler als im Zielbild (dort breite, verwitterte Blöcke, Felsnasen); weniger warmes Orange an der
  Mauer; Flamme noch einfach; Proxys sind Kisten (Held kann hinter flachem Geröll falsch verdeckt werden); keine
  Bäume fehlen (später).
- **Nach Max' Test (Build #296, „schon ganz nice“):** Held läuft nicht mehr in Mauer, Felsen und Hütte (Kreise je
  Säule/Stück in `blockers`); Einzelstücke werfen keine Schatten mehr (Kisten-Schatten wirkten zufällig), nur Mauer und Held. Software-Grafik im Container 5–7 FPS – Handy-Leistung erst im Web-Build prüfen.

### Basalt-Klippe (37. Chat)
Max' Vorgaben: 100 m hoch (Ende nie sichtbar), Wehrgang fällt weg, Säulen mal breit, mal schmal. Max' Antworten:
Wachturm bleibt (schießt nur noch innen), Schützen-Ersatz am Tor, draußen wird die Klippe abgeschnitten.
- **Bausteine** (`scripts/look/basalt.gd`, `class_name Basalt`): `column` (Säule mit beliebigem Umriss, schräger Kopf,
  verdeckte Seiten fallen weg), `scatter` (Poisson-Punkte mit wechselndem Abstand), `cells` (Voronoi → 5- bis 7-Ecke),
  `material`. Die Probe-Szene nutzt dieselben Bausteine. Shader `shaders/basalt.gdshader`: Kopfhöhe jetzt in `UV2.y`
  (vorher `COLOR.r`, reichte nur bis 32 m), dazu `cut_y`, Loch vor dem Helden (`hole_r`, gerastert, bleibt undurchsichtig
  gezeichnet), nach oben dunkler (`dark_from` 25 → `dark_to` 90 m, bis 20 %), Schnittfläche dunkel (Rückseiten).
- **Mauer** (`world._make_great_wall`): ein Mesh, Säulen 0,6–2 m (`WALL_COL_MIN/MAX`, Gruppen breit/schmal), ±84 m,
  ~5 000 Dreiecke, Bau ~80 ms. Hinten 80–100 m; vorderster Meter: 35 % abgebrochen (1,5–8 m), 20 % Absätze (12–40 m);
  Stümpfe innen (bis 1 m vor der Mauer) und draußen (bis 1,5 m). Am Tor eine glatte Schlucht (6 m). Kollision unverändert
  (Kästen 3 m hoch), die Kollisions-Kästen der alten Tortürme sind weg.
- **Draußen** (Held nördlich der Mauermitte): Die Kamera schaut von Süden, eine 100-m-Wand würde fast alles verdecken →
  Klippe auf **7,5 m** abgeschnitten (`WALL_CUT`, gleitet in < 1 s), dazu ein Loch um den Helden (`wall_fade_width` 6 m =
  Halbmesser, `wall_fade_alpha` 0,45). Die einzelnen 6-m-Mauerstücke (`_wall_segs`) sind gestrichen.
- **Kamera:** `DISTANCE` 40 → 160 m, `far` 100 → 330 (sonst schneidet die Bildebene die hohe Klippe ab; orthografisch,
  das Bild bleibt gleich).
- **Wehrgang gestrichen:** Treppen, Posten, Baustelle (Knopf am Übungsplatz), Kamera oben, `Config.wallwalk_*`,
  Spielstand-Eintrag. Alte Spielstände laden weiter (eine Wehrgang-Baustelle darin wird übersprungen).
- **Schützensteg** (`scripts/fortress/gate_nest.gd`, ersetzt `wall_stair.gd`): Holzsteg 6,8 m hoch in der Schlucht über
  dem Tor, Leiter an der Westwand. **2 Plätze je Torstufe** (2/4/6/8), werden vor den Turm-Plätzen besetzt; Reichweite
  am Boden gemessen, kein Höhenbonus mehr.
- **Wachturm bleibt**, schießt (Turm und Bewohner darauf) nur noch diesseits der Klippe (`world.is_inside`, z > −13,5:
  Lager und Tordurchgang). Held auf dem Turm: Hinweis „Weitblick übers Dorf“.
- Test: lädt ohne Fehler; Sturm → 2 Bewohner auf dem Steg (Höhe 6,8, `on_nest`); Bilder innen/draußen/Schlucht angesehen.
- **Lücken:** Anstürme werden schwerer (höchstens 8 Plätze statt 12 Wehrgang-Plätze + Turm schießt nicht mehr hinaus) –
  nach Max' Test anpassen. Der Held selbst kann von drinnen weiter durch die Klippe zielen (Skills prüfen keine Mauer).
  Krähen fliegen weiter „über“ die 100-m-Mauer. Der Steg kann draußen den Helden kurz verdecken (nicht im Loch).
  Leistung am Handy erst im Web-Build prüfen.

- **Nach Max' Test (Build #301, „begeistert“), zwei Wünsche:**
  - **Angreifer kurz sichtbar:** Wer den Helden trifft (`player.take_damage` setzt `enemy.revealed_until`), ist
    `Config.attacker_reveal` **2,5 s** sichtbar, auch hinter dem Helden und im Dunkeln – als **rote Silhouette** über der
    Dunkelheits-Maske (`enemy_sight.gd`, `material_overlay`, Priorität MIN + 3 wie die Asche). Werte-Menü „Angreifer sichtbar s“.
  - **Holz-Reserve 10:** neu `Config.fire_wood_reserve` 10 (vorher galt `vital_reserve` 5 für Holz und Nahrung; Nahrung
    bleibt bei 5). Träger nehmen beim Abholen höchstens, was über der Reserve liegt (vorher konnten sie unter die Grenze
    greifen, wenn das Feuer inzwischen verbrannt hatte). Werte-Menü „Holz-Reserve fürs Feuer“.

### Boden im neuen Look (38. Chat)
- **Ein Boden für alles** (`world._make_ground`, `shaders/look_ground.gdshader`, auch von der Probe-Szene genutzt): eine
  Fläche über Außengebiet und Lager. Gras in der Farbe der Textur (Max nach #305: blaugrün war zu nah am Basalt; Max probierte graugrün und ocker, entschied dann: das Grün der Gras-Textur, etwas entkräftet, `grass_sat` 0,65, `grass_tint` 1,25/1,15/0,92; zwei gedrehte Lagen + großes Rauschen, kahle Stellen),
  **abgetretene Erde ums Feuer** (`worn_r` 13 m, Erde = `weg.png` kleiner in zwei Lagen, gedämpft), **dunkler Schotter am
  Klippenfuß** auf beiden Seiten und im Tordurchgang (`wall_half`), draußen dunkler (`out_dim` 0,75).
- Gestrichen: die 84 weichen Bodenflecken (`_spot`, `shaders/ground_spot.gdshader`), der helle Fleck um den Festungskern
  und der Weg-Linienzug der Probe-Szene (dort jetzt Erde ums Feuer).
- Wege (`paths.gdshader`): Kies kühler grau, Trampelpfad dunkle Erde statt Rotbraun und voll deckend (sonst im Ocker unsichtbar). Waben-Linien im Baumenü bleiben gut
  lesbar (Testbilder), unverändert.
- **Lücken:** Leistung am Handy erst im Web-Build prüfen.

### Einzelstücke (39. Chat)
- **Baustein `LookProp`** (`scripts/look/look_prop.gd`, aus `probe._prop` herausgezogen, Probe-Szene nutzt ihn mit):
  `make(bild, breite_m, flip, tint)` gibt einen Knoten am Fuß mit der Bild-Kiste zurück; Materialien werden je Bild
  geteilt. Shader `look_prop`: Skalierung der Node verkleinert das Bild mit, `flip` spiegelt, `tint` ist jetzt eine Farbe.
- **Feuerstelle** (`fire.gd`): Bild 3 m statt Steinkreis und Scheiten; Flamme = 2 gemalte Billboards (`look_flame`,
  behält jetzt die Skalierung) statt Kegeln. Licht, Flackern, Omen, Ring unverändert.
- **Felsen** (`rock_node.gd`, Deko-Felsen `world._make_rock`): `LookProp.rock` wählt eins der 6 Felsbrocken-Bilder fest nach
  Ort (gleich nach Laden), Breite 2,3 × Halbmesser, jedes zweite gespiegelt; **Erzader rostrot** getönt; schrumpft beim Abbau.
- **Hütten der Wohnwabe** (`hut.gd`): Bild 2,6 m, **Tür nach rechts oder links vorn** (gespiegelt, je nach Blick zum
  Platz); **Fachwerk = dasselbe Bild etwas heller**. Garten bleibt im alten Look.
- **Gegen „aufgeklebt“ (Max nach den ersten Bildern):** Schatten am Boden in Form der Zeichnung (`look_shadow.gdshader`:
  flaches Viereck, Bodenpunkt schaut entlang der Sonne auf einen „Pappaufsteller“ durchs Stück; Sonne von links ≈30°,
  Stärke 0,7, dazu dunkler Fleck am Fuß 0,55; kein Schatten-Pass, Feuerstelle ohne). Im Bild: Fuß abgedunkelt
  (`foot_dark` 0,45 bis 0,6 m), Unterkante ausgefranst wie Gras davor (`tufts` 0,16 m), Farbe weniger satt (`sat` 0,8).
- **Maßstab (Max wählte „groß“ aus 3 Stufen, nach #309):** Haus 3,8 m statt 2,6 (`hut.W`; Bett, Garten, Kollision
  rechnen daraus), Häuserring 3,9 m statt 3 (`Config.home_ring`), Bodentextur `tile_m` 4 statt 7 m (Gras feiner).
  Gärten liegen dadurch knapp über dem Wabenrand.
- **Lücken:** Hütten südlich vom Brunnen zeigen die Tür zur Kamera statt zum Platz (Rückseiten-Bild per Midjourney
  später); kein eigenes Fachwerk-Bild; alle anderen Gebäude noch Klötze; Leistung am Handy im Web-Build prüfen.

## Nächster Chat
**Geplant für den 40. Chat:** nach Max' Test der Einzelstücke weitere Gebäude im neuen Look (welche zuerst, mit Max
abstimmen; braucht neue KI-Bilder). Nebenbei offen: Balance der
Anstürme (Steg 2–8 Plätze statt Wehrgang, Turm schießt nicht mehr hinaus) – nach weiteren Tests.
Danach weiter offen: Max' Test der Dorf-Waben (Build aus dem 34. Chat), **Skript-Zeit** (Max am PC: 15,9 ms Skript bei
73 Bewohnern – mit `tests/prof31.tscn` messen), Boss-Beute prüfen, Blender-Modelle der Gegner.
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
