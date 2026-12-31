## Wachstum des Dorfs (aus fortress.gd ausgelagert, 20.12.): welche Gebäude baubar sind (Stammbaum, Baumenü-Reihenfolge)
## und die Trupps der Karawane. fort = die Festung.
class_name Growth
extends RefCounted

var troops_arrived := 1            # Etappe 5: so viele Trupps sind schon da (1 = nur die Vorhut)
var unlocked := {}                 # fünfzehnter Chat: Gebäudearten, die schon baubar sind (statt Ausbaustufe)
var _unlock_init := false

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


## Etappe 5: die Gebäude der Stufe 1 ersetzen die alten (Trümmerhof, Pilzkeller, Wirtshaus).
## Etappe 6: Stufe 2 – Felder, Scheune (drischt), Kornspeicher, Hausgarten.
## Etappe 7: Stufe 3 – Ställe.
## Der Hausgarten ist kein eigenes Gebäude mehr (Wunsch Max): jeder Bewohner mit Haus legt sich selbst einen an (hut.gd).
## Etappe 8: Stufe 4 – Backhaus (Brot, mit Handmühle), Brauerei (Bier) · Stufe 5 – Zimmerei (Bretter), Köhlerei
## (Holzkohle), Eisenmine (an der Mauer), Rennofen (Eisen), Schmiede (Werkzeug), Fachwerkhaus (Betten).
## Fünfzehnter Chat (Wunsch Max, Whiteboard „Stammbaum“): **keine Ausbaustufen mehr.** Ein Gebäude wird baubar,
## sobald die Gebäude davor stehen. Je Art eine Liste von Bedingungen; jede Bedingung = Liste von Arten, von denen
## eine fertig stehen muss ([] = von Anfang an). Rohstoffe aus den Baukosten (Bretter, Stoff) und
## Zutaten (Holzkohle, Häute) sind als ihr Gebäude mit eingetragen. Einmal frei, bleibt es frei.
const UNLOCKS := {
	"kitchen": [], "woodcutter": [], "gatherer": [], "house": [], "storehouse": [],
	"farm": [], "cemetery": [], "altar": [], "fisherhut": [], "quarry": [],   # 39. Chat (Max): Steinbruch von Anfang an
	"sawmill": [["woodcutter"]], "herbgarden": [["gatherer"]], "ashcatcher": [["woodcutter"]],
	"stall": [["farm"]], "bakery": [["farm"]],   # 29. Chat: Farm statt Getreidefeld + Scheune
	"charcoal": [["woodcutter"]],
	"mine": [["sawmill"]],
	"festground": [["sheepfold"]],   # brauchen Stoff (Schafstall)
	"smithy": [["mine"]], "infirmary": [["herbgarden"]],


}


## Reihenfolge im Baumenü: grob wie früher die Stufen (Abschnittstitel, Arten)
const BUILD_GROUPS := [["Basic Supply", ["kitchen", "woodcutter", "gatherer", "storehouse", "cemetery", "altar", "fisherhut", "quarry"]],
		["Housing", ["house"]],
		["Fields and Livestock", ["farm", "stall"]],
		["Defense", ["infirmary"]],
		["Food and Drink", ["bakery", "herbgarden"]],
		["Ash", ["ashcatcher"]],
		["Tools and Building", ["workshop", "sawmill", "charcoal", "mine"]]]   # 16.12.: Obstgarten/Festplatz entstehen durch Umbau


const BUILD_KINDS := ["kitchen", "woodcutter", "gatherer", "house", "storehouse", "farm",
		"stall", "bakery",
		"sawmill", "charcoal", "mine", "workshop",
		"quarry", "festground", "herbgarden", "cemetery",
		"infirmary", "fisherhut", "ashcatcher", "altar"]


# --- Trupps und Ausbaustufe (Etappe 5 der Mauer) ----------------------------------------
## Die Karawane kommt in drei Trupps (Whiteboard von Max). Trupp 1 (Vorhut) ist am Start schon da:
## Config.residents_start Leute und start_stock(). Trupp 2 und 3 kommen am Morgen ihres Tages durchs Tor.
## Tiere (Hühner, Kuh, Schweine) kommen erst mit den Ställen und Feldern (Etappen 6–7).
## Etappe 7: Die Tiere kommen mit (Whiteboard): Hauptzug 2 Ochsen (am Karren) und 6 Hühner, Nachzügler Kuh, 2 Schweine.
const TROOPS := [
	{"name": "Vanguard"},
	{"name": "Main Host", "day": "troop2_day", "people": 5, "children": 0,
		"goods": {"getreide": 50, "holz": 25, "werkzeug": 5, "speere": 4, "boegen": 2,
			"pfeile": 120, "heilkraeuter": 10},
		"animals": {"ochse": 2, "huhn": 6}},
	{"name": "Stragglers", "day": "troop3_day", "people": 4, "children": 1,
		"goods": {"getreide": 25, "werkzeug": 2, "speere": 2},
		"animals": {"kuh": 1, "schwein": 2}},


]


## Was fehlt noch, damit diese Art baubar wird? Liste von Texten wie „Zimmerei“ oder „Rinderstall oder Schweinestall“.
func kind_needs(kind: String) -> Array:
	if kind == "woodcutter" and Run.treeless():
		return ["trees"]
	var out := []
	for group in missing_groups(kind):
		var t := " or ".join(group.map(func(k): return BuildingData.NAMES.get(k, k)))
		if not out.has(t):   # Freischaltung und Baukosten nennen oft dasselbe Gebäude
			out.append(t)
	return out


## Die noch offenen Bedingungen: je eine Liste von Gebäuden, von denen eines stehen muss. Ohne Bäume zählt der Holzfäller als erfüllt.
func missing_groups(kind: String) -> Array:
	return (UNLOCKS.get(kind, []) + _cost_needs(kind)).filter(func(group):
		return not group.any(func(k): return fort._has_built(k) or k == "woodcutter" and Run.treeless()))


## 16.12. (Max): Für jede Ware der Baukosten muss das Gebäude stehen, das sie herstellt (Bretter → Zimmerei,
## Stein → Steinbruch, Stoff → Schafstall …). Holz nicht: das braucht jedes Gebäude, es kommt mit der Vorhut.
static func _cost_needs(kind: String) -> Array:
	var out := []
	for g in BuildingData.kind_cost(kind):
		if g == "holz":
			continue
		var makers: Array = (BUILD_KINDS + BuildingData.STALLS + ["smithy"]).filter(func(k): return k != kind and BuildingData.kind_outputs(k).has(g))
		if not makers.is_empty():
			out.append(makers)
	return out


func kind_unlocked(kind: String) -> bool:
	return unlocked.has(kind) or kind_needs(kind).is_empty()


## „braucht: Zimmerei, Steinbruch“ ("" = baubar)
func kind_needs_text(kind: String) -> String:
	if kind_unlocked(kind):
		return ""
	return "needs: " + ", ".join(kind_needs(kind))


## Neu baubare Gebäude merken und melden (alle paar Sekunden). Beim ersten Mal (Spielstart, Laden) still.
func _unlock_step() -> void:
	var fresh := []
	for kind in BUILD_KINDS:
		if unlocked.has(kind):
			continue
		var has_one := fort.buildings.any(func(b): return b.kind == kind)   # alte Spielstände: was schon steht, bleibt frei
		if has_one or kind_needs(kind).is_empty():
			unlocked[kind] = true
			if not UNLOCKS.get(kind, []).is_empty():
				fresh.append(BuildingData.NAMES.get(kind, kind) + Construction.CONVERT_HINT.get(kind, ""))
	for id in Goods.DEFS:
		if not fort.seen_goods.has(id) and fort.amount(id) >= 1.0:
			fort.seen_goods[id] = true
	if not _unlock_init:
		_unlock_init = true
		return
	if not fresh.is_empty():
		Sfx.play_at("gate", Vector3.ZERO, 0.0, 0.0)
		fort.message.emit("Now buildable: %s" % ", ".join(fresh))


## Tag, an dem der nächste Trupp ankommt (0 = alle sind da).
func next_troop_day() -> int:
	if troops_arrived >= TROOPS.size():
		return 0
	return int(Config.get(TROOPS[troops_arrived]["day"]))


func next_troop_name() -> String:
	return "" if troops_arrived >= TROOPS.size() else TROOPS[troops_arrived]["name"]


func _troops_step(p: String) -> void:
	if troops_arrived >= TROOPS.size() or p == "night":
		return
	if fort.day >= next_troop_day():
		_troop_arrives(troops_arrived)


func _troop_arrives(i: int) -> void:
	var t: Dictionary = TROOPS[i]
	troops_arrived = i + 1
	var names := []
	for k in Run.troop_people(i, int(t["people"])):   # 16.12.: Herkunft
		var id := fort.new_identity()
		if k < int(t["children"]):
			id["age"] = 0.0   # ein Kind
		var r := fort._add_resident(Vector3(-1.5 + k * 1.0, 0, -9.0 + (k % 2) * 0.6), id)
		names.append(r.res_name)
	var parts := []
	for g in t["goods"]:
		var n := Run.troop_good(g, float(t["goods"][g]))
		if n >= 1.0:
			fort.add_good(g, n)
			parts.append("%d %s" % [n, Goods.name_of(g)])
	fort.labor._assign_jobs()
	fort.hearth.fire("docht", Vector3(0, 0, -9.5))
	Sfx.play_at("gate", Vector3(0, 0, -9.5), 0.0, 0.0)
	fort.message.emit("Wave %d (%s) has arrived: %s" % [i + 1, t["name"], ", ".join(names)])
	if not parts.is_empty():
		fort.message.emit("Brought along: " + ", ".join(parts))
	var an: Dictionary = t.get("animals", {}).duplicate()
	var extra := Run.troop_animals(i)
	for sp in extra:
		an[sp] = an.get(sp, 0) + extra[sp]
	if not an.is_empty():
		var ap := []
		for sp in an:
			fort.livestock.herd[sp] = fort.livestock.herd.get(sp, 0) + int(an[sp])
			ap.append("%d %s" % [an[sp], fort.livestock.animal_name(sp, an[sp])])
		fort.livestock.house_animals()
		fort.message.emit("Animals: %s – without a stall they graze in the grove (Build → level 3: stalls)." % ", ".join(ap))
	if troops_arrived >= TROOPS.size():
		fort.message.emit("The caravan is complete.")
