## Ein Gebäude im Lager mit Stufen (0 = Baustelle, 1–3 = gebaut/verbessert).
## Etappe 4 der Mauer: Gebäude werden im Baumenü frei auf dem Raster gesetzt (oder eine Ruine wird repariert).
## Erst ist es eine Baustelle: Träger bringen das Material vom Lagerplatz (input), dann bauen Bewohner
## (progress bis Config.build_seconds). Danach einfaches Haus, jede Stufe bekommt ein kleines Fähnchen mehr.
## Stufen: Vorratslager mehr Lagerplatz · Trümmerhof/Pilzkeller mehr Arbeitsplätze ·
## Wachturm mehr Schaden, Reichweite und Tempo.
class_name Building
extends Node3D

const ArrowScript := preload("res://scripts/arrow.gd")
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
var _sails: Node3D                 # Bäckerei mit Mühle: Flügel drehen sich
# --- Ställe (Etappe 7 der Mauer): Tiere wohnen hier und geben Milch, Eier, Stoff, Fleisch und Häute.
var animals := {}                  # Art -> Anzahl, die hier wohnen (verteilt die Festung, siehe fortress.livestock.house_animals())
var fed := true                    # stehen Tiere im Stall? (28. Chat: kein Heu mehr)
var _acc := {}                     # angefangene Milch/Eier/Mist
var _herd: Node3D                  # die sichtbaren Tiere im Pferch
var _rest_why := ""                # Werkstätten (Etappe 8): warum sie gerade ruhen
var lacking: Array[String] = []    # 18.12.: Engpass – diese Zutaten fehlen (Symbol über dem Dach, _show_wares)
var modeler := BuildingModel.new(self)   # baut das 3D-Modell (building_model.gd)

## Rezept dieses Gebäudes gerade jetzt (Schmiede: Bestellungen gehen vor).
func my_recipe() -> Dictionary:
	if has_mill():
		# 29. Chat: Bäckerei mit Mühle – die Mühle mahlt Getreide zu Mehl (am Gebäude), gebacken wird aus Mehl
		return {"in": {"mehl": Config.mill_bake_flour, "holz": Config.bakery_wood}, "out": "brot",
				"n": Config.mill_bread, "secs": Config.mill_bake_seconds}
	var fort := get_parent()
	if kind == "mine" and level >= 2 and fort and fort.has_method("amount"):
		# 19.12. (Max): Rennofen ab Stufe 2 statt eigener Schmelze – mit Holzkohle wird aus dem Erz gleich Eisen.
		# Liegt Erz im Lager (Herkunft, Händler, Held), wird das zuerst verhüttet, sonst das frisch gegrabene.
		var coal: float = fort.amount("holzkohle") + input.get("holzkohle", 0.0)
		if coal >= Config.smelter_coal:
			if fort.amount("eisenerz") + input.get("eisenerz", 0.0) >= Config.smelter_ore:
				return {"in": {"eisenerz": Config.smelter_ore, "holzkohle": Config.smelter_coal}, "out": "eisen", "n": 1,
						"secs": Config.smelter_seconds}
			return {"in": {"holzkohle": Config.smelter_coal}, "out": "eisen", "n": 1,
					"secs": Config.smelter_seconds + Config.mine_seconds * Config.smelter_ore}
	if kind == "smithy" and fort is Fortress:   # 23. Chat: die Gerberei macht nur noch Leder
		# Ausrüstung für den Held (bestellt im Menü „Talente“) geht vor
		var gin: Dictionary = fort.crafting.gear_next_in(kind)
		if not gin.is_empty() and not _lacks_own_output(fort, gin):
			return {"in": gin, "out": "ruestung", "n": 1,
					"secs": BuildingData.recipe(kind)["secs"] * Config.gear_craft_factor}
		# 15. Chat: bestellte Ausrüstung für Patrouillen und Wachen
		var wg: String = fort.crafting.watch_next(kind)
		if wg != "" and not _lacks_own_output(fort, GearData.WATCH[wg]["in"]):
			return {"in": GearData.WATCH[wg]["in"], "out": wg, "n": 1, "secs": BuildingData.recipe(kind)["secs"] * Config.gear_craft_factor}
	if kind == "smithy" and fort is Fortress and fort.defense.spears_wanted() > 0:
		# Etappe 10: Speere für die Wachen, solange genug Werkzeug im Lager liegt
		return {"in": {"eisen": 1, "holz": 1}, "out": "speere", "n": 1, "secs": Config.smithy_seconds}
	if kind == "ashcatcher" and fort and fort.ash_rain():
		return {"in": {}, "out": "asche", "n": roundi(Config.ashcatch_ash * Config.rain_catch), "secs": Config.ashcatch_seconds}
	return BuildingData.recipe(kind)


## Fehler (16. Chat, Max: „Gerberei: Leder fehlt“): Braucht eine Bestellung genau die Ware, die diese Werkstatt selbst
## herstellt (Gerberei: Leder für Stiefel/Handschuhe/Lederwams), und ist davon nicht genug da, macht sie zuerst diese Ware.
func _lacks_own_output(fort: Node, need: Dictionary) -> bool:
	var own: String = BuildingData.recipe(kind).get("out", "")
	return own != "" and need.has(own) and fort.amount(own) + input.get(own, 0.0) + incoming.get(own, 0.0) < need[own]


func is_crafter() -> bool:
	return not BuildingData.recipe(kind).is_empty()


## 29. Chat (Wunsch Max): Die Bäckerei lässt sich mit einer Mühle ausbauen (Stufe 2): Getreide → Mehl → Brot.
func has_mill() -> bool:
	return kind == "bakery" and level >= 2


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
	if not has_forge() or not fort is Fortress:
		return {}
	var gsecs: float = Config.smithy_seconds * Config.gear_craft_factor
	var gin: Dictionary = fort.crafting.gear_next_in("smithy")
	if not gin.is_empty():
		return {"in": gin, "out": "ruestung", "n": 1, "secs": gsecs}
	var wg: String = fort.crafting.watch_next("smithy")
	if wg != "":
		return {"in": GearData.WATCH[wg]["in"], "out": wg, "n": 1, "secs": gsecs}
	if fort.defense.spears_wanted() > 0:
		return {"in": {"eisen": 1, "holz": 1}, "out": "speere", "n": 1, "secs": Config.smithy_seconds}
	var target: float = target_of("werkzeug", fort)
	if fort.amount("werkzeug") + output.get("werkzeug", 0.0) < (target if not resting else target - 1.0):
		return BuildingData.recipe("smithy")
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
	return BuildingData.NAMES[kind]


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
	return is_inn() or kind == "charcoal"


## Stufe des Wirtshauses (Kochstelle Stufe 2 = Wirtshaus Stufe 1).
func inn_level() -> int:
	return level - 1 if is_inn() else 0


## Welches Können üben die Arbeiter hier? (siehe resident.gd SKILLS)
func skill_cat() -> String:
	match kind:
		"farm": return "feld"
		"cattle", "pigsty", "henhouse", "sheepfold": return "vieh"
		"kitchen", "workshop", "bakery", "sawmill", "charcoal", "smithy": return "handwerk"
		"mine", "quarry", "fisherhut": return "sammeln"
		"herbgarden": return "feld"
		"ashcatcher": return "sammeln"
	return ""


var look: Node3D   # das Modell (Leuchtstellen an/aus: day_night.gd)


## Farm (29. Chat): Hof mit Feldern ringsum.
func is_field() -> bool:
	return kind == "farm"


func is_stall() -> bool:
	return BuildingData.STALLS.has(kind)


## Wird zu einer anderen Art: fertiger Stall bekommt seine Tiere (Hühner-, Schweine-, Schaf- oder Rinderstall),
## Kräutergarten wird Obstgarten (16.12.).
func change_kind(k: String) -> void:
	kind = k
	modeler._build_house()
	modeler._make_herd()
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


## Grundfläche in m (x, z): Brunnen der Wohnwabe, sonst das Standardhaus.
func footprint() -> Vector2:
	if kind == "house":
		return Vector2(1.4, 1.4)       # der Brunnen in der Mitte (die Häuser sind eigene Knoten)
	return Vector2(3.4, 3.0)


## Gesperrte Fläche (x0, z0, x1, z1) – Lage relativ zur Festung.
func rect() -> Array:
	var h := footprint() / 2.0 + Vector2(0.3, 0.3)
	return [position.x - h.x, position.z - h.y, position.x + h.x, position.z + h.y]


## Baukosten (Stufe 1) in Holz – siehe auch build_cost().
func cost() -> int:
	return BuildingData.base_cost(kind)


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
	if forest == null or not f is Fortress:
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
		if Hex.on_side(c, p, 1.0) and f.construction.is_free_ground(p, 0.6) \
				and pts.all(func(q): return q.distance_to(p) > 1.4):
			pts.append(p)
	forest.add_spots(pts)


## Material für die Baustelle: Gut -> Menge.
func build_cost() -> Dictionary:
	if kind == "gatework":   # Etappe 10: Material für die nächste Torstufe
		var fort := get_parent()
		var l: int = fort.defense.gate_level() + 1 if fort is Fortress else 2
		return Defense.GATE_COSTS.get(l, {"holz": 1}).duplicate() if fort else {"holz": 1}
	return BuildingData.kind_cost(kind)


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
	if BuildingData.is_outwork(kind) or kind == "gatework" or kind == "stall":   # Stall: erst die Tiere wählen
		return false   # 23. Chat: Fischerhütte, Erzgrube haben feste Plätze – Verbessern brachte nichts
	return level < max_level()   # 34. Chat (Max): jedes Gebäude im Dorf hat Stufen und füllt damit seine Wabe


func needs_worker() -> bool:
	return kind != "storehouse" and kind != "stall" and not BuildingData.is_house(kind) \
			and kind != "festground" and kind != "altar"   # 21. Chat: Friedhof hat jetzt einen Totengräber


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
			resting = fort.defense.bows_total() >= fort.residents.size() and fort.amount("pfeile") >= arrow_want \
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
		"quarry", "bakery", "sawmill", "charcoal", "mine", "smithy", "herbgarden", "ashcatcher":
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
	var o := BuildingData.kind_outputs(kind)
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
	full = fort.transport.room_for(o) < r["n"] if not resting else fort.transport.room_for(o) < Config.good_cap * 0.15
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
	if kind == "infirmary":
		return Config.healer_places * l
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
		"cattle": return "Room for %d oxen/cows – a cow gives %d milk a day; surplus cattle are slaughtered (meat, hides)%s" % [
				stall_room(l), int(Config.milk_per_cow), "; tanning pit: hides become leather right here" if l >= 2 else ""]
		"pigsty": return "Room for %d pigs – breed at night; surplus ones are slaughtered (meat, hides)%s" % [
				stall_room(l), "; tanning pit: hides become leather right here" if l >= 2 else ""]
		"henhouse": return "Room for %d chickens – %.1f eggs per hen a day (they forage themselves)" % [
				stall_room(l), Config.eggs_per_hen]
		"bakery":
			if l >= 2:
				return "Bakery with mill: %s – the mill grinds 1 grain into 1 flour every %d s, baking takes %d flour + %d wood → %d bread every %d s" % [
						_places(l), int(Config.mill_seconds), Config.mill_bake_flour, Config.bakery_wood, Config.mill_bread,
						int(Config.mill_bake_seconds)]
			return "%s, %s each every %d s (hand mill, slow)" % [_places(l), BuildingData.recipe_text(kind), int(BuildingData.recipe(kind)["secs"])]
		"sawmill", "charcoal", "smithy":
			return "%s, %s each every %d s" % [_places(l), BuildingData.recipe_text(kind), int(BuildingData.recipe(kind)["secs"])]
		"quarry": return "%s, 1 stone each every %d s" % [_places(l), int(Config.quarry_seconds)]
		"fisherhut": return "out by the brook: %s, 1 fish each every %d s – only by day, for whoever is outside" % [
				_places(l), int(Config.fisherhut_seconds)]
		"herbgarden": return "%s, %d healing herbs each every %d s%s" % [_places(l), Config.herbgarden_herbs, int(Config.herbgarden_seconds),
				"; fruit trees: every second harvest is %d fruit" % Config.orchard_fruit if l >= 2 else ". Level 2: fruit trees (orchard)"]
		"ashcatcher": return "%s, %d ash each every %d s – %d× during ash rain. Ash fertilizes fields or remains as a legacy at the end of the run" % [
				_places(l), Config.ashcatch_ash, int(Config.ashcatch_seconds), roundi(Config.rain_catch)]
		"cemetery": return "Room for %d graves – grief fades faster, mourners visit the grave. 1 gravedigger: buries the dead (funeral) and tends the graves" % (Config.cemetery_graves * l)
		"infirmary": return "%d healers: learn healing here, then heal residents and guards in the village (%d health every %d s)" % [
				Config.healer_places * l, int(Config.healer_amount), int(Config.healer_interval)]
		"festground": return "The village celebrates here: hold a village feast in the Storage menu (mood +%d for %s days)" % [
				int(Config.feast_mood), str(Config.feast_days)]
		"sheepfold": return "Room for %d sheep – %.1f cloth per sheep a day (from the wool); surplus ones are slaughtered" % [
				stall_room(l), Config.wool_per_sheep]
		"altar": return "The hero prays here once a day: madness −%d (kneel %d s). Keeps relics (each: madness −%d every morning)%s" % [
				int(Config.altar_madness[clampi(l, 1, 3) - 1]), int(Config.pray_seconds), int(Config.relic_madness),
				"" if l < 2 else ". Mood +%d for everyone, grief fades twice as fast, residents come to pray" % int(Config.church_mood + 2.0 * (l - 2))]
		"mine":
			if l >= 2:
				return "Bloomery: %s – with %d charcoal the ore is smelted straight into 1 iron (every %d s); without charcoal 1 iron ore every %d s" % [
						_places(l), Config.smelter_coal, int(Config.smelter_seconds + Config.mine_seconds * Config.smelter_ore), int(Config.mine_seconds)]
			return "%s, 1 iron ore each every %d s (from the rock below the wall). Level 2: Bloomery (iron)" % [_places(l), int(Config.mine_seconds)]
		"house": return "%d houses in a ring around a well, %d residents each%s" % [house_count(l), Config.hut_places,
				" – timber-framed: nicer living (mood +%d)" % int(Config.timber_mood) if l >= Config.house_fine_level else ""]
		"kitchen":
			if l >= 2:
				return "Tavern: %s cook porridge and brew ale (every third batch, while there are fewer than %d), residents eat here – 1 food satisfies +%d %%, mood +%d" % [
						_places(l), int(Config.inn_beer_stock), roundi(Config.tavern_satiety_per_level * (l - 1) * 100), roundi(Config.tavern_mood * (l - 1))]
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
			modeler._make_plot_marks(BuildingModel.mat_plot())
	_plot.mesh = pm
	_plot.material_override = BuildingModel.mat_plot()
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
		modeler._make_site()
	_update_label()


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
				a.append("%d %s" % [animals[sp], get_parent().livestock.animal_name(sp, animals[sp]) if get_parent() is Fortress else sp])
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
	_set_label(t, 3.2)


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
	var spot: Array = modeler._roof_spot() if built and is_instance_valid(look) else []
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
	modeler._build_house()   # 34. Chat: jede Stufe baut die Wabe neu auf – mit allem, was dazukommt
	modeler._make_herd()
	if kind == "house" and get_parent() is Fortress:
		get_parent().life.add_homes(self)
	if kind == "woodcutter" and replants():
		_plant_grove()
	_update_label()




var _hammer_ms := 0

## Totengräber (21. Chat): hebt für jeden Verstorbenen ein Grab aus; danach Trauerfeier (fortress.life.bury_next).
var burial_t := 0.0


func _burial_work(w: float) -> void:
	var fort := get_parent()
	if fort.life.burials.is_empty():
		burial_t = 0.0
		return
	burial_t += w
	if burial_t >= Config.burial_seconds:
		burial_t = 0.0
		fort.life.bury_next(self)
		Sfx.play_at("dig", global_position, -4.0)


## Text unter dem Namen: wen der Totengräber gerade bestattet.
func burial_text() -> String:
	var fort := get_parent()
	if kind != "cemetery" or workers.is_empty() or fort.life.burials.is_empty():
		return ""
	return "burying %s (%d %%)" % [fort.life.burials[0], int(100.0 * burial_t / maxf(Config.burial_seconds, 1.0))]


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
	"sawmill": ["Sawyer", ["Cutter", "yield", 0.17, "Fixing_Kneeling", "hammer", "+1 plank per 3 wood"]],
	"charcoal": ["Charcoal Burner", ["Kiln Keeper", "save", 0.25, "Interact", "", "a quarter less wood"]],
	"mine": ["Hewer", ["Hauler", "speed", 0.3, "Push", "", "+30 % ore"]],
	"workshop": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"smithy": ["Smith", ["Striker", "speed", 0.5, "TreeChopping", "hammer", "50 % faster"],
			["Apprentice", "learn", 2.0, "Fixing_Kneeling", "hammer", "helps at half pace, learns twice as fast"]],
	"quarry": ["Quarryman", ["Stonemason", "yield", 0.25, "Fixing_Kneeling", "hammer", "every 4th stone doubled"]],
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
		"kitchen": ["PickUp_Table", ""], "bakery": ["PickUp_Table", ""], "charcoal": ["PickUp_Table", ""],
		"storehouse": ["Chest_Open", ""], "infirmary": ["Interact", ""],
		"gatherer": ["Farm_Harvest", ""],
		"farm": ["Farm_Harvest", ""], "herbgarden": ["Farm_Watering", ""], "ashcatcher": ["Chest_Open", ""],
		"henhouse": ["Farm_PlantSeed", ""], "cattle": ["Farm_Watering", ""], "pigsty": ["Farm_Watering", ""],
		"sheepfold": ["Farm_Watering", ""]}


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
		if f == null or not f is Fortress or _free_for_work(f, p):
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
		if o == null or not is_instance_valid(o) or o == r or o.routine._seat_b != self:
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
	return WORK_ANIM.has(kind) and not String(WORK_ANIM[kind][0]).begins_with("Farm_") \
			and workers.find(r) >= 1 and _role(workers.find(r)).is_empty()   # 56. Chat: Helfer arbeiten sichtbar draußen


func _free_for_work(f: Node3D, p: Vector3) -> bool:
	if not f.construction.is_free_ground(p, 0.5):
		return false
	var lp := p - f.global_position
	var mine := rect()
	for a in f.construction.blocked_areas():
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
			if is_instance_valid(w) and not w.on_break and not w.haul.is_carrying() and w.on_shift():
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
		if BuildingData.is_outwork(kind) and not (is_instance_valid(w) and w.fight.is_on_watch()):
			continue   # 22. Chat: draußen zählt nur, wer wirklich draußen am Bach steht
		if is_instance_valid(w) and not w.haul.is_carrying() and not w.on_break and w.on_shift():   # wer trägt, Pause oder frei hat, arbeitet nicht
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
		"bakery", "sawmill", "charcoal", "mine", "smithy", "quarry", "ashcatcher":
			if has_mill():
				_mill_step(dt)
			out["made"] = _craft(dt * work)
		"herbgarden":   # 19.12. (Max): ab Stufe 2 mit Obstbäumen – jede zweite Ernte ist Obst
			var fruit := level >= 2 and _turn % 2 == 1
			out["made"] = _craft(dt * work, {"in": {}, "out": "obst", "n": Config.orchard_fruit, "secs": Config.orchard_seconds} if fruit else {})
			if out["made"] > 0:
				_turn += 1
		"kitchen":
			# Brei kochen: 1 Getreide (vom Träger gebracht) -> 1 Brei in den Abhol-Puffer.
			# 19.12. (Max): das Wirtshaus (Stufe 2) braut auch – jeder dritte Gang wird Bier, solange wenig Bier da ist.
			_timer += dt * work
			while _timer >= Config.kitchen_seconds:
				var brew: bool = is_inn() and _turn >= 2 and input.get("getreide", 0.0) >= Config.inn_brew_grain \
						and get_parent().amount("bier") + output.get("bier", 0.0) < Config.inn_beer_stock
				var o := "bier" if brew else "brei"
				var need: float = Config.inn_brew_grain if brew else 1.0
				if input.get("getreide", 0.0) < need or output.get(o, 0.0) >= output_cap():
					_timer = Config.kitchen_seconds
					break
				_timer -= Config.kitchen_seconds
				input["getreide"] -= need
				output[o] = output.get(o, 0.0) + (Config.inn_brew_beer if brew else 1.0)
				_turn = 0 if brew else _turn + 1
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
				var bow_need: bool = fort.defense.bows_total() + out["bows"] < fort.residents.size()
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
	var secs: float = maxf(r["secs"] / (1.3 if kind == "quarry" and get_parent().crafting.has_tech("stonecraft") else 1.0), 1.0)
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
			get_parent().crafting.gear_crafted("smithy" if has_forge() else kind)   # Ausrüstung: dieses Teil ist fertig
			break
		if GearData.WATCH.has(o):
			get_parent().crafting.watch_crafted(o)     # Patrouillen-Ausrüstung: Bestellung erledigt
			break
	if made > 0:
		_update_label()
		if o == "fisch":
			Sfx.play_at("splash", global_position, 0.0, 0.12)   # 22. Chat: Fischer fängt einen Fisch
	return made


var _turn := 0                     # Wirtshaus: Gänge seit dem letzten Brauen · Kräutergarten: Ernten (gerade = Kräuter)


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
			var y: int = Config.field_yield + (1 if get_parent().crafting.has_tech("heavy_plough") else 0)   # Technik schwerer Pflug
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
	if ripened:
		_update_label()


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
	if kind != "henhouse" and fort is Fortress and output.get("fleisch", 0.0) < OUTPUT_MAX - 3.0:
		_acc["schlachten"] = _acc.get("schlachten", 0.0) + amount
		if _acc["schlachten"] >= Config.butcher_seconds:
			_acc["schlachten"] = 0.0
			var got: Dictionary = fort.livestock.butcher_one(kind)
			for g in got:
				# 19.12. (Max): Gerbgrube ab Stufe 2 – die Häute werden gleich am Stall zu Leder (statt eigener Gerberei)
				var o: String = "leder" if g == "haeute" and level >= 2 else g
				output[o] = output.get(o, 0.0) + got[g] + helper("slaughter")   # 56. Chat: Schlachter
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


func _process(delta: float) -> void:
	if _sails:
		_sails.rotation.z -= delta * (0.9 if not workers.is_empty() and not resting else 0.25)   # Mühle: dreht sich


func _exit_tree() -> void:
	Lights.unregister_occluder(self)


## Schatten (16. Chat): fertige, geschlossene Gebäude werfen einen Schatten (als Kreis angenähert, kürzere Seite × k).
## Felder, Gärten, Gehege, Teich, Festplatz, Friedhof nicht.
const NO_SHADOW := ["stall", "herbgarden", "festground", "cemetery"]
func shadow_radius() -> float:
	if not built or is_stall() or NO_SHADOW.has(kind):
		return 0.0
	var fp := footprint()
	return minf(fp.x, fp.y) * Config.shadow_building_k


## Steht die Turmwache oben? Dann schießt der Turm auf den nächsten Gegner in Reichweite.
## Wird vom Pfeil aufgerufen (wie beim Hüter).
func hit(target: Node3D, amount: float, _heal: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, self)


# --- Arbeit vor der Mauer (22. Chat) -------------------------------------------------------------------


## Wo stehen die Fischer draußen? Nebeneinander am Steg.
func outwork_spot(r: Node3D) -> Vector3:
	var i := maxi(workers.find(r), 0)
	return Vector3(1.6 + 0.4 * i, 0, 0.3 - 0.6 * i)
