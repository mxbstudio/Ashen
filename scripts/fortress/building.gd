## Ein Gebäude im Lager mit Stufen (0 = Baustelle, 1–3 = gebaut/verbessert).
## Etappe 4 der Mauer: Gebäude werden im Baumenü frei auf dem Raster gesetzt (oder eine Ruine wird repariert).
## Erst ist es eine Baustelle: Träger bringen das Material vom Lagerplatz (input), dann bauen Bewohner
## (progress bis Config.build_seconds). Danach einfaches Haus, jede Stufe bekommt ein kleines Fähnchen mehr.
## Stufen: Vorratslager mehr Lagerplatz · Trümmerhof/Pilzkeller mehr Arbeitsplätze ·
## Wachturm mehr Schaden, Reichweite und Tempo.
extends Node3D

const ArrowScript := preload("res://scripts/arrow.gd")
const HpBar := preload("res://scripts/hp_bar.gd")
const MAX_LEVEL := 3

@export var kind := "storehouse"   # Stufe 1: kitchen, woodcutter, gatherer, shelter, storehouse · Stufe 2: field, barn, granary, garden
                                   # Stufe 3: meadow, cattle, pigsty, henhouse, claypit
                                   # Stufe 4: bakery, brewery · Stufe 5: sawmill, charcoal, mine, smelter, smithy, timber
                                   # alt: scrapyard, mushroom, tower, workshop, carts, tavern

var level := 0                     # 0 = noch nicht gebaut
var built := false                 # = level >= 1
var workers: Array[Node3D] = []    # zugeteilte Bewohner
var last_workers: Array[Node3D] = []   # 16. Chat: wer zuletzt hier gearbeitet hat (bringt beim Ruhen die Ware weg)
var wanted := 0                    # so viele sollen hier arbeiten (Einteilen-Menü; beim Bauen = alle Plätze)
var resting := false               # wird gerade nicht gebraucht (Lager voll / genug Bögen) -> Arbeiter helfen woanders
# --- Waren (Etappe 3 der Mauer): Was hergestellt wird, liegt erst am Gebäude, bis ein Träger es zum Lagerplatz bringt.
# Was ein Gebäude verbraucht (Werkstatt: Holz), muss ein Träger vom Lagerplatz herbringen.
var output := {}                   # Gut -> Menge, wartet aufs Abholen
var input := {}                    # Gut -> Menge, vorrätig zum Verarbeiten
var reserved := {}                 # Gut -> Menge, die ein Träger schon abholen will
var incoming := {}                 # Gut -> Menge, die gerade hergebracht wird
# --- Baustelle (Etappe 4 der Mauer) ---
const SIZE := 4.0                  # Grundfläche 4 × 4 m = 2 × 2 Rasterfelder
var progress := 0.0                # Bauarbeit in Sekunden (fertig bei Config.build_seconds)
var builders: Array = []           # Bewohner, die gerade hier bauen
var ruin_id := ""                  # repariert diese Ruine ("" = Neubau)
var house_size := Vector3.ZERO     # Größe des Hauses (Ruine: so groß wie die Ruine), sonst Standard
var _site: Node3D                  # Gerüst und Bretterstapel der Baustelle
var _bar: Node3D                   # Fortschrittsbalken
const OUTPUT_MAX := 8.0            # mehr passt nicht neben das Gebäude – dann wird nicht weiter hergestellt
var _timer := 0.0
var _guard_timers := {}               # kleiner Wachturm: Turmwache -> Zeit bis zum nächsten Schuss (16. Chat)
var _label: Label3D               # Name (weiß) – darunter _sub mit den Einzelheiten (kleiner, gedämpft)
var _sub: Label3D
var _house: Node3D
var _plot: MeshInstance3D
var _flags: Array[MeshInstance3D] = []
# --- Getreidefeld (Etappe 6 der Mauer): frei aufgezogen, cells = Rasterfelder (je 2 × 2 m) breit × lang.
# Jedes Rasterfeld: 0 = leer (wartet auf Saat), 1 = wächst (cell_t Sekunden), 2 = reif (wartet auf Ernte).
# Abgeerntet wird sofort neu gesät (keine Brache), wenn Saatgut da ist.
var cells := Vector2i.ZERO
var cell_state: Array = []
var cell_t: Array = []
var _crops: Array[MeshInstance3D] = []
var _crop_mats: Array[StandardMaterial3D] = []
const BARN_IN_MAX := 16.0          # so viele Garben passen in die Scheune
var cell_mist: Array = []          # Feld: Rasterfeld gedüngt (1) – gibt bei der Ernte mehr Garben
# --- Ställe (Etappe 7 der Mauer): Tiere wohnen hier, fressen Heu (Träger bringen es), geben Milch/Eier und Mist.
var animals := {}                  # Art -> Anzahl, die hier wohnen (verteilt die Festung, siehe fortress.house_animals())
var fed := true                    # hatten die Tiere zuletzt genug Heu?
var _acc := {}                     # angefangene Milch/Eier/Mist
var _herd: Node3D                  # die sichtbaren Tiere im Pferch
const AnimalsScript := preload("res://scripts/fortress/animals.gd")
const DogScript := preload("res://scripts/fortress/dog.gd")
## Welche Tiere in welchen Stall gehören
const STALL_OF := {"ochse": "cattle", "kuh": "cattle", "schwein": "pigsty", "huhn": "henhouse", "schaf": "sheepfold"}

const NAMES := {"field": "Getreidefeld", "barn": "Scheune", "granary": "Kornspeicher", "garden": "Hausgarten",
		"kitchen": "Kochstelle", "woodcutter": "Holzfällerhütte", "gatherer": "Sammlerhütte", "shelter": "Unterstand",
		"storehouse": "Vorratslager", "scrapyard": "Trümmerhof",
		"meadow": "Wiese", "cattle": "Rinderstall", "pigsty": "Schweinestall", "henhouse": "Hühnerstall", "claypit": "Lehmgrube",
		"mushroom": "Pilzkeller", "tower": "Wachturm", "workshop": "Werkstatt", "carts": "Karrenschuppen", "tavern": "Gasthaus",
		"bakery": "Backhaus", "brewery": "Brauerei", "sawmill": "Zimmerei", "charcoal": "Köhlerei", "mine": "Eisenmine",
		"smelter": "Rennofen", "smithy": "Schmiede", "timber": "Fachwerkhaus",
		"butcher": "Schlachter", "smokehouse": "Räucherkammer", "dairy": "Milchkammer", "sheepfold": "Schafstall",
		"flax": "Flachsfeld", "weaver": "Weberei", "saltworks": "Salzsiederei",
		"quarry": "Steinbruch", "mill": "Wassermühle", "tannery": "Gerberei", "apiary": "Imkerei", "church": "Kirche",
		"commons": "Gemeinschaftslager", "gatework": "Torverstärkung", "wallwork": "Wehrgang",
		"orchard": "Obstgarten", "fishpond": "Fischteich", "pottery": "Töpferei", "festground": "Festplatz",
		"herbgarden": "Kräutergarten", "alchemist": "Alchemist", "doghouse": "Hundehütte",
		"cemetery": "Friedhof", "guardhouse": "Wachstube", "infirmary": "Heilerstube", "outpost": "Kleiner Wachturm", "fisherhut": "Fischerhütte", "claystich": "Lehmstich", "orepit": "Erzgrube",
		"spikepit": "Stachelgrube", "snare": "Fußangel", "pitch": "Pechgraben", "scarecrow": "Vogelscheuche"}
## Fallen draußen vor der Mauer (18. Chat) – gebaut wie kleine Wachtürme, ohne Arbeiter.
const TRAPS := ["spikepit", "snare", "pitch"]


static func is_trap(k: String) -> bool:
	return TRAPS.has(k)


## 22. Chat: Arbeitsstellen draußen am Bach – die Arbeiter gehen bei Tag hinaus (wie die Turmwachen).
const OUTWORK := ["fisherhut", "claystich", "orepit"]   # 23. Chat: Erzgrube an den Erzadern


static func is_outwork(k: String) -> bool:
	return OUTWORK.has(k)


## Steht draußen vor der Mauer (kleiner Wachturm, Fallen, Fischerhütte, Lehmstich)?
static func is_outside_kind(k: String) -> bool:
	return k == "outpost" or TRAPS.has(k) or OUTWORK.has(k)
var _rest_why := ""
var _mill_wheel: Node3D            # Wassermühle: das Rad dreht sich                # Werkstätten (Etappe 8): warum sie gerade ruhen


## Werkstätten der Stufen 4–5 (Etappe 8 der Mauer): Rezept = Zutaten (Träger bringen sie vom Lagerplatz)
## -> Ware (liegt am Gebäude, bis ein Träger sie abholt). Die Mine braucht keine Zutaten.
## Das Backhaus hat eine Handmühle (Entscheidung Max): es backt direkt aus Getreide, bis später die Wassermühle kommt.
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
		# Etappe 9 – Stufe 6: haltbare Vorräte brauchen Salz
		"smokehouse": return {"in": {"fleisch": 2, "salz": 1, "holz": 1}, "out": "raeucherfleisch", "n": 2,
				"secs": Config.smokehouse_seconds}
		"dairy": return {"in": {"milch": 3, "salz": 1}, "out": "kaese", "n": 2, "secs": Config.dairy_seconds}
		"saltworks": return {"in": {"holz": 2}, "out": "salz", "n": 2, "secs": Config.saltworks_seconds}
		"weaver": return {"in": {"flachs": 2, "wolle": 2}, "any": true, "out": "stoff", "n": 1, "secs": Config.weaver_seconds}
		# Stufe 7
		"quarry": return {"in": {}, "out": "stein", "n": 1, "secs": Config.quarry_seconds}
		"mill": return {"in": {"getreide": 2}, "out": "mehl", "n": Config.mill_flour, "secs": Config.mill_seconds}
		"tannery": return {"in": {"haeute": 2, "salz": 1}, "out": "leder", "n": 2, "secs": Config.tannery_seconds}
		"apiary": return {"in": {}, "out": "honig", "n": 1, "secs": Config.apiary_seconds}
		# Stufe 8 (Etappe 10): Vollversorgt
		"orchard": return {"in": {}, "out": "obst", "n": Config.orchard_fruit, "secs": Config.orchard_seconds}
		"fishpond": return {"in": {}, "out": "fisch", "n": Config.fishpond_fish, "secs": Config.fishpond_seconds}
		"pottery": return {"in": {"lehm": 2, "holz": 1}, "out": "toepfe", "n": 2, "secs": Config.pottery_seconds}
		# Alchemist (Wunsch Max, achter Chat): Heilkräuter aus dem Kräutergarten -> Heiltränke für den Held
		"herbgarden": return {"in": {}, "out": "heilkraeuter", "n": Config.herbgarden_herbs, "secs": Config.herbgarden_seconds}
		"alchemist": return {"in": {"heilkraeuter": Config.alchemist_herbs, "pilze": Config.alchemist_mushrooms},
				"out": "traenke", "n": 1, "secs": Config.alchemist_seconds}
	return {}


## 22. Chat: Tränke des Alchemisten. Heiltrank wie bisher; die anderen brauchen je eine Zutat aus einem späteren Gebäude.
const POTIONS := ["traenke", "honigtrank", "lichttrank", "kampftrank"]
static func potion_recipe(o: String) -> Dictionary:
	match o:
		"honigtrank": return {"in": {"heilkraeuter": Config.alchemist_herbs, "honig": Config.honey_potion_honey},
				"out": "honigtrank", "n": 1, "secs": Config.alchemist_seconds}
		"lichttrank": return {"in": {"heilkraeuter": Config.alchemist_herbs, "holzkohle": Config.light_potion_coal},
				"out": "lichttrank", "n": 1, "secs": Config.alchemist_seconds}
		"kampftrank": return {"in": {"heilkraeuter": Config.alchemist_herbs, "bier": Config.fury_potion_beer},
				"out": "kampftrank", "n": 1, "secs": Config.alchemist_seconds}
	return recipe("alchemist")


static func potion_target(o: String) -> float:
	return float(Config.potion_stock_target) if o == "traenke" else float(Config.special_potion_stock)


## Was braut der Alchemist gerade? Die Sorte, von der (gemessen am Vorrat) am wenigsten da ist – wenn es die Zutaten gibt.
func _alchemist_recipe(fort: Node) -> Dictionary:
	var best := "traenke"
	var best_k := INF
	for o in POTIONS:
		var r := potion_recipe(o)
		var ok := true
		for g in r["in"]:
			if fort.amount(g) + input.get(g, 0.0) + incoming.get(g, 0.0) < r["in"][g]:
				ok = false
		if not ok and o != "traenke":
			continue
		var k: float = fort.amount(o) / maxf(potion_target(o), 1.0)
		if o != "traenke" and k >= 1.0:
			continue
		if k < best_k - 0.001:
			best_k = k
			best = o
	return potion_recipe(best)


## Rezept dieses Gebäudes gerade jetzt: Backhaus mit Wassermühle im Dorf backt aus Mehl (mehr Brot, schneller);
## der Steinbruch haut einen Mühlstein statt Stein, solange einer gebraucht wird.
func my_recipe() -> Dictionary:
	var fort := get_parent()
	if kind == "bakery" and fort and fort.has_method("has_built") and fort.has_built("mill"):
		return {"in": {"mehl": 2, "holz": Config.bakery_wood}, "out": "brot", "n": Config.bakery_flour_bread,
				"secs": Config.bakery_seconds * Config.bakery_flour_factor}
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
	if kind == "alchemist" and fort and fort.has_method("amount"):
		return _alchemist_recipe(fort)
	if kind == "quarry" and fort and fort.has_method("millstones_wanted") and fort.millstones_wanted() > 0.0:
		return {"in": {}, "out": "muehlstein", "n": 1, "secs": Config.quarry_seconds * Config.millstone_stone}
	return recipe(kind)


## Fehler (16. Chat, Max: „Gerberei: Leder fehlt“): Braucht eine Bestellung genau die Ware, die diese Werkstatt selbst
## herstellt (Gerberei: Leder für Stiefel/Handschuhe/Lederwams), und ist davon nicht genug da, macht sie zuerst diese Ware.
func _lacks_own_output(fort: Node, need: Dictionary) -> bool:
	var own: String = recipe(kind).get("out", "")
	return own != "" and need.has(own) and fort.amount(own) + input.get(own, 0.0) + incoming.get(own, 0.0) < need[own]


func is_crafter() -> bool:
	return not recipe(kind).is_empty()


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
	var target: float = Config.tools_target + floorf(fort.residents.size() / 5.0)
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
	return ("%s → " % (" oder ".join(parts) if r.get("any", false) else " + ".join(parts)) if not parts.is_empty() else "") \
			+ "%d %s" % [r["n"], Goods.name_of(r["out"])]


func display_name() -> String:
	if is_inn():
		return "Gasthaus"
	if has_forge():
		return "Schmiede"
	if kind == "woodcutter" and level >= 3:
		return "Försterei"
	if kind == "gatherer" and level >= 3:
		return "Pilzzucht"
	return NAMES[kind]


## Holzfällerhütte Stufe 3 = Försterei (pflanzt nach), Sammlerhütte Stufe 3 = Pilzzucht (Wunsch Max).
func replants() -> bool:
	return built and level >= 3 and (kind == "woodcutter" or kind == "gatherer")


## Gasthaus = verbesserte Kochstelle (ab Stufe 2 der Kochstelle, Wunsch Max). Es wird weiter Brei gekocht,
## und die Bewohner essen hier (sättigt mehr, hebt die Stimmung – wie das alte Gasthaus).
func is_inn() -> bool:
	return kind == "kitchen" and level >= 2


## Stufe des Gasthauses (Kochstelle Stufe 2 = Gasthaus Stufe 1).
func inn_level() -> int:
	return level - 1 if is_inn() else 0


## Welches Können üben die Arbeiter hier? (siehe resident.gd SKILLS)
func skill_cat() -> String:
	match kind:
		"field", "meadow", "garden", "barn": return "feld"
		"cattle", "pigsty", "henhouse": return "vieh"
		"kitchen", "workshop", "claypit", "bakery", "brewery", "sawmill", "charcoal", "smelter", "smithy": return "handwerk"
		"mine", "quarry", "apiary", "fishpond", "fisherhut", "orepit": return "sammeln"
		"claystich": return "handwerk"
		"orchard": return "feld"
		"pottery", "alchemist": return "handwerk"
		"herbgarden": return "feld"
		"smokehouse", "dairy", "saltworks", "weaver", "mill", "tannery", "butcher": return "handwerk"
		"sheepfold": return "vieh"
		"flax": return "feld"
		"scrapyard": return "holz"
		"mushroom": return "sammeln"
	return ""


## Was diese Gebäudeart herstellt bzw. was Träger an ihr abholen (für die Nachbarschafts-Anzeige beim Bauen).
static func kind_outputs(k: String) -> Array:
	var r := recipe(k)
	if not r.is_empty():
		if k == "alchemist":
			return POTIONS.duplicate()
		return ["ruestung", "speere", "laterne", "wachhelm", "schild", r["out"]] if k == "smithy" else (([r["out"], "muehlstein"] if k == "quarry" else [r["out"]]))
	return {"woodcutter": ["holz"], "scrapyard": ["holz"], "gatherer": ["pilze"], "mushroom": ["pilze"],
			"barn": ["getreide", "saatgut"], "kitchen": ["brei"], "claypit": ["lehm"], "claystich": ["lehm"], "fisherhut": ["fisch"], "orepit": ["eisenerz"], "meadow": ["heu"], "flax": ["flachs"],
			"cattle": ["milch", "mist"], "pigsty": ["mist"], "henhouse": ["eier"], "sheepfold": ["wolle", "mist"],
			"butcher": ["fleisch", "haeute"], "field": ["garben"]}.get(k, [])


## Was diese Gebäudeart verarbeitet (Zutaten, Futter, Saatgut, Mist).
static func kind_inputs(k: String) -> Array:
	var r := recipe(k)
	var out: Array = r["in"].keys() if not r.is_empty() else []
	if k == "bakery":
		out.append("mehl")         # mit Wassermühle im Dorf backt es aus Mehl
	if k == "alchemist":
		out.append_array(["honig", "holzkohle", "bier"])   # 22. Chat: weitere Tränke
	var g: String = {"workshop": "holz", "kitchen": "getreide", "field": "saatgut", "cattle": "heu", "pigsty": "heu",
			"sheepfold": "heu"}.get(k, "")
	if g != "":
		out.append(g)
	if k == "field":
		out.append("mist")
	return out


func is_field() -> bool:
	return kind == "field"


## Getreidefeld oder Wiese: frei aufgezogen, in Rasterfelder geteilt.
func has_cells() -> bool:
	return kind == "field" or is_meadow()


## Wiese oder Flachsfeld (Etappe 9): wächst von selbst nach, wird gemäht bzw. geerntet.
func is_meadow() -> bool:
	return kind == "meadow" or kind == "flax"


## Was gibt die Wiese bzw. das Flachsfeld?
func meadow_good() -> String:
	return "flachs" if kind == "flax" else "heu"


func meadow_yield() -> int:
	return Config.flax_yield if kind == "flax" else Config.meadow_yield


func is_stall() -> bool:
	return kind == "cattle" or kind == "pigsty" or kind == "henhouse" or kind == "sheepfold"


## So viele Tiere passen in diesen Stall.
func stall_room(at_level := -1) -> int:
	var l := level if at_level < 0 else at_level
	match kind:
		"cattle": return Config.stall_cattle * l
		"pigsty": return Config.stall_pigs * l
		"henhouse": return Config.stall_hens * l
		"sheepfold": return Config.stall_sheep * l
	return 0


func animal_count() -> int:
	var n := 0
	for k in animals:
		n += animals[k]
	return n


## Heu, das die Tiere hier pro Tag fressen.
func hay_per_day() -> float:
	return (animals.get("ochse", 0) + animals.get("kuh", 0)) * Config.hay_cattle + animals.get("schwein", 0) * Config.hay_pig \
			+ animals.get("schaf", 0) * Config.hay_sheep


## Anzahl der Rasterfelder eines Getreidefelds.
func cell_count() -> int:
	return cells.x * cells.y


## Grundfläche in m (x, z): Feld = Rasterfelder × 2 m, repariertes Gebäude = Ruine, sonst das Standardhaus.
func footprint() -> Vector2:
	if has_cells():
		return Vector2(cells) * 2.0
	if house_size != Vector3.ZERO:
		return Vector2(house_size.x, house_size.z)
	return Vector2(3.4, 3.0)


## Gesperrte Fläche (x0, z0, x1, z1) – Lage relativ zur Festung.
func rect() -> Array:
	var h := Vector2(SIZE, SIZE) / 2.0
	if has_cells():
		h = Vector2(cells)            # cells × 2 m / 2
	elif house_size != Vector3.ZERO:
		h = Vector2(house_size.x / 2.0 + 0.3, house_size.z / 2.0 + 0.3)
	return [position.x - h.x, position.z - h.y, position.x + h.x, position.z + h.y]


## Baukosten (Stufe 1) in Holz – siehe auch build_cost().
func cost() -> int:
	return base_cost(kind)


static func base_cost(kind: String) -> int:
	match kind:
		"storehouse": return Config.cost_storehouse
		"scrapyard": return Config.cost_scrapyard
		"mushroom": return Config.cost_mushroom
		"tower": return Config.cost_tower
		"outpost": return Config.cost_outpost
		"fisherhut": return Config.cost_fisherhut
		"claystich": return Config.cost_claystich
		"orepit": return Config.cost_orepit
		"spikepit": return Config.cost_spikepit
		"snare": return Config.cost_snare
		"pitch": return Config.cost_pitch
		"scarecrow": return Config.cost_scarecrow
		"workshop": return Config.cost_workshop
		"carts": return Config.cost_carts
		"tavern": return Config.cost_tavern
		"kitchen": return Config.cost_kitchen
		"woodcutter": return Config.cost_woodcutter
		"gatherer": return Config.cost_gatherer
		"shelter": return Config.cost_shelter
		"barn": return Config.cost_barn
		"granary": return Config.cost_granary
		"garden": return Config.cost_garden
		"cattle": return Config.cost_cattle
		"pigsty": return Config.cost_pigsty
		"henhouse": return Config.cost_henhouse
		"claypit": return Config.cost_claypit
		"bakery": return Config.cost_bakery
		"brewery": return Config.cost_brewery
		"sawmill": return Config.cost_sawmill
		"charcoal": return Config.cost_charcoal
		"mine": return Config.cost_mine
		"smelter": return Config.cost_smelter
		"smithy": return Config.cost_smithy
		"timber": return Config.cost_timber
		"butcher": return Config.cost_butcher
		"smokehouse": return Config.cost_smokehouse
		"dairy": return Config.cost_dairy
		"sheepfold": return Config.cost_sheepfold
		"weaver": return Config.cost_weaver
		"saltworks": return Config.cost_saltworks
		"quarry": return Config.cost_quarry
		"mill": return Config.cost_mill
		"tannery": return Config.cost_tannery
		"apiary": return Config.cost_apiary
		"church": return Config.cost_church
		"commons": return Config.cost_commons
		"orchard": return Config.cost_orchard
		"fishpond": return Config.cost_fishpond
		"pottery": return Config.cost_pottery
		"herbgarden": return Config.cost_herbgarden
		"alchemist": return Config.cost_alchemist
		"doghouse": return Config.cost_doghouse
		"cemetery": return Config.cost_cemetery
		"guardhouse": return Config.cost_guardhouse
		"infirmary": return Config.cost_infirmary
		"festground": return Config.cost_festground
	return 0


## Material für einen Neubau dieser Art (Feld/Wiese nach Größe). Auch für das Baumenü.
static func kind_cost(k: String, c := Vector2i.ZERO) -> Dictionary:
	if k == "field":
		return {"holz": field_cost(c if c != Vector2i.ZERO else Config.field_cells_default)}
	if k == "meadow" or k == "flax":
		var cc := c if c != Vector2i.ZERO else Config.field_cells_default
		var per: float = Config.cost_meadow_per_cells if k == "meadow" else Config.cost_flax_per_cells
		return {"holz": maxi(ceili(float(cc.x * cc.y) / maxf(per, 1)), 1)}
	var d := {"holz": base_cost(k)}
	match k:
		"tower": d["stein"] = Config.cost_tower_stone
		"outpost": d["stein"] = Config.cost_outpost_stone
		"fisherhut": d["stein"] = Config.cost_fisherhut_stone
		"orepit": d["bretter"] = Config.cost_orepit_boards
		"spikepit": d["bretter"] = Config.cost_spikepit_boards
		"snare": d["eisen"] = Config.cost_snare_iron
		"pitch":
			d["bretter"] = Config.cost_pitch_boards
			d["holzkohle"] = Config.cost_pitch_coal
		"scarecrow": d["flachs"] = Config.cost_scarecrow_flax
		"cattle": d["lehm"] = Config.cost_cattle_clay
		"pigsty": d["lehm"] = Config.cost_pigsty_clay
		"bakery": d["stein"] = Config.cost_bakery_stone
		"brewery": d["lehm"] = Config.cost_brewery_clay
		"sawmill": d["stein"] = Config.cost_sawmill_stone
		"charcoal": d["lehm"] = Config.cost_charcoal_clay
		"mine": d["bretter"] = Config.cost_mine_boards
		"smelter":
			d["stein"] = Config.cost_smelter_stone
			d["lehm"] = Config.cost_smelter_clay
		"smithy":
			d["stein"] = Config.cost_smithy_stone
			d["bretter"] = Config.cost_smithy_boards
		"timber":
			d["lehm"] = Config.cost_timber_clay
			d["bretter"] = Config.cost_timber_boards
		"butcher": d["stein"] = Config.cost_butcher_stone
		"smokehouse": d["lehm"] = Config.cost_smokehouse_clay
		"dairy": d["stein"] = Config.cost_dairy_stone
		"weaver": d["bretter"] = Config.cost_weaver_boards
		"saltworks": d["stein"] = Config.cost_saltworks_stone
		"mill":
			d["bretter"] = Config.cost_mill_boards
			d["muehlstein"] = Config.cost_mill_stones
		"tannery": d["lehm"] = Config.cost_tannery_clay
		"apiary": d["bretter"] = Config.cost_apiary_boards
		"church":
			d["stein"] = Config.cost_church_stone
			d["bretter"] = Config.cost_church_boards
			d["stoff"] = Config.cost_church_cloth
		"commons":
			d["stein"] = Config.cost_commons_stone
			d["bretter"] = Config.cost_commons_boards
		"orchard": d["bretter"] = Config.cost_orchard_boards
		"fishpond": d["stein"] = Config.cost_fishpond_stone
		"pottery":
			d["lehm"] = Config.cost_pottery_clay
			d["stein"] = Config.cost_pottery_stone
		"alchemist":
			d["stein"] = Config.cost_alchemist_stone
			d["lehm"] = Config.cost_alchemist_clay
		"cemetery": d["stein"] = Config.cost_cemetery_stone
		"guardhouse": d["stein"] = Config.cost_guardhouse_stone
		"infirmary": d["stein"] = Config.cost_infirmary_stone
		"festground":
			d["bretter"] = Config.cost_festground_boards
			d["stoff"] = Config.cost_festground_cloth
	return d


## Feld: 1 Holz (Zaun, Pflöcke) je Config.field_wood_per_cells Rasterfelder.
static func field_cost(c: Vector2i) -> int:
	return maxi(ceili(float(c.x * c.y) / maxf(Config.field_wood_per_cells, 1)), 1)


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
		output[g] = output.get(g, 0.0) + m
		if kind == "woodcutter" and replants() and g == "holz":
			_replant(m)
		_update_label()
	return m


var _plant_acc := 0.0              # Försterei: gefälltes Holz seit dem letzten Setzling


## Försterei: je Config.replant_wood Holz bepflanzen die Holzfäller den nächsten Baumstumpf um die Hütte.
func _replant(wood_in: int) -> void:
	_plant_acc += wood_in
	var forest := get_tree().get_first_node_in_group("forest")
	if forest == null:
		return
	while _plant_acc >= Config.replant_wood:
		_plant_acc -= Config.replant_wood
		if not forest.plant_near(global_position, Config.hut_radius):
			_plant_acc = 0.0           # kein Stumpf mehr in der Nähe
			break


## Material für die Baustelle: Gut -> Menge. Ruinen zu reparieren ist günstiger.
func build_cost() -> Dictionary:
	if kind == "gatework":   # Etappe 10: Material für die nächste Torstufe
		var fort := get_parent()
		var l: int = fort.gate_level() + 1 if fort and fort.has_method("gate_level") else 2
		return fort.GATE_COSTS.get(l, {"holz": 1}).duplicate() if fort else {"holz": 1}
	if kind == "wallwork":   # 22. Chat: Wehrgang über die ganze Mauer
		var fw := get_parent()
		return fw.WALLWORK_COST.duplicate() if fw and "WALLWORK_COST" in fw else {"bretter": 20}
	if ruin_id != "":
		return RUIN_COST.get(ruin_id, {"holz": 3}).duplicate()
	return kind_cost(kind, cells)


## Was eine Ruine zur Reparatur braucht (Holz + Stein).
const RUIN_COST := {"lager": {"holz": 2, "stein": 2}, "wachhaus": {"holz": 4, "stein": 3},
		"schmiede": {"holz": 4, "stein": 2}}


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


## Arbeit bis zur Fertigstellung (s): Feld umgraben je Rasterfeld, sonst Config.build_seconds.
func site_seconds() -> float:
	if is_field():
		var fort := get_parent()
		return Config.field_plow_seconds * cell_count() * (fort.plow_factor() if fort and fort.has_method("plow_factor") else 1.0)
	if is_meadow():
		return Config.field_plow_seconds * (0.4 if kind == "meadow" else 0.8) * cell_count()   # Zaun setzen (Flachs: säen)
	if kind == "wallwork":
		return Config.build_seconds * 3.0   # die ganze Mauer: dauert länger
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


## Kosten für den nächsten Schritt (Bauen oder Verbessern).
func next_cost() -> int:
	match level:
		0: return cost()
		1: return Config.upgrade_cost_2
	return Config.upgrade_cost_3


func can_improve() -> bool:
	if is_outwork(kind):
		return false   # 23. Chat: Fischerhütte, Lehmstich, Erzgrube haben feste Plätze – Verbessern brachte nichts
	return level < MAX_LEVEL and not has_cells()   # ein Feld wird größer, indem man ein zweites daneben anlegt


func needs_worker() -> bool:
	return kind != "storehouse" and kind != "tavern" and kind != "shelter" and kind != "granary" and kind != "timber" \
			and kind != "church" and kind != "commons" and kind != "festground" and kind != "doghouse" \
			and kind != "scarecrow" and not is_trap(kind)   # 21. Chat: Friedhof hat jetzt einen Totengräber


## Wie viele Bewohner können hier arbeiten?
## Wird das Gebäude gerade gebraucht? (mit etwas Abstand, damit es nicht ständig hin und her springt)
## Gibt true zurück, wenn sich etwas geändert hat.
func update_need(fort: Node) -> bool:
	var was := resting
	match kind:
		"scrapyard", "woodcutter":
			resting = fort.wood >= fort.wood_cap() - 1 if not resting else fort.wood >= fort.wood_cap() * 0.85
		"mushroom", "gatherer":
			resting = fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85
		"workshop":
			var arrow_want: float = Config.arrow_stock_target if not resting else Config.arrow_stock_target - Config.arrows_per_wood * 3
			resting = fort.bows_total() >= fort.residents.size() and fort.amount("pfeile") >= arrow_want \
					and not _forge_possible(fort, forge_job(fort))   # 23. Chat: Schmiede hat noch etwas zu tun
		"kitchen":
			var has_grain: bool = fort.amount("getreide") >= 1.0 or input.get("getreide", 0.0) >= 1.0 \
					or incoming.get("getreide", 0.0) >= 1.0
			resting = not has_grain or (fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85)
		"garden":
			resting = fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85
		"field":
			# nichts zu tun, solange alles wächst (oder Saatgut fehlt) – dann helfen die Bauern woanders
			resting = not field_has_work(fort)
		"meadow", "flax":
			resting = _ripe_cells() == 0 or fort.room_for(meadow_good()) < meadow_yield()
		"claypit":
			resting = fort.amount("lehm") >= Config.clay_cap if not resting else fort.amount("lehm") >= Config.clay_cap * 0.85
		"cattle", "pigsty", "henhouse", "sheepfold":
			resting = animal_count() == 0
		"butcher":
			_rest_why = "" if fort.butcher_pick() != "" else "keine Tiere übrig (alle haben Stallplatz)"
			if _rest_why == "" and (fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85):
				_rest_why = "Nahrungslager voll"
			resting = _rest_why != ""
		"smokehouse", "dairy", "saltworks", "weaver", "quarry", "mill", "tannery", "apiary", "bakery", "brewery", "sawmill", "charcoal", "mine", "smelter", "smithy", "orchard", "fishpond", "pottery", "herbgarden", "alchemist":
			_rest_why = _craft_rest(fort)
			resting = _rest_why != ""
		"barn":
			var garben: float = input.get("garben", 0.0) + incoming.get("garben", 0.0) + fort.amount("garben")
			for f in fort.buildings:
				if f.is_field():
					garben += f.output.get("garben", 0.0)
			resting = garben < 1.0 or (fort.room_for("getreide") < 1.0 and fort.seed_wanted() <= 0.0)
		_:
			resting = false
	if resting != was:
		_update_label()
	return resting != was


## Warum ruht es? (für Menü und Schild)
func rest_reason() -> String:
	match kind:
		"workshop": return "genug Bögen und Pfeile" + (", nichts zu schmieden" if has_forge() else "")
		"kitchen": return "kein Getreide" if get_parent().amount("getreide") < 1.0 else "Nahrungslager voll"
		"scrapyard", "woodcutter": return "Holzlager voll"
		"mushroom", "gatherer", "garden": return "Nahrungslager voll"
		"field": return "Saatgut fehlt" if _bare_cells() > 0 and _ripe_cells() == 0 and _growing_cells() == 0 else "Getreide wächst"
		"barn": return "keine Garben" if get_parent().room_for("getreide") >= 1.0 else "Kornspeicher voll"
		"meadow": return "Gras wächst" if _ripe_cells() == 0 else "Heulager voll"
		"flax": return "Flachs wächst" if _ripe_cells() == 0 else "Lager voll (Flachs)"
		"butcher": return _rest_why
		"claypit": return "genug Lehm"
		"cattle", "pigsty", "henhouse", "sheepfold": return "keine Tiere"
	if is_crafter():
		return _rest_why
	return ""


## Werkstatt (Etappe 8): Warum soll sie ruhen? "" = sie wird gebraucht.
## Ruht, wenn eine Zutat weder im Lager noch am Gebäude ist, oder wenn genug von der Ware da ist.
func _craft_rest(fort: Node) -> String:
	var r := my_recipe()
	var missing := []
	for g in r["in"]:
		if fort.amount(g) + input.get(g, 0.0) + incoming.get(g, 0.0) < r["in"][g]:
			missing.append(Goods.name_of(g))
	if not missing.is_empty() and (not r.get("any", false) or missing.size() == r["in"].size()):
		return "%s fehlt" % " und ".join(missing)
	var o: String = r["out"]
	var full: bool
	if o == "toepfe":   # Stufe 8: genug Töpfe für alle Vorräte (+ ein paar zum Ersetzen)
		var want: float = fort.pots_target()
		full = fort.amount(o) >= (want if not resting else want - 2.0)
		return "genug Töpfe" if full else ""
	if o in POTIONS:   # Alchemist: genug Tränke im Lager (22. Chat: aller Sorten)
		full = true
		for po in POTIONS:
			var t := potion_target(po)
			if fort.amount(po) < (t if not resting else t - 1.0):
				if po == "traenke" or potion_recipe(po)["in"].keys().all(func(g): return fort.amount(g) + input.get(g, 0.0) >= potion_recipe(po)["in"][g]):
					full = false
		return "genug Tränke" if full else ""
	if o == "werkzeug":
		var target: float = Config.tools_target + floorf(fort.residents.size() / 5.0)
		full = fort.amount(o) >= (target if not resting else target - 1.0)
		return "genug Werkzeug" if full else ""
	if Goods.is_food(o):
		full = fort.food >= fort.food_cap() - 1 if not resting else fort.food >= fort.food_cap() * 0.85
		return "Nahrungslager voll" if full else ""
	full = fort.room_for(o) < r["n"] if not resting else fort.room_for(o) < Config.good_cap * 0.15
	return ("Lager voll (%s)" % Goods.name_of(o)) if full else ""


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
	if is_meadow():
		return clampi(ceili(float(cell_count()) / maxf(Config.meadow_cells_per_mower, 1)), 1, 4)
	if is_stall():
		return 1
	if kind == "guardhouse":
		return Config.patrol_per_level * l
	if kind == "infirmary":
		return Config.healer_places * l
	if kind == "outpost":
		return Config.outpost_guards
	if kind == "fisherhut":
		return Config.fisherhut_places
	if kind == "claystich":
		return Config.claystich_places
	if kind == "orepit":
		return Config.orepit_places
	return 1 if kind == "tower" or kind == "cemetery" else l


# --- Wachturm-Werte je Stufe ----------------------------------------------------
func tower_damage(l := -1) -> float:
	return Config.tower_damage * (1.0 + Config.tower_damage_per_level * ((level if l < 0 else l) - 1))


func tower_range(l := -1) -> float:
	return Config.tower_range + Config.tower_range_per_level * ((level if l < 0 else l) - 1)


func tower_interval(l := -1) -> float:
	return Config.tower_interval * pow(Config.tower_interval_per_level, (level if l < 0 else l) - 1)


## Beschreibung der Stufe l (für den Bau-/Verbessern-Knopf).
func description(l := 1) -> String:
	match kind:
		"storehouse": return "+%d Lagerplatz für Holz und Nahrung" % (Config.storehouse_bonus * l)
		"field": return "%d Rasterfelder, %s – säen (1 Saatgut), wachsen, ernten (%d Garben je Feld)" % [
				cell_count(), _places(l), Config.field_yield]
		"barn": return "%s, drischt je 1 Garbe alle %d s zu Getreide (bzw. Saatgut, solange es fehlt)" % [
				_places(l), int(Config.barn_seconds)]
		"granary": return "+%d Platz für Getreide und für Saatgut" % (Config.granary_bonus * l)
		"meadow": return "%d Rasterfelder, %s – mähen Heu (%d je Rasterfeld), das Gras wächst in %d s nach" % [
				cell_count(), _places(l), Config.meadow_yield, int(Config.meadow_grow_seconds)]
		"cattle": return "Platz für %d Ochsen/Kühe, 1 Melker – Kuh gibt %d Milch am Tag, Rinder fressen %d Heu, geben Mist" % [
				stall_room(l), int(Config.milk_per_cow), int(Config.hay_cattle)]
		"pigsty": return "Platz für %d Schweine – vermehren sich nachts, fressen %d Heu, geben Mist (Fleischreserve)" % [
				stall_room(l), int(Config.hay_pig)]
		"henhouse": return "Platz für %d Hühner, 1 Hühnermagd – je Huhn %.1f Eier am Tag (picken selbst)" % [
				stall_room(l), Config.eggs_per_hen]
		"claypit": return "%s, je 1 Lehm alle %d s (für Ställe, später Fachwerk)" % [_places(l), int(Config.claypit_seconds)]
		"bakery", "brewery", "sawmill", "charcoal", "smelter", "smithy", "smokehouse", "dairy", "saltworks", "weaver", "mill", "tannery":
			return "%s, je %s alle %d s" % [_places(l), recipe_text(kind), int(recipe(kind)["secs"])]
		"quarry": return "%s, je 1 Stein alle %d s – haut Mühlsteine (%d Stein), solange einer gebraucht wird" % [
				_places(l), int(Config.quarry_seconds), Config.millstone_stone]
		"apiary": return "%s, je 1 Honig alle %d s" % [_places(l), int(Config.apiary_seconds)]
		"orchard": return "%s, je %d Obst alle %d s" % [_places(l), Config.orchard_fruit, int(Config.orchard_seconds)]
		"fishpond": return "%s, je %d Fisch alle %d s" % [_places(l), Config.fishpond_fish, int(Config.fishpond_seconds)]
		"fisherhut": return "draußen am Bach: %s, je 1 Fisch alle %d s – nur bei Tag, wer draußen ist; Patrouillen in der Nähe = Begleitschutz (+%d %%)" % [
				_places(l), int(Config.fisherhut_seconds), roundi(Config.escort_speed * 100)]
		"orepit": return "draußen an der Erzader (Graue Klippen): %s, je 1 Eisenerz alle %d s – nur bei Tag, wer draußen ist; Patrouillen in der Nähe = Begleitschutz (+%d %%)" % [
				_places(l), int(Config.orepit_seconds), roundi(Config.escort_speed * 100)]
		"claystich": return "draußen am Bachufer: %s, je 1 Lehm alle %d s – nur bei Tag, wer draußen ist; Patrouillen in der Nähe = Begleitschutz (+%d %%)" % [
				_places(l), int(Config.claystich_seconds), roundi(Config.escort_speed * 100)]
		"herbgarden": return "%s, je %d Heilkräuter alle %d s" % [_places(l), Config.herbgarden_herbs, int(Config.herbgarden_seconds)]
		"alchemist": return "%s, je %s alle %d s – mit Honig, Holzkohle oder Bier auch Honig-, Licht- und Kampftränke; der Held füllt am Feuer seine Tränke aus dem Lager auf" % [
				_places(l), recipe_text(kind), int(Config.alchemist_seconds)]
		"doghouse": return "Der Hund bellt %d s, bevor eine Belagerung beginnt" % int(Config.dog_warning)
		"cemetery": return "Platz für %d Gräber – Trauer vergeht schneller, Trauernde besuchen das Grab. 1 Totengräber: bestattet die Toten (Trauerfeier) und pflegt die Gräber" % (Config.cemetery_graves * l)
		"infirmary": return "%d Heiler: lernen hier das Heilen, laufen dann mit der Patrouille mit und heilen Bewohner, Wachen und Patrouillen (%d Leben alle %d s)" % [
				Config.healer_places * l, int(Config.healer_amount), int(Config.healer_interval)]
		"guardhouse": return "%d Plätze für Patrouillen (je 1 Speer + 1 Bogen) – sie laufen draußen vor der Mauer zu den Sammlern" % (
				Config.patrol_per_level * l)
		"pottery": return "%s, je %s alle %d s – Töpfe lassen Vorräte langsamer verderben" % [
				_places(l), recipe_text(kind), int(Config.pottery_seconds)]
		"festground": return "Hier feiert das Dorf: Dorffest im Lager-Menü ansetzen (Stimmung +%d für %s Tage)" % [
				int(Config.feast_mood), str(Config.feast_days)]
		"butcher": return "%s – schlachtet alle %d s ein Tier ohne Stallplatz (mind. %d je Art bleiben): Fleisch und Häute" % [
				_places(l), int(Config.butcher_seconds), Config.butcher_keep]
		"sheepfold": return "Platz für %d Schafe, 1 Schäfer – je Schaf %.1f Wolle am Tag, fressen %d Heu" % [
				stall_room(l), Config.wool_per_sheep, int(Config.hay_sheep)]
		"flax": return "%d Rasterfelder, %s – Flachs wächst in %d s von selbst nach, %d je Rasterfeld" % [
				cell_count(), _places(l), int(Config.flax_grow_seconds), Config.flax_yield]
		"church": return "Stimmung +%d für alle, Trauer vergeht doppelt so schnell" % int(Config.church_mood + 2.0 * (l - 1))
		"commons": return "+%d Platz für alles im Lager" % (Config.commons_bonus * l)
		"mine": return "%s, je 1 Eisenerz alle %d s (aus dem Fels unter der Mauer)" % [_places(l), int(Config.mine_seconds)]
		"timber": return "%d Betten für Bewohner ohne eigenes Haus – sicher und gemütlich (Stimmung +%d)" % [
				Config.timber_beds * l, int(Config.timber_mood)]
		"garden": return "%s, je 1 Gemüse alle %d s (ohne Saatgut)" % [_places(l), int(Config.garden_seconds)]
		"kitchen":
			if l >= 2:
				return "Gasthaus: %s kochen Brei, Bewohner essen hier – 1 Nahrung sättigt +%d %%, Stimmung +%d" % [
						_places(l), roundi(Config.tavern_satiety_per_level * (l - 1) * 100), roundi(Config.tavern_mood * (l - 1))]
			return "%s, je 1 Brei alle %d s aus 1 Getreide (Getreide ist roh nicht essbar)" % [_places(l), int(Config.kitchen_seconds)]
		"woodcutter":
			if l >= 3:
				return "Försterei: %s – fällen Bäume und pflanzen nach (1 Setzling je %d Holz, wächst in %d Tagen nach)" % [
						_places(l), Config.replant_wood, roundi(Config.tree_regrow / Config.day_length)]
			return "%s – fällen Bäume bis %d m um die Hütte (nur hinter der Mauer)" % [_places(l), int(Config.hut_radius)]
		"gatherer":
			if l >= 3:
				return "Pilzzucht: %s – Pilzstellen bis %d m um die Hütte wachsen %d× so schnell nach" % [
						_places(l), int(Config.hut_radius), roundi(Config.mushroom_farm_factor)]
			return "%s – sammeln Pilze bis %d m um die Hütte (nur hinter der Mauer)" % [_places(l), int(Config.hut_radius)]
		"shelter": return "%d Schlafplätze für Bewohner ohne eigenes Haus (schlafen wie zu Hause)" % (Config.shelter_beds * l)
		"scrapyard": return "%s, je +1 Holz alle %d s" % [_places(l), int(Config.scrapyard_seconds_per_wood)]
		"mushroom": return "%s, je +1 Nahrung alle %d s" % [_places(l), int(Config.mushroom_seconds_per_food)]
		"tavern": return "Bewohner essen hier: 1 Nahrung sättigt +%d %%, Stimmung +%d" % [
				roundi(Config.tavern_satiety_per_level * l * 100), roundi(Config.tavern_mood * l)]
		"carts": return "%d Karren (je %d Waren) – fahren große Ladungen im Lager, mit Ochsen schneller" % [
				capacity(l), Config.cart_capacity]
		"workshop":
			var bows := "%s, je 1 Bogen alle %d s (%d Holz) oder %d Pfeile alle %d s (1 Holz)" % [_places(l),
				int(Config.bow_craft_seconds), Config.bow_wood_cost, Config.arrows_per_wood, int(Config.arrow_craft_seconds)]
			if l >= 2:
				return "Schmiede: " + bows + " – dazu Werkzeug (1 Eisen + %d Holzkohle), Speere, Laternen, Ausrüstung für Held und Wachen, Runenwörter" % Config.smithy_coal
			return bows
		"tower": return "Schaden %d · Reichweite %d m · alle %.1f s (braucht Bewohner)" % [
				roundi(tower_damage(l)), roundi(tower_range(l)), tower_interval(l)]
		"spikepit": return "Falle vor der Mauer: Gegner nehmen %d Schaden (wächst mit ihrer Stärke) und laufen darin langsam – hält %d Gegner aus, am Morgen repariert (%s)" % [
				roundi(Config.spike_damage), Config.spike_charges, trap_repair_text("spikepit")]
		"snare": return "Falle vor der Mauer: hält einen Gegner %d s fest (auch Brecher, Bosse kürzer) – am Morgen neu gespannt (%s)" % [
				roundi(Config.snare_root), trap_repair_text("snare")]
		"pitch": return "Falle vor der Mauer: fängt Feuer, wenn Gegner darin stehen und der Held, eine brennende Fackel oder ein Wachturm bis %d m nah ist – brennt %d s. Am Morgen neu gefüllt (%s)" % [
				roundi(Config.pitch_ignite_range), roundi(Config.pitch_burn), trap_repair_text("pitch")]
		"scarecrow": return "Verscheucht Aschkrähen bis %d m – sie rauben dann nichts vom Lagerplatz" % roundi(Config.scarecrow_radius)
		"outpost": return "%d Turmwachen: jede schießt" % Config.outpost_guards + " in der Arbeitszeit von oben (Schaden %d · %d m), Fackel oben hält Gegner fern (Lichtfresser können sie löschen)" % [
				roundi(Config.outpost_damage), roundi(Config.outpost_range)]
	return ""


func _places(l: int) -> String:
	var n := capacity(l)
	return "1 Arbeitsplatz" if n == 1 else "%d Arbeitsplätze" % n


func _ready() -> void:
	add_to_group("buildings")
	Lights.register_occluder.call_deferred(self)
	_plot = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(SIZE, SIZE) if house_size == Vector3.ZERO else Vector2(house_size.x + 0.6, house_size.z + 0.6)
	if has_cells():
		pm.size = footprint()
		_init_cells()
	_plot.mesh = pm
	var mat := StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # 20. Chat: beleuchtet wie der Boden (leuchtete sonst als helles Viereck)
	mat.albedo_color = Color(0.85, 0.65, 0.4, 0.28)
	mat.render_priority = Material.RENDER_PRIORITY_MIN   # 20. Chat: unter der Dunkelheit (leuchtete sonst durch)
	_plot.material_override = mat
	_plot.position.y = 0.02
	add_child(_plot)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 32
	_label.outline_size = 10
	_label.position.y = 1.2
	_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_label.modulate = Color(1, 1, 1, 0.95)
	add_child(_label)
	_sub = Label3D.new()
	_sub.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_sub.fixed_size = true
	_sub.pixel_size = 0.0009
	_sub.font_size = 21
	_sub.outline_size = 7
	_sub.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	_sub.modulate = Color(1, 0.85, 0.6, 0.75)
	_label.add_child(_sub)
	if not built:
		_make_site()
	_update_label()


## Baustelle: vier Gerüstpfosten, ein Querbalken und ein Fortschrittsbalken.
func _make_site() -> void:
	_site = Node3D.new()
	add_child(_site)
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.5, 0.36, 0.22)
	var half := footprint() / 2.0
	var post_h := 0.7 if has_cells() else 2.2   # Feld: nur Pflöcke an den Ecken
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var m := MeshInstance3D.new()
			var bm := BoxMesh.new()
			bm.size = Vector3(0.12, post_h, 0.12)
			m.mesh = bm
			m.material_override = wood
			m.position = Vector3(sx * half.x, post_h / 2.0, sz * half.y)
			_site.add_child(m)
	for sz in ([] if has_cells() else [-1, 1]):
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
		var t := "Baustelle: %s" % display_name()
		var c := build_cost()
		if progress > 0.0:
			t += "\nwird gebaut – %d %%" % roundi(site_fraction() * 100.0)
		if has_site_work() and builders.is_empty():
			t += "\n(wartet auf Bauleute)"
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
	var t := display_name() + (" (St. %d)" % level if level > 1 and not is_inn() and not has_forge() else "") \
			+ (" (St. %d)" % (level - 1) if has_forge() and level > 2 else "") \
			+ (" (St. %d)" % inn_level() if inn_level() > 1 else "")
	if needs_worker() and resting:
		t += "\n(ruht – %s)" % rest_reason()
	elif needs_worker():
		if workers.is_empty():
			t += "\n(kein Bewohner)"
		elif capacity() > 1:
			t += "\n%d/%d Bewohner" % [workers.size(), capacity()]
		if burial_text() != "":
			t += "\n" + burial_text()
	if has_cells():
		t = "%s (%d×%d)" % [display_name(), cells.x, cells.y] + t.substr(display_name().length())
		var parts := []
		if _ripe_cells() > 0:
			parts.append(("reif %d" if is_field() else "schnittreif %d") % _ripe_cells())
		if _growing_cells() > 0:
			parts.append("wächst %d" % _growing_cells())
		if _bare_cells() > 0:
			parts.append("leer %d" % _bare_cells())
		var dung := cell_mist.count(1)
		if dung > 0:
			parts.append("gedüngt %d" % dung)
		t += "\n" + " · ".join(parts)
		if input.get("saatgut", 0.0) >= 1.0:
			t += "\nSaatgut da: %d" % int(input["saatgut"])
		if input.get("mist", 0.0) >= 1.0:
			t += "\nMist da: %d" % int(input["mist"])
	if is_stall() and built:
		var a := []
		for sp in ["ochse", "kuh", "schwein", "huhn", "schaf"]:
			if animals.get(sp, 0) > 0:
				a.append("%d %s" % [animals[sp], get_parent().animal_name(sp, animals[sp]) if get_parent().has_method("animal_name") else sp])
		t += "\n" + (", ".join(a) if not a.is_empty() else "leer") + " (Platz %d)" % stall_room()
		if hay_per_day() > 0.0:
			t += "\nHeu da: %d" % int(input.get("heu", 0.0)) + ("  – zu wenig Heu: keine Milch, kein Mist" if not fed and kind == "cattle" else ("  – zu wenig Heu" if not fed else ""))
	for g in output:
		if output[g] >= 1.0:
			t += "\n%d %s zum Abholen%s" % [int(output[g]), Goods.name_of(g), " (voll)" if output[g] >= output_cap() else ""]
	if kind == "workshop" and built:
		t += "\nHolz da: %d" % int(input.get("holz", 0.0))
		if has_forge():
			var fj := forge_job(get_parent())
			if not fj.is_empty():
				var have := []
				for g in fj["in"]:
					if g != "holz":
						have.append("%s %d" % [Goods.name_of(g), int(input.get(g, 0.0))])
				t += "\nschmiedet: %s%s" % [Goods.name_of(fj["out"]), (" (" + " · ".join(have) + ")") if not have.is_empty() else ""]
	if kind == "kitchen" and built:
		t += "\nGetreide da: %d" % int(input.get("getreide", 0.0))
	if is_crafter() and built and kind != "mine":
		var have := []
		for g in my_recipe()["in"]:
			have.append("%s %d" % [Goods.name_of(g), int(input.get(g, 0.0))])
		t += "\nda: " + " · ".join(have)
	if kind == "barn" and built:
		t += "\nGarben da: %d" % int(input.get("garben", 0.0))
	if is_trap(kind) and built:
		t += "\n" + _trap_label()
	_set_label(t, 6.8 if kind == "church" else 4.6 if kind == "outpost" else 4.4 if kind == "tower" or kind == "timber" else (1.4 if has_cells() or kind == "garden" or kind == "claypit" or kind == "claystich" or is_trap(kind) else 3.2))


## Beschriftung über dem Gebäude (Wunsch Max, zwölfter Chat): erste Zeile = Name in Weiß, der Rest kleiner darunter.
func _set_label(t: String, y: float) -> void:
	var cut := t.find("\n")
	_label.text = t if cut < 0 else t.substr(0, cut)
	_sub.text = "" if cut < 0 else t.substr(cut + 1)
	_label.position.y = y


## Bauen bzw. eine Stufe verbessern (Kosten zieht die Festung ab).
func improve() -> void:
	if level == 0:
		_build_house()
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
	if kind == "kitchen" and level == 2:
		_make_inn()
	if kind == "workshop" and level == 2:
		_make_forge()   # 23. Chat: aus der Werkstatt wird eine Schmiede
	if is_stall() and _herd == null:
		_herd = AnimalsScript.new()
		add_child(_herd)
		_herd.area = Rect2(-1.6, -0.1, 3.2, 1.8)   # der Pferch vor dem Stall
		_herd.set_animals(animals)
	_add_flag()
	_update_label()


func _build_house() -> void:
	_plot.visible = false
	_house = Node3D.new()
	add_child(_house)
	var wall := StandardMaterial3D.new()
	wall.albedo_color = Color(0.32, 0.27, 0.22)
	var roof := StandardMaterial3D.new()
	roof.albedo_color = Color(0.2, 0.15, 0.12)
	if has_cells():
		_build_field()
		return
	if kind == "garden":
		_build_garden(wall)
		return
	if kind == "claypit":
		_build_claypit(wall)
		return
	if is_stall():
		_build_stall(wall, roof)
		return
	if kind == "tower":
		_add_box(Vector3(2, 4, 2), Vector3(0, 2, 0), wall)
		_add_box(Vector3(2.6, 0.4, 2.6), Vector3(0, 4.2, 0), roof)
	elif kind == "outpost":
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
	elif is_trap(kind) or kind == "scarecrow":
		_build_trap(wall, roof)
	elif kind == "fisherhut":
		_build_fisherhut(wall, roof)
	elif kind == "claystich":
		_build_claystich(wall)
	elif kind == "orepit":
		_build_orepit(wall)
	elif kind == "barn":
		# Scheune: größer, hohes Dach, großes Tor zur Feuerseite, Garbenstapel davor
		_add_box(Vector3(3.6, 2.4, 3.2), Vector3(0, 1.2, 0), wall)
		_add_box(Vector3(4.0, 0.5, 3.6), Vector3(0, 2.6, 0), roof)
		_add_box(Vector3(2.6, 0.5, 2.4), Vector3(0, 3.0, 0), roof)
		var sheaf := StandardMaterial3D.new()
		sheaf.albedo_color = Color(0.85, 0.7, 0.3)
		for i in 3:
			_add_box(Vector3(0.35, 0.6, 0.35), Vector3(-0.6 + i * 0.6, 0.3, 1.85), sheaf)
	elif kind == "granary":
		# Kornspeicher: auf Stelzen (gegen Mäuse und Nässe)
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				_add_box(Vector3(0.22, 0.8, 0.22), Vector3(sx * 1.3, 0.4, sz * 1.1), wall)
		_add_box(Vector3(3.0, 1.6, 2.6), Vector3(0, 1.6, 0), wall)
		_add_box(Vector3(3.4, 0.35, 3.0), Vector3(0, 2.55, 0), roof)
	elif kind == "charcoal":
		_build_charcoal(wall)
	elif kind == "mine":
		_build_mine(wall, roof)
	elif kind == "smelter":
		_build_smelter(wall)
	elif kind == "timber":
		_build_timber(roof)
	elif kind == "quarry":
		_build_quarry(wall)
	elif kind == "apiary":
		_build_apiary(wall, roof)
	elif kind == "orchard":
		_build_orchard(wall)
	elif kind == "fishpond":
		_build_fishpond(wall)
	elif kind == "pottery":
		_build_pottery(wall, roof)
	elif kind == "herbgarden":
		_build_herbgarden(wall)
	elif kind == "alchemist":
		_build_alchemist(wall, roof)
	elif kind == "doghouse":
		_build_doghouse(wall, roof)
		if get_node_or_null("Hund") == null:
			var dog := Node3D.new()
			dog.set_script(DogScript)
			dog.name = "Hund"
			add_child(dog)
			dog.position = Vector3(0.8, 0, 1.4)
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
	elif kind == "commons":
		_add_box(Vector3(3.6, 2.6, 3.4), Vector3(0, 1.3, 0), wall)
		_add_box(Vector3(4.0, 0.4, 3.8), Vector3(0, 2.8, 0), roof)
		_add_box(Vector3(3.0, 0.4, 2.8), Vector3(0, 3.2, 0), roof)
		_add_box(Vector3(1.4, 1.8, 0.06), Vector3(0, 0.9, 1.72), roof)   # großes Tor
	elif kind == "saltworks":
		_build_saltworks(wall)
	elif house_size != Vector3.ZERO:
		# repariertes Gebäude in der alten Ruine: so groß wie die Ruine
		var hs := house_size
		_add_box(Vector3(hs.x, 2.0, hs.z), Vector3(0, 1.0, 0), wall)
		_add_box(Vector3(hs.x + 0.4, 0.3, hs.z + 0.4), Vector3(0, 2.2, 0), roof)
	elif kind == "shelter":
		# Unterstand: offenes Dach auf vier Pfosten, darunter Schlafplätze
		for sx in [-1, 1]:
			for sz in [-1, 1]:
				_add_box(Vector3(0.18, 2.0, 0.18), Vector3(sx * 1.6, 1.0, sz * 1.4), wall)
		_add_box(Vector3(3.8, 0.25, 3.4), Vector3(0, 2.1, 0), roof)
		var straw := StandardMaterial3D.new()
		straw.albedo_color = Color(0.6, 0.52, 0.3)
		for i in 4:
			_add_box(Vector3(0.7, 0.12, 1.8), Vector3(-1.2 + i * 0.8, 0.06, 0), straw)
	else:
		_add_box(Vector3(3.4, 2.0, 3.0), Vector3(0, 1.0, 0), wall)
		_add_box(Vector3(3.8, 0.3, 3.4), Vector3(0, 2.2, 0), roof)
		if kind == "kitchen":
			# Kochfeuer mit Kessel vor dem Haus
			var ember := StandardMaterial3D.new()
			ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			ember.albedo_color = Color(1.0, 0.5, 0.15)
			_add_box(Vector3(0.6, 0.15, 0.6), Vector3(0, 0.08, 1.9), ember)
			var pot := StandardMaterial3D.new()
			pot.albedo_color = Color(0.15, 0.15, 0.17)
			_add_box(Vector3(0.5, 0.4, 0.5), Vector3(0, 0.4, 1.9), pot)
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
		if kind == "woodcutter":
			# Holzstapel neben der Hütte
			var logs := StandardMaterial3D.new()
			logs.albedo_color = Color(0.5, 0.32, 0.18)
			for i in 3:
				_add_box(Vector3(1.4, 0.22, 0.22), Vector3(0, 0.12 + i * 0.22, 1.75), logs)
		if kind == "mushroom" or kind == "gatherer":
			# leuchtende Pilze vor dem Keller
			var glow := StandardMaterial3D.new()
			glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			glow.albedo_color = Color(0.5, 0.9, 0.8)
			for i in 3:
				var s := MeshInstance3D.new()
				var sm := SphereMesh.new()
				sm.radius = 0.18
				sm.height = 0.2
				s.mesh = sm
				s.material_override = glow
				s.position = Vector3(-0.8 + i * 0.6, 0.15, 1.8)
				_house.add_child(s)
	if is_trap(kind) or kind == "scarecrow":
		return   # Fallen und Vogelscheuche: man (und Gegner) läuft darüber bzw. daran vorbei
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.2, 3, 2.2) if kind == "tower" else (Vector3(house_size.x, 3, house_size.z) \
			if house_size != Vector3.ZERO else Vector3(3.4, 3, 3.0))
	shape.shape = box
	shape.position.y = 1.5
	body.add_child(shape)
	_house.add_child(body)


## Feld: brauner Acker mit einem Pflanzenbüschel je Rasterfeld (wächst sichtbar, reif = golden),
## Pflöcke an den Ecken. Man kann darüber laufen (keine Kollision).
func _build_field() -> void:
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.3, 0.22, 0.14) if is_field() else Color(0.22, 0.32, 0.16)
	var fp := footprint()
	_add_box(Vector3(fp.x - 0.1, 0.06, fp.y - 0.1), Vector3(0, 0.03, 0), soil)
	var stake := StandardMaterial3D.new()
	stake.albedo_color = Color(0.45, 0.33, 0.2)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_add_box(Vector3(0.1, 0.6, 0.1), Vector3(sx * fp.x / 2.0, 0.3, sz * fp.y / 2.0), stake)
	_crop_mats.clear()
	var cols := [Color(0.35, 0.6, 0.25), Color(0.85, 0.72, 0.3)] if is_field() else [Color(0.3, 0.55, 0.22), Color(0.6, 0.7, 0.3)]
	if kind == "flax":
		cols = [Color(0.35, 0.6, 0.3), Color(0.45, 0.55, 0.9)]   # reif: blau blühender Flachs
	for c in cols:   # wächst, reif
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		_crop_mats.append(m)
	var bm := BoxMesh.new()
	bm.size = Vector3(1.5, 1.0, 1.5)
	_crops.clear()
	for i in cell_count():
		var m := MeshInstance3D.new()
		m.mesh = bm
		m.position = _cell_local(i)
		if kind == "meadow":
			m.scale = Vector3(1, 0.5, 1)
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		m.visible = false
		_house.add_child(m)
		_crops.append(m)
	_update_crops()


## Aus der Kochstelle wird ein Gasthaus: Tische und Bänke vor dem Haus, ein Schild mit Krug.
func _make_inn() -> void:
	if _house == null:
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.45, 0.3, 0.18)
	var d := work_spot() - global_position
	d.y = 0
	var side := d.normalized().cross(Vector3.UP)
	for k in [-1, 1]:
		var p: Vector3 = d.normalized() * 2.6 + side * 1.4 * k
		_add_box(Vector3(1.0, 0.08, 0.7), p + Vector3(0, 0.7, 0), wood)          # Tisch
		_add_box(Vector3(0.12, 0.7, 0.12), p + Vector3(0, 0.35, 0), wood)
		for s in [-1, 1]:
			_add_box(Vector3(1.0, 0.08, 0.25), p + d.normalized() * 0.6 * s + Vector3(0, 0.4, 0), wood)   # Bänke
	var sign := StandardMaterial3D.new()
	sign.albedo_color = Color(0.85, 0.6, 0.25)
	_add_box(Vector3(0.08, 1.2, 0.08), d.normalized() * 1.9 + side * 1.9 + Vector3(0, 1.8, 0), wood)
	_add_box(Vector3(0.6, 0.5, 0.06), d.normalized() * 1.9 + side * 1.9 + Vector3(0, 2.3, 0), sign)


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


## Hausgarten: niedriger Zaun, vier Beete mit Gemüse.
func _build_garden(wall: Material) -> void:
	var soil := StandardMaterial3D.new()
	soil.albedo_color = Color(0.32, 0.24, 0.15)
	var leaf := StandardMaterial3D.new()
	leaf.albedo_color = Color(0.35, 0.65, 0.28)
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 0.5, 3.6), Vector3(sx * 1.8, 0.25, 0), wall)
		_add_box(Vector3(3.6, 0.5, 0.08), Vector3(0, 0.25, sx * 1.8), wall)
	for i in 4:
		var p := Vector3(-0.8 + (i % 2) * 1.6, 0, -0.8 + (i / 2) * 1.6)
		_add_box(Vector3(1.2, 0.15, 1.2), p + Vector3(0, 0.075, 0), soil)
		_add_box(Vector3(0.9, 0.3, 0.9), p + Vector3(0, 0.3, 0), leaf)


## Pro Stufe ein Fähnchen auf dem Dach (man sieht die Stufe von Weitem).
func _add_flag() -> void:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.85, 0.45, 0.2)
	if has_cells() or kind == "garden" or kind == "claypit":
		return   # Feld, Wiese, Garten und Grube haben kein Dach
	var top := 4.4 if kind == "tower" else (3.25 if kind == "barn" else (2.05 if is_stall() else 2.35))
	if kind == "timber":
		top = 4.05
	elif kind == "charcoal" or kind == "smelter":
		top = 2.0
	elif kind == "mine" or kind == "quarry" or kind == "saltworks":
		top = 1.8
	elif kind == "church":
		top = 6.6
	elif kind == "commons":
		top = 3.4
	elif kind == "apiary":
		top = 1.5
	elif kind == "orchard" or kind == "festground":
		top = 3.2
	elif kind == "fishpond":
		top = 0.6
	elif kind == "pottery" or kind == "alchemist":
		top = 2.6
	elif kind == "herbgarden":
		top = 0.8
	elif kind == "doghouse":
		top = 1.3
	elif kind == "cemetery":
		top = 1.0
	var x := -0.7 + 0.7 * _flags.size()
	var pole := _add_box(Vector3(0.06, 0.9, 0.06), Vector3(x, top + 0.45, 0), m)
	var flag := _add_box(Vector3(0.4, 0.25, 0.04), Vector3(x + 0.2, top + 0.75, 0), m)
	_flags.append(pole)
	_flags.append(flag)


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
	return "bestattet %s (%d %%)" % [fort.burials[0], int(100.0 * burial_t / maxf(Config.burial_seconds, 1.0))]


## Wachturm: Standplatz oben auf dem Dach (für den Hüter).
func top_position() -> Vector3:
	if kind == "outpost":
		return global_position + Vector3(-0.2, 3.0, -0.2)   # Plattform des kleinen Wachturms (21. Chat)
	return global_position + Vector3(0, 4.4, 0)


## Kann der Held hinauf? (großer Wachturm seit Etappe 4, kleiner Wachturm draußen seit dem 21. Chat)
func climbable() -> bool:
	return built and (kind == "tower" or kind == "outpost")


## Wachturm: so viel weiter reicht der Hüter, wenn er oben steht.
func climb_range_bonus() -> float:
	if kind == "outpost":
		return Config.outpost_climb_range
	return Config.tower_climb_range + Config.tower_climb_range_per_level * (level - 1)


## Stelle, an der Bewohner arbeiten und der Hüter verbessern kann (vor dem Gebäude, Richtung Feuer).
func work_spot() -> Vector3:
	if has_cells():
		return global_position + _cell_local(_next_work_cell())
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
			if is_instance_valid(w) and not w.on_break and not w.is_carrying():
				w.accomplish(Config.pride_work, true)
	return out


func _advance(dt: float) -> Dictionary:
	var out := {"made": 0, "bows": 0}
	if not built or workers.is_empty():
		return out
	var work := 0.0                # Arbeitskraft: jeder Bewohner nach Stimmung, Fleiß und Übung
	var cat := skill_cat()
	for w in workers:
		if is_outwork(kind) and not (is_instance_valid(w) and w.is_on_watch()):
			continue   # 22. Chat: draußen zählt nur, wer wirklich draußen am Bach steht
		if is_instance_valid(w) and not w.is_carrying() and not w.on_break:   # wer trägt oder Pause macht, arbeitet nicht
			work += w.efficiency() * w.skill_factor(cat)
			w.train(cat, dt * Config.work_share)   # dt läuft in der Arbeitszeit schneller – zurück auf echte Sekunden
	match kind:
		"scrapyard":
			out["made"] = _produce("holz", dt * work, Config.scrapyard_seconds_per_wood)
		"cemetery":
			_burial_work(dt * work)
		"mushroom":
			out["made"] = _produce("pilze", dt * work, Config.mushroom_seconds_per_food)
		"garden":
			out["made"] = _produce("gemuese", dt * work, Config.garden_seconds)
		"field":
			out["made"] = _field_work(dt * work)
		"meadow", "flax":
			out["made"] = _meadow_work(dt * work)
		"claypit":
			out["made"] = _produce("lehm", dt * work, Config.claypit_seconds)
		"claystich":
			out["made"] = _produce("lehm", dt * work, Config.claystich_seconds)
		"orepit":
			out["made"] = _produce("eisenerz", dt * work, Config.orepit_seconds)
		"fisherhut":
			out["made"] = _produce("fisch", dt * work, Config.fisherhut_seconds)
			if out["made"] > 0:
				Sfx.play_at("splash", global_position + Vector3(1.5, 0, 0), 0.0, 0.12)
		"cattle", "pigsty", "henhouse":
			_stall_work(dt * work)
		"barn":
			# dreschen: 1 Garbe -> 1 Getreide, oder Saatgut, solange davon zu wenig zurückgelegt ist
			var fort := get_parent()
			_timer += dt * work
			while _timer >= Config.barn_seconds:
				var g := "saatgut" if fort.seed_wanted() > 0.0 else "getreide"
				if input.get("garben", 0.0) < 1.0 or output.get(g, 0.0) >= OUTPUT_MAX:
					_timer = Config.barn_seconds
					break
				_timer -= Config.barn_seconds
				input["garben"] -= 1.0
				output[g] = output.get(g, 0.0) + 1.0
				out["made"] += 1
				_update_label()
		"bakery", "brewery", "sawmill", "charcoal", "mine", "smelter", "smithy", "smokehouse", "dairy", "saltworks", "weaver", "quarry", "mill", "tannery", "apiary", "orchard", "fishpond", "pottery", "herbgarden", "alchemist":
			out["made"] = _craft(dt * work)
		"butcher":
			_timer += dt * work
			while _timer >= Config.butcher_seconds:
				var got: Dictionary = get_parent().butcher_one() if output_cap() - output.get("fleisch", 0.0) >= 10.0 else {}
				if got.is_empty():
					_timer = Config.butcher_seconds
					break
				_timer -= Config.butcher_seconds
				for g in got:
					output[g] = output.get(g, 0.0) + got[g]
				out["made"] += 1
				_update_label()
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
					and fort.amount("pfeile") < Config.arrow_stock_target * 0.3 and input.get("holz", 0.0) >= 1.0):
				out["made"] = _craft(dt * work, fj)
				return out
			_timer += dt * work
			while true:
				var arrows: float = fort.amount("pfeile") + out.get("arrows", 0)
				var bow_need: bool = fort.bows_total() + out["bows"] < fort.residents.size()
				var arrow_need: bool = arrows < Config.arrow_stock_target
				var bow: bool = bow_need and not (arrow_need and arrows < Config.arrow_stock_target * 0.3)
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
	var secs: float = maxf(r["secs"], 1.0)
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
			use = use.slice(0, 1)             # Weberei: Flachs oder Wolle – was gerade da ist
			ok = ok and not use.is_empty()
		elif use.size() < r["in"].size():
			ok = false
		if not ok:
			_timer = secs   # wartet auf Zutaten bzw. bis abgeholt ist
			break
		_timer -= secs
		for g in use:
			input[g] -= r["in"][g]
		output[o] = output.get(o, 0.0) + r["n"]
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


## So viel darf am Gebäude liegen, bevor es wartet. Feld: die ganze Ernte.
func output_cap() -> float:
	if is_field():
		return float(cell_count() * (Config.field_yield + Config.field_mist_bonus))
	if is_meadow():
		return float(maxi(cell_count() * meadow_yield(), 8))
	if kind == "butcher":
		return 20.0                      # ein Rind gibt 10 Fleisch auf einmal
	return OUTPUT_MAX


## Wie viel kann noch abgeholt werden (ohne das schon Reservierte)?
func output_free(good: String) -> float:
	return output.get(good, 0.0) - reserved.get(good, 0.0)


## Was verarbeitet das Gebäude (Träger bringen es vom Lagerplatz)? "" = nichts.
func input_good() -> String:
	return {"workshop": "holz", "kitchen": "getreide", "field": "saatgut", "barn": "garben",
			"cattle": "heu", "pigsty": "heu", "sheepfold": "heu"}.get(kind, "")


## Alle Güter, die Träger herbringen sollen (Werkstätten der Stufen 4–5 brauchen mehrere).
func input_goods() -> Array:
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
	var per: float = my_recipe()["in"].get(g, 0)
	return maxf(per * 3.0 - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)   # Vorrat für 3 Durchgänge


## Wie viel soll vorrätig sein? Werkstatt: Holz für zwei Bögen · Kochstelle: Getreide für 6 Brei.
func input_wanted() -> float:
	var g := input_good()
	if kind == "barn":
		return garben_room()
	if kind == "cattle" or kind == "pigsty" or kind == "sheepfold":
		# Heu für 2 Tage vorrätig halten (gefüttert wird auch ohne Arbeiter)
		if not built:
			return 0.0
		return maxf(ceilf(hay_per_day() * 2.0) - input.get("heu", 0.0) - incoming.get("heu", 0.0), 0.0)
	if g == "" or not built or resting or workers.is_empty():
		return 0.0
	var want := Config.bow_wood_cost * 2.0 if kind == "workshop" else 6.0
	if is_field():
		want = _bare_cells()           # Saatgut für jedes leere Rasterfeld
	return maxf(want - input.get(g, 0.0) - incoming.get(g, 0.0), 0.0)


## Scheune: so viele Garben passen noch hinein (auch was gerade gebracht wird, zählt).
func garben_room() -> float:
	if kind != "barn" or not built:
		return 0.0
	return maxf(BARN_IN_MAX - input.get("garben", 0.0) - incoming.get("garben", 0.0), 0.0)


# --- Getreidefeld (Etappe 6 der Mauer) ------------------------------------------------

func _init_cells() -> void:
	if cell_state.size() != cell_count():
		cell_state.resize(cell_count())
		cell_state.fill(0)
		cell_t.resize(cell_count())
		cell_t.fill(0.0)
		cell_mist.resize(cell_count())
		cell_mist.fill(0)


## Feld: so viel Mist wird noch gebraucht (für jedes ungedüngte Rasterfeld, das als Nächstes gesät wird).
func mist_wanted() -> float:
	if not is_field() or not built or workers.is_empty():
		return 0.0
	var want := 0
	for i in cell_count():
		if cell_state[i] == 0 and cell_mist[i] == 0:
			want += 1
	return maxf(want - input.get("mist", 0.0) - incoming.get("mist", 0.0), 0.0)


## Mitte eines Rasterfelds (relativ zum Feld).
func _cell_local(i: int) -> Vector3:
	var cx := i % maxi(cells.x, 1)
	var cz := i / maxi(cells.x, 1)
	return Vector3(-cells.x + 1.0 + cx * 2.0, 0, -cells.y + 1.0 + cz * 2.0)


func _count_cells(st: int) -> int:
	return cell_state.count(st)


func _bare_cells() -> int:
	return _count_cells(0)


func _growing_cells() -> int:
	return _count_cells(1)


func _ripe_cells() -> int:
	return _count_cells(2)


## Gibt es für die Bauern etwas zu tun (ernten, oder säen mit Saatgut)?
func field_has_work(fort: Node) -> bool:
	if not built:
		return false
	if _ripe_cells() > 0 and output_cap() - output.get("garben", 0.0) >= Config.field_yield + Config.field_mist_bonus:
		return true
	if _bare_cells() > 0:
		return input.get("saatgut", 0.0) + incoming.get("saatgut", 0.0) >= 1.0 or fort.amount("saatgut") >= 1.0
	return false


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
		if ripe >= 0 and output_cap() - output.get("garben", 0.0) >= Config.field_yield + Config.field_mist_bonus:
			if _timer < Config.field_harvest_seconds:
				break
			_timer -= Config.field_harvest_seconds
			cell_state[ripe] = 0
			cell_t[ripe] = 0.0
			output["garben"] = output.get("garben", 0.0) + Config.field_yield + (Config.field_mist_bonus if cell_mist[ripe] == 1 else 0)
			cell_mist[ripe] = 0
			made += 1
		elif bare >= 0 and input.get("saatgut", 0.0) >= 1.0:
			var sow: float = Config.field_sow_seconds * get_parent().plow_factor()   # Ochsen mit Pflug: schneller
			if _timer < sow:
				break
			_timer -= sow
			input["saatgut"] -= 1.0
			cell_state[bare] = 1
			cell_t[bare] = 0.0
			if input.get("mist", 0.0) >= 1.0 and cell_mist[bare] == 0:
				input["mist"] -= 1.0       # beim Säen gleich düngen
				cell_mist[bare] = 1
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
	var secs: float = Config.field_grow_seconds if is_field() else (Config.flax_grow_seconds if kind == "flax" else Config.meadow_grow_seconds)
	for i in cell_state.size():
		if cell_state[i] == 0 and is_meadow():
			cell_state[i] = 1             # Gras wächst von selbst
			cell_t[i] = 0.0
		if cell_state[i] == 1:
			cell_t[i] += dt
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
		var secs: float = Config.field_grow_seconds if is_field() else (Config.flax_grow_seconds if kind == "flax" else Config.meadow_grow_seconds)
		var h := 0.85 if st == 2 else lerpf(0.08, 0.7, clampf(cell_t[i] / maxf(secs, 1.0), 0.0, 1.0))
		if kind == "meadow":
			h *= 0.5
		m.scale = Vector3(1, h, 1)
		m.position.y = h / 2.0
		m.material_override = _crop_mats[1 if st == 2 else 0]


## Abholen/Abliefern am Feld: am Rand, Richtung Feuer.
func drop_spot(rng: RandomNumberGenerator) -> Vector3:
	if not has_cells():
		return work_spot() + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))
	var to_c := -global_position
	to_c.y = 0
	var d := to_c.normalized()
	var fp := footprint()
	var extent := absf(d.x) * fp.x / 2.0 + absf(d.z) * fp.y / 2.0
	return global_position + d * (extent + 0.5) + Vector3(rng.randf_range(-0.6, 0.6), 0, rng.randf_range(-0.6, 0.6))


# --- Wiese, Lehmgrube, Ställe (Etappe 7 der Mauer) ----------------------------------------

## Mäher: schnittreife Rasterfelder mähen -> Heu am Rand der Wiese. Das Gras wächst von selbst nach.
func _meadow_work(amount: float) -> int:
	var made := 0
	_timer += amount
	while true:
		var ripe := cell_state.find(2)
		if ripe < 0 or output.get(meadow_good(), 0.0) + meadow_yield() > output_cap():
			_timer = 0.0
			break
		if _timer < Config.meadow_mow_seconds:
			break
		_timer -= Config.meadow_mow_seconds
		cell_state[ripe] = 1
		cell_t[ripe] = 0.0
		output[meadow_good()] = output.get(meadow_good(), 0.0) + meadow_yield()
		made += 1
	if made > 0:
		_update_crops()
		_update_label()
	return made


## Stall füttern (jede Sekunde, rund um die Uhr, auch ohne Arbeiter): Heu aus dem Vorrat am Stall.
## Reicht das Heu nicht für alle, hungern die Tiere: keine Milch, keine Eier, kein Mist, kein Nachwuchs –
## so begrenzt das Heu das Vieh (sterben müssen sie nicht, sie grasen dann notdürftig).
func stall_tick(dt: float) -> void:
	if not is_stall() or not built:
		return
	var need := hay_per_day() * dt / maxf(Config.day_length, 1.0)
	var was := fed
	if need <= 0.0:
		fed = animal_count() > 0
	elif input.get("heu", 0.0) >= need:
		input["heu"] -= need
		fed = true
	else:
		input["heu"] = 0.0
		fed = false
	if was != fed:
		_update_label()


## Melker/Hühnermagd: Milch, Eier und Mist sammeln (nur wenn die Tiere satt sind).
func _stall_work(amount: float) -> void:
	if not fed or animal_count() == 0:
		return
	var days := amount / maxf(Config.day_length, 1.0)
	var rates := {"milch": animals.get("kuh", 0) * Config.milk_per_cow,
			"eier": animals.get("huhn", 0) * Config.eggs_per_hen,
			"wolle": animals.get("schaf", 0) * Config.wool_per_sheep,
			"mist": (animals.get("ochse", 0) + animals.get("kuh", 0)) * Config.mist_cattle \
				+ (animals.get("schwein", 0) + animals.get("schaf", 0)) * Config.mist_pig}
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
	for sx in [-1, 1]:
		_add_box(Vector3(0.08, 0.6, 2.1), Vector3(sx * 1.8, 0.3, 0.55), fence)
	_add_box(Vector3(3.6, 0.6, 0.08), Vector3(0, 0.3, 1.8), fence)
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.45, 0.4, 0.25) if kind != "pigsty" else Color(0.35, 0.27, 0.18)
	_add_box(Vector3(3.5, 0.04, 2.1), Vector3(0, 0.02, 0.75), straw)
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


## Rennofen: hoher Schacht aus Lehm mit Glut unten, daneben Erz und Holzkohle.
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


## Fachwerkhaus: weiße Lehmwände mit dunklen Balken, zwei Geschosse, steiles Dach.
func _build_timber(roof: Material) -> void:
	var plaster := StandardMaterial3D.new()
	plaster.albedo_color = Color(0.85, 0.8, 0.7)
	var beam := StandardMaterial3D.new()
	beam.albedo_color = Color(0.25, 0.17, 0.1)
	_add_box(Vector3(3.4, 3.0, 3.0), Vector3(0, 1.5, 0), plaster)
	for y in [0.05, 1.5, 2.95]:
		_add_box(Vector3(3.46, 0.14, 3.06), Vector3(0, y, 0), beam)
	for sx in [-1.7, -0.6, 0.6, 1.7]:
		for sz in [-1, 1]:
			_add_box(Vector3(0.14, 3.0, 0.06), Vector3(sx, 1.5, sz * 1.52), beam)
	for sz in [-1, 1]:
		_add_box(Vector3(0.06, 1.6, 0.14), Vector3(-1.0, 0.75, sz * 1.52), beam).rotation.z = 0.7   # Streben
		_add_box(Vector3(0.06, 1.6, 0.14), Vector3(1.0, 0.75, sz * 1.52), beam).rotation.z = -0.7
	_add_box(Vector3(3.8, 0.35, 3.4), Vector3(0, 3.15, 0), roof)
	_add_box(Vector3(3.0, 0.4, 2.4), Vector3(0, 3.5, 0), roof)
	_add_box(Vector3(1.8, 0.4, 1.4), Vector3(0, 3.85, 0), roof)


## Kleine Zeichen vor den Werkstätten der Stufen 6–7, damit man sie auseinanderhält.
func _stage6_extras(wall: Material, roof: Material) -> void:
	var m := StandardMaterial3D.new()
	match kind:
		"butcher":      # Fleisch am Haken
			m.albedo_color = Color(0.7, 0.28, 0.28)
			_add_box(Vector3(1.6, 0.08, 0.08), Vector3(0, 1.5, 1.85), wall)
			for i in 3:
				_add_box(Vector3(0.25, 0.5, 0.2), Vector3(-0.5 + i * 0.5, 1.15, 1.85), m)
		"smokehouse":   # Rauch aus dem Dach
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			m.albedo_color = Color(0.6, 0.6, 0.6, 0.35)
			for i in 3:
				_add_box(Vector3(0.4 + i * 0.2, 0.35, 0.4 + i * 0.2), Vector3(0.6, 2.7 + i * 0.5, 0), m)
		"dairy":        # Käselaibe auf dem Brett
			m.albedo_color = Color(0.95, 0.8, 0.35)
			_add_box(Vector3(1.6, 0.08, 0.5), Vector3(0, 0.6, 1.85), wall)
			for i in 3:
				var c := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.2
				cm.bottom_radius = 0.2
				cm.height = 0.15
				c.mesh = cm
				c.material_override = m
				c.position = Vector3(-0.5 + i * 0.5, 0.72, 1.85)
				_house.add_child(c)
		"weaver":       # Webstuhl mit Stoffbahn
			m.albedo_color = Color(0.6, 0.5, 0.7)
			for sx in [-1, 1]:
				_add_box(Vector3(0.1, 1.2, 0.1), Vector3(sx * 0.6, 0.6, 1.9), wall)
			_add_box(Vector3(1.3, 0.1, 0.1), Vector3(0, 1.2, 1.9), wall)
			_add_box(Vector3(1.0, 0.8, 0.03), Vector3(0, 0.75, 1.9), m)
		"tannery":      # Gerbbottiche und aufgespannte Häute
			m.albedo_color = Color(0.5, 0.3, 0.18)
			for i in 2:
				_add_box(Vector3(0.6, 0.5, 0.6), Vector3(-0.8 + i * 0.8, 0.25, 1.9), roof)
			_add_box(Vector3(0.7, 0.9, 0.04), Vector3(1.3, 0.8, 1.9), m)
		"mill":         # Wasserrad zur Bachseite (Osten)
			m.albedo_color = Color(0.4, 0.3, 0.2)
			var wheel := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 1.2
			cm.bottom_radius = 1.2
			cm.height = 0.35
			wheel.mesh = cm
			wheel.material_override = m
			wheel.rotation.z = PI / 2.0     # Achse nach Osten
			var pivot := Node3D.new()
			pivot.position = Vector3(1.95, 1.0, 0)
			_house.add_child(pivot)
			pivot.add_child(wheel)
			for k in 4:                      # Schaufeln
				var paddle := MeshInstance3D.new()
				var bm := BoxMesh.new()
				bm.size = Vector3(0.4, 2.7, 0.12)
				paddle.mesh = bm
				paddle.material_override = m
				paddle.rotation.x = PI / 4.0 * k
				pivot.add_child(paddle)
			_mill_wheel = pivot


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


## Imkerei: Bienenkörbe auf einer Bank, ein kleiner Schuppen.
func _build_apiary(wall: Material, roof: Material) -> void:
	var straw := StandardMaterial3D.new()
	straw.albedo_color = Color(0.85, 0.68, 0.3)
	_add_box(Vector3(3.2, 0.12, 0.6), Vector3(0, 0.5, 0.8), wall)
	for i in 4:
		var hive := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.32
		sm.height = 0.6
		hive.mesh = sm
		hive.material_override = straw
		hive.position = Vector3(-1.2 + i * 0.8, 0.85, 0.8)
		_house.add_child(hive)
	_add_box(Vector3(1.4, 1.4, 1.0), Vector3(0, 0.7, -1.0), wall)
	_add_box(Vector3(1.7, 0.15, 1.3), Vector3(0, 1.45, -1.0), roof)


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


## Fischteich (Stufe 8): Wasserfläche mit Steinrand, ein kleiner Steg mit Netz.
func _build_fishpond(wall: Material) -> void:
	var water := StandardMaterial3D.new()
	water.albedo_color = Color(0.2, 0.4, 0.55)
	water.roughness = 0.15
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.55, 0.55, 0.52)
	_add_box(Vector3(3.2, 0.05, 2.8), Vector3(0, 0.05, 0), water)
	for sz in [-1, 1]:
		_add_box(Vector3(3.6, 0.2, 0.25), Vector3(0, 0.1, sz * 1.5), stone)
	for sx in [-1, 1]:
		_add_box(Vector3(0.25, 0.2, 3.0), Vector3(sx * 1.7, 0.1, 0), stone)
	_add_box(Vector3(0.6, 0.08, 1.4), Vector3(0.9, 0.3, 0.7), wall)           # Steg
	for sx in [0.65, 1.15]:
		_add_box(Vector3(0.08, 0.4, 0.08), Vector3(sx, 0.15, 0.1), wall)
	var net := StandardMaterial3D.new()
	net.albedo_color = Color(0.75, 0.7, 0.55)
	_add_box(Vector3(0.6, 0.5, 0.05), Vector3(-1.2, 0.45, -1.5), net)         # Netz zum Trocknen


## Töpferei (Stufe 8): Werkstatt mit runden Brennofen, Töpfe auf dem Regal.
func _build_pottery(wall: Material, roof: Material) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.72, 0.42, 0.28)
	_add_box(Vector3(2.2, 1.8, 2.2), Vector3(-0.5, 0.9, -0.3), wall)
	_add_box(Vector3(2.6, 0.3, 2.6), Vector3(-0.5, 1.95, -0.3), roof)
	var kiln := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.7
	sm.height = 1.2
	kiln.mesh = sm
	kiln.material_override = clay
	kiln.position = Vector3(1.1, 0.5, 0.6)
	_house.add_child(kiln)
	_add_box(Vector3(1.6, 0.08, 0.4), Vector3(-0.5, 0.6, 1.05), wall)          # Regal
	for i in 4:
		var pot := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.1
		cm.bottom_radius = 0.14
		cm.height = 0.28
		pot.mesh = cm
		pot.material_override = clay
		pot.position = Vector3(-1.1 + i * 0.4, 0.78, 1.05)
		_house.add_child(pot)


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


## Alchemist: kleines Haus mit Schornstein, davor ein dampfender Kessel und Flaschen.
func _build_alchemist(wall: Material, roof: Material) -> void:
	_add_box(Vector3(2.6, 1.9, 2.4), Vector3(-0.3, 0.95, -0.4), wall)
	_add_box(Vector3(3.0, 0.3, 2.8), Vector3(-0.3, 2.05, -0.4), roof)
	_add_box(Vector3(0.4, 1.0, 0.4), Vector3(0.6, 2.5, -1.0), wall)            # Schornstein
	var pot := StandardMaterial3D.new()
	pot.albedo_color = Color(0.2, 0.2, 0.22)
	var brew := StandardMaterial3D.new()
	brew.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	brew.albedo_color = Color(0.45, 1.0, 0.55)
	var kettle := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38
	cm.bottom_radius = 0.3
	cm.height = 0.5
	kettle.mesh = cm
	kettle.material_override = pot
	kettle.position = Vector3(1.0, 0.25, 1.2)
	_house.add_child(kettle)
	_add_box(Vector3(0.6, 0.04, 0.6), Vector3(1.0, 0.5, 1.2), brew)
	for i in 3:
		var bottle := StandardMaterial3D.new()
		bottle.albedo_color = [Color(0.85, 0.2, 0.25), Color(0.3, 0.5, 0.95), Color(0.4, 0.9, 0.45)][i]
		_add_box(Vector3(0.16, 0.3, 0.16), Vector3(-1.2 + i * 0.35, 0.15, 1.1), bottle)


## Hundehütte: kleine Hütte mit Spitzdach und rundem Eingang, ein Napf davor.
func _build_doghouse(wall: Material, roof: Material) -> void:
	_add_box(Vector3(1.2, 0.9, 1.4), Vector3(0, 0.45, -0.3), wall)
	_add_box(Vector3(1.5, 0.18, 1.7), Vector3(0, 0.98, -0.3), roof)
	_add_box(Vector3(1.0, 0.18, 1.7), Vector3(0, 1.14, -0.3), roof)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.05, 0.04, 0.03)
	_add_box(Vector3(0.5, 0.55, 0.04), Vector3(0, 0.3, 0.41), dark)
	var bowl := StandardMaterial3D.new()
	bowl.albedo_color = Color(0.6, 0.35, 0.2)
	_add_box(Vector3(0.35, 0.1, 0.35), Vector3(0.7, 0.05, 0.8), bowl)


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
func _build_church(roof: Material) -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.62, 0.6, 0.56)
	_add_box(Vector3(2.6, 2.6, 3.4), Vector3(0, 1.3, 0.1), stone)
	_add_box(Vector3(3.0, 0.4, 3.7), Vector3(0, 2.75, 0.1), roof)
	_add_box(Vector3(2.0, 0.4, 3.2), Vector3(0, 3.1, 0.1), roof)
	_add_box(Vector3(1.4, 5.2, 1.4), Vector3(0, 2.6, -1.3), stone)        # Turm
	_add_box(Vector3(1.0, 1.4, 1.0), Vector3(0, 5.9, -1.3), roof)         # Turmhelm
	var gold := StandardMaterial3D.new()
	gold.albedo_color = Color(0.85, 0.65, 0.25)
	_add_box(Vector3(0.4, 0.4, 0.4), Vector3(0, 4.7, -1.3), gold)          # Glocke
	_add_box(Vector3(0.8, 1.4, 0.06), Vector3(0, 0.7, 1.82), roof)         # Tür


## Salzsiederei: Siedepfannen über Feuer, Holzstapel, Salzhaufen (an der Solequelle).
func _build_saltworks(wall: Material) -> void:
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.25, 0.25, 0.27)
	var ember := StandardMaterial3D.new()
	ember.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ember.albedo_color = Color(1.0, 0.5, 0.15)
	var salt := StandardMaterial3D.new()
	salt.albedo_color = Color(0.95, 0.95, 0.95)
	for i in 2:
		var x := -0.9 + i * 1.8
		_add_box(Vector3(1.4, 0.4, 1.4), Vector3(x, 0.2, 0), wall)
		_add_box(Vector3(0.5, 0.1, 0.1), Vector3(x, 0.15, 0.71), ember)
		_add_box(Vector3(1.5, 0.15, 1.5), Vector3(x, 0.48, 0), iron)
	var steam := StandardMaterial3D.new()
	steam.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	steam.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	steam.albedo_color = Color(0.9, 0.9, 0.95, 0.3)
	_add_box(Vector3(1.0, 0.6, 1.0), Vector3(-0.9, 1.0, 0), steam)
	_add_box(Vector3(0.8, 0.5, 0.8), Vector3(0.9, 1.1, 0), steam)
	_add_box(Vector3(0.8, 0.4, 0.6), Vector3(-1.2, 0.2, 1.4), salt)
	_add_box(Vector3(2.8, 0.1, 1.0), Vector3(0, 1.8, -1.2), wall)   # Schutzdach hinten
	for sx in [-1, 1]:
		_add_box(Vector3(0.12, 1.8, 0.12), Vector3(sx * 1.3, 0.9, -1.2), wall)


## Lehmgrube: eine Grube mit einem Lehmhaufen und einer Schubkarre daneben (begehbar).
func _build_claypit(wall: Material) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.55, 0.38, 0.25)
	var pit := StandardMaterial3D.new()
	pit.albedo_color = Color(0.25, 0.17, 0.12)
	_add_box(Vector3(2.8, 0.03, 2.4), Vector3(-0.2, 0.015, -0.2), pit)
	_add_box(Vector3(2.2, 0.06, 1.8), Vector3(-0.2, 0.04, -0.2), clay)
	_add_box(Vector3(0.9, 0.5, 0.9), Vector3(1.3, 0.25, 1.2), clay)
	_add_box(Vector3(0.5, 0.25, 0.8), Vector3(0.4, 0.3, 1.4), wall)   # Schubkarre


## Wachturm: schießt auf den nächsten Gegner in Reichweite.
func _process(delta: float) -> void:
	if _mill_wheel:
		_mill_wheel.rotation.x += delta * 0.8
	if kind == "outpost":
		_outpost_step(delta)
		return
	if is_trap(kind):
		_trap_step(delta)
		return
	if kind != "tower" or not built or workers.is_empty():
		return
	_timer -= delta
	if _timer > 0.0:
		return
	var best: Node3D = null
	var best_d: float = get_parent().shot_range(tower_range())   # ohne Pfeile: Steine, kürzer
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive() or not Lights.can_see(e.global_position, global_position) or not e.threatens(global_position):
			continue   # nur, was man sieht (Dunkelheit) und was etwas vorhat (kein Lauern am Lichtrand)
		var d := global_position.distance_to(e.global_position)
		if d < best_d:
			best_d = d
			best = e
	if best == null:
		return
	var slow := INF   # ungeübte Schützen schießen langsamer (der beste auf dem Turm zählt)
	for w in workers:
		if is_instance_valid(w):
			slow = minf(slow, w.attack_interval_factor())
	_timer = tower_interval() * (slow if slow < INF else 1.0)
	var sharp: bool = workers.any(func(w): return is_instance_valid(w) and w.has_trait("schuetze"))
	get_parent().shoot(self, global_position + Vector3(0, 4.5, 0), best, tower_damage() * (1.5 if sharp else 1.0))
	for w in workers:
		if is_instance_valid(w):
			w.train("kampf", Config.combat_xp_per_shot)   # wer vom Turm schießt, wird besser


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
		get_tree().call_group("hud", "toast", "Die Fackel am kleinen Wachturm ist erloschen")
	elif _torch_warn_cd <= 0.0:
		_torch_warn_cd = 12.0
		get_tree().call_group("hud", "toast", "Ein Lichtfresser frisst an der Fackel des kleinen Wachturms!")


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
const NO_SHADOW := ["garden", "claypit", "claystich", "orchard", "fishpond", "herbgarden", "festground", "cemetery", "outpost", "apiary",
		"spikepit", "snare", "pitch", "scarecrow"]
func shadow_radius() -> float:
	if not built or has_cells() or is_stall() or NO_SHADOW.has(kind):
		return 0.0
	var fp := Vector2(2.2, 2.2) if kind == "tower" else footprint()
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


## Nächster Gegner in Reichweite, den die Turmwache sieht und der etwas vorhat – oder null.
func _outpost_target() -> Node3D:
	var best: Node3D = null
	var best_d: float = get_parent().shot_range(Config.outpost_range)   # ohne Pfeile: Steine, kürzer
	for e in get_tree().get_nodes_in_group("enemies"):
		var seen: bool = Lights.can_see(e.global_position, global_position) \
				or global_position.distance_to(e.global_position) <= Config.outpost_sight   # Turmwache sieht weiter
		if not e.is_alive() or not seen or not e.threatens(global_position):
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


# --- Fallen und Vogelscheuche (18. Chat) ---------------------------------------------------------------
# Fallen stehen draußen vor der Mauer und wirken in jeder Nacht (auch ohne Belagerung) auf Gegner, die darüber laufen
# (nicht auf Krähen). Benutzte Fallen richten die Bewohner am nächsten Morgen wieder her – mit Material aus dem Lager
# (fehlt es, bleibt die Falle kaputt, bis es da ist). Geprüft wird nur 4-mal pro Sekunde.
var trap_charges := -1             # Stachelgrube: so viele Gegner hält sie noch aus; Fußangel/Pech: 1 = bereit, 0 = benutzt
var _trap_tick := 0.0
var _trap_inside := {}             # Gegner-ID -> true, solange er in der Grube steht (Schaden nur beim Hineintreten)
var _pitch_t := 0.0                # Pechgraben brennt noch so viele Sekunden
var _trap_day := -1                # an diesem Tag zuletzt repariert
var _trap_parts: Array[Node3D] = []   # Spitzen / Bügel / Pechfläche (je nach Zustand sichtbar)
var _flames: Array[MeshInstance3D] = []


static func trap_max(k: String) -> int:
	return Config.spike_charges if k == "spikepit" else 1


## Material für die Reparatur am Morgen.
static func trap_repair_cost(k: String) -> Dictionary:
	match k:
		"spikepit": return {"holz": 2}
		"snare": return {"eisen": 1}
		"pitch": return {"holzkohle": 1, "holz": 1}
	return {}


static func trap_repair_text(k: String) -> String:
	var c := trap_repair_cost(k)
	var parts := []
	for g in c:
		parts.append("%d %s" % [c[g], Goods.name_of(g)])
	return " + ".join(parts)


func trap_ready() -> bool:
	return trap_charges > 0


func _build_trap(wall: Material, roof: Material) -> void:
	if trap_charges < 0:
		trap_charges = trap_max(kind)
	var dirt := StandardMaterial3D.new()
	dirt.albedo_color = Color(0.17, 0.13, 0.1)
	match kind:
		"spikepit":
			_add_box(Vector3(2.4, 0.03, 2.4), Vector3(0, 0.015, 0), dirt)
			var spike := StandardMaterial3D.new()
			spike.albedo_color = Color(0.5, 0.38, 0.22)
			for i in 9:
				var sp := _add_box(Vector3(0.1, 0.6, 0.1), Vector3(-0.7 + (i % 3) * 0.7, 0.2, -0.7 + (i / 3) * 0.7), spike)
				sp.rotation.x = 0.25 * (1 if i % 2 == 0 else -1)
				_trap_parts.append(sp)
		"snare":
			_add_box(Vector3(1.2, 0.02, 1.2), Vector3(0, 0.01, 0), dirt)
			var iron := StandardMaterial3D.new()
			iron.albedo_color = Color(0.42, 0.42, 0.46)
			for sx in [-1, 1]:
				var jaw := _add_box(Vector3(0.08, 0.18, 0.9), Vector3(sx * 0.3, 0.09, 0), iron)
				_trap_parts.append(jaw)
			_add_box(Vector3(0.7, 0.04, 0.12), Vector3(0, 0.03, 0), iron)
			_add_box(Vector3(0.06, 0.06, 1.0), Vector3(0, 0.03, 0.9), iron)   # Kette zum Pflock
			_add_box(Vector3(0.12, 0.35, 0.12), Vector3(0, 0.15, 1.4), wall)
		"pitch":
			_add_box(Vector3(2.6, 0.03, 1.4), Vector3(0, 0.015, 0), dirt)
			var tar := StandardMaterial3D.new()
			tar.albedo_color = Color(0.05, 0.04, 0.04)
			tar.roughness = 0.2
			_trap_parts.append(_add_box(Vector3(2.3, 0.04, 1.1), Vector3(0, 0.03, 0), tar))
			_add_box(Vector3(0.5, 0.6, 0.5), Vector3(1.6, 0.3, 0.5), wall)   # Fass
			var flame := StandardMaterial3D.new()
			flame.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			flame.albedo_color = Color(1.0, 0.55, 0.15)
			flame.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # leuchtet durch die Dunkelheit
			for i in 5:
				var f := _add_box(Vector3(0.3, 0.6, 0.3), Vector3(-0.9 + i * 0.45, 0.35, randf_range(-0.3, 0.3)), flame)
				f.visible = false
				_flames.append(f)
		"scarecrow":
			var cloth := StandardMaterial3D.new()
			cloth.albedo_color = Color(0.45, 0.4, 0.3)
			_add_box(Vector3(0.12, 2.4, 0.12), Vector3(0, 1.2, 0), wall)
			_add_box(Vector3(1.6, 0.1, 0.1), Vector3(0, 1.8, 0), wall)
			_add_box(Vector3(0.6, 0.9, 0.3), Vector3(0, 1.5, 0), cloth)
			_add_box(Vector3(0.35, 0.35, 0.35), Vector3(0, 2.3, 0), cloth)
			_add_box(Vector3(0.6, 0.06, 0.6), Vector3(0, 2.5, 0), roof)
			_add_box(Vector3(0.3, 0.25, 0.3), Vector3(0, 2.65, 0), roof)
	_show_trap()


func _show_trap() -> void:
	for p in _trap_parts:
		if is_instance_valid(p):
			p.visible = trap_ready() or kind == "pitch" and _pitch_t > 0.0
	if kind == "snare":
		for i in _trap_parts.size():
			_trap_parts[i].rotation.z = (0.0 if trap_ready() else 1.2 * (1 if i == 0 else -1))
		for p in _trap_parts:
			p.visible = true


func _trap_label() -> String:
	match kind:
		"spikepit":
			return "%d/%d" % [trap_charges, trap_max(kind)] if trap_ready() else "kaputt – Reparatur am Morgen (%s)" % trap_repair_text(kind)
		"snare":
			return "gespannt" if trap_ready() else "ausgelöst – am Morgen neu gespannt (%s)" % trap_repair_text(kind)
		"pitch":
			if _pitch_t > 0.0:
				return "brennt!"
			return "gefüllt" if trap_ready() else "leer – am Morgen neu gefüllt (%s)" % trap_repair_text(kind)
	return ""


func _trap_step(delta: float) -> void:
	if not built:
		return
	if _pitch_t > 0.0:
		_pitch_t -= delta
		for f in _flames:
			f.scale.y = 0.7 + 0.5 * absf(sin(Time.get_ticks_msec() / 120.0 + f.position.x * 3.0))
		if _pitch_t <= 0.0:
			for f in _flames:
				f.visible = false
			_show_trap()
			_update_label()
	_trap_tick -= delta
	if _trap_tick > 0.0:
		return
	_trap_tick = 0.25
	var fort := get_parent()
	# Am Morgen: wieder herrichten (mit Material aus dem Lager)
	if not trap_ready() and _pitch_t <= 0.0 and fort.phase() == "work" and _trap_day != fort.day:
		var cost := trap_repair_cost(kind)
		var ok := true
		for g in cost:
			if fort.amount(g) < cost[g]:
				ok = false
		if ok:
			for g in cost:
				fort.add_good(g, -cost[g])
			trap_charges = trap_max(kind)
			_trap_day = fort.day
			_show_trap()
			_update_label()
	if not trap_ready() and _pitch_t <= 0.0:
		return
	var r := Config.trap_radius + (0.4 if kind == "pitch" else 0.0)
	var now_in := {}
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_alive() or e.flying:
			continue
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if d > r + e.hit_radius * 0.5:
			continue
		var id: int = e.get_instance_id()
		now_in[id] = true
		match kind:
			"spikepit":
				e.slow(0.5)
				if not _trap_inside.has(id) and trap_ready():
					trap_charges -= 1
					e.take_damage(Config.spike_damage * e.power, null)
					Sfx.play_at("trap", global_position, 0.0)   # 25. Chat
					if trap_charges <= 0:
						_trap_day = fort.day if fort.phase() == "work" else -1
						_show_trap()
					_update_label()
			"snare":
				if trap_ready():
					trap_charges = 0
					e.root(Config.snare_root)
					e.take_damage(Config.snare_damage * e.power, null)
					Sfx.play_at("trap", global_position, 0.0)   # 25. Chat (vorher Treffer)
					_trap_day = fort.day if fort.phase() == "work" else -1
					_show_trap()
					_update_label()
			"pitch":
				if _pitch_t > 0.0:
					e.take_damage(Config.pitch_dps * e.power * 0.25, null)
					if e.is_alive():
						e.ignite(Config.pitch_dps * 0.5 * e.power, 3.0)
				elif trap_ready() and _pitch_can_ignite():
					trap_charges = 0
					_pitch_t = Config.pitch_burn
					_trap_day = fort.day if fort.phase() == "work" else -1
					for f in _flames:
						f.visible = true
					Sfx.play_at("blast", global_position, 0.0)   # 25. Chat (vorher Aufprall)
					_show_trap()
					_update_label()
	_trap_inside = now_in


## Fängt der Pechgraben Feuer? Der Held, eine brennende Fackel oder ein kleiner Wachturm mit Fackel in der Nähe.
func _pitch_can_ignite() -> bool:
	var p := global_position
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.global_position.distance_to(p) < Config.pitch_ignite_range:
		return true
	for t in get_tree().get_nodes_in_group("torches") + get_tree().get_nodes_in_group("outpost_torches"):
		if t.is_burning() and t.global_position.distance_to(p) < Config.pitch_ignite_range:
			return true
	return false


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


## Lehmstich: eine flache Grube am Ufer mit Lehmhaufen und einer Schaufel.
func _build_claystich(wall: Material) -> void:
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.55, 0.38, 0.25)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.32, 0.22, 0.15)
	_add_box(Vector3(2.6, 0.04, 2.0), Vector3(0, 0.02, 0), dark)
	for i in 3:
		_add_box(Vector3(0.6 + i * 0.1, 0.35 - i * 0.07, 0.6), Vector3(-0.9 + i * 0.7, 0.18, -1.0), clay)
	_add_box(Vector3(0.06, 1.0, 0.06), Vector3(0.9, 0.5, 0.8), wall)    # Schaufelstiel
	_add_box(Vector3(0.25, 0.3, 0.05), Vector3(0.9, 0.15, 0.8), dark)


## 23. Chat: Erzgrube – Stollenmund aus Balken am Fels, Erzhaufen (rostrot) und eine Lore.
func _build_orepit(wall: Material) -> void:
	var ore := StandardMaterial3D.new()
	ore.albedo_color = Color(0.5, 0.3, 0.22)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.12, 0.1, 0.09)
	var iron := StandardMaterial3D.new()
	iron.albedo_color = Color(0.25, 0.25, 0.27)
	_add_box(Vector3(2.4, 0.04, 2.2), Vector3(0, 0.02, 0), dark)
	for sx in [-1, 1]:
		_add_box(Vector3(0.2, 1.8, 0.2), Vector3(sx * 0.8, 0.9, -0.8), wall)     # Stützbalken
	_add_box(Vector3(2.0, 0.2, 0.25), Vector3(0, 1.85, -0.8), wall)
	_add_box(Vector3(1.4, 1.6, 0.1), Vector3(0, 0.8, -0.9), dark)              # dunkler Stollen
	for i in 3:
		_add_box(Vector3(0.5 + i * 0.1, 0.32 - i * 0.06, 0.5), Vector3(-0.8 + i * 0.6, 0.16, 0.7), ore)
	_add_box(Vector3(0.7, 0.4, 0.5), Vector3(0.9, 0.35, 0.4), iron)            # Lore
	_add_box(Vector3(0.6, 0.12, 0.4), Vector3(0.9, 0.58, 0.4), ore)


## Wo stehen die Arbeiter draußen? Fischer am Steg, Lehmstecher in der Grube (nebeneinander).
func outwork_spot(r: Node3D) -> Vector3:
	var i := maxi(workers.find(r), 0)
	if kind == "fisherhut":
		return Vector3(1.6 + 0.4 * i, 0, 0.3 - 0.6 * i)
	return Vector3(-0.5 + 1.0 * i, 0, 0.1)
