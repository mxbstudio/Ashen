## Werte-Menü: wichtige Spielwerte im Spiel mit − / + verändern und sofort ausprobieren.
## "Änderungen anzeigen" listet alles auf, was vom Standard abweicht – zum Abschreiben
## oder Kopieren, damit wir die Werte danach fest in config.gd übernehmen.
## Pausiert das Spiel, solange es offen ist. Gilt bis zum Schließen des Browsers
## (auch "Neu starten" behält die eingestellten Werte).
extends Control

@export var touch_controls: Control

const PerfTest := preload("res://scripts/perf_test.gd")
const SoundPanel := preload("res://scripts/ui/sound_panel.gd")

## [Anzeigename, Wert in Config (oder "sfx"), Minimum, Maximum, Schritt, Hinweis]
## Einträge mit nur einem Text sind Überschriften.
const ENTRIES := [
	["Ansicht"],
	["Mauer vor dem Helden: Deckkraft", "wall_fade_alpha", 0.05, 1, 0.05, "1 = nie durchsichtig (vorher 0,18)"],
	["Mauer durchsichtig: Breite", "wall_fade_width", 2, 20, 1, "m"],
	["Grafik: Blender-Modelle (1 = an, 0 = alt)", "blender_models", 0, 1, 1, "Gegner: ab dem nächsten"],
	["Tilt-Shift-Look (1 = an, 0 = aus)", "miniature", 0, 1, 1, ""],
	["Tilt-Shift: Unschärfe oben/unten", "miniature_blur", 1, 20, 1, ""],
	["Tilt-Shift: scharfer Streifen", "miniature_inner", 0.02, 0.4, 0.01, "halbe Höhe"],
	["Tilt-Shift: Übergang", "miniature_soft", 0.05, 0.6, 0.05, ""],
	["Miniatur: Dunkelheit am Rand", "miniature_dark", 0, 1, 0.05, "0 = aus"],
	["Miniatur: Wabern bei Wahnsinn", "miniature_wave", 0, 3, 0.25, "0 = nie"],
	["Leisten am Helden: Breite (px)", "hero_bar_width", 3, 14, 1, "vorher 11"],
	["Karren: Waren pro Fahrt", "cart_capacity", 6, 30, 1, ""],
	["Feuer & Vorräte"],
	["Holz am Start", "fire_wood_start", 5, 60, 5, "ab Neustart"],
	["Getreide am Start", "food_start", 5, 300, 5, "ab Neustart"],
	["Werkzeug am Start", "tools_start", 0, 20, 1, "ab Neustart"],
	["Saatgut am Start", "seed_start", 0, 100, 5, "ab Neustart"],
	["Werkzeug hält … Einheiten", "tool_units_per_tool", 20, 600, 20, ""],
	["Ohne Werkzeug: Tempo ×", "no_tool_speed", 0.1, 1.0, 0.1, ""],
	["Träger: Einheiten pro Gang", "carrier_load", 1, 10, 1, ""],
	["Träger: Tempo m/s", "carrier_speed", 1, 6, 0.2, ""],
	["Nachbarn beliefern sich bis (m)", "neighbor_radius", 0, 20, 1, "0 = aus"],
	["Bauen: Arbeit pro Baustelle (s)", "build_seconds", 10, 180, 5, ""],
	["Bauen: Bauleute pro Baustelle", "builders_per_site", 1, 4, 1, ""],
	["Stein am Start", "stone_start", 0, 40, 2, "ab Neustart"],
	["Feuer: Sekunden pro Holz", "fire_seconds_per_wood", 5, 60, 5, ""],
	["Nahrung: Sekunden pro Bewohner", "food_seconds_per_person", 60, 600, 30, ""],
	["Lager: Holz ohne Vorratslager", "wood_cap", 10, 400, 10, ""],
	["Lager: Nahrung ohne Vorratslager", "food_cap", 50, 800, 50, ""],
	["Bewohner"],
	["Bewohner am Start", "residents_start", 1, 12, 1, "ab Neustart"],
	["Neuer Bewohner alle … s", "survivor_interval", 60, 900, 30, ""],
	["Wohnplätze am Lagerfeuer", "fire_places", 0, 20, 1, ""],
	["Wohnplätze je eigenem Haus", "hut_places", 1, 4, 1, ""],
	["Unterstand: Schlafplätze", "shelter_beds", 2, 10, 1, ""],
	["Höchstzahl Bewohner (Leistung)", "residents_max", 40, 200, 10, ""],
	["Kind: Chance je Nacht (Paar mit Haus)", "child_chance", 0, 1, 0.05, ""],
	["Können: Übung für Stufe 1 (s)", "skill_xp_base", 20, 600, 10, ""],
	["Können: schneller je Stufe", "skill_bonus", 0, 0.5, 0.05, ""],
	["Eigener Garten: s pro Gemüse", "home_garden_seconds", 30, 600, 15, ""],
	["Energie: s Arbeit bis leer", "energy_awake_seconds", 60, 900, 15, ""],
	["Energie: Pause unter … %", "energy_break_at", 0, 50, 5, "0 = keine Pausen"],
	["Energie: Pause bis … %", "energy_break_until", 20, 100, 5, ""],
	["Energie: Erholung pro s in der Pause", "energy_break_rate", 0.5, 10, 0.5, ""],
	["Bewohner: Leben", "resident_hp", 5, 100, 5, ""],
	["Schaden an Bewohnern ×", "resident_damage_factor", 0.0, 2.0, 0.1, "0 = harmlos"],
	["Arbeiter: Einheiten pro Gang", "worker_carry", 1, 8, 1, ""],
	["Arbeiter: Sekunden pro Einheit", "worker_gather_seconds", 1, 15, 0.5, ""],
	["Arbeiter: Tempo m/s", "worker_speed", 1, 6, 0.2, ""],
	["Draußen: Holz & Pilze"],
	["Holz pro Baum", "tree_wood", 10, 300, 10, "neue Bäume"],
	["Nahrung pro Pilzstelle", "food_per_node", 1, 20, 1, "nach Nachwachsen"],
	["Pilze wachsen nach … s", "resource_regrow", 30, 600, 15, ""],
	["Pilzzucht: wächst schneller ×", "mushroom_farm_factor", 1, 10, 0.5, ""],
	["Pilzzucht: Nahrung je Stelle", "mushroom_farm_yield", 1, 15, 1, ""],
	["Stein pro Felsen", "rock_stone", 2, 50, 1, "nach Nachwachsen"],
	["Held: Trage", "carry_capacity", 0, 30, 1, ""],
	["Fackeln"],
	["Kleine Fackel: Brenndauer s", "small_torch_seconds", 30, 600, 15, "neue Fackeln"],
	["Kleine Fackel: Lichtradius m", "small_torch_radius", 2, 10, 0.5, ""],
	["Feuerstelle: Stein", "firepit_stone_cost", 1, 30, 1, ""],
	["Feuerstelle: Lichtradius m", "firepit_light_radius", 4, 15, 1, ""],
	["Feuerstelle: Sekunden pro Holz", "firepit_seconds_per_wood", 20, 300, 10, ""],
	["Fackel: Holz zum Errichten", "torch_build_cost", 1, 15, 1, ""],
	["Fackel: Sekunden pro Holz", "torch_seconds_per_wood", 20, 300, 10, ""],
	["Fackel: Lichtradius m", "torch_light_radius", 4, 14, 1, ""],
	["Lichtfresser-Raubzug alle … s", "torch_raid_interval", 15, 240, 15, ""],
	["Lichtfresser saugt Fackel s/s", "torch_drain_lighteater", 1, 20, 1, ""],
	["Kl. Wachturm: Turmwachen", "outpost_guards", 1, 5, 1, ""],
	["Wachturm-Fackel: Lichtradius m", "outpost_light", 2, 10, 0.5, "neue Türme"],
	["Wachturm-Fackel: Glut s", "outpost_torch_fuel", 5, 200, 5, ""],
	["Fackel: Bote bringt Brennstoff unter", "torch_courier_below", 0, 1, 0.05, "Anteil"],
	["Laterne: Eisen", "lantern_iron", 0, 5, 1, ""],
	["Laterne: Bretter", "lantern_boards", 0, 10, 1, ""],
	["Laterne: brennt länger ×", "lantern_burn_factor", 1, 10, 0.5, "je Holzkohle"],
	["Laterne: Lichtfresser saugt ×", "lantern_drain_factor", 0.1, 1, 0.05, ""],
	["Laterne: Lichtradius ×", "lantern_radius_factor", 1, 2, 0.05, ""],
	["Gebäude"],
	["Pilzkeller: Sekunden pro Nahrung", "mushroom_seconds_per_food", 10, 120, 5, ""],
	["Trümmerhof: Sekunden pro Holz", "scrapyard_seconds_per_wood", 10, 120, 5, ""],
	["Werkstatt: Sekunden pro Bogen", "bow_craft_seconds", 10, 300, 10, ""],
	["Bogen: Holz", "bow_wood_cost", 1, 20, 1, ""],
	["Bewohner-Bogen: Schaden", "resident_bow_damage", 1, 30, 1, ""],
	["Bewohner draußen: s pro Schuss", "resident_bow_interval", 0.5, 6, 0.1, ""],
	["Mauer-Schützen: s pro Schuss (geteilt)", "resident_defense_interval", 1, 12, 0.5, ""],
	["Schlaf und Freizeit"],
	["Schlaf: eigenes Haus", "sleep_q_home", 0.1, 1.5, 0.05, "Anteil"],
	["Schlaf: Fachwerkhaus", "sleep_q_timber", 0.1, 1.5, 0.05, "Anteil"],
	["Schlaf: Unterstand", "sleep_q_shelter", 0.1, 1.5, 0.05, "Anteil"],
	["Schlaf: am Feuer", "sleep_q_fire", 0.1, 1.5, 0.05, "Anteil"],
	["Schlaf: satt ins Bett +", "sleep_fed_bonus", 0, 0.5, 0.05, ""],
	["Schlaf: hungrig ins Bett −", "sleep_hungry_malus", 0, 0.5, 0.05, ""],
	["Schlaf: gute Kleidung +", "sleep_clothes_bonus", 0, 0.5, 0.05, ""],
	["Schlaf: Paar im eigenen Haus +", "sleep_couple_bonus", 0, 0.5, 0.05, ""],
	["Schlaf: Belagerung −", "sleep_siege_malus", 0, 0.5, 0.05, ""],
	["Schlaf: Stimmung je Qualität", "sleep_mood", 0, 60, 5, ""],
	["Freizeit: müde unter Energie", "drive_tired", 0, 100, 5, "früh ins Bett"],
	["Freizeit: Stimmung heben unter", "drive_mood_low", 0, 100, 5, ""],
	["Freizeit: Stimmung + Gesellschaft", "drive_social_mood", 0, 20, 1, ""],
	["Freizeit: Stimmung + Kirchgang", "drive_church_mood", 0, 20, 1, ""],
	["Stolz: höchstens Stimmung +", "pride_max", 0, 20, 1, "besser geworden / etwas geschafft"],
	["Stolz: neue Fertigkeits-Stufe +", "pride_skill", 0, 10, 0.5, ""],
	["Stolz: Arbeit geschafft +", "pride_work", 0, 5, 0.25, "höchstens alle 30 s"],
	["Stolz: Freizeit-Projekt +", "pride_free", 0, 10, 0.5, "Haus, Dolch, Garten"],
	["Freizeit: Chance zu üben", "drive_practice", 0, 1, 0.05, "Anteil"],
	["Freizeit: Üben an der Arbeitsstelle s", "drive_practice_time", 5, 60, 5, ""],
	["Patrouillen (Wachstube)"],
	["Patrouille: Plätze je Stufe", "patrol_per_level", 1, 6, 1, ""],
	["Patrouille: Sichtweite (m)", "patrol_sight", 4, 30, 1, ""],
	["Patrouille: Speer-Schaden", "patrol_spear_damage", 1, 20, 0.5, "× Kampf"],
	["Patrouille: s zwischen Stichen", "patrol_stab_interval", 0.5, 5, 0.1, ""],
	["Patrouille: Ausbildung bis Kampf-Stufe", "patrol_min_combat", 0, 5, 0.5, ""],
	["Patrouille: höchste Kampf-Stufe", "patrol_combat_max", 5, 12, 1, ""],
	["Patrouille: Übung unterwegs", "patrol_train", 0, 1, 0.05, "Anteil"],
	["Patrouille: Nahkampf bis Gegner-Leben", "patrol_engage_hp", 5, 100, 5, "je Patrouille"],
	["Patrouille: Abstand zu Starken (m)", "patrol_keep_away", 2, 15, 1, ""],
	["Patrouille: heim unter Leben", "patrol_flee_hp", 0.1, 0.9, 0.05, "Anteil"],
	["Patrouille: wieder hinaus ab Leben", "patrol_heal_first", 0.3, 1, 0.05, "Anteil"],
	["Friedhof"],
	["Friedhof: Gräber je Stufe", "cemetery_graves", 4, 30, 1, ""],
	["Friedhof: Trauer schneller um", "cemetery_grief", 0, 2, 0.1, "Anteil"],
	["Totengräber: Trauer zusätzlich schneller um", "gravedigger_grief", 0, 2, 0.1, "Anteil"],
	["Totengräber: Arbeit je Bestattung", "burial_seconds", 5, 120, 5, "s"],
	["Trauerfeier: Trauer weniger", "burial_grief", 0, 240, 5, "s"],
	["Trauerfeier: Stimmung", "burial_mood", 0, 20, 1, "Punkte"],
	["Turm besteigen: kl. Wachturm Reichweite +", "outpost_climb_range", 0, 15, 1, "m"],
	["Wehrgang: Hüter Reichweite +", "wallwalk_climb_range", 0, 15, 1, "m"],
	["Wehrgang: Schützen-Posten", "wallwalk_posts", 0, 14, 1, ""],
	["Wehrgang: Schützen Reichweite +", "wallwalk_range_bonus", 0, 10, 0.5, "m"],
	["Turm besteigen: Weitblick (Laterne ×)", "tower_lantern_mult", 1, 3, 0.1, "×"],
	["Grabbesuch: Trauer weniger (s)", "grave_visit_grief", 0, 240, 10, ""],
	["Grabbesuch: Stimmung +", "grave_visit_mood", 0, 20, 1, ""],
	["Hilfe unter Bewohnern"],
	["Helfen: Umkreis (m)", "help_range", 0, 30, 1, ""],
	["Helfen: höchstens so viele", "help_max", 0, 10, 1, ""],
	["Helfen: höchstens s", "help_time", 5, 60, 5, ""],
	["Faust: Schaden", "fist_damage", 0, 10, 0.5, ""],
	["Steindolch: Schaden", "dagger_damage", 0, 20, 0.5, ""],
	["Stich/Schlag alle … s", "help_melee_interval", 0.5, 5, 0.1, ""],
	["Freizeit: Chance für Dolch-Projekt", "dagger_chance", 0, 1, 0.05, "Anteil"],
	["Pfeile"],
	["Pfeile aus 1 Holz", "arrows_per_wood", 1, 30, 1, ""],
	["Werkstatt: Sekunden pro Pfeil-Bündel", "arrow_craft_seconds", 5, 120, 5, ""],
	["Pfeile vorrätig halten", "arrow_stock_target", 0, 2000, 50, ""],
	["Pfeile: Anteil zum Einsammeln", "arrow_recover", 0, 1, 0.05, ""],
	["Pfeile: so viele trägt einer", "arrow_carry", 5, 100, 5, ""],
	["Pfeile: Umweg für beiläufiges Einsammeln (m)", "arrow_detour", 0, 15, 1, ""],
	["Steinwurf: Anteil Schaden", "stone_throw_damage", 0.1, 1, 0.05, ""],
	["Steinwurf: Anteil Reichweite", "stone_throw_range", 0.2, 1, 0.05, ""],
	["Felder"],
	["Feld: Wachsen bis reif (s)", "field_grow_seconds", 60, 1800, 60, ""],
	["Feld: Garben je Rasterfeld", "field_yield", 1, 8, 1, ""],
	["Feld: Säen s je Rasterfeld", "field_sow_seconds", 1, 30, 1, ""],
	["Feld: Ernten s je Rasterfeld", "field_harvest_seconds", 1, 30, 1, ""],
	["Feld: Rasterfelder je Bauer", "field_cells_per_farmer", 2, 16, 1, "neue Felder"],
	["Scheune: s pro Garbe", "barn_seconds", 1, 30, 1, ""],
	["Hausgarten: s pro Gemüse", "garden_seconds", 10, 120, 5, ""],
	["Getreide-Platz ohne Kornspeicher", "grain_cap", 50, 600, 25, ""],
	["Vieh"],
	["Wiese: Gras wächst nach (s)", "meadow_grow_seconds", 60, 1200, 60, ""],
	["Wiese: Heu je Rasterfeld", "meadow_yield", 1, 5, 1, ""],
	["Heu je Rind und Tag", "hay_cattle", 0, 6, 0.5, ""],
	["Heu je Schwein und Tag", "hay_pig", 0, 4, 0.5, ""],
	["Milch je Kuh und Tag", "milk_per_cow", 0, 10, 0.5, ""],
	["Eigener Garten: Gemüse höchstens", "home_garden_max", 1, 6, 1, ""],
	["Eier je Huhn und Tag", "eggs_per_hen", 0, 2, 0.1, ""],
	["Mist: Garben mehr je Rasterfeld", "field_mist_bonus", 0, 6, 1, ""],
	["Pflug: Feldarbeit ×", "plow_factor", 0.1, 1.0, 0.1, ""],
	["Zucht Schweine: Chance je Nacht", "breed_pig_chance", 0, 1, 0.05, ""],
	["Zucht Rinder: Chance je Nacht", "breed_cattle_chance", 0, 1, 0.05, ""],
	["Lehmgrube: s pro Lehm", "claypit_seconds", 5, 120, 5, ""],
	["Brot, Bier, Werkzeug (Stufen 4–5)"],
	["Backhaus: s je Backgang", "bakery_seconds", 5, 120, 5, ""],
	["Backhaus: Brot je Backgang", "bakery_bread", 1, 8, 1, "aus 2 Getreide + 1 Holz"],
	["Brauerei: s je Sud", "brewery_seconds", 5, 120, 5, ""],
	["Brauerei: Bier je Sud", "brewery_beer", 1, 8, 1, "aus 2 Getreide + 1 Holz"],
	["Bier: Stimmung je Krug", "beer_mood", 0, 20, 1, ""],
	["Zimmerei: s je Holz", "sawmill_seconds", 5, 120, 5, ""],
	["Köhlerei: s je Meiler", "charcoal_seconds", 5, 120, 5, ""],
	["Mine: s je Eisenerz", "mine_seconds", 5, 180, 5, ""],
	["Rennofen: s je Eisen", "smelter_seconds", 5, 180, 5, ""],
	["Schmiede: s je Werkzeug", "smithy_seconds", 5, 180, 5, ""],
	["Schmiede ruht ab … Werkzeug", "tools_target", 2, 40, 1, "+1 je 5 Bewohner"],
	["Fachwerkhaus: Betten", "timber_beds", 2, 12, 1, ""],
	["Vorrat, Textil, Mühle (Stufen 6–7)"],
	["Verderben je Tag (Fleisch, Milch, Fisch)", "spoil_per_day", 0, 0.5, 0.02, "Anteil"],
	["Schlachter: s je Tier", "butcher_seconds", 10, 240, 10, ""],
	["Schlachter behält je Art", "butcher_keep", 0, 8, 1, ""],
	["Räucherkammer: s je Durchgang", "smokehouse_seconds", 5, 120, 5, ""],
	["Milchkammer: s je Durchgang", "dairy_seconds", 5, 120, 5, ""],
	["Salzsiederei: s je Durchgang", "saltworks_seconds", 5, 120, 5, ""],
	["Weberei: s je Stoff", "weaver_seconds", 5, 120, 5, ""],
	["Flachs wächst (s)", "flax_grow_seconds", 60, 1200, 60, ""],
	["Wolle je Schaf und Tag", "wool_per_sheep", 0, 4, 0.5, ""],
	["Kleidung: Stimmung", "clothes_mood", 0, 15, 1, ""],
	["Steinbruch: s je Stein", "quarry_seconds", 5, 120, 5, ""],
	["Wassermühle: s je Durchgang", "mill_seconds", 5, 120, 5, ""],
	["Gerberei: s je Durchgang", "tannery_seconds", 5, 120, 5, ""],
	["Imkerei: s je Honig", "apiary_seconds", 10, 240, 10, ""],
	["Kirche: Stimmung", "church_mood", 0, 20, 1, ""],
	["Abwechslung: Mahlzeiten gemerkt", "diet_meals", 2, 10, 1, ""],
	["Abwechslung: Sorten ohne Bonus", "diet_free", 0, 6, 1, ""],
	["Abwechslung: Tempo je Sorte", "diet_speed", 0, 0.2, 0.01, ""],
	["Abwechslung: Stimmung je Sorte", "diet_mood", 0, 6, 0.5, ""],
	["Gemüse heilt (Leben)", "veg_heal", 0, 30, 1, ""],
	["Milch: Kinder wachsen s schneller", "milk_child_boost", 0, 300, 10, ""],
	["Honig: Stimmung", "honey_mood", 0, 10, 0.5, ""],
	["Obstgarten: s je Ernte", "orchard_seconds", 10, 240, 5, ""],
	["Fischteich: s je Fang", "fishpond_seconds", 10, 240, 5, ""],
	["Fischerhütte (draußen): s je Fisch", "fisherhut_seconds", 5, 120, 1, ""],
	["Lehmstich (draußen): s je Lehm", "claystich_seconds", 5, 120, 1, ""],
	["Erzgrube (draußen): s je Erz", "orepit_seconds", 5, 120, 1, ""],
	["Graue Klippen: Erz je Stein", "ore_chance", 0, 1, 0.05, ""],
	["Begleitschutz: Reichweite m", "escort_range", 4, 30, 1, ""],
	["Begleitschutz: Tempo +", "escort_speed", 0, 1, 0.05, ""],
	["Begleitschutz: fliehen unter Leben", "escort_flee_hp", 0, 1, 0.05, ""],
	["Töpferei: s je Durchgang", "pottery_seconds", 5, 120, 5, ""],
	["Kräutergarten: s je Ernte", "herbgarden_seconds", 10, 240, 5, ""],
	["Alchemist: s je Trank", "alchemist_seconds", 10, 240, 5, ""],
	["Alchemist: Tränke vorrätig", "potion_stock_target", 0, 30, 1, ""],
	["Trank-Sorten: Vorrat je Sorte", "special_potion_stock", 0, 10, 1, ""],
	["Trank-Sorten: Held trägt je Sorte", "special_potions_max", 0, 6, 1, ""],
	["Honigtrank: Heilung gesamt", "honey_potion_heal", 0, 200, 5, ""],
	["Honigtrank: Dauer", "honey_potion_seconds", 5, 60, 1, "s"],
	["Lichttrank: Laterne ×", "light_potion_mult", 1, 3, 0.1, ""],
	["Lichttrank: Dauer", "light_potion_seconds", 10, 180, 5, "s"],
	["Kampftrank: Schaden +", "fury_potion_dmg", 0, 1, 0.05, ""],
	["Kampftrank: Dauer", "fury_potion_seconds", 5, 90, 1, "s"],
	["Bewohner-Heiltrank: heilt Anteil", "resident_potion_heal", 0, 1, 0.05, ""],
	["Bewohner-Heiltrank: Abklingzeit", "resident_potion_cd", 0, 120, 5, "s"],
	["Trank heilt", "potion_heal", 10, 150, 5, ""],
	["Hund bellt … s vorher", "dog_warning", 0, 60, 1, ""],
	["Helm: Leben", "gear_helm_hp", 0, 100, 5, ""],
	["Kettenhemd: Leben", "gear_chest_hp", 0, 100, 5, ""],
	["Beinschienen: Leben", "gear_legs_hp", 0, 100, 5, ""],
	["Schwert: mehr Schaden", "gear_sword_damage", 0, 1, 0.05, "Anteil"],
	["Handschuhe: schneller angreifen", "gear_gloves_haste", 0, 0.4, 0.02, "Anteil"],
	["Stiefel: schneller laufen", "gear_boots_speed", 0, 0.5, 0.05, "Anteil"],
	["Ausrüstung: Fertigungszeit ×", "gear_craft_factor", 1, 5, 0.5, ""],
	["Wachhelm: Leben", "watch_helm_hp", 0, 80, 5, "Patrouillen/Wachen"],
	["Schild: weniger Schaden", "watch_shield_block", 0, 0.6, 0.05, "Anteil"],
	["Lederwams: Leben", "watch_vest_hp", 0, 80, 5, "Patrouillen/Wachen"],
	["Ausrüstung bleibt liegen (Tod)", "watch_drop_chance", 0, 1, 0.1, "Chance je Teil"],
	["Runen"],
	["Rune fällt von Gegner: Chance", "rune_drop_chance", 0, 0.2, 0.005, "Anteil"],
	["… davon mittel statt häufig", "rune_drop_mid_chance", 0, 1, 0.05, "Anteil"],
	["Runenstein leuchtet wieder nach … Tagen", "runestone_recharge_days", 1, 20, 1, ""],
	["Runenstein: s daneben stehen", "runestone_time", 0.5, 5, 0.5, ""],
	["„Nahe am Tor“ (m)", "rune_gate_range", 4, 30, 1, ""],
	["Verbündete in der Nähe (m)", "rune_ally_range", 4, 30, 1, ""],
	["Töpfe: weniger Verderben", "pots_spoil_cut", 0, 1, 0.1, "Anteil"],
	["Dorffest: Nahrung", "feast_food", 0, 150, 5, ""],
	["Dorffest: Bier", "feast_beer", 0, 50, 1, ""],
	["Dorffest: Stimmung", "feast_mood", 0, 30, 1, ""],
	["Dorffest: Tage Wirkung", "feast_days", 0.5, 5, 0.5, ""],
	["Dorffest: Tage Pause", "feast_cooldown_days", 0, 10, 0.5, ""],
	["Gebäude Stufe 2: Holz", "upgrade_cost_2", 2, 40, 1, ""],
	["Gebäude Stufe 3: Holz", "upgrade_cost_3", 2, 60, 1, ""],
	["Belagerung"],
	["Test: Angriffsform", "siege_form_test", 0, 6, 1, "0 zufällig · 1 Sturm · 2 Zange · 3 Plünderzug · 4 Schützenjagd · 5 Rammnacht · 6 Schwarm"],
	["Schleuderer ab Nacht", "slinger_night", 1, 50, 1, ""],
	["Aschkrähen ab Nacht", "crow_night", 1, 50, 1, ""],
	["Brecher ab Nacht", "breaker_night", 1, 50, 1, ""],
	["Schildträger ab Nacht", "shield_night", 1, 50, 1, ""],
	["Sturmleitern ab Nacht", "ladder_night", 1, 50, 1, ""],
	["Sturmleiter: Wahrscheinlichkeit", "ladder_chance", 0, 1, 0.1, ""],
	["Brecher: Torschaden /s", "gate_dps_breaker", 2, 60, 1, ""],
	["Schleuderer: Schaden", "slinger_damage", 1, 30, 1, ""],
	["Stachelgrube: Schaden", "spike_damage", 2, 60, 1, ""],
	["Pechgraben: Schaden /s", "pitch_dps", 2, 40, 1, ""],
	["Nächte bis zum Sieg", "nights_to_win", 2, 60, 1, ""],
	["Boss alle … Nächte", "boss_night_every", 0, 25, 1, "0 = keine"],
	["Nacht-Boss: Leben", "siege_boss_hp", 200, 5000, 100, "erster Boss"],
	["Nacht-Boss: Leben mehr je Boss", "siege_boss_hp_step", 0, 2000, 100, ""],
	["Nacht-Boss: Torschaden /s", "siege_boss_gate_dps", 1, 50, 1, ""],
	["Avatar der Dunkelheit: Leben", "avatar_hp", 500, 12000, 250, ""],
	["Kleiner Boss: jede … Belagerung", "miniboss_every", 0, 10, 1, "0 = nie"],
	["Kleiner Boss: Leben", "miniboss_hp", 100, 2000, 50, "erster"],
	["Kleiner Boss: Leben mehr je Boss", "miniboss_hp_step", 0, 1000, 50, ""],
	["Bewohner bleiben nach Angriff im Dorf (s)", "resident_flee_time", 0, 120, 5, ""],
	["Avatar: Schaden ×", "avatar_damage", 0.5, 6.0, 0.25, ""],
	["Erste Belagerung in Nacht", "siege_first_night", 1, 20, 1, ""],
	["Trupp 2 kommt an Tag", "troop2_day", 1, 15, 1, ""],
	["Trupp 3 kommt an Tag", "troop3_day", 1, 20, 1, ""],
	["Belagerung jede … Nacht", "siege_every", 1, 5, 1, ""],
	["Angreifer pro Belagerung", "siege_size", 4, 50, 2, ""],
	["Angreifer höchstens", "siege_size_max", 10, 150, 5, ""],
	["Torleben", "gate_health", 50, 600, 25, "ab der nächsten Reparatur"],
	["Torleben Bohlentor (Stufe 2)", "gate_health_2", 100, 1500, 50, ""],
	["Torleben beschlagen (Stufe 3)", "gate_health_3", 100, 2500, 50, ""],
	["Torleben Eisentor (Stufe 4)", "gate_health_4", 100, 4000, 100, ""],
	["Torschaden wächst mit Stärke ×", "gate_power_share", 0.0, 1.0, 0.1, "1 = voll"],
	["Wachen: Plätze am Tor", "guard_posts", 0, 12, 1, "+2 je Torstufe"],
	["Wachen: Schaden je Stich", "guard_damage", 1, 30, 1, ""],
	["Wachen: s je Stich", "guard_interval", 0.5, 5.0, 0.1, ""],
	["Bewohner ungeübt: Angriffe langsamer ×", "attack_slow_start", 1.0, 5.0, 0.25, "Kampf-Stufe 5 = normal"],
	["Anstieg je Belagerung", "siege_growth", 0, 20, 1, ""],
	["Nacht hält an (Belagerung) s", "siege_night_hold", 0, 300, 10, "danach Rückzug"],
	["Trupps an (1) / aus (0)", "siege_squads", 0, 1, 1, "0 = erscheinen direkt vor dem Tor"],
	["Belagerungszug (1 = ein langer Zug, 0 = Trupps)", "siege_column", 0, 1, 1, "27. Chat"],
	["Angriffsformen (Zange, Plünderzug …)", "siege_forms", 0, 1, 1, "0 = immer der Hauptzug"],
	["Zug: höchstens Angreifer gleichzeitig", "siege_column_max", 10, 60, 1, "mehr = länger, aber langsamer am Handy"],
	["Zug: Angreifer je Reihe", "siege_column_width", 2, 6, 1, ""],
	["Zug: Abstand der Reihen", "siege_column_gap", 0.5, 5.0, 0.1, "m – größer = längerer Zug"],
	["Fackelträger: Anteil", "siege_torch_share", 0, 1, 0.05, "0,25 = jeder Vierte"],
	["Fackel: Lichtkreis", "siege_torch_radius", 1, 8, 0.5, "m"],
	["Heiler: Leben je Heilung", "healer_amount", 1, 30, 1, "27. Chat"],
	["Heiler: s zwischen Heilungen", "healer_interval", 0.5, 10, 0.5, ""],
	["Trupp: Angreifer je Trupp", "siege_squad_size", 2, 16, 1, ""],
	["Trupp: s zwischen zwei Trupps", "siege_squad_interval", 2, 30, 1, ""],
	["Trupp: sammelt sich m vor dem Tor", "siege_march_dist", 16, 60, 2, ""],
	["Trupp: stürmt los m vor dem Tor", "siege_charge_dist", 4, 24, 1, "oder wenn einer getroffen wird"],
	["Trupp: Marschtempo ×", "siege_march_speed", 0.4, 1.5, 0.05, "× langsamster im Trupp"],
	["Letzte Angreifer markiert", "siege_mark_left", 0, 10, 1, "auch im Dunkeln sichtbar"],
	["Letzter Sturm: Angreifer", "final_siege_size", 10, 150, 5, ""],
	["Torschaden Kriecher /s", "gate_dps_crawler", 0.5, 8, 0.1, "neue Gegner"],
	["Einbruch: Sekunden bis Abzug", "raid_time", 10, 180, 10, ""],
	["Einbruch: Beute je Eindringling", "raid_loot", 0, 20, 1, ""],
	["Einbruch: Schaden an Bewohnern ×", "raid_damage_factor", 0.0, 4.0, 0.25, ""],
	["Gegner stärker je Tag (+)", "enemy_power_per_day", 0.0, 0.3, 0.01, "0,08 = +8 %"],
	["Max. Gegner am Tag", "max_enemies_day", 2, 30, 1, "Leistung!"],
	["Kein Gegner näher am Licht als m", "spawn_light_margin", 0, 20, 1, "nicht bei Belagerungen"],
	["Gegner & Kampf"],
	["Max. Gegner gleichzeitig", "max_enemies", 4, 30, 2, "Leistung!"],
	["Nachschub alle … s", "spawn_interval", 1.0, 10.0, 0.5, ""],
	["Kriecher-Schaden", "crawler_damage", 1, 20, 1, "neue Gegner"],
	["Verlorener-Schaden", "lost_damage", 5, 60, 1, "neue Gegner"],
	["Kriecher: Blickkegel Grad", "crawler_gaze_angle", 0, 120, 5, "0 = weichen nie zurück"],
	["Gegner: gereizt s (dann auch ins Licht)", "enemy_provoke_time", 0, 30, 1, ""],
	["Gegner: reizt Nachbarn in m", "enemy_provoke_spread", 0, 15, 1, ""],
	["Boss-Leben", "hp_boss", 200, 3000, 100, "ab Neustart"],
	["Sichelhieb-Schaden", "sickle_damage", 4, 40, 1, ""],
	["Bogenschuss-Schaden", "bow_damage", 3, 30, 1, ""],
	["EP für Stufe 2", "xp_first_level", 2, 40, 1, ""],
	["EP mehr pro Stufe", "xp_level_step", 0, 30, 1, ""],
	["Leiste & Talismane (v0.3)"],
	["Erschüttert: Dauer s", "stagger_time", 0.5, 6, 0.5, ""],
	["Zerschmettern: Schaden ×", "combo_shatter", 1.0, 4.0, 0.25, ""],
	["Markiert: +Schaden", "mark_bonus", 0.0, 1.5, 0.05, "0,35 = +35 %"],
	["Schwur: Runden-Bonus", "oath_bonus", 0.0, 1.0, 0.05, ""],
	["Spiegel: Kopie-Schaden", "mirror_copy", 0.2, 1.0, 0.05, ""],
	["Talisman von Verlorenen: Chance", "lost_talisman_chance", 0.0, 1.0, 0.01, ""],
	["Neue Skills (20. Chat)"],
	["Kettenhaken: Schaden", "hook_damage", 1, 30, 1, ""],
	["Aschesturm: Schaden/s", "ashstorm_dps", 1, 20, 0.5, ""],
	["Aschesturm: Dauer s", "ashstorm_time", 1, 8, 0.5, ""],
	["Sense: Schaden", "scythe_damage", 2, 40, 1, ""],
	["Glutsaat: Schaden", "seeds_damage", 2, 40, 1, ""],
	["Fessellicht: gefesselt s", "bind_time", 0.5, 5, 0.25, ""],
	["Splitter: Anteil", "splinter_share", 0.1, 1, 0.05, ""],
	["Blutmond: Lebensraub", "bloodmoon_steal", 0.05, 1, 0.05, ""],
	["Grabgeläut: Schaden", "knell_damage", 1, 30, 1, ""],
	["Fackelträger: Dauer s", "torchbearer_time", 2, 20, 1, ""],
	["Fackelträger: Kreis +", "torchbearer_bonus", 0.1, 2, 0.1, "0,6 = +60 %"],
	["Letzter Wall: Wache s", "laststand_time", 3, 30, 1, ""],
	["Morgengrauen ab Stufe", "ult_level", 1, 30, 1, ""],
	["Morgengrauen: Abklingzeit s", "ult_cooldown", 10, 300, 10, ""],
	["Morgengrauen: Dauer s", "ult_time", 1, 15, 0.5, ""],
	["Wahnsinn (v0.3)"],
	["Wahn pro s im Dunkeln", "madness_dark_rate", 0.0, 1.0, 0.05, ""],
	["Wahn extra bei schwacher Laterne", "madness_low_lantern_rate", 0.0, 2.0, 0.05, ""],
	["Wahn sinkt am Feuer pro s", "madness_fire_recover", 0.0, 3.0, 0.1, ""],
	["Schaden je Wahn-Stufe", "madness_damage_per_stage", 0.0, 0.5, 0.05, ""],
	["Dunkle Skills ab Wahn", "madness_dark_offer", 0, 100, 5, ""],
	["Bewohner-Stimmung (v0.3)"],
	["Flink: läuft schneller ×", "trait_fast", 1, 1.5, 0.05, ""],
	["Tragen-Übung: schneller je Stufe", "carry_skill_speed", 0, 0.1, 0.01, ""],
	["Stimmung: Tempo pro s", "mood_rate", 0.02, 1.0, 0.02, ""],
	["Stimmung: Verlust bei Tod", "mood_on_death", 0, 40, 2, ""],
	["Verlassen unter Stimmung", "desert_mood", 0, 50, 5, "0 = nie"],
	["Ereignis alle … s", "event_interval", 60, 900, 30, ""],
	["Sicht"],
	["Sicht an (1) / aus (0)", "sight_enabled", 0, 1, 1, "0 = alle Gegner sichtbar"],
	["Im Dunkeln ganz sichtbar bis m", "sight_near", 0, 10, 0.5, ""],
	["Dunkelheit-Bild an (1) / aus (0)", "darkness", 0, 1, 1, "bei Ruckeln aus"],
	["Dunkelheit nachts", "darkness_night", 0, 1, 0.02, "1 = schwarz"],
	["Look: Schwaden", "look_smoke", 0, 1, 1, "lebender Rauch im Dunkeln"],
	["Look: Ranken", "look_tendrils", 0, 1, 1, "greifen vom Rand ins Licht"],
	["Look: Lichtfarben", "look_colors", 0, 1, 1, "gold – orange – tiefrot"],
	["Look: Asche", "look_ash", 0, 1, 1, "Flocken und Glut im Licht"],
	["Look: Asche fällt m/s", "look_ash_fall", 0.1, 2, 0.05, "wie Schnee"],
	["Look: Asche – Anzahl Flocken", "look_ash_count", 0, 3000, 50, "weniger = schneller (Handy)"],
	["Look: Asche – Größe", "look_ash_size", 0.02, 0.3, 0.005, "m"],
	["Look: Asche – Helligkeit", "look_ash_bright", 0.1, 3, 0.1, ""],
	["Look: Asche – Fallhöhe", "look_ash_top", 1, 12, 0.5, "m"],
	["Look: Asche – liegt am Boden s", "look_ash_lie", 0, 10, 0.5, "verglimmt"],
	["Look: Funken je Feuer", "look_sparks", 0, 40, 1, "steigen auf; 0 = aus"],
	["Look: kaltes Licht", "look_cold", 0, 1, 1, "Kirche, Runen, Schreine, Segen"],
	["Look: Lichtschein um Flammen", "look_halo", 0, 1, 1, ""],
	["Look: Lichtschein für … Lichter", "look_halos", 0, 12, 1, "weniger = schneller (Handy)"],
	["Look: Nacht reagiert", "look_react", 0, 1, 1, "Ausbreiten, Verschlucken, Belagerung, Boss"],
	["Look: Mondflecken", "look_moon", 0, 1, 1, ""],
	["Look: aschiger Tag", "look_day", 0, 1, 1, ""],
	["Kein Schleier, wenn Held im Licht", "hero_lit_clears", 0, 1, 1, "#201, Max: aus"],
	["Dunkelheit hinter dem Helden", "hero_behind_dark", 0, 1, 0.05, "1 = schwarz, 0 = wie vorn"],
	["Laternenkreis rundum sichtbar", "hero_lamp_all", 0, 1, 1, "1 = an (A), 0 = nur im Blickfeld"],
	["Blickfeld beginnt hinter dem Helden", "hero_view_offset", 0, 8, 0.5, "m (B)"],
	["Schatten an (1) / aus (0)", "shadows", 0, 1, 1, "Bäume, Felsen, Gebäude"],
	["Schatten: Breite Baum", "shadow_tree_r", 0.1, 1.0, 0.05, "m (Halbmesser)"],
	["Schatten: Weichheit", "shadow_soft", 0, 2, 0.1, ""],
	["Schatten: Lichter im Bild", "shadow_lights", 0, 24, 1, "weniger = schneller (Handy)"],
	["Laterne: Reichweite voll", "lantern_radius_max", 2, 12, 0.5, "m"],
	["Dunkelheit am Tag", "darkness_day", 0, 1, 0.02, ""],
	["Sicht im Dorf wie draußen", "village_sight", 0, 1, 1, "0 = Dorf dämmrig, ohne Blickfeld"],
	["Dunkelheit im Dorf höchstens", "darkness_village", 0, 1, 0.05, ""],
	["Sichtweite am Tag m", "day_sight", 0, 30, 1, ""],
	["Augen im Dunkeln bis m", "eyes_range", 0, 10, 0.5, ""],
	["Bewohner wehren sich ab m (kommt auf sie zu)", "threat_range", 2, 20, 1, ""],
	["Held & Technik"],
	["Laterne: Brenndauer s", "lantern_burn_time", 60, 480, 20, ""],
	["Laufgeschwindigkeit", "player_speed", 3.0, 10.0, 0.5, ""],
	["Bedienung am PC: Größe", "ui_scale_pc", 0.4, 1.2, 0.1, "Handy: immer 1"],
	["Kamera-Breite m (Zoom)", "camera_width", 8, 32, 1, "auch: zwei Finger, +/− oder Mausrad"],
	["Lautstärke dB", "sfx", -30, 6, 2, ""],
]

var _box: VBoxContainer
var _value_labels := {}
var _changes_label: Label
var _menu_button: Button


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.9)
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_right = -24
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 60
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	_box = VBoxContainer.new()
	_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_box.add_theme_constant_override("separation", 10)
	scroll.add_child(_box)
	_box.add_child(UiStyle.label("Werte einstellen", 40, Color(1, 0.8, 0.45)))
	_box.add_child(UiStyle.label("Mit − / + ändern, dann „Weiter“ und ausprobieren.", 22, Color(1, 1, 1, 0.6)))
	for e in ENTRIES:
		if e.size() == 1:
			var h := UiStyle.label(e[0], 30, Color(1, 0.75, 0.4))
			h.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
			_box.add_child(h)
		else:
			_box.add_child(_row(e))
	var show := UiStyle.button("Änderungen anzeigen / kopieren", Color(0.5, 0.7, 1.0), 24, Vector2(0, 80))
	show.pressed.connect(_show_changes)
	_box.add_child(show)
	_changes_label = UiStyle.label("", 22, Color(0.8, 0.9, 1.0))
	_box.add_child(_changes_label)
	_box.add_child(UiStyle.label("Leistungstest (Die Mauer)", 30, Color(1, 0.75, 0.4)))
	_box.add_child(UiStyle.label("So viele Träger laufen im Lager hin und her. Nach 13 s steht das Ergebnis oben links – bitte an Claude schicken.", 20, Color(1, 1, 1, 0.6)))
	var perf_row := HBoxContainer.new()
	perf_row.add_theme_constant_override("separation", 8)
	for n in [40, 80, 120]:
		var b := UiStyle.button("%d Träger" % n, Color(0.9, 0.8, 0.5), 24, Vector2(0, 80))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_start_perf.bind(n))
		perf_row.add_child(b)
	_box.add_child(perf_row)
	var perf_stop := UiStyle.button("Leistungstest beenden", Color(0.7, 0.7, 0.7), 24, Vector2(0, 70))
	perf_stop.pressed.connect(_stop_perf)
	_box.add_child(perf_stop)
	var reset := UiStyle.button("Alles auf Standard", Color(0.7, 0.7, 0.7), 24, Vector2(0, 80))
	reset.pressed.connect(_reset_all)
	_box.add_child(reset)
	UiStyle.pass_touch(_box)
	# fester "Weiter"-Knopf unten
	var done := UiStyle.button("Weiter", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	# kleiner Knopf oben rechts zum Öffnen (über der Rohstoff-Leiste, dreizehnter Chat)
	_menu_button = UiStyle.button("Werte", Color(0.7, 0.7, 0.8), 15, Vector2(76, 28))
	_menu_button.add_to_group("touch_blockers")
	_menu_button.pressed.connect(open)
	add_sibling.call_deferred(_menu_button)
	# Klang-Menü (vierzehnter Chat) – eigener Knopf „Klänge“ links daneben
	var sounds := Control.new()
	sounds.set_script(SoundPanel)
	sounds.name = "Sounds"
	sounds.touch_controls = touch_controls
	add_sibling.call_deferred(sounds)


func _process(_delta: float) -> void:
	if _menu_button.is_inside_tree():
		var vp := get_viewport_rect().size
		_menu_button.size = _menu_button.custom_minimum_size
		_menu_button.position = Vector2(UiStyle.column(vp).end.x - _menu_button.size.x - 6.0, 1.0)   # oben rechts
		var show := not get_tree().paused
		if _menu_button.visible != show:
			_menu_button.visible = show


func _row(e: Array) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var name := UiStyle.label(e[0] + ("\n(%s)" % e[5] if e[5] != "" else ""), 22)
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(name)
	var minus := UiStyle.button("−", Color(1, 0.6, 0.4), 34, Vector2(80, 70))
	minus.pressed.connect(_step.bind(e, -1))
	row.add_child(minus)
	var val := UiStyle.label(_fmt(_read_value(e[1])), 26, Color(1, 0.9, 0.6))
	val.custom_minimum_size = Vector2(110, 0)
	row.add_child(val)
	_value_labels[e[1]] = val
	var plus := UiStyle.button("+", Color(0.5, 0.9, 0.5), 34, Vector2(80, 70))
	plus.pressed.connect(_step.bind(e, 1))
	row.add_child(plus)
	return row


func _read_value(key: String) -> float:
	return Sfx.volume_db if key == "sfx" else float(Config.get(key))


func _write_value(key: String, v: float) -> void:
	if key == "sfx":
		Sfx.volume_db = v
		Sfx.play("pickup", 0.0, 0.0)
		return
	var old = Config.get(key)
	if typeof(old) == TYPE_BOOL:
		Config.set(key, v > 0.5)
	else:
		Config.set(key, int(v) if typeof(old) == TYPE_INT else v)
	Config.keep_as_default(key)


func _fmt(v: float) -> String:
	return str(int(v)) if is_equal_approx(v, roundf(v)) else "%.1f" % v


func _step(e: Array, dir: int) -> void:
	var v := clampf(_read_value(e[1]) + e[4] * dir, e[2], e[3])
	_write_value(e[1], v)
	_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = ""


func open() -> void:
	touch_controls.reset()
	get_tree().paused = true
	visible = true
	for e in ENTRIES:
		if e.size() > 1:
			_value_labels[e[1]].text = _fmt(_read_value(e[1]))


func close() -> void:
	visible = false
	get_tree().paused = false
	Config.save_settings({"sfx": Sfx.volume_db})   # Werte im Browser merken


## Alles auflisten, was vom ursprünglichen Standard abweicht.
func _show_changes() -> void:
	var lines := []
	for e in ENTRIES:
		if e.size() == 1:
			continue
		var now := _read_value(e[1])
		var orig: float = -6.0 if e[1] == "sfx" else float(Config.original(e[1]))
		if not is_equal_approx(now, orig):
			lines.append("%s: %s → %s" % [e[0], _fmt(orig), _fmt(now)])
	var text := "Keine Änderungen." if lines.is_empty() else "\n".join(lines)
	_changes_label.text = text.replace("→", "->")
	DisplayServer.clipboard_set("Aschen Werte:\n" + text)
	if not lines.is_empty():
		_changes_label.text += "\n(in die Zwischenablage kopiert)"


func _start_perf(n: int) -> void:
	PerfTest.stop_all(get_tree())
	var t := Node3D.new()
	t.set_script(PerfTest)
	t.count = n
	get_tree().current_scene.add_child(t)
	close()


func _stop_perf() -> void:
	PerfTest.stop_all(get_tree())
	DebugOverlay._watched.erase("Leistungstest")
	close()


func _reset_all() -> void:
	for e in ENTRIES:
		if e.size() == 1:
			continue
		if e[1] == "sfx":
			Sfx.volume_db = -6.0
		else:
			Config.set(e[1], Config.original(e[1]))
			Config.keep_as_default(e[1])
		_value_labels[e[1]].text = _fmt(_read_value(e[1]))
	_changes_label.text = "Auf Standard zurückgesetzt."
	Config.save_settings()
