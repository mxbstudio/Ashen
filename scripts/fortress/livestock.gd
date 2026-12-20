## Vieh des Dorfs (aus fortress.gd ausgelagert, 20.12.): Herde, Ställe belegen, Schlachten, Nachwuchs,
## Tiersuche durch einen Arbeiter. fort = die Festung.
class_name Livestock
extends RefCounted

const BuildingScript := preload("res://scripts/fortress/building.gd")

var away: Array = []               # Bewohner, die Tiere suchen: [Identität, Erfolgschance, Stallart]
var herd := {}                     # Etappe 7: alle Tiere des Dorfs, Art -> Anzahl (in Ställen oder grasen frei im Hain)
var sheep_came := false            # Etappe 9: der Hirte mit den Schafen ist da (kommt, wenn der erste Schafstall steht)
var _loose_herd: Node3D            # sichtbare Tiere ohne Stall (im Hain)
const AnimalsScript := preload("res://scripts/fortress/animals.gd")
const PASTURE_POS := Vector3(0.0, 0, 39.5)   # hier grasen Tiere ohne Stall (Hain hinter dem Lager)

var fort: Fortress   # die Festung


func _init(host: Fortress) -> void:
	fort = host


# --- Unterwegs: Tiersuche (59. Chat, Max) – Eintrag [Identität, Erfolgschance, Stallart] ---------------------

## Zur Abenddämmerung kommt der Suchende zurück.
func _away_step(_dt: float) -> void:
	if fort.phase() == "work":
		return
	for a in away.duplicate():
		away.erase(a)
		_search_back(a[0], a[2], a[1])


# --- Vieh (Etappe 7 der Mauer) -------------------------------------------------------------
## Alle Tiere stehen in herd. Ställe nehmen so viele auf, wie Platz ist (house_animals), der Rest grast im Hain:
## ohne Stall geben sie nichts und vermehren sich nicht. Im Stall (28. Chat): kein Futter nötig; überzählige Tiere
## (auch Junge eines vollen Stalls) schlachtet der Stall selbst (Fleisch, Häute). Schlachten im Lager-Menü geht weiterhin.

const ANIMAL_NAMES := {"ochse": ["ox", "oxen"], "kuh": ["Cow", "cows"], "schwein": ["Pig", "pigs"],
		"huhn": ["Chicken", "chickens"], "schaf": ["Sheep", "sheep"]}


func animal_name(sp: String, n := 1) -> String:
	var a: Array = ANIMAL_NAMES.get(sp, [sp, sp])
	return a[0] if n == 1 else a[1]


func herd_total() -> int:
	var n := 0
	for sp in herd:
		n += herd[sp]
	return n


## Tiere auf die Ställe verteilen (Kühe vor Ochsen, damit es Milch gibt). Der Rest grast im Hain.
func house_animals() -> void:
	if not sheep_came and fort._has_built("sheepfold"):
		# Etappe 9: Kein Trupp hat Schafe – ein Hirte hört vom Lager und bringt seine Herde
		sheep_came = true
		herd["schaf"] = herd.get("schaf", 0) + Config.sheep_arrive
		fort.message.emit("A shepherd has heard of the sheepfold and brings %d sheep through the gate." % Config.sheep_arrive)
	var left := herd.duplicate()
	for b in fort.buildings:
		if not b.is_stall() or not b.built:
			continue
		var room: int = b.stall_room()
		var a := {}
		var order: Array = {"cattle": ["kuh", "ochse"], "pigsty": ["schwein"], "henhouse": ["huhn"], "sheepfold": ["schaf"]}[b.kind]
		for sp in order:
			var n := mini(int(left.get(sp, 0)), room)
			if n > 0:
				a[sp] = n
				left[sp] = left[sp] - n
				room -= n
		b.set_animals(a)
	var loose := {}
	for sp in left:
		if left[sp] > 0:
			loose[sp] = left[sp]
	if _loose_herd:
		_loose_herd.set_animals(loose)


## Tiere, die gerade in einem Stall stehen: Art -> Anzahl.
func housed() -> Dictionary:
	var d := {}
	for b in fort.buildings:
		if b.is_stall() and b.built:
			for sp in b.animals:
				d[sp] = d.get(sp, 0) + b.animals[sp]
	return d


func meat_of(sp: String) -> int:
	match sp:
		"ochse", "kuh": return Config.meat_cattle
		"schwein": return Config.meat_pig
		"schaf": return Config.meat_sheep
	return Config.meat_hen


func hides_of(sp: String) -> int:
	match sp:
		"ochse", "kuh": return Config.hides_cattle
		"schwein", "schaf": return Config.hides_small
	return 0


## Welches Tier ist übrig? Behalten werden alle, die im Stall Platz haben, mindestens aber Config.butcher_keep je
## Art (Zucht). Hühner nie (Eier). stall = nur Arten dieses Stalls (28. Chat: die Ställe schlachten selbst).
func butcher_pick(stall := "") -> String:
	var room := {"cattle": 0, "pigsty": 0, "sheepfold": 0}
	for b in fort.buildings:
		if b.built and room.has(b.kind):
			room[b.kind] += b.keep_room()   # 57. Chat: „Halten bis“ im Stall-Menü
	var best := ""
	var most := 0
	for sp in ["schwein", "schaf", "ochse", "kuh"]:
		if stall != "" and BuildingScript.STALL_OF[sp] != stall:
			continue
		var n: int = herd.get(sp, 0)
		var extra: int
		if sp == "ochse" or sp == "kuh":
			var cattle: int = herd.get("ochse", 0) + herd.get("kuh", 0)
			extra = mini(cattle - maxi(room["cattle"], Config.butcher_keep * 2), n - Config.butcher_keep)
		else:
			extra = n - maxi(room["pigsty" if sp == "schwein" else "sheepfold"], Config.butcher_keep)
		if extra > most:
			most = extra
			best = sp
	return best


## Stall: ein überzähliges Tier schlachten -> {Fleisch, Häute} (am Stall), {} wenn keins übrig ist.
func butcher_one(stall := "") -> Dictionary:
	var sp := butcher_pick(stall)
	if sp == "":
		return {}
	herd[sp] -= 1
	house_animals()
	var d := {"fleisch": float(meat_of(sp))}
	if hides_of(sp) > 0:
		d["haeute"] = float(hides_of(sp))
	return d


## Ein Tier schlachten (Lager-Menü): Fleisch ins Lager. Zuerst eins ohne Stall.
func slaughter(sp: String) -> bool:
	if not can_slaughter(sp):
		return false
	herd[sp] -= 1
	var meat := meat_of(sp)
	fort.add_good("fleisch", meat)
	fort.add_good("haeute", hides_of(sp))
	house_animals()
	fort.message.emit("%s slaughtered: +%d meat (%d %s left)" % [animal_name(sp), meat, herd[sp], animal_name(sp, herd[sp])])
	return true


## Tiere suchen (Max, 57. Chat): ein Arbeiter des Stalls (sonst ein freier Bewohner) zieht los und bringt Tiere
## für diesen Stall mit. Je Stallart nur eine Suche zugleich. Eintrag in away: [Identität, Restzeit, Stallart].
const SEARCH_FINDS := {"henhouse": ["huhn", 2, 3], "pigsty": ["schwein", 1, 2], "sheepfold": ["schaf", 2, 2],
		"cattle": ["rind", 1, 1]}


const SEARCH_NAMES := {"henhouse": "chickens", "pigsty": "pigs", "sheepfold": "sheep", "cattle": "cattle"}


func searching(stall: String) -> String:
	for a in away:
		if a.size() > 2 and a[2] == stall:
			return a[0].get("name", "?")
	return ""


func _searcher(stall: String) -> Node3D:
	for b in fort.buildings:
		if b.kind == stall and b.built:
			for w in b.workers:
				if is_instance_valid(w) and fort.residents.has(w):
					return w
	for r in fort.residents:
		if r.job == null and not r.is_child():
			return r
	return null


## Warum gerade keiner suchen kann ("" = es geht).
func search_blocked(stall: String) -> String:
	if not fort._has_built(stall):
		return "no stall"
	if searching(stall) != "":
		return "%s is already searching" % searching(stall)
	if fort.phase() != "work":
		return "only during work time"
	if _searcher(stall) == null:
		return "nobody free"
	return ""


func send_search(stall: String, r: Node3D = null) -> void:
	if search_blocked(stall) != "":
		return
	if r == null:
		r = _searcher(stall)
	away.append([r.identity(), search_chance(), stall])
	fort.remove_resident(r, "%s sets out to search for %s." % [r.res_name, SEARCH_NAMES[stall]], false, true)
	fort.labor._assign_jobs()


## Max (16.12.): Hat ein Stall zwei Arbeiter, zieht der zweite jeden Morgen von selbst los – außer der Stall ist voll.
func _morning_searches() -> void:
	for b in fort.buildings:
		if SEARCH_NAMES.has(b.kind) and b.built and b.workers.size() > 1 and b.animal_count() < b.stall_room():
			var w: Node3D = b.workers[1]
			if is_instance_valid(w) and fort.residents.has(w):
				send_search(b.kind, w)


## Je früher am Tag er loszieht, desto eher findet er Tiere: Anteil der übrigen Arbeitszeit (59. Chat, Max).
func search_chance() -> float:
	var k := fposmod(fort.day_time, Config.day_length) / Config.day_length
	return clampf(1.0 - k / Config.work_share, Config.animal_search_min, 1.0)


func _search_back(id: Dictionary, stall: String, chance: float) -> void:
	var r := fort._add_resident(Vector3(0, 0, -9.5), id)
	fort.labor._assign_jobs()
	var f: Array = SEARCH_FINDS[stall]
	if fort._rng.randf() >= chance:
		fort.message.emit("%s is back, but found no %s." % [r.res_name, SEARCH_NAMES[stall]])
		return
	var sp: String = f[0]
	if sp == "rind":
		sp = "kuh" if herd.get("kuh", 0) == 0 or fort._rng.randf() < 0.5 else "ochse"
	var n := fort._rng.randi_range(f[1], f[2])
	herd[sp] = herd.get(sp, 0) + n
	house_animals()
	Sfx.play_at("gate", Vector3(0, 0, -9.5), 0.0, 0.0)
	fort.message.emit("%s is back and brings %d %s!" % [r.res_name, n, animal_name(sp, n)])


## Lager-Menü: das letzte Zuchtpaar bleibt (Rinder: 1 Kuh + 1 Ochse, sonst 2 Tiere).
func can_slaughter(sp: String) -> bool:
	return herd.get(sp, 0) > (1 if sp == "kuh" or sp == "ochse" else 2)


## Nachts: satte Tiere im Stall bekommen manchmal Nachwuchs (Hühner nur, wenn Platz ist).
func _night_breeding() -> void:
	var born := []
	for b in fort.buildings:
		if not b.is_stall() or not b.built or not b.fed or not b.breed:
			continue
		# 41. Chat (Max): auch volle Ställe bekommen Junge – der Stall schlachtet sie (Fleisch, Häute). Hühner nicht
		# (werden nie geschlachtet), und nur, solange kein überzähliges Tier mehr auf den Schlachter wartet.
		if b.keep_room() <= b.animal_count() and (b.kind == "henhouse" or butcher_pick(b.kind) != ""):
			continue
		var a: Dictionary = b.animals
		match b.kind:
			"cattle":
				if a.get("kuh", 0) >= 1 and a.get("ochse", 0) >= 1 and fort._rng.randf() < Config.breed_cattle_chance:
					var sp := "kuh" if fort._rng.randf() < 0.5 else "ochse"
					herd[sp] = herd.get(sp, 0) + 1
					born.append("a calf (%s)" % animal_name(sp))
			"pigsty":
				if a.get("schwein", 0) >= 2 and fort._rng.randf() < Config.breed_pig_chance:
					herd["schwein"] = herd.get("schwein", 0) + 1
					born.append("a piglet")
			"henhouse":
				if a.get("huhn", 0) >= 2 and fort._rng.randf() < Config.breed_hen_chance:
					herd["huhn"] = herd.get("huhn", 0) + 1
					born.append("a chick")
			"sheepfold":
				if a.get("schaf", 0) >= 2 and fort._rng.randf() < Config.breed_sheep_chance:
					herd["schaf"] = herd.get("schaf", 0) + 1
					born.append("a lamb")
	if not born.is_empty():
		house_animals()
		fort.message.emit("New young in the stall: " + ", ".join(born))
