## Daten der Gebäudearten (aus building.gd ausgelagert, 20.12.): Namen, Rezepte, Waren, Baukosten, Bilddateien,
## Fläche und Waben eines Gebäudes. Nur Konstanten und statische Funktionen.
class_name BuildingData
extends RefCounted

## Vierte Stufe (26.12.): je Gebäude zwei Wege, a hell, b dunkel (Aussehen: tools/look/aschenbau.gd, <art>_4a/_4b).
## Wirkung über Fortress.way("altar_a") usw.
const PATHS := {
	"infirmary": {"a": ["Mercy Ward", "Up to %d people a day survive their death and spend a day in bed"],
		"b": ["House of the Risen", "The fallen rise at once and fight for you until morning, and so do two of the enemies you slay. Then they are ash, and the village grieves harder"]},
	"altar": {"a": ["Chapel of Dawn", "At night madness fades for everyone, and your lantern reaches %d %% further"],
		"b": ["Black Chapel", "+1 %% damage for every %d madness. The altar no longer calms you"]},
	"workshop": {"a": ["Iron Guard", "%d residents in heavy plate hold the ground outside the gate during sieges"],
		"b": ["Ember Arsenal", "The village shoots burning arrows. Whatever dies burning bursts and sets the next ones alight"]},
	"storehouse": {"a": ["The Runners' Yard", "Every load your people set down readies your dash, and your dash leaves a line that cuts when you stand still. During sieges runners bring arrows to the gate"]}}


static func path_text(kind: String, way: String) -> String:
	var n: Variant = {"infirmary_a": Config.ward_saves, "altar_a": roundi((Config.dawn_light - 1.0) * 100),
			"altar_b": roundi(0.01 / Config.black_damage), "workshop_a": Config.iron_guards}.get(kind + "_" + way)
	var t: String = PATHS[kind][way][1]
	return t % n if n != null else t


## Welche Tiere in welchen Stall gehören
const STALL_OF := {"ochse": "cattle", "kuh": "cattle", "schwein": "pigsty", "huhn": "henhouse", "schaf": "sheepfold"}


## 16.12. (Max): Im Baumenü gibt es nur noch „Stall“ (kind "stall"); fertig gebaut wählt man im Gebäude-Menü die Tiere,
## dann wird er zu einem dieser Ställe.
const STALLS := ["henhouse", "pigsty", "sheepfold", "cattle"]

const NAMES := {"farm": "Farm", "house": "House",
		"kitchen": "Cookfire", "woodcutter": "Woodcutter's Hut", "gatherer": "Gatherer's Hut",
		"storehouse": "Storehouse",
		"stall": "Stall", "cattle": "Cattle Barn", "pigsty": "Pigsty", "henhouse": "Henhouse", "sheepfold": "Sheepfold",
		"workshop": "Workshop",
		"bakery": "Bakery", "sawmill": "Carpentry", "charcoal": "Charcoal Pit", "mine": "Iron Mine",
		"smithy": "Smithy",
		"quarry": "Quarry",
		"gatework": "Gate Reinforcement",
		"festground": "Feast Ground",
		"herbgarden": "Herb Garden", "ashcatcher": "Ashcatcher",
		"cemetery": "Graveyard", "infirmary": "Infirmary",
		"fisherhut": "Fisher's Hut", "altar": "Wooden Altar"}


## Zeichen im Dorf (ui/village_signs.gd): Bild und Aufgabe (0 Nahrung, 1 Handwerk, 2 Heilung und Glaube). Wohnhäuser haben keins.
const SIGNS := {"kitchen": ["waren/brei", 0], "farm": ["waren/getreide", 0], "gatherer": ["waren/pilze", 0], "bakery": ["waren/brot", 0],
		"fisherhut": ["waren/fisch", 0], "stall": ["symbole/breed", 0], "cattle": ["waren/milch", 0], "pigsty": ["waren/fleisch", 0],
		"henhouse": ["waren/eier", 0], "sheepfold": ["waren/stoff", 0], "festground": ["waren/bier", 0],
		"woodcutter": ["waren/holz", 1], "workshop": ["waren/boegen", 1], "smithy": ["waren/werkzeug", 1], "storehouse": ["symbole/storage", 1],
		"quarry": ["waren/stein", 1], "sawmill": ["waren/bretter", 1], "charcoal": ["waren/holzkohle", 1], "mine": ["waren/eisenerz", 1],
		"ashcatcher": ["waren/asche", 1], "infirmary": ["waren/heilkraeuter", 2], "herbgarden": ["waren/obst", 2],
		"altar": ["symbole/altar", 2], "cemetery": ["symbole/grave", 2]}
const SIGN_COLORS := [["Food", Color(0.86, 0.67, 0.36)], ["Crafts", Color(0.78, 0.36, 0.25)], ["Care and faith", Color(0.45, 0.68, 0.6)]]


## 22. Chat: Arbeitsstellen am Bach – die Arbeiter gehen bei Tag ans Wasser (wie die Turmwachen), im Lager oder draußen.
const OUTWORK := ["fisherhut"]


## Arbeitet man dort am Bach (Fischerhütte)?
static func is_outwork(k: String) -> bool:
	return OUTWORK.has(k)


## Werkstätten der Stufen 4–5 (Etappe 8 der Mauer): Rezept = Zutaten (Träger bringen sie vom Lagerplatz)
## -> Ware (liegt am Gebäude, bis ein Träger sie abholt). Die Mine braucht keine Zutaten.
## Das Backhaus hat eine Handmühle (Entscheidung Max): es backt direkt aus Getreide.
static func recipe(k: String) -> Dictionary:
	match k:
		"bakery": return {"in": {"getreide": Config.bakery_grain, "holz": Config.bakery_wood}, "out": "brot",
				"n": Config.bakery_bread, "secs": Config.bakery_seconds}
		"sawmill": return {"in": {"holz": 1}, "out": "bretter", "n": Config.sawmill_boards, "secs": Config.sawmill_seconds}
		"charcoal": return {"in": {"holz": Config.charcoal_wood}, "out": "holzkohle", "n": Config.charcoal_out,
				"secs": Config.charcoal_seconds}
		"mine": return {"in": {}, "out": "eisenerz", "n": 1, "secs": Config.mine_seconds}
		"smithy": return {"in": {"eisen": 1, "holzkohle": Config.smithy_coal}, "out": "werkzeug", "n": 1,
				"secs": Config.smithy_seconds}
		# Stufe 7
		"quarry": return {"in": {}, "out": "stein", "n": 1, "secs": Config.quarry_seconds}
		# Stufe 8 (Etappe 10): Vollversorgt
		# Kräutergarten: Heilkräuter für die Heilerstube (28. Chat: Alchemist und Tränke entfernt)
		"herbgarden": return {"in": {}, "out": "heilkraeuter", "n": Config.herbgarden_herbs, "secs": Config.herbgarden_seconds}
		# 16.12. (Idee Max): Aschefänger – im Ascheregen mehr (my_recipe)
		"ashcatcher": return {"in": {}, "out": "asche", "n": Config.ashcatch_ash, "secs": Config.ashcatch_seconds}
	return {}


## Wohnhaus (30.12., Max: einzeln setzbar): Stufe 2 ein Geschoss mehr, Stufe 3 Fachwerk (Stimmung +). Je Geschoss Platz für
## Config.hut_places Bewohner. Wer darin wohnt, merkt sich hut.gd (fortress.huts), angelegt von fortress.life.open_home().
static func is_house(k: String) -> bool:
	return k == "house"


## „2 Getreide + 1 Holz → 3 Brot“
static func recipe_text(k: String) -> String:
	var r := recipe(k)
	var parts := []
	for g in r["in"]:
		parts.append("%d %s" % [r["in"][g], Goods.name_of(g)])
	return ("%s → " % (" or ".join(parts) if r.get("any", false) else " + ".join(parts)) if not parts.is_empty() else "") \
			+ "%d %s" % [r["n"], Goods.name_of(r["out"])]


## Was diese Gebäudeart herstellt bzw. was Träger an ihr abholen (für die Nachbarschafts-Anzeige beim Bauen).
static func kind_outputs(k: String) -> Array:
	var r := recipe(k)
	if not r.is_empty():
		return {"smithy": ["ruestung", "speere", "wachhelm", "schild", r["out"]], "mine": ["eisenerz", "eisen"]}.get(k, [r["out"]])
	return {"woodcutter": ["holz"], "gatherer": ["pilze"],
			"farm": ["getreide"], "kitchen": ["brei", "bier"], "fisherhut": ["fisch"],
			"cattle": ["milch", "fleisch", "haeute", "leder"], "pigsty": ["fleisch", "haeute", "leder"], "henhouse": ["eier"],
			"sheepfold": ["stoff"]}.get(k, [])


## Was diese Gebäudeart verarbeitet (Zutaten, Saatgut). 28. Chat: Tiere brauchen kein Futter mehr, kein Mist.
static func kind_inputs(k: String) -> Array:
	var r := recipe(k)
	var out: Array = r["in"].keys() if not r.is_empty() else []
	var g: String = {"workshop": "holz", "kitchen": "getreide"}.get(k, "")
	if g != "":
		out.append(g)
	return out


## Gebäude mit Modell je Stufe (tools/look/aschenbau.gd → assets/look/3d/<name>[_flach][_<stufe>]). Front nach +z, gespiegelt nach +x, je nachdem, was näher zum Feuer zeigt.
const LOOK_3D := {"kitchen": "kochstelle", "woodcutter": "holzfaeller", "gatherer": "sammler", "storehouse": "vorratslager",
		"bakery": "baeckerei", "infirmary": "heilerstube", "herbgarden": "kraeutergarten", "workshop": "werkstatt",
		"sawmill": "zimmerei", "mine": "eisenmine", "charcoal": "koehlerei", "festground": "festplatz",
		"stall": "stall", "sheepfold": "schafstall", "pigsty": "schweinestall", "cattle": "rinderstall", "henhouse": "huehnerstall",
		"farm": "hof", "quarry": "steinbruch", "house": "wohnhaus", "altar": "altar", "fisherhut": "fischerhuette",
		"ashcatcher": "aschefaenger", "cemetery": "friedhof"}


## Diese Arten stehen immer mit dem Rücken an der Mauer (30.12.): nie gedreht, beim Setzen rasten sie dort ein.
const AT_WALL := ["mine", "quarry"]


## Zeigt das Modell von sich aus gespiegelt nach +x (statt +z)? Je nachdem, was näher zum Feuer zeigt (gedreht: Building.faces). Ställe nie (ihr
## Grundriss ist nicht quadratisch), Gebäude an der Mauer (AT_WALL) und am Bach auch nicht.
static func faces_x(k: String, p: Vector3) -> bool:
	return -p.x > -p.z and not k in STALLS + AT_WALL + OUTWORK and k != "stall"


# --- Platz im Dorf (27.12., Max: „uriger und verflochtener“) ------------------------------------------------------
## Schmale Häuser: Mauern 3,4 × 3 m, ausgebaut wird nach oben. Diese Arten gibt es ab Stufe 2 hoch und niedrig (tall).
const LOW := ["kitchen", "woodcutter", "gatherer", "storehouse", "bakery", "infirmary", "workshop", "sawmill"]
## Diese Arten brauchen ihren Hof oder Anbau weiter.
const WIDE := ["farm", "mine", "quarry", "cemetery", "festground", "fisherhut", "gatework", "stall"] + STALLS
const LANE := 1.6                  # m – so breit bleibt jede Gasse mindestens
## Diese Häuser dürfen Wand an Wand stehen und wachsen dann zusammen (quarter.gd).
const JOINS := LOW + ["house"]


# --- Große Betriebe (1.1.2027, Max): jede Art steht nur einmal, wächst aber weiter: Flügel in die Breite, Geschosse in die Höhe
## Diese Arten wachsen nicht über ihre Stufen hinaus (Wohnhäuser darf man dafür mehrfach bauen).
const NO_GROWTH := ["house", "gatework", "stall", "festground", "altar"]
## Nur diese Haupthäuser lassen sich aufstocken; die anderen tragen ihre vierte Stufe, dort wachsen die Flügel (Modelle: _3_<n>).
const RAISES := ["kitchen", "woodcutter", "gatherer", "bakery", "sawmill"]
## So heißen sie ab Config.great_from Ausbauten.
const GREAT := {"farm": "Great Farmstead", "kitchen": "Great Tavern", "woodcutter": "Timber Yard", "gatherer": "Mushroom Vaults",
		"storehouse": "Great Granary", "cattle": "Cattle Estate", "pigsty": "Swine Estate", "henhouse": "Great Roost",
		"sheepfold": "Wool Estate", "workshop": "Great Forge", "bakery": "Great Bakery", "sawmill": "Great Sawmill",
		"charcoal": "Kiln Field", "mine": "Deep Mine", "quarry": "Great Quarry", "herbgarden": "Cloister Gardens",
		"ashcatcher": "Ash Works", "cemetery": "Necropolis", "infirmary": "Hospital", "fisherhut": "Fishery"}


## Modell eines Flügels: Häuser haben eigene (tools/look/aschenbau.gd, anbau_…), Höfe und Gruben die ihrer Stufen, je Platz
## (p) eine andere.
static func wing_file(k: String, floors: int, p: Vector3) -> String:
	if k in LOW:
		return LOOK_3D[k] + "_anbau" + ("_%d" % floors if floors > 0 else "")
	return look_file(k, 1 if k == "cemetery" else 1 + posmod(int(floorf(p.x * 7.0 + p.z * 13.0)), 3))


## Grundfläche in m (x, z), fx = Tür nach +x.
static func footprint(k: String, fx: bool) -> Vector2:
	return Vector2(3.0, 3.4) if fx and is_slim(k) else Vector2(3.4, 3.0)


## Gesperrte Fläche (x0, z0, x1, z1) um p.
static func rect(p: Vector3, size: Vector2) -> Array:
	var h := size / 2.0 + Vector2(0.3, 0.3)
	return [p.x - h.x, p.z - h.y, p.x + h.x, p.z + h.y]


static func is_slim(k: String) -> bool:
	return not k in WIDE


## Hohe oder niedrige Form? Zur Kamera hin vor dem Feuer stehen die niedrigen Häuser, damit man die Dorfmitte sieht.
static func tall(p: Vector3) -> bool:
	var d := p - Fortress.FIRE_POS
	var front := (d.x + d.z) * 0.7071
	return front < 1.5 or front > 16.0 or absf(d.x - d.z) * 0.7071 > 13.0


## Modelldatei (assets/look/3d) einer Art auf Stufe l. Fischerhütte und der Stall ohne Tierart haben nur eine Form, Wohnhäuser
## je Platz eine andere (variant 0 bis 2): drei niedrige, mit zweitem Geschoss drei hohe und ein breites zur Kamera hin.
static func look_file(k: String, l: int, path := "", high := true, variant := 0, floors := 0) -> String:
	if k == "house":
		return "wohnhaus" + (["", "_2", "_3"][variant] if l <= 1 else "_%d" % (5 + variant) if high else "_4")
	if l > Building.MAX_LEVEL:
		return LOOK_3D[k] + "_4" + path
	if l <= 1 or k in ["fisherhut", "stall"]:
		return LOOK_3D[k]
	if floors > 0 and high and l == Building.MAX_LEVEL and k in RAISES:
		return LOOK_3D[k] + "_3_%d" % floors
	return LOOK_3D[k] + ("_%d" if high or not k in LOW else "_flach_%d") % l


## Fläche [x0, z0, x1, z1], die das Gebäude bei p auf jeder Stufe und in jeder Form höchstens braucht.
static var _plots := {}


static func plot_rect(k: String, p: Vector3, fx: bool) -> Array:
	if not _plots.has(k):
		var box := AABB(Vector3(-1.7, 0, -1.5), Vector3(3.4, 1, 3.0))   # ohne Bild: das Standardhaus
		if LOOK_3D.has(k) and k != "farm":
			var files: Array = (STALLS if k == "stall" or STALLS.has(k) else [k]).map(func(a): return look_file(a, 3))   # Stall: Platz für jede Tierart
			if k in LOW:
				files.append(look_file(k, 3, "", false))
			for w in PATHS.get(k, {}):
				files.append(look_file(k, 4, w))
			box = (load("res://assets/look/3d/%s.res" % files[0]) as Mesh).get_aabb()
			for a in files.slice(1):
				box = box.merge((load("res://assets/look/3d/%s.res" % a) as Mesh).get_aabb())
		_plots[k] = box
	var bb: AABB = _plots[k]
	if fx:
		bb = AABB(Vector3(bb.position.z, 0, bb.position.x), Vector3(bb.size.z, 1, bb.size.x))
	return [p.x + bb.position.x, p.z + bb.position.z, p.x + bb.end.x, p.z + bb.end.z]


## Die kleinen Waben, die ein Gebäude dieser Art bei p belegt (Farm: Kreis bis zum Rand des Getreides).
static func plot_hexes(k: String, p: Vector3, fx: bool) -> Array:
	if k == "farm":
		var r := Config.yard_reach + 0.3
		return Hex.centers_in(p.x - r, p.z - r, p.x + r, p.z + r).filter(
				func(c): return Vector2(c.x - p.x, c.z - p.z).length() <= r)
	var a := plot_rect(k, p, fx)
	var m := -0.1 if is_slim(k) or k in AT_WALL else 0.4
	return Hex.centers_in(a[0] - m, a[1] - m, a[2] + m, a[3] + m)


## Mauern eines Gebäudes bei p (x, z), fx = Tür nach +x.
static func walls(p: Vector3, fx: bool) -> Rect2:
	var h := Vector2(1.5, 1.7) if fx else Vector2(1.7, 1.5)
	return Rect2(Vector2(p.x, p.z) - h, h * 2.0)


static func base_cost(kind: String) -> int:
	match kind:
		"storehouse": return Config.cost_storehouse
		"fisherhut": return Config.cost_fisherhut
		"workshop": return Config.cost_workshop
		"kitchen": return Config.cost_kitchen
		"woodcutter": return Config.cost_woodcutter
		"gatherer": return Config.cost_gatherer
		"house": return Config.cost_house
		"farm": return Config.cost_farm
		"stall", "cattle", "pigsty", "henhouse", "sheepfold": return Config.cost_stall
		"bakery": return Config.cost_bakery
		"sawmill": return Config.cost_sawmill
		"charcoal": return Config.cost_charcoal
		"mine": return Config.cost_mine
		"smithy": return Config.cost_smithy
		"quarry": return Config.cost_quarry
		"herbgarden": return Config.cost_herbgarden
		"ashcatcher": return Config.cost_ashcatcher
		"cemetery": return Config.cost_cemetery
		"infirmary": return Config.cost_infirmary
		"festground": return Config.cost_festground
		"altar": return Config.cost_altar
	return 0


## Material für einen Neubau dieser Art. Auch für das Baumenü.
static func kind_cost(k: String) -> Dictionary:
	var d := {"holz": base_cost(k)}
	match k:
		"fisherhut": d["stein"] = Config.cost_fisherhut_stone
		"stall", "cattle", "pigsty", "henhouse", "sheepfold": d["stein"] = Config.cost_stall_stone
		"bakery": d["stein"] = Config.cost_bakery_stone
		"sawmill": d["stein"] = Config.cost_sawmill_stone
		"charcoal": d["stein"] = Config.cost_charcoal_stone
		"mine": d["bretter"] = Config.cost_mine_boards
		"smithy":
			d["stein"] = Config.cost_smithy_stone
			d["bretter"] = Config.cost_smithy_boards
		"cemetery": d["stein"] = Config.cost_cemetery_stone
		"infirmary": d["stein"] = Config.cost_infirmary_stone
		"festground":
			d["bretter"] = Config.cost_festground_boards
			d["stoff"] = Config.cost_festground_cloth
	return d


static func cost_text(c: Dictionary) -> String:
	var parts := []
	for g in c:
		parts.append("%d %s" % [c[g], Goods.name_of(g)])
	return ", ".join(parts)
