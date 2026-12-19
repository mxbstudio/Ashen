## Ein Gebäude im Lager mit Stufen (0 = Baustelle, 1–3 = gebaut/verbessert).
## Etappe 4 der Mauer: Gebäude werden im Baumenü frei auf dem Raster gesetzt (oder eine Ruine wird repariert).
## Erst ist es eine Baustelle: Träger bringen das Material vom Lagerplatz (input), dann bauen Bewohner
## (progress bis Config.build_seconds). Danach einfaches Haus, jede Stufe bekommt ein kleines Fähnchen mehr.
## Stufen: Vorratslager mehr Lagerplatz · Trümmerhof/Pilzkeller mehr Arbeitsplätze ·
## Wachturm mehr Schaden, Reichweite und Tempo.
extends Node3D

const ArrowScript := preload("res://scripts/arrow.gd")
const HpBar := preload("res://scripts/hp_bar.gd")
const WorldScript := preload("res://scripts/world.gd")
const MAX_LEVEL := 3

@export var kind := "storehouse"   # Gebäudeart (siehe NAMES)

var level := 0                     # 0 = noch nicht gebaut
var built := false                 # = level >= 1
var workers: Array[Node3D] = []    # zugeteilte Bewohner
var last_workers: Array[Node3D] = []   # 16. Chat: wer zuletzt hier gearbeitet hat (bringt beim Ruhen die Ware weg)
var wanted := 0                    # so viele sollen hier arbeiten (Einteilen-Menü; beim Bauen = alle Plätze)
var resting := false               # wird gerade nicht gebraucht (Lager voll / genug Bögen) -> Arbeiter helfen woanders
var limits := {}                   # 57. Chat, Gebäude-Menü: Gut -> Grenze („Fällen bis 80“), fehlt = aus (Lager voll)
var breed := true                  # Stall: Junge bekommen (Gebäude-Menü)
var prayed_day := 0                # 18.12.: Holzaltar – an diesem Tag hat der Held schon gebetet
var fertilize := false             # 16.12.: Farm düngt jede Ernte mit 1 Asche aus dem Lager (+Config.ash_fertilize Getreide)
var night_work := false            # 18.12. (Max): Nachtarbeit – wer noch Kraft hat, arbeitet nach Feierabend weiter
var priority := false              # 18.12.: Vorrang – Arbeiter und Material zuerst hierher
var cart := false                  # 15.12. (Max): eigener Karren – die Arbeiter tragen Config.cart_factor-mal so viel
var keep := 0                      # Stall: Tiere halten bis (0 = so viele, wie Platz ist); darüber schlachtet der Stall
var _limit_hit := false            # ruht, weil die Grenze erreicht ist
# --- Waren (Etappe 3 der Mauer): Was hergestellt wird, liegt erst am Gebäude, bis ein Träger es zum Lagerplatz bringt.
# Was ein Gebäude verbraucht (Werkstatt: Holz), muss ein Träger vom Lagerplatz herbringen.
var output := {}                   # Gut -> Menge, liegt bereit (Arbeiter tragen es ins Lager)
var input := {}                    # Gut -> Menge, vorrätig zum Verarbeiten
var reserved := {}                 # Gut -> Menge, die ein Träger schon abholen will
var incoming := {}                 # Gut -> Menge, die gerade hergebracht wird
# --- Baustelle (Etappe 4 der Mauer) ---
const SIZE := 4.0                  # Grundfläche 4 × 4 m = 2 × 2 Rasterfelder
var progress := 0.0                # Bauarbeit in Sekunden (fertig bei Config.build_seconds)
var builders: Array = []           # Bewohner, die gerade hier bauen
var _site: Node3D                  # Gerüst und Bretterstapel der Baustelle
var _bar: Node3D                   # Fortschrittsbalken
const OUTPUT_MAX := 8.0            # mehr passt nicht neben das Gebäude – dann wird nicht weiter hergestellt
var _timer := 0.0
var _guard_timers := {}               # kleiner Wachturm: Turmwache -> Zeit bis zum nächsten Schuss (16. Chat)
var _label: Label3D               # Name (weiß) – darunter _sub mit den Einzelheiten (kleiner, gedämpft)
var _sub: Label3D
var _house: Node3D
var _plot: MeshInstance3D
# --- Farm (34. Chat: Felder als Keile der Wabe): Hof in der Mitte, ringsum je Stufe 2 Keile mehr (bis 6).
# plots = Seiten 0–5 (Richtung 30° + 60° × s, 1 = Süden); je Keil PLOT_CELLS Beete.
# Jedes Beet: 0 = leer (wird gesät), 1 = wächst (cell_t Sekunden), 2 = reif (wartet auf Ernte).
# Kein Saatgut: die Farm behält selbst, was sie zum Säen braucht, und liefert Getreide direkt.
var plots: Array = []
const PLOT_ORDER := [1, 4, 0, 3, 2, 5]
const PLOT_CELLS := 4              # Beete je Keil
var cell_state: Array = []
var cell_t: Array = []
var _crops: Array[MeshInstance3D] = []
var _crop_mats: Array[StandardMaterial3D] = []
var _plot_marks: Array[MeshInstance3D] = []   # Baustelle: die Felder sind schon abgesteckt
var _sails: Node3D                 # Bäckerei mit Mühle: Flügel drehen sich
# --- Ställe (Etappe 7 der Mauer): Tiere wohnen hier und geben Milch, Eier, Stoff, Fleisch und Häute.
var animals := {}                  # Art -> Anzahl, die hier wohnen (verteilt die Festung, siehe fortress.house_animals())
var fed := true                    # stehen Tiere im Stall? (28. Chat: kein Heu mehr)
var _acc := {}                     # angefangene Milch/Eier/Mist
var _herd: Node3D                  # die sichtbaren Tiere im Pferch
const AnimalsScript := preload("res://scripts/fortress/animals.gd")
## Welche Tiere in welchen Stall gehören
const STALL_OF := {"ochse": "cattle", "kuh": "cattle", "schwein": "pigsty", "huhn": "henhouse", "schaf": "sheepfold"}
## 16.12. (Max): Im Baumenü gibt es nur noch „Stall“ (kind "stall"); fertig gebaut wählt man im Gebäude-Menü die Tiere,
## dann wird er zu einem dieser Ställe. Stufe 1 sieht für alle aus wie der Rinderstall, ab Stufe 2 das eigene Bild.
const STALLS := ["henhouse", "pigsty", "sheepfold", "cattle"]

const NAMES := {"farm": "Farm", "house": "Houses",
		"kitchen": "Cookfire", "woodcutter": "Woodcutter's Hut", "gatherer": "Gatherer's Hut",
		"storehouse": "Storehouse",
		"stall": "Stall", "cattle": "Cattle Barn", "pigsty": "Pigsty", "henhouse": "Henhouse", "sheepfold": "Sheepfold",
		"workshop": "Workshop",
		"bakery": "Bakery", "brewery": "Brewery", "sawmill": "Carpentry", "charcoal": "Charcoal Pit", "mine": "Iron Mine",
		"smelter": "Bloomery", "smithy": "Smithy",
		"quarry": "Quarry", "tannery": "Tannery", "church": "Monastery",
		"gatework": "Gate Reinforcement",
		"orchard": "Orchard", "festground": "Feast Ground",
		"herbgarden": "Herb Garden", "ashcatcher": "Ashcatcher",
		"cemetery": "Graveyard", "guardhouse": "Guardhouse", "school": "Training Yard", "infirmary": "Infirmary", "outpost": "Small Watchtower",
		"fisherhut": "Fisher's Hut", "altar": "Wooden Altar"}


## 22. Chat: Arbeitsstellen draußen am Bach – die Arbeiter gehen bei Tag hinaus (wie die Turmwachen).
const OUTWORK := ["fisherhut"]   # draußen am Bach


static func is_outwork(k: String) -> bool:
	return OUTWORK.has(k)


## Steht draußen vor der Mauer (kleiner Wachturm, Fischerhütte, Erzgrube)?
static func is_outside_kind(k: String) -> bool:
	return k == "outpost" or OUTWORK.has(k)
var _rest_why := ""                # Werkstätten (Etappe 8): warum sie gerade ruhen
var lacking: Array[String] = []    # 18.12.: Engpass – diese Zutaten fehlen (Symbol über dem Dach, _show_wares)


## Werkstätten der Stufen 4–5 (Etappe 8 der Mauer): Rezept = Zutaten (Träger bringen sie vom Lagerplatz)
## -> Ware (liegt am Gebäude, bis ein Träger sie abholt). Die Mine braucht keine Zutaten.
## Das Backhaus hat eine Handmühle (Entscheidung Max): es backt direkt aus Getreide.
static func recipe(k: String) -> Dictionary:
	match k:
		"bakery": return {"in": {"getreide": Config.bakery_grain, "holz": Config.bakery_wood}, "out": "brot",
				"n": Config.bakery_bread, "secs": Config.bakery_seconds}
		"brewery": return {"in": {"getreide": Config.brewery_grain, "holz": Config.brewery_wood}, "out": "bier",
				"n": Config.brewery_beer, "secs": Config.brewery_seconds}
		"sawmill": return {"in": {"holz": 1}, "out": "bretter", "n": Config.sawmill_boards, "secs": Config.sawmill_seconds}
		"charcoal": return {"in": {"holz": Config.charcoal_wood}, "out": "holzkohle", "n": Config.charcoal_out,
				"secs": Config.charcoal_seconds}
		"mine": return {"in": {}, "out": "eisenerz", "n": 1, "secs": Config.mine_seconds}
		"smelter": return {"in": {"eisenerz": Config.smelter_ore, "holzkohle": Config.smelter_coal}, "out": "eisen",
				"n": 1, "secs": Config.smelter_seconds}
		"smithy": return {"in": {"eisen": 1, "holzkohle": Config.smithy_coal}, "out": "werkzeug", "n": 1,
				"secs": Config.smithy_seconds}
		# Stufe 7
		"quarry": return {"in": {}, "out": "stein", "n": 1, "secs": Config.quarry_seconds}
		"tannery": return {"in": {"haeute": 2}, "out": "leder", "n": 2, "secs": Config.tannery_seconds}
		# Stufe 8 (Etappe 10): Vollversorgt
		"orchard": return {"in": {}, "out": "obst", "n": Config.orchard_fruit, "secs": Config.orchard_seconds}
		# Kräutergarten: Heilkräuter für die Heilerstube (28. Chat: Alchemist und Tränke entfernt)
		"herbgarden": return {"in": {}, "out": "heilkraeuter", "n": Config.herbgarden_herbs, "secs": Config.herbgarden_seconds}
		# 16.12. (Idee Max): Aschefänger – im Ascheregen mehr (my_recipe)
		"ashcatcher": return {"in": {}, "out": "asche", "n": Config.ashcatch_ash, "secs": Config.ashcatch_seconds}
	return {}


## Rezept dieses Gebäudes gerade jetzt (Schmiede: Bestellungen gehen vor).
func my_recipe() -> Dictionary:
	if has_mill():
		# 29. Chat: Bäckerei mit Mühle – die Mühle mahlt Getreide zu Mehl (am Gebäude), gebacken wird aus Mehl
		return {"in": {"mehl": Config.mill_bake_flour, "holz": Config.bakery_wood}, "out": "brot",
				"n": Config.mill_bread, "secs": Config.mill_bake_seconds}
	var fort := get_parent()
	if kind == "smithy" and fort and fort.has_method("gear_next"):   # 23. Chat: die Gerberei macht nur noch Leder
		# Ausrüstung für den Held (bestellt im Menü „Talente“) geht vor
		var gin: Dictionary = fort.gear_next_in(kind)
		if not gin.is_empty() and not _lacks_own_output(fort, gin):
			return {"in": gin, "out": "ruestung", "n": 1,
					"secs": recipe(kind)["secs"] * Config.gear_craft_factor}
		# 15. Chat: bestellte Ausrüstung für Patrouillen und Wachen
		var wg: String = fort.watch_next(kind)
		if wg != "" and not _lacks_own_output(fort, GearData.WATCH[wg]["in"]):
			return {"in": GearData.WATCH[wg]["in"], "out": wg, "n": 1, "secs": recipe(kind)["secs"] * Config.gear_craft_factor}
	if kind == "smithy" and fort and fort.has_method("lanterns_wanted") and fort.lanterns_wanted() > 0:
		# elfter Chat: bestellte Laternen für die Fackeln
		return {"in": {"eisen": Config.lantern_iron, "bretter": Config.lantern_boards}, "out": "laterne", "n": 1,
				"secs": Config.smithy_seconds}
	if kind == "smithy" and fort and fort.has_method("spears_wanted") and fort.spears_wanted() > 0:
		# Etappe 10: Speere für die Wachen, solange genug Werkzeug im Lager liegt
		return {"in": {"eisen": 1, "holz": 1}, "out": "speere", "n": 1, "secs": Config.smithy_seconds}
	if kind == "ashcatcher" and fort and fort.ash_rain():
		return {"in": {}, "out": "asche", "n": roundi(Config.ashcatch_ash * Config.rain_catch), "secs": Config.ashcatch_seconds}
	return recipe(kind)


## Fehler (16. Chat, Max: „Gerberei: Leder fehlt“): Braucht eine Bestellung genau die Ware, die diese Werkstatt selbst
## herstellt (Gerberei: Leder für Stiefel/Handschuhe/Lederwams), und ist davon nicht genug da, macht sie zuerst diese Ware.
func _lacks_own_output(fort: Node, need: Dictionary) -> bool:
	var own: String = recipe(kind).get("out", "")
	return own != "" and need.has(own) and fort.amount(own) + input.get(own, 0.0) + incoming.get(own, 0.0) < need[own]


func is_crafter() -> bool:
	return not recipe(kind).is_empty()


## 29. Chat (Wunsch Max): Die Bäckerei lässt sich mit einer Mühle ausbauen (Stufe 2): Getreide → Mehl → Brot.
func has_mill() -> bool:
	return kind == "bakery" and level >= 2


## Wohnwabe (34. Chat, Max): Häuser im Kreis um einen Platz mit Brunnen. Stufe 1 = 2 Häuser, jede weitere Stufe
## eins mehr (bis 6), je Config.hut_places Bewohner. Ab Stufe 4 werden die Häuser Fachwerkhäuser (Stimmung +).
## Die Häuser selbst sind hut.gd-Knoten der Festung (fortress.huts), angelegt von fortress.add_homes().
static func is_house(k: String) -> bool:
	return k == "house"


## Zahl der Häuser einer Wohnwabe auf Stufe l.
func house_count(l := -1) -> int:
	var v := level if l < 0 else l
	return v + 1 if kind == "house" and v > 0 else 0


## Höchste Stufe: Wohnwabe Config.house_levels, sonst MAX_LEVEL.
func max_level() -> int:
	return Config.house_levels if kind == "house" else MAX_LEVEL


## Wohnwabe: Lage (Welt) und Blickrichtung des i-ten Hauses – im Kreis um den Brunnen, abwechselnd gegenüber.
const HOME_ANGLES := [90.0, 270.0, 30.0, 210.0, 150.0, 330.0]


func home_spot(i: int) -> Vector3:
	return Hex.spot(global_position, HOME_ANGLES[i % HOME_ANGLES.size()], Config.home_ring)


## 23. Chat (Wunsch Max): Die Werkstatt wird ab Stufe 2 zur Schmiede – dort entsteht alles an Waffen, Rüstung
## und Werkzeug (vorher eigenes Gebäude „Schmiede“; die Gerberei macht nur noch Leder).
func has_forge() -> bool:
	return kind == "workshop" and level >= 2


## Was schmiedet die Schmiede (Werkstatt ab Stufe 2) gerade? {} = nichts nötig – dann Bögen und Pfeile.
## Reihenfolge: bestellte Ausrüstung des Helden, Ausrüstung für Wachen, Laternen, Speere, Werkzeug.
func forge_job(fort: Node) -> Dictionary:
	if not has_forge() or fort == null or not fort.has_method("gear_next"):
		return {}
	var gsecs: float = Config.smithy_seconds * Config.gear_craft_factor
	var gin: Dictionary = fort.gear_next_in("smithy")
	if not gin.is_empty():
		return {"in": gin, "out": "ruestung", "n": 1, "secs": gsecs}
	var wg: String = fort.watch_next("smithy")
	if wg != "":
		return {"in": GearData.WATCH[wg]["in"], "out": wg, "n": 1, "secs": gsecs}
	if fort.lanterns_wanted() > 0:
		return {"in": {"eisen": Config.lantern_iron, "bretter": Config.lantern_boards}, "out": "laterne", "n": 1,
				"secs": Config.smithy_seconds}
	if fort.spears_wanted() > 0:
		return {"in": {"eisen": 1, "holz": 1}, "out": "speere", "n": 1, "secs": Config.smithy_seconds}
	var target: float = target_of("werkzeug", fort)
	if fort.amount("werkzeug") + output.get("werkzeug", 0.0) < (target if not resting else target - 1.0):
		return recipe("smithy")
	return {}


## Kann die Schmiede diesen Auftrag überhaupt erfüllen (Zutaten im Lager, am Gebäude oder unterwegs)?
func _forge_possible(fort: Node, r: Dictionary) -> bool:
	if r.is_empty():
		return false
	for g in r["in"]:
		if fort.amount(g) + input.get(g, 0.0) + incoming.get(g, 0.0) < r["in"][g]:
			return false
	return true


## Liegen alle Zutaten schon am Gebäude?
func _forge_ready(r: Dictionary) -> bool:
	for g in r["in"]:
		if input.get(g, 0.0) < r["in"][g]:
			return false
	return true


## „2 Getreide + 1 Holz → 3 Brot“
static func recipe_text(k: String) -> String:
	var r := recipe(k)
	var parts := []
	for g in r["in"]:
		parts.append("%d %s" % [r["in"][g], Goods.name_of(g)])
	return ("%s → " % (" or ".join(parts) if r.get("any", false) else " + ".join(parts)) if not parts.is_empty() else "") \
			+ "%d %s" % [r["n"], Goods.name_of(r["out"])]


func display_name() -> String:
	if is_inn():
		return "Tavern"
	if has_forge():
		return "Smithy"
	if has_mill():
		return "Bakery with Mill"
	if kind == "woodcutter" and level >= 3:
		return "Forester's Lodge"
	if kind == "gatherer" and level >= 3:
		return "Mushroom Farm"
	return NAMES[kind]


## Holzfällerhütte Stufe 3 = Försterei (pflanzt nach), Sammlerhütte Stufe 3 = Pilzzucht (Wunsch Max).
func replants() -> bool:
	return built and level >= 3 and (kind == "woodcutter" or kind == "gatherer")


## Wirtshaus = verbesserte Kochstelle (ab Stufe 2 der Kochstelle, Wunsch Max). Es wird weiter Brei gekocht,
## und die Bewohner essen hier (sättigt mehr, hebt die Stimmung – wie das alte Wirtshaus).
func is_inn() -> bool:
	return kind == "kitchen" and level >= 2


## 52. Chat (Max): Hier muss nachts jemand da sein (Wirtshaus, Wachstube am Tor, Meiler der Köhlerei) – ab 2 Arbeitern
## übernimmt einer die Nachtschicht (resident.night_shift).
func needs_night_shift() -> bool:
	return is_inn() or kind == "guardhouse" or kind == "charcoal"


## Stufe des Wirtshauses (Kochstelle Stufe 2 = Wirtshaus Stufe 1).
func inn_level() -> int:
	return level - 1 if is_inn() else 0


## Welches Können üben die Arbeiter hier? (siehe resident.gd SKILLS)
func skill_cat() -> String:
	match kind:
		"farm": return "feld"
		"cattle", "pigsty", "henhouse", "sheepfold": return "vieh"
		"kitchen", "workshop", "bakery", "brewery", "sawmill", "charcoal", "smelter", "smithy": return "handwerk"
		"mine", "quarry", "fisherhut": return "sammeln"
		"orchard": return "feld"
		"herbgarden": return "feld"
		"ashcatcher": return "sammeln"
		"tannery": return "handwerk"
	return ""


## Was diese Gebäudeart herstellt bzw. was Träger an ihr abholen (für die Nachbarschafts-Anzeige beim Bauen).
static func kind_outputs(k: String) -> Array:
	var r := recipe(k)
	if not r.is_empty():
		return ["ruestung", "speere", "laterne", "wachhelm", "schild", r["out"]] if k == "smithy" else [r["out"]]
	return {"woodcutter": ["holz"], "gatherer": ["pilze"],
			"farm": ["getreide"], "kitchen": ["brei"], "fisherhut": ["fisch"],
			"cattle": ["milch", "fleisch", "haeute"], "pigsty": ["fleisch", "haeute"], "henhouse": ["eier"],
			"sheepfold": ["stoff"]}.get(k, [])


## Was diese Gebäudeart verarbeitet (Zutaten, Saatgut). 28. Chat: Tiere brauchen kein Futter mehr, kein Mist.
static func kind_inputs(k: String) -> Array:
	var r := recipe(k)
	var out: Array = r["in"].keys() if not r.is_empty() else []
	var g: String = {"workshop": "holz", "kitchen": "getreide"}.get(k, "")
	if g != "":
		out.append(g)
	return out


## 41. Chat: Gebäude mit Max' übermaltem Bild je Stufe (tools/look/modelle_3d.gd → assets/look/3d/<name>[_<stufe>]).
## Das Bild bringt Anbau und Ausstattung der Stufe selbst mit: die Klötze (Haus, Anbauten, Deko ringsum) werden gebaut
## wie bisher (Kollision, Licht, Felder bleiben) und dann gegen das Modell getauscht. Wie bei den Wohnhäusern lässt sich
## das Bild nicht drehen: Front nach +z, gespiegelt nach +x, je nachdem, was näher zum Feuer zeigt (Ställe und Kirche
## nicht, ihr Grundriss ist nicht quadratisch).
const LOOK_3D := {"kitchen": "kochstelle", "woodcutter": "holzfaeller", "gatherer": "sammler",
		"storehouse": "vorratslager", "church": "kirche", "guardhouse": "wachstube", "brewery": "brauerei",
		"school": "wachstube",   # bis Max ein eigenes Bild malt
		"bakery": "baeckerei", "infirmary": "heilerstube", "herbgarden": "kraeutergarten", "workshop": "werkstatt",
		"sawmill": "zimmerei", "smelter": "rennofen", "mine": "eisenmine", "charcoal": "koehlerei",
		"tannery": "gerberei", "orchard": "obstgarten", "festground": "festplatz", "outpost": "wachturm",
		"sheepfold": "schafstall", "pigsty": "schweinestall", "cattle": "rinderstall", "henhouse": "huehnerstall",
		"farm": "hof", "quarry": "steinbruch", "house": "brunnen", "stall": "rinderstall", "altar": "altar"}
## Bildbreite (m) und -mitte wie MODELS in modelle_3d.gd (sonst 8 m, Mitte (0,3; 2,4; 0,3)); Stufen 2–3 sind 2 m breiter.
var look: Node3D   # das Modell (Leuchtstellen an/aus: day_night.gd)
const LOOK_SIZE := {"church": [12.0, Vector3(0, 4.0, 0)], "outpost": [8.0, Vector3(0.2, 3.0, 0.2)],
		"house": [5.0, Vector3(0, 1.2, 0)], "altar": [5.0, Vector3(0, 1.2, 0)]}   # Altar: alle Stufen 5 m


func _look_model() -> void:
	for c in _house.get_children():   # Klötze weg, Kollision, Licht und Felder ("keep") bleiben
		if not (c.has_meta("keep") or c is CollisionObject3D or c is Light3D) \
				and c.find_children("*", "CollisionObject3D", true, false).is_empty() \
				and c.find_children("*", "Light3D", true, false).is_empty():
			c.free()
	_sails = null
	_outpost_flame = null
	var l := 1 if kind == "house" else clampi(level, 1, MAX_LEVEL)   # Wohnwabe: Stufen = mehr Häuser, Brunnen bleibt
	var file: String = LOOK_3D[kind] + ("_%d" % l if l > 1 else "")
	if is_stall() and l == 1:
		file = "rinderstall"   # 16.12. (Max): Stufe 1 ist für alle Ställe der Rinderstall
	var sz: Array = LOOK_SIZE.get(kind, [8.0, Vector3(0.3, 2.4, 0.3)])
	var w: float = sz[0] + (2.0 if l > 1 and kind != "altar" else 0.0)
	var c: Vector3 = sz[1]
	var flip := faces_x(kind, global_position)
	look = LookProp.model("3d/" + file, load("res://assets/look/3d/%s.res" % file), w,
			Vector2(0.5 - c.dot(LookProp.CAM.x) / w, 0.5 + c.dot(LookProp.CAM.y) / w), flip)
	_house.add_child(look)
	if l > 1 and not is_stall():   # Anbau links (bzw. hinten, wenn gespiegelt; Kirche: Querschiff rechts) ist fest
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.0, 3.0, 2.8) if kind == "church" else Vector3(2.0, 3.0, 2.4)
		shape.shape = box
		var p := Vector3(3.3, 1.5, -0.9) if kind == "church" else Vector3(-2.7, 1.5, -0.5)
		shape.position = Vector3(p.z, p.y, p.x) if flip else p
		if flip:
			box.size = Vector3(box.size.z, box.size.y, box.size.x)
		var body := StaticBody3D.new()
		body.add_child(shape)
		_house.add_child(body)


## Zeigt das Bild gespiegelt nach +x (statt +z)? Je nachdem, was näher zum Feuer zeigt. Ställe und Kirche nie (ihr
## Grundriss ist nicht quadratisch), der Steinbruch auch nicht (55. Chat, Max: die Felswand gehört hinten an die Klippe).
static func faces_x(k: String, p: Vector3) -> bool:
	return -p.x > -p.z and not k in STALLS and not k in ["stall", "church", "quarry"]


# --- Platz im Dorf (55. Chat, Max: kleine Waben, ein Gebäude belegt mehrere) ---------------------------------
## Höfe als Kreis (yard_reach): Farm-Felder, Wohnhäuser um den Brunnen, Försterei-Bäume.
const YARD_KINDS := ["farm", "house", "woodcutter"]


## Fläche [x0, z0, x1, z1], die das Gebäude bei p auf Stufe 3 braucht (das gemalte Modell; so passt der Ausbau immer).
## Draußen (Wachturm, Fischerhütte) das Standardhaus.
static func plot_rect(k: String, p: Vector3) -> Array:
	var bb := AABB(Vector3(-1.7, 0, -1.5), Vector3(3.4, 1, 3.0))   # ohne Bild: das Standardhaus
	if LOOK_3D.has(k) and not k in YARD_KINDS and not is_outside_kind(k):   # draußen gibt es keinen Ausbau
		var arts: Array = STALLS if k == "stall" or STALLS.has(k) else [k]   # Stall: Platz für jede Tierart
		bb = (load("res://assets/look/3d/%s_3.res" % LOOK_3D[arts[0]]) as Mesh).get_aabb()
		for a in arts.slice(1):
			bb = bb.merge((load("res://assets/look/3d/%s_3.res" % LOOK_3D[a]) as Mesh).get_aabb())
	if faces_x(k, p):
		bb = AABB(Vector3(bb.position.z, 0, bb.position.x), Vector3(bb.size.z, 1, bb.size.x))
	return [p.x + bb.position.x, p.z + bb.position.z, p.x + bb.end.x, p.z + bb.end.z]


## Die kleinen Waben, die ein Gebäude dieser Art bei p belegt.
static func plot_hexes(k: String, p: Vector3) -> Array:
	if k in YARD_KINDS:
		var r := Config.home_ring + 2.2 if k == "house" else Config.yard_reach + 0.3   # Wohnhäuser: mit Garten dahinter
		return Hex.centers_in(p.x - r, p.z - r, p.x + r, p.z + r).filter(
				func(c): return Vector2(c.x - p.x, c.z - p.z).length() <= r)
	var a := plot_rect(k, p)
	return Hex.centers_in(a[0] - 0.4, a[1] - 0.4, a[2] + 0.4, a[3] + 0.4)


## Farm (29. Chat): Hof mit Feldern ringsum.
func is_field() -> bool:
	return kind == "farm"


func is_stall() -> bool:
	return STALLS.has(kind)


## Wird zu einer anderen Art: fertiger Stall bekommt seine Tiere (Hühner-, Schweine-, Schaf- oder Rinderstall),
## Kräutergarten wird Obstgarten (16.12.).
func change_kind(k: String) -> void:
	kind = k
	_build_house()
	_make_herd()
	_update_label()


## So viele Tiere passen in diesen Stall.
func stall_room(at_level := -1) -> int:
	var l := level if at_level < 0 else at_level
	match kind:
		"cattle": return Config.stall_cattle * l
		"pigsty": return Config.stall_pigs * l
		"henhouse": return Config.stall_hens * l
		"sheepfold": return Config.stall_sheep * l
	return 0


## 57. Chat: so viele Tiere behält der Stall („Halten bis“ im Gebäude-Menü), der Rest wird geschlachtet.
func keep_room() -> int:
	return mini(stall_room(), keep) if keep > 0 else stall_room()


func animal_count() -> int:
	var n := 0
	for k in animals:
		n += animals[k]
	return n


## Anzahl der Beete aller Felder der Farm.
func cell_count() -> int:
	return plots.size() * PLOT_CELLS


## Farm: die Keile dieser Stufe (Baustelle: die der Stufe 1).
func _set_plots() -> void:
	plots = PLOT_ORDER.slice(0, 2 * maxi(level, 1))
	_init_cells()


## Grundfläche in m (x, z): große Gebäude (Kirche), sonst das Standardhaus.
func footprint() -> Vector2:
	if kind == "church":
		return Vector2(4.4, 7.4)
	if kind == "house":
		return Vector2(1.4, 1.4)       # der Brunnen in der Mitte (die Häuser sind eigene Knoten)
	return Vector2(3.4, 3.0)


## Gesperrte Fläche (x0, z0, x1, z1) – Lage relativ zur Festung.
func rect() -> Array:
	var h := footprint() / 2.0 + Vector2(0.3, 0.3)
	return [position.x - h.x, position.z - h.y, position.x + h.x, position.z + h.y]


## Baukosten (Stufe 1) in Holz – siehe auch build_cost().
func cost() -> int:
	return base_cost(kind)


static func base_cost(kind: String) -> int:
	match kind:
		"storehouse": return Config.cost_storehouse
		"outpost": return Config.cost_outpost
		"fisherhut": return Config.cost_fisherhut
		"workshop": return Config.cost_workshop
		"kitchen": return Config.cost_kitchen
		"woodcutter": return Config.cost_woodcutter
		"gatherer": return Config.cost_gatherer
		"house": return Config.cost_house
		"farm": return Config.cost_farm
		"stall", "cattle", "pigsty", "henhouse", "sheepfold": return Config.cost_stall
		"bakery": return Config.cost_bakery
		"brewery": return Config.cost_brewery
		"sawmill": return Config.cost_sawmill
		"charcoal": return Config.cost_charcoal
		"mine": return Config.cost_mine
		"smelter": return Config.cost_smelter
		"smithy": return Config.cost_smithy
		"quarry": return Config.cost_quarry
		"tannery": return Config.cost_tannery
		"church": return Config.cost_church
		"orchard": return Config.cost_orchard
		"herbgarden": return Config.cost_herbgarden
		"ashcatcher": return Config.cost_ashcatcher
		"cemetery": return Config.cost_cemetery
		"guardhouse": return Config.cost_guardhouse
		"school": return Config.cost_school
		"infirmary": return Config.cost_infirmary
		"festground": return Config.cost_festground
		"altar": return Config.cost_altar
	return 0


## Material für einen Neubau dieser Art. Auch für das Baumenü.
static func kind_cost(k: String) -> Dictionary:
	var d := {"holz": base_cost(k)}
	match k:
		"outpost": d["stein"] = Config.cost_outpost_stone
		"fisherhut": d["stein"] = Config.cost_fisherhut_stone
		"stall", "cattle", "pigsty", "henhouse", "sheepfold": d["stein"] = Config.cost_stall_stone
		"bakery": d["stein"] = Config.cost_bakery_stone
		"brewery": d["stein"] = Config.cost_brewery_stone
		"sawmill": d["stein"] = Config.cost_sawmill_stone
		"charcoal": d["stein"] = Config.cost_charcoal_stone
		"mine": d["bretter"] = Config.cost_mine_boards
		"smelter":
			d["stein"] = Config.cost_smelter_stone
		"smithy":
			d["stein"] = Config.cost_smithy_stone
			d["bretter"] = Config.cost_smithy_boards
		"tannery": d["stein"] = Config.cost_tannery_stone
		"church":
			d["stein"] = Config.cost_church_stone
			d["bretter"] = Config.cost_church_boards
			d["stoff"] = Config.cost_church_cloth
		"orchard": d["bretter"] = Config.cost_orchard_boards
		"cemetery": d["stein"] = Config.cost_cemetery_stone
		"guardhouse": d["stein"] = Config.cost_guardhouse_stone
		"school":
			d["stein"] = Config.cost_school_stone
			d["eisen"] = Config.cost_school_iron
		"infirmary": d["stein"] = Config.cost_infirmary_stone
		"festground":
			d["bretter"] = Config.cost_festground_boards
			d["stoff"] = Config.cost_festground_cloth
	return d


## Hütte, deren Arbeiter draußen (hinter der Mauer) Bäume fällen bzw. Pilze sammeln? -> "wood" / "food" / "".
func hut_kind() -> String:
	return {"woodcutter": "wood", "gatherer": "food"}.get(kind, "")


## Ablegen an der Hütte (wie an einem Lagerplatz): kind "wood"/"food" -> Holz/Pilze in den Abhol-Puffer.
func is_safe() -> bool:
	return built


func space(k: String) -> int:
	var g: String = Goods.LEGACY.get(k, k)
	return maxi(int(output_cap() - output.get(g, 0.0)), 0)


func put(k: String, n: int) -> int:
	var g: String = Goods.LEGACY.get(k, k)
	var m := mini(n, space(k))
	if m > 0:
		output[g] = output.get(g, 0.0) + m + (_bonus(m) if hut_kind() != "" else 0)   # 56. Chat: Spalter, Sortierer
		if kind == "woodcutter" and (replants() or helper("regrow") > 0.0) and g == "holz":
			_replant(m)
		_update_label()
	return m


var _plant_acc := 0.0              # Försterei: gefälltes Holz seit dem letzten Setzling


## Försterei: je Config.replant_wood Holz bepflanzen die Holzfäller den nächsten freien Platz um die Hütte.
func _replant(wood_in: int) -> void:
	_plant_acc += wood_in
	var forest := get_tree().get_first_node_in_group("forest")
	if forest == null:
		return
	while _plant_acc >= Config.replant_wood:
		_plant_acc -= Config.replant_wood
		if not forest.plant_near(global_position, Config.hut_radius, maxf(helper("regrow"), 1.0)):
			_plant_acc = 0.0           # kein Stumpf mehr in der Nähe
			break


## Försterei (Wunsch Max, 13.12.): Baumplätze rund ums eigene Gebäude im Hof (yard_reach) – hinter und neben dem Haus,
## nicht davor (Arbeitsplatz, und zur Kamera hin würden sie es verdecken).
## Die Holzfäller bepflanzen sie zuerst (sie liegen am nächsten).
func _plant_grove() -> void:
	var forest := get_tree().get_first_node_in_group("forest")
	var f := get_parent()
	if forest == null or not f.has_method("is_free_ground"):
		return
	var c := global_position
	var lo := Vector2(global_position.x, global_position.z) - footprint() / 2.0
	var hi := Vector2(global_position.x, global_position.z) + footprint() / 2.0
	if is_instance_valid(look):   # das Modell ist größer als die Grundfläche
		var bb: AABB = look.global_transform * (look.get_child(0) as MeshInstance3D).get_aabb()
		lo = Vector2(bb.position.x, bb.position.z)
		hi = Vector2(bb.end.x, bb.end.z)
	var pts := []
	for k in 18:
		var p := Hex.spot(c, 20.0 * k + (10.0 if k % 2 else 0.0), 4.3 if k % 2 else 3.5)
		if p.x > lo.x - 0.3 and p.x < hi.x + 0.3 and p.z > lo.y + 0.8:
			continue                   # im Haus oder davor
		if Hex.on_side(c, p, 1.0) and f.is_free_ground(p, 0.6) \
				and pts.all(func(q): return q.distance_to(p) > 1.4):
			pts.append(p)
	forest.add_spots(pts)


## Material für die Baustelle: Gut -> Menge.
func build_cost() -> Dictionary:
	if kind == "gatework":   # Etappe 10: Material für die nächste Torstufe
		var fort := get_parent()
		var l: int = fort.gate_level() + 1 if fort and fort.has_method("gate_level") else 2
		return fort.GATE_COSTS.get(l, {"holz": 1}).duplicate() if fort else {"holz": 1}
	return kind_cost(kind)


static func cost_text(c: Dictionary) -> String:
	var parts := []
	for g in c:
		parts.append("%d %s" % [c[g], Goods.name_of(g)])
	return ", ".join(parts)


## Wie viel von diesem Gut fehlt der Baustelle noch (ohne das, was schon unterwegs ist)?
func site_missing(g: String) -> float:
	if built:
		return 0.0
	return maxf(build_cost().get(g, 0) - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)


## Liegt alles Material auf der Baustelle?
func materials_complete() -> bool:
	var c := build_cost()
	for g in c:
		if input.get(g, 0.0) < c[g]:
			return false
	return true


func site_fraction() -> float:
	return clampf(progress / maxf(site_seconds(), 1.0), 0.0, 1.0)


## Arbeit bis zur Fertigstellung (s): Farm = Hof + Felder umgraben je Rasterfeld, sonst Config.build_seconds.
func site_seconds() -> float:
	if is_field():
		return Config.build_seconds + Config.field_plow_seconds * cell_count()
	return Config.build_seconds


## Anteil des Materials, der schon auf der Baustelle liegt (0–1).
func material_fraction() -> float:
	var c := build_cost()
	var need := 0.0
	var have := 0.0
	for g in c:
		need += c[g]
		have += minf(input.get(g, 0.0), c[g])
	return 1.0 if need <= 0.0 else have / need


## Gibt es gerade etwas zu bauen? Gebaut werden darf schon, sobald das erste Material da ist –
## so weit, wie das Material reicht (Wunsch Max: Bauen ging zu langsam los).
func has_site_work() -> bool:
	if built:
		return false
	if materials_complete():
		return progress < site_seconds()
	return progress < site_seconds() * material_fraction() - 0.05


## Ein Bewohner baut: amount Sekunden Arbeit. true = fertig.
func add_work(amount: float) -> bool:
	if built or material_fraction() <= 0.0:
		return false
	progress = minf(progress + amount, site_seconds() * material_fraction())
	var now := Time.get_ticks_msec()
	if now - _hammer_ms > 1300:   # 21. Chat: auf der Baustelle wird gehämmert
		_hammer_ms = now
		Sfx.play_at("hammer", global_position, 0.0, 0.15)
	_update_label()
	return progress >= site_seconds() and materials_complete()


func can_improve() -> bool:
	if is_outside_kind(kind) or kind == "gatework" or kind == "stall":   # Stall: erst die Tiere wählen
		return false   # 23. Chat: Fischerhütte, Erzgrube haben feste Plätze – Verbessern brachte nichts
	return level < max_level()   # 34. Chat (Max): jedes Gebäude im Dorf hat Stufen und füllt damit seine Wabe


func needs_worker() -> bool:
	return kind != "storehouse" and kind != "stall" and not is_house(kind) \
			and kind != "church" and kind != "festground" and kind != "school" and kind != "altar"   # 21. Chat: Friedhof hat jetzt einen Totengräber


## Wie viele Bewohner können hier arbeiten?
## Wird das Gebäude gerade gebraucht? (mit etwas Abstand, damit es nicht ständig hin und her springt)
## Gibt true zurück, wenn sich etwas geändert hat.
func update_need(fort: Node) -> bool:
	var was := resting
	var was_lack := lacking.duplicate()
	lacking.clear()
	match kind:
		"woodcutter":
			resting = fort.wood >= fort.wood_cap() - 1 if not resting else fort.wood >= fort.wood_cap() * 0.85
		"gatherer":
			resting = fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85
		"workshop":
			var arrow_want: float = target_of("pfeile", fort) - (Config.arrows_per_wood * 3 if resting else 0)
			resting = fort.bows_total() >= fort.residents.size() and fort.amount("pfeile") >= arrow_want \
					and not _forge_possible(fort, forge_job(fort))   # 23. Chat: Schmiede hat noch etwas zu tun
		"kitchen":
			var has_grain: bool = fort.amount("getreide") >= 1.0 or input.get("getreide", 0.0) >= 1.0 \
					or incoming.get("getreide", 0.0) >= 1.0
			if not has_grain:
				lacking.append("getreide")
			resting = not has_grain or (fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85)
		"farm":
			# nichts zu tun, solange alles wächst (oder das Getreide nicht abgeholt wird) – dann helfen die Bauern woanders
			resting = not field_has_work(fort)
		"cattle", "pigsty", "henhouse", "sheepfold":
			resting = animal_count() == 0
		"quarry", "tannery", "bakery", "brewery", "sawmill", "charcoal", "mine", "smelter", "smithy", "orchard", "herbgarden", "ashcatcher":
			_rest_why = _craft_rest(fort)
			resting = _rest_why != ""
		_:
			resting = false
	# 57. Chat: Grenze aus dem Gebäude-Menü – ist so viel im Lager, ruht es (wieder los erst ein Stück darunter)
	var g := limit_good()
	var lim: float = limits.get(g, 0)
	var hit: bool = lim > 0 and fort.amount(g) >= (lim * 0.9 if _limit_hit else lim)
	_limit_hit = hit and not resting   # nur, wenn nichts anderes es ruhen lässt
	resting = resting or hit
	if not resting:
		lacking.clear()
	if resting != was or lacking != was_lack:
		_update_label()
	return resting != was


## 57. Chat (Gebäude-Menü): das Gut, für das man eine Grenze setzen kann („" = keine). Werkstatt: eigene Ziele.
func limit_good() -> String:
	if kind == "workshop" or kind == "smithy" or kind == "pigsty":
		return ""
	var o := kind_outputs(kind)
	return o[0] if not o.is_empty() else ""


## Vorrat, den die Werkstatt hält, wenn keine Aufträge da sind (Gebäude-Menü, sonst Grundwert).
func target_of(g: String, fort: Node) -> float:
	if limits.has(g):
		return limits[g]
	if g == "werkzeug":
		return Config.tools_target + floorf(fort.residents.size() / 5.0)
	return Config.arrow_stock_target


## Warum ruht es? (für Menü und Schild)
func rest_reason() -> String:
	if _limit_hit:
		return "Limit reached (%d %s)" % [limits[limit_good()], Goods.name_of(limit_good())]
	match kind:
		"workshop": return "enough bows and arrows" + (", nothing to forge" if has_forge() else "")
		"kitchen": return "no grain" if get_parent().amount("getreide") < 1.0 else "food storage full"
		"woodcutter": return "wood storage full"
		"gatherer": return "food storage full"
		"farm": return "grain is ready" if _ripe_cells() > 0 else "grain is growing"
		"cattle", "pigsty", "henhouse", "sheepfold": return "no animals"
	if is_crafter():
		return _rest_why
	return ""


## Werkstatt (Etappe 8): Warum soll sie ruhen? "" = sie wird gebraucht.
## Ruht, wenn eine Zutat weder im Lager noch am Gebäude ist, oder wenn genug von der Ware da ist.
func _craft_rest(fort: Node) -> String:
	var r := my_recipe()
	var missing := []
	for g in r["in"]:
		if g == "mehl":   # Mühle: Mehl entsteht am Gebäude aus Getreide
			if fort.amount("getreide") + input.get("getreide", 0.0) + incoming.get("getreide", 0.0) \
					+ input.get("mehl", 0.0) < r["in"][g]:
				missing.append("getreide")
			continue
		if fort.amount(g) + input.get(g, 0.0) + incoming.get(g, 0.0) < r["in"][g]:
			missing.append(g)
	if not missing.is_empty() and (not r.get("any", false) or missing.size() == r["in"].size()):
		lacking.assign(missing)
		return "%s missing" % " and ".join(missing.map(func(g): return Goods.name_of(g)))
	var o: String = r["out"]
	var full: bool
	if o == "werkzeug":
		var target: float = target_of("werkzeug", fort)
		full = fort.amount(o) >= (target if not resting else target - 1.0)
		return "enough tools" if full else ""
	if Goods.is_food(o):
		full = fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85
		return "food storage full" if full else ""
	full = fort.room_for(o) < r["n"] if not resting else fort.room_for(o) < Config.good_cap * 0.15
	return ("storage full (%s)" % Goods.name_of(o)) if full else ""


func wanted_workers() -> int:
	return mini(wanted, capacity())


func capacity(at_level := -1) -> int:
	var l := level if at_level < 0 else at_level
	if l <= 0 or not needs_worker():
		return 0
	if kind == "woodcutter" or kind == "gatherer":
		return l + 1   # Stufe 1: 2 Arbeiter, jede Stufe einer mehr
	if is_field():
		return clampi(ceili(float(cell_count()) / maxf(Config.field_cells_per_farmer, 1)), 1, 4)
	if is_stall():
		return mini(l, ROLES[kind].size() + 1)   # 56. Chat: Stufe 2 Melker o. ä., Stufe 3 Schlachter
	if kind == "guardhouse":
		return Config.patrol_per_level * l
	if kind == "infirmary":
		return Config.healer_places * l
	if kind == "outpost":
		return Config.outpost_guards
	if kind == "fisherhut":
		return Config.fisherhut_places
	return 1 if kind == "cemetery" else l


## Beschreibung der Stufe l (für den Bau-/Verbessern-Knopf).
func description(l := 1) -> String:
	match kind:
		"storehouse": return "+%d storage for wood and food" % (Config.storehouse_bonus * l)
		"farm": return "%d fields (%d grid fields), %s – sow, grow, reap: %d grain per grid field" % [
				plots.size(), cell_count(), _places(l), Config.field_yield]
		"stall": return "Still empty – choose which animals should live here"
		"cattle": return "Room for %d oxen/cows – a cow gives %d milk a day; surplus cattle are slaughtered (meat, hides)" % [
				stall_room(l), int(Config.milk_per_cow)]
		"pigsty": return "Room for %d pigs – breed at night; surplus ones are slaughtered (meat, hides)" % [
				stall_room(l)]
		"henhouse": return "Room for %d chickens – %.1f eggs per hen a day (they forage themselves)" % [
				stall_room(l), Config.eggs_per_hen]
		"bakery":
			if l >= 2:
				return "Bakery with mill: %s – the mill grinds 1 grain into 1 flour every %d s, baking takes %d flour + %d wood → %d bread every %d s" % [
						_places(l), int(Config.mill_seconds), Config.mill_bake_flour, Config.bakery_wood, Config.mill_bread,
						int(Config.mill_bake_seconds)]
			return "%s, %s each every %d s (hand mill, slow)" % [_places(l), recipe_text(kind), int(recipe(kind)["secs"])]
		"brewery", "sawmill", "charcoal", "smelter", "smithy", "tannery":
			return "%s, %s each every %d s" % [_places(l), recipe_text(kind), int(recipe(kind)["secs"])]
		"quarry": return "%s, 1 stone each every %d s" % [_places(l), int(Config.quarry_seconds)]
		"orchard": return "%s, %d fruit each every %d s" % [_places(l), Config.orchard_fruit, int(Config.orchard_seconds)]
		"fisherhut": return "out by the brook: %s, 1 fish each every %d s – only by day, for whoever is outside; patrols nearby = escort (+%d %%)" % [
				_places(l), int(Config.fisherhut_seconds), roundi(Config.escort_speed * 100)]
		"herbgarden": return "%s, %d healing herbs each every %d s" % [_places(l), Config.herbgarden_herbs, int(Config.herbgarden_seconds)]
		"ashcatcher": return "%s, %d ash each every %d s – %d× during ash rain. Ash fertilizes fields or remains as a legacy at the end of the run" % [
				_places(l), Config.ashcatch_ash, int(Config.ashcatch_seconds), roundi(Config.rain_catch)]
		"cemetery": return "Room for %d graves – grief fades faster, mourners visit the grave. 1 gravedigger: buries the dead (funeral) and tends the graves" % (Config.cemetery_graves * l)
		"infirmary": return "%d healers: learn healing here, then go out with the patrol and heal residents, guards and patrols (%d health every %d s)" % [
				Config.healer_places * l, int(Config.healer_amount), int(Config.healer_interval)]
		"guardhouse": return "%d places for patrols (1 spear + 1 bow each) – they walk outside the wall to the gatherers" % (
				Config.patrol_per_level * l)
		"festground": return "The village celebrates here: hold a village feast in the Storage menu (mood +%d for %s days)" % [
				int(Config.feast_mood), str(Config.feast_days)]
		"sheepfold": return "Room for %d sheep – %.1f cloth per sheep a day (from the wool); surplus ones are slaughtered" % [
				stall_room(l), Config.wool_per_sheep]
		"church": return "Mood +%d for everyone, grief fades twice as fast; keeps relics (per relic: madness −%d every morning, mood +%d)" % [
				int(Config.church_mood + 2.0 * (l - 1)), int(Config.relic_madness), int(Config.relic_mood)]
		"altar": return "The hero prays here once a day: madness −%d (kneel %d s)%s" % [int(Config.altar_madness[clampi(l, 1, 3) - 1]),
				int(Config.pray_seconds), " – residents come to pray too (mood +%d)" % int(Config.drive_church_mood) if l >= 3 else ""]
		"school": return "Buy new range shapes for your attacks (%d shapes) and raise shapes to level II/III" % \
				SkillData.FORMS.values().filter(func(v): return v[2] <= l).size()
		"mine": return "%s, 1 iron ore each every %d s (from the rock below the wall)" % [_places(l), int(Config.mine_seconds)]
		"house": return "%d houses in a ring around a well, %d residents each%s" % [house_count(l), Config.hut_places,
				" – timber-framed: nicer living (mood +%d)" % int(Config.timber_mood) if l >= Config.house_fine_level else ""]
		"kitchen":
			if l >= 2:
				return "Tavern: %s cook porridge, residents eat here – 1 food satisfies +%d %%, mood +%d" % [
						_places(l), roundi(Config.tavern_satiety_per_level * (l - 1) * 100), roundi(Config.tavern_mood * (l - 1))]
			return "%s, 1 porridge each every %d s from 1 grain (raw grain isn't edible)" % [_places(l), int(Config.kitchen_seconds)]
		"woodcutter":
			if l >= 3:
				return "Forester's Lodge: %s – fell trees and replant (1 sapling per %d wood, regrows in %d s)" % [
						_places(l), Config.replant_wood, roundi(Config.tree_regrow)]
			return "%s – fell trees up to %d m around the hut (only behind the wall)" % [_places(l), int(Config.hut_radius)]
		"gatherer":
			if l >= 3:
				return "Mushroom Farm: %s – mushroom patches up to %d m around the hut regrow %d× as fast" % [
						_places(l), int(Config.hut_radius), roundi(Config.mushroom_farm_factor)]
			return "%s – gather mushrooms up to %d m around the hut (only behind the wall)" % [_places(l), int(Config.hut_radius)]
		"workshop":
			var bows := "%s, 1 bow each every %d s (%d wood) or %d arrows every %d s (1 wood)" % [_places(l),
				int(Config.bow_craft_seconds), Config.bow_wood_cost, Config.arrows_per_wood, int(Config.arrow_craft_seconds)]
			if l >= 2:
				return "Smithy: " + bows + " – plus tools (1 iron + %d charcoal), spears, lanterns, gear for hero and guards, runewords" % Config.smithy_coal
			return bows
		"outpost": return "%d tower guards: each shoots" % Config.outpost_guards + " from above during work hours (damage %d · %d m), the torch on top keeps enemies away (Lighteaters can put it out)" % [
				roundi(Config.outpost_damage), roundi(Config.outpost_range)]
	return ""


func _places(l: int) -> String:
	var n := capacity(l)
	return "1 job" if n == 1 else "%d jobs" % n


func _ready() -> void:
	add_to_group("buildings")
	Lights.register_occluder.call_deferred(self)
	_plot = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = footprint() + Vector2(0.6, 0.6)
	if is_field():
		_set_plots()
		if not built:
			_make_plot_marks(mat_plot())
	_plot.mesh = pm
	_plot.material_override = mat_plot()
	_plot.position.y = 0.02
	add_child(_plot)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 24   # 16.12. (Max): gerade, aber auf dem Dach (_set_label), sonst klein darüber
	_label.outline_size = 7
	_label.no_depth_test = true   # das gemalte Dach weicht vom Modell ab, sonst schneidet es die Schrift
	_label.position.y = 1.2
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.modulate = Color(1, 1, 1, 0.9)
	add_child(_label)
	_sub = Label3D.new()
	_sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sub.fixed_size = true
	_sub.pixel_size = 0.0009
	_sub.font_size = 17
	_sub.outline_size = 5
	_sub.no_depth_test = true
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_sub.modulate = Color(1, 0.85, 0.6, 0.75)
	_label.add_child(_sub)
	_sub.visible = UiStyle.is_phone()   # 30. Chat (Max): am PC die Einzelheiten erst beim Drüberfahren (set_hover)
	if not built:
		_make_site()
	_update_label()


## Bodenfläche unter Baustellen (20. Chat: beleuchtet wie der Boden, unter der Dunkelheit).
static func mat_plot() -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.albedo_color = Color(0.85, 0.65, 0.4, 0.28)
	mat.render_priority = Material.RENDER_PRIORITY_MIN
	return mat


## Farm-Baustelle: die Felder ringsum sind schon abgesteckt (helle Flächen, verschwinden beim Fertigstellen).
func _make_plot_marks(mat: Material) -> void:
	for s in plots:
		var m := MeshInstance3D.new()
		m.mesh = wedge_mesh(s)
		m.material_override = mat
		m.position.y = 0.02
		add_child(m)
		_plot_marks.append(m)


## Fläche eines Keils der Farm (Seite s) zwischen Hof und Wegrand – flach, relativ zur Hofmitte.
static func wedge_mesh(s: int) -> ArrayMesh:
	var a := deg_to_rad(30.0 + 60.0 * s)
	var d := Vector3(cos(a), 0, sin(a))
	var t := Vector3(-d.z, 0, d.x) * tan(PI / 6.0)
	var t0 := Config.farm_yard
	var t1 := Config.yard_reach
	var v := PackedVector3Array([d * t0 - t * t0, d * t1 - t * t1, d * t1 + t * t1,
			d * t0 - t * t0, d * t1 + t * t1, d * t0 + t * t0])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	var nrm := PackedVector3Array()
	nrm.resize(6)
	nrm.fill(Vector3.UP)
	arr[Mesh.ARRAY_NORMAL] = nrm
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


## Baustelle: vier Gerüstpfosten, ein Querbalken und ein Fortschrittsbalken.
func _make_site() -> void:
	_site = Node3D.new()
	add_child(_site)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	var half := footprint() / 2.0
	var post_h := 2.2
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, post_h, 0.12)
			m.mesh = bm
			m.material_override = wood
			m.position = Vector3(sx * half.x, post_h / 2.0, sz * half.y)
			_site.add_child(m)
	for sz in [-1, 1]:
		var b := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(half.x * 2.0 + 0.2, 0.1, 0.1)
		b.mesh = bb
		b.material_override = wood
		b.position = Vector3(0, 1.9, sz * half.y)
		_site.add_child(b)
	_bar = Node3D.new()
	_bar.set_script(HpBar)
	add_child(_bar)
	_bar.setup(1.6)
	_bar.position.y = 2.6
	_bar._fill.material_override.albedo_color = Color(0.95, 0.75, 0.35)


func update_label() -> void:
	_update_label()


func _update_label() -> void:
	if not built:
		var t := "Construction site: %s" % display_name()
		var c := build_cost()
		if progress > 0.0:
			t += "\nunder construction – %d %%" % roundi(site_fraction() * 100.0)
		if has_site_work() and builders.is_empty():
			t += "\n(waiting for builders)"
		if not materials_complete():
			var parts := []
			for g in c:
				parts.append("%s %d/%d" % [Goods.name_of(g), int(input.get(g, 0.0)), c[g]])
			t += "\n" + " · ".join(parts)
		_set_label(t, 3.2)
		if _bar:
			_bar.set_fraction(maxf(site_fraction(), 0.002))
			_bar.visible = progress > 0.0   # Balken erst, wenn gebaut wird
		return
	var t := display_name() + (" (Lv. %d)" % level if level > 1 and not is_inn() and not has_forge() and not has_mill() else "") \
			+ (" (Lv. %d)" % (level - 1) if has_forge() and level > 2 else "") \
			+ (" (Lv. %d)" % inn_level() if inn_level() > 1 else "")
	if needs_worker() and resting:
		t += "\n(resting – %s)" % rest_reason()
	elif needs_worker():
		if workers.is_empty():
			t += "\n(no resident)"
		elif capacity() > 1:
			t += "\n%d/%d residents" % [workers.size(), capacity()]
		if burial_text() != "":
			t += "\n" + burial_text()
	if is_field():
		t = "%s (%d %s)" % [display_name(), plots.size(), "field" if plots.size() == 1 else "fields"] \
				+ t.substr(display_name().length())
		var parts := []
		if _ripe_cells() > 0:
			parts.append("ripe %d" % _ripe_cells())
		if _growing_cells() > 0:
			parts.append("growing %d" % _growing_cells())
		if _bare_cells() > 0:
			parts.append("empty %d" % _bare_cells())
		t += "\n" + " · ".join(parts)
	if is_stall() and built:
		var a := []
		for sp in ["ochse", "kuh", "schwein", "huhn", "schaf"]:
			if animals.get(sp, 0) > 0:
				a.append("%d %s" % [animals[sp], get_parent().animal_name(sp, animals[sp]) if get_parent().has_method("animal_name") else sp])
		t += "\n" + (", ".join(a) if not a.is_empty() else "empty") + " (place %d)" % stall_room()
	if kind == "workshop" and built:
		t += "\nWood here: %d" % int(input.get("holz", 0.0))
		if has_forge():
			var fj := forge_job(get_parent())
			if not fj.is_empty():
				var have := []
				for g in fj["in"]:
					if g != "holz":
						have.append("%s %d" % [Goods.name_of(g), int(input.get(g, 0.0))])
				t += "\nforging: %s%s" % [Goods.name_of(fj["out"]), (" (" + " · ".join(have) + ")") if not have.is_empty() else ""]
	if kind == "kitchen" and built:
		t += "\nGrain here: %d" % int(input.get("getreide", 0.0))
	if is_crafter() and built and kind != "mine":
		var have := []
		if has_mill():
			have.append("Grain %d" % int(input.get("getreide", 0.0)))
		for g in my_recipe()["in"]:
			have.append("%s %d" % ["Flour" if g == "mehl" else Goods.name_of(g), int(input.get(g, 0.0))])
		t += "\nhere: " + " · ".join(have)
	_set_label(t, 4.6 if kind == "outpost" else 3.2)


## 30. Chat (Max): Maus über dem Gebäude (nur PC, fortress._hover_step) – dann Name und Einzelheiten zeigen.
func set_hover(on: bool) -> void:
	_hover_on = on
	_sync_label()


## 60. Chat: Name zeigen (nah am Helden, beim Bauen, Baustelle) – fortress._label_step.
func show_name(on: bool) -> void:
	if on != _named:
		_named = on
		_sync_label()


var _named := true
var _hover_on := false


func _sync_label() -> void:
	if _label:
		_label.visible = _named or _hover_on
		_sub.visible = _hover_on or UiStyle.is_phone()


## Beschriftung über dem Gebäude (Wunsch Max, zwölfter Chat): erste Zeile = Name in Weiß, der Rest kleiner darunter.
## Bei gemalten Modellen steht der Name gerade (zur Kamera) mitten auf der vorderen Dachfläche (_roof_spot); 61. Chat lag
## er flach auf dem Dach, 16.12. wollte Max ihn wieder gerade.
func _set_label(t: String, y: float) -> void:
	var cut := t.find("\n")
	_label.text = t if cut < 0 else t.substr(0, cut)
	_sub.text = "" if cut < 0 else t.substr(cut + 1)
	var spot: Array = _roof_spot() if built and is_instance_valid(look) else []
	_label.position = spot[0] if not spot.is_empty() else Vector3(0, y, 0)
	_show_wares()
	_show_lack()


## 18.12. (Max: Wirtschaft effektiver): Engpass – fehlt eine Zutat, steht ihr Symbol rot über dem Dach, immer sichtbar.
var _lack: Node3D
func _show_lack() -> void:
	var gs := lacking.filter(func(g): return ResourceLoader.exists(WARE_ICON % g))
	if _lack == null:
		if gs.is_empty():
			return
		_lack = Node3D.new()
		add_child(_lack)
	for c in _lack.get_children():
		c.free()
	_lack.position = _label.position + Vector3(0, 1.3, 0)
	for i in gs.size():
		var at := LookProp.CAM.x * (i - (gs.size() - 1) / 2.0) * 1.6
		var icon := Sprite3D.new()
		icon.texture = load(WARE_ICON % gs[i])
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.fixed_size = true
		icon.pixel_size = 0.0013
		icon.no_depth_test = true
		icon.modulate = Color(1, 0.35, 0.25)
		icon.position = at
		_lack.add_child(icon)
		var x := Label3D.new()
		x.text = "!"
		x.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		x.fixed_size = true
		x.pixel_size = 0.0011
		x.font_size = 40
		x.outline_size = 10
		x.no_depth_test = true
		x.modulate = Color(1, 0.3, 0.2)
		x.position = at + LookProp.CAM.x * 0.45 + Vector3(0, 0.25, 0)
		_lack.add_child(x)


## 16.12. (Max): Was am Gebäude zum Abholen bereitliegt – Symbol je Ware (assets/ui/waren, game-icons.net) mit Anzahl,
## vor dem Gebäude zur Kamera hin. Höchstens 3 Waren; Zahl orange, wenn nichts mehr hinpasst.
var _wares: Node3D
func _show_wares() -> void:
	var gs := output.keys().filter(func(g): return output[g] >= 1.0 and ResourceLoader.exists(WARE_ICON % g))
	if _wares == null:
		if gs.is_empty():
			return
		_wares = Node3D.new()
		add_child(_wares)
	for c in _wares.get_children():
		c.free()
	var n := mini(gs.size(), 3)
	_wares.position = LookProp.CAM.z * 2.6 + Vector3(0, 0.4, 0)
	for i in n:
		var at := LookProp.CAM.x * (i - (n - 1) / 2.0) * 2.2
		var icon := Sprite3D.new()
		icon.texture = load(WARE_ICON % gs[i])
		icon.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		icon.fixed_size = true
		icon.pixel_size = 0.0011
		icon.no_depth_test = true
		icon.position = at - LookProp.CAM.x * 0.35
		_wares.add_child(icon)
		var num := Label3D.new()
		num.text = str(int(output[gs[i]]))
		num.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		num.fixed_size = true
		num.pixel_size = 0.0009
		num.font_size = 34
		num.outline_size = 9
		num.no_depth_test = true
		num.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		num.modulate = Color(1, 0.65, 0.3) if output[gs[i]] >= output_cap() else Color(1, 1, 1, 0.95)
		num.position = at + LookProp.CAM.x * 0.2
		_wares.add_child(num)
const WARE_ICON := "res://assets/ui/waren/%s.svg"


## Vordere Dachfläche (zur Kamera hin) des Modells: [Mitte in Gebäude-Koordinaten] oder [].
## Einmal je Modell gerechnet (Meta am Modell).
func _roof_spot() -> Array:
	if look.has_meta("roof"):
		return look.get_meta("roof")
	var res := []
	var mi := look.get_child(0) as MeshInstance3D
	if mi and mi.mesh is ArrayMesh:
		var tr := Transform3D()
		var n: Node = mi
		while n != self and n is Node3D:
			tr = (n as Node3D).transform * tr
			n = n.get_parent()
		var cam := LookProp.CAM.z
		var top := (tr * mi.mesh.get_aabb()).end.y
		var groups := {}   # gerundete Normale → [Fläche, Schwerpunkt·Fläche]
		for si in mi.mesh.get_surface_count():
			var arr := mi.mesh.surface_get_arrays(si)
			var v: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
			var cnt := idx.size() if not idx.is_empty() else v.size()
			for i in range(0, cnt - 2, 3):
				var p0 := tr * v[idx[i] if not idx.is_empty() else i]
				var p1 := tr * v[idx[i + 1] if not idx.is_empty() else i + 1]
				var p2 := tr * v[idx[i + 2] if not idx.is_empty() else i + 2]
				var c := (p1 - p0).cross(p2 - p0)
				var area := c.length() * 0.5
				if area < 0.01:
					continue
				var nn := c.normalized()
				if nn.y < 0.0:
					nn = -nn
				var mid := (p0 + p1 + p2) / 3.0
				if nn.y < 0.3 or nn.y > 0.995 or nn.dot(cam) < 0.2 or mid.y < top * 0.5:
					continue
				var key := (nn * 10.0).round()
				var g: Array = groups.get(key, [0.0, Vector3.ZERO])
				g[0] += area
				g[1] += mid * area
				groups[key] = g
		var best := -1.0
		for key in groups:
			var g: Array = groups[key]
			var sc: float = g[0] * (key as Vector3).normalized().dot(cam)
			if sc > best:
				best = sc
				var nn := (key as Vector3).normalized()
				res = [g[1] / g[0] + nn * 0.12]
	look.set_meta("roof", res)
	return res


## Bauen bzw. eine Stufe verbessern (Kosten zieht die Festung ab).
func improve() -> void:
	if level == 0:
		if _site:
			_site.queue_free()
			_bar.queue_free()
			_site = null
			_bar = null
		input.clear()
		incoming.clear()
		for w in builders:
			if is_instance_valid(w) and w.has_method("accomplish"):
				w.accomplish(Config.pride_built)   # 24. Chat: geschafft – die Baustelle steht
		builders.clear()
	level += 1
	built = true
	Sfx.play_at("gate", global_position, 0.0, 0.0)
	if is_field():
		_set_plots()
	_build_house()   # 34. Chat: jede Stufe baut die Wabe neu auf – mit allem, was dazukommt
	_make_herd()
	if kind == "house" and get_parent().has_method("add_homes"):
		get_parent().add_homes(self)
	if kind == "woodcutter" and replants():
		_plant_grove()
	_update_label()


func _make_herd() -> void:
	if not is_stall():
		return
	if _herd == null:
		_herd = AnimalsScript.new()
		add_child(_herd)
	var pw := pen_size()
	_herd.area = Rect2(-pw.x + 0.3, -0.1, pw.x * 2.0 - 0.6, pw.y)   # der Pferch vor dem Stall
	_herd.set_animals(animals)


## Das Gebäude (neu) aufbauen: Haupthaus, was die Stufe mitbringt (Wirtshaus, Schmiede, Mühle) und die Ausstattung der
## Wabe (34. Chat, Max: „die Gebäude sollen die Wabe mit ihren Stufen immer weiter ausfüllen und schön machen“).
func _build_house() -> void:
	_plot.visible = false
	if _house:
		_house.queue_free()
	_crops.clear()
	_sails = null
	_outpost_flame = null
	_house = Node3D.new()
	add_child(_house)
	_build_main()
	if kind == "workshop" and level >= 2:
		_make_forge()   # 23. Chat: aus der Werkstatt wird eine Schmiede
	if kind == "bakery" and level >= 2:
		_make_mill()    # 29. Chat: Mühle an der Bäckerei
	_build_deco()
	if LOOK_3D.has(kind):
		_look_model()
	_build_seats()
	MeshMerge.merge(_house, _crops + ([_outpost_flame] if _outpost_flame else []))


func _build_main() -> void:
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.32, 0.27, 0.22)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.2, 0.15, 0.12)
	if is_stall():
		_build_stall(wall, roof)
		return
	if kind == "outpost":
		# Kleiner Wachturm: vier Pfosten, Plattform mit Brüstung, Fackel oben
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				_add_box(Vector3(0.2, 3.0, 0.2), Vector3(sx * 0.7, 1.5, sz * 0.7), wall)
		_add_box(Vector3(1.8, 0.15, 1.8), Vector3(0, 2.9, 0), roof)
		for side in [Vector3(0, 3.2, 0.85), Vector3(0, 3.2, -0.85)]:
			_add_box(Vector3(1.8, 0.45, 0.08), side, wall)
		for side in [Vector3(0.85, 3.2, 0), Vector3(-0.85, 3.2, 0)]:
			_add_box(Vector3(0.08, 0.45, 1.8), side, wall)
		_add_box(Vector3(0.6, 0.7, 0.08), Vector3(0, 1.0, 0.75), roof)   # Leiter
		var flame := StandardMaterial3D.new()
		flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flame.albedo_color = Color(1.0, 0.7, 0.25)
		_add_box(Vector3(0.08, 0.7, 0.08), Vector3(0.8, 3.6, 0.8), wall)
		_outpost_flame = _add_box(Vector3(0.22, 0.3, 0.22), Vector3(0.8, 4.05, 0.8), flame)
		var lt := OmniLight3D.new()
		_outpost_lamp = lt
		lt.light_color = Color(1.0, 0.7, 0.4)
		lt.omni_range = Config.outpost_light
		lt.light_energy = 1.6
		lt.position = Vector3(0.8, 4.2, 0.8)
		_house.add_child(lt)
	elif kind == "fisherhut":
		_build_fisherhut(wall, roof)
	elif kind == "farm":
		_build_farm(wall, roof)
	elif kind == "charcoal":
		_build_charcoal(wall)
	elif kind == "mine":
		_build_mine(wall, roof)
	elif kind == "smelter":
		_build_smelter(wall)
	elif kind == "quarry":
		_build_quarry(wall)
	elif kind == "orchard":
		_build_orchard(wall)
	elif kind == "herbgarden":
		_build_herbgarden(wall)
	elif kind == "ashcatcher":
		_build_ashcatcher(wall)
	elif kind == "festground":
		_build_festground(wall)
	elif kind == "cemetery":
		_build_cemetery(wall)
	elif kind == "guardhouse":
		_build_guardhouse(wall, roof)
	elif kind == "infirmary":
		_build_infirmary(wall, roof)
	elif kind == "church":
		_build_church(roof)
	elif kind == "house":
		_build_well(wall, roof)
		return
	else:
		_add_box(Vector3(3.4, 2.0, 3.0), Vector3(0, 1.0, 0), wall)
		_add_box(Vector3(3.8, 0.3, 3.4), Vector3(0, 2.2, 0), roof)
		if kind == "bakery" or kind == "smithy":
			# Backofen (Kuppel aus Stein) bzw. Esse mit Glut und Amboss, dazu ein Schornstein
			var stone := StandardMaterial3D.new()
			stone.albedo_color = Color(0.55, 0.52, 0.5)
			var ember := StandardMaterial3D.new()
			ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ember.albedo_color = Color(1.0, 0.45, 0.12)
			_add_box(Vector3(0.45, 1.4, 0.45), Vector3(1.1, 2.9, -0.8), stone)
			if kind == "bakery":
				var dome := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.75
				sm.height = 1.1
				dome.mesh = sm
				dome.material_override = stone
				dome.position = Vector3(0, 0.3, 1.95)
				_house.add_child(dome)
				_add_box(Vector3(0.4, 0.3, 0.1), Vector3(0, 0.3, 2.68), ember)
				var bread := StandardMaterial3D.new()
				bread.albedo_color = Color(0.75, 0.5, 0.25)
				for i in 3:
					_add_box(Vector3(0.3, 0.15, 0.2), Vector3(-1.3 + i * 0.35, 0.55, 1.8), bread)
				_add_box(Vector3(1.2, 0.08, 0.5), Vector3(-0.95, 0.45, 1.8), wall)   # Brett mit Broten
			else:
				_add_box(Vector3(1.0, 0.7, 0.8), Vector3(-0.6, 0.35, 1.9), stone)   # Esse
				_add_box(Vector3(0.6, 0.08, 0.5), Vector3(-0.6, 0.72, 1.9), ember)
				var iron := StandardMaterial3D.new()
				iron.albedo_color = Color(0.2, 0.2, 0.22)
				_add_box(Vector3(0.25, 0.45, 0.25), Vector3(0.7, 0.22, 1.9), wall)   # Klotz
				_add_box(Vector3(0.6, 0.15, 0.25), Vector3(0.7, 0.52, 1.9), iron)    # Amboss
		if kind == "brewery":
			# Fässer und ein Braukessel vor dem Haus
			var barrel := StandardMaterial3D.new()
			barrel.albedo_color = Color(0.55, 0.35, 0.18)
			for i in 3:
				var b := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.3
				cm.bottom_radius = 0.3
				cm.height = 0.7
				b.mesh = cm
				b.material_override = barrel
				b.position = Vector3(-1.2 + i * 0.7, 0.35, 1.95)
				_house.add_child(b)
			var pot := StandardMaterial3D.new()
			pot.albedo_color = Color(0.6, 0.4, 0.2)
			_add_box(Vector3(0.7, 0.6, 0.7), Vector3(1.3, 0.3, 1.9), pot)
		if kind == "sawmill":
			# Sägebock mit Stamm und ein Stapel Bretter
			var logs := StandardMaterial3D.new()
			logs.albedo_color = Color(0.5, 0.32, 0.18)
			var planks := StandardMaterial3D.new()
			planks.albedo_color = Color(0.75, 0.56, 0.32)
			_add_box(Vector3(0.15, 0.6, 0.15), Vector3(-1.2, 0.3, 1.9), logs)
			_add_box(Vector3(0.15, 0.6, 0.15), Vector3(0.2, 0.3, 1.9), logs)
			_add_box(Vector3(1.8, 0.3, 0.3), Vector3(-0.5, 0.75, 1.9), logs)
			for i in 4:
				_add_box(Vector3(1.2, 0.06, 0.4), Vector3(1.1, 0.04 + i * 0.07, 2.0), planks)
		_stage6_extras(wall, roof)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 3, 3.0)
	shape.shape = box
	shape.position.y = 1.5
	# 32. Chat: kein schmaler Spalt zur Mauer, in dem der Held festhängt
	var gap: float = WorldScript.wall_gap(global_position.z - box.size.z / 2.0)
	box.size.z += gap
	shape.position.z -= gap / 2.0
	body.add_child(shape)
	_house.add_child(body)


## Farm (29. Chat): Hof mit Scheunendach und Garbenstapel, ringsum die Felder – brauner Acker mit einem
## Pflanzenbüschel je Rasterfeld (wächst sichtbar, reif = golden), Pflöcke an den Ecken. Über die Felder kann
## man laufen (keine Kollision), der Hof ist fest.
func _build_farm(wall: Material, roof: Material) -> void:
	_add_box(Vector3(3.4, 2.2, 3.0), Vector3(0, 1.1, 0), wall)
	_add_box(Vector3(3.8, 0.4, 3.4), Vector3(0, 2.4, 0), roof)
	_add_box(Vector3(2.6, 0.45, 2.4), Vector3(0, 2.8, 0), roof)
	var sheaf := StandardMaterial3D.new()
	sheaf.albedo_color = Color(0.85, 0.7, 0.3)
	var front := (work_spot_front() - global_position).normalized() * 1.85
	var side := front.cross(Vector3.UP).normalized()
	for i in 3:
		_add_box(Vector3(0.35, 0.6, 0.35), front + side * (-0.6 + i * 0.6) + Vector3(0, 0.3, 0), sheaf)
	for m in _plot_marks:
		m.queue_free()
	_plot_marks.clear()
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.3, 0.22, 0.14)
	var stake := StandardMaterial3D.new()
	stake.albedo_color = Color(0.45, 0.33, 0.2)
	for s in plots:
		var w := MeshInstance3D.new()   # Acker als Keil der Wabe, Pflöcke an den äußeren Ecken
		w.mesh = wedge_mesh(s)
		w.material_override = soil
		w.position.y = 0.03
		w.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		w.set_meta("keep", true)   # Felder bleiben neben dem gemalten Hof (_look_model)
		_house.add_child(w)
		var a := deg_to_rad(30.0 + 60.0 * s)
		var d := Vector3(cos(a), 0, sin(a))
		var t1 := Config.yard_reach
		for k in [-1, 1]:
			_add_box(Vector3(0.1, 0.6, 0.1), d * t1 + Vector3(-d.z, 0, d.x) * t1 * tan(PI / 6.0) * k + Vector3(0, 0.3, 0),
					stake).set_meta("keep", true)
	_crop_mats.clear()
	var cols := [Color(0.35, 0.6, 0.25), Color(0.85, 0.72, 0.3)]
	for c in cols:   # wächst, reif
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_crop_mats.append(m)
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 1.0, 0.9)
	_crops.clear()
	for i in cell_count():
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.position = _cell_local(i)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		m.set_meta("keep", true)
		_house.add_child(m)
		_crops.append(m)
	_update_crops()


## 23. Chat: Aus der Werkstatt wird eine Schmiede – Esse mit Glut, Amboss und Schornstein.
func _make_forge() -> void:
	if _house == null:
		return
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.52, 0.5)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(1.0, 0.45, 0.12)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.2, 0.2, 0.22)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	_add_box(Vector3(0.45, 1.4, 0.45), Vector3(1.1, 2.9, -0.8), stone)       # Schornstein
	_add_box(Vector3(1.0, 0.7, 0.8), Vector3(-0.6, 0.35, 1.9), stone)        # Esse
	_add_box(Vector3(0.6, 0.08, 0.5), Vector3(-0.6, 0.72, 1.9), ember)
	_add_box(Vector3(0.25, 0.45, 0.25), Vector3(0.7, 0.22, 1.9), wood)       # Klotz
	_add_box(Vector3(0.6, 0.15, 0.25), Vector3(0.7, 0.52, 1.9), iron)        # Amboss


func _add_prism(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var pm := PrismMesh.new()
	pm.size = size
	m.mesh = pm
	m.material_override = mat
	m.position = pos
	_house.add_child(m)
	return m


## Stall: halbe Breite und Tiefe des Pferchs vor dem Stall (wächst mit der Stufe).
func pen_size() -> Vector2:
	var l := clampi(level, 1, MAX_LEVEL)
	return [Vector2(1.8, 1.8), Vector2(2.6, 2.6), Vector2(3.3, 3.3)][l - 1]


## Wohnwabe: Platz mit Brunnen in der Mitte (die Häuser ringsum sind eigene Knoten, fortress.add_homes).
func _build_well(wall: Material, roof: Material) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.49, 0.47)
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.12, 0.2, 0.26)
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.6
	cm.bottom_radius = 0.65
	cm.height = 0.7
	cm.radial_segments = 10
	ring.mesh = cm
	ring.material_override = stone
	ring.position.y = 0.35
	_house.add_child(ring)
	_add_box(Vector3(0.8, 0.05, 0.8), Vector3(0, 0.68, 0), water)
	for sx in [-1, 1]:
		_add_box(Vector3(0.12, 1.6, 0.12), Vector3(sx * 0.6, 0.8, 0), wall)
	_add_prism(Vector3(1.6, 0.5, 1.0), Vector3(0, 1.85, 0), roof)
	var gravel := StandardMaterial3D.new()
	gravel.albedo_color = Color(0.36, 0.33, 0.29)
	gravel.render_priority = Material.RENDER_PRIORITY_MIN
	var plaza := MeshInstance3D.new()
	var pc := CylinderMesh.new()
	pc.top_radius = Config.home_ring - 1.2
	pc.bottom_radius = pc.top_radius
	pc.height = 0.02
	pc.radial_segments = 12
	plaza.mesh = pc
	plaza.material_override = gravel
	plaza.position.y = 0.012
	plaza.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_house.add_child(plaza)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = 0.65
	cs.height = 1.4
	shape.shape = cs
	shape.position.y = 0.7
	body.add_child(shape)
	_house.add_child(body)


# --- Ausstattung der Wabe je Stufe (34. Chat) -------------------------------------------------------------
## Was rund um das Haupthaus dazukommt: je Stufe 2 Stücke mehr (Stufe 2: 2, Stufe 3: 4), dazu ab Stufe 3 ein
## niedriger Zaun am Wabenrand (offen zur Vorderseite) und eine Laterne. Die Stücke stehen auf festen Plätzen
## Richtung der Wabenecken; Plätze vor dem Haus, in der Mauer, außerhalb des Lagers oder im Haupthaus bleiben frei.
const DECO := {
	"woodcutter": ["logs", "stump", "logs", "shed"], "gatherer": ["baskets", "mushbed", "mushbed", "shed"],
	"storehouse": ["crates", "barrels", "sacks", "crates"], "kitchen": ["barrels", "woodpile", "sacks", "bench"],
	"sawmill": ["boards", "logs", "boards", "shed"],
	"charcoal": ["woodpile", "coal", "logs", "shed"], "mine": ["ore", "cart", "ore", "boards"],
	"quarry": ["stones", "stones", "cart", "boards"], "smelter": ["ore", "coal", "stones", "shed"],
	"workshop": ["boards", "crates", "barrels", "rack"], "bakery": ["sacks", "woodpile", "sacks", "bench"],
	"brewery": ["barrels", "sacks", "barrels", "bench"], "tannery": ["rack", "barrels", "rack", "hides"],
	"cattle": ["hay", "trough", "hay", "shed"], "pigsty": ["trough", "mud", "hay", "shed"],
	"henhouse": ["hay", "coop", "trough", "coop"], "sheepfold": ["hay", "trough", "hay", "shed"],
	"orchard": ["tree", "tree", "baskets", "tree"],
	"herbgarden": ["bed", "bed", "bed", "baskets"], "ashcatcher": ["barrels", "rack", "barrels", "shed"], "cemetery": ["tree", "bench", "tree", "bed"],
	"church": ["tree", "bench", "bed", "tree"], "festground": ["bench", "barrels", "bench", "tree"],
	"guardhouse": ["target", "rack", "crates", "target"], "school": ["target", "rack", "target", "crates"], "infirmary": ["bed", "bench", "rack", "barrels"],
	"farm": [], "house": [], "altar": [],
}
const DECO_ANGLES := [0.0, 60.0, 120.0, 180.0, 240.0, 300.0]


## Freie Plätze für die Ausstattung (Winkel in Grad), vom Hauseingang aus gesehen erst die Seiten, dann hinten.
func _deco_slots() -> Array:
	var c := global_position
	var fr := work_spot_front() - global_position
	var front := rad_to_deg(atan2(fr.z, fr.x))
	var hs := footprint() / 2.0 + Vector2(0.9, 0.9)
	var out := []
	for a in DECO_ANGLES:
		var p := Hex.spot(c, a, Config.deco_ring)
		var o := p - global_position
		if absf(angle_difference(deg_to_rad(a), deg_to_rad(front))) < deg_to_rad(40.0):
			continue                   # vor dem Haus bleibt frei (Arbeitsplatz, Eingang)
		if absf(o.x) < hs.x and absf(o.z) < hs.y:
			continue                   # im Haupthaus (Kirche)
		if not Hex.on_side(c, p, 1.0) or not get_parent().is_free_ground(p, 0.8):
			continue
		out.append(a)
	out.sort_custom(func(x, y): return absf(angle_difference(deg_to_rad(x), deg_to_rad(front))) > absf(angle_difference(deg_to_rad(y), deg_to_rad(front))))
	return out


func _build_deco() -> void:
	if level < 2 or not DECO.has(kind) or LOOK_3D.has(kind) or not get_parent().has_method("is_free_ground"):
		return
	var list: Array = DECO[kind]
	var n := mini(2 * (level - 1), list.size())
	var slots := _deco_slots()
	var c := global_position
	for i in mini(n, slots.size()):
		var p: Vector3 = Hex.spot(c, slots[i], Config.deco_ring) - global_position
		_prop(list[i], p, deg_to_rad(slots[i]))
	if level >= 3 and kind != "farm" and kind != "house":
		_fence(c)
		var post := StandardMaterial3D.new()
		post.albedo_color = Color(0.3, 0.22, 0.15)
		var glow := StandardMaterial3D.new()
		glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		glow.albedo_color = Color(1.0, 0.72, 0.35)
		var lp := (work_spot_front() - global_position).normalized() * 2.2
		lp += Vector3(-lp.z, 0, lp.x).normalized() * 1.6
		_add_box(Vector3(0.1, 1.8, 0.1), lp + Vector3(0, 0.9, 0), post)
		_add_box(Vector3(0.24, 0.3, 0.24), lp + Vector3(0, 1.85, 0), glow)


## Niedriger Zaun innen am Wabenrand (Stufe 3) – nicht zur Vorderseite, nicht an der Mauer.
func _fence(c: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.31, 0.2)
	var fr := work_spot_front() - global_position
	var front := atan2(fr.z, fr.x)
	var inset := Config.yard_reach - 0.1
	for i in 6:
		var a := deg_to_rad(30.0 + 60.0 * i)
		if absf(angle_difference(a, front)) < deg_to_rad(35.0):
			continue
		var d := Vector3(cos(a), 0, sin(a))
		var t := Vector3(-d.z, 0, d.x)
		var half := inset * tan(PI / 6.0) * 0.8
		var mid := c + d * inset
		var p0 := mid - t * half
		var p1 := mid + t * half
		if not Hex.on_side(c, p0, 0.5) or not Hex.on_side(c, p1, 0.5):
			continue
		if not get_parent().is_free_ground(mid, 0.5):
			continue
		var m := mid - global_position
		var rail := _add_box(Vector3(half * 2.0, 0.08, 0.06), m + Vector3(0, 0.45, 0), wood)
		rail.rotation.y = -a + PI / 2.0
		var rail2 := _add_box(Vector3(half * 2.0, 0.08, 0.06), m + Vector3(0, 0.22, 0), wood)
		rail2.rotation.y = rail.rotation.y
		for k in 4:
			_add_box(Vector3(0.09, 0.6, 0.09), (p0 - global_position).lerp(p1 - global_position, k / 3.0) + Vector3(0, 0.3, 0), wood)


## Ein Stück Ausstattung an der Stelle p (relativ), zur Wabenmitte gedreht (a = Richtung von der Mitte, Bogenmaß).
func _prop(kind_p: String, p: Vector3, a: float) -> void:
	var rot := -a + PI / 2.0
	var mats := _prop_mats()
	var parts := []                  # [Größe, Lage (gedreht), Material]
	match kind_p:
		"logs", "woodpile":
			for i in 3:
				parts.append([Vector3(1.4, 0.24, 0.24), Vector3(0, 0.12 + i * 0.22, (i % 2) * 0.1), mats["log"]])
			if kind_p == "woodpile":
				parts.append([Vector3(1.4, 0.24, 0.24), Vector3(0, 0.12, 0.3), mats["log"]])
		"stump":
			parts.append([Vector3(0.5, 0.45, 0.5), Vector3(0, 0.22, 0), mats["log"]])
			parts.append([Vector3(0.08, 0.6, 0.08), Vector3(0.1, 0.6, 0), mats["dark"]])
			parts.append([Vector3(0.35, 0.18, 0.06), Vector3(0.1, 0.85, 0), mats["iron"]])
		"boards":
			for i in 5:
				parts.append([Vector3(1.5, 0.06, 0.45), Vector3(0, 0.04 + i * 0.07, 0), mats["plank"]])
		"stones", "ore":
			var m: Material = mats["stone"] if kind_p == "stones" else mats["ore"]
			parts.append([Vector3(0.6, 0.45, 0.55), Vector3(-0.35, 0.22, 0), m])
			parts.append([Vector3(0.55, 0.4, 0.5), Vector3(0.35, 0.2, 0.05), m])
			parts.append([Vector3(0.5, 0.35, 0.45), Vector3(0, 0.62, 0), m])
		"coal":
			parts.append([Vector3(1.0, 0.35, 0.8), Vector3(0, 0.17, 0), mats["coal"]])
			parts.append([Vector3(0.6, 0.25, 0.5), Vector3(0, 0.45, 0), mats["coal"]])
		"crates":
			parts.append([Vector3(0.7, 0.6, 0.7), Vector3(-0.4, 0.3, 0), mats["plank"]])
			parts.append([Vector3(0.6, 0.5, 0.6), Vector3(0.4, 0.25, 0.1), mats["plank"]])
			parts.append([Vector3(0.55, 0.45, 0.55), Vector3(-0.35, 0.83, 0), mats["plank"]])
		"barrels":
			for i in 3:
				parts.append([Vector3(0.5, 0.7, 0.5), Vector3(-0.6 + i * 0.6, 0.35, (i % 2) * 0.25), mats["barrel"]])
		"sacks", "baskets":
			var m2: Material = mats["sack"] if kind_p == "sacks" else mats["basket"]
			for i in 3:
				parts.append([Vector3(0.45, 0.5, 0.4), Vector3(-0.5 + i * 0.5, 0.25, (i % 2) * 0.2), m2])
		"shed":
			for sx in [-1, 1]:
				for sz in [-1, 1]:
					parts.append([Vector3(0.1, 1.5, 0.1), Vector3(sx * 0.7, 0.75, sz * 0.55), mats["log"]])
			parts.append([Vector3(1.7, 0.12, 1.4), Vector3(0, 1.55, 0), mats["roof"]])
			parts.append([Vector3(1.2, 0.5, 0.8), Vector3(0, 0.25, 0), mats["log"]])
		"tree":
			parts.append([Vector3(0.2, 1.4, 0.2), Vector3(0, 0.7, 0), mats["log"]])
			parts.append([Vector3(1.1, 0.9, 1.1), Vector3(0, 1.7, 0), mats["leaf"]])
			parts.append([Vector3(0.7, 0.6, 0.7), Vector3(0, 2.3, 0), mats["leaf"]])
		"bed", "mushbed":
			parts.append([Vector3(1.5, 0.12, 0.9), Vector3(0, 0.06, 0), mats["soil"]])
			for i in 3:
				parts.append([Vector3(0.3, 0.3, 0.3), Vector3(-0.5 + i * 0.5, 0.25, 0), mats["glow" if kind_p == "mushbed" else "herb"]])
		"bench":
			parts.append([Vector3(1.4, 0.08, 0.6), Vector3(0, 0.7, 0), mats["plank"]])
			parts.append([Vector3(0.1, 0.7, 0.1), Vector3(0, 0.35, 0), mats["log"]])
			for s in [-1, 1]:
				parts.append([Vector3(1.4, 0.07, 0.25), Vector3(0, 0.4, s * 0.55), mats["plank"]])
		"cart":
			parts.append([Vector3(1.4, 0.4, 0.8), Vector3(0, 0.55, 0), mats["plank"]])
			for s in [-1, 1]:
				parts.append([Vector3(0.5, 0.5, 0.08), Vector3(0, 0.3, s * 0.45), mats["dark"]])
			parts.append([Vector3(0.8, 0.06, 0.06), Vector3(1.0, 0.5, 0), mats["log"]])
		"hay":
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(-0.3, 0.25, 0), mats["hay"]])
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(0.4, 0.25, 0.1), mats["hay"]])
			parts.append([Vector3(0.9, 0.5, 0.6), Vector3(0, 0.75, 0.05), mats["hay"]])
		"trough":
			parts.append([Vector3(1.4, 0.35, 0.5), Vector3(0, 0.18, 0), mats["log"]])
			parts.append([Vector3(1.2, 0.03, 0.35), Vector3(0, 0.34, 0), mats["water"]])
		"mud":
			parts.append([Vector3(1.6, 0.03, 1.1), Vector3(0, 0.015, 0), mats["mud"]])
		"coop":
			parts.append([Vector3(0.8, 0.6, 0.6), Vector3(0, 0.45, 0), mats["log"]])
			parts.append([Vector3(1.0, 0.1, 0.8), Vector3(0, 0.8, 0), mats["roof"]])
			parts.append([Vector3(0.08, 0.3, 0.08), Vector3(0, 0.15, 0), mats["dark"]])
		"rack", "hides":
			for s in [-1, 1]:
				parts.append([Vector3(0.08, 1.3, 0.08), Vector3(s * 0.65, 0.65, 0), mats["log"]])
			parts.append([Vector3(1.4, 0.07, 0.07), Vector3(0, 1.25, 0), mats["log"]])
			parts.append([Vector3(0.5, 0.7, 0.04), Vector3(-0.3, 0.85, 0), mats["hide"]])
			parts.append([Vector3(0.45, 0.6, 0.04), Vector3(0.32, 0.9, 0), mats["hide" if kind_p == "hides" else "plank"]])
		"target":
			parts.append([Vector3(0.75, 0.75, 0.1), Vector3(0, 0.85, 0), mats["sack"]])
			parts.append([Vector3(0.35, 0.35, 0.12), Vector3(0, 0.85, 0), mats["red"]])
			parts.append([Vector3(0.08, 0.6, 0.08), Vector3(0, 0.3, 0.1), mats["log"]])
		"reeds":
			for i in 5:
				parts.append([Vector3(0.06, 0.9 + (i % 3) * 0.2, 0.06), Vector3(-0.4 + i * 0.2, 0.5, (i % 2) * 0.2), mats["herb"]])
		"boat":
			parts.append([Vector3(1.4, 0.25, 0.55), Vector3(0, 0.13, 0), mats["plank"]])
			parts.append([Vector3(1.0, 0.05, 0.4), Vector3(0, 0.27, 0), mats["dark"]])
	var basis := Basis(Vector3.UP, rot)
	for pt in parts:
		var m3 := _add_box(pt[0], p + basis * pt[1], pt[2])
		m3.rotation.y = rot


static var _pmats := {}


## Gemeinsame Materialien der Ausstattung (einmal für alle Gebäude).
static func _prop_mats() -> Dictionary:
	if not _pmats.is_empty():
		return _pmats
	var out := _pmats
	var cols := {"log": Color(0.45, 0.3, 0.18), "dark": Color(0.22, 0.17, 0.12), "iron": Color(0.3, 0.3, 0.32),
			"plank": Color(0.66, 0.5, 0.3), "stone": Color(0.52, 0.5, 0.47), "ore": Color(0.5, 0.32, 0.24),
			"coal": Color(0.1, 0.1, 0.1), "barrel": Color(0.5, 0.32, 0.17), "sack": Color(0.75, 0.7, 0.56),
			"basket": Color(0.6, 0.46, 0.25), "roof": Color(0.2, 0.15, 0.12), "leaf": Color(0.22, 0.4, 0.2),
			"soil": Color(0.3, 0.22, 0.14), "herb": Color(0.35, 0.6, 0.3), "glow": Color(0.5, 0.9, 0.8),
			"hay": Color(0.78, 0.66, 0.32), "water": Color(0.15, 0.3, 0.4), "mud": Color(0.28, 0.2, 0.13),
			"hide": Color(0.6, 0.42, 0.28), "red": Color(0.7, 0.2, 0.15)}
	for k in cols:
		var m := StandardMaterial3D.new()
		m.albedo_color = cols[k]
		if k == "glow":
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		out[k] = m
	return out


func _add_box(size: Vector3, pos: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	_house.add_child(m)
	return m


var _hammer_ms := 0

## Totengräber (21. Chat): hebt für jeden Verstorbenen ein Grab aus; danach Trauerfeier (fortress.bury_next).
var burial_t := 0.0


func _burial_work(w: float) -> void:
	var fort := get_parent()
	if fort.burials.is_empty():
		burial_t = 0.0
		return
	burial_t += w
	if burial_t >= Config.burial_seconds:
		burial_t = 0.0
		fort.bury_next(self)
		Sfx.play_at("dig", global_position, -4.0)


## Text unter dem Namen: wen der Totengräber gerade bestattet.
func burial_text() -> String:
	var fort := get_parent()
	if kind != "cemetery" or workers.is_empty() or fort.burials.is_empty():
		return ""
	return "burying %s (%d %%)" % [fort.burials[0], int(100.0 * burial_t / maxf(Config.burial_seconds, 1.0))]


## Kleiner Wachturm: Standplatz auf der Plattform (für den Helden, 21. Chat).
func top_position() -> Vector3:
	return global_position + Vector3(-0.2, 3.0, -0.2)


## Kann der Held hinauf? (kleiner Wachturm draußen seit dem 21. Chat)
func climbable() -> bool:
	return built and kind == "outpost"


## Kleiner Wachturm: so viel weiter reicht der Held, wenn er oben steht.
func climb_range_bonus() -> float:
	return Config.outpost_climb_range


## Stelle, an der Bewohner arbeiten und der Hüter verbessern kann (vor dem Gebäude, Richtung Feuer).
## Farm: die Bauern arbeiten auf einem Feld (ein reifes, sonst ein leeres Rasterfeld).
func work_spot() -> Vector3:
	if is_field() and built and cell_count() > 0:
		return global_position + _cell_local(_next_work_cell())
	return work_spot_front()


## 56. Chat (Max: „Rollen statt mehr vom Gleichen“): Platz 1–2 machen die Hauptarbeit, ab Platz 3 Helfer mit eigener
## Wirkung (die Reihenfolge der Einteilung zählt). [Hauptarbeit, Helfer Platz 3, Helfer Platz 4];
## Helfer = [Name, Wirkung, Wert, Animation, Werkzeug, Text]. Wirkungen (helper()):
## speed = Arbeit +Wert · yield = +Wert Ware je hergestellter · save = Holz-Zutat −Wert · regrow = Bäume/Pilze wachsen
## Wert× schneller (pflanzt auch schon vor der Försterei) · grow = Felder wachsen +Wert schneller · mill = Mühle Wert×
## schneller · mood = Stimmung beim Essen +Wert · learn = arbeitet halb mit, lernt Wert× schneller ·
## slaughter = +1 Fleisch und Haut je geschlachtetem Tier.
const ROLES := {
	"woodcutter": ["Woodcutter", ["Planter", "regrow", 2.0, "Farm_PlantSeed", "", "replants, trees grow twice as fast"],
			["Splitter", "yield", 0.25, "TreeChopping", "axt", "+25 % wood"]],
	"gatherer": ["Gatherer", ["Mushroom Keeper", "regrow", 2.0, "Farm_Watering", "", "Mushrooms regrow twice as fast"],
			["Sorter", "yield", 0.25, "PickUp_Table", "", "+25 % mushrooms"]],
	"farm": ["Farmer", ["Farmhand", "grow", 0.25, "Push", "", "plows, grain grows 25 % faster"],
			["Thresher", "yield", 0.34, "PickUp_Table", "", "+1 grain per grid field"]],
	"kitchen": ["Cook", ["Kitchen Hand", "speed", 0.3, "Chest_Open", "", "cooks 30 % faster"],
			["Innkeeper", "mood", 3.0, "Interact", "", "+3 mood when eating"]],
	"bakery": ["Baker", ["Miller", "mill", 2.0, "Push", "", "Mill grinds twice as fast"],
			["Stoker", "save", 0.34, "Fixing_Kneeling", "", "a third less wood"]],
	"brewery": ["Brewer", ["Maltster", "yield", 0.5, "PickUp_Table", "", "+1 ale per brew"]],
	"sawmill": ["Sawyer", ["Cutter", "yield", 0.17, "Fixing_Kneeling", "hammer", "+1 plank per 3 wood"]],
	"charcoal": ["Charcoal Burner", ["Kiln Keeper", "save", 0.25, "Interact", "", "a quarter less wood"]],
	"mine": ["Hewer", ["Hauler", "speed", 0.3, "Push", "", "+30 % ore"]],
	"smelter": ["Smelter", ["Bellows Hand", "speed", 0.4, "Push", "", "smelts 40 % faster"]],
	"workshop": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"smithy": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"quarry": ["Quarryman", ["Stonemason", "yield", 0.25, "Fixing_Kneeling", "hammer", "every 4th stone doubled"]],
	"tannery": ["Tanner", ["Helper", "yield", 0.125, "Chest_Open", "", "+1 leather per 4 hides"]],
	"orchard": ["Picker", ["Arborist", "yield", 0.5, "Farm_Watering", "", "+1 fruit per harvest"]],
	"herbgarden": ["Gardener", ["Dryer", "yield", 0.5, "PickUp_Table", "", "+1 herb per harvest"]],
	"ashcatcher": ["Ash Gatherer", ["Sifter", "yield", 0.5, "PickUp_Table", "", "+1 ash every second emptying"]],
	"fisherhut": ["Fisher", ["Net Mender", "speed", 0.25, "Fixing_Kneeling", "", "+25 % fish"]],
	"cattle": ["Herder", ["Milker", "speed", 0.3, "Farm_Harvest", "", "+30 % milk"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],
	"pigsty": ["Herder", ["Feeder", "speed", 0.3, "Farm_Harvest", "", "ready for slaughter 30 % sooner"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],
	"henhouse": ["Hen Keeper", ["Egg Collector", "speed", 0.3, "Farm_Harvest", "", "+30 % eggs"]],
	"sheepfold": ["Shepherd", ["Shearer", "speed", 0.3, "Farm_Harvest", "", "+30 % cloth"],
			["Butcher", "slaughter", 1.0, "Fixing_Kneeling", "", "+1 meat and hide per animal"]],
}
var _roles_on: Array = []          # Wirkungen der Helfer, die gerade arbeiten (aus _advance, jede Sekunde)
var _extra := 0.0                  # angefangene Zusatz-Ware (yield)


## Platz-Nr. eines Bewohners (0, 1 = Hauptarbeit, ab 2 Helfer; Ställe ab 1).
func role_index(w: Node3D) -> int:
	return workers.find(w)


## Plätze mit Hauptarbeit (Ställe: nur der Hirte).
func _mains() -> int:
	return 1 if is_stall() else 2


## Helfer-Rolle zu Platz i ([] = Hauptarbeit).
func _role(i: int) -> Array:
	var r: Array = ROLES.get(kind, [])
	var k := i - _mains() + 1
	return r[k] if k >= 1 and k < r.size() else []


func role_name(w: Node3D) -> String:
	if not ROLES.has(kind):
		return ""
	var r := _role(role_index(w))
	return r[0] if not r.is_empty() else ROLES[kind][0]


## Wert der Helfer-Wirkung, wenn der Helfer gerade arbeitet, sonst 0.
func helper(effect: String) -> float:
	for r in _roles_on:
		if r[1] == effect:
			return r[2]
	return 0.0


## Die Plätze als Text, z. B. „Holzfäller ×2 · Pflanzer · Spalter“ (Bewohner-Menü).
func roles_text(l := -1) -> String:
	if not ROLES.has(kind):
		return ""
	var n := capacity(l)
	var parts := ["%s ×%d" % [ROLES[kind][0], mini(n, _mains())] if mini(n, _mains()) > 1 else ROLES[kind][0]]
	for i in range(_mains(), n):
		var r := _role(i)
		if not r.is_empty():
			parts.append(r[0])
	return " · ".join(parts)


## Neue Helfer-Rolle durch Stufe l (Verbessern-Knopf), sonst "".
func role_unlock_text(l: int) -> String:
	var out := []
	for i in range(capacity(l - 1), capacity(l)):
		var r := _role(i)
		if not r.is_empty():
			out.append("%s: %s" % [r[0], r[5]])
	return ("\nNew: " + ", ".join(out)) if not out.is_empty() else ""


## Arbeits-Animation am Gebäude [Animation, Werkzeug] – Helfer haben ihre eigene.
func work_anim(w: Node3D) -> Array:
	var r := _role(role_index(w))
	return [r[3], r[4]] if not r.is_empty() else WORK_ANIM[kind]


## Zusatz-Ware der Helfer („yield“): von n hergestellten Stück so viele mehr.
func _bonus(n: float) -> int:
	var y := helper("yield")
	if y <= 0.0 or n <= 0.0:
		return 0
	_extra += n * y
	var k := floori(_extra)
	_extra -= k
	return k


## 50. Chat (Max: man soll die Arbeiter am Gebäude arbeiten sehen): Arbeits-Animation (figur.gd WORK) und Werkzeug je Art.
const WORK_ANIM := {"woodcutter": ["TreeChopping", "axt"], "mine": ["TreeChopping", "hacke"],
		"quarry": ["TreeChopping", "hacke"], "smithy": ["TreeChopping", "hammer"],
		"workshop": ["Fixing_Kneeling", "hammer"], "sawmill": ["Fixing_Kneeling", "hammer"],
		"tannery": ["Fixing_Kneeling", ""], "smelter": ["Push", ""],
		"kitchen": ["PickUp_Table", ""], "bakery": ["PickUp_Table", ""], "charcoal": ["PickUp_Table", ""],
		"brewery": ["Chest_Open", ""], "storehouse": ["Chest_Open", ""], "infirmary": ["Interact", ""],
		"church": ["Interact", ""], "gatherer": ["Farm_Harvest", ""], "orchard": ["Farm_Harvest", ""],
		"farm": ["Farm_Harvest", ""], "herbgarden": ["Farm_Watering", ""], "ashcatcher": ["Chest_Open", ""],
		"henhouse": ["Farm_PlantSeed", ""], "cattle": ["Farm_Watering", ""], "pigsty": ["Farm_Watering", ""],
		"sheepfold": ["Farm_Watering", ""], "guardhouse": ["Idle_Torch", "fackel"]}


## Arbeitsplatz Nr. i draußen vor der Seite, die zur Kamera zeigt (Modell-Vorderseite +z, gespiegelt +x), damit
## man den Arbeiter sieht statt ihn hinter dem Gebäude zu verlieren. [Stelle, Blickwinkel, weg vom Haus]; Farm: am Beet.
## Der Erste steht am Arbeitsplatz, der im Bild markiert ist (leuchtstellen.gd WORK), falls es einen gibt.
func work_place(i: int) -> Array:
	if is_field() and built and cell_count() > 0:
		return [work_spot(), 0.0]
	if i == 0 and is_instance_valid(look) and look.has_meta("work"):   # 52. Chat: der gemalte Arbeitsplatz
		var pr: Array = look.get_meta("work")
		var p: Vector3 = pr[0].global_position
		var d: Vector3 = pr[1].global_position - p
		var out := Vector3(p.x - global_position.x, 0, p.z - global_position.z).normalized()
		return [Vector3(p.x, 0, p.z), atan2(d.x, d.z), out]
	var c := global_position
	var lo := Vector2(c.x - footprint().x / 2.0, c.z - footprint().y / 2.0)
	var hi := Vector2(c.x + footprint().x / 2.0, c.z + footprint().y / 2.0)
	var flip := false
	if is_instance_valid(look):
		var bb: AABB = look.global_transform * (look.get_child(0) as MeshInstance3D).get_aabb()
		lo = Vector2(bb.position.x, bb.position.z)
		hi = Vector2(bb.end.x, bb.end.z)
		flip = absf(look.global_basis.x.z) > 0.5
	var side: float = [0.0, -1.5, 1.5, -3.0, 3.0][i % 5]
	var f := get_parent()
	for front_x in ([flip, not flip]):   # erst vor der Tür, sonst an der anderen Kameraseite
		var p := Vector3(c.x + side, 0, hi.y + 0.6) if not front_x else Vector3(hi.x + 0.6, 0, c.z + side)
		p.x = clampf(p.x, lo.x + 0.5, hi.x + 0.6)
		p.z = clampf(p.z, lo.y + 0.5, hi.y + 0.6)
		if f == null or not f.has_method("is_free_ground") or _free_for_work(f, p):
			return [p, deg_to_rad(135.0) if not front_x else deg_to_rad(-45.0),   # seitlich zur Kamera, halb zum Haus
					Vector3.RIGHT if front_x else Vector3.BACK]                      # [2] = Richtung vom Haus weg
	return [work_spot_front(), 0.0, Vector3.BACK]


var seats: Array = []              # 52. Chat: Wirtshaus – Sitzplätze an den gemalten Tischen [Stelle, Blickwinkel]
var _seated := {}                  # Platz-Nr. → Bewohner


## Wirtshaus: Plätze auf den gemalten Bänken (leuchtstellen.gd SEATS) – Gäste setzen sich zum Essen und Trinken.
func _build_seats() -> void:
	seats.clear()
	_seated.clear()
	if not is_inn() or not is_instance_valid(look):
		return
	for pr in look.get_meta("seats", []):
		var d: Vector3 = pr[1].global_position - pr[0].global_position
		seats.append([Vector3(pr[0].global_position.x, 0, pr[0].global_position.z), atan2(d.x, d.z)])


## Freien Platz am Tisch nehmen (Nr., −1 = alles voll).
func take_seat(r: Node3D) -> int:
	for i in seats.size():
		var o: Variant = _seated.get(i)
		if o == null or not is_instance_valid(o) or o == r or o.get("_seat_b") != self:
			_seated[i] = r
			return i
	return -1


func free_seat(r: Node3D) -> void:
	for i in _seated.keys():
		if _seated[i] == r:
			_seated.erase(i)


## 52. Chat (Max: Arbeitende besser ins Gebäude einbinden): Arbeitet er drinnen (unsichtbar)? Nur der Erste arbeitet
## draußen vor dem Haus, die anderen gehen durch die Tür hinein; Felder, Gärten und Ställe alle draußen.
func inside_work(r: Node3D) -> bool:
	return WORK_ANIM.has(kind) and kind != "guardhouse" and not String(WORK_ANIM[kind][0]).begins_with("Farm_") \
			and workers.find(r) >= 1 and _role(workers.find(r)).is_empty()   # 56. Chat: Helfer arbeiten sichtbar draußen


func _free_for_work(f: Node3D, p: Vector3) -> bool:
	if not f.is_free_ground(p, 0.5):
		return false
	var lp := p - f.global_position
	var mine := rect()
	for a in f.blocked_areas():
		if a != mine and lp.x > a[0] - 0.4 and lp.x < a[2] + 0.4 and lp.z > a[1] - 0.4 and lp.z < a[3] + 0.4:
			return false
	return true


## Vor dem Gebäude, Richtung Feuer.
func work_spot_front() -> Vector3:
	var to_center := -global_position
	to_center.y = 0
	var d := to_center.normalized()
	var hs := footprint()
	var extent := absf(d.x) * hs.x / 2.0 + absf(d.z) * hs.y / 2.0   # so weit reicht das Haus in diese Richtung
	return global_position + d * maxf(2.4, extent + 0.7)


func set_workers(list: Array[Node3D]) -> void:
	workers = list
	_update_label()


## Läuft pro Sekunde in der Festung (auch beim "Zeitsprung" nach dem Tod).
## Jeder Bewohner hier arbeitet für sich. Gibt zurück, was produziert wurde: {"wood": n, "food": n}
func advance(dt: float) -> Dictionary:
	var out := _advance(dt)
	if out.get("made", 0) > 0 or out.get("bows", 0) > 0:
		for w in workers:   # 24. Chat: etwas hergestellt – wer mitgearbeitet hat, ist ein klein wenig stolz
			if is_instance_valid(w) and not w.on_break and not w.is_carrying() and w.on_shift():
				w.accomplish(Config.pride_work, true)
	return out


func _advance(dt: float) -> Dictionary:
	var out := {"made": 0, "bows": 0}
	if not built or workers.is_empty():
		_roles_on = []
		return out
	var work := 0.0                # Arbeitskraft: jeder Bewohner nach Stimmung, Fleiß und Übung
	var cat := skill_cat()
	_roles_on = []
	var mains := 0
	for i in workers.size():
		var w: Node3D = workers[i]
		if is_outwork(kind) and not (is_instance_valid(w) and w.is_on_watch()):
			continue   # 22. Chat: draußen zählt nur, wer wirklich draußen am Bach steht
		if is_instance_valid(w) and not w.is_carrying() and not w.on_break and w.on_shift():   # wer trägt, Pause oder frei hat, arbeitet nicht
			# 56. Chat: die ersten (Platz 1–2) machen die Hauptarbeit, die übrigen ihre Helfer-Rolle (wirkt über helper()).
			# Fehlt einer der Ersten (Pause, Nachtschicht …), rückt der Nächste in die Hauptarbeit nach.
			var r := _role(i) if mains >= _mains() else []
			if r.is_empty():
				mains += 1
				work += w.efficiency() * w.skill_factor(cat)
			else:
				_roles_on.append(r)
				if r[1] == "learn":
					work += 0.5 * w.efficiency() * w.skill_factor(cat)
			w.train(cat, dt * Config.work_share * (helper("learn") if r.size() > 0 and r[1] == "learn" else 1.0))
	work *= 1.0 + helper("speed")
	match kind:
		"cemetery":
			_burial_work(dt * work)
		"farm":
			out["made"] = _field_work(dt * work)
		"fisherhut":
			out["made"] = _produce("fisch", dt * work, Config.fisherhut_seconds)
			if out["made"] > 0:
				Sfx.play_at("splash", global_position + Vector3(1.5, 0, 0), 0.0, 0.12)
		"cattle", "pigsty", "henhouse", "sheepfold":   # 32. Chat: Schafstall fehlte hier seit dem 28. Chat (kein Stoff)
			_stall_work(dt * work)
		"bakery", "brewery", "sawmill", "charcoal", "mine", "smelter", "smithy", "quarry", "tannery", "orchard", "herbgarden", "ashcatcher":
			if has_mill():
				_mill_step(dt)
			out["made"] = _craft(dt * work)
		"kitchen":
			# Brei kochen: 1 Getreide (vom Träger gebracht) -> 1 Brei in den Abhol-Puffer
			_timer += dt * work
			while _timer >= Config.kitchen_seconds:
				if input.get("getreide", 0.0) < 1.0 or output.get("brei", 0.0) >= output_cap():
					_timer = Config.kitchen_seconds
					break
				_timer -= Config.kitchen_seconds
				input["getreide"] -= 1.0
				output["brei"] = output.get("brei", 0.0) + 1.0
				out["made"] += 1
				_update_label()
		"workshop":
			# Bögen bauen: braucht Holz (vom Träger gebracht); hört auf, wenn jeder Bewohner einen Bogen haben könnte
			# Pfeile (neunter Chat): 1 Holz -> 10 Pfeile direkt ins Lager. Sind sie knapp, gehen sie vor den Bögen.
			var fort := get_parent()
			# 23. Chat: Schmiede (ab Stufe 2) – liegen die Zutaten für einen Auftrag bereit, wird geschmiedet
			# (außer die Pfeile sind sehr knapp und es ginge nur um Werkzeug).
			var fj := forge_job(fort)
			if not fj.is_empty() and _forge_ready(fj) and not (fj["out"] == "werkzeug" \
					and fort.amount("pfeile") < target_of("pfeile", fort) * 0.3 and input.get("holz", 0.0) >= 1.0):
				out["made"] = _craft(dt * work, fj)
				return out
			_timer += dt * work
			while true:
				var arrows: float = fort.amount("pfeile") + out.get("arrows", 0)
				var bow_need: bool = fort.bows_total() + out["bows"] < fort.residents.size()
				var arrow_need: bool = arrows < target_of("pfeile", fort)
				var bow: bool = bow_need and not (arrow_need and arrows < target_of("pfeile", fort) * 0.3)
				var secs: float = Config.bow_craft_seconds if bow else Config.arrow_craft_seconds
				var cost: int = Config.bow_wood_cost if bow else 1
				if (not bow and not arrow_need) or input.get("holz", 0.0) < cost:
					_timer = minf(_timer, secs)   # wartet auf Holz bzw. Bedarf
					break
				if _timer < secs:
					break
				_timer -= secs
				input["holz"] -= cost
				if bow:
					out["bows"] += 1
				else:
					out["arrows"] = out.get("arrows", 0) + Config.arrows_per_wood
				out["made"] += 1
	return out


## Werkstatt (Etappe 8): nach Rezept herstellen – Zutaten aus dem Vorrat am Gebäude, Ware in den Abhol-Puffer.
func _craft(amount: float, rr := {}) -> int:
	var r: Dictionary = rr if not rr.is_empty() else my_recipe()
	var secs: float = maxf(r["secs"] / (1.3 if kind == "quarry" and get_parent().has_tech("stonecraft") else 1.0), 1.0)
	var o: String = r["out"]
	var made := 0
	_timer += amount
	while _timer >= secs:
		var ok: bool = output.get(o, 0.0) + r["n"] <= output_cap()
		var use: Array = []
		for g in r["in"]:
			if input.get(g, 0.0) >= r["in"][g]:
				use.append(g)
		if r.get("any", false):
			use = use.slice(0, 1)             # eine der Zutaten reicht
			ok = ok and not use.is_empty()
		elif use.size() < r["in"].size():
			ok = false
		if not ok:
			_timer = secs   # wartet auf Zutaten bzw. bis abgeholt ist
			break
		_timer -= secs
		for g in use:
			input[g] -= r["in"][g] * (1.0 - helper("save") if g == "holz" else 1.0)   # 56. Chat: Heizer, Meilerwächter
		output[o] = output.get(o, 0.0) + r["n"] + _bonus(r["n"])
		made += r["n"]
		if has_forge():
			Sfx.play_at("anvil", global_position, 0.0, 0.1)   # 25. Chat: ein Stück ist fertig geschmiedet
		if o == "ruestung":
			get_parent().gear_crafted("smithy" if has_forge() else kind)   # Ausrüstung: dieses Teil ist fertig
			break
		if GearData.WATCH.has(o):
			get_parent().watch_crafted(o)     # Patrouillen-Ausrüstung: Bestellung erledigt
			break
	if made > 0:
		_update_label()
		if o == "fisch":
			Sfx.play_at("splash", global_position, 0.0, 0.12)   # 22. Chat: Fischer fängt einen Fisch
	return made


## Mühle (29. Chat): mahlt das gebrachte Getreide am Gebäude zu Mehl – läuft von selbst (Wind), solange die
## Bäckerei arbeitet. Höchstens Mehl für 3 Backgänge auf Vorrat.
var _mill_t := 0.0


func _mill_step(dt: float) -> void:
	if input.get("getreide", 0.0) < 1.0 or input.get("mehl", 0.0) >= Config.mill_bake_flour * 3.0:
		_mill_t = 0.0
		return
	_mill_t += dt * maxf(helper("mill"), 1.0)   # 56. Chat: Müller
	while _mill_t >= Config.mill_seconds and input.get("getreide", 0.0) >= 1.0:
		_mill_t -= Config.mill_seconds
		input["getreide"] -= 1.0
		input["mehl"] = input.get("mehl", 0.0) + 1.0
		_update_label()


## Herstellen in den Ausgabe-Puffer. Ist er voll, wartet das Gebäude.
func _produce(good: String, amount: float, secs: float) -> int:
	var made := 0
	_timer += amount
	while _timer >= secs:
		if output.get(good, 0.0) >= output_cap():
			_timer = secs
			break
		_timer -= secs
		output[good] = output.get(good, 0.0) + 1.0
		made += 1
	if made > 0:
		_update_label()
	return made


## So viel darf am Gebäude liegen, bevor es wartet. Farm: die Ernte eines ganzen Felds (mindestens).
func output_cap() -> float:
	if is_field():
		return maxf(OUTPUT_MAX, float(PLOT_CELLS * Config.field_yield))
	return OUTPUT_MAX


## Wie viel kann noch abgeholt werden (ohne das schon Reservierte)?
func output_free(good: String) -> float:
	return output.get(good, 0.0) - reserved.get(good, 0.0)


## Was verarbeitet das Gebäude (Träger bringen es vom Lagerplatz)? "" = nichts.
func input_good() -> String:
	return {"workshop": "holz", "kitchen": "getreide"}.get(kind, "")


## Alle Güter, die Träger herbringen sollen (Werkstätten der Stufen 4–5 brauchen mehrere).
func input_goods() -> Array:
	if has_mill():
		return ["getreide", "holz"]   # Mehl macht die Mühle selbst
	if has_forge():
		var ks: Array = ["holz"]
		var fj := forge_job(get_parent())
		for g in fj.get("in", {}):
			if not ks.has(g):
				ks.append(g)
		return ks
	if is_crafter():
		return my_recipe()["in"].keys()
	var g := input_good()
	return [] if g == "" else [g]


## Wie viel von diesem Gut soll noch gebracht werden?
func input_need(g: String) -> float:
	if has_forge():
		if not built or workers.is_empty():
			return 0.0
		var fj := forge_job(get_parent())
		var per: float = fj.get("in", {}).get(g, 0)
		var need := maxf(per * 2.0 - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)   # Vorrat für 2 Aufträge
		if g == "holz":
			need = maxf(need, input_wanted())
		return need
	if not is_crafter():
		return input_wanted() if g == input_good() else 0.0
	if not built or resting or workers.is_empty():
		return 0.0
	if has_mill() and g == "getreide":   # Getreide für die Mühle: Vorrat für 3 Backgänge (Mehl zählt mit)
		return maxf(Config.mill_bake_flour * 3.0 - input.get("getreide", 0.0) - input.get("mehl", 0.0)
				- incoming.get("getreide", 0.0), 0.0)
	var per: float = my_recipe()["in"].get(g, 0)
	return maxf(per * 3.0 - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)   # Vorrat für 3 Durchgänge


## Wie viel soll vorrätig sein? Werkstatt: Holz für zwei Bögen · Kochstelle: Getreide für 6 Brei.
func input_wanted() -> float:
	var g := input_good()
	if g == "" or not built or resting or workers.is_empty():
		return 0.0
	var want := Config.bow_wood_cost * 2.0 if kind == "workshop" else 6.0
	return maxf(want - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)


# --- Farm (29. Chat; vorher Getreidefeld, Etappe 6 der Mauer) ------------------------------

func _init_cells() -> void:
	var n0 := cell_state.size()
	if n0 == cell_count():
		return
	cell_state.resize(cell_count())   # neue Beete (nächste Stufe) sind leer, die alten bleiben
	cell_t.resize(cell_count())
	for i in range(n0, cell_count()):
		cell_state[i] = 0
		cell_t[i] = 0.0


## Mitte eines Beets (relativ zur Hofmitte): je Keil zwei Reihen mit je zwei Beeten.
func _cell_local(i: int) -> Vector3:
	var s: int = plots[clampi(i / PLOT_CELLS, 0, plots.size() - 1)]
	var j := i % PLOT_CELLS
	var a := deg_to_rad(30.0 + 60.0 * s)
	var d := Vector3(cos(a), 0, sin(a))
	var t: float = [Config.farm_yard + 0.75, Config.farm_yard + 1.75][j / 2]
	return d * t + Vector3(-d.z, 0, d.x) * t * 0.3 * (-1.0 if j % 2 == 0 else 1.0)


func _count_cells(st: int) -> int:
	return cell_state.count(st)


func _bare_cells() -> int:
	return _count_cells(0)


func _growing_cells() -> int:
	return _count_cells(1)


func _ripe_cells() -> int:
	return _count_cells(2)


## Gibt es für die Bauern etwas zu tun (ernten, wenn noch Platz am Hof ist, oder säen)?
func field_has_work(_fort: Node) -> bool:
	if not built:
		return false
	if _ripe_cells() > 0 and output_cap() - output.get("getreide", 0.0) >= Config.field_yield:
		return true
	return _bare_cells() > 0


## Wo arbeitet ein Bauer gerade? Ein reifes Rasterfeld, sonst ein leeres, sonst irgendeins.
func _next_work_cell() -> int:
	var n := cell_count()
	if n <= 0:
		return 0
	var pick := []
	for want in [2, 0]:
		for i in n:
			if cell_state[i] == want:
				pick.append(i)
		if not pick.is_empty():
			break
	if pick.is_empty():
		return randi() % n
	return pick[randi() % pick.size()]


## Bauern arbeiten (amount = Arbeitssekunden): zuerst ernten, dann säen. Gibt die Zahl der Handgriffe zurück.
func _field_work(amount: float) -> int:
	var made := 0
	_timer += amount
	while true:
		var ripe := cell_state.find(2)
		var bare := cell_state.find(0)
		if ripe >= 0 and output_cap() - output.get("getreide", 0.0) >= Config.field_yield:
			if _timer < Config.field_harvest_seconds:
				break
			_timer -= Config.field_harvest_seconds
			cell_state[ripe] = 0
			cell_t[ripe] = 0.0
			var y: int = Config.field_yield + (1 if get_parent().has_tech("heavy_plough") else 0)   # Technik schwerer Pflug
			if fertilize and get_parent().amount("asche") >= 1.0:   # 16.12.: mit Asche gedüngt
				get_parent().add_good("asche", -1.0)
				y += Config.ash_fertilize
			output["getreide"] = output.get("getreide", 0.0) + y + _bonus(y)
			made += 1
		elif bare >= 0:
			var sow: float = Config.field_sow_seconds
			if _timer < sow:
				break
			_timer -= sow
			cell_state[bare] = 1
			cell_t[bare] = 0.0
			made += 1
		else:
			_timer = 0.0               # nichts zu tun: Arbeit verfällt
			break
	if made > 0:
		_update_crops()
		_update_label()
	return made


## Das Getreide wächst – auch nachts und ohne Bauern (wird jede Sekunde von der Festung aufgerufen).
func grow(dt: float) -> void:
	if not built:
		return
	var ripened := false
	var secs: float = Config.field_grow_seconds
	for i in cell_state.size():
		if cell_state[i] == 1:
			cell_t[i] += dt * (1.0 + helper("grow"))   # 56. Chat: Knecht
			if cell_t[i] >= secs:
				cell_state[i] = 2
				ripened = true
	_update_crops()
	if ripened:
		_update_label()


func _update_crops() -> void:
	if _crops.size() != cell_state.size() or _crop_mats.size() < 2:
		return
	for i in _crops.size():
		var m := _crops[i]
		var st: int = cell_state[i]
		m.visible = st != 0
		if st == 0:
			continue
		var secs: float = Config.field_grow_seconds
		var h := 0.85 if st == 2 else lerpf(0.08, 0.7, clampf(cell_t[i] / maxf(secs, 1.0), 0.0, 1.0))
		m.scale = Vector3(1, h, 1)
		m.position.y = h / 2.0
		m.material_override = _crop_mats[1 if st == 2 else 0]


## Abholen/Abliefern am Feld: am Rand, Richtung Feuer.
func drop_spot(rng: RandomNumberGenerator) -> Vector3:
	return work_spot_front() + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))


# --- Ställe (Etappe 7 der Mauer) ----------------------------------------


## Ställe (28. Chat, Max: „Tiere brauchen kein extra Futter – da reicht das Areal im Stall“): kein Heu mehr.
## Satt sind sie immer, sobald Tiere im Stall stehen.
func stall_tick(_dt: float) -> void:
	if not is_stall() or not built:
		return
	var was := fed
	fed = animal_count() > 0
	if was != fed:
		_update_label()


## Melker/Hühnermagd/Schäfer: Milch, Eier und Stoff sammeln. 28. Chat: Der Stall schlachtet überzählige Tiere
## selbst (vorher der Schlachter) – alle Config.butcher_seconds Arbeit eins -> Fleisch und Häute am Stall.
func _stall_work(amount: float) -> void:
	if animal_count() == 0:
		return
	var days := amount / maxf(Config.day_length, 1.0)
	var rates := {"milch": animals.get("kuh", 0) * Config.milk_per_cow,
			"eier": animals.get("huhn", 0) * Config.eggs_per_hen,
			"stoff": animals.get("schaf", 0) * Config.wool_per_sheep}
	var changed := false
	for g in rates:
		if rates[g] <= 0.0:
			continue
		_acc[g] = _acc.get(g, 0.0) + rates[g] * days
		while _acc[g] >= 1.0 and output.get(g, 0.0) < OUTPUT_MAX:
			_acc[g] -= 1.0
			output[g] = output.get(g, 0.0) + 1.0
			changed = true
		_acc[g] = minf(_acc[g], 1.0)
	var fort := get_parent()
	if kind != "henhouse" and fort and fort.has_method("butcher_one") and output.get("fleisch", 0.0) < OUTPUT_MAX - 3.0:
		_acc["schlachten"] = _acc.get("schlachten", 0.0) + amount
		if _acc["schlachten"] >= Config.butcher_seconds:
			_acc["schlachten"] = 0.0
			var got: Dictionary = fort.butcher_one(kind)
			for g in got:
				output[g] = output.get(g, 0.0) + got[g] + helper("slaughter")   # 56. Chat: Schlachter
				changed = true
	if changed:
		_update_label()


## Die Festung verteilt die Tiere auf die Ställe.
func set_animals(a: Dictionary) -> void:
	if a == animals:
		return
	animals = a
	if _herd:
		_herd.set_animals(animals)
	_update_label()


## Stall: Holzschuppen hinten, eingezäunter Pferch vorn (dort laufen die Tiere).
func _build_stall(wall: Material, roof: Material) -> void:
	var h := 1.7 if kind != "henhouse" else 1.3
	_add_box(Vector3(3.4, h, 1.4), Vector3(0, h / 2.0, -1.2), wall)
	_add_box(Vector3(3.8, 0.25, 1.8), Vector3(0, h + 0.12, -1.2), roof)
	if kind == "henhouse":
		var perch := StandardMaterial3D.new()
		perch.albedo_color = Color(0.55, 0.4, 0.25)
		_add_box(Vector3(0.6, 0.5, 0.06), Vector3(0.8, 0.25, -0.48), perch)   # Hühnerleiter
	var fence := StandardMaterial3D.new()
	fence.albedo_color = Color(0.48, 0.36, 0.22)
	var pw := pen_size()             # 34. Chat: jede Stufe ein größerer Pferch
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 0.6, pw.y + 0.3), Vector3(sx * pw.x, 0.3, (pw.y - 0.3) / 2.0), fence)
	_add_box(Vector3(pw.x * 2.0, 0.6, 0.08), Vector3(0, 0.3, pw.y), fence)
	if pw.x > 1.9:
		for sx in [-1, 1]:
			_add_box(Vector3(pw.x - 1.7, 0.6, 0.08), Vector3(sx * (pw.x + 1.7) / 2.0, 0.3, -0.45), fence)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.45, 0.4, 0.25) if kind != "pigsty" else Color(0.35, 0.27, 0.18)
	_add_box(Vector3(pw.x * 2.0 - 0.1, 0.04, pw.y + 0.3), Vector3(0, 0.02, (pw.y - 0.3) / 2.0), straw)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(3.4, 2.0, 1.4)
	shape.shape = box
	shape.position = Vector3(0, 1.0, -1.2)
	body.add_child(shape)
	_house.add_child(body)


## Köhlerei: rauchender Kohlenmeiler (Erdhügel), Holzstapel und ein kleiner Unterstand.
func _build_charcoal(wall: Material) -> void:
	var earth := StandardMaterial3D.new()
	earth.albedo_color = Color(0.18, 0.16, 0.14)
	var mound := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.3
	sm.height = 1.6
	mound.mesh = sm
	mound.material_override = earth
	mound.position = Vector3(-0.3, 0.1, 0.2)
	_house.add_child(mound)
	var smoke := StandardMaterial3D.new()
	smoke.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smoke.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smoke.albedo_color = Color(0.6, 0.6, 0.6, 0.35)
	for i in 3:
		_add_box(Vector3(0.3 + i * 0.15, 0.3, 0.3 + i * 0.15), Vector3(-0.3 + i * 0.1, 1.1 + i * 0.45, 0.2), smoke)
	var logs := StandardMaterial3D.new()
	logs.albedo_color = Color(0.5, 0.32, 0.18)
	for i in 3:
		_add_box(Vector3(0.22, 0.22, 1.4), Vector3(1.3, 0.12 + i * 0.22, 0.2), logs)
	_add_box(Vector3(0.8, 0.1, 0.8), Vector3(1.3, 1.4, -1.2), wall)
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 1.4, 0.08), Vector3(1.3 + sx * 0.35, 0.7, -1.2), wall)


## Eisenmine: Stolleneingang mit Holzrahmen (zur Mauer hin, in den Fels), Erzhaufen und eine Lore.
func _build_mine(wall: Material, roof: Material) -> void:
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.4, 0.38, 0.37)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.05, 0.06)
	var ore := StandardMaterial3D.new()
	ore.albedo_color = Color(0.5, 0.35, 0.3)
	_add_box(Vector3(3.4, 1.8, 1.6), Vector3(0, 0.9, -1.0), rock)
	_add_box(Vector3(1.2, 1.3, 0.1), Vector3(0, 0.65, -0.15), dark)          # Stolleneingang
	for sx in [-1, 1]:
		_add_box(Vector3(0.18, 1.5, 0.18), Vector3(sx * 0.7, 0.75, -0.1), wall)
	_add_box(Vector3(1.7, 0.18, 0.22), Vector3(0, 1.5, -0.1), wall)
	_add_box(Vector3(1.0, 0.45, 0.8), Vector3(-1.0, 0.22, 1.0), ore)          # Erzhaufen
	_add_box(Vector3(0.7, 0.4, 0.5), Vector3(0.9, 0.35, 0.9), roof)           # Lore
	_add_box(Vector3(0.05, 0.03, 2.0), Vector3(0.75, 0.02, 0.6), wall)
	_add_box(Vector3(0.05, 0.03, 2.0), Vector3(1.05, 0.02, 0.6), wall)


## Rennofen: hoher Steinschacht mit Glut unten, daneben Erz und Holzkohle.
func _build_smelter(wall: Material) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.55, 0.38, 0.25)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(1.0, 0.5, 0.15)
	var oven := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.8
	cm.height = 2.4
	oven.mesh = cm
	oven.material_override = clay
	oven.position = Vector3(0, 1.2, 0)
	_house.add_child(oven)
	_add_box(Vector3(0.4, 0.3, 0.1), Vector3(0, 0.25, 0.75), ember)
	var coal := StandardMaterial3D.new()
	coal.albedo_color = Color(0.12, 0.12, 0.12)
	var ore := StandardMaterial3D.new()
	ore.albedo_color = Color(0.5, 0.35, 0.3)
	_add_box(Vector3(0.8, 0.35, 0.7), Vector3(-1.2, 0.17, 0.8), coal)
	_add_box(Vector3(0.8, 0.35, 0.7), Vector3(1.2, 0.17, 0.8), ore)
	_add_box(Vector3(2.8, 0.1, 1.2), Vector3(0, 1.9, -1.0), wall)             # Schutzdach
	for sx in [-1, 1]:
		_add_box(Vector3(0.12, 1.9, 0.12), Vector3(sx * 1.3, 0.95, -1.0), wall)


## Kleine Zeichen vor den Werkstätten der Stufen 6–7, damit man sie auseinanderhält.
func _stage6_extras(wall: Material, roof: Material) -> void:
	var m := StandardMaterial3D.new()
	match kind:
		"tannery":      # Gerbbottiche und aufgespannte Häute
			m.albedo_color = Color(0.5, 0.3, 0.18)
			for i in 2:
				_add_box(Vector3(0.6, 0.5, 0.6), Vector3(-0.8 + i * 0.8, 0.25, 1.9), roof)
			_add_box(Vector3(0.7, 0.9, 0.04), Vector3(1.3, 0.8, 1.9), m)


## Steinbruch: Felswand an der Mauer, gehauene Blöcke, ein Mühlstein.
func _build_quarry(wall: Material) -> void:
	var rock := StandardMaterial3D.new()
	rock.albedo_color = Color(0.5, 0.48, 0.46)
	_add_box(Vector3(3.6, 2.2, 1.4), Vector3(0, 1.1, -1.1), rock)
	_add_box(Vector3(2.4, 1.2, 0.8), Vector3(-0.4, 0.6, -0.2), rock)
	for i in 3:
		_add_box(Vector3(0.6, 0.4, 0.5), Vector3(-1.2 + i * 0.75, 0.2, 1.1), rock)
	var ms := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.55
	cm.bottom_radius = 0.55
	cm.height = 0.25
	ms.mesh = cm
	ms.material_override = rock
	ms.rotation.x = PI / 2.0
	ms.position = Vector3(1.3, 0.55, 0.6)
	_house.add_child(ms)
	_add_box(Vector3(0.15, 1.4, 0.15), Vector3(1.6, 0.7, -0.3), wall)   # Hebebaum


## Obstgarten (Stufe 8): vier Apfelbäume mit roten Früchten, ein niedriger Zaun, ein Korb.
func _build_orchard(wall: Material) -> void:
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.3, 0.55, 0.25)
	var fruit := StandardMaterial3D.new()
	fruit.albedo_color = Color(0.85, 0.2, 0.15)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var p := Vector3(sx * 0.85, 0, sz * 0.8)
			_add_box(Vector3(0.16, 1.2, 0.16), p + Vector3(0, 0.6, 0), wall)
			var crown := MeshInstance3D.new()
			var sm := SphereMesh.new()
			sm.radius = 0.6
			sm.height = 1.0
			crown.mesh = sm
			crown.material_override = leaf
			crown.position = p + Vector3(0, 1.6, 0)
			_house.add_child(crown)
			for i in 3:
				var a: float = i * TAU / 3.0 + float(sx)
				_add_box(Vector3(0.14, 0.14, 0.14), p + Vector3(cos(a) * 0.6, 1.35, sin(a) * 0.6), fruit)
	for sz in [-1, 1]:
		_add_box(Vector3(3.6, 0.08, 0.06), Vector3(0, 0.35, sz * 1.7), wall)
	_add_box(Vector3(0.5, 0.35, 0.5), Vector3(1.4, 0.18, 0), wall)           # Korb
	_add_box(Vector3(0.36, 0.1, 0.36), Vector3(1.4, 0.38, 0), fruit)


## Kräutergarten: Beete mit grünen Büscheln, niedriger Flechtzaun.
func _build_herbgarden(wall: Material) -> void:
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.3, 0.22, 0.15)
	var herb := StandardMaterial3D.new()
	herb.albedo_color = Color(0.4, 0.75, 0.4)
	var bloom := StandardMaterial3D.new()
	bloom.albedo_color = Color(0.75, 0.6, 0.95)
	for row in 3:
		var z := -1.1 + row * 1.1
		_add_box(Vector3(3.0, 0.12, 0.7), Vector3(0, 0.06, z), soil)
		for i in 5:
			_add_box(Vector3(0.3, 0.35, 0.3), Vector3(-1.2 + i * 0.6, 0.28, z), herb if (i + row) % 3 else bloom)
	for sz in [-1, 1]:
		_add_box(Vector3(3.6, 0.3, 0.06), Vector3(0, 0.15, sz * 1.75), wall)
	for sx in [-1, 1]:
		_add_box(Vector3(0.06, 0.3, 3.5), Vector3(sx * 1.8, 0.15, 0), wall)


## Aschefänger (16.12., Idee Max): vier Pfosten, zwei schräg gespannte Lederbahnen, die zur Urne in der Mitte laufen.
func _build_ashcatcher(wall: Material) -> void:
	var hide := StandardMaterial3D.new()
	hide.albedo_color = Color(0.38, 0.3, 0.24)
	var ash := StandardMaterial3D.new()
	ash.albedo_color = Color(0.45, 0.43, 0.41)
	var urn := StandardMaterial3D.new()
	urn.albedo_color = Color(0.3, 0.22, 0.18)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_add_box(Vector3(0.14, 2.4, 0.14), Vector3(sx * 1.6, 1.2, sz * 1.4), wall)
		var sheet := _add_box(Vector3(1.6, 0.05, 2.8), Vector3(sx * 0.85, 1.55, 0), hide)   # fällt zur Mitte hin ab
		sheet.rotation.z = sx * 0.45
		var dust := _add_box(Vector3(1.2, 0.03, 2.4), Vector3(sx * 0.85, 1.6, 0), ash)
		dust.rotation.z = sx * 0.45
	var pot := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.45
	cm.bottom_radius = 0.35
	cm.height = 0.9
	pot.mesh = cm
	pot.material_override = urn
	pot.position = Vector3(0, 0.45, 0)
	_house.add_child(pot)
	_add_box(Vector3(0.7, 0.05, 0.7), Vector3(0, 0.91, 0), ash)


## Friedhof (elfter Chat): niedriger Zaun mit Tor, Kreuz in der Mitte. Die Grabsteine setzt die Festung (_update_graves).
func _build_cemetery(wall: Material) -> void:
	for side in [-1, 1]:
		_add_box(Vector3(3.8, 0.5, 0.1), Vector3(0, 0.25, side * 1.9), wall)    # Zaun vorn/hinten
		_add_box(Vector3(0.1, 0.5, 3.8), Vector3(side * 1.9, 0.25, 0), wall)    # Zaun links/rechts
	_add_box(Vector3(0.12, 1.3, 0.12), Vector3(0, 0.65, -1.5), wall)           # Kreuz
	_add_box(Vector3(0.6, 0.1, 0.1), Vector3(0, 1.0, -1.5), wall)


## Wachstube (elfter Chat): kleines Steinhaus mit Speergestell und Zielscheibe.
func _build_guardhouse(wall: Material, roof: Material) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.5, 0.5, 0.52)
	_add_box(Vector3(3.0, 1.9, 2.6), Vector3(0, 0.95, -0.3), stone)
	_add_box(Vector3(3.4, 0.3, 3.0), Vector3(0, 2.0, -0.3), roof)
	_add_box(Vector3(2.4, 0.3, 2.2), Vector3(0, 2.3, -0.3), roof)
	_add_box(Vector3(1.6, 0.1, 0.1), Vector3(0, 1.1, 1.2), wall)              # Speergestell
	for i in 4:
		_add_box(Vector3(0.05, 1.8, 0.05), Vector3(-0.6 + i * 0.4, 0.9, 1.25), wall)
	var target := StandardMaterial3D.new()
	target.albedo_color = Color(0.85, 0.75, 0.55)
	_add_box(Vector3(0.7, 0.7, 0.08), Vector3(1.4, 0.8, 1.4), target)          # Zielscheibe


## Heilerstube (27. Chat): kleines Haus, Kräuterbündel unter dem Dach, Liege und Wasserbottich davor.
func _build_infirmary(wall: Material, roof: Material) -> void:
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(0.55, 0.52, 0.46)
	_add_box(Vector3(3.0, 1.8, 2.6), Vector3(0, 0.9, -0.3), plaster)
	_add_box(Vector3(3.4, 0.3, 3.0), Vector3(0, 1.95, -0.3), roof)
	_add_box(Vector3(2.2, 0.3, 2.0), Vector3(0, 2.25, -0.3), roof)
	var herb := StandardMaterial3D.new()
	herb.albedo_color = Color(0.3, 0.45, 0.22)
	for i in 4:
		_add_box(Vector3(0.14, 0.35, 0.14), Vector3(-0.9 + i * 0.6, 1.55, 1.05), herb)   # Kräuterbündel
	var linen := StandardMaterial3D.new()
	linen.albedo_color = Color(0.75, 0.72, 0.62)
	_add_box(Vector3(0.7, 0.35, 1.5), Vector3(-0.9, 0.3, 1.8), wall)                 # Liege
	_add_box(Vector3(0.6, 0.06, 1.3), Vector3(-0.9, 0.5, 1.8), linen)
	_add_box(Vector3(0.55, 0.45, 0.55), Vector3(1.0, 0.23, 1.6), wall)               # Bottich


## Festplatz (Stufe 8): Maibaum mit Wimpeln, Tische mit Bänken.
func _build_festground(wall: Material) -> void:
	_add_box(Vector3(0.18, 3.2, 0.18), Vector3(0, 1.6, 0), wall)                # Maibaum
	var colors := [Color(0.9, 0.25, 0.2), Color(0.95, 0.8, 0.25), Color(0.3, 0.55, 0.9), Color(0.4, 0.75, 0.35)]
	for i in 8:
		var m := StandardMaterial3D.new()
		m.albedo_color = colors[i % 4]
		var a := i * TAU / 8.0
		_add_box(Vector3(0.22, 0.28, 0.03), Vector3(cos(a) * 0.45, 2.7 - (i % 2) * 0.25, sin(a) * 0.45), m)
	var wreath := StandardMaterial3D.new()
	wreath.albedo_color = Color(0.3, 0.55, 0.25)
	_add_box(Vector3(0.7, 0.12, 0.7), Vector3(0, 2.95, 0), wreath)
	for sx in [-1, 1]:
		_add_box(Vector3(0.6, 0.08, 1.8), Vector3(sx * 1.2, 0.55, 0), wall)     # Tisch
		for leg in [-0.7, 0.7]:
			_add_box(Vector3(0.08, 0.5, 0.08), Vector3(sx * 1.2, 0.27, leg), wall)
		_add_box(Vector3(0.25, 0.06, 1.8), Vector3(sx * 1.65, 0.32, 0), wall)    # Bank


## Kirche: langes Schiff mit Turm, Glocke unter dem Turmdach.
## Kirche (29. Chat, Wunsch Max: größer): 6 × 8 m – langes Kirchenschiff mit Satteldach, hoher Turm mit Spitzhelm
## an der Mauerseite, Strebepfeiler, schmale warm leuchtende Fenster, Portal zur Lagerseite.
func _build_church(roof: Material) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.6, 0.56)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.4, 0.38, 0.36)
	# Schiff: 4 m breit, 5,4 m lang, 3,6 m hoch
	_add_box(Vector3(4.0, 3.6, 5.4), Vector3(0, 1.8, 0.9), stone)
	_add_box(Vector3(4.3, 0.25, 5.7), Vector3(0, 3.65, 0.9), dark)        # Sims
	_add_prism(Vector3(4.6, 2.0, 5.9), Vector3(0, 4.77, 0.9), roof)       # Satteldach
	for sz in [-0.9, 0.9, 2.7]:   # Strebepfeiler
		for sx in [-1, 1]:
			_add_box(Vector3(0.35, 2.4, 0.45), Vector3(sx * 2.12, 1.2, sz), dark)
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Color(1.0, 0.72, 0.35)
	for sz in [0.0, 1.8]:   # Fenster
		for sx in [-1, 1]:
			_add_box(Vector3(0.06, 1.2, 0.4), Vector3(sx * 2.02, 2.0, sz), glow)
	_add_box(Vector3(0.5, 0.5, 0.06), Vector3(0, 2.9, 3.62), glow)        # Rundfenster über dem Portal
	_add_box(Vector3(1.2, 1.9, 0.12), Vector3(0, 0.95, 3.62), roof)       # Portal
	_add_box(Vector3(1.6, 0.3, 0.3), Vector3(0, 2.0, 3.65), dark)
	# Turm an der Nordseite: 2,2 m im Quadrat, 7 m hoch, darauf der Spitzhelm
	_add_box(Vector3(2.2, 7.0, 2.2), Vector3(0, 3.5, -2.6), stone)
	_add_box(Vector3(2.5, 0.3, 2.5), Vector3(0, 7.1, -2.6), dark)
	for sx in [-1, 1]:   # Schallöffnungen
		_add_box(Vector3(0.06, 0.9, 0.5), Vector3(sx * 1.12, 5.9, -2.6), roof)
	_add_box(Vector3(0.5, 0.9, 0.06), Vector3(0, 5.9, -1.48), roof)
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.65, 0.25)
	_add_box(Vector3(0.55, 0.55, 0.55), Vector3(0, 5.8, -2.6), gold)       # Glocke
	var spire := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.02
	cm.bottom_radius = 1.45
	cm.height = 2.8
	cm.radial_segments = 4
	spire.mesh = cm
	spire.material_override = roof
	spire.rotation.y = PI / 4.0
	spire.position = Vector3(0, 8.65, -2.6)
	_house.add_child(spire)
	_add_box(Vector3(0.08, 0.7, 0.08), Vector3(0, 10.35, -2.6), gold)      # Kreuz
	_add_box(Vector3(0.4, 0.08, 0.08), Vector3(0, 10.45, -2.6), gold)


## Bäckerei mit Mühle (29. Chat): runder Mühlturm neben dem Haus, oben vier Flügel, die sich drehen.
func _make_mill() -> void:
	if _house == null:
		return
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.6, 0.57, 0.52)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.32, 0.2)
	var cloth := StandardMaterial3D.new()
	cloth.albedo_color = Color(0.78, 0.74, 0.64)
	var tower := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.65
	cm.bottom_radius = 0.9
	cm.height = 5.2
	tower.mesh = cm
	tower.material_override = stone
	tower.position = Vector3(-1.2, 2.6, -1.0)
	_house.add_child(tower)
	var cap := MeshInstance3D.new()
	var cc := CylinderMesh.new()
	cc.top_radius = 0.05
	cc.bottom_radius = 0.8
	cc.height = 0.9
	cap.mesh = cc
	cap.material_override = wood
	cap.position = Vector3(-1.2, 5.65, -1.0)
	_house.add_child(cap)
	_sails = Node3D.new()
	_sails.position = Vector3(-1.2, 4.8, -0.25)  # Nabe an der Turmseite, Flügel über dem Dach
	_house.add_child(_sails)
	for i in 4:
		var arm := Node3D.new()
		arm.rotation.z = i * PI / 2.0
		_sails.add_child(arm)
		for part in [[Vector3(0.1, 1.9, 0.08), Vector3(0, 1.0, 0), wood], [Vector3(0.5, 1.5, 0.03), Vector3(0.3, 1.15, 0), cloth]]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = part[0]
			m.mesh = bm
			m.material_override = part[2]
			m.position = part[1]
			arm.add_child(m)
	var sack := StandardMaterial3D.new()
	sack.albedo_color = Color(0.85, 0.82, 0.72)
	for i in 2:
		_add_box(Vector3(0.4, 0.5, 0.35), Vector3(1.4 - i * 0.5, 0.25, 1.9), sack)   # Mehlsäcke


func _process(delta: float) -> void:
	if _sails:
		_sails.rotation.z -= delta * (0.9 if not workers.is_empty() and not resting else 0.25)   # Mühle: dreht sich
		return
	if kind == "outpost":
		_outpost_step(delta)


# --- Kleiner Wachturm draußen (Wunsch Max, 4.12.) ---
var _lit := false
# Dreizehnter Chat: Die Fackel oben kann ein Lichtfresser aussaugen – dann bleibt sie aus, bis die Turmwache
# wieder oben steht und sie anzündet (nach outpost_relight s; nachts also erst am Morgen).
var _torch_glow := 0.0
var _torch_warn_cd := 0.0
var _torch_relight := 0.0
var _outpost_flame: Node3D
var _outpost_lamp: OmniLight3D


## Lichtkreis der Fackel oben (für Lights: Gegner meiden ihn, Gegner darin sind schwächer).
func get_light_radius() -> float:
	return Config.outpost_light if is_burning() else 0.0


## Brennt die Fackel oben? (für die Raubzüge der Lichtfresser, enemy_spawner.gd)
func is_burning() -> bool:
	return kind == "outpost" and built and _torch_glow > 0.0


## Lichtfresser saugt an der Fackel oben.
func drain(seconds: float) -> void:
	if not is_burning():
		return
	_torch_glow -= seconds
	if _torch_glow <= 0.0:
		_torch_glow = 0.0
		_show_outpost_torch()
		get_tree().call_group("hud", "toast", "The torch on the small watchtower has gone out")
	elif _torch_warn_cd <= 0.0:
		_torch_warn_cd = 12.0
		get_tree().call_group("hud", "toast", "A Lighteater is devouring the small watchtower's torch!")


func _show_outpost_torch() -> void:
	if _outpost_flame:
		_outpost_flame.visible = is_burning()
	if _outpost_lamp:
		_outpost_lamp.visible = is_burning()


func can_refill_at(_pos: Vector3) -> bool:
	return false   # zählt als feste Lichtquelle, füllt aber die Laterne nicht


func _exit_tree() -> void:
	if _lit:
		Lights.unregister(self)
	Lights.unregister_occluder(self)


## Schatten (16. Chat): fertige, geschlossene Gebäude werfen einen Schatten (als Kreis angenähert, kürzere Seite × k).
## Felder, Gärten, Gehege, Teich, Festplatz, Friedhof und der offene kleine Wachturm nicht.
const NO_SHADOW := ["stall", "orchard", "herbgarden", "festground", "cemetery", "outpost"]
func shadow_radius() -> float:
	if not built or is_stall() or NO_SHADOW.has(kind):
		return 0.0
	var fp := footprint()
	return minf(fp.x, fp.y) * Config.shadow_building_k


## Steht die Turmwache oben? Dann schießt der Turm auf den nächsten Gegner in Reichweite.
func _outpost_step(delta: float) -> void:
	if not built:
		return
	_torch_warn_cd -= delta
	if not _lit:
		_lit = true
		_torch_glow = Config.outpost_torch_fuel
		Lights.register(self)
		add_to_group("outpost_torches")
	var guards: Array[Node3D] = []
	for r in workers:
		if is_instance_valid(r) and r.is_on_watch():
			guards.append(r)
	if guards.is_empty():
		return
	if _torch_glow <= 0.0:
		_torch_relight += delta * guards.size()   # die Turmwachen zünden sie nach einer Weile wieder an (zu mehreren schneller)
		if _torch_relight >= Config.outpost_relight:
			_torch_relight = 0.0
			_torch_glow = Config.outpost_torch_fuel
			_show_outpost_torch()
			Sfx.play_at("ignite", global_position, -4.0, 0.0)
	# 16. Chat (Max): bis zu drei Turmwachen, jede mit eigenem Takt
	for w in guards:
		var t: float = _guard_timers.get(w, 0.0) - delta
		_guard_timers[w] = t
		if t > 0.0:
			continue
		var best := _outpost_target()
		if best == null:
			_guard_timers[w] = 0.3
			continue
		_guard_timers[w] = Config.outpost_interval * w.attack_interval_factor()
		var dmg: float = Config.outpost_damage * w.combat_factor() * (1.5 if w.has_trait("schuetze") else 1.0)
		get_parent().shoot(self, w.global_position + Vector3(0, 0.65, 0), best, dmg)
		w.train("kampf", Config.combat_xp_per_shot)
		Sfx.play_at("shoot", global_position, -10.0)
	for k in _guard_timers.keys():
		if not guards.has(k):
			_guard_timers.erase(k)


## Sieht der Turm den Gegner? Im Licht oder am Tag nah genug; die Turmwache draußen sieht auch im Dunkeln weiter.
func _spots(e: Node3D, outpost: bool) -> bool:
	if Lights.can_see(e.global_position, global_position):
		return true
	return outpost and global_position.distance_to(e.global_position) <= Config.outpost_sight


## Nächster Gegner in Reichweite, den die Turmwache sieht und der etwas vorhat – oder null.
func _outpost_target() -> Node3D:
	var best: Node3D = null
	var best_d: float = get_parent().shot_range(Config.outpost_range)   # ohne Pfeile: Steine, kürzer
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive() or not _spots(e, true) or not e.threatens(global_position):
			continue   # nur, was man sieht (Dunkelheit) und was etwas vorhat (kein Lauern am Lichtrand)
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	return best


## Stelle oben auf der Plattform für diese Turmwache (bis zu drei nebeneinander).
func watch_top(r: Node3D) -> Vector3:
	var spots := [Vector3(0, 2.95, 0.35), Vector3(-0.5, 2.95, -0.3), Vector3(0.5, 2.95, -0.3)]
	var i := maxi(workers.find(r), 0)
	return spots[i % spots.size()]


## Wo steigt die Turmwache hinauf? (vor der Leiter)
func watch_spot() -> Vector3:
	return global_position + Vector3(0, 0, 1.3)


## Wird vom Pfeil aufgerufen (wie beim Hüter).
func hit(target: Node3D, amount: float, _heal: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, self)


# --- Arbeit vor der Mauer (22. Chat) -------------------------------------------------------------------

## Fischerhütte: kleine Hütte mit Steg zum Bach (nach Osten), Netz und Reuse.
func _build_fisherhut(wall: Material, roof: Material) -> void:
	_add_box(Vector3(1.8, 1.4, 1.6), Vector3(-0.3, 0.7, 0), wall)
	_add_box(Vector3(2.2, 0.25, 2.0), Vector3(-0.3, 1.55, 0), roof)
	_add_box(Vector3(1.4, 0.2, 1.4), Vector3(-0.3, 1.8, 0), roof)
	var plank := StandardMaterial3D.new()
	plank.albedo_color = Color(0.45, 0.33, 0.22)
	_add_box(Vector3(1.8, 0.1, 0.7), Vector3(1.4, 0.15, 0.3), plank)   # Steg
	for z in [0.0, 0.6]:
		_add_box(Vector3(0.1, 0.5, 0.1), Vector3(2.2, 0.15, z), plank)
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(0.6, 0.58, 0.5)
	_add_box(Vector3(0.05, 0.9, 1.0), Vector3(0.75, 0.6, -0.7), net)    # Netz zum Trocknen
	_add_box(Vector3(0.5, 0.35, 0.5), Vector3(0.9, 0.18, 0.95), plank)  # Fischkorb


## Wo stehen die Fischer draußen? Nebeneinander am Steg.
func outwork_spot(r: Node3D) -> Vector3:
	var i := maxi(workers.find(r), 0)
	return Vector3(1.6 + 0.4 * i, 0, 0.3 - 0.6 * i)
