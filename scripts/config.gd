## ZENTRALE SPIELWERTE – alle Zahlen zum Einstellen stehen hier.
## Wird als "Autoload" geladen und ist überall als `Config.<name>` erreichbar.
## Einheiten: Meter (m), Sekunden (s).
extends Node

# --- Hüter -----------------------------------------------------------------
var player_max_health := 100.0
# --- Talentbaum und Rüstung des Helden (Wunsch Max, 2.12.) ---
var talent_hp := 15.0              # Lebenskraft: maximales Leben je Rang
var talent_armor := 0.06           # Dicke Haut: weniger Schaden je Rang (Anteil)
var talent_regen := 0.3            # Zähes Fleisch: Leben pro Sekunde je Rang
var talent_damage := 0.06          # Wucht: mehr Schaden je Rang
var talent_haste := 0.05           # Flinke Hände: kürzere Angriffszeit je Rang
var talent_lifesteal := 2.0        # Blutdurst: Leben je besiegtem Gegner je Rang
var talent_wick := 20.0            # Langer Docht: s Laterne je Rang
var talent_potion := 0.25          # Heilkunde: Tränke heilen mehr je Rang
var talent_calm := 0.1             # Klarer Geist: Wahn-Zuwachs weniger je Rang
# Ausrüstung des Helden (Wunsch Max, achter Chat) – Zutaten je Teil in gear_data.gd
var gear_helm_hp := 25.0           # Helm (Kopf): maximales Leben
var gear_chest_hp := 35.0          # Kettenhemd (Torso): maximales Leben
var gear_legs_hp := 25.0           # Beinschienen (Beine): maximales Leben
var gear_sword_damage := 0.2       # Schwert (Waffe): mehr Schaden (Anteil)
var gear_gloves_haste := 0.08      # Lederhandschuhe: kürzere Angriffszeit (Anteil)
var gear_boots_speed := 0.1        # Lederstiefel: schneller laufen (Anteil)
var gear_craft_factor := 2.0       # ein Ausrüstungsteil dauert so viel länger als die übliche Ware der Werkstatt
# Ausrüstung für Patrouillen und Wachen (15. Chat, ersetzt die +50 % Leben der Patrouillen)
var watch_helm_hp := 20.0          # Wachhelm: + Leben
var watch_shield_block := 0.2      # Schild: so viel weniger Schaden (Anteil)
var watch_vest_hp := 25.0          # Lederwams: + Leben
var watch_drop_chance := 0.6       # stirbt der Träger, bleibt jedes Teil mit dieser Chance liegen
# Runen (Wunsch Max, zehnter Chat) – Runen und Wirkungen in rune_data.gd
var rune_drop_chance := 0.01       # Chance, dass ein besiegter Gegner eine häufige Rune fallen lässt
var rune_drop_mid_chance := 0.2    # … davon ist sie mittel statt häufig
var runestone_recharge_days := 5   # nach so vielen Tagen leuchtet ein geleerter Runenstein wieder
var runestone_time := 1.5          # s neben einem Runenstein stehen
var rune_gate_range := 12.0        # m: „nahe am Tor“ für Mauer/Wacht/Torwacht
var rune_ally_range := 10.0        # m: Verbündete in der Nähe (Hall, Hallruf)
var player_speed := 6.0            # m/s Laufgeschwindigkeit
var dash_speed := 20.0             # m/s während des Dashs
var dash_duration := 0.18          # s
var dash_cooldown := 0.6           # s bis zum nächsten Dash
var potions_enabled := true       # Tränke: kommen mit dem Alchemisten (Wunsch Max, achter Chat), vorher keine
var talent_shine := 0.1            # Talent „Heller Schein“: Laternen-Lichtkreis +10 % je Rang (ersetzt „Heilkunde“, solange es keine Tränke gibt)
var potions_start := 3
var potion_heal := 40.0
var carry_capacity := 6            # Trage: Einheiten (v0.1: 15 – sammeln sollen jetzt die Bewohner)
var death_time_loss := 60.0        # s, die beim Tod vergehen
var respawn_delay := 2.5           # s Todesbildschirm, bevor er am Feuer erscheint
var respawn_protection := 3.0      # s unverwundbar nach dem Wiedererscheinen
var fire_heal_per_second := 10.0   # am Feuer heilt der Hüter langsam
var potions_refill_at_fire := true # am Feuer werden die Tränke wieder aufgefüllt

# --- Laterne ---------------------------------------------------------------
var lantern_burn_time := 180.0     # s volle Brenndauer
var lantern_radius_max := 5.0      # m (fünfzehnter Chat, Max: „nicht so weit“ – vorher 8)
var lantern_radius_min := 1.5      # m (vorher 2)
var lantern_refill_seconds := 3.0  # s am Feuer von leer bis voll
var dark_damage_bonus := 0.5       # +50 % Gegnerschaden außerhalb des Lichts

# --- Feuer & Festung -------------------------------------------------------
var fire_wood_start := 20
var fire_seconds_per_wood := 20.0
var fire_light_radius := 10.0      # m Lichtkreis des Feuers
var fire_refill_range := 3.5       # m – so nah ran, um die Laterne aufzufüllen
var hero_bar_width := 6.0         # 25. Chat: Breite der Leben-/Laternen-Leiste am Helden in Pixeln (vorher 11; Wahn = 65 % davon, vorher 7)
var range_ring_alpha := 0.06       # Deckkraft der Radius-Kreise um Feuer/Fackeln/Türme (23. Chat: 0,35/0,25 → 0,06; 0 = aus)
var food_start := 25               # Getreide der Vorhut (Etappe 5: Getreide muss erst zu Brei gekocht werden)
var food_seconds_per_person := 300.0 # 1 Nahrung pro Bewohner und Tag (Etappe 5, vorher 75)
var residents_start := 4          # Vorhut: 3 Arbeiter + Zimmermann (Etappe 5, vorher 7)
var survivor_interval := 120.0     # s – so oft findet ein Überlebender das Licht (+1 Bewohner) – erst wenn alle Trupps da sind
var survivor_min_food := 3         # nur wenn mindestens so viel Nahrung da ist
var scrapyard_seconds_per_wood := 45.0   # Trümmerhof
var mushroom_seconds_per_food := 30.0  # Pilzkeller (v0.1: 40)
var starve_seconds := 30.0         # ohne Nahrung stirbt alle 30 s ein Bewohner
var vital_reserve := 5            # Holz und Nahrung: darunter darf nichts verbraucht werden (nur Feuer und Essen)
var wood_cap := 60                 # so viel Holz passt ohne Vorratslager ins Lager (Etappe 5, vorher 30)
var food_cap := 400                 # Nahrung (Etappe 5: die Trupps bringen ~390 Getreide, vorher 25)
var storehouse_bonus := 30         # Vorratslager: +30 auf Holz, Stein und Nahrung je Stufe
var cost_storehouse := 5           # Baukosten in Holz
var cost_scrapyard := 8
var cost_mushroom := 8
var cost_tower := 10
var cost_workshop := 8             # Werkstatt (baut Bögen)
var cost_carts := 10               # Karrenschuppen: je Stufe ein Karren (v0.3)
# --- Gebäude der Stufe 1 (Etappe 5 der Mauer) ---
var cost_woodcutter := 6           # Holzfällerhütte: Arbeiter fällen Bäume in der Nähe
var cost_gatherer := 6             # Sammlerhütte: Arbeiter sammeln Pilze in der Nähe
var cost_shelter := 8              # Unterstand: Schlafplätze für Bewohner ohne eigenes Haus
var cost_kitchen := 5              # Kochstelle: kocht Getreide zu Brei
var kitchen_seconds := 20.0        # s pro Brei und Arbeiter (1 Getreide -> 1 Brei = Essen für 1 Bewohner und Tag)
var tree_wild_seed := 900.0        # s – im Schnitt so lange, bis ein gefällter Baum von selbst wieder austreibt (3 Tage)
var tree_wild_slow := 2.0          # … und er wächst dann so viel langsamer als ein gepflanzter Setzling (2 Tage)
var replant_wood := 5              # Försterei: je so viel gefälltes Holz wird ein Baumstumpf neu bepflanzt
var tree_regrow := 300.0           # s, bis ein Setzling wieder ein fällbarer Baum ist (1 Spieltag; Wunsch Max 4.12., vorher 2)
var mushroom_farm_factor := 4.0    # Pilzzucht: Pilzstellen um die Hütte wachsen so viel schneller nach (elfter Chat: 3 → 4)
var mushroom_farm_yield := 5       # Pilzzucht: so viel Nahrung je Stelle (sonst food_per_node = 3)
var hut_radius := 16.0             # m – so weit gehen Holzfäller/Sammler von ihrer Hütte weg (nur hinter der Mauer)
var shelter_beds := 4              # Schlafplätze je Unterstand
var fire_places := 6               # Wohnplätze am Lagerfeuer (15. Chat: Bewohner nach Wohnplätzen statt Ausbaustufe)
var hut_places := 2                # Wohnplätze je eigenem Haus (ein Paar; Kinder kommen dazu)
var residents_max := 120           # Sicherheitsgrenze für die Leistung am Handy (getestet: 120 Träger, Ø 67 FPS)
# --- Stufe 2: Felder (Etappe 6 der Mauer) ---
var field_cells_default := Vector2i(4, 3)   # neues Feld: so viele Rasterfelder (je 2 × 2 m) breit × lang
var field_cells_min := 2           # Feld: mindestens so viele Rasterfelder je Seite (2 × 2 nur als kleinstes)
var field_cells_max := 6           # … höchstens so viele
var field_cells_per_farmer := 6    # je so viele Rasterfelder ein Bauer (mindestens 1, höchstens 4)
var field_wood_per_cells := 4      # Feld kostet 1 Holz (Zaun, Pflöcke) je so viele Rasterfelder
var field_plow_seconds := 5.0      # s Arbeit je Rasterfeld beim Anlegen (umgraben, ohne Pflug)
var field_sow_seconds := 6.0       # s Arbeit je Rasterfeld beim Säen (braucht 1 Saatgut)
var field_grow_seconds := 600.0    # s, bis gesätes Getreide reif ist (2 Tage, wächst auch nachts)
var field_harvest_seconds := 8.0   # s Arbeit je Rasterfeld beim Ernten
var field_yield := 3               # Garben je Rasterfeld (1 Saatgut -> 3 Garben: 1/3 muss Saatgut bleiben)
var cost_barn := 10                # Scheune: drischt Garben zu Getreide (bzw. Saatgut)
var barn_seconds := 5.0            # s pro Garbe und Arbeiter
var cost_granary := 8              # Kornspeicher: mehr Platz für Getreide und Saatgut
var grain_cap := 150               # so viel Getreide (und extra so viel Saatgut) passt ohne Kornspeicher ins Lager
var granary_bonus := 150           # Kornspeicher: + so viel je Stufe
var cost_garden := 4               # Hausgarten: Gemüse ohne Saatgut
var garden_seconds := 40.0         # s pro Gemüse und Arbeiter
# --- Stufe 3: Vieh (Etappe 7 der Mauer) ---
var cost_meadow_per_cells := 4     # Wiese kostet 1 Holz (Zaun) je so viele Rasterfelder
var meadow_grow_seconds := 300.0   # s, bis gemähtes Gras wieder schnittreif ist (1 Tag, wächst von selbst nach)
var meadow_mow_seconds := 4.0      # s Arbeit je Rasterfeld beim Mähen
var meadow_yield := 1              # Heu je Rasterfeld und Schnitt
var meadow_cells_per_mower := 8    # je so viele Rasterfelder ein Mäher (1–4)
var hay_cap := 120                 # so viel Heu passt ins Lager
var cost_cattle := 10              # Rinderstall: Holz (+ Lehm)
var cost_cattle_clay := 4
var cost_pigsty := 6               # Schweinestall: Holz (+ Lehm)
var cost_pigsty_clay := 2
var cost_henhouse := 5             # Hühnerstall: Holz
var cost_claypit := 4              # Lehmgrube: Holz
var claypit_seconds := 30.0        # s pro Lehm und Arbeiter
var clay_cap := 60                 # Lehmgrube ruht, wenn so viel Lehm im Lager liegt
var stall_cattle := 4              # Plätze im Rinderstall je Stufe (Ochsen und Kühe)
var stall_pigs := 4                # Plätze im Schweinestall je Stufe
var stall_hens := 8                # Plätze im Hühnerstall je Stufe
var hay_cattle := 2.0              # Heu je Rind und Tag
var hay_pig := 1.0                 # Heu je Schwein und Tag (Hühner picken selbst)
var milk_per_cow := 2.0            # Milch je Kuh und Tag (mit Melker; vorher 3)
var eggs_per_hen := 0.5            # Eier je Huhn und Tag (mit Hühnermagd)
var mist_cattle := 1.0             # Mist je Rind und Tag
var mist_pig := 0.5                # Mist je Schwein und Tag
var field_mist_bonus := 2          # gedüngtes Rasterfeld: so viele Garben mehr
var plow_factor := 0.5             # Ochsen + Pflug: Anlegen und Säen dauern nur so lange (×)
var breed_cattle_chance := 0.25    # je Nacht: Kalb, wenn Kuh + Ochse satt im Stall stehen und Platz ist
var breed_pig_chance := 0.5        # je Nacht: Ferkel, wenn 2 Schweine satt im Stall stehen
var breed_hen_chance := 0.5        # je Nacht: Küken, wenn 2 Hühner im Stall sind
var meat_cattle := 10              # Fleisch beim Schlachten
var meat_pig := 8
var meat_hen := 1
# --- Stufe 4: Brot und Bier (Etappe 8 der Mauer). Brennholz ist der Engpass. ---
var bakery_seconds := 30.0         # Backhaus: s je Backgang (mit Handmühle: 2 Getreide + 1 Holz -> 3 Brot)
var bakery_grain := 2
var bakery_wood := 1
var bakery_bread := 3
var brewery_seconds := 40.0        # Brauerei: s je Sud (2 Getreide + 1 Holz -> 2 Bier)
var brewery_grain := 2
var brewery_wood := 1
var brewery_beer := 2
var beer_mood := 5.0               # ein Bier zum Essen hebt die Stimmung so viel
var cost_bakery := 10              # Backhaus: Holz (+ Stein für den Ofen)
var cost_bakery_stone := 4
var cost_brewery := 12             # Brauerei: Holz (+ Lehm)
var cost_brewery_clay := 3
# --- Stufe 5: Werkzeug und Bau (Etappe 8 der Mauer). Eisenerz und Holzkohle sind der Engpass. ---
var sawmill_seconds := 20.0        # Zimmerei: s je 1 Holz -> 2 Bretter
var sawmill_boards := 2
var charcoal_seconds := 30.0       # Köhlerei: s je 3 Holz -> 2 Holzkohle
var charcoal_wood := 3
var charcoal_out := 2
var mine_seconds := 40.0           # Mine: s je 1 Eisenerz und Arbeiter (nur an der Mauer – das Erz liegt im Fels darunter)
var smelter_seconds := 40.0        # Rennofen: s je 2 Eisenerz + 2 Holzkohle -> 1 Eisen
var smelter_ore := 2
var smelter_coal := 2
var smithy_seconds := 45.0         # Schmiede: s je 1 Eisen + 1 Holzkohle -> 1 Werkzeug
var smithy_coal := 1
var tools_target := 10             # Schmiede ruht, wenn so viel Werkzeug im Lager liegt (+1 je 5 Bewohner)
var timber_beds := 6               # Fachwerkhaus: Betten je Stufe
var timber_mood := 5.0             # Stimmung für die, die im Fachwerkhaus wohnen
var cost_sawmill := 10             # Zimmerei: Holz (+ Stein)
var cost_sawmill_stone := 2
var cost_charcoal := 6             # Köhlerei: Holz (+ Lehm)
var cost_charcoal_clay := 4
var cost_mine := 8                 # Mine: Holz (Stützbalken) + Bretter
var cost_mine_boards := 4
var cost_smelter_stone := 8        # Rennofen: Stein + Lehm (+ wenig Holz)
var cost_smelter_clay := 6
var cost_smelter := 2
var cost_smithy := 8               # Schmiede: Holz + Stein + Bretter
var cost_smithy_stone := 6
var cost_smithy_boards := 6
var cost_timber := 6               # Fachwerkhaus: Holz + Lehm + Bretter
var cost_timber_clay := 8
var cost_timber_boards := 10
var mine_max_z := -6.0             # Mine: muss bis an den Fels unter der Mauer reichen (z kleiner als das)
var good_cap := 60                 # Lagergrenze für Brot, Bier, Bretter, Holzkohle, Eisenerz, Eisen (je Gut)
# --- Stufe 6: Vorrat und Textil (Etappe 9 der Mauer). Salz ist der Engpass (haltbare Vorräte). ---
var spoil_per_day := 0.1           # so viel von Fleisch, Milch und Fisch verdirbt je Tag im Lager (Anteil)
var butcher_seconds := 60.0        # Schlachter: s je geschlachtetem Tier (nur Tiere über dem Zuchtbestand)
var butcher_keep := 2              # so viele Tiere je Art behält der Schlachter für die Zucht (Rinder: 2 Kühe + 2 Ochsen)
var smokehouse_seconds := 30.0     # Räucherkammer: 2 Fleisch + 1 Salz + 1 Holz -> 2 Räucherfleisch
var dairy_seconds := 30.0          # Milchkammer: 3 Milch + 1 Salz -> 2 Käse
var saltworks_seconds := 30.0      # Salzsiederei (an der Solequelle): 2 Holz -> 2 Salz
var weaver_seconds := 40.0         # Weberei: 2 Flachs oder 2 Wolle -> 1 Stoff
var flax_grow_seconds := 600.0     # Flachsfeld: wächst in 2 Tagen nach (von selbst, wie Gras)
var flax_yield := 1                # Flachs je Rasterfeld und Ernte
var wool_per_sheep := 1.0          # Wolle je Schaf und Tag (mit Schäfer)
var hay_sheep := 1.0               # Heu je Schaf und Tag
var stall_sheep := 6               # Plätze im Schafstall je Stufe
var breed_sheep_chance := 0.5      # je Nacht: Lamm, wenn 2 Schafe satt im Stall stehen
var sheep_arrive := 4              # so viele Schafe bringt ein Hirte, wenn der erste Schafstall steht
var meat_sheep := 6
var hides_cattle := 2              # Häute beim Schlachten (Schlachter)
var hides_small := 1               # Schwein, Schaf
var cloth_per_resident := 0.1      # Stoff je Bewohner und Tag für Kleidung (Stimmung, wenn genug da ist)
var leather_per_resident := 0.05   # Leder je Bewohner und Tag für Schuhe
var clothes_mood := 4.0            # gut gekleidet: Stimmung (Stoff und Leder je die Hälfte)
var cost_butcher := 10
var cost_butcher_stone := 2
var cost_smokehouse := 6
var cost_smokehouse_clay := 4
var cost_dairy := 8
var cost_dairy_stone := 2
var cost_sheepfold := 8
var cost_flax_per_cells := 4       # Flachsfeld: 1 Holz je so viele Rasterfelder
var cost_weaver := 8
var cost_weaver_boards := 4
var cost_saltworks := 6
var cost_saltworks_stone := 4
# --- Stufe 7: Mühle und Gemeinschaft (Etappe 9 der Mauer). Mühlsteine sind der Engpass. ---
var quarry_seconds := 30.0         # Steinbruch (an der Mauer): s je Stein und Arbeiter
var millstone_stone := 6           # Steinbruch: so viel Stein wird zu einem Mühlstein (solange einer gebraucht wird)
var mill_seconds := 20.0           # Wassermühle (am Bach): 2 Getreide -> 3 Mehl
var mill_flour := 3
var bakery_flour_bread := 4        # Backhaus mit Mehl: 2 Mehl + 1 Holz -> 4 Brot (schneller, siehe bakery_flour_factor)
var bakery_flour_factor := 0.6     # Backhaus mit Mehl: Backgang dauert nur so lange (×)
var tannery_seconds := 40.0        # Gerberei: 2 Häute + 1 Salz -> 2 Leder
var apiary_seconds := 60.0         # Imkerei: s je Honig
var church_mood := 8.0             # Kirche: Stimmung für alle (+2 je weitere Stufe), Trauer vergeht doppelt so schnell
var commons_bonus := 150           # Gemeinschaftslager: so viel mehr Platz für alles je Stufe
var variety_free := 3              # Vielfalt: ab so vielen Sorten Essen im Lager gibt es Stimmung …
var variety_mood := 1.5            # … je weitere Sorte (höchstens variety_max)
var variety_max := 9.0
# Abwechslung (Wunsch Max, neunter Chat) – ersetzt die Vielfalt im Lager: jeder Bewohner merkt sich seine letzten
# Mahlzeiten; ab diet_free + 1 verschiedenen Sorten darin wird er schneller und zufriedener.
var diet_meals := 5                # so viele Mahlzeiten merkt er sich
var diet_free := 2                 # ab der 3. Sorte gibt es …
var diet_speed := 0.05             # … je Sorte so viel schneller (3 Sorten +5 %, 5 Sorten +15 %)
var diet_mood := 2.0               # … und so viel Stimmung
var veg_heal := 5.0                # Gemüse heilt so viel Leben je Portion
var milk_child_boost := 60.0       # Milch: Kinder wachsen je Portion so viele s schneller
var honey_mood := 3.0              # Honig: Stimmung je Portion
var cost_quarry := 8
var cost_mill := 10                # Wassermühle: Holz + Bretter + Mühlsteine
var cost_mill_boards := 8
var cost_mill_stones := 2
var cost_tannery := 8
var cost_tannery_clay := 4
var cost_apiary := 4
var cost_apiary_boards := 2
var cost_church := 10              # Kirche: Holz + Stein + Bretter + Stoff
var cost_church_stone := 24
var cost_church_boards := 10
var cost_church_cloth := 4
var cost_commons := 10             # Gemeinschaftslager: Holz + Stein + Bretter
var cost_commons_stone := 12
var cost_commons_boards := 10
# --- Stufe 8: Vollversorgt (Etappe 10, zweiter Teil). Ziel: vielfältiges Essen, Vorräte gegen Missernten. ---
var orchard_seconds := 50.0        # Obstgarten: s je Ernte und Arbeiter
var orchard_fruit := 2             # Obst je Ernte
var fishpond_seconds := 40.0       # Fischteich: s je Fang und Arbeiter
var fishpond_fish := 2             # Fisch je Fang
var pottery_seconds := 40.0        # Töpferei: 2 Lehm + 1 Holz -> 2 Töpfe
var pots_per_resident := 0.5       # Töpfe: so viele je Bewohner schützen die Vorräte voll …
var pots_spoil_cut := 0.6          # … dann verdirbt so viel weniger (× 0,4)
var pots_break_per_resident := 0.03   # Töpfe, die je Bewohner und Tag zerbrechen
var feast_food := 40               # Dorffest: so viel Nahrung wird aufgetischt …
var feast_beer := 10               # … und so viel Bier
var feast_mood := 12.0             # Dorffest: Stimmung für alle …
var feast_days := 1.5              # … so viele Tage lang
var feast_cooldown_days := 3.0     # frühestens nach so vielen Tagen wieder ein Fest
var cost_orchard := 10             # Obstgarten: Holz + Bretter
var cost_orchard_boards := 4
var cost_fishpond := 6             # Fischteich: Holz + Stein
var cost_fishpond_stone := 6
var cost_pottery := 8              # Töpferei: Holz + Lehm + Stein
var cost_pottery_clay := 4
var cost_pottery_stone := 2
var cost_festground := 12          # Festplatz: Holz + Bretter + Stoff (Wimpel)
var cost_festground_boards := 6
var cost_festground_cloth := 4
# --- Alchemist und Hund (Wunsch Max, achter Chat) ---
var herbgarden_seconds := 40.0     # Kräutergarten: s je Ernte und Arbeiter …
var herbgarden_herbs := 2          # … so viele Heilkräuter
var alchemist_seconds := 45.0      # Alchemist: s je Trank
var alchemist_herbs := 2           # Heiltrank aus so vielen Heilkräutern …
var alchemist_mushrooms := 1       # … und Pilzen
var potion_stock_target := 8       # so viele Tränke hält der Alchemist im Lager vorrätig
# 22. Chat: weitere Trank-Sorten für den Held (Alchemist) und Heiltränke für Patrouillen/Wachen
var special_potion_stock := 3      # so viele Honig-/Licht-/Kampftränke je Sorte hält der Alchemist vorrätig
var special_potions_max := 2       # so viele trägt der Held je Sorte (Heiltränke: wie bisher)
var honey_potion_honey := 2        # Honigtrank: Honig je Trank (+ Heilkräuter)
var honey_potion_heal := 80.0      # Honigtrank: heilt so viel insgesamt …
var honey_potion_seconds := 20.0   # … verteilt über so viele Sekunden
var light_potion_coal := 2         # Lichttrank: Holzkohle je Trank (+ Heilkräuter)
var light_potion_mult := 1.5       # Lichttrank: Laterne so viel größer …
var light_potion_seconds := 60.0   # … für so viele Sekunden
var fury_potion_beer := 2          # Kampftrank: Bier je Trank (+ Heilkräuter)
var fury_potion_dmg := 0.3         # Kampftrank: +30 % Schaden …
var fury_potion_seconds := 30.0    # … für so viele Sekunden
var resident_potion_heal := 0.6    # Patrouille/Wache trinkt unter patrol_flee_hp einen Heiltrank: heilt diesen Anteil des Lebens
var resident_potion_cd := 20.0     # s, bis derselbe Bewohner wieder einen Trank nimmt
var cost_herbgarden := 6           # Kräutergarten: Holz
var cost_alchemist := 8            # Alchemist: Holz + Stein + Lehm
var cost_alchemist_stone := 4
var cost_alchemist_clay := 3
var cost_doghouse := 5             # Hundehütte: Holz
# Friedhof (elfter Chat, Wunsch Max): ab Ausbaustufe 2, Gräber ziehen hierher, Trauernde besuchen das Grab
var cost_cemetery := 6              # Holz
var cost_cemetery_stone := 4
var cemetery_graves := 12           # Gräber je Stufe
var cemetery_grief := 0.5           # Trauer vergeht für alle so viel schneller (+50 %)
# Totengräber (21. Chat, Wunsch Max): 1 Platz am Friedhof – bestattet Verstorbene und pflegt die Gräber
var gravedigger_grief := 0.5        # gepflegter Friedhof: Trauer vergeht zusätzlich so viel schneller
var burial_seconds := 25.0          # s Arbeit je Bestattung (Grab ausheben, zuschaufeln)
var burial_grief := 45.0            # Trauerfeier: so viele s Trauer weniger für alle Trauernden
var burial_mood := 3.0              # Trauerfeier: Stimmung für alle
var grave_visit_grief := 60.0       # Grabbesuch: so viele s Trauer weniger …
var grave_visit_mood := 4.0         # … und Stimmung +
# Patrouillen (elfter Chat, Wunsch Max): Wachstube ab Ausbaustufe 3, laufen nur draußen vor der Mauer
var cost_guardhouse := 10           # Holz
var cost_guardhouse_stone := 4
var patrol_per_level := 2           # Plätze je Stufe der Wachstube
# Heilerstube (27. Chat, Wunsch Max): bildet Bewohner zu Heilern aus; sie laufen mit der Patrouille und heilen
var cost_infirmary := 10            # Holz
var cost_infirmary_stone := 4
var healer_places := 2              # Heiler je Stufe
var healer_train := 1               # so weit (Stufe „Heilen“) wird erst in der Heilerstube geübt, dann geht er los
var healer_amount := 6.0            # Leben je Heilung (+15 % je Stufe „Heilen“)
var healer_interval := 2.0          # s zwischen zwei Heilungen
var healer_range := 3.0             # m – so nah muss er am Verletzten sein
var healer_seek := 14.0             # m – so weit sucht er Verletzte (läuft hin)
var healer_follow := 3.0            # m – so dicht folgt er der Patrouille
var patrol_sight := 12.0            # m: so weit sehen sie Gegner
var patrol_spear_damage := 5.0      # Speerstich (× Kampftraining)
var patrol_stab_interval := 1.6     # s zwischen zwei Stichen (× Angriffstempo)
var patrol_combat_max := 8          # Patrouillen lernen weiter als andere (sonst combat_max)
var patrol_train := 0.25            # Kampf-Übung je s auf Patrouille (Anteil echter Übung)
var patrol_wait := 3.0              # s Halt an jedem Wegpunkt
var patrol_flee_hp := 0.4           # darunter brechen sie ab und gehen heim
var patrol_min_combat := 2.0        # Ausbildung: erst ab dieser Kampf-Stufe geht er hinaus (vorher Übungsplatz)
var patrol_engage_hp := 20.0        # Nahkampf nur gegen Gegner bis so viel Leben je Patrouille in der Nähe (sonst Abstand + Bogen)
var patrol_keep_away := 7.0         # m Abstand zu starken Gegnern
var patrol_heal_first := 0.9        # verletzt heimgekommen: erst ab so viel Leben wieder hinaus
var dog_warning := 5.0             # s: so lange vor einer Belagerung bellt der Hund (neunter Chat: vorher 15)
# --- Können (Wunsch Max): Bewohner werden in dem, was sie tun, langsam besser ---
# --- Miniatur-Look (Wunsch Max): Mitte scharf, Rand unscharf ---
var miniature := true
var blender_models := true          # 27. Chat: Blender-Modelle (Held „Laternenträger“, Verlorener „Aschekoloss“, Kiste „verkohlt“); false = alte Formen
var miniature_blur := 9.0          # Unschärfe oben und unten (Bildpunkte; Tilt-Shift-Optik, vorher 7 rundum)
var miniature_dark := 0.75         # so dunkel wird der unscharfe Rand (0 = gar nicht, 1 = schwarz)
var miniature_wave := 1.0          # Wabern bei vollem Wahnsinn (beginnt ab Wahnsinn 20, 0 = nie)
var miniature_inner := 0.1         # halbe Höhe des scharfen Streifens (Anteil der Bildhöhe)
var miniature_soft := 0.3          # Übergang: so weit (Bildhöhe) nimmt die Unschärfe oben/unten zu
var skill_xp_base := 90.0          # s Übung für Stufe 1; Stufe n braucht base × (1 + 2 + … + n) s (Stufe 5: 1350 s)
var skill_bonus := 0.1             # je Stufe so viel schneller (+10 %)
var skill_max := 5
var carry_skill_speed := 0.04      # 16. Chat: Übung im Tragen macht nur so viel schneller je Stufe (vorher 10 %, Träger waren bis +50 % schneller)
var trait_fast := 1.15             # 16. Chat: Eigenschaft „Flink“ läuft so viel schneller (vorher 1,3)
var combat_xp_per_shot := 3.0      # Kampf-Übung je Schuss (wie 3 s Training am Übungsplatz)
# --- Eigener Garten am Haus (Wunsch Max, ersetzt den Hausgarten als Gebäude) ---
var home_garden_build_time := 20.0 # s Arbeit, bis der Garten angelegt ist
var home_garden_seconds := 300.0   # s, bis ein Gemüse reif ist (1 am Tag; Balancing 30.11., vorher 150)
var home_garden_max := 2           # so viel reifes Gemüse hält ein Garten (vorher 3)
# --- Zuzug (Wunsch Max: mehr Bewohner) ---
var survivor_inn_bonus := 0.5      # Gasthaus: Überlebende kommen je Stufe um so viel öfter (+50 %)
var cart_capacity := 15            # so viel passt auf einen Karren
var cart_speed := 2.2              # m/s mit Karren (etwas langsamer als zu Fuß)
var cart_job_min := 6             # Karren im Lager (Wunsch Max): ab so viel Ware fährt ein Karren statt eines Trägers
var cart_ox_factor := 1.3          # mit Ochsen im Dorf fährt der Karren so viel schneller (Ochsenkarren)
var site_carry_prio := 1.8         # Vorrang für Baumaterial (vorher 1,2 – Baustellen warteten zu lange)
var cart_min_load := 4             # erst ab so viel Vorrat fährt ein Karren zu einem Lagerplatz
var depot_cap := 20                # so viel passt je Rohstoff auf einen Lagerplatz an der Fackel
var bow_craft_seconds := 60.0      # s pro Bogen und Bewohner in der Werkstatt
var bow_wood_cost := 4             # Holz pro Bogen
var resident_bow_damage := 5.0     # Bewohner mit Bogen: Schaden pro Pfeil
var resident_bow_interval := 2.5   # s zwischen zwei Schüssen (neunter Chat: langsamer, vorher 1,8)
var resident_bow_range := 10.0     # m
# Pfeile (Wunsch Max, neunter Chat): Turm, Mauer-Schützen und Bewohner draußen verbrauchen 1 Pfeil je Schuss
# (der Held nicht). Ohne Pfeile werfen sie Steine. Ein Teil der Pfeile bleibt liegen und wird eingesammelt.
var arrows_per_wood := 10          # Werkstatt: so viele Pfeile aus 1 Holz …
var arrow_craft_seconds := 20.0    # … in so vielen Sekunden (je Arbeiter)
var arrow_stock_target := 300      # so viele Pfeile hält der Bogner vorrätig, dann ruht er
var arrow_recover := 0.4           # Anteil der verschossenen Pfeile, der wieder eingesammelt werden kann
var arrow_carry := 30              # so viele Pfeile trägt ein Bewohner auf einmal vom Haufen ins Lager
var help_range := 10.0             # m: so nah müssen Bewohner sein, um einem Angegriffenen zu helfen (zehnter Chat)
var help_max := 4                  # so viele helfen höchstens gegen einen Gegner
var help_time := 20.0              # s: so lange helfen sie höchstens, dann geht's zurück an die Arbeit
var help_flee_hp := 0.4            # Helfer fliehen erst, wenn ihr Leben unter diesen Anteil fällt
var help_melee_interval := 1.6     # s zwischen zwei Stichen/Schlägen (× Angriffstempo der Übung)
var fist_damage := 1.5             # Schaden mit den Fäusten
var dagger_damage := 4.0           # Schaden mit dem Steindolch
var dagger_chance := 0.3           # Chance, in der Freizeit am Dolch zu arbeiten (solange er keinen hat)
var dagger_carve_time := 20.0      # s zum Schnitzen
var dagger_rock_range := 25.0      # m: ohne Steinzone sucht er einen Felsen so nah vor dem Tor
var arrow_detour := 4.0            # m Umweg, den ein Bewohner unterwegs für einen Pfeilhaufen macht (beiläufig einsammeln)
var arrow_return_at := 10          # eingesammelte Pfeile: ab so vielen bringt er sie extra zum Lagerplatz (sonst nebenbei, elfter Chat)
var arrows_start := 60             # Pfeile der Vorhut (damit der Turm vor dem Hauptzug nicht leer ist)
var arrows_old_save := 150         # ältere Spielstände mit Wachturm bekommen einmalig so viele
var stone_throw_damage := 0.5      # ohne Pfeile: Steinwurf macht so viel vom Schaden …
var stone_throw_range := 0.6       # … und reicht so weit wie ein Schuss (Anteil)
var tower_range := 14.0            # m – Wachturm schießt auf Gegner in dieser Nähe
var tower_damage := 6.0
var tower_interval := 1.5          # s zwischen zwei Schüssen

# Gebäude-Stufen (v0.2): Stufe 2 und 3 kosten so viel Holz
var upgrade_cost_2 := 10
var upgrade_cost_3 := 16
var tower_damage_per_level := 0.5  # Wachturm: +50 % Schaden je Stufe
var tower_range_per_level := 3.0   # m mehr Reichweite je Stufe
var tower_interval_per_level := 0.8 # Schussabstand × 0,8 je Stufe (schneller)
var tower_climb_range := 5.0       # m mehr Reichweite, wenn der Hüter auf dem Turm steht
var tower_climb_range_per_level := 2.0  # m zusätzlich je Turmstufe über 1
var outpost_climb_range := 4.0      # 21. Chat: m mehr Reichweite oben auf einem kleinen Wachturm draußen
var wallwalk_climb_range := 5.0     # 22. Chat: m mehr Reichweite für den Hüter oben auf dem Wehrgang
var wallwalk_posts := 12           # 22. Chat: so viele Schützen-Posten hat der Wehrgang (zusätzlich zum Wachturm)
var wallwalk_cam_x := 4.0          # 22. Chat: Kamera auf dem Wehrgang etwas nach Osten (gleicht den Iso-Blick aus)
var wallwalk_range_bonus := 3.0    # 22. Chat: m mehr Reichweite für Schützen auf dem Wehrgang (Höhe)
var tower_lantern_mult := 1.5       # 21. Chat: Weitblick – Laternenkreis des Helden oben auf einem Turm so viel größer

# --- Sammeln ----------------------------------------------------------------
var gather_seconds := 1.2          # s pro Einheit, solange man neben der Fundstelle steht (v0.1: 0,6)
var gather_range := 2.0            # m
var tree_wood := 40                # Holz pro Baum (Balancing 30.11., vorher 100) – jeder Baum ist fällbar, wächst aber nicht nach
var rock_stone := 6                # Stein pro Felsen (vorher 10)
var rock_regrow := 600.0           # s, bis ein abgebauter Felsen wieder da ist
var stone_cap := 40                # so viel Stein passt ins Lager (Vorratslager: +storehouse_bonus je Stufe)
var stone_start := 8               # Etappe 4: die Vorhut bringt etwas Stein mit (für Wachturm und Ruinen; vorher 0)
# --- Waren (Etappe 2 der Mauer) ---
var tools_start := 5               # Werkzeug der Vorhut (Äxte, Säge, Hammer)
var herbs_start := 5               # Heilkräuter, Verbände
var seed_start := 20               # Saatgut der Vorhut – für ein erstes kleines Feld (Max: ohne geht es nicht los)
var tool_units_per_tool := 120     # so viele Einheiten (gesammelt, gefällt, hergestellt) hält ein Werkzeug
var no_tool_speed := 0.5           # ohne Werkzeug: Arbeit nur halb so schnell
var carrier_load := 4              # Träger: so viel trägt einer auf einmal (Etappe 3)
var carrier_speed := 2.6           # Träger: Tempo m/s
var neighbor_radius := 6.0         # m Abstand (Wand zu Wand): so nah beliefern sich Gebäude direkt, ohne Lagerplatz (Wunsch Max)
var towers_free_max := 1           # so viele Wachtürme darf man zusätzlich zur reparierten Ruine frei bauen
# --- Bauen (Etappe 4 der Mauer) ---
var build_seconds := 35.0          # Arbeit pro Baustelle (Sekunden für einen Bewohner mit Fleiß 1)
var builders_per_site := 3         # so viele Bewohner bauen höchstens gleichzeitig an einer Baustelle
var cost_tower_stone := 4          # Wachturm braucht zusätzlich Stein
# Kleiner Wachturm draußen vor der Mauer (Wunsch Max, 4.12.): Baustelle, 1 Turmwache, Fackel oben
var cost_outpost := 8              # Holz
var cost_outpost_stone := 4
var outposts_max := 99             # 16. Chat (Max): keine Begrenzung mehr (vorher 4) – nur Mindestabstand outpost_gap
var outpost_range := 13.0          # m (vierzehnter Chat: 12 → 13)
var outpost_sight := 10.0          # m – so weit sieht die Turmwache Gegner auch im Dunkeln (vierzehnter Chat)
var outpost_damage := 8.0         # vierzehnter Chat: 5 → 8 (Max: „nicht besonders stark“)
var outpost_interval := 1.6        # s zwischen zwei Schüssen
var outpost_light := 6.5           # m Lichtkreis der Fackel oben (dreizehnter Chat: 7 → 5, vierzehnter: → 6,5)
var outpost_torch_fuel := 40.0     # s – so viel Brenndauer kann ein Lichtfresser oben wegsaugen, dann ist sie aus (bis die Turmwache sie wieder anzündet)
var outpost_relight := 30.0        # s – so lange braucht die Turmwache, bis sie die erloschene Fackel wieder angezündet hat
var outpost_gap := 8.0             # m Mindestabstand zwischen zwei kleinen Wachtürmen
var outpost_guards := 3           # 16. Chat (Max): so viele Turmwachen passen auf einen kleinen Wachturm (vorher 1), jede schießt selbst
var outpost_cover := 0.5           # die Turmwache oben nimmt nur so viel Schaden
# 22. Chat (Wunsch Max, „C“): Arbeit vor der Mauer – Fischerhütte und Lehmstich am Bach draußen, Erz in den Grauen Klippen,
# Begleitschutz durch Patrouillen
var cost_fisherhut := 8            # Holz
var cost_fisherhut_stone := 2
var fisherhut_places := 2
var fisherhut_seconds := 15.0      # s je Fisch und Arbeiter (Fischteich im Dorf: 2 Fisch alle 40 s)
var cost_claystich := 6            # Holz
var claystich_places := 2
var cost_orepit := 8               # 23. Chat: Erzgrube an der Erzader (Graue Klippen): Holz …
var cost_orepit_boards := 4        # … + Bretter
var orepit_places := 2
var orepit_seconds := 20.0         # s je Eisenerz und Bergmann (Mine an der Mauer: 40 s)
var orepit_range := 7.0            # m – so nah an einer Erzader muss die Erzgrube stehen
var claystich_seconds := 15.0      # s je Lehm und Arbeiter (Lehmgrube im Dorf: 30 s)
var outwork_gap := 6.0             # m Mindestabstand zu anderen Gebäuden draußen
var ore_chance := 0.35             # Graue Klippen: je abgebautem Stein so wahrscheinlich 1 Eisenerz dazu
var escort_range := 12.0           # m – so nah muss eine Patrouille sein (Begleitschutz)
var escort_speed := 0.25           # draußen mit Begleitschutz so viel schneller
var escort_flee_hp := 0.5          # mit Begleitschutz fliehen Arbeiter draußen erst unter so viel Leben (sonst sofort)
var food_per_node := 3            # Nahrung pro Pilzstelle (v0.1: 3, dann 5; Balancing 30.11. wieder 3)
var resource_regrow := 200.0       # s, bis eine leere Pilzstelle nachwächst (vorher 120)

# --- Trupps (Etappe 5 der Mauer): die Karawane kommt in drei Trupps ---
var troop2_day := 4                # Trupp 2 „Hauptzug“ (Ochsenkarren) kommt am Morgen dieses Tages
var troop3_day := 8                # Trupp 3 „Nachzügler“ (langsam wegen Vieh)

# --- Belagerung ------------------------------------------------------------
var nights_to_win := 50           # Ziel: so viele Nächte überleben (Wunsch Max 2.12., vorher 10) – in der letzten kommt der Avatar der Dunkelheit
var siege_first_night := 2         # erste Belagerung in dieser Nacht (keine lange Schonfrist – Max) …
var siege_every := 1               # … danach jede Nacht (Balancing 30.11., vorher jede 2.) und immer in der letzten Nacht
var siege_warning := 30.0          # s Vorzeichen (vor Beginn der Nachtruhe)
var gate_health := 200.0
var siege_size := 16               # Gegner in der ersten Belagerung (vorher 18, dafür jetzt jede Nacht)
var siege_growth := 2              # jede weitere Belagerung: so viele mehr (15. Chat: 1 → 2, ersetzt die +3 je Ausbaustufe)
var siege_size_max := 70           # mehr Angreifer bringt eine normale Belagerung nie (ab ca. Nacht 28)
var final_siege_size := 90         # letzter Sturm in der letzten Nacht … (vorher 60)
var final_siege_size_boss := 70    # … so groß, wenn der Hauptmann vorher besiegt wurde (vorher 42)
# Tor ausbauen (Etappe 10): Stufe 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor, 4 Eisentor – als Baustelle neben dem Tor
var gate_health_2 := 400.0         # Torleben Bohlentor (Stufe 1: gate_health)
var gate_health_3 := 700.0         # beschlagenes Tor
var gate_health_4 := 1000.0        # Eisentor
var gate_power_share := 0.5        # Torschaden wächst nur zur Hälfte mit der Gegnerstärke (Tag 30: ×1,87 statt ×2,74)
# Wachen (Etappe 10): Bewohner mit Speeren aus dem Lager stehen bei Belagerungen innen am Tor und stechen zu
var guard_posts := 4               # Plätze am Tor (+ 2 je Torstufe über 1)
var guard_damage := 4.0            # Schaden je Stich (× Kampftraining)
var guard_interval := 2.0          # s zwischen zwei Stichen einer Wache
var guard_reach := 4.5             # m – so weit reicht der Speer (durchs Tor)
var smithy_spears_from_tools := 4  # Schmiede: liegen so viele Werkzeuge im Lager, schmiedet sie Speere, solange Wachen keinen haben
var siege_batch := 4               # so viele erscheinen auf einmal
var siege_batch_interval := 3.0    # s zwischen zwei Gruppen (nur noch ohne Trupps, siehe siege_squads)
# 24. Chat (Wunsch Max): Die Angreifer kommen als Trupp aus dem Dunkeln (etwa vom Bildschirmrand) aufs Tor zu
var siege_squads := true           # aus = wie vorher: Gruppen erscheinen direkt vor dem Tor
var siege_squad_size := 6          # so viele Angreifer je Trupp (Schwarm: + die Hälfte)
var siege_squad_interval := 8.0    # s zwischen zwei Trupps (Schwarm: halb so lang)
var siege_march_dist := 36.0       # m vom Tor – hier sammelt sich ein Trupp (im Dunkeln)
var siege_march_spread := 35.0     # Grad – so weit seitlich vom Tor kann ein Trupp herkommen
var siege_march_speed := 0.85      # Marschtempo × Tempo des langsamsten im Trupp
var siege_charge_dist := 12.0      # m vor dem Tor lösen sich die Reihen und alle stürmen los (auch sobald einer getroffen wird)
var siege_column := true           # 27. Chat (Max): ein langer Belagerungszug statt vieler kleiner Trupps (aus = Trupps)
var siege_forms := false           # 27. Chat (Max): Angriffsformen (Zange, Plünderzug, Jagd, Ramm, Schwarm) erstmal aus – immer der große Hauptzug
var siege_column_max := 40         # so viele Angreifer gleichzeitig im Zug (sonst max_enemies; Leistung am Handy!)
var siege_column_width := 2        # Angreifer je Reihe im Zug
var siege_column_gap := 2.4         # m Lücke zwischen zwei Reihen im Zug (27. Chat: länger gezogen, vorher 1,2)
var siege_column_spread := 0.0    # Grad – so weit seitlich vom Tor kann der Zug herkommen
var siege_torch_share := 0.25      # 27. Chat: so viele Belagerer tragen eine Fackel (0 = keiner)
var siege_torch_radius := 4.0      # m Lichtkreis einer Fackel
var siege_torch_burn := 8.0        # s – so lange brennt eine fallen gelassene Fackel noch
var siege_march_max := 45.0        # s – spätestens dann stürmt ein Trupp los (falls er irgendwo festhängt)
var siege_night_hold := 90.0       # 23. Chat: so viele s hält die Nacht höchstens an, solange belagert wird – danach ziehen sich die Übrigen zurück
var siege_mark_left := 3           # 23. Chat: so wenige Angreifer übrig -> sie sind markiert (auch im Dunkeln sichtbar, roter Pfeil)
var gate_dps_crawler := 2.4        # Schaden pro Sekunde am Tor (Balancing 30.11.: ×1,5)
var gate_dps_lighteater := 1.5
var gate_dps_lost := 7.5
var resident_defense_damage := 2.0 # Bewohner schießen von der Mauer (pro Pfeil)
var resident_defense_interval := 5.0 # s pro Bewohner-Schuss (geteilt durch Anzahl Bewohner; neunter Chat: vorher 3,5)
var siege_player_engage := 3.0     # m – so nah muss der Held sein, damit Belagerer ihn angreifen
# Einbruch (Balancing 30.11.): fällt das Tor, dringen die Angreifer ins Lager ein
var raid_time := 60.0              # s, dann ziehen die Übrigen mit ihrer Beute ab
var raid_extra := 6                # so viele noch nicht erschienene Angreifer strömen höchstens noch nach
var raid_loot := 4                 # so viele Waren schleppt ein Eindringling vom Lagerplatz weg, dann flieht er damit
var raid_plunder_seconds := 1.5    # s je geraubter Ware
var raid_hunt_range := 14.0        # m – so weit suchen Eindringlinge im Lager nach Bewohnern
var raid_damage_factor := 0.75     # Schaden der Eindringlinge an Bewohnern im Lager (× zum Schaden draußen)
# --- Neue Gegner und Angriffsformen (18. Chat, Wunsch Max: abwechslungsreichere Belagerungen, kein Untergraben) ---
# Jede Belagerung hat eine Angriffsform (siege.gd FORMS): Sturm, Zange, Plünderzug, Schützenjagd, Rammnacht, Schwarm.
# Die erste Hälfte der Angreifer folgt der Form, der Rest greift wie bisher das Tor an. Keine Ansage.
var siege_form_test := 0           # Test: 0 = zufällig, 1 Sturm, 2 Zange, 3 Plünderzug, 4 Schützenjagd, 5 Rammnacht, 6 Schwarm
var form_zange_night := 5          # ab dieser Nacht gibt es die Zange …
var form_plunder_night := 7        # … den Plünderzug (mit Krähen)
var form_hunt_night := 6           # … die Schützenjagd
var form_ram_night := 10           # … die Rammnacht
var form_swarm_night := 8          # … den Schwarm
var swarm_count_factor := 2.0      # Schwarm: so viel mal mehr Kriecher …
var swarm_hp_factor := 0.5         # … mit so viel Leben
var zange_hunt_range := 9.0        # m – Zange: Angreifer greifen unterwegs Turmwachen/Bewohner in dieser Nähe an
# Schleuderer: bleibt auf Abstand und bewirft Schützen auf dem Turm, Wachen am Tor und Turmwachen draußen
var slinger_night := 4
var hp_slinger := 18.0
var slinger_speed := 3.2
var slinger_range := 17.0          # m Wurfweite
var slinger_interval := 3.0        # s zwischen zwei Würfen
var slinger_damage := 7.0          # Schaden am Bewohner (× Stärke × resident_damage_factor)
var slinger_gate_damage := 3.0     # ohne Ziel wirft er aufs Tor
var slinger_flee_range := 7.0      # m – kommt der Held näher, läuft er weg
var xp_slinger := 2
# Brecher: langsam, viel Leben, Ramme – nur das Tor zählt (zählt als 3 Angreifer)
var breaker_night := 9
var hp_breaker := 150.0
var breaker_speed := 1.3
var gate_dps_breaker := 15.0
var breaker_weight := 3
var xp_breaker := 6
# Schildträger: Schild nach vorn, Pfeile von vorn machen kaum Schaden
var shield_night := 12
var hp_shield := 70.0
var shield_speed := 1.9
var shield_damage := 14.0
var shield_block_ranged := 0.25    # so viel Schaden kommt von vorn durch (Pfeile, Speer)
var shield_block_hero := 0.5       # … bei Schlägen des Helden von vorn
var gate_dps_shield := 5.0
var xp_shield := 4
# Aschkrähen: fliegen über die Mauer, holen je 1 Ware vom Lagerplatz und fliegen davon
var crow_night := 7
var hp_crow := 6.0
var crow_speed := 6.0
var crow_flock := 5                # so viele Krähen in einem Schwarm
var crow_sturm_chance := 0.3       # in anderen Nächten (ab crow_night) kommt mit dieser Wahrscheinlichkeit ein Schwarm mit
var crow_light_scare := 0.5        # je Sekunde im Licht einer Fackel/Feuerstelle im Dorf: so wahrscheinlich drehen sie ab
var scarecrow_radius := 9.0        # m – so nah an einer Vogelscheuche drehen Krähen sofort ab
var xp_crow := 1
# Sturmleitern: zwei Träger stellen eine Leiter an die Mauer, nach ladder_raise s klettern Kriecher hinüber ins Dorf
var ladder_night := 15
var ladder_chance := 0.5           # Wahrscheinlichkeit für eine Leiter je Belagerung (ab ladder_two_night bis zu zwei)
var ladder_two_night := 25
var hp_ladder := 45.0
var ladder_speed := 2.2
var ladder_raise := 20.0           # s bis die Leiter steht
var ladder_climbers := 4           # so viele Kriecher klettern hinüber …
var ladder_climb_interval := 4.0   # … im Abstand von so vielen Sekunden
var xp_ladder := 4
# Fallen draußen vor der Mauer (gebaut wie kleine Wachtürme; am Morgen richten die Bewohner sie mit Material aus dem Lager wieder her)
var trap_gap := 4.5                # m Mindestabstand zwischen zwei Fallen
var trap_radius := 1.4             # m – so nah muss ein Gegner an die Mitte
var spike_charges := 8             # Stachelgrube: hält so viele Gegner aus …
var spike_damage := 12.0           # … Schaden beim Hineintreten (× Stärke des Gegners)
var spike_slow := 0.45             # … darin laufen sie nur so schnell
var snare_root := 3.0              # Fußangel: hält so viele Sekunden fest (Bosse ein Drittel)
var snare_damage := 10.0
var pitch_burn := 10.0             # Pechgraben: brennt so viele Sekunden …
var pitch_dps := 8.0               # … Schaden pro Sekunde (× Stärke) und setzt in Brand
var pitch_ignite_range := 7.0      # m – der Held (oder eine brennende Fackel/ein Wachturm) muss so nah sein, damit er Feuer fängt
var cost_spikepit := 6             # Holz (+ Bretter)
var cost_spikepit_boards := 2
var cost_snare := 2                # Holz (+ Eisen)
var cost_snare_iron := 2
var cost_pitch := 3                # Holz (+ Bretter + Holzkohle)
var cost_pitch_boards := 2
var cost_pitch_coal := 3
var cost_scarecrow := 3            # Holz (+ Flachs)
var cost_scarecrow_flax := 2
var enemy_power_per_day := 0.06    # Gegner werden jeden Tag stärker: Leben und Schaden +6 % je Tag (Tag 10: ×1,54, Tag 30: ×2,74, Tag 50: ×3,94; vorher 0,08 bei 10 Nächten)

# --- Leuchtfeuer ------------------------------------------------------------
var beacon_light_radius := 7.0
var beacon_light_time := 1.5       # s daneben stehen zum Entzünden
var beacon_refill_range := 3.0

# --- Zonen & Fackelpfähle (v0.2) -------------------------------------------
var torch_build_cost := 4          # Holz zum Errichten (brennt danach mit voller Ladung)
var torch_max_wood := 4            # so viele Scheite passen hinein
var torch_seconds_per_wood := 90.0 # s Brenndauer pro Holz (voll = 4 × 90 s = 6 min)
var torch_light_radius := 7.0      # m (dreizehnter Chat: 8 → 7) – Lichtkreis der Zone, Kriecher meiden ihn
var torch_drain_lighteater := 6.0  # (dreizehnter Chat: 5 → 6) s Fackel-Brenndauer, die ein Lichtfresser pro Sekunde frisst (zuerst 8)
var torch_raid_interval := 60.0    # (dreizehnter Chat: 90 → 60) s – so oft schickt die Dunkelheit einen Lichtfresser zu einer Fackel (zuerst 45)
var small_torch_cost := 1          # Holz für eine kleine Fackel
var small_torch_seconds := 120.0   # s Brenndauer einer kleinen Fackel
var small_torch_radius := 4.5      # m Lichtkreis
var small_torch_max := 6           # höchstens so viele gleichzeitig (Leistung im Browser)
var firepit_stone_cost := 5        # Stein für eine Feuerstelle (dazu 1 Holz als erste Füllung)
var firepit_max_wood := 6          # so viele Scheite passen hinein
var firepit_seconds_per_wood := 90.0
var firepit_light_radius := 8.0    # m (dreizehnter Chat: 9 → 8)
var firepit_max := 4               # höchstens so viele (Leistung im Browser)
var firepit_refill_below := 0.35   # Bewohner bringen Holz, wenn weniger als 35 % drin sind
var smart_interval := 5.0          # s – so oft schauen freie Bewohner, was das Lager braucht
var smart_min_need := 0.15         # darunter (Lager fast voll) hilft niemand selbstständig
var smart_need_per_helper := 0.25  # jeder Helfer senkt den Bedarf etwas -> sie verteilen sich
# Laterne (elfter Chat, Vorschlag von Claude, Max: „ja, alles“): Fackel ausbauen – die Schmiede macht sie aus Eisen + Brettern
var lantern_iron := 1
var lantern_boards := 2
var lantern_burn_factor := 4.0     # 1 Holzkohle brennt so viel länger als 1 Holz in der Fackel
var lantern_drain_factor := 0.5    # Lichtfresser saugen an der Laterne nur halb so schnell
var lantern_radius_factor := 1.2   # leuchtet etwas weiter als die Fackel
var torch_courier_below := 0.5     # Fackel unter diesem Anteil: ein freier Bewohner bringt von selbst Brennstoff (elfter Chat)
var tend_below := 0.5              # Bewohner legen nebenbei nach, wenn eine Fackel/Feuerstelle unter 50 % ist
var tend_cooldown := 15.0          # s Pause, bevor derselbe Bewohner wieder nachlegt
var firepit_courier_wood := 3      # so viel Holz bringt ein Bewohner auf einmal
var torch_use_range := 2.6         # m – so nah muss der Hüter ran zum Errichten/Nachlegen

var gate_light_radius := 9.0       # m (dreizehnter Chat: 6 → 9, damit man Belagerer sieht) – Torfeuer: hält Kriecher vom Platz vor dem Tor fern

# --- Bewohner draußen (v0.2) ------------------------------------------------
var resident_hp := 40.0            # Leben eines Bewohners (heilt am Feuer; zuerst 25)
var resident_heal_per_second := 3.0
var worker_speed := 2.6            # m/s draußen (Holzfäller/Sammler)
# --- Wege im Dorf (17. Chat, Wunsch Max: „eine Mischung“) ---
var road_cost := 1                 # Kies: Stein je Wegfeld (2 × 2 m), sofort aus dem Lager, beim Entfernen zurück
var road_speed_gravel := 0.10      # 23. Chat: Kies – so viel schneller (vorher ein Weg für alles: +15 %)
var road_cost_paved := 2           # 23. Chat: Pflaster – Stein je Wegfeld
var road_speed := 0.20             # Pflaster: so viel schneller (23. Chat: 0,15 → 0,20)
var road_hero := true              # 23. Chat: der Held läuft auf Wegen auch schneller
var trample_speed := 0.05          # voll ausgetretener Trampelpfad: so viel schneller (Max: +5 %)
var trample_gain := 0.02           # Abnutzung je gelaufenem Meter auf einem Feld (≈ 25 Durchgänge bis voll)
var trample_fade := 0.0011         # so viel verblasst je Sekunde (voll → weg in ≈ 3 Tagen ohne Benutzung)
var path_search := true            # Bewohner suchen sich Wege (A* auf dem Raster) – aus = Luftlinie wie früher
var path_budget := 1               # höchstens so viele Wegsuchen je Bild (Handy), sonst im nächsten Bild
var path_min_dist := 6.0           # m – kürzere Gänge gehen immer geradeaus
var worker_carry := 3              # so viel bringt ein Bewohner pro Gang mit (zuerst 2)
var worker_gather_seconds := 6.0   # s pro Einheit an der Fundstelle (Balancing 30.11., vorher 4)
var resident_damage_factor := 0.7  # Gegner machen Bewohnern nur diesen Anteil ihres Schadens (vorher 0,5)
var resident_hunt_range := 7.0     # m (zuerst 10) – so nah müssen Gegner sein, um einen Bewohner draußen anzugreifen

# --- Boss -------------------------------------------------------------------
var boss_speed := 1.6
var boss_aggro_range := 15.0       # m – ab dieser Nähe greift er an
var boss_leash := 30.0             # m – entfernt man sich weiter, kehrt er zurück und heilt
var boss_melee_damage := 20.0
var boss_melee_reach := 3.0
var boss_melee_windup := 0.8
var boss_area_damage := 30.0       # Flächenangriff
var boss_area_radius := 3.5
var boss_area_windup := 1.4        # s Vorwarnung (roter Kreis)
var boss_area_interval := 6.0      # s zwischen zwei Flächenangriffen
var xp_boss := 40
var resident_flee_time := 25.0     # s: angegriffene Bewohner bleiben so lange im Dorf, bevor sie wieder hinausgehen
# Nacht-Bosse (Wunsch Max 2.12.): alle boss_night_every Nächte kommt mit der Belagerung ein Boss ans Tor,
# in der letzten Nacht der Avatar der Dunkelheit. Leben: siege_boss_hp + siege_boss_hp_step × (Nummer − 1).
var boss_night_every := 10
# Kleiner Boss (Wunsch Max, achter Chat): jede miniboss_every-te Belagerung (ohne großen Boss) kommt der Rottenführer.
var miniboss_every := 5
var miniboss_hp := 400.0           # Leben des ersten …
var miniboss_hp_step := 150.0      # … und so viel mehr je weiterem (5.: 400, 10.: 550, 15.: 700 …)
var miniboss_damage_step := 0.1    # Schaden × (1 + Schritt × Nummer)
var siege_boss_hp := 900.0
var siege_boss_hp_step := 500.0    # Nacht 10: 900, 20: 1400, 30: 1900, 40: 2400
var siege_boss_damage_step := 0.25 # Schaden × (1 + Schritt × Nummer): Nacht 10 ×1,25 … Nacht 40 ×2
var siege_boss_gate_dps := 5.0     # Torschaden pro Sekunde (× Schaden-Faktor des Bosses; Torbrecher ×1,5)
var siege_boss_engage := 7.0       # m – so nah muss der Held sein, damit der Boss vom Tor ablässt und ihn angreift
var avatar_hp := 4000.0            # Avatar der Dunkelheit (Nacht 50)
var avatar_damage := 2.5           # Schaden × (wie siege_boss_damage_step)
var avatar_summon_interval := 12.0 # s – ruft so oft Kriecher aus der Dunkelheit

# --- Skills (Cast-Zeiten in s) --------------------------------------------
var cast_sickle := 0.8
var cast_bow := 0.6
var cast_ember := 0.5
var cast_bell := 1.6
var cast_modifier := 0.2

# --- Skills (Wirkung) -----------------------------------------------------
var combat_range := 14.0           # m – nur wenn ein Gegner so nah ist, läuft die Leiste
var bar_range_margin := 2.0        # m – die Leiste lädt schon, wenn ein Gegner so viel weiter weg ist als die größte Angriffs-Reichweite
var sickle_damage := 12.0
var sickle_range := 2.8            # m Reichweite des Bogens vor dem Hüter
var sickle_angle := 150.0          # Grad Öffnungswinkel
var bow_damage := 9.0
var bow_range := 14.0              # m
var arrow_speed := 24.0            # m/s
var ember_damage := 6.0            # Glutwurf: Aufprall
var ember_burn_dps := 4.0          # Glutwurf: Brandschaden pro Sekunde
var ember_burn_time := 3.0         # s
var ember_speed := 16.0            # m/s
var bell_damage := 10.0            # Glockenschlag
var bell_radius := 4.5             # m rund um den Hüter
var bell_knockback := 14.0         # Stärke des Zurückstoßens
var echo_cast_multiplier := 1.6    # Echo: Angriff dauert so viel länger
var mend_heal := 8.0               # Labung: Heilung pro Treffer
var sacrifice_multiplier := 2.5    # Opferlicht: Schaden ×2,5
var sacrifice_lantern_cost := 4.0  # Opferlicht: kostet so viele Sekunden Laternenlicht
var dummy_hp := 60.0               # Übungspuppen
var dummy_respawn := 3.0           # s

# --- Gegner ----------------------------------------------------------------
var hp_crawler := 10.0
var hp_lighteater := 20.0
var hp_lost := 80.0
var hp_boss := 800.0

# Kriecher: schnell, schwach, Schwarm; lauern am Rand des Lichts und springen hinein
var crawler_speed := 5.0
var crawler_damage := 5.0
var crawler_attack_pause := Vector2(1.5, 3.5)   # s zwischen zwei Angriffen (zufällig)
var crawler_gaze_angle := 50.0     # Grad: so weit seitlich zählt noch als „angeschaut“ – dann weichen Kriecher zurück
var crawler_gaze_backoff := 3.0    # m so weit weichen angeschaute Kriecher zusätzlich zurück
var crawler_light_courage := 0.35  # (seit dem dreizehnten Chat ungenutzt – ersetzt durch „gereizt“, siehe enemy_provoke_time)
# Lichtscheu (Wunsch Max, dreizehnter Chat): Gegner meiden feste Lichtkreise (Fackel, Feuerstelle, Turm-Fackel, Feuer …)
# und greifen niemanden darin an – außer sie sind gereizt (selbst getroffen oder ein Nachbar) oder belagern.
var enemy_provoke_time := 10.0     # s gereizt nach einem Treffer
var enemy_provoke_spread := 6.0    # m – Gegner in diesem Umkreis werden mitgereizt
# Lichtfresser: saugen an der Laterne statt den Hüter zu verletzen
var lighteater_speed := 3.2
var lighteater_drain := 6.0        # s Laternenlicht pro Sekunde, solange er saugt
# Verlorener: langsam, groß, ignoriert das Licht, holt sichtbar aus
var lost_speed := 1.8
var lost_damage := 18.0
var lost_windup := 0.9             # s Vorwarnung vor dem Schlag
var lost_reach := 2.4              # m

# Gegner im Gelände
var wall_fade_alpha := 0.45       # 27. Chat (Max: „etwas störend“): so durchsichtig wird die Mauer vor dem Helden (1 = nie, vorher 0,18)
var wall_fade_width := 6.0         # m – nur Mauerstücke so nah (seitlich) an der verdeckten Stelle (vorher 15)
var max_enemies := 16              # mehr gleichzeitig nicht (Leistung im Browser)
var spawn_interval := 3.0          # s zwischen zwei Nachschüben
var spawn_min_distance := 14.0     # m – erscheinen nie näher am Hüter
var spawn_light_margin := 8.0      # 24. Chat (Max): so viele m Abstand zum Rand jedes festen Lichts (vorher 3 bzw. 2) – Belagerung ausgenommen
var xp_crawler := 1
var xp_lighteater := 2
var xp_lost := 5

# --- Stufenaufstieg --------------------------------------------------------
var xp_first_level := 8            # EP für Stufe 2
var xp_level_step := 6             # jede weitere Stufe braucht so viel mehr
# Neue Skills (20. Chat, Wunsch Max) – Werte zum Einstellen
var cast_hook := 0.9
var hook_damage := 7.0
var hook_range := 9.0              # m
var hook_stagger := 1.5            # s erschüttert nach dem Heranziehen
var cast_ashstorm := 1.2
var ashstorm_radius := 3.0         # m
var ashstorm_time := 3.0           # s
var ashstorm_dps := 6.0            # Schaden je Sekunde im Sturm
var ashstorm_slow := 0.8           # s verlangsamt (wird im Sturm laufend erneuert)
var cast_scythe := 1.0
var scythe_damage := 13.0
var scythe_range := 2.8            # m
var scythe_madness := 3.0          # Wahnsinn je Hieb
var scythe_fear_crit := 1.75       # gegen Verängstigte
var cast_seeds := 0.9
var seeds_damage := 10.0
var seeds_radius := 1.8            # m Explosion
var seeds_life := 15.0             # s liegen sie
var cast_bind := 0.8
var bind_damage := 6.0
var bind_time := 1.5               # s gefesselt
var haste_slow_share := 0.5        # Hast „Eile“: Ausholen × 0,5
var splinter_share := 0.4          # Splitter: Anteil des Schadens
var splinter_range := 5.0          # m um das Ziel
var bloodmoon_steal := 0.3
var bloodmoon_madness := 3.0
var knell_range := 7.0             # m um den Helden – dort zählt ein Tod
var knell_radius := 2.5            # m Schockwelle
var knell_damage := 7.0
var cast_torchbearer := 1.0
var torchbearer_time := 8.0        # s
var torchbearer_bonus := 0.6       # Laternenkreis +60 %
var torchbearer_armor := 0.3       # Verbündete im Kreis nehmen 30 % weniger Schaden
var cast_laststand := 1.4
var laststand_time := 12.0         # s wacht der Segen
var laststand_radius := 9.0        # m
var laststand_guard := 2.0         # s unverwundbar
var ult_level := 10                # Ultimate „Morgengrauen“ ab dieser Heldenstufe
var ult_cooldown := 120.0          # s
var ult_time := 5.0                # s taghell
var ult_radius := 10.0             # m
var ult_madness := 10.0            # senkt den Wahnsinn
var max_skill_level := 5           # Skills können bis Stufe 5 verbessert werden
var extra_slot_levels := [6, 11]    # bei diesen Hüter-Stufen kommt ein weiteres Feld dazu

# Verbesserung pro Skill-Stufe (ab Stufe 2)
var skill_damage_per_level := 0.3  # Angriffe: +30 % Schaden je Stufe
var sickle_range_per_level := 0.3  # m
var bell_radius_per_level := 0.5   # m
var ember_burn_per_level := 1.5    # Brandschaden/s
var mend_heal_per_level := 4.0     # Labung
var echo_cast_per_level := 0.15    # Echo: Cast-Verlängerung sinkt je Stufe
var sacrifice_per_level := 0.5     # Opferlicht: +0,5 Multiplikator je Stufe

# --- Leiste mit Tiefe (v0.3) ----------------------------------------------------
var branch_level := 3              # beim Aufstieg auf diese Skill-Stufe wählt man eine Abzweigung
var stagger_time := 2.0            # s – Glockenschlag erschüttert (Gegner langsam, Sichel macht doppelt Schaden)
var stagger_slow := 0.35           # erschütterte Gegner laufen nur so schnell
var mark_time := 4.0               # s – markierte Gegner (Bogen „Markieren“) nehmen mehr Schaden
var mark_bonus := 0.35             # +35 % Schaden auf markierte Gegner
var combo_shatter := 2.0           # Sichel × erschüttert: Schaden ×2
var combo_kindle := 1.5            # Glocke × brennend: restlicher Brandschaden sofort ×1,5
var combo_flamearrow_radius := 2.2 # Bogen × brennend: Explosion (m)
var kindle_burn_dps := 3.0         # Zündschnur: Brand/s auf getroffene Gegner
var kindle_per_level := 1.0
var mirror_copy := 0.7             # Spiegel: kopierter Angriff macht 70 % Schaden
var mirror_per_level := 0.1
var oath_bonus := 0.25             # Schwur im letzten Feld: ganze nächste Runde +25 %
var oath_per_level := 0.05
var oath_next := 0.1               # Schwur anderswo: nur der nächste Angriff +10 %
var talisman_slots := 2            # so viele Talismane trägt der Hüter gleichzeitig
var lost_talisman_chance := 0.03   # Verlorene lassen selten einen Talisman fallen (zuerst 0,12)
var shrine_time := 1.5             # s neben einem Schrein stehen, um ihn zu öffnen

# --- Werkzeuge (v0.3) ------------------------------------------------------------
var tool_speed_per_level := 0.35   # jede Werkzeug-Stufe: Abbauen +35 % schneller (Hüter und Bewohner)
var tool_cost_wood := [6, 10, 16]  # Holz für Stufe 1 / 2 / 3
var tool_cost_stone := [4, 8, 14]  # Stein für Stufe 1 / 2 / 3

# --- Tag und Nacht (v0.5) ---------------------------------------------------------------
# Nacht-Anteil 0 (Tag) … 1 (Nacht): Arbeitszeit = Tag, Freizeit = Abenddämmerung, Nachtruhe = Nacht,
# zu Beginn der Arbeitszeit Morgendämmerung. Alle Tag/Nacht-Werte werden dazwischen weich überblendet.
var dawn_share := 0.07             # Anteil des Tages für die Morgendämmerung (≈ 21 s)
var spawn_interval_day := 4.5      # s zwischen zwei Nachschüben am Tag (Nacht: spawn_interval_night)
var spawn_interval_night := 2.0
var max_enemies_day := 12          # höchstens so viele Gegner am Tag (Nacht: max_enemies; vorher 10)
var enemy_damage_day := 1.0        # Gegnerschaden am Tag ×1 (vorher 0,85) …
var enemy_damage_night := 1.25     # … und nachts ×1,25 (zusätzlich zum Dunkelheits-Bonus)
var lost_share_day := 0.2          # Anteil Verlorene am Nachschub am Tag …
var lost_share_night := 0.35       # … und nachts
var raid_speed_day := 0.67         # Raubzüge auf Fackeln: am Tag seltener (×0,67 so oft) …
var raid_speed_night := 2.0        # … nachts doppelt so oft
var madness_day_factor := 0.75     # Wahnsinn draußen im Dunkeln steigt am Tag langsamer …
var madness_night_factor := 1.5    # … und nachts schneller

# --- Eigenes Leben der Bewohner (v0.4) ----------------------------------------------
var day_length := 300.0            # s – ein Tag: Arbeitszeit, Freizeit, Nachtruhe
var work_share := 0.7              # Anteil Arbeitszeit am Tag
var free_share := 0.2              # Anteil Freizeit (der Rest ist Nachtruhe)
# Energie (Wunsch Max 30.11.): sinkt im Wachsein, bei 15 % macht der Bewohner Pause, Schlaf füllt sie ganz auf
var energy_awake_seconds := 180.0  # s Arbeit, bis die Energie von 100 auf 0 sinkt (sinkt nur beim Arbeiten, Kämpfen, Tragen …)
var energy_break_at := 15.0        # darunter macht er eine Pause …
var energy_break_until := 60.0     # … bis die Energie wieder so hoch ist
var energy_break_rate := 2.5       # so viel Energie pro s bringt die Pause (15 → 60 in 18 s)
var meal_satiety := 34.0           # so viel Sättigung (0–100) bringt 1 Nahrung; verbraucht wird wie früher 1 Nahrung / food_seconds_per_person
var hungry_below := 25.0           # darunter MUSS gegessen werden – sofort, auch mitten in der Arbeit (Gasthaus, sonst Lager)
var starving_below := 25.0         # (gleich wie hungry_below)
var snack_below := 60.0            # in der Freizeit: Imbiss aus dem eigenen Vorrat, wer darunter ist
var cost_tavern := 10              # Gasthaus (v0.4)
var tavern_satiety_per_level := 0.15 # Gasthaus: jede Stufe macht 1 Nahrung 15 % sättigender
var tavern_mood := 4.0             # Gasthaus: Stimmung + (je Stufe), am Lager dagegen −3
var starve_damage := 0.5           # Leben pro s ohne jede Sättigung
# Schlafqualität (elfter Chat, Werte von Max): so schnell füllt der Schlaf die Energie (1 = in einer Nacht ganz voll)
var sleep_q_home := 1.0            # eigenes Haus
var sleep_q_timber := 0.9          # Fachwerkhaus
var sleep_q_shelter := 0.7         # Unterstand
var sleep_q_fire := 0.5            # am Feuer
var sleep_fed_bonus := 0.1         # satt ins Bett (Sättigung ≥ 60)
var sleep_hungry_malus := 0.2      # hungrig ins Bett (Sättigung < 40)
var sleep_clothes_bonus := 0.1     # gute Kleidung (Stoff und Leder reichen; je Hälfte 0,05)
var sleep_couple_bonus := 0.05     # Paar im eigenen Haus
var sleep_siege_malus := 0.2       # Belagerung in der Nacht
var sleep_mood := 20.0             # Stimmung: (Schlafqualität − 0,8) × das (gut geschlafen +4, am Feuer −6)
# Eigener Antrieb in der Freizeit (elfter Chat): was am meisten fehlt
var drive_tired := 45.0            # Energie darunter: in der Freizeit früh ins Bett / Nickerchen
var drive_mood_low := 45.0         # Stimmung darunter: Gesellschaft, Kirche, Gasthaus suchen
var drive_social_mood := 3.0       # Stimmung + nach einer Runde am Feuer
var drive_church_mood := 6.0       # Stimmung + nach einem Kirchgang (Trauer lässt schneller nach)
var drive_practice := 0.6          # Chance, in der Freizeit zu üben (Fleißige +0,25, Ängstliche −0,2)
var drive_practice_time := 20.0    # s Üben an der Arbeitsstelle (nur lernen, nichts herstellen)
var house_wood := 8                # Holz, das ein Bewohner für sein Haus selbst hackt
var house_build_time := 15.0       # s Bauzeit
var pantry_max := 2                # so viel Nahrung passt in den eigenen Vorrat (Max: nicht zu viel bunkern; zuerst 6)
var own_carry := 5                 # so viel trägt man in der Freizeit für sich auf einmal
var train_seconds_per_level := 120.0 # s Training für eine Kampf-Stufe
var combat_max := 5
var attack_slow_start := 2.5       # Bewohner ohne Kampf-Übung greifen so viel langsamer an (×); mit Stufe 5 normal
var courtship_needed := 25.0       # s gemeinsame Zeit am Feuer, bis zwei ein Paar werden
var child_chance := 0.45           # pro Nacht für ein Paar mit Haus (vorher 0,35 – Max: mehr Bewohner)
var child_grow := 600.0            # s bis ein Kind erwachsen ist (2 Tage)

# --- Wahnsinn (v0.3) -----------------------------------------------------------
var madness_dark_rate := 0.15      # pro s draußen außerhalb fester Lichtquellen
var madness_low_lantern_rate := 0.35 # zusätzlich pro s, wenn die Laterne unter 30 % ist
var madness_empty_rate := 1.0      # zusätzlich pro s, wenn die Laterne leer ist
var madness_fire_recover := 0.3    # pro s am Feuer (langsam – Ruhe kostet Zeit)
var madness_death_relief := 25.0   # der Tod klärt den Geist etwas
var madness_damage_per_stage := 0.1 # +10 % Schaden je Wahn-Stufe (25 / 50 / 75)
var madness_dark_offer := 25.0     # ab so viel Wahnsinn bietet der Stufenaufstieg dunkle Skills an
var madness_full_drain := 2.0      # Leben pro s bei 100 Wahnsinn
var madness_event_threshold := 75.0 # ab so viel Wahnsinn („komplett wahnsinnig“) gibt es nur noch die Entscheidungen des Wahns
var cast_rift := 0.7               # Schattenriss
var rift_damage := 14.0
var rift_length := 7.0             # m Linie vor dem Hüter
var rift_madness := 0.6            # Wahnsinn pro Einsatz
var cast_scream := 1.2             # Leerenschrei
var scream_damage := 8.0
var scream_radius := 5.0
var scream_fear := 2.5             # s fliehen die Gegner
var scream_madness := 1.0
var pact_madness := 1.5            # Schattenpakt
# Licht-Skills (v0.3): senken den Wahnsinn – und sind stärker, je wahnsinniger man ist
var cast_purge := 1.0              # Läuterung
var purge_damage := 8.0
var purge_radius := 4.0
var purge_madness := 1.5           # so viel Wahnsinn senkt ein Einsatz
var cast_lance := 0.9              # Lichtlanze
var lance_damage := 12.0
var lance_madness := 0.8
var vigil_madness := 3.0           # Andacht (Modifikator)

# --- Aura „Bekehren“ und Segen (Wunsch Max, zwölfter Chat) ---------------------------
# Aura: belegt ein Feld der Leiste, wird nie gecastet, wirkt solange sie in der Leiste liegt und die Leiste an ist.
var convert_radius := 5.0          # m – wer so nah an den Held kommt, wird bekehrt
var convert_time := 12.0           # s – so lange kämpft ein Bekehrter, dann zerfällt er zu Asche
var convert_time_per_level := 3.0  # +s je Stufe
var convert_recharge := 6.0        # s – ist ein Bekehrter fort, so lange bis der Platz wieder frei ist
var convert_damage := 2.0          # Bekehrte schlagen so viel stärker zu als gegen Bewohner (× Jagdschaden)
var convert_interval := 1.5        # s zwischen zwei Schlägen eines Bekehrten
var convert_seek := 12.0           # m – so weit sucht ein Bekehrter nach Gegnern
var convert_aggro := 4.0           # m – so nah greifen Gegner einen Bekehrten an
var convert_lantern := 2.0         # Bekehrter Lichtfresser: so viel Laternenlicht pro s
var convert_blast_radius := 3.0    # „Glutseele“: Feuer beim Zerfallen
var convert_blast_damage := 15.0
# Segen: Cast-Zeit wie ein Angriff, wirken auf Verbündete (Bewohner, Wachen, Patrouillen, Bekehrte)
var cast_rally := 0.9              # Weckruf
var rally_radius := 8.0
var rally_time := 5.0
var rally_damage := 0.25           # +25 % Schaden
var rally_haste := 0.2             # +20 % Angriffstempo
var rally_per_level := 0.08        # +8 % Schaden je Stufe
var cast_lay := 1.0                # Handauflegen
var lay_radius := 10.0
var lay_heal := 14.0
var lay_heal_per_level := 5.0
var cast_ward := 0.9               # Schutzwall
var ward_radius := 10.0
var ward_amount := 18.0            # fängt so viel Schaden ab
var ward_per_level := 6.0
var ward_time := 6.0
var ward_thorns := 0.5             # „Dornen“: Angreifer nehmen so viel vom abgefangenen Schaden

# --- Bewohner mit Eigenleben (v0.3) ----------------------------------------------
var mood_start := 60.0             # Stimmung 0–100
var mood_rate := 0.1               # so schnell (pro s) nähert sich die Stimmung ihrem Zielwert
var mood_on_death := 12.0          # stirbt jemand, sinkt die Stimmung aller
# 24. Chat (Wunsch Max): Stolz – wer besser wird oder etwas geschafft hat, ist ein klein wenig zufriedener.
# Zählt zur eigenen Stimmung (wie „Haus +6“), wächst je Erfolg und klingt langsam wieder ab.
var pride_max := 5.0               # höchstens so viel Stimmung durch Stolz
var pride_decay := 0.012           # so viel Stolz verfliegt pro Sekunde (5 Punkte in ~7 min)
var pride_skill := 2.0             # neue Stufe in einer Fertigkeit (Bauen, Holz, Kampf …)
var pride_work := 0.5              # Arbeit geschafft: Ware hergestellt, Ladung abgeliefert …
var pride_work_cooldown := 30.0    # … höchstens alle so viele s einmal (sonst stiege es bei schnellen Arbeiten zu schnell)
var pride_built := 1.5             # Baustelle fertig (alle, die mitgebaut haben)
var pride_free := 2.0              # in der Freizeit etwas geschafft: eigenes Haus, Steindolch, Gemüsegarten
var grief_time := 240.0            # s Trauer des Verbundenen
var desert_mood := 15.0            # darunter kann ein Bewohner die Festung verlassen
var desert_chance := 0.25          # Chance pro Minute
var event_interval := 210.0        # s zwischen zwei Ereignissen (ungefähr)
var event_first := 150.0           # s bis zum ersten Ereignis

# --- Sicht (v0.3) -----------------------------------------------------------
var sight_enabled := true          # false = alle Gegner immer sichtbar (wie v0.2)
var sight_near := 3.5              # m – so nah sieht man einen Gegner auch im Dunkeln ganz
var sight_range := 24.0            # m – weiter weg sieht man nichts (auch keine Augen)
# Dunkelheit (Wunsch Max, dreizehnter Chat): außerhalb des Lichts sieht man (fast) nichts – und schießt auch nicht darauf.
var darkness := true               # Dunkelheits-Maske an (false = altes Bild; Sicht-Regeln gelten trotzdem)
var darkness_night := 0.96         # so dunkel nachts außerhalb des Lichts (1 = schwarz)
var darkness_day := 0.7            # 20. Chat: wieder 0,7 (Max: „mach es wieder dunkler“, #201 zurück); so dunkel ist es am Tag draußen ohne Lichtquelle (15. Chat: überall gleich, vorher 0,8 hinter der Sichtweite)
var hero_lit_clears := false       # #201 (19. Chat): steht der Held im Licht, kein Blickfeld-Schleier – 20. Chat: Max will es wieder dunkler -> aus
var village_sight := true          # 16. Chat (Max): Sicht und Schatten auch im Dorf – dort so dunkel wie draußen, Blickfeld gilt (false = altes dämmriges Dorf)
var darkness_village := 0.55       # höchstens so dunkel im Dorf hinter der Mauer
# Dunkelheits-Look (Wunsch Max, 19. Chat: nur Optik, rauchig-braun-schwarz) – je Baustein an/aus (bei Ruckeln am Handy aus)
var look_smoke := true             # lebende Schwaden in der Dunkelheit
var look_tendrils := false         # Ranken greifen vom Rand ins Licht (mit Wahnsinn gieriger) – 19. Chat: Max „können ausbleiben“
var look_colors := true            # Lichtfarben je Lichtart: Kern gold, Mitte orange, Rand tiefrot
var look_ash_fall := 0.45          # m/s – so schnell rieselt die Asche herab (wie Schnee)
var look_ash := true               # Asche und Glut in der Luft (nur im Licht sichtbar, am Tag schwach überall)
# 20. Chat: Asche als echte 3D-Flocken (scripts/ash_fall.gd, shaders/ash.gdshader) statt im Dunkelheits-Shader gemalt
var look_ash_count := 1000         # so viele Flocken gleichzeitig (weniger = schneller am Handy)
var look_ash_size := 0.1           # m – Größe einer Flocke
var look_ash_bright := 1.0         # Helligkeit der Flocken
var look_ash_top := 5.5            # m – so hoch beginnen sie zu fallen
var look_cold := true              # 20. Chat: kaltes Licht (Kirche, Runen, Schreine, Segen) leuchtet bläulich ins Dunkel – nur Bild
var look_sparks := 16              # 20. Chat: Funken über jedem Feuer (je Feuer; 0 = aus)
var look_ash_lie := 3.5            # s – so lange liegen sie am Boden und verglimmen
var look_halo := true              # Lichtschein um Flammen (Bodennebel auf Wunsch Max entfernt, 19. Chat)
var look_halos := 10               # Lichtschein für so viele Lichter (die nächsten) – weniger = schneller (Handy)
var look_react := true             # Nacht reagiert: Licht breitet sich aus/wird verschluckt, Belagerung dichter, Boss-Nacht rötlich
var look_moon := true              # Mondflecken ziehen nachts übers Land
var look_day := true               # aschiger Tag (gelbgrauer Schleier)
var day_sight := 11.0              # m – am Tag sieht man so weit (Held, Türme, Bewohner); nachts nur, was im Licht steht
var threat_range := 8.0            # m – kommt ein Gegner so nah auf einen Bewohner zu, wehrt der sich (vorher nicht)
var hero_view_angle := 180.0       # Grad – so breit sieht der Held nach vorn (vierzehnter Chat, Wunsch Max; 360 = rundum)
var hero_view_turn := 6.0          # wie schnell das Sichtfeld der Laufrichtung folgt (größer = schneller)
var hero_lamp_behind := 0.0        # so hell leuchtet die Laterne hinter dem Helden (1 = wie vorn, 0 = schwarz); Gegner dort sieht er trotzdem nicht
var hero_view_min_fade := 0.2       # Logik: Gegner gilt als gesehen, wenn das Blickfeld dort mindestens so hell ist (wie im Bild)
var hero_behind_dark := 1.0        # 27. Chat (Max): so dunkel ist es außerhalb des Blickfelds (1 = schwarz wie bisher „Nur Blickfeld“, 0 = wie vorn); Gegner dort bleiben unsichtbar
var hero_lamp_all := true          # 15. Chat: eigener Laternenkreis rundum sichtbar (sonst nur im Blickfeld = wirkt wie Scheinwerfer)
var hero_view_offset := 0.0        # m – Blickfeld beginnt so weit hinter dem Helden
var hero_view_back := 1.2          # m – so nah merkt er auch, was hinter ihm ist
# Schatten „Weg 2“ (Wunsch Max, 16. Chat): Bäume, Felsen und Gebäude werfen Schatten in der Dunkelheit – dahinter ist
# es so dunkel wie ohne Licht, und das zählt auch im Spiel (Gegner dort unsichtbar, Türme/Bewohner sehen sie nicht).
var shadows := true                # Schatten an (false = Licht geht durch alles hindurch)
var shadow_tree_r := 0.3           # m – so breit (Halbmesser) ist der Schatten eines Baums (Stamm unten 0,3 m)
var shadow_rock_k := 0.8           # Felsen: Schatten-Halbmesser = Felsgröße × das
var shadow_building_k := 0.45      # Gebäude: Schatten-Halbmesser = kürzere Seite × das (als Kreis angenähert)
var shadow_soft := 0.5             # wie weich der Rand ist (größer = weicher; wird nach hinten weicher)
var shadow_lights := 12            # nur so viele Lichter (die nächsten zum Helden) zeigen im Bild Schatten (Leistung)
var shadow_per_light := 14         # höchstens so viele Schattenwerfer je Licht (die nächsten zum Licht)
var eyes_range := 4.5              # m – so nah sieht man im Dunkeln kurz die glühenden Augen

# --- Kamera ----------------------------------------------------------------
var camera_width := 14.0           # wie viele Meter waagerecht ins Bild passen (Hochformat)
var ui_scale_pc := 0.7            # Bedienung am PC (nicht am Handy) so groß (Wunsch Max 2.12.: Knöpfe und Leiste waren zu groß)
var camera_follow := 0.0           # 0 = Kamera klebt direkt am Hüter; >0 = weiches Folgen

# --- Touch-Steuerung -------------------------------------------------------
var joystick_radius := 110.0       # Pixel (bezogen auf 720×1280)
var joystick_deadzone := 0.15      # so weit muss man schieben, bevor es losgeht
var joystick_analog := false       # false = sofort volle Geschwindigkeit
var button_radius := 80.0


# --- Speicherstand ------------------------------------------------------------
var autosave_interval := 20.0      # s zwischen zwei automatischen Speicherungen


const SETTINGS_PATH := "user://einstellungen.json"
## Wird diese Zahl erhöht, werden die im Browser gemerkten Werte einmal verworfen (Lautstärke bleibt).
## 2: Max hatte aus Versehen Werte verstellt (30.11.). 3: Balancing 30.11. (die neuen Standardwerte sollen greifen).
## 4: Tilt-Shift-Optik (1.12.) – „scharfe Mitte“ ist jetzt die Höhe des scharfen Streifens.
const SETTINGS_VERSION := 4
var _defaults := {}                # Werte, auf die "Neu starten" zurücksetzt
var _originals := {}               # Werte genau wie in dieser Datei


func _ready() -> void:
	# Startwerte merken, damit ein Neustart alles zurücksetzen kann
	for prop in get_property_list():
		if prop["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE and not prop["name"].begins_with("_"):
			_defaults[prop["name"]] = get(prop["name"])
			_originals[prop["name"]] = get(prop["name"])
	_setup_input()
	_load_settings()


## Im Werte-Menü verstellte Werte im Browser merken (bleiben auch nach dem Schließen erhalten).
func save_settings(extra := {}) -> void:
	var changed := extra.duplicate()
	changed["_v"] = SETTINGS_VERSION
	for k in _originals:
		if get(k) != _originals[k]:
			changed[k] = get(k)
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f:
		f.store_string(JSON.stringify(changed))
		f.close()


## Gemerkte Werte laden (beim Start). Gibt alle gelesenen Einträge zurück (z. B. "sfx" für die Lautstärke).
func _load_settings() -> Dictionary:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return {}
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if f == null:
		return {}
	var d = JSON.parse_string(f.get_as_text())
	f.close()
	if typeof(d) != TYPE_DICTIONARY:
		return {}
	if int(d.get("_v", 0)) != SETTINGS_VERSION:
		return {"sfx": d["sfx"]} if d.has("sfx") else {}   # alte Werte verwerfen, nur die Lautstärke behalten
	for k in d:
		if _originals.has(k):
			var old = _originals[k]
			set(k, int(d[k]) if typeof(old) == TYPE_INT else d[k])
			keep_as_default(k)
	return d


## Gemerkter Wert, der nicht in Config steht (z. B. Lautstärke).
func saved_setting(key: String, fallback):
	return _load_settings().get(key, fallback)


## Im Werte-Menü verstellter Wert soll auch nach "Neu starten" gelten.
func keep_as_default(key: String) -> void:
	_defaults[key] = get(key)


## Ursprünglicher Wert aus dieser Datei (für "Änderungen anzeigen").
func original(key: String):
	return _originals.get(key)


## Alle Werte auf die Startwerte zurücksetzen (z. B. nach Niederlage/Neustart).
func reset() -> void:
	for k in _defaults:
		set(k, _defaults[k])


## Tastenbelegung: WASD/Pfeile bewegen, Leertaste Dash, 1 Trank, Q Menü „Leiste“, B „Bewohner“, L „Lager“, R Leiste umbauen, E Bauen, F Turm/Reise, C Sammeln, V Leiste Normal/Dauer/Aus.
func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("dash", [KEY_SPACE])
	_bind("potion", [KEY_1])          # Trank (vorher Q)
	_bind("potion_next", [KEY_2])     # Trank-Sorte wechseln (22. Chat)
	_bind("bar_toggle", [KEY_R])      # Leiste umbauen
	_bind("interact", [KEY_E])        # Bauen / Verbessern / Fackel
	_bind("interact2", [KEY_F])       # Turm besteigen / Schnellreise
	_bind("auto_attack", [KEY_V])     # Leiste: Normal → Dauer → Aus (17. Chat)
	_bind("ultimate", [KEY_U])        # Ultimate „Morgengrauen“ (20. Chat)
	_bind("gather", [KEY_C])          # Sammeln an/aus (17. Chat: nicht mehr automatisch)
	_bind("gate_upgrade", [KEY_T])    # Tor verstärken (vorher auch F – lag mit der Schnellreise auf einem Platz)
	_bind("menu_bar", [KEY_Q])        # Menü „Leiste“ (Wunsch Max; vorher L)
	_bind("drop_pile", [KEY_G])       # Trage als Haufen abladen (draußen an Lagerplätzen)
	_bind("menu_people", [KEY_B])     # Menü „Bewohner"
	_bind("menu_stock", [KEY_L])      # Menü „Lager“ (Etappe 2 der Mauer)
	_bind("menu_build", [KEY_N])      # Menü „Bauen“ (Etappe 4 der Mauer)
	_bind("menu_talents", [KEY_K])    # Menü „Talente“ (Talentbaum, Rüstung)


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.05)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
