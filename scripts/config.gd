## ZENTRALE SPIELWERTE – alle Zahlen zum Einstellen stehen hier.
## Wird als "Autoload" geladen und ist überall als `Config.<name>` erreichbar.
## Einheiten: Meter (m), Sekunden (s).
extends Node

# --- Hüter -----------------------------------------------------------------
var player_max_health := 100.0
# 29.12. (Max: „man stirbt sofort“, Vorbild Diablo 4): Leben wächst mit der Stufe, Glut heilt, nichts tötet auf einen Schlag
var hero_life_per_level := 5.0    # so viel mehr Leben je Heldenstufe
var ember_heal := 0.006           # Anteil des Höchstlebens je Erfahrungspunkt, wenn die Glut eines Gegners ankommt
var burst_cap := 0.35             # so viel seines Höchstlebens verliert er höchstens auf einmal, egal wie viele zuschlagen …
var burst_cap_boss := 0.6         # … durch Schläge von Bossen …
var burst_refill := 0.18          # … und so viel davon wird je Sekunde wieder frei
# --- Rüstung des Helden (Wunsch Max, 2.12.; Talente im 28. Chat entfernt) ---
# Schwert des Helden (gear_data.gd); seine Rüstung steht in armor_data.gd
var gear_sword_damage := 0.3       # Schwert (Waffe): mehr Schaden (Anteil)
var gear_craft_factor := 2.0       # ein Ausrüstungsteil dauert so viel länger als die übliche Ware der Werkstatt
# Ausrüstung für Patrouillen und Wachen (15. Chat, ersetzt die +50 % Leben der Patrouillen)
var watch_helm_hp := 20.0          # Wachhelm: + Leben
var watch_shield_block := 0.2      # Schild: so viel weniger Schaden (Anteil)
var watch_vest_hp := 25.0          # Lederwams: + Leben
var watch_drop_chance := 0.6       # stirbt der Träger, bleibt jedes Teil mit dieser Chance liegen
# Glutrunen (24.12.) – Texte in rune_data.gd, Wirkung in runes.gd
var rune_damage := 1.2            # Schaden eines Satzes, gemessen am mittleren Treffer des Helden
var rune_wake := 12               # Glut (= Erfahrung toter Gegner), bis eine kalte Rune erwacht
var hearth_ash := 8               # Asche je „the hearth is fed with ash“ (hearth_runes.gd); erwachen kostet rune_wake Asche je Rune
var hearth_war := 8               # so oft je Nacht hilft das Dorffeuer dem Tor
var rune_ash_day := 6             # so viel Asche bringen Runen (Hoard) höchstens am Tag, Stab und Dorffeuer zusammen
var rune_kills_first := 8         # die ersten drei Runen fallen nach je so vielen Gegnern, danach nur Runenträger und Bosse
# Talismane
var loot_mini_chance := 0.2       # Rottenführer lässt mit dieser Chance einen Talisman fallen
var loot_boss_chance := 0.4      # … große Nacht-Bosse und der Hauptmann
var loot_iron_boss := 3            # 26.12. (Max): Eisen von Bossen …
var loot_iron_breaker := 1         # … von Brechern …
var loot_iron_shield := 0.4        # Chance auf 1 Eisen von Schildträgern …
var loot_iron_lost := 0.1          # … und von Verlorenen
var loot_night := 6                # 1.1. (Max: „47 Iron“): mehr Eisen, Holz, Stoff oder Häute (je Ware) lassen alle einfachen Angreifer einer Nacht zusammen nie fallen
var loot_ash_boss := 6            # 24.12. (Max): Asche von Nacht-Bossen …
var loot_ash_mini := 3             # … vom Rottenführer und vom Erzfeind
var loot_ash_strong := 0.1        # Chance auf 1 Asche von Verlorenen und Schleuderern
var loot_wood_breaker := 0.4       # 27.12. (Max: Beute passt zum Gegner): Chance auf 2 Holz aus der Ramme eines Brechers
var loot_scraps := 0.06            # Chance auf 1 Stoff von Verlorenen (Lumpen) und 1 Haut von Lichtfressern
var loot_lost_talisman := 0.02     # 19.12. (Max; 24.12. vorher 0,12): Verlorene lassen mit dieser Chance einen Talisman fallen
var player_speed := 6.0            # m/s Laufgeschwindigkeit
var dash_speed := 20.0             # m/s während des Dashs
var dash_duration := 0.21          # s (22.12.: 0,18 → 0,21 = 4,2 m statt 3,6 m)
var dash_cooldown := 0.6           # s bis zum nächsten Dash
var dash_skid := 0.12              # s Ausrutschen nach dem Dash (18.12., Video)
var carry_capacity := 6            # Trage: Einheiten (v0.1: 15 – sammeln sollen jetzt die Bewohner)
var frame_capacity := 12           # … mit dem Rückengestell (Technik „Pack Frame“, 26.12.)
var mule_capacity := 24            # Packtier (26.12., fortress/pack_mule.gd): Last,
var mule_hp := 140.0               # Leben,
var mule_heal := 3.0               # Heilung im Dorf (je s),
var mule_speed := 7.0              # Trab (m/s; schneller als der Held, damit es aufholt),
var mule_hears := 17.0             # Hörweite für Gegner (m)
var mule_cost := {"bretter": 20, "getreide": 10}
var death_time_loss := 60.0        # s, die beim Tod vergehen
var respawn_delay := 2.5           # s Todesbildschirm, bevor er am Feuer erscheint
var respawn_protection := 3.0      # s unverwundbar nach dem Wiedererscheinen
var fire_heal_per_second := 10.0   # am Feuer heilt der Hüter langsam (je 100 Höchstleben)

# --- Laterne ---------------------------------------------------------------
var lantern_burn_time := 180.0     # s volle Brenndauer
var lantern_radius_max := 5.0      # m (fünfzehnter Chat, Max: „nicht so weit“ – vorher 8)
var lantern_radius_min := 1.5      # m (vorher 2)
# Gruft (24.12., zones/gruft.gd): Dunkelheit der Etage (1, 2, 3) gegen Laternen-Stufe
var crypt_dark_step := 0.8         # je fehlende Stufe schrumpft der Lichtkreis auf diesen Anteil
var crypt_light_bonus := 0.25      # m mehr Lichtkreis je überzählige Stufe
var crypt_torch_grades := 3        # so viele Stufen zählt der Segen „Torchbearer“, solange er brennt
var crypt_map := true              # Karte der Gruft um den Helden (Knopf oder Taste M)
var crypt_sight := 7               # so viele Bodenplatten weit entdeckt er sie
var crypt_ember_time := 10.0       # s leuchtet die Glut eines Erschlagenen am Boden …
var crypt_ember_radius := 2.2      # … so weit (m)
var lantern_glass := [4, 6, 9, 13] # Schwarzglas für Laternen-Stufe 2 … 5 (ab Stufe 4 dazu 2 Eisen)
var rift_seconds := 4.0            # so lange kniet der Held, bis das Glutportal offen ist (ein Treffer bricht ab)
var rift_oil := 0.33               # Anteil Laternenöl, den es kostet (bei Belagerung nichts)
var warden_hp := 4.0               # Grabwächter: Leben als Vielfaches des Schildträgers
var warden_block := 0.15           # … so viel Schaden kommt von vorn durch
var warden_again := 2.1            # hinter dem Portal steht er so viel stärker wieder auf …
var warden_ram_every := 7.0        # … und rammt alle so viele s den Schild in den Boden …
var warden_ram_reach := 3.4        # … so weit (m)
var hp_choirmaster := 760.0
var choir_breath := 0.22           # so viel seines Lebens muss ein Lied kosten, dann verstummt er …
var choir_silence := 4.5           # … so viele s
var hp_rook_mother := 620.0
var rook_burst := 0.15             # nach so viel Schaden (Anteil Leben) zerstiebt sie
var xp_portal_boss := 40
var rest_every := 3                # jede so vielte Etage eines Dungeons hat ein Rastfeuer
var rook_share := 0.6              # The Rookery: je Krähe, die Licht trägt, bleibt so viel vom Lichtkreis
var wade_deep := 0.42              # The Drowned Nave: so tief (m) stehen alle im Wasser
var wade_step := 1.5               # alle so viele m läuft ein Ring hinaus …
var wade_ring := 6.5               # … so weit (m), beim Dash anderthalbmal so weit
var wade_heard := 3.0              # so viele Ringe wecken einen Ertrunkenen …
var wade_forget := 0.45            # … so viele vergisst er je s Stille
var hp_drowned := 30.0
var xp_drowned := 2
var hp_rook := 14.0                # Krähe, die Licht stiehlt
var rook_speed := 7.0
var xp_rook := 2
var hush_most := 2                 # so viele stille Nächte hintereinander (ihr Portal ist zu), dann kommt ein Spähtrupp …
var scouts_share := 0.33           # … so groß wie dieser Anteil einer Belagerung
var adrift_more := 0.25            # ist der Ort eines Portals verschlungen, kommen so viel mehr
var portal_xp := 2.0               # ein geschlossenes Portal zahlt so viele Belagerungen seiner Welle auf einmal aus
var ember_oil := 2.0               # 24.12. Glutstrom: s Laternenlicht je Erfahrungspunkt erschlagener Gegner …
var crypt_ember_oil := 1.0         # … und unten in der Gruft, damit das Öl dort zählt
var ember_flare := 0.45            # … und so viel weiter leuchtet sie, wenn viel Glut auf einmal ankommt (Anteil)
var lantern_refill_seconds := 3.0  # s am Feuer von leer bis voll
var dark_damage_bonus := 0.5       # +50 % Gegnerschaden außerhalb des Lichts

# --- Feuer & Festung -------------------------------------------------------
var fire_wood_start := 30           # 10 über fire_wood_reserve, damit der erste Bau sofort geht (24.12. vorher 20)
var fire_seconds_per_wood := 20.0
var fire_light_radius := 10.0      # m Lichtkreis des Feuers
var fire_grow := 1.5               # m weiter …
var fire_grow_every := 10          # … alle so viele überstandenen Nächte
var fire_tread := 1.0              # % seines Lebens je Tritt eines Eindringlings (alle raid_plunder_seconds, Bosse × 3)
var fire_tread_max := 2.5          # % je Sekunde, mehr nehmen auch viele zusammen nicht: 40 s ungestört bis es aus ist
var fire_heal := 0.3               # % je Sekunde zurück, außer nachts
var fire_refill_range := 3.5       # m – so nah ran, um die Laterne aufzufüllen
var range_ring_alpha := 0.06       # Deckkraft der Radius-Kreise um Feuer/Fackeln/Türme (23. Chat: 0,35/0,25 → 0,06; 0 = aus)
var food_start := 25               # Getreide der Vorhut (Etappe 5: Getreide muss erst zu Brei gekocht werden)
var food_seconds_per_person := 300.0 # 1 Nahrung pro Bewohner und Tag (Etappe 5, vorher 75)
var residents_start := 4          # Vorhut: 3 Arbeiter + Zimmermann (Etappe 5, vorher 7)
var survivor_interval := 120.0     # s – so oft findet ein Überlebender das Licht (+1 Bewohner) – erst wenn alle Trupps da sind
var survivor_min_food := 3         # nur wenn mindestens so viel Nahrung da ist
var vital_reserve := 5            # Nahrung: darunter darf nichts verbraucht werden (nur Essen)
var fire_wood_reserve := 20       # 37. Chat (Max): Holz darunter bleibt fürs Feuer – niemand nimmt mehr welches (24.12. vorher 10)
var wood_cap := 60                 # so viel Holz passt ohne Vorratslager ins Lager (Etappe 5, vorher 30)
var food_cap := 400                 # Nahrung (Etappe 5: die Trupps bringen ~390 Getreide, vorher 25)
var storehouse_bonus := 30         # Vorratslager: +30 auf alles außer Getreide je Stufe
var cost_storehouse := 5           # Baukosten in Holz
var cost_workshop := 8             # Werkstatt (baut Bögen)
# --- Gebäude der Stufe 1 (Etappe 5 der Mauer) ---
var cost_woodcutter := 6           # Holzfällerhütte: Arbeiter fällen Bäume in der Nähe
var cost_gatherer := 6             # Sammlerhütte: Arbeiter sammeln Pilze in der Nähe
var cost_kitchen := 5              # Kochstelle: kocht Getreide zu Brei
var inn_brew_grain := 2.0          # 19.12.: das Wirtshaus braut jeden dritten Gang: 2 Getreide -> 2 Bier
var inn_brew_beer := 2.0
var inn_beer_stock := 8.0          # … solange weniger Bier im Lager ist
var kitchen_seconds := 20.0        # s pro Topf und Arbeiter (1 Getreide -> kitchen_porridge Brei; 1 Brei = Essen für 1 Bewohner und Tag)
var kitchen_porridge := 3          # 23.12. (Max: Getreide soll am Ende mehr liefern als Pilze), vorher 1; gilt auch, wenn Bewohner in der Freizeit kochen
var tree_wild_seed := 900.0        # s – im Schnitt so lange, bis ein gefällter Baum von selbst wieder austreibt (3 Tage)
var tree_wild_slow := 8.0          # … und er wächst dann so viel langsamer als ein gepflanzter Setzling (bleibt 2 Tage)
var replant_wood := 5              # Försterei: je so viel gefälltes Holz wird ein Baumstumpf neu bepflanzt
var tree_regrow := 75.0            # s, bis ein Setzling der Försterei wieder ein fällbarer Baum ist (¼ Tag; Max 13.12.: 4× schneller, vorher 300)
var mushroom_beds := 3             # Pilzzucht (23.12., Max: „muss direkt losgehen“): Beete an der Sammlerhütte ab Stufe 1 …
var mushroom_beds_level := 2       # … und je Stufe so viele mehr
var mushroom_bed_seconds := 90.0   # s je nachwachsendem Pilz, laufend und je Stelle (Beete und Hain-Stellen um die Hütte)
var mushroom_farm_yield := 5       # Pilzzucht: so viel Nahrung je Stelle (sonst food_per_node = 3)
var hut_radius := 16.0             # m – so weit gehen Holzfäller/Sammler von ihrer Hütte weg (nur hinter der Mauer)
var fire_places := 6               # Wohnplätze am Lagerfeuer (15. Chat: Bewohner nach Wohnplätzen statt Ausbaustufe)
var hut_places := 4                # Wohnplätze je Geschoss eines Wohnhauses (Stufe 1 ein Geschoss, danach zwei; Kinder kommen dazu)
var cost_house := 5               # Wohnhaus: Holz für Stufe 1 (30.12. einzeln, vorher 10 für zwei Häuser am Brunnen)
var cost_house_up := [{"holz": 4, "stein": 2}, {"holz": 3, "stein": 1, "bretter": 4}]   # Wohnhaus: Ausbau auf Stufe 2 und 3
var farm_yard := 2.3              # m Hof der Farm (innen), ringsum wächst Getreide bis yard_reach
var yard_reach := 4.45            # m so weit reichen Getreide der Farm und Baumplätze der Försterei (wie die alte große Wabe)
var hex_cross_cost := 1.8         # Wegsuche: quer über Waben mit Gebäude kostet so viel mehr (Bewohner nehmen die Wege dazwischen)
var street_clear := 1.7           # m um die Mitte des Dorfwegs wird nicht gebaut (Lanes.STREETS, Weg gut 2 m breit)
var label_near := 9.0             # m – so nah am Helden zeigt das nächste Gebäude seinen Namen (ui/village_signs.gd)
var village_view := 24.0          # m Bildbreite: Ab hier wird aus dem Herauszoomen der Dorfblick
var fire_clear := 4.0             # m um die Mitte des Lagerfeuers bleiben frei (Feuerstelle 1,4 m + gut 2,5 m, 55. Chat)
var residents_max := 120           # Sicherheitsgrenze für die Leistung am Handy (getestet: 120 Träger, Ø 67 FPS)
# --- Stufe 2: Farm (29. Chat, ersetzt Getreidefeld + Scheune; kein Saatgut mehr) ---
var cost_farm := 12                # Farm: Holz (Hof, Zäune, Pflöcke) – legt bis zu 8 Felder (je 2 × 2 Rasterfelder) an
var field_cells_per_farmer := 8    # je so viele Rasterfelder ein Bauer (24 Beete = 3 Bauern)
var field_plow_seconds := 5.0      # s Arbeit je Rasterfeld beim Anlegen (umgraben, ohne Pflug), dazu der Hof
var field_sow_seconds := 10.0      # s Arbeit je Rasterfeld beim Säen
var field_grow_seconds := 600.0    # s, bis gesätes Getreide reif ist (2 Tage, wächst auch nachts)
var field_harvest_seconds := 12.0  # s Arbeit je Rasterfeld beim Ernten (mähen, dann die Garbe binden)
var field_yield := 3               # Getreide je Rasterfeld und Ernte (23.12., Max: Getreide bringt am Ende mehr als Pilze, aber erst zur Ernte)
var grain_cap := 150               # so viel Getreide passt ohne Vorratslager ins Lager
var granary_bonus := 150           # Kornspeicher: + so viel je Stufe
# --- Stufe 3: Vieh (Etappe 7 der Mauer) ---
var cost_stall := 7                # Stall (16.12.: einer für alle Tiere, auch jede Stufe): Holz + Stein
var cost_stall_stone := 2
var stall_cattle := 4              # Plätze im Rinderstall je Stufe (Ochsen und Kühe)
var stall_pigs := 4                # Plätze im Schweinestall je Stufe
var stall_hens := 8                # Plätze im Hühnerstall je Stufe
var milk_per_cow := 2.0            # Milch je Kuh und Tag (mit Melker; vorher 3)
var eggs_per_hen := 0.5            # Eier je Huhn und Tag (mit Hühnermagd)
var breed_cattle_chance := 0.25    # je Nacht: Kalb, wenn Kuh + Ochse satt im Stall stehen und Platz ist
var breed_pig_chance := 0.5        # je Nacht: Ferkel, wenn 2 Schweine satt im Stall stehen
var breed_hen_chance := 0.5        # je Nacht: Küken, wenn 2 Hühner im Stall sind
var meat_cattle := 10              # Fleisch beim Schlachten
var meat_pig := 8
var meat_hen := 1
# --- Stufe 4: Brot und Bier (Etappe 8 der Mauer). Brennholz ist der Engpass. ---
var bakery_seconds := 30.0         # Bäckerei: s je Backgang (mit Handmühle: 2 Getreide + 1 Holz -> 5 Brot)
var bakery_grain := 2
var bakery_wood := 1
var bakery_bread := 8              # damit Brot mehr bringt als Brei (2 Getreide = 6 Brei)
# Bäckerei mit Mühle (29. Chat): Getreide → Mehl (Mühle, am Gebäude) → Brot – schneller und mehr
var mill_seconds := 8.0            # Mühle: s je 1 Getreide -> 1 Mehl (läuft von selbst, solange Getreide da ist)
var mill_bake_flour := 2           # Mehl je Backgang
var mill_bread := 10               # Brot je Backgang (2 Mehl + 1 Holz -> 10 Brot, statt 2 Getreide -> 8 Brot)
var mill_bake_seconds := 20.0      # s je Backgang (statt 30)
var mill_cost_stone := 6           # Ausbau zur Mühle: 10 Holz (upgrade_cost_2) + Stein + Bretter
var mill_cost_boards := 4
var beer_mood := 5.0               # ein Bier zum Essen hebt die Stimmung so viel
var cost_bakery := 10              # Backhaus: Holz (+ Stein für den Ofen)
var cost_bakery_stone := 4
# --- Stufe 5: Werkzeug und Bau (Etappe 8 der Mauer). Eisenerz und Holzkohle sind der Engpass. ---
var sawmill_seconds := 20.0        # Zimmerei: s je 1 Holz -> 2 Bretter
var sawmill_boards := 2
var charcoal_seconds := 30.0       # Köhlerei: s je 3 Holz -> 2 Holzkohle
var charcoal_wood := 3
var charcoal_out := 2
var mine_seconds := 40.0           # Mine: s je 1 Eisenerz und Arbeiter (nur an der Mauer – das Erz liegt im Fels darunter)
var smelter_seconds := 40.0        # Rennofen: s je 2 Eisenerz + 1 Holzkohle -> 1 Eisen
var smelter_ore := 2
var smelter_coal := 1              # 30.12.: 2 → 1, Holzkohle bremste alles und das Erz blieb liegen
var ore_stock := 20                # so viel Erz hält der Rennofen auf Vorrat; fehlt ihm Holzkohle, ruht er ab da (Mine Stufe 1: good_cap)
var smithy_seconds := 45.0         # Schmiede: s je 1 Eisen + 1 Holzkohle -> 1 Werkzeug
var smithy_coal := 1
var tools_target := 10             # Schmiede ruht, wenn so viel Werkzeug im Lager liegt (+1 je 5 Bewohner)
var timber_mood := 5.0             # Stimmung für die, die in einem Fachwerkhaus wohnen (Wohnhaus Stufe 3)
var cost_sawmill := 10             # Zimmerei: Holz (+ Stein)
var cost_sawmill_stone := 2
var cost_charcoal := 6             # Köhlerei: Holz (+ Stein)
var cost_charcoal_stone := 4
var cost_mine := 8                 # Mine: Holz (Stützbalken) + Bretter
var cost_mine_boards := 4
var cost_smithy := 8               # Schmiede: Holz + Stein + Bretter
var cost_smithy_stone := 6
var cost_smithy_boards := 6
var good_cap := 60                 # je Ware (Transport.WARES): so viel passt ohne Vorratslager ins Lager, und so viel machen Betriebe von selbst auf Vorrat
# --- Stufe 6: Vorrat und Textil (Etappe 9 der Mauer). Salz ist der Engpass (haltbare Vorräte). ---
var spoil_per_day := 0.1           # so viel von Fleisch, Milch und Fisch verdirbt je Tag im Lager (Anteil)
var butcher_seconds := 60.0        # Schlachter: s je geschlachtetem Tier (nur Tiere über dem Zuchtbestand)
var butcher_keep := 2              # so viele Tiere je Art behält der Schlachter für die Zucht (Rinder: 2 Kühe + 2 Ochsen)
var wool_per_sheep := 1.0          # Wolle je Schaf und Tag (mit Schäfer)
var stall_sheep := 6               # Plätze im Schafstall je Stufe
var breed_sheep_chance := 0.5      # je Nacht: Lamm, wenn 2 Schafe satt im Stall stehen
var animal_search_min := 0.1      # Tiere suchen (Max, 59. Chat): zurück zur Abenddämmerung; Erfolg = übrige Arbeitszeit, mindestens das
var sheep_arrive := 4              # so viele Schafe bringt ein Hirte, wenn der erste Schafstall steht
var meat_sheep := 6
var hides_cattle := 2              # Häute beim Schlachten (Schlachter)
var hides_small := 1               # Schwein, Schaf
var cloth_per_resident := 0.1      # Stoff je Bewohner und Tag für Kleidung (Stimmung, wenn genug da ist)
var leather_per_resident := 0.05   # Leder je Bewohner und Tag für Schuhe
var clothes_mood := 4.0            # gut gekleidet: Stimmung (Stoff und Leder je die Hälfte)
# --- Stufe 7: Steinbruch, Gerberei, Kirche ---
var quarry_seconds := 30.0         # Steinbruch (an der Mauer): s je Stein und Arbeiter
var church_mood := 8.0             # Altar ab Stufe 2: Stimmung für alle (+2 auf Stufe 3), Trauer vergeht doppelt so schnell
# Abwechslung (Wunsch Max, neunter Chat) – ersetzt die Vielfalt im Lager: jeder Bewohner merkt sich seine letzten
# Mahlzeiten; ab diet_free + 1 verschiedenen Sorten darin gibt es etwas Energie.
var diet_meals := 5                # so viele Mahlzeiten merkt er sich
var diet_free := 2                 # ab der 3. Sorte gibt es …
var diet_energy := 3.0             # 28. Chat: je Bonus-Stufe so viel Energie pro Mahlzeit
var cost_quarry := 8
# --- Stufe 8: Vollversorgt (Etappe 10, zweiter Teil). Ziel: vielfältiges Essen, Vorräte gegen Missernten. ---
var orchard_seconds := 50.0        # Obstgarten: s je Ernte und Arbeiter
var orchard_fruit := 2             # Obst je Ernte
var feast_food := 40               # Dorffest: so viel Nahrung wird aufgetischt …
var feast_beer := 10               # … und so viel Bier
var feast_mood := 12.0             # Dorffest: Stimmung für alle …
var feast_days := 1.5              # … so viele Tage lang
var feast_cooldown_days := 3.0     # frühestens nach so vielen Tagen wieder ein Fest
var cost_festground := 12          # Festplatz: Holz + Bretter + Stoff (Wimpel)
var cost_festground_boards := 6
var cost_festground_cloth := 4
# --- Alchemist und Hund (Wunsch Max, achter Chat) ---
var herbgarden_seconds := 40.0     # Kräutergarten: s je Ernte und Arbeiter …
var herbgarden_herbs := 2          # … so viele Heilkräuter
# 22. Chat: weitere Trank-Sorten für den Held (Alchemist) und Heiltränke für Patrouillen/Wachen
var cost_herbgarden := 6           # Kräutergarten: Holz
# Aschefänger (16.12., Idee Max): gespannte Bahnen fangen die fallende Asche, ein Sammler leert sie
var cost_ashcatcher := 15          # Holz
var ashcatch_seconds := 45.0       # s Arbeit je Leerung …
var ashcatch_ash := 1              # … so viel Asche (im Ascheregen × rain_catch)
# Ascheregen (16.12.): an manchen Belagerungs-Tagen fällt dichte Asche – mehr Beute für den Fänger, mehr Angreifer
var rain_first := 3                # frühestens an diesem Tag
var rain_chance := 0.25            # Chance je Belagerungs-Tag (nicht Boss-Nächte, nicht die letzte)
var rain_catch := 3.0              # Aschefänger fängt so viel mehr
var rain_more := 0.3               # so viel mehr Angreifer in der Nacht
var rain_flakes := 2.5             # so viel mehr Ascheflocken im Bild
# Asche-Erbe (16.12.): bleibt über die Läufe (user://aschen_erbe.json)
var erbe_per_night := 5            # je überstandene Nacht
var erbe_win := 50                 # je überstandene Avatar-Nacht
var erbe_ash_per_night := 10       # so viel Asche aus dem Lager zählt höchstens je Nacht (ging das Feuer aus: nur die Hälfte)
var glut_bonus := 0.2              # je Glut-Grad (= Fluch) so viel mehr Erbe
# Ahnengruft (19.12., Max): am Laufende eine Totenmaske mit Segen und Last (Run.make_mask), 1 Maske beim Start
var crypt_size := 10               # so viele Masken fasst die Gruft (die älteste fällt heraus)
var nemesis_night := 3             # ab dieser Nacht kommt der Erzfeind mit der Maske des letzten verlorenen Laufs
var nemesis_hp := 6.0              # Leben × (zusätzlich zur Tagesstärke)
var nemesis_power := 1.5           # Schaden ×
# Masken nach Lauf (20.12., Max): Segen-Stärke = 0,4 + je Nacht, × (1 + je Glut-Grad); Rache gegen den Töter
var mask_per_night := 0.055        # 3 Nächte ≈ 0,57, 20 Nächte = 1,5
var mask_per_glut := 0.1
var mask_vengeance := 0.3          # so viel mehr Schaden gegen die Gegnerart, die den Ahnen tötete
# Geist des Ahnen (23.12., Max): kämpft in seiner Schicksalsnacht mit (ancestor.gd)
var ancestor_damage := 0.5         # Anteil am Schaden des Helden mit demselben Skill
var ancestor_interval := 1.9       # s zwischen zwei Schlägen
# Wind der Nacht (19.12., Max): jede Nacht weht ein Element stark, ein anderes schwach (siege.wind)
var wind_strong := 1.3
var wind_weak := 0.8
# Patzer (19.12., Max): ab Wahn 50 kann ein Angriff ausarten – stärker, aber ein Glutriss öffnet sich beim Helden
var miscast_chance := [0.0, 0.0, 0.08, 0.16]   # je Wahn-Stufe (klar, unruhig, gezeichnet, verloren)
var miscast_power := 1.5           # Schaden × des ausgearteten Angriffs
var miscast_backlash := 0.08       # im Dorf (kein Riss): so viel vom Höchstleben als Rückschlag
# Holzaltar (18.12., Max): der Held betet (Knopf im Gebäude-Menü), 1 Gebet pro Tag auf jeder Stufe; 19.12. mit dem Kloster zusammengelegt
var cost_altar := 6                 # Holz; Ausbau + Bretter
var cost_altar_boards := 4
var altar_madness := [25.0, 35.0, 50.0]   # so viel weniger Wahnsinn je Gebet (Stufe 1–3); Bewohner: altar_resident
# Pilz-Wahn der Bewohner (23.12., Max: langsam, aber nicht so lahm, dass es egal ist); ab einem Drittel anderem Essen
# steigt nichts, Zeiten bei nur Pilzen siehe FORTSCHRITT.md
var shroom_madness := 6.0          # je gegessenem Pilz (~1 am Tag) …
var sane_food := 12.0              # … und so viel weniger je anderer Mahlzeit
var shroom_mood := [0.0, 6.0, 15.0, 30.0]   # so viel schlechter ist die Stimmung je Wahnstufe (25 / 50 / 75)
var altar_resident := [4.0, 8.0, 14.0]      # so viel nimmt ein Gebet einem Bewohner, je Altar-Stufe (höchstens eins am Tag)
# Vierte Stufe (26.12., Max: „wo man sich für eine Sache entscheiden muss“): BuildingData.PATHS, endgültig für den Lauf
var path_cost := {"herz": 1, "bretter": 30, "stein": 30}   # ein Ember Heart je Nacht-Boss (rune_drops.gd)
# Endgame-Builds (31.12., builds/): Klinge umschmieden, Grenze heben, Vertiefungen
var blade_cost := {"herz": 1, "asche": 60}
var limit_ash := 50               # je Grenze, zwei je Avatar
var bar_lift := 0.25               # Grenze der Leiste gehoben: mehr Schaden (für freie Mischungen)
var deep_max := 5                 # so oft lässt sich ein Talisman oder eine Klinge vertiefen
var build_charm_night := 8         # ab dieser Nacht liegen die Talismane der Builds in der Welt
var forever := 600.0               # s: „brennt, bis er fällt“
var cut_damage := 1.4              # Schnittlinie, × mittlerer Treffer
var risen_load := 3                # Holz oder Stein, das ein Auferstandener am Morgen bringt
var yard_arrows := 1               # The Runners' Yard: Pfeile alle 5 s während eines Angriffs
var path_seconds := 14.0           # so lange wächst der Bau
var ward_saves := 3                # Mercy Ward: so viele Tote am Tag überleben …
var ward_share := 1.0              # … und liegen so viele Tage im Bett
var risen_hp := 130.0              # House of the Risen: Leben und …
var risen_power := 1.6             # … Schlagkraft eines Auferstandenen
var risen_grief := 1.5             # so viel stärker trauert das Dorf
var dawn_calm := 0.15              # Chapel of Dawn: Wahnsinn je s in der Nacht weniger (Held und Dorf)
var dawn_light := 1.25             # … und so viel weiter reicht die Laterne
var black_damage := 0.005          # Black Chapel: mehr Schaden je Punkt Wahnsinn
var iron_guards := 2               # Iron Guard: so viele stehen vor dem Tor,
var iron_block := 0.7              # schlucken so viel vom Schaden
var iron_damage := 3.0             # und schlagen so viel härter als eine Wache
var arsenal_burn := 3.0            # Ember Arsenal: Pfeile des Dorfs brennen (Schaden je s) …
var arsenal_blast := 12.0          # … und wer brennend stirbt, platzt
var arsenal_radius := 3.0
var pray_seconds := 3.0             # so lange kniet der Held (Weglaufen bricht ab)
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
# Heilerstube (27. Chat, Wunsch Max): bildet Bewohner zu Heilern aus; sie laufen mit der Patrouille und heilen
var cost_infirmary := 10            # Holz
var cost_infirmary_stone := 4
var healer_places := 2              # Heiler je Stufe
var healer_train := 1               # so weit (Stufe „Heilen“) wird erst in der Heilerstube geübt, dann geht er los
var healer_amount := 6.0            # Leben je Heilung (+15 % je Stufe „Heilen“)
var healer_interval := 2.0          # s zwischen zwei Heilungen
var healer_range := 3.0             # m – so nah muss er am Verletzten sein
var healer_seek := 14.0             # m – so weit sucht er Verletzte (läuft hin)
var outwork_flee_hp := 0.4         # Fischer/Heiler draußen: darunter brechen sie ab und gehen heim
# --- Können (Wunsch Max): Bewohner werden in dem, was sie tun, langsam besser ---
# --- Miniatur-Look (Wunsch Max): Mitte scharf, Rand unscharf ---
var miniature := true
var readable := true               # 39. Chat (Max: „man erkennt alles nur schwer“): lesbarer – kaum Unschärfe, mehr Grundlicht,
                                   # Randlicht an den Figuren. Aus = Bild wie bis #315
var readable_rim := 0.6            # Stärke des Randlichts (22.12.: 0,3 → 0,6 als schmaler Saum; Max nach #316: „zu hell“, 0,55 → 0,3)
var render_scale := 1.0          # 31. Chat (FPS): Anteil der Auflösung, in der die 3D-Welt gezeichnet wird (Bedienung bleibt scharf)
var power_save := OS.has_feature("web_android") or OS.has_feature("web_ios") or OS.has_feature("android") \
		or OS.has_feature("ios")   # 21.12. (Max, Handy wird warm): „Battery Saver“ – siehe eco(); am Handy Standard an
var render_auto := true          # 15.12. (FPS): bei unter 40 FPS die 3D-Welt bis auf 60 % gröber zeichnen, bei Luft zurück
var perf_card := false           # 31.12.: nach jeder Belagerung eine Karte mit der gemessenen Bildrate (ui/perf_card.gd)
var light_map_m := 0.15          # 15.12. (FPS): Meter je Punkt der Lichtkarte (Lichtkreise + Schatten); größer = mehr FPS, gröbere Schattenränder
var look_grade := 0.2              # 60. Chat: düstere Farbabstufung (Farbe nur im Licht, kalte Schatten, Vignette; 0 = aus)
var look_grain := 1.0              # 60. Chat: feine Filmkörnung (nur mit look_grade)
var look_bloom := 0.7              # 24.12.: Glut und Feuer überstrahlen ihre Umgebung (nur Full Glory; 0 = aus)
var light_fade := 1.0              # 16.12. (Max): Lichtränder und Sichtkreis laufen lang und weich aus (0 = kurz wie bis #423)
var reflections := true            # 2.1. (Max): echte Spiegelungen im nassen Boden; aus = nachgeahmter Glanz (kostet weniger)
var look_haze := 1.0               # 1.1. (Max): kalter Dunst der Aschewelt, 0 = aus
var miniature_blur := 3.0          # Unschärfe oben und unten (Bildpunkte; Tilt-Shift-Optik, vorher 7 rundum)
var miniature_dark := 0.45         # so dunkel wird der unscharfe Rand (0 = gar nicht, 1 = schwarz)
var miniature_wave := 1.0          # Wabern bei vollem Wahnsinn (beginnt ab Wahnsinn 20, 0 = nie)
var miniature_inner := 0.1         # halbe Höhe des scharfen Streifens (Anteil der Bildhöhe)
var miniature_soft := 0.3          # Übergang: so weit (Bildhöhe) nimmt die Unschärfe oben/unten zu
var skill_xp_base := 90.0          # s Übung für Stufe 1; Stufe n braucht base × (1 + 2 + … + n) s (Stufe 5: 1350 s)
var skill_bonus := 0.1             # je Stufe so viel schneller (+10 %)
var skill_max := 5
var carry_skill_speed := 0.04      # 16. Chat: Übung im Tragen macht nur so viel schneller je Stufe (vorher 10 %, Träger waren bis +50 % schneller)
var proven_level := 3              # 24.12.: ab dieser Stufe in irgendeinem Können ist ein Bewohner Proven
var proven_hp := 1.25              # … und hat so viel mehr Leben
var forge_share := 0.75            # Glut-Ritual: kostet diesen Anteil der Erfahrung, die der Held für seine nächste Stufe braucht
var forge_max := 3                 # so viele Emberforged zugleich
var forged_hp := 2.0               # Emberforged: × Leben (statt proven_hp) …
var forged_damage := 2.0           # … × Schaden …
var forged_work := 1.5             # … × Arbeitstempo
var trait_fast := 1.15             # 16. Chat: Eigenschaft „Flink“ läuft so viel schneller (vorher 1,3)
var combat_xp_per_shot := 3.0      # Kampf-Übung je Schuss (wie 3 s Training am Übungsplatz)
# --- Eigener Garten am Haus (Wunsch Max, ersetzt den Hausgarten als Gebäude) ---
var home_garden_build_time := 20.0 # s Arbeit, bis der Garten angelegt ist
var home_garden_seconds := 300.0   # s, bis ein Gemüse reif ist (1 am Tag; Balancing 30.11., vorher 150)
var home_garden_max := 2           # so viel reifes Gemüse hält ein Garten (vorher 3)
# --- Zuzug (Wunsch Max: mehr Bewohner) ---
var survivor_inn_bonus := 0.5      # Wirtshaus: Überlebende kommen je Stufe um so viel öfter (+50 %)
var site_carry_prio := 1.8         # Vorrang für Baumaterial (vorher 1,2 – Baustellen warteten zu lange)
var bow_craft_seconds := 60.0      # s pro Bogen und Bewohner in der Werkstatt
var bow_wood_cost := 4             # Holz pro Bogen
var resident_bow_damage := 8.0     # Bewohner mit Bogen: Schaden pro Pfeil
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
var stone_throw_damage := 0.5      # ohne Pfeile: Steinwurf macht so viel vom Schaden …
var stone_throw_range := 0.6       # … und reicht so weit wie ein Schuss (Anteil)

# Gebäude-Stufen (v0.2): Stufe 2 und 3 kosten so viel Holz
var upgrade3_stone := 3            # 34. Chat: Stufe 3 kostet zusätzlich so viel Stein

# Große Betriebe (1.1.2027, Max): jedes Gebäude nur einmal, nach Stufe 3 wachsen Flügel (Breite) und Geschosse (Höhe)
var max_wings := 4                 # Flügel je Betrieb
var max_floors := 2                # aufgestockte Geschosse je Haus
var wing_jobs := 2                 # Arbeitsplätze je Flügel (je Geschoss einer)
var floor_speed := 0.08            # … und so viel schneller arbeiten alle je Geschoss
var grow_cost := [1.5, 0.35]       # Kosten: Baukosten × (erster Wert + zweiter je Ausbau davor), ein Geschoss …
var floor_share := 0.75            # … kostet nur diesen Anteil
var grow_stone := [3, 2]           # dazu Stein: erster Wert + zweiter je Ausbau davor
var grow_boards := 4               # ab dem dritten Ausbau: so viele Bretter je Ausbau davor nach dem ersten
var grow_seconds := 6.0            # s, in denen Flügel und Geschosse aus dem Boden wachsen
var great_from := 3                # ab so vielen Ausbauten heißt er „Great …“ (BuildingData.GREAT)

# --- Sammeln ----------------------------------------------------------------
var gather_seconds := 1.2          # s pro Einheit, solange man neben der Fundstelle steht (v0.1: 0,6)
var hero_build_rate := 2.0        # Held an der Baustelle (Knopf „Mitbauen“, 55. Chat): baut so schnell wie 2 Bewohner
var gather_range := 2.0            # m
var tree_fell := 8                 # Holz aus dem Einschlag am stehenden Baum (5 Fallkerb, 3 Fällschnitt), dann kippt er
var tree_limb := 10                # Holz aus den Ästen des liegenden Baums; der Rest kommt aus dem Stamm (in Stücke gehackt)
var tree_wood := 40                # Holz pro Baum, im Schnitt der Arten (forest.WOOD) (Balancing 30.11., vorher 100) – jeder Baum ist fällbar, wächst aber nicht nach
var rock_stone := 6                # Stein pro Felsen (vorher 10)
var rock_regrow := 600.0           # s, bis ein abgebauter Felsen wieder da ist
var stone_cap := 40                # so viel Stein passt ins Lager (Vorratslager: +storehouse_bonus je Stufe)
var stone_start := 8               # Etappe 4: die Vorhut bringt etwas Stein mit (vorher 0)
# --- Waren (Etappe 2 der Mauer) ---
var tools_start := 5               # Werkzeug der Vorhut (Äxte, Säge, Hammer)
var herbs_start := 5               # Heilkräuter, Verbände
var tool_units_per_tool := 120     # so viele Einheiten (gesammelt, gefällt, hergestellt) hält ein Werkzeug
var no_tool_speed := 0.5           # ohne Werkzeug: Arbeit nur halb so schnell
var cart_wood := 5                # Karren fürs Gebäude (Gebäude-Menü, Wunsch Max 15.12.): kostet so viel Holz …
var cart_iron := 1                # … und so viel Eisen …
var cart_factor := 2.0             # … und seine Arbeiter tragen damit so viel mal mehr
var carrier_load := 6              # so viel trägt einer auf einmal (Etappe 3; 39. Chat: 4 → 6, die Arbeiter tragen selbst)
var carrier_speed := 2.6           # Träger: Tempo m/s
# --- Bauen (Etappe 4 der Mauer) ---
var move_share := 0.5             # Gebäude versetzen: so viel davon dauert der Wiederaufbau
var build_seconds := 35.0          # Arbeit pro Baustelle (Sekunden für einen Bewohner mit Fleiß 1)
var site_carriers := 2             # freie Hände fürs Material, wenn einer Baustelle etwas fehlt (26.12.: 1 → 2)
var builders_per_site := 3         # so viele Bewohner bauen höchstens gleichzeitig an einer Baustelle
# Kleiner Wachturm draußen vor der Mauer (Wunsch Max, 4.12.): Baustelle, 1 Turmwache, Fackel oben
# 22. Chat (Wunsch Max, „C“): Arbeit vor der Mauer – Fischerhütte und Lehmstich am Bach draußen, Erz in den Grauen Klippen,
# Begleitschutz durch Patrouillen
var cost_fisherhut := 8            # Holz
var cost_fisherhut_stone := 2
var fisherhut_places := 2
var fisherhut_seconds := 15.0      # s je Fisch und Arbeiter (Fischteich im Dorf: 2 Fisch alle 40 s)
var fisherhut_camp := 0.7         # im Lager (sicher) fangen sie so viel langsamer als draußen
var outwork_gap := 6.0             # m Mindestabstand zwischen Fischerhütten
var ore_chance := 0.35             # Graue Klippen: je abgebautem Stein so wahrscheinlich 1 Eisenerz dazu
var food_per_node := 3            # Nahrung pro Pilzstelle (v0.1: 3, dann 5; Balancing 30.11. wieder 3)
var resource_regrow := 200.0       # s, bis eine leere Pilzstelle nachwächst (vorher 120)

# Bonereach (remains.gd): die Gefallenen sind Brennstoff
var remains_fuel := 2.0            # Brennstoff je Kriecher, größere mehr (Remains.BODIES)
var remains_start := 12            # so viele liegen zu Beginn vor dem Tor
var remains_reach := 48.0          # m ums Tor: so weit gehen Bewohner sie holen, und so weit draußen stehen sie wieder auf
var remains_rise := 0.35           # höchstens so viele stehen beim Läuten auf, gemessen an den Angreifern der Nacht
var remains_wake := 0.4            # s zwischen zweien, die sich erheben
var bonelord_wake := 12.0          # s – so oft weckt The Bone Lord …
var bonelord_wakes := 5            # … so viele auf einmal

# --- Trupps (Etappe 5 der Mauer): die Karawane kommt in drei Trupps ---
var troop2_day := 3                # (16.12.: 20-Nächte-Lauf, vorher 4) Trupp 2 „Hauptzug“ (Ochsenkarren) kommt am Morgen dieses Tages
var troop3_day := 6                # (16.12., vorher 8) Trupp 3 „Nachzügler“ (langsam wegen Vieh)

# --- Belagerung ------------------------------------------------------------
# 31.12. (Max: „Mach den freien Modus dann aber unendlich lang“): ein Lauf endet erst, wenn das Feuer ausgeht.
var avatar_every := 20            # alle so viele Nächte kommt der Avatar der Dunkelheit, jedes Mal stärker
var curse_from := 30               # ab diesem Morgen …
var curse_every := 10              # … und dann alle so viele Tage legt sich ein weiterer Fluch über den Lauf
var siege_first_night := 2         # erste Belagerung in dieser Nacht (keine lange Schonfrist – Max) …
var siege_every := 1               # … danach jede Nacht (Balancing 30.11., vorher jede 2.)
var siege_warning := 30.0          # s Vorzeichen (vor Beginn der Nachtruhe)
var gate_health := 200.0
var slow_factor := 0.45            # verlangsamte Gegner (Aschesturm u. a.) laufen nur so schnell
var watch_warning := 5.0           # s vor der Belagerung ruft die Wache (früher: Hund)
var siege_size := 18               # Gegner in der ersten Belagerung (26.12. vorher 16)
var siege_growth := 9              # jede weitere Belagerung: so viele mehr (26.12. vorher 3: Held und Wachen sind stärker)
var siege_size_max := 140          # mehr Angreifer bringt eine normale Belagerung nie (gleichzeitig: siege_column_max, max_enemies)
var avatar_siege_size := 100       # Sturm des Avatars, mindestens … (24.12. vorher 90)
var avatar_siege_size_boss := 80   # … so groß, wenn der Hauptmann vorher besiegt wurde (24.12. vorher 70)
# Tor ausbauen (Etappe 10): Stufe 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor, 4 Eisentor – als Baustelle neben dem Tor
var gate_health_2 := 400.0         # Torleben Bohlentor (Stufe 1: gate_health)
var gate_health_3 := 700.0         # beschlagenes Tor
var gate_health_4 := 1000.0        # Eisentor
var gate_health_5 := 1300.0        # Torhaus mit zweitem Steg (19.12.)
var gate_guard_floor := 0.5         # 29.12. (Max): solange das Tor steht, fällt das Leben seiner Wachen und Schützen nie unter diesen Anteil
var gate_power_share := 0.8        # Torschaden wächst nur mit diesem Anteil der Gegnerstärke (29.12. vorher 0,5: sonst steht das Tor spät immer bei 100 %)
# Wachen (Etappe 10): Bewohner mit Speeren aus dem Lager stehen bei Belagerungen innen am Tor und stechen zu
var guard_posts := 4               # Plätze am Tor (+ 2 je Torstufe über 1)
var guard_damage := 10.0           # Schaden je Stich (× Kampftraining; 26.12. vorher 4)
var guard_interval := 2.0          # s zwischen zwei Stichen einer Wache
var guard_reach := 4.5             # m – so weit reicht der Speer (durchs Tor)
var smithy_spears_from_tools := 4  # Schmiede: liegen so viele Werkzeuge im Lager, schmiedet sie Speere, solange Wachen keinen haben
var siege_batch := 4               # so viele erscheinen auf einmal
var siege_batch_interval := 3.0    # s zwischen zwei Gruppen (nur noch ohne Trupps, siehe siege_squads)
# 24. Chat (Wunsch Max): Die Angreifer kommen als Trupp aus dem Dunkeln (etwa vom Bildschirmrand) aufs Tor zu
var siege_squads := true           # aus = wie vorher: Gruppen erscheinen direkt vor dem Tor
var siege_squad_size := 6          # so viele Angreifer je Trupp (Schwarm: + die Hälfte)
var siege_squad_interval := 6.0    # s zwischen zwei Trupps (Schwarm: halb so lang)
var siege_march_dist := 36.0       # m vom Tor – hier sammelt sich ein Trupp (im Dunkeln)
var siege_march_spread := 35.0     # Grad – so weit seitlich vom Tor kann ein Trupp herkommen
var siege_march_speed := 0.85      # Marschtempo × Tempo des langsamsten im Trupp
var siege_charge_dist := 12.0      # m vor dem Tor lösen sich die Reihen und alle stürmen los (auch sobald einer getroffen wird)
var siege_column := true           # 27. Chat (Max): ein langer Belagerungszug statt vieler kleiner Trupps (aus = Trupps)
var siege_column_max := 40         # so viele Angreifer gleichzeitig im Zug (sonst max_enemies; Leistung am Handy!)
var siege_column_share := 0.6      # so viele der Angreifer kommen im Zug, der Rest in Trupps von den Seiten (siege_march_spread)
var siege_column_width := 2        # Angreifer je Reihe im Zug
var siege_column_gap := 2.4         # m Lücke zwischen zwei Reihen im Zug (27. Chat: länger gezogen, vorher 1,2)
var siege_column_spread := 0.0    # Grad – so weit seitlich vom Tor kann der Zug herkommen
var siege_torch_share := 0.25      # 27. Chat: so viele Belagerer tragen eine Fackel (0 = keiner)
var siege_torch_radius := 4.0      # m Lichtkreis einer Fackel
var siege_torch_burn := 8.0        # s – so lange brennt eine fallen gelassene Fackel noch
var siege_march_max := 45.0        # s – spätestens dann stürmt ein Trupp los (falls er irgendwo festhängt)
var siege_night_hold := 90.0       # 23. Chat: so viele s hält die Nacht höchstens an, solange belagert wird – danach ziehen sich die Übrigen zurück
# Horde (28.12., Max): die Schwarm-Nacht (NightData „swarm“), siehe enemies/horde.gd
var horde_max := 300               # so viele kommen höchstens in einer Welle …
var horde_first := 0.6             # … und dieser Anteil der Nacht in der ersten
var horde_next := 25               # sind nur noch so viele übrig, sammelt sich die nächste Welle
var horde_always := false          # zum Ausprobieren (Werte-Menü): jede Nacht ohne Boss ist eine Horden-Nacht
var horde_muster := 5.0            # s – so lange sammeln sie sich im Dunkeln, dann bricht die Welle los
var horde_xp := 0.25               # so oft gibt einer Erfahrung (xp 1)
var horde_aggro := 9.0             # m – so nah am Helden lassen sie vom Tor ab
var horde_biters := 5              # so viele springen den Helden höchstens zugleich an
var horde_gate := 4                # so viele schaden dem Tor zugleich (die anderen drängeln nur)
var horde_raiders := 14            # fällt das Tor, brechen so viele ins Lager ein
var siege_mark_left := 3           # 23. Chat: so wenige Angreifer übrig -> sie sind markiert (auch im Dunkeln sichtbar, roter Pfeil)
var gate_dps_crawler := 2.4        # Schaden pro Sekunde am Tor (Balancing 30.11.: ×1,5)
var gate_dps_lighteater := 1.5
var gate_dps_lost := 7.5
var resident_defense_damage := 4.0 # Bewohner schießen von der Mauer (pro Pfeil)
var resident_defense_interval := 5.0 # s pro Bewohner-Schuss (geteilt durch Anzahl Bewohner; neunter Chat: vorher 3,5)
var siege_player_engage := 3.0     # m – so nah muss der Held sein, damit Belagerer ihn angreifen
# Einbruch (Balancing 30.11.): fällt das Tor, dringen die Angreifer ins Lager ein
var raid_time := 60.0              # s, dann ziehen die Übrigen mit ihrer Beute ab
var raid_extra := 6                # so viele noch nicht erschienene Angreifer strömen höchstens noch nach
var raid_plunder_seconds := 1.5    # s je geraubter Ware (Einbruch ins Lager)
var raid_loot := 4                 # so viele Waren schleppt ein Eindringling vom Lagerplatz weg, dann flieht er damit
var raid_deaths := 0.2             # höchstens dieser Anteil der Bewohner stirbt je Einbruch, dann verbarrikadieren sich die anderen
var raid_hunt_range := 14.0        # m – so weit suchen Eindringlinge im Lager nach Bewohnern
var raid_damage_factor := 0.75     # Schaden der Eindringlinge an Bewohnern im Lager (× zum Schaden draußen)
# --- Neue Gegner und Angriffsformen (18. Chat, Wunsch Max: abwechslungsreichere Belagerungen, kein Untergraben) ---
# Jede Belagerung hat eine Angriffsform (siege.gd FORMS): Sturm, Zange, Plünderzug, Schützenjagd, Rammnacht, Schwarm.
# Die erste Hälfte der Angreifer folgt der Form, der Rest greift wie bisher das Tor an. Keine Ansage.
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
var hp_breaker := 110.0       # 29.12. vorher 150: brauchte 10 Treffer
var breaker_speed := 1.3
var gate_dps_breaker := 15.0
var breaker_weight := 3
var xp_breaker := 6
var breaker_damage := 11.0         # Rammstoß gegen den Helden (vorher lost_damage 18, ohne jede Vorwarnung)
var breaker_windup := 1.3          # s Vorwarnung (Warnstreifen am Boden)
# Schildträger: Schild nach vorn, Pfeile von vorn machen kaum Schaden
var shield_night := 12
var hp_shield := 50.0         # 29.12. vorher 70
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
var crow_light_scare := 0.5        # je Sekunde im Licht eines Feuers im Dorf: so wahrscheinlich drehen sie ab
var xp_crow := 1
var enemy_power_per_day := 0.06    # Gegner werden jeden Tag stärker: Leben und Schaden +6 % je Tag (Tag 10: ×1,54, Tag 30: ×2,74, Tag 50: ×3,94; vorher 0,08 bei 10 Nächten)
var enemy_late_from := 5          # 26.12.: ab dem Tag danach kommen je Tag noch enemy_late_per_day dazu (sonst sind Nacht 8 bis 19 Routine)
var enemy_late_per_day := 0.15     # (26.12. erst 0,10 ab Tag 7: gegen den stärkeren Helden zu leicht)
var enemy_life_share := 0.45       # 29.12.: ihr Leben wächst nur mit diesem Anteil davon (Tag 10: ×1,6, Tag 20: ×2,5), der Schaden voll
# 31.12. Späte Nächte mit echter Gefahr (siege.dread, siege._turn_step)
var dread_from := 6                # „Die Dunkelheit lernt“: ab dieser Nacht passt sie sich dem Dorf an
var dread_step := 0.25             # blieb das Tor über 85 %: so viel stärker; über 60 %: 0,4 davon; unter 30 %: so viel schwächer, nach einem Einbruch dreimal
var dread_max := 2.5               # höchstens
var dread_size := 0.6              # davon mehr Angreifer (31.12.: mehr statt zähere, vorher 0,3) …
var dread_tough := 0.5             # … und mehr Schaden, Leben mit enemy_life_share davon (vorher 1,0)
var turn_from := 8                 # „Die Nacht kippt“: ab dieser Nacht …
var turn_chance := 0.5             # … folgt so oft eine zweite Nachtart (nicht in Boss-Nächten)
var turn_left := 25                # sobald höchstens so viele der ersten übrig sind …
var turn_gate := 0.8               # … und das Tor nie unter diesen Anteil fiel
var turn_size := 0.5               # Zahl ihrer Angreifer ×
# The Gravecaller (enemies/gravecaller.gd): steht weit draußen, nimmt sich die Glut der Gefallenen und ruft jeden einmal zurück
var gravecaller_from := 8          # ab dieser Nacht …
var gravecaller_chance := 0.35     # … kommt er so oft (nicht in Boss-Nächten, nicht in Bonereach)
var gravecaller_after := 18.0      # s nach dem Läuten
var gravecaller_dist := 27.0       # m vor dem Tor, dazu 12 bis 18 m seitlich
var hp_gravecaller := 550.0
var xp_gravecaller := 12
var gravecaller_wait := 2.5        # s, bis ein Gefallener aufsteht …
var gravecaller_life := 0.6        # … mit diesem Anteil seines Lebens
var gravecaller_reach := 9.0       # m – näher, und Hände greifen aus dem Boden
var gravecaller_grasp := 1.5       # m Halbmesser
var gravecaller_pause := 1.6       # s zwischen zwei Griffen
# Talg und Laternen (zones/lantern_road.gd)
var tallow_start := 4              # so viel liegt am Anfang im Lager
var tallow_kill := 0.06            # Talg je erschlagenem Gegner draußen …
var tallow_boss := 2.0             # … und je Boss
var tallow_road := 1               # kostet die Straße am Tor je Nacht …
var tallow_reach := 120.0          # … und jeder gehaltene Ort je so viele m Weg
var tallow_light := 0.8            # Intro: randvoll scheint die Laterne des Helden so viel weiter …
var tallow_might := 0.8            # … und er schlägt so viel härter

# Die Welt verschwindet (zones/unmaking.gd)
var unmake_from := 4               # ab dieser Nacht fällt ein Ort (0 = nie) …
var unmake_every := 2              # … und dann alle so viele Nächte einer
var unmake_safe := 110.0           # m ums Tor, die immer bleiben
var unmake_back := 3               # Orte, die eine überstandene Nacht des Avatars zurückgibt
var unmake_lantern := 7.0          # Lichtkreis der Laterne an einem Ort (m)
var unmake_hurt := 0.25            # tritt der Held über den Rand: Anteil seines Lebens (nie tödlich) …
var unmake_madness := 12.0         # … und Wahnsinn
var gift_watch := 1.2              # The Fallen Watch: Reichweite der Schützen ×
var gift_sisters := 0.7            # The Three Sisters: Wahnsinn draußen ×
var gift_pyre := 0.8               # The Captain's Pyre: Leben der Bosse vor dem Tor ×
# Ruine und Hüter aus dem besten Lauf (zones/ruin.gd, enemies/keeper.gd)
var ruin_until := 18               # nach dieser Nacht holt das Nichts die Ruine
var keeper_hp := 700.0             # Leben des Hüters in Nacht 5 …
var keeper_hp_day := 90.0          # … und so viel mehr je Nacht danach
var keeper_damage := 32.0          # Schaden seiner Skills (volle Wabe) in Nacht 5 …
var keeper_power_day := 0.05       # … und dieser Anteil mehr je Nacht danach
var keeper_windup := 1.0           # s Vorwarnung (Nahkampf kürzer, Rundum und große Karten länger)
var keeper_pause := 0.8            # s zwischen zwei Angriffen
var keeper_speed := 3.6
var keeper_leash := 25.0           # m vom Feuer: weiter weg folgt er nicht und heilt
var hp_shade := 45.0               # Geister seiner Wachen (ab Nacht 15)
# Runenträger (enemies/elite.gd)
var elite_night := 4                # ab dieser Nacht einer …
var elite_every := 4                # … und alle so viele Nächte einer mehr (nicht in der Horde)
var elite_hp := 4.0                # Leben ×
var elite_power := 1.25            # Schaden ×
var elite_size := 1.3
var elite_xp := 5                  # Glut ×
var elite_damage := 14.0           # Schaden seiner Zusatzkraft (× Tagesstärke)
var elite_wave_speed := 6.5        # m/s der Glutwelle
var crypt_power_share := 0.5       # 24.12.: Gegner in der Gruft wachsen nur mit diesem Anteil davon

# --- Zonen (v0.2) -----------------------------------------------------------
var hex_radius := 1.1547          # m Ecken-Halbmesser der Waben drinnen und draußen: 2 m von Mitte zu Mitte (55. Chat, vorher 6)
var smart_interval := 5.0          # s – so oft schauen freie Bewohner, was das Lager braucht
var smart_min_need := 0.15         # darunter (Lager fast voll) hilft niemand selbstständig
var smart_need_per_helper := 0.25  # jeder Helfer senkt den Bedarf etwas -> sie verteilen sich

var gate_light_radius := 12.0      # m (dreizehnter Chat: 6 → 9; 30. Chat: 12, Mitte jetzt im Tor statt 3,6 m davor – hell auf beiden Seiten) – Torfeuer: hält Kriecher vom Platz vor dem Tor fern

# --- Bewohner draußen (v0.2) ------------------------------------------------
var resident_hp := 40.0            # Leben eines Bewohners (heilt am Feuer; zuerst 25)
var resident_heal_per_second := 3.0
var worker_speed := 2.6            # m/s draußen (Holzfäller/Sammler)
# --- Wege (17. Chat; 34. Chat: im Dorf entstehen sie von selbst durch Benutzung) ---
var road_speed_gravel := 0.10      # 23. Chat: Kies – so viel schneller (vorher ein Weg für alles: +15 %)
var road_hero := true              # 23. Chat: der Held läuft auf Wegen auch schneller
var trample_speed := 0.05          # Dorf: voll ausgetretener Trampelpfad – so viel schneller (+5 %)
var trample_gain := 0.02           # Abnutzung je gelaufenem Meter auf einem Feld (2-m-Feld: ≈ 25 Durchgänge bis Trampelpfad)
var trample_fade := 0.0011         # so viel verblasst je Sekunde (Trampelpfad → weg in ≈ 2 Tagen ohne Benutzung)
var gravel_wear := 2.0             # ab dieser Abnutzung wird der Trampelpfad zu Kies (≈ 50 Durchgänge); unter 70 % davon wieder Erde
var trample_max := 3.0             # höchste Abnutzung (Kies hält ohne Benutzung ≈ 4 Tage)
var path_search := true            # Bewohner suchen sich Wege (A* auf dem Raster) – aus = Luftlinie wie früher
var path_budget := 1               # höchstens so viele Wegsuchen je Bild (Handy), sonst im nächsten Bild
var path_min_dist := 6.0           # m – kürzere Gänge gehen immer geradeaus
var carry_tidy_seconds := 25.0     # 16.12.: so viele s vor Feierabend tragen Arbeiter auch halbe Ladungen ins Lager
var worker_carry := 3              # so viel bringt ein Bewohner pro Gang mit (zuerst 2)
var porters_max := 3               # 18.12. (Max): so viele freie Bewohner folgen höchstens dem Helden als Träger
var hero_spur := 0.2               # 18.12.: Ansporn – Bewohner nah am Helden arbeiten so viel schneller …
var hero_spur_range := 6.0         # … im Umkreis von so vielen m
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
# alle avatar_every Nächte stattdessen der Avatar der Dunkelheit. Leben: siege_boss_hp + siege_boss_hp_step × (Nummer − 1),
# höchstens Nummer 4; nach der ersten Avatar-Nacht wachsen alle Bosse so schnell weiter wie ihr Gefolge (boss.gd).
var boss_night_every := 7         # 16.12.: Nacht 7 und 14 (vorher 10)
# Kleiner Boss (Wunsch Max, achter Chat): jede miniboss_every-te Belagerung (ohne großen Boss) kommt der Rottenführer.
var miniboss_every := 5
var miniboss_hp := 400.0           # Leben des ersten …
var miniboss_hp_step := 150.0      # … und so viel mehr je weiterem (5.: 400, 10.: 550, 15.: 700 …)
var miniboss_damage_step := 0.1    # Schaden × (1 + Schritt × Nummer)
var siege_boss_hp := 900.0
var siege_boss_hp_step := 500.0    # Nacht 7: 900, 14: 1400, 21: 1900, ab 28: 2400
var siege_boss_damage_step := 0.25 # Schaden × (1 + Schritt × Nummer): Nacht 7 ×1,25 … ab Nacht 28 ×2
var siege_boss_gate_dps := 5.0     # Torschaden pro Sekunde (× Schaden-Faktor des Bosses; Torbrecher ×1,5)
var siege_boss_engage := 7.0       # m – so nah muss der Held sein, damit der Boss vom Tor ablässt und ihn angreift
var avatar_hp := 1500.0            # Avatar der Dunkelheit bei seinem ersten Kommen, beim zweiten doppelt … (24.12. vorher 4000)
var avatar_damage := 1.5           # Schaden × (wie siege_boss_damage_step; 24.12. vorher 2,5)
var avatar_summon_interval := 12.0 # s – ruft so oft Kriecher aus der Dunkelheit

# --- Skills (Cast-Zeiten in s) --------------------------------------------
var cast_sickle := 0.8
var cast_bow := 0.6
var cast_ember := 0.5
var cast_bell := 1.6
var cast_modifier := 0.2
var form_windup_free := 3.0        # Wabenwert, bis zu dem eine Formen-Karte nichts kostet (20.12.)
var form_windup_per_point := 0.1   # s Ausholzeit je Wabenpunkt darüber
# Skill-Combos (24.12., skills/combo.gd; ersetzen den Schwung 1-2-3)
var combo_every := 5.0             # s Abstand zwischen zwei Combos
var combo_windup := 1.2            # s – so lange holt der zweite Schlag mindestens aus (Stille)
var combo_minor_every := 3.0       # … nach einer kleinen Combo (SkillData.COMBOS „minor“)
var combo_minor_windup := 0.7      # … Stille einer kleinen Combo
var combo_hold := 4.0              # s – so lange wartet das Liegengebliebene auf den zweiten Schlag (Dash, Pause)
var combo_damage := 3.0            # Schaden des zweiten Skills × (dazu SkillData.COMBOS „power“ und die Schadensfarbe der Wabe)
var attack_damage := 1.28          # alle Angriffe ×: so viel gab vorher der Schwung im Schnitt

# --- Skills (Wirkung) -----------------------------------------------------
var combat_range := 14.0           # m – nur wenn ein Gegner so nah ist, läuft die Leiste
var bar_range_margin := 2.0        # m – die Leiste lädt schon, wenn ein Gegner so viel weiter weg ist als die größte Angriffs-Reichweite
var sickle_damage := 12.0
var bow_damage := 9.0
var bow_range := 14.0              # m
var form_far_range := 10.0         # m so weit zielt der „Ferne Kreis“ (56. Chat, Reichweiten-Formen)
# Kampfschule (59. Chat, Wunsch Max): weitere Formen kaufen und Formen verstärken – nur Ware, kein Gold
var legacy_form_price := [20, 35, 50]   # Erbe-Asche: Form freischalten (einfach / mittel / stark, SkillData.FORMS[f][1]), 20.12.
var legacy_raise_price := [30, 60]      # Erbe-Asche: Stufe II / III freischalten
var run_form_price := [5, 8, 12]        # Asche aus dem Lager: Form in diesem Lauf kaufen (24.12.; ein Aschefänger bringt etwa 6 am Tag)
var run_raise_price := [12, 24]         # Asche aus dem Lager: in diesem Lauf auf Stufe II / III heben
var trail_time := 3.0              # Spur: Waben der letzten so vielen s
var chain_reach := 4.5             # m so weit springt sie zum nächsten Gegner
var wall_knockback := 10.0         # Querriegel stößt zurück
# Händler (59. Chat, Wunsch Max): Ware gegen Ware, kommt morgens an den Lagerplatz, geht zum Feierabend
var trader_first_day := 3          # erster Besuch an diesem Tag
var trader_every := 3              # dann alle so viele Tage
var trader_offers := 3             # so viele Tauschangebote
var trader_deal := 12.0            # Wert, den ein Angebot bringt (Holz = 1)
var trader_markup := 1.5           # so viel mehr gibt man, als man bekommt
var trader_repeats := 3            # jedes Angebot so oft
var trader_animal_chance := 0.35   # so oft hat er ein Tier für einen Stall mit freiem Platz
var trader_animal_worth := 15.0
var bell_house_reach := 4.0       # Sturmglocke: so nah am Haus zählt ein Bewohner als drinnen
var relic_pickup := 2.5            # Reliquie: so nah muss der Held kommen
var relic_deliver := 8.0           # … und so nah an den Altar, um sie abzugeben
var relic_madness := 3.0           # je Reliquie am Altar: jeden Morgen so viel weniger Wahnsinn
var relic_mood := 1.0              # … und so viel Stimmung für alle
var fire_arrow_dps := 3.0          # Technik Brandpfeile: Brand je s (so lange wie der Glutwurf)
var arrow_speed := 24.0            # m/s
var ember_damage := 6.0            # Glutwurf: Aufprall
var ember_burn_dps := 4.0          # Glutwurf: Brandschaden pro Sekunde
var ember_burn_time := 3.0         # s
var bell_damage := 10.0            # Glockenschlag
var bell_knockback := 14.0         # Stärke des Zurückstoßens
var echo_cast_multiplier := 1.6    # Echo: Angriff dauert so viel länger
var mend_heal := 8.0               # Labung: Heilung pro Treffer
var sacrifice_multiplier := 2.5    # Opferlicht: Schaden ×2,5
var sacrifice_lantern_cost := 4.0  # Opferlicht: kostet so viele Sekunden Laternenlicht

# --- Gegner ----------------------------------------------------------------
var hp_crawler := 10.0
var hp_lighteater := 20.0
var hp_lost := 55.0            # 29.12. vorher 80: brauchte 5 bis 6 Treffer, jetzt 3 bis 4
var hp_restless := 50.0           # 16.12.: Wiedergänger (unbestatteter Bewohner, kämpft wie ein Verlorener)
var hp_boss := 800.0

# Kriecher: schnell, schwach, Schwarm; lauern am Rand des Lichts und springen hinein
var crawler_speed := 5.0
var crawler_damage := 5.0
var crawler_attack_pause := Vector2(1.5, 3.5)   # s zwischen zwei Angriffen (zufällig)
var crawler_gaze_angle := 50.0     # Grad: so weit seitlich zählt noch als „angeschaut“ – dann weichen Kriecher zurück
var crawler_gaze_backoff := 3.0    # m so weit weichen angeschaute Kriecher zusätzlich zurück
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
var wall_fade_alpha := 0.45       # 27. Chat (Max: „etwas störend“): so viel Mauer bleibt vor dem Helden stehen (1 = nie durchsichtig, vorher 0,18)
var wall_fade_width := 6.0         # m – Halbmesser des Lochs in der Klippe vor dem Helden (37. Chat; vorher Breite je Seite)
var max_enemies := 16              # mehr gleichzeitig nicht (Leistung im Browser)
var spawn_min_distance := 14.0     # m – erscheinen nie näher am Hüter
var spawn_light_margin := 8.0      # 24. Chat (Max): so viele m Abstand zum Rand jedes festen Lichts (vorher 3 bzw. 2) – Belagerung ausgenommen
var xp_crawler := 1
var xp_lighteater := 2
var xp_lost := 5

# --- Stufenaufstieg --------------------------------------------------------
var xp_first_level := 8            # EP für Stufe 2
var xp_level_step := 9             # jede weitere Stufe braucht so viel mehr
# Neue Skills (20. Chat, Wunsch Max) – Werte zum Einstellen
var cast_hook := 0.9
var hook_damage := 7.0
var hook_stagger := 1.5            # s erschüttert nach dem Heranziehen
var cast_ashstorm := 1.2
var ashstorm_time := 3.0           # s
var ashstorm_dps := 6.0            # Schaden je Sekunde im Sturm
var ashstorm_slow := 0.8           # s verlangsamt (wird im Sturm laufend erneuert)
var cast_scythe := 1.0
var scythe_damage := 13.0
var scythe_madness := 1.0          # Wahnsinn je Hieb
var scythe_fear_crit := 1.75       # gegen Verängstigte
var cast_seeds := 0.9
var seeds_damage := 10.0
var seeds_radius := 1.8            # m Explosion
var seeds_life := 15.0             # s liegen sie
var cast_bind := 0.8
var bind_damage := 6.0
var bind_time := 1.5               # s gefesselt
var haste_slow_share := 0.5        # Hast „Eile“: Ausholen × 0,5
var haste_damage := 0.5            # 16.12. (Max): Angriff mit Hast macht nur so viel Schaden
var splinter_share := 0.4          # Splitter: Anteil des Schadens
var splinter_range := 5.0          # m um das Ziel
var bloodmoon_steal := 0.3
var bloodmoon_madness := 1.0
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

# --- Werkzeuge (v0.3) ------------------------------------------------------------
var tool_speed_per_level := 0.35   # jede Werkzeug-Stufe: Abbauen +35 % schneller (Hüter und Bewohner)
var tool_cost_wood := [6, 10, 16]  # Holz für Stufe 1 / 2 / 3
var tool_cost_stone := [4, 8, 14]  # Stein für Stufe 1 / 2 / 3

# --- Tag und Nacht (v0.5) ---------------------------------------------------------------
# Nacht-Anteil 0 (Tag) … 1 (Nacht): Arbeitszeit = Tag, Freizeit = Abenddämmerung, Nachtruhe = Nacht,
# zu Beginn der Arbeitszeit Morgendämmerung. Alle Tag/Nacht-Werte werden dazwischen weich überblendet.
var dawn_share := 0.05             # Anteil des Tages für die Morgendämmerung (15 s; 33. Chat: vorher 0,07)
var spawn_interval_day := 4.5      # s zwischen zwei Nachschüben am Tag (Nacht: spawn_interval_night)
var spawn_interval_night := 2.0
var max_enemies_day := 12          # höchstens so viele Gegner am Tag (Nacht: max_enemies; vorher 10)
var enemy_damage_day := 1.0        # Gegnerschaden am Tag ×1 (vorher 0,85) …
var enemy_damage_night := 1.25     # … und nachts ×1,25 (zusätzlich zum Dunkelheits-Bonus)
var lost_share_day := 0.2          # Anteil Verlorene am Nachschub am Tag …
var lost_share_night := 0.35       # … und nachts
var madness_day_factor := 0.75     # Wahnsinn draußen im Dunkeln steigt am Tag langsamer …
var madness_night_factor := 1.5    # … und nachts schneller

# --- Eigenes Leben der Bewohner (v0.4) ----------------------------------------------
var day_length := 360.0            # s – ein Tag: Arbeitszeit, Freizeit, Nachtruhe (26.12., Max: Tage zu kurz, vorher 300)
# 4 min hell, 2 min Nacht – hell bis zur Mitte der Abenddämmerung, dunkel bis zur Mitte der Morgendämmerung
var work_share := 0.625            # Anteil Arbeitszeit am Tag (225 s; vorher 165)
var free_share := 0.125            # Anteil Freizeit (45 s; der Rest, 90 s, ist Nachtruhe)
# Freizeit 15 s in der Abenddämmerung, 30 s im Dunkeln
var shift_spread := 15.0           # jeder fängt bis zu so viele s früher oder später an (und hört so viel früher/später auf)
var baker_early := 20.0            # Bäcker fangen immer so viele s früher an
var night_shift_offset := 195.0    # Nachtschicht: Arbeit 3:15–7:00 (Dämmerung bis Morgen), Freizeit morgens, Schlaf mittags
var dusk_share := 0.1              # Abenddämmerung ab Feierabend (36 s, ganz dunkel ab 4:21)
# Energie (Wunsch Max 30.11.): sinkt im Wachsein, bei 15 % macht der Bewohner Pause, Schlaf füllt sie ganz auf
var energy_awake_seconds := 180.0  # s Arbeit, bis die Energie von 100 auf 0 sinkt (sinkt nur beim Arbeiten, Kämpfen, Tragen …)
var energy_break_at := 15.0        # darunter macht er eine Pause …
var energy_break_until := 60.0     # … bis die Energie wieder so hoch ist
var energy_break_rate := 2.5       # so viel Energie pro s bringt die Pause (15 → 60 in 18 s)
# 18.12. (Max): Nachtarbeit je Gebäude – wer zum Feierabend noch Kraft hat, arbeitet weiter, bis er müde ist
var overtime_min_energy := 40.0    # so viel Energie braucht er zum Feierabend (aufgehört wird bei energy_break_at)
var overtime_speed := 0.75         # im Dunkeln arbeitet es sich langsamer
var overtime_mood := 12.0          # Stimmung − so viel nach einer ganzen Nacht (als Stress)
var meal_satiety := 34.0           # so viel Sättigung (0–100) bringt 1 Nahrung; verbraucht wird wie früher 1 Nahrung / food_seconds_per_person
var hungry_below := 25.0           # darunter MUSS gegessen werden – sofort, auch mitten in der Arbeit (Wirtshaus, sonst Lager)
var starving_below := 25.0         # (gleich wie hungry_below)
var snack_below := 60.0            # in der Freizeit: Imbiss aus dem eigenen Vorrat, wer darunter ist
var tavern_satiety_per_level := 0.15 # Wirtshaus: jede Stufe macht 1 Nahrung 15 % sättigender
var tavern_mood := 4.0             # Wirtshaus: Stimmung + (je Stufe), am Lager dagegen −3
var starve_damage := 0.5           # Leben pro s ohne jede Sättigung
# Schlafqualität (elfter Chat, Werte von Max): so schnell füllt der Schlaf die Energie (1 = in einer Nacht ganz voll)
var sleep_q_home := 1.0            # eigenes Haus
var sleep_q_fire := 0.5            # am Feuer
var sleep_fed_bonus := 0.1         # satt ins Bett (Sättigung ≥ 60)
var sleep_hungry_malus := 0.2      # hungrig ins Bett (Sättigung < 40)
var sleep_clothes_bonus := 0.1     # gute Kleidung (Stoff und Leder reichen; je Hälfte 0,05)
var sleep_couple_bonus := 0.05     # Paar im eigenen Haus
var sleep_siege_malus := 0.2       # Belagerung in der Nacht
var sleep_mood := 20.0             # Stimmung: (Schlafqualität − 0,8) × das (gut geschlafen +4, am Feuer −6)
# Eigener Antrieb in der Freizeit (elfter Chat): was am meisten fehlt
var drive_tired := 45.0            # Energie darunter: in der Freizeit früh ins Bett / Nickerchen
var drive_mood_low := 45.0         # Stimmung darunter: Gesellschaft, Kirche, Wirtshaus suchen
var drive_social_mood := 3.0       # Stimmung + nach einer Runde am Feuer
var drive_church_mood := 6.0       # Stimmung + nach einem Gebet am Altar (Trauer lässt schneller nach)
var drive_practice := 0.6          # Chance, in der Freizeit zu üben (Fleißige +0,25, Ängstliche −0,2)
var drive_practice_time := 20.0    # s Üben an der Arbeitsstelle (nur lernen, nichts herstellen)
var pantry_max := 2                # so viel Nahrung passt in den eigenen Vorrat (Max: nicht zu viel bunkern; zuerst 6)
var train_seconds_per_level := 120.0 # s Training für eine Kampf-Stufe
var combat_max := 5
var attack_slow_start := 1.6       # Bewohner ohne Kampf-Übung greifen so viel langsamer an (×); mit Stufe 5 normal
var courtship_needed := 25.0       # s gemeinsame Zeit am Feuer, bis zwei ein Paar werden
var child_chance := 0.45           # pro Nacht für ein Paar mit Haus (vorher 0,35 – Max: mehr Bewohner)
var child_grow := 600.0            # s bis ein Kind erwachsen ist (2 Tage)

# --- Denkende Bewohner (19.12.) ------------------------------------------------------
var ledger_days := 2.0             # Dorfgedächtnis: über so viele Tage wird die Bilanz (pro Tag) gerechnet
var duty_min_energy := 35.0        # Freizeit-Pflicht: nur wer noch so viel Kraft hat, hilft bei Feuer und Essen
var duty_food_days := 2.0          # Essen gilt als knapp, wenn es keine so viele Tage mehr reicht
var duty_fire_margin := 60.0       # Holz gilt als knapp, wenn das Feuer nicht bis zum Morgen + so viele s brennt
var duty_helpers := 0.15           # so ein Anteil der Erwachsenen hilft höchstens gleichzeitig (mind. 2)
var duty_load := 3                 # so viel holt bzw. kocht ein Helfer auf einmal
var wits_noise := 0.12             # Nutzen-Rechnung: Zufall je Klugheits-Stufe unter 5 (Klugheit 1: ±0,48 → oft nicht das Beste)
var council_interval := 15.0       # Dorfrat: so oft (s) schaut er nach dem größten Engpass
var council_per_house := 4        # Dorfrat: höchstens 1 + Bewohner / 4 Wohnhäuser
var plea_interval := 120.0         # Bitten an den Hüter: so viele s (bis × 1,5) zwischen zwei Bitten (Max: alle 2–3 min)
var plea_range := 25.0             # nur Bewohner in so vielen m um den Held kommen zu ihm
var plea_enemy_range := 16.0       # kein Gegner so nah am Held
var plea_walk := 30.0              # s, um zum Held zu gehen (sonst gibt er auf)
var plea_wait := 25.0              # s wartet er auf eine Antwort (dann: vergessen, −2 Stimmung und Treue)
var plea_mood := 8.0               # erfüllte Bitte: Stimmung + (gebrochenes Versprechen: −das 1,5-Fache)
var plea_loyalty := 8.0            # bricht der Hüter sein Wort, verliert er bei den Angehörigen halb so viel Meinung
var plea_errand := 8               # Botengang: so viel Holz/Nahrung/Stein soll der Held bringen
var council_store_dist := 18.0     # Dorfrat: stehen drei Werkstätten weiter vom nächsten Lager, will er ein Vorratslager
var council_iron := 5              # Dorfrat: ab so viel Eisen im Lager will er Köhlerei und Schmiede
var council_gate_day := 8          # Dorfrat: ab diesem Tag will er das beschlagene Tor (Stufe 3) von sich aus
var council_clear_days := 3        # Dorfrat: so viele Tage dürfen die Bäume auf einem Bauplatz brauchen, sonst gibt er ihn auf
var council_wits := 4              # Dorfrat: nur wer mindestens so klug ist, wird Vorsteher (sonst ruht der Rat)
var duty_mood := 1.0               # kostet so viel Stimmung (viel weniger als Hunger)

# --- Wahnsinn (v0.3) -----------------------------------------------------------
var madness_dark_rate := 0.15      # pro s draußen außerhalb fester Lichtquellen
var madness_low_lantern_rate := 0.35 # zusätzlich pro s, wenn die Laterne unter 30 % ist
var madness_empty_rate := 1.0      # zusätzlich pro s, wenn die Laterne leer ist
var madness_fire_recover := 0.3    # pro s am Feuer (langsam – Ruhe kostet Zeit)
var madness_death_relief := 25.0   # der Tod klärt den Geist etwas
var madness_damage_per_stage := 0.1 # +10 % Schaden je Wahn-Stufe (25 / 50 / 75)
var madness_dark_offer := 25.0     # ab so viel Wahnsinn bietet der Stufenaufstieg dunkle Skills an
var madness_full_drain := 2.0      # Leben pro s bei 100 Wahnsinn
var madness_sight := 50.0         # 16.12. (Max): ab so viel Wahnsinn sieht der Held im Dunkeln alles und kann es angreifen
var cast_rift := 0.7               # Schattenriss
var rift_damage := 14.0
var rift_madness := 0.25           # Wahnsinn pro Einsatz
var cast_scream := 1.2             # Leerenschrei
var scream_damage := 8.0
var scream_fear := 2.5             # s fliehen die Gegner
var scream_madness := 0.4
var pact_madness := 0.6            # Schattenpakt
# Licht-Skills (v0.3): senken den Wahnsinn – und sind stärker, je wahnsinniger man ist
var cast_purge := 1.0              # Läuterung
var purge_damage := 8.0
var purge_madness := 0.6           # so viel Wahnsinn senkt ein Einsatz
var cast_lance := 0.9              # Lichtlanze
var lance_damage := 12.0
var lance_madness := 0.3
var vigil_madness := 1.0           # Andacht (Modifikator)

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

var cast_dome := 0.8               # Lichtkuppel (18.12., Max): weiße Halbkugel um den Helden
var dome_time := 6.0
var dome_amount := 25.0            # fängt so viel Schaden ab
var dome_per_level := 8.0          # … mehr je Stufe (und +1 s)
var dome_radius := 2.0             # m (Max: mindestens so hoch wie der Held, 1,83 m); Geschosse zerschellen am Rand,
var dome_radius_per_level := 0.35  # … Gegner werden hinausgestoßen. Wächst mit der Stufe (Max), Stufe 5 = 3,4 m

# --- Bewohner mit Eigenleben (v0.3) ----------------------------------------------
var mood_start := 60.0             # Stimmung 0–100
var mood_rate := 0.1               # so schnell (pro s) nähert sich die innere Ruhe ihrem Zielwert
var mood_on_death := 12.0          # stirbt jemand, sinkt die Stimmung aller (als Stress)
# Bewusstsein (30.12., resident_mind.gd): Antrieb, Ruhe, Rausch, Stress, Erinnerungen
var drive_half := 200.0            # s, bis Freude oder Enttäuschung halb verflogen ist
var rush_half := 45.0              # s, bis der Rausch halb verflogen ist
var rush_debt := 0.5               # so viel Antrieb kostet er danach (Kater)
var rush_painless := 50.0          # ab so viel Rausch spürt er keine Angst: hält länger stand
var siege_fear := 6.0              # eine Belagerung beginnt: Stress für alle (Stimmung −)
var driven_at := 76.0              # ab so viel Antrieb sagt und zeigt er, dass es läuft
var stress_half := 360.0           # s, bis Stress halb abgebaut ist (im Schlaf und bei innerer Ruhe schneller)
var stress_sleep := 0.002          # Schlafqualität − je Punkt Stress
var habit_step := 0.35             # Gewöhnung je Mal (Bier, Wirtshaus, gehaltene Nacht) …
var habit_loss := 0.8              # … so viel Freude geht bei voller Gewöhnung verloren
var habit_half := 1.5              # … Tage, bis sie halb verflogen ist
var trust_max := 25.0              # Meinung über den Hüter: höchstens so viel aus Kleinigkeiten (Antworten auf Bitten)
var trust_half := 4.0              # … Tage, bis das halb verblasst ist
var memory_max := 5                # so viele Erinnerungen behält ein Bewohner
var save_window := 8.0             # s: erschlägt der Hüter seinen Angreifer so schnell, war das eine Rettung …
var save_below := 0.6              # … wenn der Bewohner höchstens so viel Leben hatte
var shun_days := 1                 # so viele Tage meidet er den Ort, an dem ein Angehöriger starb …
var shun_range := 16.0             # … in diesem Umkreis (m)
var shun_keeper := 30.0            # Meinung darunter: dreht dem Hüter den Rücken zu
var sit_time := 6.0                # s, die der Hüter bei einem Leidenden bleibt, bis es ihm hilft (einmal am Tag) …
var sit_range := 3.5               # … so nah (m)
var sit_relief := 10.0             # … Stimmung +
var promise_hope := 4.0            # Vorfreude auf ein Versprechen
var comfort_time := 9.0            # s Beistand durch Angehörige
var comfort_walk := 30.0           # s sucht er ihn höchstens
var comfort_relief := 12.0         # so viel Stimmung bringt das (× 0,6–1,6 nach der Ruhe des Helfers) …
var comfort_cost := 0.25           # … dieser Anteil geht als Stress auf den Helfer über
var calm_helper := 65.0            # innere Ruhe, ab der jemand auch Einsame tröstet
var quarrel_stress := 4.0          # misslingt es, streiten sie: Stimmung − für beide
var cover_work := 1.25             # wer für einen Erschöpften einspringt, arbeitet so viel schneller
var musing_pause := 25.0           # Sprüche über den Köpfen: so viele s Ruhe nach jedem (bis × 1,8)
var musing_range := 13.0           # … nur in diesem Umkreis um den Helden
var musing_again := 2              # … dieselbe Erinnerung oder derselbe Zustand frühestens nach so vielen Tagen
# 24. Chat (Wunsch Max): Stolz – wer besser wird oder etwas geschafft hat, bekommt Antrieb (Stimmung +, verfliegt).
var pride_skill := 2.0             # neue Stufe in einer Fertigkeit (Bauen, Holz, Kampf …)
var pride_work := 0.5              # Arbeit geschafft: Ware hergestellt, Ladung abgeliefert …
var pride_work_cooldown := 30.0    # … höchstens alle so viele s einmal (sonst stiege es bei schnellen Arbeiten zu schnell)
var pride_built := 1.5             # Baustelle fertig (alle, die mitgebaut haben)
var pride_free := 2.0              # in der Freizeit etwas geschafft: eigenes Haus, Steindolch, Gemüsegarten
var grief_time := 240.0            # s Trauer des Verbundenen
var desert_mood := 15.0            # darunter kann ein Bewohner die Festung verlassen
var desert_chance := 0.25          # Chance pro Minute

# --- Sicht (v0.3) -----------------------------------------------------------
var sight_enabled := true          # false = alle Gegner immer sichtbar (wie v0.2)
var sight_near := 3.5              # m – so nah sieht man einen Gegner auch im Dunkeln ganz
var sight_range := 24.0            # m – weiter weg sieht man nichts (auch keine Augen)
# Dunkelheit (Wunsch Max, dreizehnter Chat): außerhalb des Lichts sieht man (fast) nichts – und schießt auch nicht darauf.
var darkness_night := 0.96         # so dunkel nachts außerhalb des Lichts (1 = schwarz)
var village_sight := true          # 16. Chat (Max): Sicht und Schatten auch im Dorf – dort so dunkel wie draußen (false = altes dämmriges Dorf)
var brightness := 0.45             # 39. Chat (Max: „heller“): 0,25 → 0,45. 33. Chat (Max: „zu dunkel“): hellt die Dunkelheit überall auf (0 = wie vorher, 1 = ganz weg) – nur Bild
var look_ash_fall := 0.45          # m/s – so schnell rieselt die Asche herab (wie Schnee)
var look_ash := true               # Asche und Glut in der Luft (nur im Licht sichtbar, am Tag schwach überall)
# 20. Chat: Asche als echte 3D-Flocken (scripts/ash_fall.gd, shaders/ash.gdshader) statt im Dunkelheits-Shader gemalt
var look_ash_count := 650          # so viele Flocken gleichzeitig (weniger = schneller am Handy)
var look_ash_size := 0.1           # m – Größe einer Flocke
var look_ash_bright := 1.0         # Helligkeit der Flocken
var look_ash_top := 5.5            # m – so hoch beginnen sie zu fallen
var look_cold := true              # 20. Chat: kaltes Licht (Kirche, Runen, Schreine, Segen) leuchtet bläulich ins Dunkel – nur Bild
var look_sparks := 16              # 20. Chat: Funken über jedem Feuer (je Feuer; 0 = aus)
var look_ash_lie := 3.5            # s – so lange liegen sie am Boden und verglimmen
var look_halos := 10               # Lichtschein für so viele Lichter (die nächsten) – weniger = schneller (Handy)
var look_react := true             # Nacht reagiert: Licht breitet sich aus/wird verschluckt, Belagerung dichter, Boss-Nacht rötlich
var day_sight := 11.0              # m – am Tag sieht man so weit (Held, Türme, Bewohner); nachts nur, was im Licht steht
var day_glow := 1.0                # 30. Chat (Max): am Tag im Sichtfeld (bis day_sight) hell wie „Morgengrauen“ (0 = aus, 1 = so hell)
var day_calm_distance := 16.0      # m – 33. Chat: am Tag weichen Gegner so weit vor Held und Bewohnern zurück (greifen nur an, wenn angegriffen)
var threat_range := 8.0            # m – kommt ein Gegner so nah auf einen Bewohner zu, wehrt der sich (vorher nicht)
# Schatten „Weg 2“ (Wunsch Max, 16. Chat): Bäume, Felsen und Gebäude werfen Schatten in der Dunkelheit – dahinter ist
# es so dunkel wie ohne Licht, und das zählt auch im Spiel (Gegner dort unsichtbar, Türme/Bewohner sehen sie nicht).
var shadows := true                # Schatten an (false = Licht geht durch alles hindurch)
var shadow_tree_r := 0.38          # m – so breit (Halbmesser) ist der Schatten eines Baums (23.12.: echte Größe, vorher 0,3)
var shadow_rock_k := 0.8           # Felsen: Schatten-Halbmesser = Felsgröße × das
var shadow_building_k := 0.45      # Gebäude: Schatten-Halbmesser = kürzere Seite × das (als Kreis angenähert)
var shadow_figure := 0.22          # m – 17.12. (Midjourney-Bild): Held und Bewohner werfen so breite Schatten vom Feuer weg (0 = keine; nur Bild)
var shadow_soft := 0.5             # wie weich der Rand ist (größer = weicher; wird nach hinten weicher)
var shadow_lights := 12            # nur so viele Lichter (die nächsten zum Helden) zeigen im Bild Schatten (Leistung)
var shadow_per_light := 14         # höchstens so viele Schattenwerfer je Licht (die nächsten zum Licht)
var attacker_reveal := 2.5        # 37. Chat (Max): s – wer den Helden trifft, ist so lange sichtbar (auch hinten/im Dunkeln)
var eyes_range := 9.0              # m – so nah sieht man im Dunkeln kurz die glühenden Augen (19.12.: vorher 4,5)
var sight_min_radius := 6.0        # m – so nah sieht man Gegner immer, auch ohne Laterne und Feuer (19.12., Max)

# --- Kamera ----------------------------------------------------------------
var camera_width := 14.0           # wie viele Meter waagerecht ins Bild passen (Hochformat)
var ui_scale_pc := 0.7            # Bedienung am PC (nicht am Handy) so groß (Wunsch Max 2.12.: Knöpfe und Leiste waren zu groß)
var strike_wait := 0.6            # s – so lange wartet ein ausgeholter Schlag, bis jemand im Feld steht
var hit_stop := 0.055              # s – so lange steht ein Gegner, den der Held trifft (schwer: × 1,7)
var hit_push := 3.6                # Rückstoß eines Treffers (Kriecher rund 0,4 m, schwer: × 1,4 Tempo)
var kill_fling := 9.0              # m/s – so schnell fliegt ein erschlagener Kriecher weg
var impact := 1.0                 # 60. Chat: Wucht – Kamerastoß, Funken (0 = aus, 2 = doppelt)
var blood := 1.0                  # 22.12. (Max): Blut bei Treffern und Tod (0 = aus, 2 = doppelt)
var camera_follow := 0.0           # 0 = Kamera klebt direkt am Hüter; >0 = weiches Folgen

# --- Touch-Steuerung -------------------------------------------------------
var joystick_radius := 110.0       # Pixel (bezogen auf 720×1280)
var joystick_deadzone := 0.15      # so weit muss man schieben, bevor es losgeht
var joystick_analog := false       # false = sofort volle Geschwindigkeit
var button_radius := 80.0


# --- Speicherstand ------------------------------------------------------------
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
	process_mode = Node.PROCESS_MODE_ALWAYS


## 21.12. (Akku sparen): Bildrate 30, in Menüs/Pause 15 – die 3D-Welt steht dann ohnehin.
func _process(_delta: float) -> void:
	var fps := (15 if get_tree().paused else 30) if power_save else 0
	if Engine.max_fps != fps:
		Engine.max_fps = fps


## Wert je nach „Battery Saver“ (power_save): `full` bei voller Pracht, sonst `saver`.
func eco(full, saver):
	return saver if power_save else full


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


## Tastenbelegung: WASD/Pfeile bewegen, Leertaste Dash, 1 Trank, Q Menü „Leiste“, B „Bewohner“, L „Lager“, R Leiste umbauen, E Bauen, F Turm/Reise, C Sammeln, G Träger, V Leiste Normal/Dauer/Aus.
func _setup_input() -> void:
	_bind("move_left", [KEY_A, KEY_LEFT])
	_bind("move_right", [KEY_D, KEY_RIGHT])
	_bind("move_up", [KEY_W, KEY_UP])
	_bind("move_down", [KEY_S, KEY_DOWN])
	_bind("dash", [KEY_SPACE])
	_bind("bar_toggle", [KEY_R])      # Leiste umbauen
	_bind("interact", [KEY_E])        # Bauen / Verbessern / Fackel
	_bind("auto_attack", [KEY_V])     # Leiste: Normal → Dauer → Aus (17. Chat)
	_bind("ultimate", [KEY_U])        # Ultimate „Morgengrauen“ (20. Chat)
	_bind("gather", [KEY_C])          # Sammeln an/aus (17. Chat: nicht mehr automatisch)
	_bind("porters", [KEY_G])         # Träger: 0 → 1 → 2 → 3 → 0 (18.12.)
	_bind("gate_upgrade", [KEY_T])    # Tor verstärken (vorher auch F – lag mit der Schnellreise auf einem Platz)
	_bind("crypt_map", [KEY_M])       # Karte der Gruft
	_bind("menu_bar", [KEY_Q])        # Menü „Leiste“ (Wunsch Max; vorher L)
	_bind("menu_people", [KEY_B])     # Menü „Bewohner"
	_bind("menu_stock", [KEY_L])      # Menü „Lager“ (Etappe 2 der Mauer)
	_bind("menu_build", [KEY_N])      # Menü „Bauen“ (Etappe 4 der Mauer)
	_bind("menu_talents", [KEY_K])    # Menü „Ausrüstung“ (Rüstung, Wachen, Runen)


func _bind(action: String, keys: Array) -> void:
	if not InputMap.has_action(action):
		InputMap.add_action(action, 0.05)
	for k in keys:
		var ev := InputEventKey.new()
		ev.physical_keycode = k
		InputMap.action_add_event(action, ev)
