# Aschen – Fortschritt

**Stand (31. Chat, 7.–8.12.): Umbau zu „Die Mauer“ (v0.7) läuft.** Im 31. Chat: **Palisaden-Ring um Feuerstellen draußen**
(per Knopf Stück für Stück, mit Roden) und **FPS**: Gebäude/Mauer aus weniger Einzelteilen, „Grafik: Auflösung 3D“ im
Werte-Menü, Messwerte in der FPS-Zeile. Davor (30. Chat): Maus-Blick, Tor-Licht, Palisadenwall, Hover-Texte, Tag heller.
Als Nächstes: Feuerstellen als Sechsecke (siehe „Nächster Chat“), danach Blender-Modelle. Ältere Chats, Etappen und Versionen (v0.1–v0.6, Chats 1–28) stehen
im **Archiv `docs/FORTSCHRITT_ARCHIV.md`** – nur bei Bedarf lesen. v0.6 „Überlebe 10 Nächte“ ist gesichert (Branch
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
**Geplant für den 32. Chat: Feuerstellen als Sechsecke, Palisaden je ganze Sechseck-Seite** (Wunsch Max, 8.12.; Stand
Build #262, Spiel wie #261). Danach Blender-Modelle.
- **Max' Wunsch (wörtlich sinngemäß):** Feuerstellen leuchten weiter rund, haben aber **sechseckige Grenzen innerhalb des
  Radius** – ganz schwach sichtbare Sechseck-Linien statt des Kreises. Feuerstellen kann man **nicht ineinander bauen**,
  nur **Sechseck an Sechseck**. Palisaden baut man **daran, aber nur komplett: eine ganze Seite des Sechsecks**.
- **Zuerst mit Max klären (vor dem Bauen):**
  1. Größe: Ecken des Sechsecks auf dem Lichtkreis (8 m → Seite 8 m, Mittelpunkte benachbarter Feuerstellen ~13,9 m
     auseinander)? Oder kleiner/größer?
  2. „Sechseck an Sechseck“: festes Wabenraster über der ganzen Karte (Feuerstelle rastet ein) oder frei, aber die
     nächste muss genau an eine Seite einer vorhandenen anschließen? Die erste Feuerstelle frei?
  3. Gemeinsame Seite zweier Sechsecke = eine Palisade (nicht doppelt). Kosten je Seite (8 m ≈ 4 Stücke à 2 Holz →
     8 Holz?), Leben je Seite, Bauzeit? Bau per Knopf wie jetzt (Held steht auf der Seite)?
  4. Gilt das Licht dann nur im Sechseck (Sicht/Dunkelheit, `darkness.gdshader`, `Lights.lights_up`) oder bleibt der
     Lichtkreis rund und nur die Grenzlinie ist sechseckig?
  5. Was passiert mit bestehenden Feuerstellen/Ring-Palisaden in alten Spielständen (Holz zurück?).
- Technisch: Ring-Code ersetzen (`fortress.pal_ring_at`, `palisade_on`, `add_palisade`, `building.pal_point/pal_rect/
  _build_palisade` – gerade Seiten statt Bogen), `place_buttons._place_pit` (Einrasten/Prüfen), Linien am Boden
  (schwach, z. B. ein dünnes Mesh je Seite oder im Boden-Shader).
- Danach noch offen: Rückmeldung zur FPS (FPS-Zeile antippen am PC, „Grafik: Auflösung 3D“), ggf. Miniatur-Look
  vereinfachen.
- Offen aus dem 30. Chat: Palisade-Kosten/Leben passend? Gegner, die sich verlaufen?
- Später: Blender-Modelle (Schildträger, Schleuderer, Brecher, Krähe, Rottenführer/Boss; `tools/blender/`).
- **Boss-Beute** (Rottenführer 25 %, große Bosse 50 %) im Spiel prüfen.
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/ring31.tscn` (Ring abgehen, setzen, roden, bauen, speichern, Bild), `tests/prof31.tscn`
  (Stoppuhr je Skript, Zahl der Meshes), `tests/pal30.tscn` (Palisade: Licht-Regel, bauen, Wegsuche draußen,
  Speichern, Verlorener schlägt durch, Abriss – headless), `tests/show30.tscn` (Bilder: Tor bei Nacht, Tag mit/ohne
  Tageslicht, Morgengrauen zum Vergleich; `xvfb-run` + Lavapipe: `VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`).
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`. **Achtung:** fehlende `Config.xxx` meldet der
  Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen `config.gd` prüfen.

**31. Chat (7.12.):** Max zu #255: „Palisadenwall sehr umständlich zu bauen … der Rest ist nice! Aber etwas wenig FPS
(selbst am PC).“ Gebaut:
1. **Palisade per Knopf** (`place_buttons.gd`, Taste **P**). Nach Max' zweitem Wunsch im selben Chat: **nur auf dem vollen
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

**30. Chat (7.12.):** Max: Rückmeldung zu #252 „passt soweit“. Gebaut:
1. **Maus-Blick am PC** (`player.gd` `_mouse_dir`): Sobald sich die Maus bewegt (nie am Handy), schauen Figur und Sichtfeld
   zum Mauszeiger; gelaufen wird mit WASD (wie bisher). Steht die Maus auf einem Knopf (Skill-Leiste, Menüs), bleibt der
   Blick, wie er ist. Dash geht in Laufrichtung (ohne Laufen: Blickrichtung). Skills zielen weiter selbst auf den
   nächsten **sichtbaren** Gegner – man „zielt“ also mit dem Blick.
2. **Tor hell** (`gate_lamp.gd`, gab es schon als zwei Feuerschalen draußen): dazu Wandfackeln an beiden Tortürmen außen
   und innen und eine Laterne im Torbogen; der Lichtkreis sitzt jetzt mitten im Tor (beide Seiten hell),
   `gate_light_radius` 9 → **12 m**. Brennt, solange das Hauptfeuer brennt.
3. **Palisadenwall** (Baumenü → Verteidigung → Palisade; Max' Antworten: Linie ziehen, Baustelle 2 Holz, Gegner schlagen
   durch, Bewohner kommen auch nicht durch, nur festes Licht): **Anfang und Ende antippen** (PC: klicken oder Pfeiltasten
   + Enter) → Linie aus Stücken je 1 Rasterfeld (2 × 2 m), über Eck immer Feld an Feld; grün = geht, rot = nicht (mit
   Grund). „N bauen“ legt je Stück eine Baustelle an (**2 Holz**, 4 s Bauarbeit), Träger/Bauleute wie sonst, auch draußen.
   Erlaubt **nur im Licht einer festen Lichtquelle** (Feuer, Fackelpfähle, kleine Fackeln, Tor, Türme – nicht Laterne/
   Morgengrauen), drinnen wie ein kleines Gebäude, draußen nicht auf Bäumen/Felsen/Wegen und nicht direkt vor dem Tor.
   Geht das Licht später aus, bleibt die Palisade. Knopf „Entfernen“: Baustelle gibt Material zurück, fertiges Stück 1 Holz.
   **Gegner** drücken dagegen, weichen aus; nach **2 s** an derselben Palisade schlagen sie mit ihrem Torschaden zu
   (`palisade_patience`); **150 Leben** je Stück (Werte-Menü). Zerschlagen → wieder Baustelle, **Reparatur 1 Holz**.
   **Bewohner** gehen nie hindurch (auch nicht, wenn sie festhängen) – drinnen und jetzt **auch draußen mit Wegsuche**
   (Raster vor der Mauer, nur wenn dort Palisaden/Türme stehen). Pfähle verbinden sich mit den Nachbarstücken. Am PC
   Schild beim Drüberfahren („Palisade, Leben x/150“), am Handy keins (wären zu viele). Im Baumenü eine Zeile für alle
   Palisaden-Baustellen („Alle aufgeben“).
4. **Hover am PC** (`fortress._hover_step`): Namen an den Häusern der Bewohner und die zweite Zeile an Gebäuden erst,
   wenn die Maus darüber steht; der Gebäudename bleibt. Handy unverändert.
5. **Tag heller im Sichtfeld** (`darkness.gdshader`, `darkness.gd`): am Tag ein heller Kreis (bis `day_sight` 11 m) nur im
   Blickfeld + echtes Licht am Helden, wie beim „Morgengrauen“ (im Bild verglichen: fast gleich). Mit der Dämmerung
   schwächer, nachts aus. Werte-Menü „Tag: Sichtfeld hell“ (1 = wie Morgengrauen, 0 = aus wie vorher).
- Test: headless (`tests/pal30.tscn`): Licht-Regel, 7 Stücke gebaut, Wegsuche draußen führt um die Linie, Speichern
  (Leben, Reparatur), ein Verlorener im Sturm aufs Tor zerschlägt ein Stück nach ~27 s, Abriss. Bilder (`show30`).
  Maus-Blick und Hover nur im Code geprüft (keine Maus im Test).
- **Lücken:** Gegner haben weiter **kein echtes Wegfinden** – an langen Wällen drücken sie gegen die Palisade und
  schlagen sich durch, statt die Lücke zu suchen (gewollt als „durchschlagen“). Schließt man Bewohner ganz ein (oder ihr
  Ziel), stehen sie fest. Krähen fliegen nicht darüber (stoßen auch dagegen) – ggf. ändern. Der Spieler kommt
  auch nicht hindurch. Am Handy gibt es kein Schild an der Palisade (Leben sieht man dort nicht). Maus über dem
  Bildschirmrand/Menü: Blick bleibt stehen.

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
