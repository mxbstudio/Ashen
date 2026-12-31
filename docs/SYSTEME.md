# Aschen – Systemkarte (für neue Chats: erst das hier lesen, dann gezielt die Dateien)

Stand 20.12. (nach Verschlanken Runde 2 und Aufteilen der drei großen Dorf-Dateien). Ein Lauf ist endlos (seit 31.12.): Er endet, wenn das Feuer ausgetreten wird oder Max es im Menü übergibt; ein Tag = `day_length` 300 s.
Whiteboard mit Bewertung: https://claude.ai/artifact/Nm3nSbxRPZadudqF9fwLAL

## Die vier Bereiche und wie sie zusammenhängen
- **Held ⇄ Dorf:** Held sammelt (Trage, `player`), Träger folgen ihm und nehmen die volle Trage ab (`fortress.transport._porter_step`,
  `resident.haul._follow_step`), Rückengestell (Technik `pack_frame`, `player.capacity()`, `figur.back_frame`) und Packtier (`fortress/pack_mule.gd`,
  Körper + Gang `look/maultier.gd` aus `tools/figur/maultier_formen.py` + `maultier_bauen.gd`; Gruppe `prey` = was Gegner jagen), spornt Arbeiter an,
  erfüllt Bitten (`fortress/pleas.gd`). Dorf liefert Ausrüstung (Schmiede: Schwert `gear_data.gd`, Rüstung an der Werkbank), Wachen/Bögen.
  Formen-Karten schaltet Erbe-Asche im Hauptmenü frei (Legacy → Shapes, Erbe "forms"), gekauft werden sie je Lauf mit Asche aus dem Lager
  (Leisten-Menü, `skill_bar.run_forms`; beides `ui/shapes_page.gd`). Talismane = Hauptbeute (`rune_drops.gd`: Bosse, Verlorene; dort auch Asche und Eisen von Bossen, Verlorenen, Brechern, Schildträgern).
- **Vierte Stufe** (26.12.): Wege in `building_data.gd` PATHS, Wahl `ui/building_panel.gd _paths` → `construction.ascend` → `building.ascend`
  (wächst, dann `improve`); fertige Wege in `fortress.ways`, abfragen mit `fort.way("altar_b")`. Wirkungen: `building_staff.take_in` +
  `resident.fall_sick` (Mercy Ward), `enemy_spawner.raise` + Gruppe `converts` (Risen), `lantern.gd`/`madness.gd`/`fortress.gd` (Dawn, Black),
  `defense._post_iron` + `resident_fight.iron` (Iron Guard), `defense.kindle` + `combat.gd` (Arsenal). Modelle `tools/look/aschenbau.gd` `_4a/_4b`.
- **Held ⇄ Licht/Wahn:** Laterne (`lantern.gd`; Glut toter Gegner füllt sie und heilt ihn: `enemy_base._die` → `ember_stream.gd` → `player.gather_embers`), Wahnsinn (`madness.gd`), Beten am Altar (`player.pray`).
- **Dorf → Licht:** Holz hält das Lagerfeuer (`fire.gd`, `fortress.wood_seconds_left`); es hat Leben (`fire.life`), nach einem Torbruch treten Eindringlinge es aus (`enemy_base._plunders` → `fire.tread` → `fortress.quench`), Altar + Reliquien (`relics.gd`).
- **Licht → Nacht:** Kriecher meiden feste Lichter (`light_system.gd` = `Lights`). Draußen gibt es keine festen Lichter außer
  den Laternen an gehaltenen Orten (`hold_lantern.gd`) – sonst nur die Heldenlaterne.
- **Nachtarten** (26.12.): `night_data.gd` (Mischung und Zahl je Art), Auswahl zufällig `siege.night_type`, ohne Ankündigung. Beute je Gegner: `rune_drops._goods`.
- **Späte Nächte** (31.12., `siege.gd`, Werte `dread_*`, `turn_*`, `raid_deaths`): `_learn` = „Die Dunkelheit lernt“ (`dread` nach jeder Belagerung aus `gate.low`, im Spielstand; wirkt vor allem auf die Zahl (`_more`), halb auf Leben und Schaden (`dread_tough`),
  Truppabstand, nie angezeigt), `_second_type`/`_turn_step` = „Die Nacht kippt“ (zweite Nachtart), `barricaded` = Grenze der Toten je Einbruch.
- **Nacht ⇄ Dorf:** Belagerung aufs Tor (`siege.gd`, `fortress/gate.gd`: 5 Stufen, `Defense.GATE_COSTS/GATE_GAIN`, Stufe 3 Feuerpfeile,
  Stufe 5 Torhaus mit zweitem Steg), Wachen/Steg (`gate_nest.gd`, `fortress.defense.nest_posts`), Einbruch
  plündert, Tote → Trauer → Wiedergänger (`enemies/wiedergaenger.gd`, Friedhof verhindert es).
- **Lauf-Rahmen:** `run.gd` (Herkunft, Lage, Glut-Grad/Flüche, Asche-Erbe, Ahnenmaske mit Geist `ancestor.gd`, Erzfeind) ändert Config-Werte
  aller Bereiche; Startfenster `ui/main_menu.gd`.

## Dateien je System
| System | Dateien |
|---|---|
| Held, Steuerung, Dash | `player.gd`, `touch_controls.gd`, `camera_rig.gd`, Figur `look/figur.gd`, seine Angriffs-Bewegungen (und gebacken die der Gegner: `tools/figur/gegner_backen.gd`) `look/kampfkunst.gd` (Posen, IK, Stabspur `stab_spur.gdshader`; `struck` = Treffmoment) |
| Skills, Leiste | `skill_data.gd` (DEFS, BRANCHES, FORMS, SKILL_FORMS: erste = Grundkarte), `skill_bar.gd`, `combat.gd` (jeder Angriff = `_form_strike` über die Waben seiner Karte, `form_patterns.gd` aus `tools/formen/muster.py`), Treffer im Takt der Klinge `_deal`, Summenzahl `hit_tally.gd`, `skills/*`, Combos: `SkillData.COMBOS` + `skills/combo.gd` (geladen in `skill_bar.combo`, Shader `combo_*`), `ui/levelup_panel.gd`, `ui/bar_editor.gd` |
| Schwert, Talismane | `gear_data.gd`, `talisman_data.gd`, `ui/talent_panel.gd` (= Ausrüstungs-Menü), Funde `rune_drops.gd` |
| Rüstung des Helden | `armor_data.gd` (Zonen, Futter, Schalen, Werte), `ui/armor_bench.gd` (Werkbank mit den Handgriffen `_<handgriff>_start/down/move/up/tick/draw/over`, geöffnet aus `building_panel._workshop`), `fortress/crafting.gd` (Kosten, Anlegen, vormerken `wish`, Können des Schmieds im Erbe „smith“), `player.armor` + `armor_sum`; am Helden `figur.wear_armor`, Netze und Oberflächen `assets/look/ruestung/` aus `tools/figur/ruestung/backen.py` + `tools/figur/waechter_bauen.gd`, Bilder der Werkbank `assets/ui/werkbank/` |
| Glutrunen (Stab + Dorffeuer) | `rune_data.gd` (15 Runen, je Lauf 10: `roll`, `runes.pool`; Texte je Ort `say`/`hearth`, Runenwörter mit `at`, `covenant` = beide Orte: `rune_sockets.answer`), `rune_sockets.gd` (Grundlage: gemeinsamer Beutel, Fassungen, Erwachen, Runenwort, Symbole im Boden), `runes.gd` (Stab, Kind des Helden: Auslöser `fire(…)`, Wirkungen), `fortress/hearth_runes.gd` (= `fortress.hearth`: Dorf-Auslöser `fire(id, ort)`, `_speak` AND, `_then` THEN, wartende Hilfe fürs Tor, Morgenbericht), `skills/rune_fx.gd` (Stein, Symbol, Siegel, Glutlinie `vein`, Basalt; Bodenlage `shaders/rune_boden.gdshaderinc`; Bilder 3 × 5 aus `tools/runen/runen_backen.py`, Vorlagen `docs/konzept/ki/runen*.webp`), `ui/rune_panel.gd` in `ui/talent_panel.gd` (Stab) und `ui/hearth_panel.gd` (Feuer, Knopf in `build_button.gd`) |
| Gegner, Sicht | `enemies/*` (`enemy_base.gd` Grundlage), `enemy_spawner.gd`, `spawn_rift.gd`, `enemies/enemy_sight.gd`, Blut `blood.gd`; Körper `assets/look/gegner/` aus `tools/figur/gegner_formen.py` + `gegner_bauen.gd` |
| The Gravecaller | `enemies/gravecaller.gd` (innere Klasse `Call` = Körper und Federn, ohne `Figur`), Auftauchen und Zurückrufen `siege._call_step`, `siege.thief()` lenkt die Glut um; `gravecaller.gdshader` (alle Bewegung), Netz + Texturen `assets/look/gravecaller/` aus `docs/konzept/ki/gravecaller.webp` mit `tools/figur/gravecaller_lagen.py` + `lagen_bauen.gd`. Größer als 2,4 m: Meta `tall`, sonst hält ihn die Aschewelt für ein Haus |
| Runenträger (Elite) | `enemies/elite.gd` (hängt als Kind an Verlorenem oder Schildträger: Glutrune aus `runes.pool`, Zusatzkraft, Vorwarnung), Auftauchen `siege._spawn_one`, Rune `rune_drops.gd`, Werte `elite_*` |
| Belagerung, Tor | `siege.gd`, `enemies/squad.gd`, `fortress/gate*.gd` |
| Endloser Lauf | `siege.boss_tier` (Bosse reihum alle 7, Avatar alle `avatar_every` 20 Nächte), `siege._milestones` (Rekord, größerer Feuerkreis, ab `curse_from` 30 späte Flüche über `Run.late_curse`), `save_game.credit_run(handed)`, `ui/main_menu._hand_on_screen` („Hand On the Fire“) |
| Bonereach (Ort ohne Bäume) | `Run.LAGEN["bonereach"]`, `Run.treeless()`; `remains.gd` (Gefallene bleiben als Haufen liegen, Ware „holz“ heißt dort „Bone“; Held und Träger holen sie), `siege._riser_step` (wer beim Läuten draußen liegt, steht auf), `siege.wake` (Bone Lord), `shaders/tote.gdshader`, Bilder aus `tools/look/tote_malen.tscn` |
| Horde (Schwarm-Nacht) | `enemies/horde.gd` (rechnet und zeichnet Hunderte Kriecher: Wegfeld zum Tor, Gedränge, Bisse, zwei MultiMeshes), `enemies/horde_crawler.gd` (für Skills, Pfeile, Wachen ein normaler `EnemyBase`, aber ohne Körper; `embody()` macht einen richtigen Kriecher daraus: Bekehren, Einbruch ins Lager), `shaders/schwarm.gdshader` (holt sein Licht aus der Lichtkarte, `Lights.mapped`), Körper + gebackene Bewegungen `assets/look/gegner/horde*` aus `gegner_formen.py horde` → `gegner_bauen.gd` → `horde_backen.tscn`; Aufstellung `siege._horde_step`, Werte `horde_*` |
| Dorf-Kern | `fortress/fortress.gd` (Lager/Waren, Feuer, Bewohner hinzu/weg, Uhr und Tag/Nacht-Phasen, `advance`) – Teilsysteme siehe unten |
| Gebäude | `fortress/building.gd` (Stufen, Baustelle, Bedarf, Herstellen) – Teilsysteme siehe unten, `ui/build_panel.gd`, `ui/building_panel.gd` (Menü je Gebäude: Reiter `_page`, Kaufzeilen `_buy`, Schalter `_switches`, Hilfe `_hint`) |
| Bewohner | `fortress/resident.gd` (Zustände, Arbeit im Gebäude/draußen, Wege, Pause, Schaden) – Teilsysteme siehe unten, `resident_data.gd` (`look`: Eigenschaft → Körper), `hut.gd` (Zuhause, Kind des Wohnhauses `Building.home`); Körper und Wachausrüstung `assets/look/bewohner/` aus `tools/figur/bewohner_formen.py` + `gegner_bauen.gd` |
| Denken im Dorf | `fortress/ledger.gd` (Bilanz), `council.gd` (Dorfrat), `pleas.gd` + `ui/request_card.gd` (Bitten) |
| Bewusstsein der Bewohner | `fortress/resident_mind.gd` (`r.mind`: vier Botenstoffe, fünf Erinnerungen, Meinung über den Hüter, Beistand; `mood` und `loyalty` werden nur daraus berechnet, nie direkt setzen: `joy`, `hurt`, `relax`, `fear`, `rouse`, `soothe`, `remember`), `fortress/musings.gd` (`fortress.musings`: wer wann etwas sagt, nichts doppelt; zeigt `resident.shout`) mit Sätzen in `musing_data.gd` (neuer Anlass = Eintrag in `ResidentMind.KINDS` + `MusingData.LINES`), wer wen tröstet `life.to_comfort` |
| Waren | `goods.gd`; Händler `fortress/trader.gd`; Lager-Menü `ui/stock_panel.gd` |
| Licht, Dunkelheit, Look | `light_system.gd`, `darkness.gd` (oben Aschewelt `aschewelt.gdshader`: liest das fertige Bild, beleuchtet es neu, Feuerlicht läuft weich in Mondlicht aus; Orange gehört nur Feuer und Glut, Laternen und Fenster sind fahl; was dort sichtbar sein soll, muss undurchsichtig oder „scissor“ sein, Durchsichtiges danach mit `render_priority` MIN+2/3; Gruft: `darkness.gdshader`), `ash_map.gd` (Spuren, Wege, Verwehungen, Hausschatten), alle Gebäude aus Code gebacken (`tools/look/grundform.gd` Grundkörper, `baukasten.gd` Bausteine Holz + Gotik, `aschenbau.gd` alle Häuser, Brücken, Platten, Tor, Feuerstelle, Grabsteine; `_flach` = niedrige Form; Maßstab: Figur 1,85 m, Türen rund 2 m, volles Geschoss 2 m (`baukasten.gd` `geschoss`); Lichter, Rauch, Standfläche, Arbeitsplatz und Sitze hängen als `meta` am Mesh, `LookProp.building` liest sie), `day_night.gd`, `miniature.gd`, `ash_fall.gd`, `look/*` (Flammen und Laternen `look_prop.gd`, Übungsplatz und Stangen aus Code `holzbau.gd`), `shaders/*` (Akku sparen: `Config.power_save`/`eco()`) |
| Gebiet vor der Mauer | `zones/outland.gd` (große Karte: Auswürfeln, Pfade, Funde, Nachladen um den Helden, Spielstand), `look/wegmarken.gd` (Torschlucht, zehn Marken, Gebietstitel, Randschein), `zones/home_shrine.gd`, `zones/small_find.gd`; `forest.gd` (alle Bäume als Listen, gezeichnet nur rund um den Helden, Impostor `shaders/impostor.gdshader` aus `tools/impostor/`, Umriss `look/baum_umriss.gd` schreibt der Bäcker; Zustand eines Baums `step`, Arbeitsplatz `work_at`, Axttreffer `hit`, Axthiebe `look/axthieb.gd`; Fallrichtung `_free_dir` (nie in Gebäude); Umfallen `Sturz`, `_fall_one`; verdeckt ein Baum eine Figur? `hides`; Umriss für Held, Bewohner, Gegner hinter Baum, Gebäude, Mauer, Tor: `look/umriss.gd` `hidden`; Boden `nadelteppich.gdshader`), `rock_node.gd`, `resource_node.gd`. Wer auswürfelt oder Wegmarken verschiebt: `Run.MAP_V` erhöhen. Bewohner arbeiten nur im Hain (`zones/zone_defs.gd`, `zones.gd`) und an Hütten |
| Die Welt verschwindet | `zones/unmaking.gd` (`Unmaking.it`: Reihenfolge, verlorene Orte, Laternen, Gaben `GIFTS`, letzte Ernte, Spielstand; Feld „Meter hinter dem Rand“: `lost_at(p)` auf der CPU, dieselben Zahlen als Textur im `aschewelt.gdshader`), `zones/hold_lantern.gd` (Haken und Laterne je Marke), Karte `ui/unmaking_map.gd` + `unmaking_karte.gdshader` im `hearth_panel`. Wirkt eine Gabe? `Unmaking.holds("oak")`. Morgens `morning(day)` aus `fortress._clock_step`, Avatar-Nacht `main._on_siege_ended`. Wer draußen etwas aufstellt, prüft `lost_at < 0`. Bestes Dorf fürs Erbe: `save_game._keeper` |
| Ruine und Hüter | `zones/ruin.gd` (`Ruin.it`, Kind von `Unmaking`: bester Lauf `best()` → `Run.rival`, Platz `site()`/`way()` aus `Run.world_seed`, Aufbau in Heldennähe, Beute `spoils/gain/take`, Lernen `_learn`), `enemies/keeper.gd` (`Keeper`: Angriffe aus `Ruin.kit` + `FormPatterns` über `Combat.place`, `HexField.set_foe` = rote Vorwarnung, Körper `Burnt` = Heldenfigur mit `hueter.gdshader`), `enemies/shade.gd`, `ruine.gdshader` (bricht jedes Dorfhaus oben weg), Auswahl `levelup_panel.open_spoils`. Wer draußen etwas aufstellt, prüft auch `Ruin.covers(p)` |
| Endgame-Builds | `builds/build_data.gd` (`BuildData`: neun Teile `PARTS`, je Build `DEFS`: Skills, Combo, Gebäudeweg, Runen für Stab und Feuer, Talisman, Klinge, Rüstung, letzte Grenze), `builds/builds.gd` (`player.builds`: was ist da? `charm/sword/house/clad/whole`, Ziel, Klingen, gehobene Grenzen, Vertiefungen, Spielstand), je Build eine Kraft auf Grundlage `build_power.gd` (`pyre.gd`, `harvest.gd`, `cuts.gd`; Haken `struck`, `on_kill`, `guard`, `dawn`, `hauled`). Neuer Build = Eintrag in `DEFS` + Kraft in `Builds.POWERS` + Talisman (`late`) + Gebäudeweg. Das Ziel lenkt: Karten (`levelup_panel`), Runenträger (`siege`), Talisman vom Boss (`rune_drops`). Menü `ui/builds_page.gd` am Dorffeuer, Klingen in `talent_panel`. Vision `zones/vision.gd` (merkt Held, Zähler und Chronik als JSON, legt sie danach zurück; Gegner mit Meta `dream` geben nichts). Shader `schnitt`, `brandfleck` |
| Gruft (Dungeon) | `zones/gruft.gd` (Eingang `MOUTH`, Etagen weit weg bei `DEEP`, Gegner, Ankerfeuer, Heimweg, Tod, Spielstand), `look/gruft_bau.gd` (würfelt den Grundriss, baut Boden/Wände/Schächte/Kollision), `look/gruft_raum.gd` (die sieben Räume: Form, Licht, Einrichtung, Klang; welche je Etage: `Gruft.ROOMS`; Statuen aus `tools/look/gruft_statuen.tscn`, Klänge siehe `sounds/QUELLEN.md`), `look/glutportal.gd` (Portal), `ui/gruft_karte.gd` (durchsichtige Karte; Entdecktes steht in `GruftBau.seen`, Ziele in `Gruft.marks()`), `enemies/grabwaechter.gd`; Laternen-Stufe in `lantern.gd` + `fortress/crafting.gd` (`grind_lantern`). Unter Tage gilt `Lights.below` (Licht, Dunkelheit, Asche, Tag/Nacht). Werte `crypt_*`, `lantern_glass`, `rift_*`, `warden_*` |
| Orte zum Knien/Benutzen | `zones/ort.gd` (Klasse `Ort`, Gruppe „shrines“: Beschriftung, Reichweite, Dauer, `begun`/`stopped`/`done`); genutzt von Schrein, Gruft, Portal; Bedienung in `player.gd` |
| Wucht/Effekte | `impact_fx.gd`, `damage_number.gd`, `loot_drop.gd`, `shield_dome.gd`, Asche-Skills `skills/ash_fx.gd` + `ash_dome.gd` (Shader `asche_*`; Bell Toll = `AshFx.slam`), Wabenfeld am Boden `hex_field.gd` (`waben.gdshader`, gemeinsame Uhr `HexField.clock`), ausgelöst über `cast_indicator.gd` |
| Klang, große Momente | `sfx.gd` (Klänge, Tag- und Nachtmusik; drei Lagen `LAYERS` wachsen mit `tension` und setzen auf der Takt-Eins ein; `note()` = Ton im laufenden Akkord), `moments.gd` (Boss, Fall des Tors, erster Sonnenstrahl: Blick, Licht, Klang, `veil` blendet die Oberfläche aus), Herkunft der Dateien `sounds/QUELLEN.md` |
| UI allgemein | `hud.gd` (Kampf: ein Schriftzug zur Zeit `_big_y`, wartende Meldungen `_toast_on`, Menü-Reihe aus `UiStyle.fight`; obere Leiste `_draw_topbar`, Lebensbogen links am Helden `_draw_player_bars`), `ui/ui_style.gd` (Knopf-Stil „Glutlinie“: `dress`, `icon_button`, `panel`; gezeichnet von `ui/glut_box.gd`; Bilder in Menüs: `backdrop`, `picture`, `icon`, `price`, `section`; Gebäude `assets/ui/gebaeude`, Gesichter `assets/ui/koepfe` über `ResidentData.portrait`), `ui/worker_panel.gd`, `ui/tuning_panel.gd` (Werte-Menü), `ui/sound_panel.gd`, `sfx.gd` |
| Bildrate messen | `ui/perf_card.gd` (Karte nach jeder Belagerung, Knopf oben im Werte-Menü, `Config.perf_card`; hängt am `debug_overlay.gd`), automatische 3D-Auflösung `main._process` |
| Zeichen im Dorf, Dorfblick | `ui/village_signs.gd` (Zeichen, Ausweichen, Namen, Engpässe, Tippen; Bild und Aufgabe je Art in `BuildingData.SIGNS`), Zoomgrenze im Lager in `ui/zoom_buttons.gd` |
| Gebäude versetzen | `build_panel.move` (Vorschau) → `construction.move` → `building.take_down`, Bewohner bauen wie an einer Baustelle, `construction.site_work` → `building.settle`; Zustand „level > 0 und nicht built“ |
| Speichern | `save_game.gd` (Spielstand), `run.gd` (Erbe `user://aschen_erbe.json`) |
| Geführte erste Nacht | `first_night.gd` (`FirstNight`: Schritte, Gegner, Dorf aufwecken, innere Klasse `Hint` = Wort am Ort). Was die Oberfläche zeigt, fragt überall `FirstNight.on() / shows(teil) / row(i)`, wo gekniet werden darf `allows(ort)`, welche Lichter schon brennen `lit_at(pos)`. Start: `main_menu._first_night` (allererster Lauf oder Knopf), `Run.first` im Spielstand, `first_night` im Erbe. Erste Bitten danach: `Council.FIRST` |
| Chronik am Laufende | `chronicle.gd` (Mitschrift `Chronicle.book` im Spielstand über `Run.save_data`, Foto, Texte, Archiv `user://chronik/<Masken-Id>.json`), `ui/chronicle_page.gd` (gezeichnete Seite 1080×1920 = Bild zum Teilen, Shader `chronik_*`), `ui/chronicle_screen.gd` (Knöpfe, Teilen). Aufrufe: `siege.chronicle`, `combat`, `fortress.kill_resident`, `resident_mind`. Was nicht aufs Foto soll: Gruppe `no_photo` |
| Zahlen | `config.gd` (alle Werte, im Werte-Menü einstellbar) |

## Teilsysteme der drei großen Dorf-Dateien (20.12. aufgeteilt)
Je eigene Datei in `scripts/fortress/`, eine `RefCounted`-Klasse mit Verweis auf ihren Besitzer (`fort` bzw. `me`).
Aufruf von außen über das Feld des Besitzers, z. B. `fortress.construction.add_site(…)`, `r.haul.start_carry(q)`,
`b.staff.work_place(i)`; Konstanten/statische Funktionen über den Klassennamen (`BuildingData.NAMES`, `Defense.GATE_COSTS`).
`Fortress`, `Resident`, `Building` haben `class_name` (keine Preload-Konstanten mehr nötig).
- **Festung** (`fortress.X`): `transport` (Lager-Raum, Aufträge, wer trägt, Träger des Helden; Lagerplatz und Vorratslager: `fortress.store_near`), `construction` (Ausbau,
  Baugebiet/Viertel, Bauplatz prüfen (Gasse `BuildingData.LANE`, freie Sicht Tor–Feuer), `lanes.gd` = der Dorfweg, Laternen, `quarter.gd` = zusammengewachsene Häuser: Einrasten prüfen, Türen, Schnitt am Nachbarn, Torhaus, Treppenturm, Höfe, Baustellen, Umbau, Umgehen fester Häuser `avoid`), `labor` (Arbeit verteilen,
  Fundzonen, Freizeit-Pflicht, Eile), `life` (`VillageLife`: Stimmung, Gräber, Fest, Mahlzeiten, Häuser, Paare, Kinder),
  `growth` (Freischalten, Baumenü-Gruppen, Trupps), `defense` (Pfeile/Bögen, Tor ausbauen, Steg, Wachen, Glocke,
  Belagerung), `crafting` (Werkzeug, Schwert und Rüstung des Helden, Ausrüstung der Wachen von selbst, Techniken, Karren), `livestock` (Herde, Ställe, Schlachten,
  Tiersuche).
- **Bewohner** (`r.X`): `mind` (Innenleben), `duty` (Freizeit-Pflicht, Bitten, Gedanken), `fight` (Bogen, Steg/Wache, Hilfe, Fischer-Wache,
  Heiler), `routine` (Freizeit-Wahl `_choose_act`, Essen, Schlafen, Sitzplatz, Nachtarbeit, Ansporn), `haul` (Tragen,
  Träger des Helden, Bauen), `body` (Körper, Stufen-Aufsatz, Animation, Karren, Garbe, Wachausrüstung).
  Stufen: `rank()` (Proven ab Können `Config.proven_level`, Emberforged = `forged`), Glut-Ritual `duty.start_forge`, Knopf im `worker_panel`.
  Pilz-Wahn: `madness`/`digest` im Bewohner, Werte `shroom_*`, `altar_resident`. Feld-Bewegungen: `tools/figur/feld_backen.tscn`.
  Bleiben im Bewohner, weil Held/Gegner dieselbe Schnittstelle haben: `hit`, `take_damage`, `ally_*`, `_shield` usw.
- **Gebäude** (`b.X`): `BuildingData` (statisch: Namen, Rezepte, Waren, Kosten, Bilddateien, Fläche/Waben), `modeler`
  (3D-Modell, Ausstattung, Ställe, Mühle), `signs` (Schild, Engpass-/Waren-Symbole), `staff` (Rollen, Arbeits- und
  Sitzplätze), `farming` (Beete der Farm: Phase, Beet je Bauer, `FieldCrops` = Halme; Tiere im Stall), `beds` (Pilzbeete der
  Sammlerhütte, `resource_node.gd`; Aussehen aller Pilze: `look/mushrooms.gd`). `update_label`, `set_hover`, `work_spot`, `drop_spot`
  bleiben im Gebäude (gleiche Schnittstelle wie Hütte, Pfeilhaufen, Tor).

## Faustregeln
- Neue Spieltexte englisch, Antworten an Max deutsch. Gestrichenes ganz entfernen (auch Config-Werte, Spielstand-Felder
  mit Übergang für alte Stände in `save_game.gd`).
- Gebäude-Sonderfunktion per Stufe statt neuer Art (Werkstatt St. 2 = Schmiede, Kochstelle St. 2 = Wirtshaus und braut,
  Eisenmine St. 2 = Rennofen, Rinderstall/Schweinestall St. 2 = Gerbgrube, Kräutergarten St. 2 = mit Obstbäumen,
  Altar St. 2 = Kloster-Wirkung). Besetzen (−/+) nur im Gebäude-Menü; das Bewohner-Menü ist eine reine Liste.
- Diese Datei aktuell halten, wenn ein System dazukommt oder wegfällt.

## Prüfen (spart Zeit und Kontext)
Godot 4.7.2 nach `~/gd/godot` laden (GitHub-Release), einmal `~/gd/godot --headless --import`. Dann:
- `~/gd/godot --headless res://tools/pruefen/check.tscn` – Ladetest aller Skripte (Parse-Fehler), ~1 min.
  Nur bestimmte: `FILES="res://scripts/a.gd res://scripts/b.gd"`.
- `~/gd/godot --headless res://tools/pruefen/bauen.tscn` – jede Gebäudeart setzen und bis Stufe 3 bauen, ~1 min.
- `python3 tools/pruefen/config_check.py` – fehlende oder unbenutzte `Config`-Werte.
- `SCEN=D DAYS=3 TS=8 ~/gd/godot --headless res://tools/pruefen/sim.tscn` – Dorf-Simulation (Laufzeitfehler), ~5–8 min.
  `SIEGE=1` davor: mit Belagerungen (Steg, Wachen, Schützen).
- `~/gd/godot --headless res://tools/pruefen/speichern.tscn` – Dorf bauen, speichern, neu laden, vergleichen, ~2 min.
- Bilder: `xvfb-run -a -s "-screen 0 1280x720x24" ~/gd/godot --rendering-driver opengl3 --resolution 1280x720 <szene>`;
  vor `main.tscn` `Run.begin("bauern", "bach", 0, [])` + `Run.pending = "start"` setzen (sonst Startbildschirm).
`tools/` wird nicht exportiert (export_presets.cfg).
