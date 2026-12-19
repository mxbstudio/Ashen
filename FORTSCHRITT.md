# Aschen – Fortschritt

**Feedback-Runde nach Build #494 (19.12.).**
- Schrift: `assets/ui/fonts/Symbole.ttf` (DejaVu-Teilmenge ✓ ✕ ✗ ● ○ ★ ▸ ▾) als 2. Ersatzschrift in `text.tres` – das ✓
  fehlte überall (Legacy, Priority, Night work …). Legacy: Freigeschaltetes „✓ … – unlocked“ leuchtet wie Gewähltes.
- Roter Kreis: `EnemyBase._interrupt()` (Verlorener/Boss überschreiben) bricht das Ausholen ab, sobald ein Gegner
  nicht mehr in `_think` ist (Angst, Bekehren, Bewohner jagen, Belagerung, Tag …).
- Reap/Nahkampf setzt nur noch per Combo-Knopf nach (`combat._chain`: Nachsetzen nur mit Übergang).
- Lichtkuppel filigran: feines Wabennetz, schmaler Saum, aufsteigendes Lichtband, haarfeiner Bodenring.
- Ressourcenleiste: Waren-Symbole (`assets/ui/waren`, Bewohner = `mensch.svg` in Stimmungsfarbe, Nahrung = Brot),
  wird bei Platzmangel bis 70 % kleiner; Statuszeile kürzt „per day“ → „/day“ und verkleinert die Schrift bis 13.
- Sicht: Gegner bis `Config.sight_min_radius` 6 m immer sichtbar (auch ohne Laterne/Feuer), Augen bis `eyes_range` 9 m.
- Ahnenmaske: die gewählte (Standard: jüngste) Maske liegt draußen vor dem Tor (`Run.offered`, `Run.place_mask`,
  `LootDrop.place` Art "mask" mit Text darüber). Aufheben = tragen (`Run.wear`: Wirkung ab da, verlässt die Gruft),
  Banner „Brother X's Death Mask – Fury“. Liegenlassen = Lauf ohne Maske, sie bleibt in der Gruft.

**Denkende Bewohner, Schritt 3 + 4 – Dorfrat und Bitten an den Hüter (19.12.).**
- **Dorfrat** (`fortress/council.gd`, `fortress.council`): alle `Config.council_interval` 15 s Engpass-Kette aus dem
  Dorfgedächtnis: Essen negativ + Getreide da → Kochstelle; sonst Farm, sonst Sammler · Holz negativ und Vorrat < 1 Tag
  (Vorsteher klug: 2) → Holzfäller · Getreide stapelt sich → Kochstelle · alle Betten belegt und Essen positiv → Wohnwabe.
  `_grow`: erst ausbauen, neu nur wenn alle besetzt und höchstens 1 + Bewohner/`council_per_kind` 12 je Art; fehlt
  Material → warten, fehlt Stein/Bretter und niemand stellt sie her → Steinbruch/Zimmerei. Bauplatz-Wertung `best_spot`
  (Viertel der Art, Nähe zu Hain/Feuer/Feldern, Straße). Vorsteher = klügster Erwachsener; ab Klugheit
  `council_foresight` 4 plant er voraus, sonst erst wenn es knapp ist; stirbt er, meldet das Spiel den Nachfolger.
  Schalter im Lager-Menü „Village council: Off / Suggestions / Acts alone“ (Standard Suggestions, Spielstand).
  Vorschläge: blasses Sechseck + „Council: Farm?“ am Bauplatz bzw. über dem Gebäude; vorgetragen vom Vorsteher.
- **Bitten** (`fortress/pleas.gd`, Karte `ui/request_card.gd`, hält das Spiel nicht an): Held tagsüber im Dorf, keine
  Belagerung, kein Gegner in 16 m → alle 120–180 s geht ein Bewohner (≤ 25 m) zu ihm, ruft „Keeper!“, die Karte zeigt
  2–3 Antworten. Arten: Vorschlag des Rats (Vorsteher, Ja = bauen), Warnung Feuer/Essen (Vorrang Holz/Nahrung bis zum
  nächsten Morgen), Trost (Trauer halb), Dach für ein Paar (Versprechen, 2 Tage), Botengang (Held bringt 8
  Stein/Holz/Nahrung ins Lager, 2 Tage), sonst ein paar Worte (Einfältige öfter). Keine Belohnung für den Held (Max):
  nur Stimmung und Treue (`resident.loyalty` 0–100, Spielstand; erfüllt +8/+8, abgelehnt −1, vergessen −2, gebrochen
  −4/−6). Treue: Fluchtchance × (1,5 − Treue/100), Kampf ±10 %, Ängstliche mit Treue ≥ 70 verweigern nicht.
  Versprechen sind nicht im Spielstand.
- Simulation „Dorf baut allein“ (SCEN=D, Rat auf „Acts alone“, Held vor der Mauer, niemand baut sonst): bis Tag 21
  baut der Rat Kochstellen, Holzfäller, Farmen, Sammler, Steinbruch und 5 Wohnwaben; 70 Bewohner, 155 Nahrung, Feuer
  stabil, keine Toten. Werkzeug: Projektordner werkzeuge/dorf_sim/ (SCEN=A|B|C|D).

**Denkende Bewohner, Schritt 2 – Nutzen-KI und Klugheit (19.12.).** Jeder Bewohner hat `wits` 1–5 (unsichtbar, Max;
im Spielstand, gewürfelt 10/20/40/20/10 %, Kinder erben den Schnitt der Eltern ±1). `resident._choose_act` ist jetzt eine
Nutzen-Rechnung: jede Tätigkeit bekommt Punkte (Hunger 0,95, Nacht-Schlaf 0,8, Pflicht 0,5 + 0,45 × Dringlichkeit …),
`_best` nimmt die höchste, plus Zufall `Config.wits_noise` 0,12 je Stufe unter 5. `fortress.duty_for` gibt
[Tätigkeit, Dringlichkeit, Gedanke]: Klugheit 1 merkt nichts, 2 erst wenn es brennt, 3 wenn es heute knapp wird, 4–5 schauen
½–1 Tag (Holz) bzw. 2–3 Tage (Essen, wenn die Bilanz negativ ist) voraus. Wer keine feste Arbeit hat, hilft auch
tagsüber (`_jobless`). Bewohner-Menü: aufgeklappt steht oben in Anführungszeichen, was er denkt (`thought_text`, z. B.
„The woodpile shrinks faster than it grows. Better now than in the dark.“). Simulation 30 Tage: A (nichts gebaut) lebt
bis Tag 30 mit 15 Bewohnern, niemand geht; B 22 Bewohner, 145 Nahrung; C 22 Bewohner, 350 Nahrung.

**Denkende Bewohner, Schritt 1 – Sofort-Paket (19.12.)** (Max: Bewohner sollen Feuer und Essen im Blick haben;
Entwurf „Denkende Bewohner“, 4 Schritte). Dorfgedächtnis `fortress/ledger.gd` (`fortress.ledger`): je Gut herein/hinaus
der letzten `Config.ledger_days` 2 Tage, alles Essbare zusätzlich als "food"; gezählt in `add_good`, Holz/Stein-Setter,
`_set_food`, Verderben. HUD-Statuszeile: „Fire 4:20 +12/-15 per day · Food 3 days +20/-23 per day“ (rot, wenn mehr
hinausgeht). Kinder brauchen jetzt einen freien Wohnplatz (auch Kinder zählen bei `places()`) und eine positive
Essens-Bilanz. Freizeit-Pflicht (`fortress.duty_for`, resident `duty_wood/duty_cook/duty_food`): brennt das Feuer nicht
bis zum Morgen + 60 s oder reicht das Essen < 2 Tage, holen Bewohner in der Freizeit Holz (nachts nur im Hain), kochen
Getreide zu Brei (Kochstelle, sonst Lagerfeuer) oder sammeln Pilze fürs Lager; höchstens 15 % je Pflicht, Fleißige eher,
Energie ≥ 35, kostet 1 Stimmung. Dorf-Simulation 30 Tage: A (nichts gebaut) Feuer brennt bis Tag 31 (vorher aus an Tag
13), Essen erst Tag 22 alle (kein Feld); B stabil bei 22 Bewohnern (vorher alle tot ab Tag 21); C 22 Bewohner, 390
Nahrung (vorher Boom auf 95 und leer). Staub-Fix: `ImpactFx._burst` startet mit `emitting = false`.

**Gegner im Laternenkreis immer sichtbar (19.12.)** (Max: „wie bei Diablo“). `Lights.in_hero_lantern` (Kreis ohne
Schatten) zählt in `hero_can_see`; `enemy_sight` prüft keine Sichtlinie mehr. Wer im Laternenkreis im Schatten
eines Baums/Felsens steht, wird über der Dunkelheit gezeichnet. Angriffe brauchen weiter freie Bahn (`has_line_of_sight`).
Kriecher lauern im Rücken jetzt 0,8 m innen am Laternenrand (vorher 1,2 m außerhalb, mind. 2 m).

**Boss-Auftritt, Heilen, Knöpfe saftig (18.12.)** (Max, drei Reels; düster, kein Einfrieren).
- Boss (`boss._intro`, `hud.boss_intro`): beim ersten Herankommen dunkler Rand, schwarzes Band mit Name + Rang
  (RANKS, z. B. „First Lord of Night“), Stampfen + Druckwelle + Brüllen, ~3,3 s. Lebensleisten (`hud._smooth_frac`):
  Boss füllt sich beim Auftritt, Schaden hinterlässt hellen Rest (0,35 s, dann 0,7/s).
- Heilen (`ImpactFx.heal_glow`, `hud._heal_step`): goldene Funken + schwacher Lichtschein ab 8 Heilung, „+N“ zählt
  links der Heldenleiste hoch, Leiste füllt weich.
- Knöpfe (`UiStyle._juice`): Hover 1,03, Drücken 0,95 + dunkler, Loslassen Glutblitz (additiv) + 16 Funken.

**Beute, Erscheinen, Abbauen saftig (18.12.)** (Max, drei Videos „Make … juicy“; düster, nicht comichaft).
- Beute (`loot_drop.gd`, `shaders/loot_beam.gdshader`): Boss-Fund fliegt im Bogen heraus, schwebt und dreht sich,
  Lichtsäule (Rune mittel silbern, selten blutrot, Talisman gold), Glutfunken; Held ≤ 2,6 m oder nach 20 s → fliegt zu
  ihm, `hud.found` zeigt Art + Namen in der Mitte. Erst dann gutgeschrieben (`rune_drops.gd`).
- Erscheinen (`spawn_rift.gd`, `shaders/rift.gdshader`): 1 s Glutrisse, Aschestrudel saugt Funken, Gegner steigen auf
  (`EnemyBase.rise`, RISE_UP 0,55 s, Augen/Glutrisse glühen auf, ~1 s still), Aschering + Kamerastoß ≤ 12 m. Für
  Spawner-Gruppen und Wiedergänger, nicht für Kriegszüge.
- Abbauen (`rock_node._hit`, instance uniforms crack/crack_glow/hit_flash in `look_prop.gdshader`): Wackeln + Aufhellen,
  Risse je Stein, letzter Stein glüht, `ImpactFx.chunks` (Brocken hüpfen 3×), `ImpactFx.splinters` zum Helden (≤ Reichweite+0,8 m).
- Alles aus mit Wucht 0. Bilder: Projektordner look/juicy/.

**Dash saftiger (18.12.)** (Max, Video „Make dashes juicy“, 5 Schritte). Nur der eigene Dash (`player.try_dash`),
nicht Nachsetzen/Ansturm. Ausholen: Figur kurz gestaucht (1,25/0,72), im Dash gestreckt (z 1,4), `player._dash_shape`.
Nachbilder: 3 Stück (`ImpactFx.ghost`, `bake_mesh_from_current_skeleton_pose`, `shaders/ghost.gdshader` dunkel mit
Glutrand, 0,35 s). Speedlines: 8 Aschestriche (`ImpactFx.streaks`). Kamera: `camera_rig.kick()` zoomt 5 % heraus
(statt FOV-Kick, Kamera orthografisch). Ende: Kamerastoß 0,3, Aschestaub (`ImpactFx.dust`), Ausrutschen
`Config.dash_skid` 0,12 s (Rest-Schwung 30 %, ~0,4 m weiter). Klang „swing“ höher. Kein Einfrieren (Max 17.12.).
Alles aus mit Wucht 0. Probebild: Projektordner look/dash/probe.jpg.

**Wirtschaft effektiver (18.12.)** (Max: „Bewohner, die nicht müde sind, auch nachts arbeiten lassen“ + „X freie
Bewohner folgen dem Helden und bringen die Rohstoffe ins Lager“ + eigene Vorschläge, „setz alles direkt um“).
- **Träger:** Knopf „Porters 0/3“ neben dem Sammel-Knopf (Taste G, `ui/gather_button.gd`), `fortress.porters_wanted`
  (Spielstand). Freie Bewohner (`fortress._porter_step`, die dem Helden nächsten) folgen ihm (`State.FOLLOW`); hat er
  `Config.porter_take` 3 von einer Sorte und ist im Lager Platz, nimmt einer sie ab (`player.porter_load/hand_over`) und
  bringt sie zum Lagerplatz. Volle Trage stoppt das Sammeln nicht mehr, solange ein Träger kommt. Nur zur Arbeitszeit.
  Träger zählen nicht als frei (`is_free`), bekommen also keine Arbeit.
- **Nachtarbeit** je Gebäude (Gebäude-Menü, nicht draußen/Hütten): wer zum Feierabend ≥ `overtime_min_energy` 40
  Energie hat, arbeitet weiter (`resident._overtime`, `_ph()` bleibt "work", keine Pause), bis Energie < 18 → schlafen.
  Tempo × `overtime_speed` 0,75; `overwork` senkt die Stimmung (ganze Nacht −`overtime_mood` 12, Fleißige halb, Ängstliche
  doppelt, klingt je Tag um 6 ab). Getragen wird jetzt auch nachts (nur wer Arbeitszeit hat).
- **Vorrang** je Gebäude (Gebäude-Menü): Material-Aufträge dorthin +4, freie Arbeiter zuerst; fehlen welche, kommt einer
  aus einem Gebäude ohne Vorrang (`fortress._spare_worker`, Küche/Backhaus zuletzt, Wachstube nie).
- **Engpass-Symbol:** fehlt einer Werkstatt/Küche eine Zutat, steht ihr Waren-Symbol rot mit „!“ über dem Dach
  (`building.lacking`, `_show_lack`).
- **Ansporn:** Bewohner ≤ `hero_spur_range` 6 m vom Helden arbeiten +`hero_spur` 20 % (`resident.spurred`), kurz „+20 %“.
- Tragekörbe nicht gebaut: gibt es schon (Technik Schubkarre +50 %, Karren je Gebäude).
- Lücken: Träger nehmen nur Holz/Nahrung/Stein (keine Waren aus Gebäuden); niemand frei → Knopf zeigt „no free residents“.

**Lichtkuppel (18.12.)** (Max: „knallweiße, leuchtende Halbkugel um den Helden“, als eigener Skill). Neuer Segen
`dome` „Dome of Light“: `Config.dome_time` 6 s (+1 s/Stufe) Schild `dome_amount` 25 (+8/Stufe), Halbmesser
`dome_radius` 2 m (Max: mindestens so hoch wie der Held) + `dome_radius_per_level` 0,35 m (Stufe 5 = 3,4 m). Gegner laufen
hinein (19.12., Max: kein Wegstoßen mehr), nur Schleuder-Geschosse zerschellen am Rand. Abzweigungen:
Mirror Dome (Geschosse treffen den Werfer), Wide Dome (Radius +50 %, Schild −30 %). Bild: `shield_dome.gd` +
`shaders/shield_dome.gdshader` (additiv, Fresnel-Rand, Lichtschlieren, Bodensaum; Halbkugel-Deckel verworfen), blitzt
bei Treffern, blasser mit dem Schild-Rest, grell beim Brechen. Schutzwall bleibt ohne Kuppel (Max). Lücke: kein eigenes
Skill-Zeichen (Midjourney-Bild fehlt), Schleuderer zielen nie auf den Helden, nur auf Bewohner in der Kuppel.

**Holzaltar (18.12.)** (Max: „kleiner Holzaltar, bei dem man beten kann und so Wahn reduzieren“). Gebäude „Wooden Altar“
(`altar`, Baumenü „Basic Supply“, von Anfang an): 6 Holz, Ausbau + `Config.cost_altar_boards` Bretter (Stufe 3 wie immer
+ Stein). Im Gebäude-Menü „Pray“: der Held kniet `Config.pray_seconds` 3 s zum Altar gedreht, der Wahnsinn sinkt dabei gleichmäßig
um 25/35/50 je Stufe (Weglaufen bricht ab, Gesunkenes bleibt, Gebet verbraucht) (`Config.altar_madness`), **1 Gebet pro Tag auf jeder Stufe** (Max), `prayed_day` im Spielstand.
Ab Stufe 3 beten Bewohner dort wie im Kloster (Stimmung + Trauer, `fortress.altar_level`). Bild: Max' Midjourney-Blatt
(`docs/konzept/ki/3d/altar_stufen.png`, `freistellen.py altar_stufen=altar,altar_2,altar_3`), alle Stufen 5 m breit.
Neu in `modelle_3d.gd`: `_canvas` = dünne Leinwand zur Kamera, zeigt nur Gemaltes (Laternen, Gebetsbänder).

**Bauen nur mit Material im Lager (18.12.)** (Max: Eisenmine ließ sich ohne Bretter anfangen). Neue Bausteine
`fortress.cost_missing` / `missing_text` (Holz: Feuerreserve bleibt; bei Baustellen zählt, was offene Baustellen noch
brauchen, schon als verplant). Gilt jetzt überall: Baumenü (fehlt etwas → grau „Missing: 4 Planks“, `place_blocker`),
Verbessern (auch Holz), Umbauen, Torverstärkung (prüfte vorher nur das Gebäude), Techniken (nahmen vorher auch die
Feuerreserve). „needs: Carpentry, Carpentry“ doppelt behoben. Lücke: Holz/Stein in der Trage des Helden zählt nicht.

**Wahnsinn ohne wandernde Kästen (18.12.)** (Max: Rechtecke wandern übers Bild). `miniature.gdshader`: `vnoise` ist
jetzt Gradienten-Rauschen (Wert-Rauschen zeigte sein Gitter als Kästen, die mit der Zeit trieben: Negativ-Rand,
Schlieren-Länge) und läuft seitengerecht (`da`, vorher hochkant gestreckt). Schlieren je Bildpunkt versetzt
(`jit`) statt 4 harter Kopien (Namensbalken wurden zu Kästen-Reihen).

**Combos per Knopf (18.12.)** (Max: Übergänge dashten zu oft und unkontrolliert). Die Leiste greift ohne Übergang an;
wo einer gekommen wäre, öffnet `skill_bar._offer_combo` ein Fenster (`Config.combo_window` 1,5 s): Combo-Knopf über
dem Dash-Knopf (Taste X) zeigt den Namen + schrumpfenden Ring. Drücken (`fire_combo`) = derselbe Skill noch einmal mit
Übergang (Bewegung + Wirkung), danach `Config.combo_cooldown` 6 s (Knopf grau mit Sekunden). `chain_fast` gestrichen.
Schwung 1-2-3 und der kleine Nachsetz-Schritt im Nahkampf bleiben automatisch.

**Neuer Held „Wächter“ mit Kampfstab (18.12.)** (Max: Figur aus dem Hauptmenü als Hauptfigur). Körper = Max' Bild-zu-3D-
Modell (weiß, 39k Dreiecke, `tools/figur/quelle/waechter_weiss.glb`), mit `tools/figur/waechter_bauen.gd` (headless) auf
1,83 m gebracht, Bodenplatte weg, an das Puppen-Skelett gebunden (Bindehaltung = Arme 65° gesenkt wie im Modell;
Kutte unter der Hüfte = Becken/Oberschenkel gemischt, Ärmel nur nah am Arm, Gewichte geglättet) und Max' Vorder-/
Rückansicht (`assets/look/figur/moench_*.jpg`) als UV/UV2 projiziert → `waechter.res` + `waechter_skin.res` (mit LODs).
`shaders/moench.gdshader`, keine Umrisslinie (Max). Waffe = Kampfstab (`_staff`, quer durch die rechte Faust),
linke Hand greift per eigener Zwei-Knochen-IK (`Figur.Grip`, aus beim Laufen; TwoBoneIK3D bewegte nichts).
**Kampfanimationen** (Max: meine Schlüsselposen gefielen nicht): Kevin Iglesias „Human Melee Animations FREE“
(Standard-Asset-Store-EULA: frei im Spiel, kein Weiterverkauf, keine Nennung nötig; Original-FBX NICHT im öffentlichen
Repo) mit `tools/figur/kampf_uebertragen.gd` auf das UAL-Skelett übertragen → `assets/look/figur/kampf.res`:
Polearm_Idle (Stehen), Polearm_Attack (Stoß, Treffer 0,40 s: sickle, rift), TwoHand_Attack (Hieb von oben, 0,57 s:
sickle2, bell, ashstorm); Rundschlag (scythe) = Stoß + eine Drehung (`STAFF_MOVES`). Lücke: Kutte verzieht sich bei
großen Bewegungen (Ärmel mit Rumpf verwachsen). Geprüft und verworfen: Sketchfab „Lowpoly Monk Costume“ (bunt, ohne
Kopf), „Shadow Monk Assassin“ (1,9 Mio. Dreiecke).

**Trefferstopp ganz gestrichen (17.12.)** (Max: Zeitlupe blieb beim Tod und beim Level-Up hängen, „komplett raus“). Keine Zeitlupe mehr (`camera_rig.impact` nur noch Kamerastoß), auch nicht bei kritischen Treffern am Helden und beim Stufenaufstieg.

**Hauptmenü (17.12.)** (Max: „Hauptmenü, in dem man landet, wenn man das Game startet oder die Runde verloren/gewonnen
hat“, dann sein Midjourney-Bild in Ebenen zerlegt + eigene Schrift). `ui/main_menu.gd` (ersetzt continue_panel und
game_over.gd) auf eigener Ebene `Menu`; UI und 3D-Welt sind solange aus. Bild = Max' Midjourney-Startmenü mit Titel
und drei Rahmen (`assets/ui/menue/menue.jpg`, Original `docs/konzept/ki/ui/hauptmenue/menue_midjourney.jpg`); ein
Shader lässt orange Flammen flackern/züngeln und den Runenkreis + Titelglut pulsieren (zündet beim Öffnen), Glut
steigt auf. Bild immer bildschirmhoch (Handy: Seiten etwas abgeschnitten; Breitbild: Ränder laufen ins Dunkel).
Unsichtbare Knöpfe über den gemalten Rahmen (`PLATES` in Bildpixeln): „Continue“ (grau ohne Spielstand), „New Run“,
„Legacy“ (neu: Erbe ansehen + Herkünfte/Lagen freischalten, vorher in New Run). Nach Sieg/Niederlage Ergebnis +
Erbe-Gutschrift im dunklen Kasten im Kreis. Unterseiten über abgedunkeltem Bild, Spielstand wird erst beim Losgehen
gelöscht. Start-Toasts nur noch bei neuem Lauf (`main.intro`). Unterseiten-Knöpfe = Rahmen aus Max' Bild (`assets/ui/menue/knopf.png`, `main_menu._skin`, gewählt = wärmer).
**Schrift „Ashen“**: aus Max' Musterbild (`docs/konzept/ki/ui/schrift_vorlage.jpg`) nachgezeichnet
(`tools/ui/schrift_zeichen.py` + `schrift_bauen.py`, potrace → `assets/ui/fonts/Ashen.otf`, 78 Zeichen: A–Z, a–z,
0–9, Satzzeichen, ’ · –). Ist jetzt die Schrift für alles (`text.tres`); fehlende Zeichen (Klammern, %, „ “ …) kommen
aus Alegreya. Cinzel gestrichen. Lücken: kein Kerning, Großbuchstaben auf gleiche Höhe gezogen (im Musterbild
schwankten sie). Offen: Knopf „Main menu“ im Spiel, Menümusik.

**Formen nur per Kauf + Menü-Vorlage (17.12.)** (Max: „jeder Skill hat erstmal nur eine Hexagon-Karte, die restlichen
muss man sich kaufen“). Jeder Angriff hat am Anfang nur seine Grundform; `SkillData.SKILL_FORMS` listet je Skill die
passenden Formen (jede Sonderform passt zu 2–4 Skills), gekauft in der Kampfschule gilt eine Form für alle passenden
Skills (auch Linie/Fächer/Nova/Fernkreis kosten jetzt). Sperre „andere Formen ab Skill-Stufe II“ gestrichen. Auf jeder
Form-Karte der Kampfschule stehen die Zeichen der eigenen passenden Skills, dahinter „+N“ (`FormCard.users`). Alte
Spielstände verlieren die bisher freien Formen. Gebäude-Menü und Karten nach Max' Midjourney-Vorlage
(`docs/konzept/ki/ui/menue_vorlage.jpg`, zugeschnitten mit `tools/ui/menue_vorlage.py`): Glut-Leiste oben, Leiste
unten, Steingrund (`UiStyle.sheet()`), Karte mit Goldrand (`UiStyle.draw_card`). Offen: Knöpfe noch blaues Eisen.
Kampfschule (Max: „mein Bild nehmen, wie es ist“): ganze Bildseite `school_page.gd` = Max' Bild (KI-Text entfernt,
geschärft, `assets/ui/kampfschule.jpg`), vier Form-Karten je Seite in den Rahmen, Blättern; Antippen lernt die Form,
danach hebt es sie auf II/III; Lagerbestand oben, Kosten rot wenn zu wenig, Antippen sagt, was fehlt. „‹ Building“ führt zum normalen Gebäude-Menü (Ausbau). Seite ist top_level + touch_blocker (sonst nahm die Handy-Steuerung die Finger).

**Nasser Boden + Dunst (17.12.)** (Paket 2 zum Midjourney-Bild, Max: „Jo, do it“). Boden-Shader mit Glanz
(`look_ground.gdshader` wetness): feuchte Erde etwas dunkler und matt glänzend, Pfützen auf Wegen und in Senken
(dunkel mit einem Hauch Himmel, fast glatt), in denen Feuer und Mond echte Glanzlichter werfen. Dunst: der obere
Bildrand verschwimmt nicht mehr ins Schwarz, sondern in einen Schleier (nachts kalt-blau, am Tag warm-grau,
`miniature.gdshader` haze). Regler „Wet ground“ und „Haze in the distance“ (0 = aus). Echte Spiegelbilder gehen im
Browser-Renderer nicht. Offen: Paket 4 (Häuser feiner bemalen, braucht Max' Bilder).

**Mondnacht wie im Midjourney-Bild (17.12.)** (Max ließ einen Screenshot von Midjourney „wie Diablo 4“ umgestalten,
wählte Paket 1 + 3). Nachts ist es außerhalb des Lichts nicht mehr fast schwarz: kaltes Mondlicht (Mond ×8, Grundlicht
×1,6 in `day_night`), Finsternis höchstens 0,55 und kalt-blau (`darkness.gdshader` moonlight), Schatten blaugrau
(`miniature.gdshader` moon); Holz und Dächer behalten im warmen Feuerschein ihre Farbe (Aschewelt nur noch im Dunkeln).
Gegner bleiben im Dunkeln unsichtbar (enemy_sight). Held und Bewohner werfen lange Schatten vom Feuer weg
(`darkness._figures`, nur Bild, `Config.shadow_figure` 0,22 m). Regler „Moonlit night“ und „Figure shadows“ im
Werte-Menü. Schrift: alle Texte ohne eigene Schrift jetzt in Alegreya (OFL, SemiBold, Normalziffern,
`assets/ui/fonts/text.tres` als Projekt-Schrift), Cinzel bleibt für Titel. Vergleich im Projektordner
`look/mj_vergleich/`. Offen: Häuser feiner bemalen (Paket 4); Fenster leuchten
weiter nur, wenn jemand drin ist (Max' frühere Entscheidung).

**Direkt zum Abnehmer (17.12.)** (Max: „Gebäude bringen ihre Rohstoffe direkt zu Gebäuden, die sie brauchen, wenn das
näher als das Vorratslager ist“). Gab es schon, aber nur bis 6 m Abstand. Jetzt geht jede Ware direkt zum nächsten
Gebäude, das sie braucht (alle Zutaten aller Rezepte: Hof → Backhaus/Brauerei/Kochstelle, Holzfäller → Zimmerei/Werkstatt,
Mine → Rennofen …), sobald es näher liegt als der Lagerplatz (Luftlinie Mitte zu Mitte, `fortress._direct_dist`);
wie beim Lager erst mit voller Ladung (oder so viel, wie gebraucht wird). Baumenü zeigt die Partner nach derselben
Regel. `neighbor_radius` gestrichen. Lücke: Luftlinie, Wege durchs Tor werden nicht eingerechnet.

**Treffer knackiger (17.12.)** (Reel „Make hits punchy“, Max: „Jup“). Gegner leuchten beim Treffer 0,08 s grell weiß
(Eigenleuchten statt nur weißer Farbe, `enemy_base.FLASH_TIME`; Leuchten wird beim Bau schon eingeschaltet, eigene
Glut der Blender-Modelle bleibt), federn 0,14 s gestaucht zurück (`SQUASH_TIME`, schwer ×1,6). **Trefferstopp
gestrichen** (Max: „fühlt sich an, als würde es ruckeln“): keiner mehr bei Treffern, Tod, Kombos; nur noch, wenn der
Held selbst ≥ 20 % Leben auf einmal verliert (80 ms, `player.take_damage`) und beim Stufenaufstieg. Kamerastoß bleibt.
**Probe:** beim Tod schwillt der Gegner ~85 ms an und blitzt weiß, dann zerfällt er wie bisher. Alles über „Wucht“.

**Stufenaufstieg mächtiger (16.12.)** (Max: „inverted Design von außen nach innen in den Helden hinein ziehen und dann
mit den Hexagons von innen nach außen mit ganz feinen weißen Linien … kurz shaken“). Beim Aufladen (jetzt 0,8 s) zieht
sich das Negativ mit hellem Rand vom Bildrand immer schneller in den Helden (`miniature.gdshader` „pull“,
`hud.invert_pull`), dann läuft die Wabenwelle als feine weiße Linien 11 m nach außen (statt gold), Kamerastoß voll (1,0).

**Wind der Nacht, Patzer, Ahnengruft (19.12.)** (Warhammer-Recherche, Max: „Starte mit 1 und 2“). 1 **Wind der Nacht:**
jede Nacht weht ein Element (Light, Shadow, Fire, Blade, Resonance) stark (+30 %), ein anderes schwach (−20 %), nur nachts
(`siege.wind`, aus `Run.world_seed` + Tag, nicht gespeichert). Ansage abends, Statuszeile „Wind +Fire −Shadow“.
2 **Patzer:** ab Wahn 50 (8 %) bzw. 75 (16 %) artet ein Angriff aus: ×1,5 Schaden, lila Blitz, „Miscast!“, draußen reißt
4,5 m neben dem Helden ein Glutriss mit 2 Kriechern auf (`spawner.spawn_miscast`), im Dorf 8 % Leben Rückschlag.
3 **Ahnengruft:** Messwerte je Lauf in `Run.stats` (Kills je Skill, Wahn erhalten/geheilt, Leben geheilt, Bewohner gerettet
(Gegner erschlagen, der einen Bewohner jagte, oder Heilen/Schild auf Bewohner = ¼), Rohstoffe vom Held, Schaden je Gegnerart,
Tode des Helden, tote Bewohner, Torbrüche, Gebaut). Am Laufende entsteht eine Totenmaske (`Run.make_mask`): Segen = guter
Wert mit dem höchsten Anteil am Bezugswert je Nacht (`Run.BOONS`), Last = schlechter (`Run.BURDENS`). Gruft im Erbe
(`crypt`, max. 10). Beim Start („New Run“) 1 Maske wählbar; sie zerfällt nach dem Lauf, außer bei Sieg. Masken verlorener
Läufe trägt ein Erzfeind (häufigste Schadensquelle, sonst Lost One): ab Nacht 3 jede Nacht, ×6 Leben, ×1,5 Schaden,
im Dunkeln sichtbar; erschlagen → Maske wieder frei. Lücken: Bezugswerte geschätzt (Balance), Gruft nur im jeweiligen
Browser/App, Masken haben noch kein Bild, Erzfeind ohne eigenes Aussehen/Namensband.

**Stufenaufstieg saftig (16.12.)** (Reel „Make level ups juicy“, Max: „Jo, könnte nice sein“). 1 Beim Tod fliegen
3–8 Glutkörner vom Gegner in die XP-Leiste (`hud.xp_embers`), die Leiste füllt sich erst, wenn sie ankommen (blitzt
gold, leises Ticken). 2 Volle Leiste lädt 0,45 s pulsierend auf. 3 Knall: Wabenwelle 7 m um den Helden
(`cast_indicator.wave`, Glut-Shader), Asche-Druckwelle am Boden (`ImpactFx.shockwave`), Funken, Trefferstopp + Kamerastoß,
Gegner im Umkreis 6 m werden zurückgeworfen. 4 Warmer Lichtblitz, „Level N“ springt groß auf. 5 Nach 0,85 s öffnet das
Menü, die Karten klappen nacheinander mit Überschwung auf (`levelup_panel._pop_in`). Läuft in echter Zeit
(`hud._level_step`), Stufen ohne Glut (Talisman-XP) feiern sofort. Dabei die großen Skillkarten (#445) wieder mit
dem englischen Stand (#446) zusammengeführt. Lücke: Speichern in den 1,3 s zwischen Aufstieg und Kartenwahl verliert die Wahl.

**Spiel auf Englisch (16.12.)** (Max: „Deutsch klingt nicht so nice … ändere es einfach direkt so, wie du denkst“).
Alle rund 1.800 Texte im Spiel stehen jetzt fest auf Englisch im Code (keine Sprachwahl, kein `tr()`), Spielname „Ashen“
(auch App-Name; APK-Datei heißt weiter `Aschen.apk`). Bewohnernamen englisch-mittelalterlich (Hanna → Edith …, Geschlecht
gleich). Neue Texte ab jetzt auf Englisch schreiben. Kommentare, FORTSCHRITT und Gespräche bleiben deutsch.
Gestrichen: Flüstern des Wahnsinns (Text am Rand + Klang `whisper`). Interne Schlüssel (`"holz"`, `"kochstelle"` …)
bleiben deutsch; `bond_kind` heißt jetzt „Sibling“/„Partner“ (alte Paare im Spielstand verlieren die Bindung).
Ausgewählte Namen: Kochstelle = Cookfire, Wirtshaus = Tavern, Köhlerei = Charcoal Pit, Rennofen = Bloomery, Kloster =
Monastery, Kampfschule = Training Yard, Festplatz = Feast Ground, Sichelhieb = Reaping Strike, Morgengrauen = Daybreak,
Wahnsinn = Madness (lucid/uneasy/marked/lost), Lichtfresser = Lighteater, Rottenführer = Pack Leader, Hauptmann = Captain.

**Skill-Zeichen (16.12.)** Max' 33 Midjourney-Bilder (je Skill links Grund, Mitte Abzweigung A, rechts B), zugeordnet
und ausgeschnitten mit `tools/ui/skill_zeichen.py` (farbig = Zeichen, Staub weg, weiße Maske 160 px) nach
`assets/ui/skills/<id>[_a|_b].png`; Quellbilder im Projektordner look/skillkarten/bilder/. Getönt nach Skillart wie in
Max' Bildern (`SkillData.ICON_TINT`: Angriff orange, Modifikator cyan, Aura gelb, Segen grün), nach gewählter Abzweigung.
Zu sehen in der Leiste (Zeichen statt Name, Stufe bei der Cast-Zeit), als Skillkarte (`ui/skill_card.gd`, Stil der
Form-Karten) in Leisten-Menü, Vorrat und beim Ziehen, und beim Stufenaufstieg. Fehlt noch:
Ultimate Morgengrauen. Glut kam in 4 Farben – orange genommen.

**Angriffs-Effekte weg (16.12., Max):** Die bunten Bilder der Angriffe sind gestrichen (Hiebbogen `slash_effect.gd`
gelöscht, Strahlen/Wellen der Formen, Sprung-Strahlen der Kette). Was bleibt: die aufglühenden Waben, die Bewegung des
Helden und die fallende Salve (Ferner Kreis/Streuregen). Glocke, Saat usw. behalten ihre eigenen Wellen.

**Waben im Boden, Hieb deckt sie auf (16.12.)** (Max: Waben „mehr ins Gelände einfügen … feiner … der Schlag deckt die
Hexagons kurz auf“; Probe look/hieb_waben/, Max: „Jo nice“). Beim Ausholen nur feine glühende Umrisse (heller mit dem
Laden). Beim Auslösen glüht jede Wabe auf, wenn der Hieb über sie fährt, und kühlt in 0,45 s ab: Fächer/Halbmond/Querriegel
von einer Seite zur anderen, sonst von der Mitte nach außen, in `cast_indicator.SWEEP` (0,16 s). Waben additiv mit Rauschen
(`shaders/hex_glow.gdshader`), Figuren verdecken sie, sie folgen der Bodenhöhe (Bachbett). `slash_effect.gd` fährt als
Bogen im selben Takt mit verblassender Spur (auch Sichel/Sense-Grundform).

**Reichweiten mit Schadensfarben (16.12.)** (Max: Muster im Kartendesign, „Nova II ein Wabenring mehr“, „Gelb, Orange,
Rot und Lila … um es zu balancen“; Vorschlag look/reichweiten/, Max: „direkt ins Spiel bauen“). Jede gewählte Form trifft
Waben in 4 Farben: Gelb 25 %, Orange 50 %, Rot 75 %, Lila 100 % vom Skill-Schaden (`SkillData.TIER_DAMAGE`). Je Form 3
Stufen, Budget je Stufe 14/26/42 Punkte (Gelb 1 … Lila 4), selbst zielende Formen −20 %, Spur/Ansturm +10–15 %.
Muster in `scripts/form_patterns.gd`, erzeugt von `tools/formen/muster.py` (dort ändern). 15 Formen: die 10 alten
(„Kreis um dich“ heißt jetzt Nova) + neu in der Kampfschule Dreizack (St. 1), Halbmond, Wellen (St. 2), Streuregen,
Ansturm (St. 3; Held stürmt vor, `player.charge`). Kampfschule: „verstärken +20 %“ ersetzt durch **Form auf Stufe II/III
heben** (II: 4 Eisen + 6 Stein, III: doppelt, ab Kampfschule Stufe 2); alte Spielstände: verstärkt = Stufe II.
Karten (`FormCard`, aus Waben gezeichnet, kein Bild) unter jedem Feld im Leisten-Menü und in der Kampfschule. Bodenanzeige
beim Ausholen in den Schadensfarben. Gestrichen: Schaden je Form (`FORMS`), `form_boost`, `chain_jumps`, `chain_falloff`.
Lücken: die **Grundform** jedes Skills wirkt wie bisher (eigene Geschosse/Zweige, Skill-Farbe, Karte einfarbig orange);
Glutsaat/Aschesturm nutzen die Farben nicht (setzen Samen bzw. den Sturm in die Waben). Lila ist auch die Wahnsinnsfarbe.

**Zweiter Stall-Arbeiter sucht morgens Tiere (16.12.)** (Max: „der zweite Stall-Arbeiter immer automatisch jeden Morgen
nach Tieren“). Bei Arbeitsbeginn zieht in jedem Stall mit 2 Arbeitern der zweite von selbst los (`fortress._morning_searches`,
Chance dann ~99 %), zurück zur Abenddämmerung wie bisher. Nicht, wenn der Stall voll ist oder dieselbe Tierart schon gesucht
wird. Der Stall arbeitet tagsüber mit einem Arbeiter. Knopf „Suchen“ bleibt für Ställe mit nur einem Arbeiter.

**Wahnsinn nur bei Treffer (16.12.)** (Max: „Skills, die etwas senken oder erhöhen, nur noch, wenn sie ein Ziel treffen …
Licht und Schatten nicht mehr so viel“; „lila Balken rechts/links weg“). `combat.perform` sammelt die Wahnsinns-Änderung
(Licht- und Dunkel-Angriffe, Andacht, Schattenpakt, Blutmond) in `ctx["mad"]`; erst der erste Treffer in `hit` löst sie
ein (einmal je Angriff, auch bei Echo). Grabgeläut-Zweig „b“ genauso. Werte kleiner: Läuterung 1,5 → 0,6, Lichtlanze/Fessellicht
0,8 → 0,3, Andacht 3 → 1 (+0,3 je Stufe), Schattenriss 0,6 → 0,25, Leerenschrei 1 → 0,4, Sense 3 → 1, Pakt 1,5 → 0,6,
Blutmond 3 → 1. Bleibt immer: Preis von Opferlicht (Laterne/Leben/Wahn) und Morgengrauen (Ulti, −10). Lücke: Glutsaat
mit Pakt/Andacht ändert den Wahnsinn nicht (Samen zünden später ohne den Angriffs-Kontext).
Der violette Bildschirmrand bei Wahnsinn (`hud._draw_madness`) ist gestrichen, Flüstern bleibt.

**Umbauen statt neu bauen (16.12.)** (Max: „Kräutergarten zum Obstgarten upgradebar und das Startlagerfeuer zum
Festplatz“). Obstgarten und Festplatz sind nicht mehr im Baumenü. **Kräutergarten → Obstgarten**: im Gebäude-Menü „Zum
Obstgarten umbauen“, Stufe und Arbeiter bleiben, kostet die Obstgarten-Baukosten × Stufe (`fortress.herb_to_orchard`,
`building.change_kind`, auch für die Stallwahl). Obst statt Heilkräuter – für Kräuter einen neuen Kräutergarten bauen.
**Lagerfeuer → Festplatz**: sobald freigeschaltet (Zimmerei + Schafstall), zeigt der Knopf am Feuer „Lagerfeuer zum
Festplatz ausbauen [E]“ (Festplatz-Baukosten, sofort). Der Festplatz steht dann fest links neben dem Feuer
(`fortress.FEST_POS`), Stufe 2/3 und Dorffest wie bisher in seinem Menü. Alte Spielstände: ein gebauter Festplatz bleibt, wo er ist.
Probebild: Festplatz Stufe 1/3 am Feuer passt ohne Überdeckung.

**Wahnsinns-Sicht (16.12.)** (Max: „je höher der Wahnsinn, desto klarer sieht man im Dunkeln … lila Linien“; dann
„Negativbild … wie in Herr der Ringe mit dem Ring“). **Lila Umrisse** (#434): `darkness.gdshader` sucht Tiefensprünge
(4 Nachbarn) an allem, was über dem Boden steht (auch Bäume, Basalt), nur im Dunkeln, ab Wahnsinn ~20 zart, ab 75 kräftig.
**Negativ** (auch am Tag): `miniature.gdshader` – Schlieren vom Helden weg + Doppelbild, das Negativ kriecht vom Rand zur
Mitte, bei 100 ganz; lila Linien bleiben lila. Probebilder im Projektordner look/wahnsinn/. Lücken: Handy-FPS ungetestet
(6 Bildabfragen ab Wahnsinn 20); nachts bei 100 ist die Dunkelheit weg (weiß); Trugbilder offen.
**Sicht** (Max: „Er sieht alles und kann alles angreifen, was in Reichweite ist“): ab `Config.madness_sight` (50) gilt
`Lights.hero_can_see` überall als gesehen – Ziele, Lebensbalken, Angriffe wie im Licht.

**Spielfeld plastischer (16.12.)** (Max: Boden, Weg und Fluss „sehr zweidimensional“; Wahl „Bach + Weg, dann 3D-Streu“).
**Bachbett** 0,8 m tief (`World.BED_DEPTH`): Höhenkarte `World._make_height` (0,5 m je Bildpunkt, bisher nur der Bach),
`look_ground.gdshader` senkt den Boden ab und rechnet das Licht aus der Neigung, Böschung aus nasser Erde; Bodenkacheln
dafür im 0,5-m-Raster (`MeshMerge.tiled_plane` sub); Ufersteine (MultiMesh je 16 m). Figuren (Held, Bewohner, Gegner)
**waten** im Bach (`Figur._wade`, `World.height_at`). **Wege ausgetreten**: Kante neigt sich zur Mitte, dunkler Saum innen,
kleiner Wall außen (`paths.gdshader` sink); Rauschen dort aus der Rausch-Textur statt sin() (Flacker-Gefahr am Handy).
Verworfen: Boden-Buckel nur aus Licht (wirkt fleckig). Lücken: Pfeile/Beute im Bachbett schweben etwas; Handy-FPS ungetestet.
3D-Streu (Steine, Büschel, Äste, Knochen) getestet – im dunklen Look kaum sichtbar, Max: weglassen.

**Weiche Lichtränder (16.12.)** (Max: „Kupferstreifen brauchen einen ganz langen Fade-out, genau wie jedes Licht und der
Sichtkreis“; Vorschlag look/licht_weich/vorschlag.jpg, Max: „Ja, so bauen“). Jedes Licht (Feuer, Fackel, Laterne, Fenster,
Heldenlaterne) und der Sichtkreis am Tag werden ab dem Kern weich dunkler bis 1,45 × Radius (vorher 0,65 … 1,06; #426: ¼ … 1,25, Max: „noch mehr“,
`falloff` in `light_map.gdshader`). Kupferstich-Striche nur noch am Lichtrand, laufen nach außen dünn aus. Regler
`Config.light_fade` „Lichtränder weich“ (0 = wie bis #423, bis 1,5 noch länger). Kostet keine FPS. Lücken: Sicht-Regeln unverändert (Gegner
tauchen am echten Radius auf, dort ist es schon fast dunkel); Lichtkreise wirken etwas kleiner; am Tag Striche im Sichtkreis.

**Bauen erst mit dem Rohstoff-Gebäude (16.12.)** (Max: „alle Gebäude, die Bretter brauchen, erst mit Zimmerei … das
gleiche für jeden Rohstoff“). `fortress._cost_needs`: für jede Ware der Baukosten muss ihr Hersteller stehen (Bretter →
Zimmerei, Stein → Steinbruch, Stoff → Schafstall, Eisen → Rennofen), automatisch aus `kind_cost`/`kind_outputs`. Ausnahme
Holz. Neu dadurch: Steinbruch vor allen Stein-Gebäuden, Zimmerei vor Kloster/Festplatz. Ausbau-Kosten nicht betroffen.

**Hast abgeschwächt (16.12.)** (Max: „viel zu stark … dmg-reduktion von 50%“): ein Angriff mit Hast macht nur noch halben
Schaden (`Config.haste_damage` 0,5, `combat.gd`), sofortiges Auslösen bleibt. Segen mit Hast unverändert.

**Arbeiter räumen ab (16.12.)** (Max: nichts soll lange herumliegen, aber auch nicht für jedes Stück gelaufen werden).
Arbeiter tragen ihre Ware wie bisher los, sobald eine volle Ladung bereitliegt (Karren: mehr) oder das Gebäude voll ist
bzw. stillsteht; neu: in den letzten `Config.carry_tidy_seconds` (25 s) der Arbeitszeit auch halbe Ladungen, damit über
Nacht nichts liegt. Gebäude-Menü: „Liegt bereit“ statt „Wartet aufs Abholen“, Abholen-Knopf für den Held bleibt.

**Namen, Waren-Symbole, Vorratslager (16.12.)** (Max). Gebäudenamen stehen wieder gerade (zur Kamera), aber mitten auf
der vorderen Dachfläche (`building._roof_spot`). **Waren-Symbole** je Ware (`assets/ui/waren/<id>.svg`, game-icons.net,
CC BY 3.0 – Hinweis in `LIZENZ.txt`, eingefärbt nach `Goods`-Farbe): vor jedem Gebäude zeigen Symbol + Anzahl, was
zum Abholen bereitliegt (`building._show_wares`, höchstens 3, Zahl orange = voll; die Textzeile „zum Abholen“ ist weg).
**Vorratslager-Menü:** „Trage abladen“ und „Holen“ (Knopf je Ware mit Symbol, `fortress.take_out`; Holz ohne Feuerreserve).
An Baustellen legt „Material abladen“ jetzt jede Ware aus der Trage ab, die der Bau braucht (z. B. Bretter, `player._site_loads`).

**Gebäude unverwechselbar (16.12.)** (Max: „Gebäude sehen alle zu gleich aus“, Skizzen look/gebaeude_unique/).
**Erkennungszeichen** je Gebäudebild (`leuchtstellen.gd` MARKS, gebaut in `LookProp._add_marks`), laufen immer (nur das
Fensterlicht hängt an Arbeitern): Sammlerhütte türkis leuchtende Pilze in Körben/Beeten (wie die Nahrungsstellen),
Bäckerei glühender Ofen + Rauch, Brauerei dampfender Kessel, Köhlerei Qualm + Glut, Rennofen Glut + Funken, Gerberei
gelbgrüner Dunst, Heilerstube grüner Kräuterschein, Kräutergarten grüne Pollen, Schmiede (Werkstatt St. 2/3) Funken +
Rauch. Leuchtendes wird nach der Dunkelheit gezeichnet (nachts sichtbar), Rauch davor (nachts abgedunkelt).
**Ein Stall für alle Tiere:** Im Baumenü nur noch „Stall“ (`stall`, 7 Holz + 2 Stein, `Config.cost_stall`, gilt für alle
Ställe und Stufen; ersetzt die vier Einzelkosten). Fertig gebaut: im Gebäude-Menü Hühner/Schweine/Schafe/Rinder wählen
(`fortress.choose_stall`, gilt für immer), dann wird er zum jeweiligen Stall. Stufe 1 = Rinderstall-Bild für alle,
Stufe 2/3 = Bilder der Tierart. Fläche reicht für jede Art (Vereinigung der Stufe-3-Bilder). Alte Spielstände unverändert.
Lücken: Stall braucht jetzt Stein (Steinbruch) – auch für Hühner; Kochstelle ohne Zeichen (Rauch verschwand unterm Dach).

**Wiederspielwert Teil 3 (16.12.): Lagen.** Im Startfenster unter „Wo schlagt ihr das Lager auf?“ (`Run.LAGEN`):
**Am Bach** (offen, Fische 30 % schneller), **Steinhang** (50 Asche: viele Felsen, +15 Stein, Steinbruch/Mine schneller,
wenig Wald), **Toter Wald** (50 Asche: dichter Wald, +25 Holz, Setzlinge schneller, kaum Felsen). Dazu jeder Lauf ein
eigener Zufall für Wald und Felsen draußen (`Run.world_seed`, `world._make_obstacles`/`_new_forest`; 0 = alter fester
Wald, alte Stände). Weil die Welt beim Szenenstart entsteht, lädt „Durch das Tor“ bzw. „Weiterspielen“ (andere Lage)
die Szene einmal neu (`Run.pending` "start"/"load"). Mauer, Tor, Dorf, Bach und Zonen bleiben gleich.
**Wiederspielwert fertig** (Teile 1–3). Lücken: Balance (20 Nächte, Herkünfte, Flüche, Lagen) nicht durchgespielt.

**Wiederspielwert Teil 2 (16.12.): Herkunft, Glut-Grad, Startfenster „Neuer Lauf“.** Jeder neue Lauf beginnt im
Startfenster (`ui/continue_panel.gd`, auch nach Sieg/Niederlage): Erbe-Stand, **Herkunft** (3 zufällige der offenen,
`scripts/run.gd` `Run.ORIGINS`): offen Bauern, Köhlersippe, Stadtflüchtlinge; mit Erbe-Asche freischalten Bergleute 60,
Mönche 80, Söldner 100 (gespeichert in `aschen_erbe.json` "open"). Herkunft ändert Vorhut-Waren, Faktor auf Waren,
Leute/Tiere im Hauptzug, sofort baubare Gebäude, Stimmung, Held-Leben, Config-Werte. **Glut-Grad 0–5**: so viele Flüche
aus 6 (`Run.CURSES`: Kalter Winter, Blutmond, Krähenplage, Mageres Land, Hungrige Mäuler, Wahnsinnige Nächte, im
Fenster schon zu sehen), je Grad +20 % Erbe (`Config.glut_bonus`). Flüche = Faktoren auf Config, im Spielstand ("run")
und nach dem Laden neu angewandt. Lücke: Stärke von Herkünften/Flüchen geschätzt, nicht durchgespielt.

**App-Update beim Start (16.12.)** (Max: „Ja“ zu Weg 1). Die Android-App fragt einmal beim Start bei GitHub (Release
„android“, Text „Build #N“), ob es eine neuere APK gibt (`debug_overlay._check_update`, nur Android, keine weiteren Abfragen).
Wenn ja: Knopf „Update #N laden“ oben → öffnet den Download im Browser, dann „Öffnen“ und „Installieren“ tippen. Gleicher
Schlüssel → Spielstand bleibt. APK hat jetzt die Internet-Berechtigung (`export_presets.cfg`). Lücke: direkt in der App
installieren ginge nur mit Android-Plugin/Gradle-Build – bewusst nicht.

**Wiederspielwert Teil 1 (16.12., Schritt 6)** (Max: „Jap“ zum Entwurf https://claude.ai/artifact/DXWGu6VuocNuGsrXDRFrS6 –
20 Nächte, Herkunft aus 3 wählen, Glut-Grad beim Start, Erbe = mehr Auswahl statt Stärke, Asche als Dünger).
**Ein Lauf = 20 Nächte** (`nights_to_win` 50 → 20, ~100 min): Bosse Nacht 7 und 14 (`boss_night_every` 7), Avatar Nacht 20,
`siege_growth` 2 → 3, Trupps Tag 3/6 (vorher 4/8). Alte Spielstände spielen ihre 50 Nächte zu Ende (`siege.goal` im Stand).
**Aschefänger** (Idee Max, `ashcatcher`, Gruppe „Asche“ im Baumenü, frei ab Holzfäller, 15 Holz, einfache Form: Pfosten,
schräge Lederbahnen, Urne): 1 Asche je 45 s Arbeit. Neue Ware **Asche**. **Farm „Mit Asche düngen“** (Knopf im Farm-Menü,
`b.fertilize`): je Ernte 1 Asche aus dem Lager → +1 Getreide je Rasterfeld. **Ascheregen** (heißt nicht Aschesturm, den
Namen hat schon ein Skill): an Belagerungs-Tagen ab Tag 3 mit 25 % (nicht Boss-Nächte/letzte Nacht) morgens angesagt,
den ganzen Tag 2,5× so viele Flocken, Fänger 3×, nachts +30 % Angreifer (`siege.rain_day`, gespeichert). **Asche-Erbe**
(`user://aschen_erbe.json`, wird nie gelöscht): am Laufende (auch Niederlage) 5 je überstandene Nacht + 50 Sieg + Asche im
Lager; steht auf dem Ende-Bildschirm und beim Start. Werte im Werte-Menü (Belagerung). Ausgeben geht noch nicht (Teil 2).
Lücken: Erbe nur im Browser (App getrennt, Website-Daten löschen = weg); Balance nicht durchgespielt; Fänger ohne Midjourney-Bild.
**Nächste Teile:** 2 Herkünfte (3 aus 6) + Glut-Grad/Flüche + Startbildschirm „Erbe“ (Freischaltungen), 3 Lagen (Zufall auf der Karte).

**Neue Gegner: echte Figuren (16.12., Schritt 5)** (Max: „Ja, versuch es mal“; Steinkoloss „hat nicht schlecht“ → bleibt).
Kriecher, Schildträger, Schleuderer, Brecher und Bosse sind jetzt Figuren mit Skelett (dieselbe Quaternius-Puppe wie
Held/Bewohner, `Figur.enemy`): Gewand (nackte Puppe, Waldläufer, Bauer/Bäuerin), **Körperform je Art** (`Figur.Shape`,
Knochen → Skalierung nach der Animation: Kriecher lange dünne Arme, Brecher massig mit kleinem Kopf, Hauptmann breite
Schultern), **Glutrisse** (`shaders/glut.gdshader`, zweiter Durchgang, Rauschen im Modellraum; Stärke = Gefahr: Wiedergänger
0,3 … Boss 2,6), Augen folgen dem Kopf. Animationen aus UAL 1/2 (`gegner1.glb`, `gegner2.glb`: Zombie-Gang/-Kratzen,
geduckt, Schild, Tragen, Sterben, Aufstehen), ein gemeinsamer Satz für alle, laufen nur, solange man den Gegner sieht;
Angriffe per `EnemyBase.pose()`. **Leistung:** `lod_bias` 0,05 → Godots ausgedünnte Fassung (~6.000 statt ~25.000 Dreiecke je
Figur). **Wiedergänger** (`wiedergaenger.gd`, kämpft wie ein Verlorener, `hp_restless` 50): Tote, die bis zur nächsten Nacht
nicht bestattet sind (`fortress.restless`, Totengräber/`bury_next` verhindert es), stehen nachts vor der Mauer mit Namen
und Kleidung auf; erschlagen „findet Ruhe“ (tröstet wie eine Trauerfeier). Unverändert: Steinkoloss, Lichtfresser, Krähen.
Lücken: Köpfe kahl (wie Bewohner), Schild/Ramme/Klinge einfache Formen, nur in Testbildern geprüft (nicht am Handy).

**Diagonales Flackern (15.12.)** (Max: „Bild flackert leicht, diagonal“, Schalter-Test: „Düstere Farben“). Ursache: die
Filmkörnung in `miniature.gdshader` nahm Zufall aus `sin()` großer Zahlen – Handy-Chips rechnen das ungenau, die Körnung
wurde entlang schräger Linien (~22°) gleich und flackerte als Streifen. Jetzt Zufall ohne `sin()`. Nebenbei: Kacheln von
Boden/Wegen liegen auf gemeinsamem Raster (`MeshMerge.tiled_plane`, keine Haarrisse). **Werte-Menü wieder immer da** (Max, 15.12.: „dann braucht man das Debug-Ding nicht“), auch in der App.

**Waren selbst ins Lager + Karren je Gebäude (15.12.)** (Max: „jedes Gebäude soll die Waren selbst ins Lager bringen
… und kann sich einen Karren anschaffen“). Ware eines Gebäudes tragen nur noch seine eigenen Arbeiter (bzw. wer zuletzt
dort gearbeitet hat, wenn es ruht) – keine fremden Helfer mehr (`fortress._resting_carrier`). Im Gebäude-Menü jedes
Gebäudes mit Arbeitern: **„Karren anschaffen“** (`Config.cart_wood` 5 Holz + `cart_iron` 1 Eisen) → seine Arbeiter tragen `cart_factor` 2×
so viel (`carry_load(b)`, auch Zutaten holen und Hütten-Arbeiter draußen), man sieht sie mit Handkarren (`resident._build_cart`).
Im Spielstand (`cart`). Technik **Handkarren** der Werkstatt dafür gestrichen (Max), Schubkarre bleibt. Lücke: hat ein Gebäude nie Arbeiter
gehabt, bleibt seine Ware liegen (oder der Held holt sie per „Abholen“).

**Ausmisten (15.12., Schritt 4)** (Max: „Lass 5. und 6. noch drin … der Rest kann weg“). Gestrichen: **alte
Gebäudearten** Wirtshaus (macht die Kochstelle ab Stufe 2), Trümmerhof, Pilzkeller, Hausgarten-Gebäude; **Probe-Szene
`?look`** mit 10 Bildern; **Leistungstest** im Werte-Menü; **Runen am Boden** (nur alte Spielstände); unbenutzte Werte;
**Karrenschuppen** samt Karrenfahrern und **Lagerplätzen draußen** (Knopf „Abladen“, Taste G, auch an Feuerstellen);
**kleine Fackel** (draußen bleiben Laterne, Fackelpfähle, Feuerstellen). Werte-Menü kurz nur mit `?debug` (am selben Abend wieder freigeschaltet, siehe oben).
Alte Spielstände: gestrichene Gebäude fallen beim Laden weg (`save_game.GONE_KINDS`). Zustände 6/7 der Bewohner heißen
`_GONE1/_GONE2` (Nummern bleiben, weil Stellen mit Zahlen vergleichen). **Bleiben** (Max): Fokus-Netz im Bewohner-Menü,
Runen und Talismane – will Max später überarbeiten. Ebenfalls behalten: 4 Ställe, Friedhof, Fischerhütte.
Lücke: nur Ladetest + Spielstart headless geprüft, nicht mit einem großen Dorf durchgespielt.

**Platzhalter: Bäume und Bach (15.12., Schritt 3)** (Max wählte „Bäume später übermalen“: beides rein, dazu Baum-Vorlagen
für Midjourney). **Bäume** (`scripts/tree_mesh.gd`, `forest.gd`): knorrige tote Bäume statt Spießen – Stamm mit
Wurzelanlauf, gebogene Äste in zwei Stufen, Farbe über Eckpunkte (unten verkohlt, oben aschgrau), 4 Varianten
(Baum i → Variante i % 4) je ein MultiMesh + eins für Stümpfe; ~600 Dreiecke je Baum, Höhe = Kartenwert × 1,2.
Fällen/Stumpf/Setzling wie bisher. **Bach** (`shaders/water.gdshader`, `world._make_water`/`_stream_band`): Band in
16-m-Stücken (Licht im Browser-Renderer je Stück), dunkles fließendes Wasser, Saum, nasser Schlammrand ausgefranst;
drinnen im Bild leicht geschlängelt (Spielregeln bleiben gerade bei x 41). Achtung: Band-Reihenfolge muss nach oben
zeigen (sonst Rückseite → Normale nach unten → kein Licht). **Noch Kisten ohne Bild:** Friedhof (grüner Klotzbaum),
Karrenschuppen, Fischerhütte – Vorlagen liegen in look/vorlagen_stufen/, Max kann übermalen (oder Ausmisten, Schritt 4).
Kontaktschatten: schon da (look_plate seit 43. Chat), nichts Neues gebaut. Bilder: Projektordner look/platzhalter/.

**Aschewelt + Kupferstich (15.12.)** (Max wählte beides aus der Stil-Probe, Bilder im Projektordner look/stil_probe/).
**Aschewelt** (`miniature.gdshader` `ash_world`, `Config.look_ashworld` 1): matte Farben (Erde, Holz, Stein) werden
aschgrau, nur kräftige Farben bleiben (Glut, Feuerschein, Blut, Magie). **Kupferstich** (`darkness.gdshader` `engrave`,
`Config.look_engrave` 1): im Übergang zwischen Licht und Finsternis Striche im Bild (gleich dicht bei jeder Auflösung,
vom Rauch verbogen, Strichdruck schwankt), ab Halbdunkel gekreuzt; ganz dunkel bleibt schwarz. Beide mit Regler im
Werte-Menü. Lücke: Striche gehen auf dem Foto-Boden teils unter, am Handy noch nicht angesehen.

**61. Chat (15.12.): Gebäudenamen liegen auf dem Dach** (Max: Namen und Infos ans Gebäude, kleiner, „als läge die
Schrift auf dem Dach“). Bei gemalten Modellen liegt der Name flach auf der vorderen Dachfläche (`building._roof_spot`:
größte zur Kamera geneigte Fläche im oberen Teil des Modells, einmal je Modell gerechnet), läuft auf dem Bildschirm
immer nach rechts und füllt höchstens ~70 % der Dachbreite (`pixel_size` ≤ 0,011). Infos darunter, kleiner, ebenfalls
auf dem Dach. Gebäude ohne gemaltes Modell (Wirtshaus, Schmiede, Felder) und Baustellen: wie bisher schwebend, aber
kleiner (24/17 statt 32/21). Bilder: Projektordner look/namen_dach/.

**FPS-Umbau (15.12.)** (Max: „Beides nacheinander“ – erst FPS, dann Stil-Probe). Aussehen bleibt gleich (Vergleichsbilder
Tag/Nacht/Tor im Container geprüft, Helligkeit auf 0,1 gleich). **Lichtkarte**: Lichtkreise, Schatten der Bäume/Häuser
und Ranken rechnet `shaders/light_map.gdshader` nicht mehr je Bildpunkt (bis 48 Lichter × 16 Schattenwerfer), sondern
einmal je Punkt einer kleinen Bodenkarte rund ums Bild (`darkness.gd` `_place_map`, SubViewport, `Config.light_map_m`
0,15 m je Punkt, nach hinten 12 m Rand für hohe Wände); `darkness.gdshader` liest nur noch einen Wert. **Bildschirm-Effekt**
(`miniature.gdshader`): Unschärfe mit 9 statt 17 Proben; ohne Miniatur eine Fassung ohne Mipmaps (`#define SHARP`).
**Boden und Wege in 16-m-Kacheln** (`MeshMerge.tiled_plane`): jedes echte Licht zeichnet im Browser-Renderer alles, was
es berührt, noch einmal – vorher den ganzen Kartenboden je Licht, jetzt nur die Kacheln drumherum. **Auflösung automatisch**
(`Config.render_auto`, `main._process`): unter 40 FPS (2 s) eine Stufe gröber bis 60 %, über 55 FPS (4 s) zurück.
Werte-Menü: „Auflösung automatisch“, „Lichtkarte m je Punkt“. Lücke: echte FPS am Handy nicht gemessen (Container nur Software-Grafik).

**Fenster nachts (15.12.)** (Max: Leuchten nicht in der Perspektive der gemalten Fenster, an allen Gebäuden, leicht
flackern): Fenster in `leuchtstellen.gd` jetzt als Parallelogramm schräg wie die Wand (Ecken oben links, oben rechts,
unten links), rundes Kirchenfenster als "r". Alle Gebäudebilder neu vermessen, neu dazu: Köhlerei 2/3, Rinderstall 1/2,
Sammler 2 (Seitenfenster), Wohnhaus 5 (beide neu gesetzt), Kirche-Rosette. Shader `look_prop` (spot_c + umgekehrte
Kantenmatrix) und Lichtkreis (`darkness.gd`) flackern ganz leicht, jede Stelle für sich. Stallluken, Hühnerställe,
Mine, Steinbruch, Zimmerei, Werkstatt haben keine Fenster.

**60. Chat (15.12.): Dorf übersichtlicher** (Max wählte „A + C + D, B nur als Anzeige“; Testbilder im Projektordner
look/dorf_ordnung/). **Feste Dorfstraßen** (`fortress.STREETS`): Tor–Feuer–Querstraße (z 26, vor dem Hain), dazu an
beiden Seiten des Hains (x ±32) nach Süden. 4 m breit, immer Kies (`paths.street`, verblassen nicht, +10 % Tempo), darauf
wird nicht gebaut (`Config.street_clear` 3 m, ersetzt die alte Torgasse). Alte Spielstände: Gebäude auf der Straße
bleiben, die Straße ist dort unterbrochen. **Wege erdig** (`paths.gdshader`): weicher Rand, dunklere Kante, grüne/blaue
Flecken der Bilder zum Erdton gezogen. **Weniger Schrift**: Gebäudenamen nur nah am Helden (`Config.label_near` 9 m),
beim Bauen, über Baustellen und unter der Maus (`fortress._label_step`, `building.show_name`). **Viertel** (nur Anzeige,
`fortress.DISTRICTS`): beim Setzen leuchtet das passende Viertel (Wohnen West, Handwerk Ost, Höfe Süd, Kloster Südwest),
außerhalb steht ein Tipp. Lücken: Wirtshaus und Schmiede haben noch kein gemaltes Bild (braune Kisten); Wohnhäuser
bräuchten für Abgrenzung eigene Dächer (Midjourney, später).

**60. Chat (15.12.): Schlachten repariert.** Im Stall-Menü stand „Halten bis“ auf „alle“, und von dort war der
Minus-Knopf gesperrt (Plus tat nichts) – man konnte also nie einstellen, dass der Stall schlachtet. Jetzt: Minus zählt
von der Stallgröße herunter, unterste Stufe = Zuchtbestand (`Config.butcher_keep`, Rinder ×2), Plus bis zurück auf „alle“.
Der Stall schlachtet weiter selbst (alle `butcher_seconds` Arbeit eins, nur mit Arbeiter am Stall); der Knopf „… schlachten“
geht sofort.

**60. Chat, Teil 2 (15.12.): Düster-Look** (Max: „Ja, bitte“ zu Stufe 2). Farbabstufung im Bildschirm-Effekt
(`shaders/miniature.gdshader`, läuft jetzt auch ohne Miniatur): **Farbe nur im Licht** – dunkle Stellen entsättigt und
kalt (blaugrau), helle warm und kräftig, S-Kurve für tieferes Schwarz, Vignette in den Ecken, feine Filmkörnung.
Werte-Menü: „Düstere Farben“ (`Config.look_grade` 1, 0 = wie vorher, bis 1,5) und „Filmkörnung“ (`look_grain`).
Unscharfe Ascheflocken halb so groß (`ash.gdshader` grow 2,6 → 1,3). Start- und Hinweistexte höher (17 % statt 30 %
Bildhöhe) und kleiner, der Held bleibt frei. Vergleichsbild: Projektordner look/duester/vorher_nachher.jpg.
Bewusst nicht: Bodennebel (hatte Max im 20. Chat wieder entfernt). Lücke: nur in Software-Grafik geprüft.

**60. Chat (15.12.): Wucht** (Max wählte Stufe 1 aus dem Plan „Aschen auf das nächste Level“,
https://claude.ai/artifact/UCLTZsGeoN9QS7b1tp22ha; danach folgt Stufe 2 Düster-Look). **Kamerastoß** und **Trefferstopp**
(`camera_rig.impact(trauma, stop)`, Gruppe „camera“, Spiel läuft kurz mit `Engine.time_scale` 0,05, mind. 90 ms Abstand):
schwere Treffer (≥ 25 % Leben) 45 ms, Tod 50 ms (Boss 120 ms), Kombo-Rufe 70 ms; Held getroffen nur Stoß. Treffer des
Helden: **Glutfunken** (`scripts/impact_fx.gd`), kleiner Rückstoß (nicht beim Boss), schwer = Aufprall-Klang. **Tod**:
Gegner glüht auf, wird aschgrau und blendet in 0,7 s aus (`DISSOLVE_TIME`), sinkt ein, Ascheflocken steigen auf, dumpfer
Schlag unter dem Asche-Klang (statt Schrumpfen). Schadenszahlen: normal kleiner (34), schwere groß und orange mit
Aufsprung; Kombo-Texte kleiner. **Roter Rand** weich in Bändern, unter 30 % Leben pocht er wie ein Herzschlag. Schalter
„Wucht“ im Werte-Menü (`Config.impact`, 0 = aus, 2 = doppelt). Lücke: Stärke nur in Software-Grafik geprüft – am Handy testen.

**59. Chat, Teil 2 (15.12.): Ideen aus Age of Empires 2** (Max: „setz alles um, außer das mit dem Turm“).
**Techniken** (`fortress.TECHS`, einmal kaufen, im Gebäude-Menü unter „Techniken“, gespeichert `techs`): Doppelaxt
(Holzfäller, fällen 25 % schneller), Schwerer Pflug (Farm St. 2, +1 Getreide je Rasterfeld), Steinmetzkunst (Steinbruch
St. 2, 30 % schneller), Schubkarre/Handkarren (Werkstatt St. 1/2: tragen ×1,5/×2, gehen +10/20 %, `carry_load`,
`walk_factor`), Befiederte Pfeile (Schmiede, +25 % Schussweite in `shot_range`), Mauerwerk (Wachstube, Tor +30 % Leben),
Brandpfeile (Wachstube St. 2: Schützen auf dem Steg über dem Tor setzen in Brand, `resident.hit` mit ctx „burn“),
Markt (Vorratslager: Händler alle 2 Tage, 4 Angebote, Kurs 1,25). **Sturmglocke**: Knopf oben in der Mitte während
einer Belagerung; alle gehen heim wie zur Nachtruhe (`resident._ph`), jedes Haus schießt so oft, wie Bewohner darin
sind (`fortress._bell_step`); Entwarnung per Knopf oder morgens. **Kirche heißt jetzt Kloster**, dazu **Reliquien**
(`fortress/relics.gd`): 5 leuchtende Stellen draußen, der Held hebt sie auf, im Dorf kommen sie ins Kloster; je Reliquie
jeden Morgen Wahnsinn −3 und Stimmung +1 für alle. Lücke: Werte nicht durchgespielt, Haus-Schüsse nur im Code geprüft.

**59. Chat (15.12.): Händler und Kampfschule** (Max: „mach beides“; **kein Gold** – Max wählte Ware gegen Ware).
**Händler** (`fortress/trader.gd`): kommt ab Tag `Config.trader_first_day` 3 alle `trader_every` 3 Tage morgens mit Karren
neben den Lagerplatz, geht zum Feierabend, nicht bei laufender Belagerung. 3 Angebote: nimmt, wovon (nach Wert `VALUE`)
am meisten im Lager liegt, bringt Knappes; Kurs `trader_markup` 1,5, je Angebot 3×; mit 35 % ein Tier für einen Stall mit
freiem Platz. Tauschen oben im Lager-Menü, Ware sofort im Lager; im Spielstand (`trader`).
**Kampfschule** (`school`, nach der Wachstube, kein Arbeiter, Bild vorerst = Wachstube): kauft neue Reichweiten-Formen
(`SkillData.FORMS` mit 4. Zahl = nötige Stufe): Stufe 1 Stern (6 Strahlen à 2 Waben, 75 %), Außenring (nur 2. Ring, 85 %),
Stufe 2 Querriegel (5 Waben quer, stößt zurück, 70 %), Spur (Waben der letzten 3 s Weg, 60 %), Stufe 3 Sprungkette
(3 Treffer, je Sprung ×0,8, 65 %), Wandernder Kreis (rollt 3 Waben vor, 55 %). Gekauft = für alle Angriffe wählbar
(`SkillData.forms_for`, `skill_bar.bought_forms`). Formen verstärken: +20 % Schaden auch in der Grundform
(`skill_bar.boosted_forms`). Kosten `Config.school_form_cost` 3 Eisen + 6 Bretter, `school_boost_cost` 4 Eisen + 6 Stein.
Lücken: Werte nicht durchgespielt; Kampfschule braucht noch ein eigenes Midjourney-Bild. Enthält das Abholen per Trage
(duxe1y, Build #392). **Tiersuche ohne feste Zeit**: zurück zur Abenddämmerung, je früher losgeschickt, desto eher Tiere.

**58. Chat (15.12.): Baumstümpfe blockieren nicht mehr.** Jeder Baum hatte einen festen Kollisions-Zylinder, der nie
verschwand – auch nach dem Fällen und Ausrupfen lief man gegen Unsichtbares. Jetzt halten nur stehende Bäume auf
(`forest._shapes`, in `_set_visual`); Stümpfe, Setzlinge und leere Plätze sind begehbar. Tiersuche im Test geprüft:
geht los, kommt zurück, bringt Tiere (Knopf im Stall-Menü „öffnen“).

**57. Chat, Teil 2 (14.12.): Gebäude-Menü vor Ort** (Max: „Jo passt“ zum Entwurf, Bild im Projektordner
look/gebaeude_menue/entwurf.jpg). Vor einem Gebäude heißt der Knopf jetzt „… öffnen“ (Taste E, `build_button.gd`) statt
„verbessern“ – auch an Gebäuden auf höchster Stufe. Das Menü (`scripts/ui/building_panel.gd`) schiebt sich von unten
hoch, die Kamera rückt das Gebäude in den freien Streifen oben, das Spiel pausiert. Inhalt: Zustand, Beschreibung,
Arbeiter (alle Plätze mit Rolle und Name, gesperrte „ab Stufe N“, − / +), **Grenze** (neu: `building.limits`,
`limit_good()`; „Holz bis 80“ – ist so viel im Lager, ruht das Gebäude, wieder los unter 90 %), unten Verbessern
(Kosten, neue Rolle oder mehr Plätze) und Schließen. Je Art: Werkstatt/Schmiede: Aufträge für Wachen (aus „Ausrüstung“
umgezogen), „Pfeile bis / Werkzeug bis“ (`target_of`, Grundwert wie bisher), Werkzeug-Stufen (aus „Bewohner“ umgezogen);
Ställe: Tiere, **Junge an/aus** (`breed`), **Halten bis** (`keep`, `keep_room()`; darüber schlachtet der Stall),
Schlachten und Tiere suchen (aus „Lager“ umgezogen, dort nur noch die Übersicht); Festplatz: Dorffest (aus „Lager“);
Wohnhäuser: wer dort wohnt; Friedhof: Gräber. Max entschied: umziehen statt doppelt. Held-Ausrüstung bleibt im
Menü „Ausrüstung“, das Tor behält seinen eigenen Knopf. Grenzen, Junge, Halten bis stehen im Spielstand.
Lücke: Tiere ohne Stall kann man nicht mehr schlachten (nur im Stall-Menü).
Teil 3 (15.12., Max): Zeile „Wartet aufs Abholen: …“ mit Knopf **„Abholen“** – der Held packt die Ware in seine
Trage (so viel passt, `Config.carry_capacity` 6, Pfeile im Bündel zu 10) und lädt sie am Feuer ins Lager ab
(`fortress.pick_up_from`, `player.goods` für alles außer Holz/Stein, im Spielstand; Trage-Anzeige zeigt die Waren).

**57. Chat (14.12.): Tiere suchen lassen** (Max: „Tiere bekommt man kaum“). Bisher kamen Tiere nur mit den Trupps
(Tag 4: 2 Ochsen, 6 Hühner; Tag 8: 1 Kuh, 2 Schweine) und vom Hirten (4 Schafe), sonst nur Zucht. Neu im Lager-Menü
unter „Tiere“: je gebautem Stall Knopf **„Suchen“** (nur zur Arbeitszeit, je Stallart eine Suche). Ein Arbeiter des
Stalls (sonst ein Bewohner ohne Arbeit) geht durchs Tor, kommt zur Abenddämmerung zurück (59. Chat, Max) und bringt mit: Hühner 2–3, Schweine 1–2, Schafe 2, Rinder 1 (Kuh, wenn keine da ist).
Erfolgschance = übrige Arbeitszeit beim Losschicken (`fortress.search_chance`, mind. `animal_search_min` 10 %). Code: `fortress.send_search/_search_back`, Eintrag in `away` mit Stallart.
Schlachten im Lager-Menü lässt das letzte Zuchtpaar stehen (Kuh + Ochse, sonst 2 Tiere; `can_slaughter`).
**56. Chat, Teil 3 (14.12.): Rollen am Gebäude** (Max: „Alle Rollen direkt machen“, Plan-Doc
https://claude.ai/artifact/LLb4D6E1gLyhirFpgTdJWX). Platz 1–2 machen die Hauptarbeit (Ställe: nur Platz 1), ab Platz 3
Helfer mit eigener Wirkung, Bewegung und Stelle draußen (`building.ROLES`, `helper()`, `_role`, `work_anim`). Fehlt einer
der Ersten (Pause, Nachtschicht), rückt der Nächste in die Hauptarbeit nach. Wirkungen: speed (Küchenhilfe, Schlepper,
Blasebalg, Zuschläger, Netzflicker, Melker/Eiersammler/Scherer/Futterknecht), yield (Spalter, Sortierer, Drescher,
Mälzer, Zuschneider, Steinmetz, Gehilfe, Baumpfleger, Trockner), save Holz (Heizer, Meilerwächter), regrow (Pflanzer:
pflanzt schon ab Stufe 2, Setzlinge 2× schneller; Pilzpfleger), grow (Knecht), mill (Müller), mood (Schankwirt +3),
learn (Lehrling), slaughter (Schlachter +1 Fleisch/Haut). Ställe haben jetzt so viele Plätze wie ihre Stufe.
Holzfäller-/Sammler-Helfer gehen nicht hinaus. Rollen im Bewohner-Menü (Gebäudezeile und „Försterei · Pflanzer“),
neue Rolle steht im Verbessern-Knopf („Neu: …“). Werte noch nicht im Spiel durchgespielt.
**56. Chat, Teil 2 (14.12.)** (Max): **Sichtkegel gestrichen** – rundum sieht man gleich weit, wie bei Diablo
(Blickfeld-Werte `hero_view_*`, `hero_lamp_*`, `hero_behind_dark`, `player.view_dir`, `Lights.in_hero_view` und die
Blickfeld-Teile in den Shadern Dunkelheit/Asche/Funken ganz entfernt). **Nachts eine Laterne an jedem Gebäude** drinnen
(Pfahl mit Glas an der vorderen rechten Modell-Ecke, leuchtet die ganze Nacht, `day_night._night_lamp`).
**Verbessern-Knopf** erscheint auch, wenn man in einer Wabe des Baufelds steht und zum Gebäude schaut (egal von welcher
Seite, `build_button._near`); vorn zählt jetzt die feste Stelle `work_spot_front` – bei der Farm wanderte `work_spot`
mit dem bearbeiteten Feld, daher das Flackern. Rohstoff-Leiste beginnt tiefer und lässt rechts Platz für
Klänge/Werte/Speichern (am Handy lagen die Knöpfe darüber).
**56. Chat (14.12.): Reichweiten-Formen für Angriffe** (Max: „Jo passt“ zum Entwurf). Die Form sagt, *wo* ein Angriff
trifft, der Skill, *was* passiert. 4 Formen (`SkillData.FORMS`): Linie (100 %), Fächer (2 Ringe, 120°, 80 %), Kreis um
dich (Held + 6 Nachbarwaben, 70 %), ferner Kreis (7 Waben um den Gegner mit den meisten Nachbarn in
`Config.form_far_range` 10 m, 60 %, Salve fällt 0,35 s vom Himmel). Erlaubte Formen je Angriff in
`SkillData.SKILL_FORMS`, die erste ist die Grundform und läuft wie bisher über die alte Skill-Funktion; andere Formen über
`combat._form_strike` (alle Gegner in den Waben, Wirkung je Skill in `_form_effect`: Brand, Stoß+Erschüttern, Furcht,
Fessel, Heranziehen; Aschesturm entsteht dort, Glutsaat legt Samen auf die Waben). Fernkampf im „Kreis um dich“: Held
springt hoch (`player.hop`). Andere Formen erst ab Skill-Stufe 2. Ketten-Art folgt der Form (Linie/fern = F, Fächer = N,
Kreis = R). Beim Ausholen leuchten die getroffenen Waben (`cast_indicator`, `combat.form_area`), beim Auslösen blitzen sie.
Wählen im Leisten-Menü: Knopf unter dem Feld, Antippen wechselt (`skill_bar.forms`, gespeichert). Abzweigungen ersetzt:
Sichel „Wirbel“ → „Langer Schnitt“ (+1 Wabe Reichweite, −15 %), Pfeil „Salve“ → „Weitschuss“ (+2 Waben).
Lücken: Segen/Modifikatoren/Auren ohne Form; ferner Kreis zielt nur automatisch; Prozentwerte noch nicht durchgespielt.

**55. Chat, Teil 4 (14.12.)** (Max): Knopf „Speichern“ oben rechts unter „Werte“ (`save_game.manual_save`); das
Morgen-Speichern bleibt. Geht nicht während einer Belagerung, bei totem Held oder aus gegangenem Lagerfeuer – dann
sagt ein Hinweis, warum.
**55. Chat, Teil 3 (14.12.)** (Max): Wer im Wirtshaus/an der Kochstelle am Tisch sitzt, macht keine Pause mehr (isst zu
Ende) und erholt sich beim Sitzen so schnell wie in einer Pause (`resident._can_break`, `Config.energy_break_rate`).
Der Held legt Holz und Stein aus der Trage auf eine Baustelle: Knopf „Material abladen“ (Taste C) an der Baustelle,
danach baut er gleich mit (`player._unload_at_site`). Plätze der Gebäude dürfen aneinanderstoßen (kein Pflichtabstand,
feste Teile bleiben ≥ 1,2 m auseinander).
**55. Chat, Teil 2 (14.12.): Palisaden gestrichen, Waben auch draußen, Held baut mit** (Max): Palisaden ganz entfernt
(Bauen, Knopf P, Gegner schlagen nicht mehr durch, Roden; alte Spielstände: `save_game.GONE_KINDS`). Draußen dasselbe
2-m-Wabenraster wie drinnen (drinnen und draußen liegen auf einem Raster): Feuerstellen, Wachtürme und Fischerhütten
rasten ein, das Baumenü zeigt draußen die Waben statt des 2-m-Quadratrasters. Feuerstellen mindestens
`Config.firepit_spacing` 8 m auseinander, ihr Ring am Boden ist wieder der Lichtkreis. **Held packt an Baustellen mit an**:
steht er an einer Baustelle mit Arbeit, heißt der Sammeln-Knopf „Mitbauen“ (Taste C); er baut wie 2 Bewohner
(`Config.hero_build_rate`), bis er losläuft oder die Baustelle fertig ist (ruht, solange die Leiste kämpft).
**55. Chat (14.12.): Kleine Waben, Dorf enger** (Max: Waben als spätere Reichweitenanzeige, „ein Ring um den Helden
≈ 2 m“): Waben im Dorf 2 m von Mitte zu Mitte (`Config.hex_radius` 6 → 1,1547). Ein Gebäude belegt so viele Waben, wie
sein gemaltes Modell auf **Stufe 3** braucht (`building.plot_hexes`/`plot_rect`, Rechteck aus `<bild>_3.res`, meist ~15
Waben; der Ausbau passt also immer). Höfe als Kreis (`YARD_KINDS`): Farm-Felder, Försterei-Bäume, Karren mit Zaun
(`Config.yard_reach` 4,45 m wie die alte Wabe), Wohnhäuser mit Garten (home_ring + 2,2 m). Plätze dürfen aneinanderstoßen
(Max: über das Gelände kann man laufen, fest sind nur die Häuser); die Wegsuche nimmt lieber freie Waben
(`paths._hex_pen` über `fortress.hex_owner`).
Kern (`fortress.core_reason`): 4 m um die Feuermitte (`Config.fire_clear`, Feuerstelle 1,4 m + gut 2,5 m), Weg Feuer–Tor
(±2,5 m), Lagerplatz, Torplatz, Übungsplatz; der Festring ist gestrichen. Bewohner bummeln jetzt 2,2–3,2 m ums Feuer.
Baumenü: nur die Waben im Umkreis von 14 m werden gezeigt (besetzt rot, der neue Platz grün/rot). Hain + Pilzstellen 35 m
näher (`world.BACK_GROVE_MIN_Z` 67 → 32, `NATURE_AREAS`, `ZoneDefs.GROVE`); alte Spielstände: Gebäude bleiben, wo sie
stehen, Bäume auf ihrem Platz sind weg (`forest.clear_buildings`). **Steinbruch wird nie gespiegelt**
(`building.faces_x`): Felswand immer hinten an der Klippe (Max: „90° im Uhrzeigersinn“ = das Originalbild).
**54. Chat (13.12.): Handy-Rand und Schritte** (Max, App): Kamera-Loch und runde Ecken schnitten oben Text ab →
`UiStyle.safe_top()` (nur Android: Höhe des Kamera-Ausschnitts aus `get_display_safe_area`, mind. 24) rückt
Build-Zeile, Rohstoff-Leiste, „Klänge“/„Werte“ und oben verankerte Menü-Inhalte (`fit_column`) nach unten; Browser
unverändert. **Schritt-Klang beim Aufsetzen des Fußes** statt festem Takt: `Figur.foot_down()` (Knöchel sinkt unter
0,17 m, nachdem er über 0,25 m war; gemessen an Walk/Jog).
**53. Chat (13.12.): Kürzere Ladezeiten** (Max): Spieldaten (pck) 49 → 21 MB: alle Bilder unter `assets/look` und
`look/figur` verlustbehaftet (WebP 0,8 statt verlustfrei; neue Bilder automatisch über `[importer_defaults]` in
project.godot), die 91 Gebäude-Meshes `assets/look/3d/*.res` komprimiert gespeichert (13,3 → 3,1 MB;
`modelle_3d.gd` speichert mit `FLAG_COMPRESS`). Engine (index.wasm, 39,5 MB, gepackt ~10 MB) bleibt – kleiner nur mit
selbst gebauter Engine. Ein Zwischenspeicher im Browser (Service Worker, Build #368) ließ das Spiel am Handy nach dem
Ladebalken hängen → wieder entfernt; `tools/web/sw.js` räumt ihn auf Handys ab (löscht Speicher, meldet sich ab).
**Android-App** (Max' Wahl): Workflow-Job `android` baut bei jedem Push eine APK (arm64, Preset „Android“, Paket
de.mxbstudio.aschen, versionCode = Build-Nummer) → https://github.com/mxbstudio/Ashen/releases/download/android/Aschen.apk.
Signiert mit Secret `ANDROID_KEYSTORE` (EC-Schlüssel, base64, 1352 Zeichen – längere kamen beim Kopieren am Handy abgeschnitten an; Kopie im Projektordner android/, Passwort im Preset), ohne Secret kein APK.
Startfenster zeigt im Browser die Ladezeit (Download/Engine/Spiel), „Spielstand geladen (x s)“. Grund fürs Neuladen nach dem Minimieren: der
Handy-Browser verwirft den Tab im Hintergrund (Speicher) – verhindern lässt sich das nicht, nur schneller neu starten.
**52. Chat (13.12.): Tagesrhythmus und Schichten** (Max): Tag 3 min, Nacht 2 min: Arbeit 165 s, Freizeit 45 s (15 s
in der Dämmerung, 30 s im Dunkeln), Nachtruhe 90 s; es dunkelt ab Feierabend über 30 s (`Config.dusk_share`). **Jeder
hat seinen Tagesablauf** (`resident.shift()`, an `fortress.phase(shift)`): fängt bis zu 15 s früher/später an und hört
entsprechend auf (`shift_spread`, gespeichert als `shift`), Bäcker 20 s früher (`baker_early`). Gebäude arbeiten nur mit
denen, die gerade Arbeitszeit haben (`resident.on_shift()`). **Nachtschicht** (`building.needs_night_shift`): Wirtshaus,
Wachstube, Köhlerei – ab 2 Arbeitern arbeitet der zuletzt eingeteilte um `night_shift_offset` = 135 s verschoben (2:15–5:00,
Freizeit morgens, Schlaf mittags); die Nachtwache der Wachstube patrouilliert nicht, sondern steht mit Fackel innen am
Tor (`fortress.NIGHTWATCH_POS`, Animation `Idle_Torch`). Menü: „Frühaufsteher/Langschläfer/Nachtschicht“.
**Gasthaus heißt jetzt Wirtshaus.** Gäste **setzen sich an die gemalten Tische** (`leuchtstellen.gd` SEATS: Bodenpunkte
Sitz/Tisch in kochstelle_2/_3, `LookProp` legt sie an, `building.take_seat`), sitzen (`Sitting_Idle`) und essen/trinken
mit dem Oberkörper (`Consume`); volle Tische = im Stehen. **Nur einer arbeitet draußen**, die anderen gehen hinein
(`building.inside_work`, unsichtbar, Fenster leuchtet nachts); Felder/Gärten/Ställe alle draußen. Werkzeuge runder/geformt,
Fackel leuchtet. Animationen neu: `bewegung.glb` + Sitting_Idle, Idle_Torch; `arbeit.glb` + Consume (`figur_kuerzen.py … ohne_mesh`).
Verworfen: 3D-Requisiten (Amboss, Werkbank) vor den gemalten Häusern – wirkten wie Klötze neben dem Bild. Stattdessen
(Max: ja) **steht der Erste am gemalten Arbeitsplatz**: `leuchtstellen.gd` WORK je Bild [Stelle x, y, Blickziel x, y]
(63 Bilder: Ofenbrett, Kessel, Erzhaufen, Hackklotz, Kirchentür, Meiler, Beete, Trog, Stamm …), `LookProp` legt die
Punkte an, `building.work_place(0)` nimmt sie. Kontrollblatt: Testszene `tests/work_shot.tscn` (nicht im Git, `NUR=kind,…`).
**51. Chat (13.12.): Bewohner-Übersicht schlanker** (Max): Bewohner zu Zonen draußen schicken ist gestrichen (Menü-
Abschnitt „Hain und Zonen draußen“, `fortress.zone_jobs`/`change_zone_job`, `resident.zone_key`; alte Spielstände laden,
der Eintrag wird ignoriert). In Zonen gehen nur noch selbstständige Helfer und die Hütten-Arbeiter. Die Liste aller
Bewohner ist ein Knopf zum Aufklappen (beim Öffnen zu); aufgeklappt eine Zeile je Bewohner: Name · Arbeit · Zustand
(satt/hungrig, Energie bzw. Schlaf/Trauer/Angst) · Stimmung; Antippen zeigt Eigenschaften, Haus, Partner, Ausrüstung,
Können. Fokus- und Bögen-Text gekürzt.
**51. Chat (13.12.): Bäume an der Försterei wachsen 4× schneller** (Max): `Config.tree_regrow` 300 → 75 s
(ein Setzling der Försterei ist nach ¼ Tag wieder fällbar statt nach 1 Tag). Wildwuchs bleibt wie bisher 600 s
(`tree_wild_slow` 2 → 8). Die Beschreibung der Försterei nennt jetzt Sekunden statt Tage. Danach (Max): **Die Försterei pflanzt rund um ihr eigenes
Gebäude** (`building._plant_grove`): beim Ausbau auf Stufe 3 legt sie in ihrer Wabe Baumplätze an (hinter und neben
dem Haus, nicht davor und nicht auf dem Wegrand; je nach Modellgröße ~5) und setzt dort gleich Setzlinge. Die Plätze
hängen hinten an den Wald an (`forest.add_spots`, gespeichert als `extra`); sie liegen der Hütte am nächsten, also
fällen und bepflanzen die Holzfäller sie zuerst.
**50. Chat (13.12.): Arbeiter sieht man am Gebäude arbeiten** (Max): Wer in einem Gebäude arbeitet, steht jetzt an
einem festen Platz draußen vor der Seite, die zur Kamera zeigt (`building.work_place(i)`: vor der Tür +z bzw. gespiegelt
+x, 0,6 m vor dem Modell-Umriss, nebeneinander versetzt; ist dort ein anderes Gebäude, die andere Kameraseite), schaut
halb zum Haus und spielt eine Arbeits-Animation mit Werkzeug (`building.WORK_ANIM`): Holzfäller/Mine/Steinbruch hacken
(Axt/Spitzhacke), Schmiede hämmert, Werkstatt/Zimmerei/Karren knien und hämmern, Gerberei kniet, Rennofen schiebt
(Blasebalg), Küche/Bäckerei/Köhlerei arbeiten am Tisch, Lager/Brauerei an der Kiste, Kirche/Heilerstube „Interact“,
Sammler/Obst/Farm ernten, Kräuter-/Hausgarten und Ställe gießen, Hühner füttern (säen). Draußen in den Zonen hacken
Holzfäller und Steinbrecher, Sammler ernten; Bauleute knien mit Hammer an der Baustelle (jetzt auf der Kameraseite).
Das alte Wackeln (`rotation.z`) beim Sammeln/Bauen ist ersetzt. Animationen aus Max' Quaternius UAL 1+2 (CC0):
`arbeit.glb` (neu) und `bewegung.glb` (um 4 ergänzt, beide mit `gltf-transform resample` verkleinert), in `Figur.work()`
als Blend über Stehen/Gehen; Werkzeug aus Kisten an `hand_r`, nur sichtbar beim Arbeiten. Fenster-Licht nachts bleibt:
der Arbeitsplatz liegt im Umkreis, der als „drin“ zählt. Noch offen: Tragen-Animation (`Walk_Carry`), Sitzen beim Essen.
**49. Chat (13.12.): Dorf größer** (Max: keine Bauplätze mehr): das Lager hinter der Klippe reicht jetzt bis x = ±66
(vorher ±48) und 30 m weiter nach Süden (Südrand z = 76, vorher 46); Baugebiet `fortress.BUILD_MIN/MAX` (-64, -10) …
(64, 74), etwa doppelt so viele Waben. Der Hain mit Pilzstellen ist mit an den neuen Südrand gerückt (gleiche Bäume,
nur 30 m versetzt), der Bach fließt bis zum neuen Rand, der Boden ist so breit wie das Lager. Die Klippe bleibt.
Alte Spielstände laden weiter: Gebäude bleiben, wo sie sind; Trampelpfade werden auf das größere Raster umgerechnet
(`paths.load_data`, speichert jetzt auch die Ecke x0/z0).
**48. Chat (12.12.): Tor-Vorlage für Midjourney** (Max): `tools/look/modelle_3d.gd` baut jetzt auch das Tor in der
Klippe mit Schützensteg (`tor`, `tor_2` … `tor_4` = Holztor, Bohlentor, Beschlagenes Tor, Eisentor; der Steg wächst mit:
Geländer → Brustwehr → Schilde, Geländer hinten, Pfeilfass → Zinnen, Schutzdach, Kohlebecken). Links die Westwand der
Schlucht als Basalt, nur als Hilfe beim Übermalen. Alle 4 Stufen auf einem Blatt 2×2 (`look/tor/tor_stufen.png`,
1600×1600, je Feld 800 px, Reihenfolge links oben 1, rechts oben 2, links unten 3, rechts unten 4), Einzelbilder daneben.
Projektion: Bildbreite 13 m, Anker (0.533, 0.808). **Max' Bild ist eingebaut:** `gate.gd` zeigt je Stufe das Modell
`3d/tor[_N]` (Tor + Steg + Leiter), zerbrochen `tor[_N]_offen` (ohne Flügel, die alten dunklen Flügel liegen am Boden);
Treffer lassen es kurz hell aufblitzen. `gate_nest.gd` hat keine eigenen Klötze mehr. Den Fels links braucht das Spiel
nicht (Max' Frage): er ist aus Modell und Bild entfernt (Bild-Alpha mit dem Modell-Umriss maskiert), die Klippe bleibt
der Basalt-Shader. `freistellen.py` schneidet Blätter jetzt auch in Zeilen (`tor_stufen=tor,tor_2/tor_3,tor_4`).
Lücke: Die rechte Klippe verdeckt im Spiel einen Teil des Tors (wie vorher).
**47. Chat (12.12.): Knöpfe und Menüs im Diablo-Look** (Max' Midjourney-Bilder, Originale `docs/konzept/ki/ui/`):
`python3 tools/ui/zuschneiden.py` schneidet `knoepfe.png` (4 Zustände untereinander: normal, gedrückt, gesperrt, hover)
zu 9-Slice-Bildern (`assets/ui/knopf_<zustand>.png`, 56 px hoch, Ecken 30 px, Mitte nahtlos) und `skillarten.png` (2×2)
zu runden Rahmen `skill_<art>.png` (Angriff, Modifikator, Aura, Segen). Alles läuft über `UiStyle.box()` (Zustand
von selbst: weißer Rahmen ab 3 px = gedrückt, grau = gesperrt; „hover“ ausdrücklich). Skill-Leiste: runde Rahmen je
Art, Cast-Fortschritt als Bogen. Runder Knopf (Dash, Angriff): `tools/ui/rahmen.py` → `knopf_rund.png`. Überschriften
ab Größe 30 in Cinzel (OFL). Vorlagen + Prompts für Midjourney im Projektordner `look/menues/midjourney/`.
Noch offen: Skillart-Rahmen auch in Leisten-Menü/Karten, Titelband hinter Überschriften (Vorlage 4), Max' Test.
**44. Chat (12./13.12.): Speichern nur noch jeden Morgen** (Max): zu Beginn der Arbeitszeit (die Belagerung ist dann
vorbei) speichert das Spiel, sobald es geht (Held lebt, Feuer brennt), und meldet „Spielstand gespeichert“
(`save_game.morning_save`, aus `fortress._clock_step`). Gestrichen: Speichern alle 20 s (`autosave_interval`), beim
Verlassen des Tabs und die kleine „gespeichert“-Einblendung. Wer mitten am Tag aufhört, macht beim Laden am letzten
Morgen weiter. Stand liegt im Browser (user:// = IndexedDB).
**43. Chat (12.12.): Gebäude verschwimmen mit dem Boden** (Max: „nicht smooth genug“, nach #344 „ganz smooth
verschwimmen“): der gemalte Boden unter den 3D-Gebäuden blendet ab dem Modell-Umriss über 2 m in die Foto-Erde und
nimmt dabei deren Farbe an; dazu weicher Kontaktschatten (`shaders/look_plate.gdshader` aus `LookProp.model`; Werte:
`blur_m` 1 m, `fade_r` 2 m, `fray` 0,5, `blend_dim` 0,9, `ao` 0,45, `ao_r` 1 m, `ground_col` = Mittelfarbe der Erde).
Die Bilder haben keine Mipmaps, deshalb verwischt der Shader die Bildmaske mit 16 Proben. Vergleiche im Projektordner
`look/einbetten/`. Für später denkbar: Steine/Grasbüschel am Fuß, Boden leicht angehoben.
**42. Chat (11.12.): Skills gehen fließend ineinander über** (Max: wie Riven, Leiste bleibt automatisch): neuer Held
mit Skelett (Quaternius-Puppe, CC0), jeder Skill holt mit eigener Animation aus, 16 Übergänge zwischen den Skill-Arten,
Schwung; danach Held im Waldläufer-Gewand und Bewohner als Bauern (Quaternius Outfits, CC0) – Details unter „Kette und Schwung (42. Chat)“.
**Stand (40. Chat, 11.12.): Diablo-Look – Foto-Boden und 3D-Haus** (Erde und Steine von Poly Haven mit Relief; die
Wohnhäuser sind jetzt echte 3D-Modelle mit Max' übermaltem Midjourney-Bild) – Details unter „Diablo-Look (40. Chat)“.
39. Chat: **Aufgeräumt + Arbeiter tragen selbst** (Max' Liste: Erzgrube, Fischteich, Ruinen, Wachturm im
Dorf und Wege malen gestrichen; Steinbruch von Anfang an; Baumenü scrollt weich; Angreifer nach Treffer normal sichtbar
und angreifbar) – Details unter „Aufräumen und Transport (39. Chat)“. Davor im selben Chat: **Einzelstücke im neuen Look**
(Hütten, Feuerstelle, Felsen als gemalte KI-Bilder, PR 50) – Details unter „Einzelstücke (39. Chat)“. 38. Chat: **Boden im neuen Look** (Gras im Grün der KI-Textur, Erde ums Feuer, Schotter am Klippenfuß).
37. Chat: **Die große Mauer ist eine Basalt-Klippe** (100 m, unregelmäßige Säulen, Wehrgang
gestrichen, Schützensteg über dem Tor) – Details unten unter „Basalt-Klippe (37. Chat)“. Von Max getestet (#301/#302:
„begeistert“), dazu Angreifer kurz sichtbar und Holz-Reserve 10.
36. Chat: Probe-Szene des Look-Prototyps (`?look`). 35. Chat: Zielbild, Plan, KI-Bilder. 34. Chat: **Waben auch im Dorf** (Archiv).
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
- ~~Wachturm bleibt~~ (39. Chat gestrichen), schoss (Turm und Bewohner darauf) nur noch diesseits der Klippe (`world.is_inside`, z > −13,5:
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

### Aufräumen und Transport (39. Chat, Max' Liste vom 11.12.)
- **Steinbruch** und **Fischerhütte** (draußen am Bach) **von Anfang an** baubar, der **kleine Wachturm** draußen auch
  (hing am Wachturm). Gruppen im Baumenü: Steinbruch unter „Grundversorgung“.
- **Gestrichen** (Code, Werte, Baumenü-Texte): **Erzgrube** (Erz nur noch aus der Mine; Erzadern draußen bleiben, Bewohner
  finden dort weiter nebenbei Erz), **Fischteich**, **die drei Ruinen** (Lager, Schmiede, Wachhaus; `world.RUINS`,
  `RUIN_COST`, `ruin_id`), **Wachturm im Dorf** (Schützen nur noch auf dem Steg am Tor, 2–8 Plätze; Held kann nur noch
  den kleinen Wachturm besteigen), **Wege malen** im Baumenü (Kies/Pflaster, `road_cost*`, `road_speed`; Pflaster ganz weg).
  Alte Spielstände laden weiter: diese Arten werden übersprungen (`save_game.GONE_KINDS`), reparierte Ruinen stehen als
  normales Gebäude; gemalte Wege draußen verfallen.
- **Trampelpfade auch draußen** (`paths.gd`): dasselbe wie im Dorf (Abnutzung → Trampelpfad → Kies, verblasst wieder).
- **Baumenü am PC:** Mausrad gleitet weich (110 px je Raste, `build_panel._scroll_wheel`), Wischen am Handy unverändert.
- **Angreifer sichtbar (Nachtrag Max):** Wer den Helden trifft, ist 2,5 s **normal** zu sehen (keine rote Silhouette;
  `enemy_sight._front` zeichnet Kopien seiner Materialien nach der Dunkelheits-Maske) und **wird von den Angriffen
  erfasst** (`combat.nearest_enemies`).
- **Transport (Max wählte „Arbeiter bringen selbst“):** Gebäude-Waren bringt einer der eigenen Arbeiter zum Lagerplatz,
  sobald eine volle Ladung bereitliegt (oder das Gebäude stillsteht/voll ist); Zutaten holt der Arbeiter selbst, der
  dem Lager am nächsten ist (meist gleich nach dem Abliefern). Freie Bewohner tragen nur noch **Baumaterial**, Pfeile und
  Ausrüstung von Gefallenen. **`carrier_load` 4 → 6.** Ruht ein Gebäude ohne Arbeiter, springt wie bisher ein anderer
  ein (`_resting_carrier`). **Holzfäller und Sammler** (nach Max' Test von #313: Hütten blieben voll – ihre Arbeiter sind
  draußen und nie zum Abholen da) legen nicht mehr an der Hütte ab, sondern tragen ihre Ladung gleich zum Lagerplatz;
  Reste im Hütten-Puffer holt ein Helfer. Getestet headless: Steinbruch und Holzfäller tragen selbst, Speichern/Laden ohne Fehler.
- **Karrenschuppen bleibt** (Max: „erstmal lassen“) – er hängt auch an den Lagerplätzen an den Fackeln draußen
  (Sammler legen dort ab) und am „Abladen“ des Helden.
- **Heller (Max nach #314: „man erkennt alles nur sehr schwer“):** `brightness` 0,25 → 0,45, `darkness_day` 0,7 → 0,6,
  `darkness_village` 0,55 → 0,45. Im Werte-Menü verstellte Werte bleiben vorrangig.
- **„Lesbar“ (Probe, Max: „auch bei Helligkeit 1 zu unübersichtlich“):** Schalter `Config.readable` (Werte-Menü, Standard an).
  Tilt-Shift-Unschärfe ×0,25, Rand-Abdunklung ×0,3, scharfer Streifen ≥ 0,25; Grundlicht ×1,8, Mond nachts ×3, Sonne/Mond
  ×1,25 (`day_night.gd`); Dunkelheits-Maske ×0,8 (`darkness.gd`); Boden ruhiger (`look_ground` `calm` 0,85: Hell/Dunkel-
  Flecken angeglichen); **Randlicht** an Held, Bewohnern, Gegnern (`shaders/rim.gdshader`, ein Material
  `Lights.rim_material`, Stärke `readable_rim` 0,55, nachts +40 %). Vergleichsbilder (links aus, rechts an) im Projektordner
  `look/lesbar_tag.jpg`, `look/lesbar_nacht.jpg`. Randlicht zeigt Bewohner auch im Dunkeln (Gegner nicht, die sind dann
  ganz ausgeblendet).
- **Wege mit Max' Bildern** (nach #316): Trampelpfad = `assets/look/pfad.png` (Erde mit Steinen), Kies = `steinweg.png`
  (ausgetretener Steinweg), je 3,5 m, zwei gedrehte Lagen (`paths.gdshader`); Vorlagen `docs/konzept/ki/9_pfad.png`,
  `10_steinweg.png`. Randlicht `readable_rim` 0,55 → 0,3 (Max: „Schein um die Bewohner zu hell“). Helligkeit bleibt so.
- **Lücken:** Weit entfernte Gebäude produzieren weniger (der Arbeiter ist unterwegs). Verteidigung schwächer ohne
  Wachturm – nach Max' Test anpassen.

### Diablo-Look (40. Chat)
Max: „soll aussehen, als könnte es von Diablo 3 oder 4 sein“, Mauer bleibt. Poly Haven und ambientCG sind jetzt in der
Claude-Umgebung freigeschaltet (Default + eigene Umgebung „Ashen“).
- **Boden** (`look_ground.gdshader`, `world._make_ground`): Gras-Lage = Poly Haven „forest_ground_04“
  (`assets/look/boden_erde*.jpg`), Erde ums Feuer/kahle Stellen = „rocky_trail“ (`boden_steine*.jpg`), je Farbe +
  Normalmap (1k, zusammen ~1,9 MB). Shader neu: `grass_nrm`, `dirt_nrm`, `nrm_depth` (2), `dirt_sat` (0,8), `dirt_dim` (0,8);
  im Spiel `tile_m` 6 (kleiner wirkt Foto-Boden wie Matsch), `grass_sat` 0,8, `grass_tint` 0,85. Die Probe-Szene
  behält das gemalte Gras. **Gestrichen:** `calm` (ruhigerer Boden unter „Lesbar“ – machte den Foto-Boden zu Brei).
- Verglichen (Bilder im Projektordner `look/diablo/`): Waldboden (ambientCG Ground037), Erde + Steine, Moos + Steine
  (Poly Haven aerial_grass_rock). Max nahm „Erst nur den Boden“, Variante von Claude gewählt (2), Max testet.
- **Alle Gebäude (Max: „Bereite mir alle vor“):** `tools/look/modelle_3d.gd` (vorher haus_3d.gd) baut jetzt auch 34
  Gebäude-Formen (`assets/look/3d/<name>.res`, Liste `MODELS` mit Bildbreite und Bildmitte). Übersichten für Max im
  Projektordner `look/diablo/blatt_1…6.jpg` (je 3 × 2, 400 px je Feld), Reihenfolge: 1 kochstelle holzfaeller sammler
  vorratslager truemmerhof pilzkeller · 2 werkstatt karrenschuppen gasthaus baeckerei brauerei zimmerei · 3 koehlerei
  eisenmine rennofen schmiede steinbruch gerberei · 4 kirche friedhof wachstube heilerstube fischerhuette wachturm ·
  5 obstgarten kraeutergarten festplatz hof rinderstall schweinestall · 6 huehnerstall schafstall brunnen feuerstelle.
  Noch nicht im Spiel: Einbau in `building.gd` kommt, sobald Max' Bilder da sind (Stufen-Anbauten wie Gasthaus an der
  Kochstelle, Mühle, Pferche und Felder bleiben vorerst wie sie sind).
- **Befund:** Neben echter Erde wirken gemalte Feuerstelle/Hütten und die Platzhalter-Figuren fremder.
- **3D-Modell übermalen (Max' Idee):** Freie Häuser waren nicht erreichbar (Poly Haven hat keine, andere Seiten gesperrt),
  darum baut `tools/look/haus_3d.gd` ein Haus aus einfachen Formen (CSG → `assets/look/haus_3d.res`) und rendert eine
  Ton-Vorlage im Spielwinkel (8 m breit). Max übermalt sie in Midjourney („Retexture“, Prompt im Thread),
 `LookProp.model` legt das Bild von
  vorn aufs Modell (look_prop-Shader, `flatten` 0,25), echte Schatten, flacher Fleck darunter zeigt den gemalten Boden.
  Gespiegelt = Modell x↔z getauscht. **Wohnhäuser (`hut.gd`) nutzen das jetzt** (Maßstab 0,65, fester Körper gegen
  Durchlaufen); die Probe-Szene behält `huette.png`. Nach Max' Test (#321: Dach saß nicht, Durchlaufen): Dach ist ein
  volles Prisma, **6 ähnliche Varianten** (`haus_3d_1…6.res`, Länge/Dachhöhe/Kamin/Anbau/Vordach/Bank/Kisten/Holz),
  Vorlagen im Projektordner `look/diablo/haus_vorlage_<n>.png`. Max' Bilder: `docs/konzept/ki/9_haeuser_3d.png` (alle 6 in einem, über die Übersicht gemalt) → `assets/look/haus_3d_<n>.png`; Variante fest je Platz (`assets/look/3d/haus_<n>`). Gespiegelte Modelle: Shader-Wert `mirrored` dreht die Normale zurück (sonst Licht von innen – das war der „schwebende“ Dach-Eindruck); `flatten` 0 für Modelle. So lassen sich weitere Gebäude genauso machen: Form bauen → Vorlage → Max malt → einbauen.

## Nächster Chat
**Rückmeldung zu den neuen Gegnern** (Größen, Glut, Formen), dann Schritt 6 aus dem Plan:
Wiederspielwert (Lauf über 20 Nächte, Zufallslage, Herkünfte, Flüche, Asche über mehrere Läufe).
Testbild der Nacht am Feuer: `tests/shot.tscn` (CONF="schalter=wert;…", TAGZEIT, POS, OUT).
- Testszenen (nicht im Git, bei Bedarf neu anlegen): `tests/t.tscn` (34. Chat, headless: alle Dorf-Waben mit Grund,
  Wohnwabe 1→5, Farm-Keile, Kanten-Wege, Wegsuche um Waben, Turm auf Ecke, Speichern/Laden, alter Stand → Neustart,
  2 Spieltage), `tests/s.tscn` (Bilder: Dorf von oben, Wohnwabe, Farm, Stall, Setzen im Baumenü).
  Bilder: `xvfb-run` + Lavapipe (`VK_ICD_FILENAMES=/opt/lavapipe/lvp_icd.json`), für helle Bilder `Config.brightness = 0.9`.
  Wichtig in Testszenen: `process_mode = ALWAYS` und `get_tree().paused = false` (das Weiterspielen-Fenster pausiert),
  alten Spielstand vorher löschen. Ganze Spielszene mit Software-Grafik ~7 FPS – lange Läufe headless.
  Godot 4.7.2 muss im Container erst geladen werden (GitHub-Release); nach neuen `class_name`-Skripten erst `--import`.
  **Achtung:** fehlende `Config.xxx` meldet der Ladetest nicht – dafür kurz per Python alle `Config.xxx` gegen
  `config.gd` prüfen.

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

### Kette und Schwung (42. Chat)
- Max: nicht neue Angriffe, sondern die **vorhandenen Skills** sollen immer aneinander anschließen; Leiste bleibt automatisch.
- **Held = Puppe mit Skelett** (`scripts/look/figur.gd`, `class_name Figur`), ersetzt `held_b` (gelöscht, samt
  `tools/blender/held.py`). Quaternius Universal Animation Library 1+2 Standard (CC0, von Max hochgeladen; quaternius.com/itch.io
  aus der Claude-Umgebung gesperrt). `assets/look/figur/puppe.glb` (Puppe 1,83 m, 13,7 k Dreiecke, 9 Animationen, 1,7 MB) +
  `bewegung.glb` (Stehen, Gehen, Laufen, Rolle, Zauber, Treffer, Schwerthieb – ohne Mesh, 0,8 MB, Spuren werden beim Laden aufs
  Skelett umgehängt). Gekürzt mit `tools/look/figur_kuerzen.py` + `npx @gltf-transform/cli prune`. Dunkle Puppe mit
  Umrisslinie, Randlicht, einfache Klinge an `hand_r`, Laternenglas an `hand_l`.
- **Gewand:** Quaternius „Modular Character Outfits – Fantasy“ (CC0, gleiches Skelett), `Male_Ranger` mit dunkler
  Grundfarbe (Texturen auf 1024 verkleinert) → `assets/look/figur/ranger.glb` (4,6 MB). Die Puppe selbst ist versteckt
  (breiter als das Gewand), im Kapuzenloch sitzt eine dunkle Kugel als Gesicht. Grüne Grundfarbe und die Bauern-Outfits
  (Originale) liegen in den Projektdateien unter `look/figur/outfits/`.
- **Bewohner** (`resident.gd` `_fig_step`): `Figur.make(self, "Male_Peasant"/"Female_Peasant")` statt Kapsel, Frau oder
  Mann nach Namen (`ResidentData.WOMEN`). `assets/look/figur/bauern.glb` (beide Bauern, 3,7 MB). Dem Bauerngewand fehlen
  Kopf und Unterarme: dafür bleiben von der Puppe nur diese Dreiecke stehen (`Figur._bare_mesh`, Hautfarbe, blinkt rot
  bei Treffern). Stehen = `Idle` (neu in bewegung.glb), Gehen/Laufen nach Tempo. Wachhelm, Schild, Lederwams hängen an
  Kopf/Unterarm/Brust. Noch offen: Haare/Gesicht, Arbeits-Animationen (hacken, tragen, sitzen).
- **Animation:** AnimationTree – unten Stehen/Gehen/Laufen nach Tempo, Skills als OneShot darüber (beim Laufen nur
  Oberkörper). Beginnt ein Feld zu laden, holt die Skill-Animation aus (`Figur.SKILLS`: Skill → Animation + Treffmoment);
  sie läuft so schnell, dass der Treffmoment aufs Ende der Ausholzeit fällt. Der nächste Skill blendet aus der laufenden
  Bewegung ein. Sichel wechselt Hieb A/B. Zauber-Animationen (Läuterung, Schrei, Segen) wirken noch schwach.
- **Übergänge** (`SkillData.KIND`, `TRANSITIONS`, Wirkung in `combat._chain`, Werte `chain_*` in `config.gd`): Arten
  N Nahkampf (Sichel, Sense, Riss), F Fernkampf (Bogen, Glut, Lanze, Haken, Fessel, Saat), R Rundum (Glocke, Läuterung,
  Schrei, Sturm), S Segen. NN Nachsetzen +20 % · NF Absprung 2 m, Ausholen ×0,5 · NR Radius +30 % · NS Segen ×0,5 Ausholen ·
  FN Vorstoß bis 6 m zum zuletzt getroffenen · FF 2. Geschoss 60 % · FR Welle beim getroffenen Gegner · FS Segen-Reichweite
  ×1,5 · RN Sog (Gegner bis 6 m heran) + Hieb rundum · RF Fächer +2 Geschosse (ohne Geschoss +25 %) · RR 2. Welle 50 % ·
  RS Segen ×2 Radius · SN Heilung 3 je Treffer · SF +25 % · SR Schild 5 (4 s) · SS +25 %. Name erscheint kurz über dem Helden.
  Modifikatoren unterbrechen nicht; Nahkampf setzt immer 1,5 m nach.
- **Schwung:** Angriffe ohne Pause 1 → 2 → 3; je Stufe +15 % Schaden, −10 % Ausholzeit; 3. Angriff erschüttert 1 s und
  stößt leicht zurück. Dash oder Pause (kein Gegner) bricht Kette und Schwung ab. Anzeige „Schwung ●●○“.
- `?look`: Knopf „Skill“/Leertaste zeigt der Reihe nach alle Skill-Animationen.
- Bogen auf dem Rücken (Build #340) wieder entfernt: Die freien Bibliotheken haben keine Bogen-Animation, wirkte zufällig.
  Max wählte: Bogenschuss heißt jetzt **Lichtpfeil** (aus der Hand, Zauber-Animation). Mixamo (echte Bogen-Animationen)
  wäre möglich, aber Lizenz-Graubereich beim öffentlichen Repo.
- **Offen:** Anzeige der Übergänge im Leisten-Menü; Look der Puppe (Rüstung, Umhang, Laterne); bessere Zauber-Animationen.

## Für eine spätere Etappe gemerkt (Max)
- **Universität, Zeitalter, Wunder als Siegziel** (Claude-Vorschlag aus AoE2, 59. Chat; Max hat noch nicht entschieden).
  Turm-Techniken für den kleinen Wachturm wollte Max nicht.
*Aufgeräumt im 25. Chat (6.12.): oben was noch offen ist, unten kurz was erledigt ist.*

**Noch offen:**
- **Leuchtpfeile vom Tor** (Max, 39. Chat): die Bogenschützen am Tor schießen ab und zu Leuchtpfeile, damit man die
  Gegner besser sieht.
- **Skill-Kombos** (Max, 39. Chat): Kette + Übergänge sind da (42. Chat); offen: Übergänge im Leisten-Menü zeigen.
- **Ressourcen-Vorrat** (Max, 9.12.): `docs/RESSOURCEN.md` – kostenlose Repos, Skills, Klänge, Assets (MIT/CC0) und
  Steam-Hinweise. Nur Vorrat, nichts eingebaut. Claudes Bewertung steht oben in der Datei (was zu welcher Etappe passt).
- **Beakman-Methode als Skill** (Max, 9.12.): `.claude/skills/iso-2d-in-3d-game-pipeline/SKILL.md` (gemalte Assets auf
  Proxy-Meshes, Outline, Dissolve-Tod, Input Queue, modulare Abilities, Ground-Effekte). Noch nicht umgesetzt – bei Bedarf
  als eigene Etappe mit Look-Prototyp zuerst.
- **Kartendesign für Skills und Dorf-Ereignisse** (Max, 16.12.): Skills selbst als Karten wie die Formen; zufällige
  Dorf-Ereignisse jeden (oder jeden 2.) Morgen als Karte. Max hat noch eine Idee zur Übersicht – erst abwarten.
- **Jede Partie anders** (Max): zufällige Karte, klares Ziel, Fortschritt zwischen Partien (Herkünfte, „Asche“ zum
  Freischalten). Groß – zuerst Entwurf, eigener Chat. (Karte größer ist erledigt, zufällig noch nicht.)
- **Mehr Skills** (Max, 13. Chat: „sind eigentlich immer gut“). 11 neue + Ultimate kamen im 20. Chat – weitere nach Entwurf.
- **Feinschliff der Gegner mit Zahlen**: Schleuderer, Brecher, Krähen, Trupps – erst nach Max' Test.
- **Midjourney → 3D** (Max' Frage, 27. Chat): per Code nur mit Bild-zu-3D (TripoSR/TRELLIS/Hunyuan3D, braucht
  `huggingface.co` im Container-Netz, langsam ohne Grafikkarte) – oder Max erzeugt das Modell auf Tripo/Meshy und schickt die glb.
- **Ersatz für die Talente** (Max, 28. Chat: „dafür überlege ich mir etwas anderes“).
- **Fokus-Netz im Bewohner-Menü überarbeiten** (Max, Ausmisten 15.12.: bleibt vorerst, später verbessern).
- **Runen und Talismane neu gestalten** (Max, 28. Chat; beim Ausmisten 15.12. bewusst behalten, später verbessern).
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
