## Ein Gebäude im Lager mit Stufen (0 = Baustelle, 1–3 = gebaut/verbessert).
## Etappe 4 der Mauer: Gebäude werden im Baumenü frei auf dem Raster gesetzt (oder eine Ruine wird repariert).
## Erst ist es eine Baustelle: Träger bringen das Material vom Lagerplatz (input), dann bauen Bewohner
## (progress bis site_seconds). Danach einfaches Haus; jeder Ausbau ist wieder Bauarbeit (project), es arbeitet dabei weiter.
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
var wings: Array[Wing] = []        # Flügel: der Betrieb wächst in die Breite (BuildingData.NO_GROWTH tut es nicht) …
var floors := 0                    # … und in die Höhe: Geschosse auf dem Haupthaus
var wanted := 0                    # so viele sollen hier arbeiten (Einteilen-Menü; beim Bauen = alle Plätze)
var resting := false               # wird gerade nicht gebraucht (Lager voll / genug Bögen) -> Arbeiter helfen woanders
var limits := {}                   # 57. Chat, Gebäude-Menü: Gut -> Grenze („Fällen bis 80“), fehlt = aus (Lager voll)
var breed := true                  # Stall: Junge bekommen (Gebäude-Menü)
var path := ""                     # 26.12.: gewählter Weg der vierten Stufe ("a"/"b", BuildingData.PATHS)
var project := {}                  # laufender Ausbau, schon bezahlt: {do: up/way/floor/wing, secs, way, x, z, fx} …
var yard: Node3D = self            # … an diesem Teil wird gebaut (Haupthaus, Flügel oder der neue Flügel)
var _rise: Node3D                  # vierte Stufe, Flügel oder Geschoss wächst gerade aus dem Boden …
var _rise_secs := 1.0              # … so lange
var _rise_done: Callable           # … und dann
var prayed_day := 0                # 18.12.: Holzaltar – an diesem Tag hat der Held schon gebetet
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
var progress := 0.0                # Bauarbeit in Sekunden (fertig bei site_seconds)
var builders: Array = []           # Bewohner, die gerade hier bauen
var _site: Node3D                  # Gerüst und Bretterstapel der Baustelle
var _bar: Node3D                   # Fortschrittsbalken
const OUTPUT_MAX := 8.0            # mehr passt nicht neben das Gebäude – dann wird nicht weiter hergestellt
var _timer := 0.0
var shade := 0.0                   # s: so lange arbeitet ein Schatten aus dem Dorffeuer hier (hearth_runes.gd) …
var shade_power := 1.0             # … mit so viel Arbeitskraft
var _label: Label3D               # Name (weiß) – darunter _sub mit den Einzelheiten (kleiner, gedämpft)
var _sub: Label3D
var _house: Node3D
var _plot: MeshInstance3D
# --- Farm: Hof in der Mitte, das Getreide wächst frei darum herum (30.12.), je Stufe BEDS Beete mehr (farming.bed_angle).
# Jedes Beet: 0 = leer (wird gesät), 1 = wächst (cell_t Sekunden), 2 = reif (wartet auf Ernte).
# Kein Saatgut: die Farm behält selbst, was sie zum Säen braucht, und liefert Getreide direkt.
const BEDS := 8
const WING_BEDS := 16              # … und je Flügel (ein zweiter Hof mit eigenem Feld)
var _sails: Node3D                 # Bäckerei mit Mühle: Flügel drehen sich
# --- Ställe (Etappe 7 der Mauer): Tiere wohnen hier und geben Milch, Eier, Stoff, Fleisch und Häute.
var animals := {}                  # Art -> Anzahl, die hier wohnen (verteilt die Festung, siehe fortress.livestock.house_animals())
var _herd: Node3D                  # die sichtbaren Tiere im Pferch
var _rest_why := ""                # Werkstätten (Etappe 8): warum sie gerade ruhen
var lacking: Array[String] = []    # 18.12.: Engpass – diese Zutaten fehlen (Symbol über dem Dach, _show_wares)

## Teilsysteme (20.12. aus dieser Datei ausgelagert, je eigene Datei building_*.gd; Daten der Arten: BuildingData):
var modeler := BuildingModel.new(self)      # baut das 3D-Modell (Klötze oder Bild, Ausstattung, Ställe, Mühle)
var signs := BuildingSigns.new(self)        # Schild über dem Gebäude, Engpass- und Waren-Symbole
var staff := BuildingStaff.new(self)        # Rollen, Arbeits- und Sitzplätze
var farming := BuildingFarming.new(self)    # Beete der Farm, Tiere im Stall

## Rezept dieses Gebäudes gerade jetzt (Schmiede: siehe forge_job).
func my_recipe() -> Dictionary:
	if has_mill():
		# 29. Chat: Bäckerei mit Mühle – die Mühle mahlt Getreide zu Mehl (am Gebäude), gebacken wird aus Mehl
		return {"in": {"mehl": Config.mill_bake_flour, "holz": Config.bakery_wood}, "out": "brot",
				"n": Config.mill_bread, "secs": Config.mill_bake_seconds}
	var fort := get_parent()
	if kind == "mine" and level >= 2 and fort and fort.has_method("amount"):
		# 19.12. (Max): Rennofen ab Stufe 2 statt eigener Schmelze – mit Holzkohle wird aus dem Erz gleich Eisen.
		# Liegt Erz im Lager (Herkunft, Händler, Held), wird das zuerst verhüttet, sonst das frisch gegrabene.
		if maxf(fort.amount("holzkohle") - _coal_kept(fort), 0.0) + input.get("holzkohle", 0.0) >= Config.smelter_coal:
			if fort.amount("eisenerz") + input.get("eisenerz", 0.0) >= Config.smelter_ore:
				return {"in": {"eisenerz": Config.smelter_ore, "holzkohle": Config.smelter_coal}, "out": "eisen", "n": 1,
						"secs": Config.smelter_seconds}
			return {"in": {"holzkohle": Config.smelter_coal}, "out": "eisen", "n": 1,
					"secs": Config.smelter_seconds + Config.mine_seconds * Config.smelter_ore}
	if kind == "ashcatcher" and fort and fort.ash_rain():
		return {"in": {}, "out": "asche", "n": roundi(Config.ashcatch_ash * Config.rain_catch), "secs": Config.ashcatch_seconds}
	return BuildingData.recipe(kind)


## So viel Holzkohle im Lager lässt der Rennofen liegen: Hat das Tor sein Eisen, die, die es selbst noch braucht.
func _coal_kept(fort: Node) -> float:
	if not fort.council.saves("holzkohle"):
		return 0.0
	var gate: Dictionary = Defense.GATE_COSTS[fort.defense.gate_level() + 1]
	return gate["holzkohle"] if fort.amount("eisen") >= gate["eisen"] else 0.0


## Rennofen ohne Holzkohle: Er gräbt nur noch Erz, bis Config.ore_stock im Lager liegt, dann ruht er.
func coal_short() -> bool:
	return kind == "mine" and level >= 2 and my_recipe()["out"] == "eisenerz" \
			and input.get("holzkohle", 0.0) + incoming.get("holzkohle", 0.0) < Config.smelter_coal


func is_crafter() -> bool:
	return not BuildingData.recipe(kind).is_empty()


## 29. Chat (Wunsch Max): Die Bäckerei lässt sich mit einer Mühle ausbauen (Stufe 2): Getreide → Mehl → Brot.
func has_mill() -> bool:
	return kind == "bakery" and level >= 2


## Höchste Stufe: MAX_LEVEL, mit Wegen (BuildingData.PATHS) eine mehr.
func max_level() -> int:
	return MAX_LEVEL + int(BuildingData.PATHS.has(kind))


## 23. Chat (Wunsch Max): Die Werkstatt wird ab Stufe 2 zur Schmiede – dort entsteht alles an Waffen, Rüstung
## und Werkzeug (vorher eigenes Gebäude „Schmiede“; die Gerberei macht nur noch Leder).
func has_forge() -> bool:
	return kind == "workshop" and level >= 2


## Was schmiedet die Schmiede (Werkstatt ab Stufe 2) gerade? {} = nichts nötig – dann Bögen und Pfeile.
## Reihenfolge: bestellte Ausrüstung des Helden, Speere, Helme und Schilde der Wachen, Werkzeug.
func forge_job(fort: Node) -> Dictionary:
	if not has_forge() or not fort is Fortress:
		return {}
	var gsecs: float = Config.smithy_seconds * Config.gear_craft_factor
	var slot: String = fort.crafting.gear_next(self)
	if slot != "":
		return {"in": GearData.DEFS[slot]["in"], "out": "ruestung", "slot": slot, "n": 1, "secs": gsecs}
	if fort.council.saves("eisen") or (fort.crafting.wish_needs("eisen")
			and fort.amount("eisen") < fort.crafting.on_order("eisen") + 2):
		return {}   # Speere und Werkzeug warten, bis das Tor oder die Rüstung des Helden ihr Eisen haben
	if fort.amount("werkzeug") >= Config.smithy_spears_from_tools:
		if fort.defense.guards_need("speere", self) > 0:
			return {"in": {"eisen": 1, "holz": 1}, "out": "speere", "n": 1, "secs": Config.smithy_seconds}
		var wg: String = fort.crafting.watch_next(self)
		if wg != "":
			return {"in": GearData.WATCH[wg]["in"], "out": wg, "n": 1, "secs": gsecs}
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
	if level > MAX_LEVEL and path != "":
		return BuildingData.PATHS[kind][path][0]
	if grown() >= Config.great_from:
		return BuildingData.GREAT[kind]
	if is_inn():
		return "Tavern"
	if has_forge():
		return "Smithy"
	if has_mill():
		return "Bakery with Mill"
	if kind == "woodcutter" and level >= 3:
		return "Forester's Lodge"
	return BuildingData.NAMES[kind]


## Holzfällerhütte Stufe 3 = Försterei (pflanzt nach, Wunsch Max).
func replants() -> bool:
	return built and level >= 3 and kind == "woodcutter"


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


var faces := false                 # Tür nach +x (statt +z)
var door := Vector3.ZERO           # davor steht man (quarter.gd, nur Häuser, die zusammenwachsen)
var tower := Vector2.INF           # Ecke des Treppenturms, durch den man hineingeht, weil ein Nachbar die Tür verdeckt
var home: Hut                      # Wohnhaus: wer hier wohnt
var look: Node3D   # das Modell (Leuchtstellen an/aus: day_night.gd)


## Haupthaus und Flügel.
func parts() -> Array:
	return [self] + wings + ([yard] if yard != self and not yard in wings else [])


## Aufgestockte Geschosse am ganzen Betrieb.
func floor_sum() -> int:
	return wings.reduce(func(n, w): return n + w.floors, floors)


## So oft ist er über die Stufen hinaus gewachsen.
func grown() -> int:
	return wings.size() + floor_sum()


## So viel zählt er, wo die Stufe zählt (Lagerplatz, Gräber).
func levels() -> int:
	return level + grown()


## Wächst er noch über seine letzte Stufe hinaus?
func can_grow() -> bool:
	return built and not busy() and not kind in BuildingData.NO_GROWTH and (level >= MAX_LEVEL or BuildingData.is_outwork(kind))


## Was ein Flügel bringt.
func wing_text() -> String:
	match kind:
		"storehouse": return "+%d space for every good" % Config.storehouse_bonus
		"cemetery": return "+%d graves, +%d jobs" % [Config.cemetery_graves, Config.wing_jobs]
		"farm": return "A second field with %d beds, +%d jobs" % [WING_BEDS, Config.wing_jobs]
	return "+%d %s+%d jobs" % [stall_room(2), "places, ", Config.wing_jobs] if is_stall() else "+%d jobs" % Config.wing_jobs


## Was ein Geschoss bringt.
func floor_text() -> String:
	return "+%d space for every good" % Config.storehouse_bonus if kind == "storehouse" \
			else "+1 job, everyone works %d %% faster" % roundi(Config.floor_speed * 100)


## Hier kommt das nächste Geschoss hin: auf den niedrigsten Teil, das Haupthaus zuerst (null = keins mehr). Vor dem Feuer
## bleiben die Häuser niedrig.
func next_floor() -> Node3D:
	var best: Node3D = null
	for q in parts() if kind in BuildingData.LOW else []:
		if (q != self or kind in BuildingData.RAISES) and q.floors < Config.max_floors and BuildingData.tall(q.position) \
				and (best == null or q.floors < best.floors):
			best = q
	return best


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
	update_label()


## So viele Tiere passen in diesen Stall.
func stall_room(at_level := -1) -> int:
	var l := (level if at_level < 0 else at_level) + 2 * wings.size()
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


## Anzahl der Beete der Farm (Baustelle: die der Stufe 1).
func cell_count() -> int:
	return BEDS * maxi(level, 1) + WING_BEDS * wings.size()


## Grundfläche in m (x, z).
func footprint() -> Vector2:
	return BuildingData.footprint(kind, faces)


## Gesperrte Fläche (x0, z0, x1, z1) – Lage relativ zur Festung.
func rect() -> Array:
	return BuildingData.rect(position, footprint())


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
		output[g] = output.get(g, 0.0) + m + (staff._bonus(m) if hut_kind() != "" else 0)   # 56. Chat: Spalter, Sortierer
		if (replants() or staff.helper("regrow") > 0.0) and g == "holz":
			_replant(m)
		update_label()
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
		if not forest.plant_near(global_position, Config.hut_radius, maxf(staff.helper("regrow"), 1.0)):
			_plant_acc = 0.0           # kein Stumpf mehr in der Nähe
			break


## Freie Stellen im Hof rings um das Haus und seine Flügel (Setzlinge der Försterei, Pilzbeete).
func _yard_spots() -> Array:
	return parts().reduce(func(pts, q): return _spots_around(q, pts), []) if get_parent() is Fortress else []


func _spots_around(q: Node3D, pts: Array) -> Array:
	var f: Fortress = get_parent()
	var c := q.global_position
	var lo: Vector2 = Vector2(c.x, c.z) - q.footprint() / 2.0
	var hi: Vector2 = Vector2(c.x, c.z) + q.footprint() / 2.0
	if is_instance_valid(q.look):   # das Modell ist größer als die Grundfläche
		var bb: AABB = q.look.global_transform * (q.look.get_child(0) as MeshInstance3D).get_aabb()
		lo = Vector2(bb.position.x, bb.position.z)
		hi = Vector2(bb.end.x, bb.end.z)
	for k in 18:
		var p := Hex.spot(c, 20.0 * k + (10.0 if k % 2 else 0.0), 4.0 if k % 2 else 3.0)
		if p.x > lo.x - 0.3 and p.x < hi.x + 0.3 and p.z > lo.y + 0.8:
			continue                   # im Haus oder davor
		var o: Node3D = f.construction.hex_owner(Hex.center(p))
		if (o == null or o == q) and Lanes.dist(p.x, p.z) > 1.2 and Hex.on_side(c, p, 1.0) and f.construction.is_free_ground(p, 0.6) \
				and pts.all(func(x): return x.distance_to(p) > 1.4):
			pts.append(p)
	return pts


## Försterei (Wunsch Max, 13.12.): Baumplätze rund ums eigene Gebäude im Hof (yard_reach) – hinter und neben dem Haus,
## nicht davor (Arbeitsplatz, und zur Kamera hin würden sie es verdecken).
## Die Holzfäller bepflanzen sie zuerst (sie liegen am nächsten).
func _plant_grove() -> void:
	var forest := get_tree().get_first_node_in_group("forest")
	if forest:
		forest.add_spots(_yard_spots())


## Pilzzucht (23.12., Max): eigene Beete an der Sammlerhütte, gleich beim Bau voll; jede Stufe legt welche dazu.
var beds: Array = []


func bed_count(l: int) -> int:
	return Config.mushroom_beds + Config.mushroom_beds_level * (l - 1 + 2 * wings.size())


func _plant_beds() -> void:
	var spots := _yard_spots().filter(func(p): return beds.all(func(q): return q.global_position.distance_to(p) > 1.4))
	var n := mini(bed_count(level) - beds.size(), spots.size())
	for i in n:
		var bed := preload("res://scripts/resource_node.gd").new()
		add_child(bed)
		bed.global_position = spots[i * spots.size() / n]   # rundum verteilt
		beds.append(bed)
	get_tree().call_group("resources", "tend")


## Die Beete neu um das Haus verteilen (versetzt, neuer Flügel); wofür kein Platz ist, das fällt weg, bis der nächste Ausbau neue anlegt.
func _move_beds() -> void:
	var spots := _yard_spots()
	while beds.size() > spots.size():
		beds.pop_back().queue_free()
	for i in beds.size():
		beds[i].global_position = spots[i * spots.size() / beds.size()]


## Material für die Baustelle: Gut -> Menge.
func build_cost() -> Dictionary:
	if level > 0:
		return {}                  # Ausbau oder versetzt: alles Material ist schon da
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


## Arbeit bis zur Fertigstellung (s): je mehr Material, desto länger; Farm dazu umgraben je Beet.
func site_seconds() -> float:
	if not project.is_empty():
		return project["secs"]
	if level > 0:
		return Config.build_seconds * Config.move_share   # versetzt: nur wieder aufbauen
	return Construction.work_for(build_cost()) + (Config.field_plow_seconds * cell_count() if is_field() else 0.0)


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
	if built and project.is_empty():
		return false
	if materials_complete():
		return progress < site_seconds()
	return progress < site_seconds() * material_fraction() - 0.05


## Ein Bewohner baut: amount Sekunden Arbeit. true = fertig.
func add_work(amount: float) -> bool:
	if built and project.is_empty() or material_fraction() <= 0.0:
		return false
	progress = minf(progress + amount, site_seconds() * material_fraction())
	var now := Time.get_ticks_msec()
	if now - _hammer_ms > 1300:   # 21. Chat: auf der Baustelle wird gehämmert
		_hammer_ms = now
		Sfx.play_at("hammer", yard.global_position, 0.0, 0.15)
	update_label()
	return progress >= site_seconds() and materials_complete()


func can_improve() -> bool:
	if BuildingData.is_outwork(kind) or kind == "gatework" or kind == "stall":   # Stall: erst die Tiere wählen
		return false   # 23. Chat: Fischerhütte, Erzgrube haben feste Plätze – Verbessern brachte nichts
	return level < max_level() and not busy()   # 34. Chat (Max): jedes Gebäude im Dorf hat Stufen und füllt damit seine Wabe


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
			resting = (fort.wood >= fort.wood_cap() - 1 if not resting else fort.wood >= fort.wood_cap() * 0.85) \
					and get_tree().get_first_node_in_group("forest").marked.is_empty()   # der Dorfrat braucht einen Bauplatz frei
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
			resting = not farming.field_has_work()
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
		lacking.assign(["holzkohle"] if coal_short() else [])
	if resting != was or lacking != was_lack:
		update_label()
	return resting != was


## 57. Chat (Gebäude-Menü): das Gut, für das man eine Grenze setzen kann („" = keine). Werkstatt: eigene Ziele.
func limit_good() -> String:
	if kind == "workshop" or kind == "smithy" or kind == "pigsty":
		return ""
	if kind == "mine" and level >= 2:
		return "eisen"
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
		"farm": return "grain is ready" if farming._ripe_cells() > 0 else "grain is growing"
		"cattle", "pigsty", "henhouse", "sheepfold":
			var who: String = get_parent().livestock.searching(kind)
			return "no animals" if who == "" else "%s is out searching for %s" % [who, Livestock.SEARCH_NAMES[kind]]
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
		var stock: float = fort.spendable("wood") if g == "holz" else fort.amount(g)   # die Reserve fürs Feuer rührt niemand an
		if stock + input.get(g, 0.0) + incoming.get(g, 0.0) < r["in"][g]:
			missing.append(g)
	if coal_short() and fort.amount("eisenerz") >= Config.ore_stock:
		lacking.assign(["holzkohle"])
		return "charcoal is kept for the gate" if fort.amount("holzkohle") >= Config.smelter_coal else "Charcoal missing"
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
	var room: float = fort.transport.room_for(o)
	var enough := false
	# Ohne eigene Grenze ist bei good_cap Schluss, auch wenn mehr ins Lager passt: sonst wird alles Holz zu Kohle
	if o in Transport.WARES and not limits.has(o) and Config.good_cap < fort.good_cap():
		enough = room >= r["n"]
		room = minf(room, Config.good_cap - fort.amount(o))
	full = room < r["n"] if not resting else room < Config.good_cap * 0.15
	if full and enough:
		return "enough %s for now%s" % [Goods.name_of(o), " – raise the limit for more" if o == limit_good() else ""]
	return ("storage full (%s)%s" % [Goods.name_of(o), " – level 2 smelts it into iron" if kind == "mine" and level == 1 else ""]) if full else ""


func wanted_workers() -> int:
	return mini(wanted, capacity()) if built else 0


func capacity(at_level := -1) -> int:
	var n := main_places(at_level)
	return n + Config.wing_jobs * wings.size() + floor_sum() if n > 0 else 0


## Plätze im Haupthaus.
func main_places(at_level := -1) -> int:
	var l := mini(level if at_level < 0 else at_level, MAX_LEVEL)   # die vierte Stufe bringt eine Wirkung, keine Plätze
	if l <= 0 or not needs_worker():
		return 0
	if kind == "woodcutter" or kind == "gatherer":
		return l + 1   # Stufe 1: 2 Arbeiter, jede Stufe einer mehr
	if is_field():
		return clampi(ceili(float(BEDS * l) / maxf(Config.field_cells_per_farmer, 1)), 1, 4)
	if is_stall():
		return mini(l, BuildingStaff.ROLES[kind].size() + 1)   # 56. Chat: Stufe 2 Melker o. ä., Stufe 3 Schlachter
	if kind == "infirmary":
		return Config.healer_places * l
	if kind == "fisherhut":
		return Config.fisherhut_places
	return 1 if kind == "cemetery" else l


## Beschreibung der Stufe l (für den Bau-/Verbessern-Knopf).
func description(l := 1) -> String:
	if l > MAX_LEVEL and path != "":
		return BuildingData.path_text(kind, path)
	match kind:
		"storehouse": return "+%d space for wood, food, stone and every other good" % (Config.storehouse_bonus * (l + grown()))
		"farm": return "grain around the farmhouse (%d beds), %s – sow, wait about 2 days, then reap everything at once: %d grain per bed" % [
				BEDS * l, _places(l), Config.field_yield]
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
		"fisherhut": return "by the brook: %s, 1 fish each every %d s – only by day" % [_places(l),
				roundi(Config.fisherhut_seconds / (Config.fisherhut_camp if Hex.is_inside(position) else 1.0))]
		"herbgarden": return "%s, %d healing herbs each every %d s%s" % [_places(l), Config.herbgarden_herbs, int(Config.herbgarden_seconds),
				"; fruit trees: every second harvest is %d fruit" % Config.orchard_fruit if l >= 2 else ". Level 2: fruit trees (orchard)"]
		"ashcatcher": return "%s, %d ash each every %d s – %d× during ash rain. Ash buys shapes for your attacks or remains as a legacy at the end of the run" % [
				_places(l), Config.ashcatch_ash, int(Config.ashcatch_seconds), roundi(Config.rain_catch)]
		"cemetery": return "Room for %d graves – grief fades faster, mourners visit the grave. 1 gravedigger: buries the dead (funeral) and tends the graves" % (Config.cemetery_graves * (l + grown()))
		"infirmary": return "%d healers: learn healing here, then heal residents and guards in the village (%d health every %d s)" % [
				Config.healer_places * l, int(Config.healer_amount), int(Config.healer_interval)]
		"festground": return "The village celebrates here: hold a village feast in the Storage menu (mood +%d for %s days)" % [
				int(Config.feast_mood), str(Config.feast_days)]
		"sheepfold": return "Room for %d sheep – %.1f cloth per sheep a day (from the wool); surplus ones are slaughtered" % [
				stall_room(l), Config.wool_per_sheep]
		"altar": return "The hero prays here once a day: madness −%d (kneel %d s). Keeps relics (each: madness −%d every morning)%s" % [
				int(Config.altar_madness[clampi(l, 1, 3) - 1]), int(Config.pray_seconds), int(Config.relic_madness),
				". Residents who hear the mushrooms pray here once a day: their madness −%d" % int(Config.altar_resident[clampi(l, 1, 3) - 1])
				+ ("" if l < 2 else ". Mood +%d for everyone, grief fades twice as fast" % int(Config.church_mood + 2.0 * (l - 2)))]
		"mine":
			if l >= 2:
				return "Bloomery: %s – with %d charcoal the ore is smelted straight into 1 iron (every %d s); without charcoal 1 iron ore every %d s" % [
						_places(l), Config.smelter_coal, int(Config.smelter_seconds + Config.mine_seconds * Config.smelter_ore), int(Config.mine_seconds)]
			return "%s, 1 iron ore each every %d s (from the rock below the wall). Level 2: Bloomery (iron)" % [_places(l), int(Config.mine_seconds)]
		"house": return "Home for %d residents%s" % [Config.hut_places * mini(l, 2),
				" – timber-framed: nicer living (mood +%d)" % int(Config.timber_mood) if l >= MAX_LEVEL else ""]
		"kitchen":
			if l >= 2:
				return "Tavern: %s cook porridge and brew ale (every third batch, while there are fewer than %d), residents eat here – 1 food satisfies +%d %%, mood +%d" % [
						_places(l), int(Config.inn_beer_stock), roundi(Config.tavern_satiety_per_level * (l - 1) * 100), roundi(Config.tavern_mood * (l - 1))]
			return "%s, %d porridge each every %d s from 1 grain (raw grain isn't edible)" % [_places(l), Config.kitchen_porridge, int(Config.kitchen_seconds)]
		"woodcutter":
			if l >= 3:
				return "Forester's Lodge: %s – fell trees and replant (1 sapling per %d wood, regrows in %d s)" % [
						_places(l), Config.replant_wood, roundi(Config.tree_regrow)]
			return "%s – fell trees up to %d m around the hut (only behind the wall)" % [_places(l), int(Config.hut_radius)]
		"gatherer":
			return "%s – %d mushroom beds at the hut, a new mushroom every %d s in each. Steady, but little – and whoever eats almost nothing else goes mad. Wild patches up to %d m away grow just as steadily" % [
					_places(l), bed_count(l), int(Config.mushroom_bed_seconds), int(Config.hut_radius)]
		"workshop":
			var bows := "%s, 1 bow each every %d s (%d wood) or %d arrows every %d s (1 wood)" % [_places(l),
				int(Config.bow_craft_seconds), Config.bow_wood_cost, Config.arrows_per_wood, int(Config.arrow_craft_seconds)]
			if l >= 2:
				return "Smithy: " + bows + " – plus tools (1 iron + %d charcoal), spears, lanterns, gear for hero and guards" % Config.smithy_coal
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
		farming._init_cells()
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
	update_label()


## Gleiche Schnittstelle wie Hütte, Pfeilhaufen und Ausrüstung am Boden (Träger, Spielstand, Maus).
func update_label() -> void:
	signs.update_label()


func set_hover(on: bool) -> void:
	signs.set_hover(on)


## Bauen bzw. eine Stufe verbessern (Kosten zieht die Festung ab).
func improve() -> void:
	if level == 0:
		input.clear()
		incoming.clear()
		_clear_site()
	level += 1
	built = true
	if level > MAX_LEVEL and path != "" and get_parent() is Fortress:
		get_parent().ways[kind + "_" + path] = self
	Sfx.play_at("gate", global_position, 0.0, 0.0)
	if is_field():
		farming._init_cells()
	modeler._build_house()   # 34. Chat: jede Stufe baut die Wabe neu auf – mit allem, was dazukommt
	modeler._make_herd()
	if get_parent() is Fortress:
		get_parent().construction._update_solid()   # gleich mit den Nachbarn zusammenwachsen
		if kind == "house":
			get_parent().life.open_home(self)
	if replants():
		_plant_grove()
	if kind == "gatherer":
		_plant_beds()
	update_label()


func _clear_site() -> void:
	if _site:
		_site.queue_free()
		_bar.queue_free()
		_site = null
		_bar = null
	for w in builders:
		if is_instance_valid(w) and w.has_method("accomplish"):
			w.accomplish(Config.pride_built)   # 24. Chat: geschafft – die Baustelle steht
	builders.clear()


## 30.12. (Max): versetzen. Das Haus wird abgebaut und steht hier (position, faces) als Baustelle, bis es wieder aufgebaut
## ist (settle). Stufe, Vorrat, Bewohner, Beete und Einstellungen bleiben.
func take_down() -> void:
	built = false
	progress = 0.0
	resting = false
	lacking.clear()
	last_workers = workers.duplicate()
	Lights.unregister_occluder(self)
	Lights.register_occluder(self)
	if has_meta("night_lamp"):
		var lamp: Node3D = get_meta("night_lamp")
		Lights.glows.erase(lamp)
		tree_exiting.disconnect(lamp.queue_free)
		lamp.queue_free()
		remove_meta("night_lamp")
	if is_instance_valid(look):
		LookProp.set_lit(look, false)
	(_plot.mesh as PlaneMesh).size = footprint() + Vector2(0.6, 0.6)
	modeler._build_house()         # steht kurz am neuen Platz, damit Beete und Garten ihre Stelle finden
	_move_beds()
	if home:
		home.place_garden()
	_house.queue_free()
	_house = null
	look = null
	_sails = null
	for w in wings:
		w.clear()
	for h in herds():
		h.visible = false
	for c in farming.crops:
		c.visible = false
	_plot.visible = true
	modeler._make_site()
	get_parent().construction._update_solid()
	update_label()


## Versetztes Gebäude steht wieder.
func settle() -> void:
	_clear_site()
	built = true
	progress = 0.0
	Sfx.play_at("gate", global_position, 0.0, 0.0)
	modeler._build_house()
	for w in wings:
		w.build()
	modeler._make_herd()
	for h in herds():
		h.visible = true
	get_parent().construction._update_solid()
	if replants():
		_plant_grove()
	update_label()


## Die sichtbaren Tiere: am Stall und an seinen Flügeln.
func herds() -> Array:
	return ([_herd] + wings.map(func(w): return w.herd)).filter(is_instance_valid)


## Ausbauen ist Bauarbeit (2.1.2027, Max: „Die Gebäude werden Instant fertig“): Gerüst, Balken, Bauleute wie an einer
## Baustelle. Das Gebäude arbeitet dabei weiter, was neu ist, gibt es erst am Ende (finish).
func begin(p: Dictionary, done := 0.0) -> void:
	project = p
	progress = done
	if p["do"] == "wing":
		yard = Wing.new(self, Vector3(p["x"], 0, p["z"]), p["fx"], 0)
		get_parent().add_child(yard)
	elif p["do"] == "floor":
		yard = next_floor()
	modeler._make_site()
	update_label()


## Die Arbeit ist getan.
func finish() -> void:
	var p := project
	var at := yard
	project = {}
	yard = self
	progress = 0.0
	_clear_site()
	match p["do"]:
		"up": improve()
		"way": ascend(p["way"])
		"floor": add_floor(at)
		"wing": add_wing(at)


func busy() -> bool:
	return _rise != null or not project.is_empty()


## Neuer Flügel; now = steht sofort (Spielstand), sonst wächst er aus dem Boden.
func add_wing(w: Wing, now := false) -> void:
	if not w.is_inside_tree():
		get_parent().add_child(w)
	wings.append(w)
	var done := func():
		w.build()
		if is_field():
			farming._init_cells()
			modeler._build_fields()
		if kind == "gatherer":
			_move_beds()
			_plant_beds()
		if replants():
			_plant_grove()
		modeler._make_herd()
		get_parent().construction._update_solid()
		update_label()
	if now:
		done.call()
	else:
		_raise(w, w.look_file(), Config.grow_seconds, done)


## Ein Geschoss mehr auf dem Teil q (next_floor).
func add_floor(q: Node3D) -> void:
	q.floors += 1
	_raise(q, modeler.file() if q == self else q.look_file(), Config.grow_seconds, func():
		if q == self:
			modeler._build_house()
		else:
			q.build()
		get_parent().construction._update_solid()
		update_label())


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
## Farm: am ersten Beet (jeder Bauer hat sein eigenes, farming.spot).
func work_spot() -> Vector3:
	if is_field() and built and cell_count() > 0:
		return global_position + farming._cell_local(0)
	return staff.work_spot_front()


func set_workers(list: Array[Node3D]) -> void:
	workers = list
	update_label()


## Stellt es Durchgang für Durchgang etwas her (Werkstätten, Kochstelle)?
func has_craft() -> bool:
	return kind in ["kitchen", "workshop"] or is_crafter()


## Das Dorffeuer schließt die Arbeit hier sofort ab: so viele Durchgänge, soweit Zutaten und Platz reichen.
func hurry(rounds: float) -> void:
	var secs: float = Config.kitchen_seconds if kind == "kitchen" \
			else Config.arrow_craft_seconds if kind == "workshop" else my_recipe()["secs"]
	_timer += secs * rounds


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
	if not built or workers.is_empty() and shade <= 0.0:
		staff._roles_on = []
		return out
	var work := shade_power if shade > 0.0 else 0.0   # Arbeitskraft: jeder Bewohner nach Stimmung, Fleiß und Übung
	shade -= dt * Config.work_share
	var cat := skill_cat()
	staff._roles_on = []
	var mains := 0
	var crew := []                 # Farm: [Bauer, Arbeitskraft]
	for i in workers.size():
		var w: Node3D = workers[i]
		if BuildingData.is_outwork(kind) and not (is_instance_valid(w) and w.fight.is_on_watch()):
			continue   # 22. Chat: es zählt nur, wer wirklich am Bach steht
		if is_instance_valid(w) and not w.haul.is_carrying() and not w.on_break and w.on_shift():   # wer trägt, Pause oder frei hat, arbeitet nicht
			# 56. Chat: die ersten (Platz 1–2) machen die Hauptarbeit, die übrigen ihre Helfer-Rolle (wirkt über helper()).
			# Fehlt einer der Ersten (Pause, Nachtschicht …), rückt der Nächste in die Hauptarbeit nach.
			var r := staff._role(i) if mains >= staff._mains() else []
			if r.is_empty():
				mains += 1
				work += w.efficiency() * w.skill_factor(cat)
				crew.append([w, w.efficiency() * w.skill_factor(cat)])
			else:
				staff._roles_on.append(r)
				if r[1] == "learn":
					work += 0.5 * w.efficiency() * w.skill_factor(cat)
			w.train(cat, dt * Config.work_share * (staff.helper("learn") if r.size() > 0 and r[1] == "learn" else 1.0))
	work *= (1.0 + staff.helper("speed")) * (1.0 + Config.floor_speed * floor_sum())
	match kind:
		"cemetery":
			_burial_work(dt * work)
		"farm":
			out["made"] = farming._field_work(dt, crew)
		"fisherhut":
			out["made"] = _produce("fisch", dt * work * (Config.fisherhut_camp if Hex.is_inside(position) else 1.0), Config.fisherhut_seconds)
			if out["made"] > 0:
				Sfx.play_at("splash", global_position + Vector3(1.5, 0, 0), 0.0, 0.12)
		"cattle", "pigsty", "henhouse", "sheepfold":   # 32. Chat: Schafstall fehlte hier seit dem 28. Chat (kein Stoff)
			farming._stall_work(dt * work)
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
			# Brei kochen: 1 Getreide (vom Träger gebracht) -> kitchen_porridge Brei in den Abhol-Puffer.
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
				output[o] = output.get(o, 0.0) + (Config.inn_brew_beer if brew else float(Config.kitchen_porridge))
				_turn = 0 if brew else _turn + 1
				out["made"] += 1
				update_label()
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
			input[g] -= r["in"][g] * (1.0 - staff.helper("save") if g == "holz" else 1.0)   # 56. Chat: Heizer, Meilerwächter
		output[o] = output.get(o, 0.0) + r["n"] + staff._bonus(r["n"])
		made += r["n"]
		if has_forge():
			Sfx.play_at("anvil", global_position, 0.0, 0.1)   # 25. Chat: ein Stück ist fertig geschmiedet
		if o == "ruestung":
			get_parent().crafting.gear_crafted(r["slot"])   # Ausrüstung: dieses Teil ist fertig
			break
		if GearData.WATCH.has(o):
			break
	if made > 0:
		update_label()
		if o == "fisch":
			Sfx.play_at("splash", global_position, 0.0, 0.12)   # 22. Chat: Fischer fängt einen Fisch
	return made


var _turn := 0                     # Wirtshaus: Gänge seit dem letzten Brauen · Kräutergarten: Ernten (gerade = Kräuter)


## Mühle (29. Chat): mahlt das gebrachte Getreide am Gebäude zu Mehl – läuft von selbst (Wind), solange die
## Bäckerei arbeitet. Höchstens Mehl für 3 Backgänge auf Vorrat.
var _mill_t := 0.0


func _mill_step(dt: float) -> void:
	if input.get("getreide", 0.0) < 1.0 or input.get("mehl", 0.0) >= Config.mill_bake_flour * _rounds():
		_mill_t = 0.0
		return
	_mill_t += dt * maxf(staff.helper("mill"), 1.0) * (1.0 + 0.5 * grown())   # 56. Chat: Müller
	while _mill_t >= Config.mill_seconds and input.get("getreide", 0.0) >= 1.0:
		_mill_t -= Config.mill_seconds
		input["getreide"] -= 1.0
		input["mehl"] = input.get("mehl", 0.0) + 1.0
		update_label()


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
		update_label()
	return made


## So viel darf am Gebäude liegen, bevor es wartet. Farm: die Ernte von vier Beeten (mindestens).
func output_cap() -> float:
	if is_field():
		return maxf(OUTPUT_MAX, 4.0 * Config.field_yield) * (1.0 + 0.5 * wings.size())
	return OUTPUT_MAX * (1.0 + 0.25 * grown())


## Für so viele Durchgänge liegen Zutaten bereit: drei, im großen Betrieb einer je Arbeiter.
func _rounds() -> float:
	return maxf(3.0, workers.size())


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
	if kind == "mine" and level >= 2:
		return ["eisenerz", "holzkohle"]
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
		var jobs := 2.0 if fj.get("out", "") in ["speere", "werkzeug"] else 1.0   # Ausrüstung: nur für dieses eine Stück
		var need := maxf(per * jobs - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)
		if g == "holz":
			need = maxf(need, input_wanted())
		return need
	if not is_crafter():
		return input_wanted() if g == input_good() else 0.0
	if kind == "mine" and g == "holzkohle":   # auch wenn er gerade ohne Kohle ruht: der Köhler bringt sie ihm
		if not built or wanted == 0 or _limit_hit:
			return 0.0
		var kept := _coal_kept(get_parent())
		var left: float = maxf(Config.smelter_coal * _rounds() - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)
		return left if kept == 0.0 else clampf(get_parent().amount(g) - kept, 0.0, left)
	if not built or resting or workers.is_empty():
		return 0.0
	if has_mill() and g == "getreide":   # Getreide für die Mühle: Vorrat für 3 Backgänge (Mehl zählt mit)
		return maxf(Config.mill_bake_flour * _rounds() - input.get("getreide", 0.0) - input.get("mehl", 0.0)
				- incoming.get("getreide", 0.0), 0.0)
	var per: float = my_recipe()["in"].get(g, 0)
	return maxf(per * _rounds() - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)   # Vorrat für _rounds Durchgänge


## Wie viel soll vorrätig sein? Werkstatt: Holz für zwei Bögen · Kochstelle: Getreide für 6 Brei.
func input_wanted() -> float:
	var g := input_good()
	if g == "" or not built or resting or workers.is_empty():
		return 0.0
	var want := (Config.bow_wood_cost * 2.0 if kind == "workshop" else 6.0) * _rounds() / 3.0
	return maxf(want - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)


## Abholen/Abliefern am Feld: am Rand, Richtung Feuer.
func drop_spot(rng: RandomNumberGenerator) -> Vector3:
	return staff.work_spot_front() + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))


## Vierte Stufe: das neue Haus schiebt sich aus dem Boden durch das alte, am Ende schlägt die Glocke.
func ascend(way: String) -> void:
	path = way
	_raise(self, BuildingData.look_file(kind, MAX_LEVEL + 1, path), Config.path_seconds, func():
		improve()
		Sfx.play("bell")
		Lights.cold_flash(global_position, 7.0, AshFx.EMBER, 2.0)
		get_parent().message.emit("%s stands. There is no way back" % display_name()))


## Das neue Modell von q (Haupthaus oder Flügel) schiebt sich in secs aus dem Boden, dann done.
func _raise(q: Node3D, file: String, secs: float, done: Callable) -> void:
	_rise = LookProp.building(file, q.faces)
	q.add_child(_rise)
	_rise_secs = secs
	_rise_done = done
	_timer_rise = 0.0


var _timer_rise := 0.0


func _rise_step(delta: float) -> void:
	var was := _timer_rise
	_timer_rise += delta
	var k := minf(_timer_rise / _rise_secs, 1.0)
	_rise.position = Vector3(sin(_timer_rise * 37.0) * 0.025, -7.0 * (1.0 - k) * (1.0 - k * 0.4), 0)
	if floorf(was / 0.45) != floorf(_timer_rise / 0.45):
		var a := randf() * TAU
		ImpactFx.dust(get_parent(), _rise.global_position * Vector3(1, 0, 1) + Vector3(cos(a), 0, sin(a)) * randf_range(1.5, 3.0), Vector3.UP)
		get_tree().call_group("camera", "impact", 0.05)
		Sfx.play_at("slam", global_position, -14.0, 0.2)
	if k < 1.0:
		return
	_rise.queue_free()
	_rise = null
	_rise_done.call()


func _process(delta: float) -> void:
	if _rise:
		_rise_step(delta)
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


## Wo stehen die Fischer? Nebeneinander am Steg.
func outwork_spot(r: Node3D) -> Vector3:
	var i := maxi(workers.find(r), 0)
	if i >= main_places() and not wings.is_empty():
		i -= main_places()
		return wings[i / Config.wing_jobs % wings.size()].position - position + Vector3(1.6 + 0.4 * (i % Config.wing_jobs), 0, 0.3 - 0.6 * (i % Config.wing_jobs))
	return Vector3(1.6 + 0.4 * i, 0, 0.3 - 0.6 * i)
