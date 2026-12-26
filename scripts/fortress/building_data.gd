## Daten der Gebäudearten (aus building.gd ausgelagert, 20.12.): Namen, Rezepte, Waren, Baukosten, Bilddateien,
## Fläche und Waben eines Gebäudes. Nur Konstanten und statische Funktionen.
class_name BuildingData
extends RefCounted

## Vierte Stufe (26.12.): je Gebäude zwei Wege, a hell, b dunkel (Aussehen: tools/look/aschenbau.gd, <art>_4a/_4b).
## Wirkung über Fortress.way("altar_a") usw.
const PATHS := {
	"infirmary": {"a": ["Mercy Ward", "Up to %d people a day survive their death and spend a day in bed"],
		"b": ["House of the Risen", "The fallen rise at once and fight for you until morning. Then they are ash, and the village grieves harder"]},
	"altar": {"a": ["Chapel of Dawn", "At night madness fades for everyone, and your lantern reaches %d %% further"],
		"b": ["Black Chapel", "+1 %% damage for every %d madness. The altar no longer calms you"]},
	"workshop": {"a": ["Iron Guard", "%d residents in heavy plate hold the ground outside the gate during sieges"],
		"b": ["Ember Arsenal", "The village shoots burning arrows. Whatever dies burning bursts and sets the next ones alight"]}}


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

const NAMES := {"farm": "Farm", "house": "Houses",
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


## 22. Chat: Arbeitsstellen draußen am Bach – die Arbeiter gehen bei Tag hinaus (wie die Turmwachen).
const OUTWORK := ["fisherhut"]   # draußen am Bach


## Steht draußen vor der Mauer (Fischerhütte)?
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


## Wohnwabe (34. Chat, Max): Häuser im Kreis um einen Platz mit Brunnen. Stufe 1 = 2 Häuser, jede weitere Stufe
## eins mehr (bis 6), je Config.hut_places Bewohner. Ab Stufe 4 werden die Häuser Fachwerkhäuser (Stimmung +).
## Die Häuser selbst sind hut.gd-Knoten der Festung (fortress.huts), angelegt von fortress.life.add_homes().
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


## Gebäude mit Modell je Stufe (tools/look/aschenbau.gd → assets/look/3d/<name>[_<stufe>]). Das Modell bringt Anbau und
## Vorplatz der Stufe selbst mit. Front nach +z, gespiegelt nach +x, je nachdem, was näher zum Feuer zeigt.
const LOOK_3D := {"kitchen": "kochstelle", "woodcutter": "holzfaeller", "gatherer": "sammler", "storehouse": "vorratslager",
		"bakery": "baeckerei", "infirmary": "heilerstube", "herbgarden": "kraeutergarten", "workshop": "werkstatt",
		"sawmill": "zimmerei", "mine": "eisenmine", "charcoal": "koehlerei", "festground": "festplatz",
		"stall": "stall", "sheepfold": "schafstall", "pigsty": "schweinestall", "cattle": "rinderstall", "henhouse": "huehnerstall",
		"farm": "hof", "quarry": "steinbruch", "house": "brunnen", "altar": "altar", "fisherhut": "fischerhuette",
		"ashcatcher": "aschefaenger", "cemetery": "friedhof"}


## Zeigt das Modell gespiegelt nach +x (statt +z)? Je nachdem, was näher zum Feuer zeigt. Ställe nie (ihr
## Grundriss ist nicht quadratisch), der Steinbruch auch nicht (55. Chat, Max: die Felswand gehört hinten an die Klippe).
static func faces_x(k: String, p: Vector3) -> bool:
	return -p.x > -p.z and not k in STALLS and not k in ["stall", "quarry"]


# --- Platz im Dorf (55. Chat, Max: kleine Waben, ein Gebäude belegt mehrere) ---------------------------------
## Höfe als Kreis (yard_reach): Farm-Felder, Wohnhäuser um den Brunnen, Försterei-Bäume.
const YARD_KINDS := ["farm", "house", "woodcutter"]


## Modelldatei (assets/look/3d) einer Art auf Stufe l. Brunnen, Fischerhütte und der Stall ohne Tierart haben nur eine Form.
static func look_file(k: String, l: int, path := "") -> String:
	if l > Building.MAX_LEVEL:
		return LOOK_3D[k] + "_4" + path
	return LOOK_3D[k] + ("_%d" % l if l > 1 and not k in ["house", "fisherhut", "stall"] else "")


## Fläche [x0, z0, x1, z1], die das Gebäude bei p auf Stufe 3 braucht (das Modell; so passt der Ausbau immer).
## Draußen (Wachturm, Fischerhütte) das Standardhaus.
static var _plots := {}


static func plot_rect(k: String, p: Vector3) -> Array:
	if not _plots.has(k):
		var box := AABB(Vector3(-1.7, 0, -1.5), Vector3(3.4, 1, 3.0))   # ohne Bild: das Standardhaus
		if LOOK_3D.has(k) and not k in YARD_KINDS and not is_outwork(k):   # draußen gibt es keinen Ausbau
			var arts: Array = STALLS if k == "stall" or STALLS.has(k) else [k]   # Stall: Platz für jede Tierart
			box = (load("res://assets/look/3d/%s.res" % look_file(arts[0], 3)) as Mesh).get_aabb()
			for a in arts.slice(1):
				box = box.merge((load("res://assets/look/3d/%s.res" % look_file(a, 3)) as Mesh).get_aabb())
		_plots[k] = box
	var bb: AABB = _plots[k]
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
