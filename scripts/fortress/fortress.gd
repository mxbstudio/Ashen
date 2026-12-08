## Die Festung: Holz (im Feuer und für Gebäude), Nahrung, Bewohner, Gebäude.
## Läuft ständig weiter – auch während der Hüter draußen ist.
## advance(dt) wird jede Sekunde aufgerufen und beim Tod des Hüters mit 60 s ("Zeitsprung").
## v0.3: Bewohner haben Namen, Eigenschaften und Stimmung. Die Stimmung strebt einem Zielwert zu
## (satt? Feuer sicher? Prediger? Wahn des Hüters?), Schocks (Tod, Tor gefallen, Belagerung gehalten)
## verschieben sie sofort. Tote bekommen ein Grab an der Westmauer.
extends Node3D

signal fire_out
signal resident_died(reason: String)
signal message(text: String)

const ResidentScript := preload("res://scripts/fortress/resident.gd")
const HutScript := preload("res://scripts/fortress/hut.gd")
const StockpileScript := preload("res://scripts/fortress/stockpile.gd")
const ArrowScript := preload("res://scripts/arrow.gd")
const ArrowPileScript := preload("res://scripts/fortress/arrow_pile.gd")
const GearDropScript := preload("res://scripts/fortress/gear_drop.gd")
const BuildingScript := preload("res://scripts/fortress/building.gd")
const WorldScript := preload("res://scripts/world.gd")
const PathsScript := preload("res://scripts/fortress/paths.gd")
const STOCKPILE_POS := Vector3(2.8, 0, -5.0)   # Lagerplatz: zwischen Tor und Feuer

## Bauplätze für eigene Häuser (an der Süd- und Ostmauer, innen)
const HUT_SPOTS := [Vector3(-10.4, 0, 10.6), Vector3(-8.4, 0, 10.6), Vector3(-6.4, 0, 10.6), Vector3(-4.4, 0, 10.6),
		Vector3(-2.7, 0, 10.6), Vector3(2.7, 0, 10.6), Vector3(4.4, 0, 10.6), Vector3(6.4, 0, 10.6),
		Vector3(8.4, 0, 10.6), Vector3(10.4, 0, 8.6), Vector3(10.6, 0, 3.0), Vector3(10.6, 0, 1.0),
		Vector3(10.6, 0, -3.2), Vector3(10.6, 0, -5.2), Vector3(-2.6, 0, -6.4)]
const TRAINING_POS := Vector3(-4.0, 0, -9.0)   # Übungsplatz innen neben dem Tor

## Das Lager (Etappe 2 der Mauer): Gut -> Menge, siehe goods.gd.
## Die alten Werte wood/food/stone/bows sind nur noch Fenster auf das Lager, damit der übrige Code weiterläuft:
## wood = Holz, stone = Stein, bows = Bögen, food = alles Essbare zusammen (Zugang landet als Pilze,
## gegessen wird in der Reihenfolge Goods.EAT_ORDER).
var stock := {}
var tool_wear := 0.0               # angesammelte Abnutzung; bei 1,0 zerbricht ein Werkzeug
var stockpile: Node3D              # der Lagerplatz (Etappe 3)
var _transport_t := 0.0

var wood: float:                   # Holz im Feuer/Lager
	get: return stock.get("holz", 0.0)
	set(v): stock["holz"] = v
var food: float:
	get: return food_total()
	set(v): _set_food(v)
var stone: float:                  # Stein (für Feuerstellen)
	get: return stock.get("stein", 0.0)
	set(v): stock["stein"] = v
var bows: int:                     # Bögen im Lager (nicht verteilt)
	get: return int(stock.get("boegen", 0))
	set(v): stock["boegen"] = v
var armed_target := 0              # (alt, v0.2: im Menü eingestellt) – Bögen werden jetzt automatisch verteilt
var _courier_t := 0.0
var _smart_t := 0.0
var residents: Array[Node3D] = []
var buildings: Array[Node3D] = []
var zone_jobs := {}                # Zonen-Arbeit: "west:wood" -> Anzahl Bewohner (am Feuer eingeteilt)

var _burn_acc := 0.0
var _eat_acc := 0.0
var _starve_acc := 0.0
var _survivor_acc := 0.0
var _tick := 0.0
var _fire_dead := false
var graves: Array = []             # [Name, Todesursache] – Gräber an der Westmauer
var burials: Array = []            # 21. Chat: Namen der Toten, die der Totengräber noch bestatten muss
var away: Array = []               # Bewohner, die gerade unterwegs sind (Ereignis): [Identität, Restzeit, Begleitung?]
var ration_t := 0.0                # s mit gekürzten Rationen (Ereignis)
var tools := {"wood": 0, "stone": 0, "food": 0}   # Werkzeug-Stufen: Axt, Spitzhacke, Sammelkorb
var day := 1                       # Tag (v0.4)
var troops_arrived := 1            # Etappe 5: so viele Trupps sind schon da (1 = nur die Vorhut)
var unlocked := {}                 # fünfzehnter Chat: Gebäudearten, die schon baubar sind (statt Ausbaustufe)
var _unlock_init := false
var seen_goods := {}                # Waren, die es schon einmal gab (Lager-Anzeige zeigt sie dann immer)
var herd := {}                     # Etappe 7: alle Tiere des Dorfs, Art -> Anzahl (in Ställen oder grasen frei im Hain)
var sheep_came := false            # Etappe 9: der Hirte mit den Schafen ist da (kommt, wenn der erste Schafstall steht)
var clothed := {"stoff": false, "leder": false}   # Etappe 9: genug Stoff/Leder für Kleidung und Schuhe?
# --- Dorffest (Stufe 8): Max setzt es im Lager-Menü an, gefeiert wird in der nächsten Freizeit am Festplatz.
var feast_planned := false         # angesetzt, wartet auf die Freizeit
var feast_t := 0.0                 # so lange (s) hebt das letzte Fest noch die Stimmung
var feast_cool := 0.0              # so lange (s) bis zum nächsten möglichen Fest
var feasts_held := 0               # so viele Feste wurden schon gefeiert
## Vorrang (Wunsch Max, 2.12.): "" = ausgewogen, "bau" = Baustellen zuerst, "holz" / "nahrung" = sammeln zuerst.
var gear_orders: Array = []        # bestellte Ausrüstung für den Held (noch nicht angelegt), siehe gear_next()
var watch_orders := {}             # 15. Chat: bestellte Ausrüstung für Patrouillen/Wachen (Ware -> Anzahl)

# --- Fokus-Matrix und Mindestwerte (Wunsch Max, 2.12.; ersetzt die Vorrang-Knöpfe) -----------------
const FOCUS_KEYS := ["bau", "holz", "nahrung", "handwerk", "wehr"]
const FOCUS_NAMES := {"bau": "Baustellen", "holz": "Holz", "nahrung": "Nahrung", "handwerk": "Handwerk", "wehr": "Verteidigung"}
const FOCUS_COLORS := {"bau": Color(0.95, 0.7, 0.35), "holz": Color(0.75, 0.55, 0.35), "nahrung": Color(0.6, 0.9, 0.45),
		"handwerk": Color(0.65, 0.75, 0.95), "wehr": Color(0.95, 0.5, 0.45)}
var focus := {"bau": 0.0, "holz": 0.0, "nahrung": 0.0, "handwerk": 0.0, "wehr": 0.0}   # 0 = Mitte (egal) … 1 = außen
const MINIMUM_KEYS := ["holz", "nahrung", "stein"]
var minimum := {"holz": 0, "nahrung": 0, "stein": 0}   # fällt der Vorrat darunter, holen freie Helfer zuerst das


func set_focus(k: String, v: float) -> void:
	focus[k] = clampf(v, 0.0, 1.0)


func reset_focus() -> void:
	for k in focus:
		focus[k] = 0.0


## Wirksamer Fokus 0…1: wie weit diese Achse über dem Schnitt der anderen liegt. Es zählt nur das Verhältnis –
## alle ganz außen ist dasselbe wie alle in der Mitte.
func focus_eff(k: String) -> float:
	var others := 0.0
	for o in FOCUS_KEYS:
		if o != k:
			others += focus[o]
	return clampf(focus[k] - others / float(FOCUS_KEYS.size() - 1), 0.0, 1.0)


## Anteile für die Anzeige („Nahrung 50 %“) – leer, wenn alles gleich ist.
func focus_shares() -> Dictionary:
	var sum := 0.0
	var mx := 0.0
	var mn := 1.0
	for k in FOCUS_KEYS:
		sum += focus[k]
		mx = maxf(mx, focus[k])
		mn = minf(mn, focus[k])
	if sum <= 0.0 or mx - mn < 0.05:
		return {}
	var out := {}
	for k in FOCUS_KEYS:
		out[k] = focus[k] / sum
	return out


func set_minimum(k: String, v: int) -> void:
	minimum[k] = maxi(v, 0)
	_auto_jobs()


## Liegt der Vorrat unter dem eingestellten Mindestwert? (Nahrung = alles Essbare zusammen)
func below_minimum(k: String) -> bool:
	var m: int = minimum.get(k, 0)
	if m <= 0:
		return false
	match k:
		"holz": return wood < m
		"nahrung": return food < m
		"stein": return stone < m
	return false


## So viele Bauleute je Baustelle (mit vollem Fokus „Baustellen“ doppelt so viele).
func builders_per_site() -> int:
	return Config.builders_per_site + roundi(Config.builders_per_site * focus_eff("bau"))


## Darf dieser Bewohner gerade bauen bzw. Baumaterial tragen? Frei – oder mit Vorrang „Baustellen“ auch,
## wer in einem Gebäude arbeitet (er kehrt danach an seinen Platz zurück). Nicht: Turm-Schützen, Zonen-Arbeiter draußen.
func _site_hand(r: Node3D) -> bool:
	if not r.can_carry() or r.is_child():
		return false
	if r.is_free() and not r.has_zone_job():
		return true
	return focus_eff("bau") >= 0.5 and r.job != null and is_instance_valid(r.job) and r.job.kind != "tower" \
			and not r.has_zone_job() and r.state in [0, 2] and not r.is_exposed()
var _loose_herd: Node3D            # sichtbare Tiere ohne Stall (im Hain)
const AnimalsScript := preload("res://scripts/fortress/animals.gd")
const PASTURE_POS := Vector3(-9.0, 0, 19.5)   # hier grasen Tiere ohne Stall (Hain hinter dem Lager)
var day_time := 0.0                # s seit Tagesbeginn
var huts: Array = []               # Bauplätze/Häuser der Bewohner
var _last_phase := "work"
var _desert_acc := 0.0
var _grave_nodes: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var paths: Node3D                  # Wege im Dorf (17. Chat, paths.gd)
var paths_out: Node3D              # 23. Chat: Wege vor der Mauer (gleiches Skript; Wegsuche seit dem 30. Chat um Palisaden)


func _ready() -> void:
	add_to_group("fortress")
	stock = start_stock()
	stockpile = StockpileScript.new()
	add_child(stockpile)
	stockpile.position = STOCKPILE_POS
	_rng.randomize()
	paths = PathsScript.new()       # Wege und Trampelpfade (17. Chat)
	paths.name = "Paths"
	add_child(paths)
	paths.setup(self)
	paths_out = PathsScript.new()
	paths_out.name = "PathsOutside"
	add_child(paths_out)
	paths_out.setup(self, true)
	for p in HUT_SPOTS:
		var h := Node3D.new()
		h.set_script(HutScript)
		add_child(h)
		h.position = p
		huts.append(h)
	_make_training_post()
	_loose_herd = AnimalsScript.new()
	add_child(_loose_herd)
	_loose_herd.position = PASTURE_POS
	_loose_herd.area = Rect2(-3.5, -2.0, 7.0, 4.0)
	for i in Config.residents_start:
		var a := TAU * i / Config.residents_start
		_add_resident(Vector3(cos(a), 0, sin(a)) * 3.5)
	# zwei Paare/Geschwister am Start
	for k in mini(2, residents.size() / 2):
		bond(residents[k * 2], residents[k * 2 + 1], "Geschwister" if k == 0 else "Paar")
	_assign_jobs()


## Neuer Bewohner. identity = gespeicherte/vorgegebene Daten, sonst wird gewürfelt.
func _add_resident(pos: Vector3, identity := {}) -> Node3D:
	var r := Node3D.new()
	r.set_script(ResidentScript)
	add_child(r)
	r.position = pos
	if identity.is_empty():
		identity = new_identity()
	r.setup_identity(identity)
	residents.append(r)
	return r


## Zufälliger Name und Eigenschaften.
func new_identity(extra_traits := []) -> Dictionary:
	var taken := residents.map(func(r): return r.res_name)
	for a in away:
		taken.append(a[0].get("name", ""))
	var t: Array = ResidentData.roll_traits(_rng)
	for e in extra_traits:
		if not t.has(e):
			t.append(e)
	return {"name": ResidentData.pick_name(_rng, taken), "traits": t, "mood": Config.mood_start}


func bond(a: Node3D, b: Node3D, kind: String) -> void:
	a.bond_name = b.res_name
	b.bond_name = a.res_name
	a.bond_kind = kind
	b.bond_kind = kind


func find_resident(n: String) -> Node3D:
	for r in residents:
		if r.res_name == n:
			return r
	return null


func trait_count(t: String) -> int:
	var n := 0
	for r in residents:
		if r.has_trait(t):
			n += 1
	return n


## Stimmung aller ändern (Schock), z. B. +10 nach einer gehaltenen Belagerung.
func mood_shock(amount: float) -> void:
	for r in residents:
		r.mood = clampf(r.mood + amount, 0.0, 100.0)


func average_mood() -> float:
	if residents.is_empty():
		return 0.0
	var sum := 0.0
	for r in residents:
		sum += r.mood
	return sum / residents.size()


## Was die Vorhut (Trupp 1) mitbringt. (Trupp 2 und 3 kommen in Etappe 5.)
static func start_stock() -> Dictionary:
	return {"holz": float(Config.fire_wood_start), "getreide": float(Config.food_start),
			"stein": float(Config.stone_start), "werkzeug": float(Config.tools_start),
			"heilkraeuter": float(Config.herbs_start),
			"pfeile": float(Config.arrows_start)}


## Menge eines Guts im Lager.
func amount(id: String) -> float:
	return stock.get(id, 0.0)


## Gut ins Lager legen bzw. (negativ) herausnehmen. Nie unter 0.
func add_good(id: String, n: float) -> void:
	if id == "food" or id == "wood" or id == "stone":
		id = Goods.LEGACY[id]
	stock[id] = maxf(stock.get(id, 0.0) + n, 0.0)


# --- Plündern (Einbruch ins Lager, Balancing 30.11.) ---
var _plundered := {}
const PLUNDER_GOODS := ["getreide", "holz", "stein"]


func plunder_started() -> void:
	_plundered.clear()


## Ein Eindringling am Lagerplatz: raubt n Einheiten (zufällig, je mehr da ist, desto eher). Gibt zurück, wie viele.
func plunder(n: int) -> int:
	var got := 0
	for k in n:
		var ids: Array = Goods.EAT_ORDER + PLUNDER_GOODS
		var total := 0.0
		for id in ids:
			total += floorf(stock.get(id, 0.0))
		if total < 1.0:
			return got
		var roll := _rng.randf() * total
		for id in ids:
			roll -= floorf(stock.get(id, 0.0))
			if roll < 0.0:
				add_good(id, -1.0)
				if _plundered.is_empty():
					message.emit("Sie plündern den Lagerplatz!")
				_plundered[id] = _plundered.get(id, 0) + 1
				got += 1
				break
	return got


## „12 Getreide, 5 Holz …“ – was beim letzten Einbruch verloren ging.
func plunder_summary() -> String:
	var parts: Array = []
	var ids: Array = _plundered.keys()
	ids.sort_custom(func(a, b): return _plundered[a] > _plundered[b])
	for id in ids:
		parts.append("%d %s" % [_plundered[id], Goods.name_of(id)])
	return ", ".join(parts)


## Wie viele Tage reicht das Essen noch (1 Nahrung pro Bewohner alle Config.food_seconds_per_person)?
func food_days() -> float:
	var per_day := residents.size() * Config.day_length / maxf(Config.food_seconds_per_person, 1.0)
	return food_total() / per_day if per_day > 0.0 else 99.0


## Alles Essbare zusammen.
func food_total() -> float:
	var t := 0.0
	for id in Goods.EAT_ORDER:
		t += stock.get(id, 0.0)
	return t


## Neuer Gesamtwert für Nahrung (alter Code): mehr -> als Pilze dazu, weniger -> in Ess-Reihenfolge abziehen.
func _set_food(v: float) -> void:
	var delta := v - food_total()
	if delta > 0.0:
		stock["pilze"] = stock.get("pilze", 0.0) + delta
		return
	var need := -delta
	for id in Goods.EAT_ORDER:
		if need <= 0.0:
			break
		var have: float = stock.get(id, 0.0)
		var take := minf(have, need)
		if take > 0.0:
			stock[id] = have - take
			need -= take


## Werkzeug nutzt sich ab: units = so viel wurde gerade mit Werkzeug gearbeitet (gesammelt, gefällt, hergestellt).
## Je Config.tool_units_per_tool Einheiten zerbricht eins.
func wear_tools(units: float) -> void:
	if amount("werkzeug") <= 0.0 or Config.tool_units_per_tool <= 0:
		return
	tool_wear += units / float(Config.tool_units_per_tool)
	while tool_wear >= 1.0 and amount("werkzeug") > 0.0:
		tool_wear -= 1.0
		add_good("werkzeug", -1.0)
		var left := int(amount("werkzeug"))
		if left == 0:
			tool_wear = 0.0
			message.emit("Das letzte Werkzeug ist zerbrochen – die Arbeit geht nur noch langsam.")
		else:
			message.emit("Ein Werkzeug ist zerbrochen (noch %d)." % left)


## Arbeitstempo durch Werkzeug: mit Werkzeug 1, ohne Config.no_tool_speed (langsamer).
func tool_speed() -> float:
	return 1.0 if amount("werkzeug") > 0.0 else Config.no_tool_speed


func wood_cap() -> int:
	return Config.wood_cap + Config.storehouse_bonus * _levels_sum("storehouse")


func stone_cap() -> int:
	return Config.stone_cap + Config.storehouse_bonus * _levels_sum("storehouse")


func food_cap() -> int:
	return Config.food_cap + Config.storehouse_bonus * _levels_sum("storehouse")


## Getreide: so viel passt ins Lager, jedes Vorratslager gibt mehr Platz (28. Chat: Kornspeicher entfernt).
func grain_cap() -> int:
	return Config.grain_cap + Config.granary_bonus * _levels_sum("storehouse")


## Alle Stufen dieser Gebäudeart zusammen (mehrere Vorratslager zählen alle).
func _levels_sum(kind: String) -> int:
	var n := 0
	for b in buildings:
		if b.kind == kind:
			n += b.level
	return n


## Stufe des (ersten) Gebäudes dieser Art (0 = nicht gebaut).
func _level_of(kind: String) -> int:
	for b in buildings:
		if b.kind == kind and b.built:
			return b.level
	return 0


func is_fire_burning() -> bool:
	return not _fire_dead


## Wie lange reicht das Holz noch (Sekunden, genau – das angebrannte Scheit zählt mit)?
func wood_seconds_left() -> float:
	return maxf(wood * Config.fire_seconds_per_wood - _burn_acc, 0.0) / fire_burn_factor()


## Feuerhüter sparen Holz.
func fire_burn_factor() -> float:
	return 0.9 if trait_count("feuerhueter") > 0 else 1.0


## Wie viel darf von Holz/Nahrung verbraucht werden? Unter Config.vital_reserve bleibt alles für Feuer und Essen.
## Stein ist nicht überlebenswichtig.
func spendable(kind: String) -> int:
	match kind:
		"wood": return maxi(int(wood) - Config.vital_reserve, 0)
		"food": return maxi(int(food) - Config.vital_reserve, 0)
		"stone": return int(stone)
	return 0


var _chatter_t := 10.0
var patrol_points: Array = []      # 22. Chat: wo gerade Patrouillen draußen unterwegs sind (Begleitschutz), 1× je s


## 22. Chat (Klänge): In der Freizeit unterhalten sich Bewohner, die beisammen stehen – Gemurmel, ab und zu Lachen.
func _chatter_step(dt: float) -> void:
	_chatter_t -= dt
	if _chatter_t > 0.0:
		return
	_chatter_t = randf_range(9.0, 18.0)
	if phase() == "night":
		return
	var cands := residents.filter(func(r): return is_instance_valid(r) and r.state == ResidentScript.State.LIFE \
			and not String(r.activity).contains("schläft"))
	if cands.is_empty():
		return
	var r: Node3D = cands[randi() % cands.size()]
	var near := 0
	for o in cands:
		if o != r and o.global_position.distance_to(r.global_position) < 5.0:
			near += 1
	if near == 0:
		if randf() < 0.15:
			Sfx.play_at("laugh", r.global_position, -4.0, 0.15)
		return
	if randf() < 0.35:
		Sfx.play_at("laugh", r.global_position, 0.0, 0.15)
	else:
		Sfx.play_at("murmur", r.global_position, minf(near, 4) * 1.0 - 3.0, 0.05)


func _process(delta: float) -> void:
	if not UiStyle.is_phone():
		_hover_step()
	if _fire_dead:
		return
	_tick += delta
	if _tick >= 1.0:
		_tick -= 1.0
		advance(1.0)


## 30. Chat (Max): Am PC zeigen Gebäude ihre Einzelheiten und Häuser der Bewohner ihre Namen erst, wenn die Maus
## darüber steht. Der Blickstrahl wird in drei Höhen geprüft, damit auch Dach und Wände zählen.
var _hovered: Node3D = null


func _hover_step() -> void:
	var cam := get_viewport().get_camera_3d()
	var hit: Node3D = null
	if cam:
		var mp := get_viewport().get_mouse_position()
		var o := to_local(cam.project_ray_origin(mp))
		var d := global_transform.basis.inverse() * cam.project_ray_normal(mp)
		if d.y < -0.001:
			for y in [3.0, 1.5, 0.0]:
				var p: Vector3 = o + d * ((y - o.y) / d.y)
				for b in buildings:
					var r: Array = b.rect()
					if p.x >= r[0] and p.x <= r[2] and p.z >= r[1] and p.z <= r[3]:
						hit = b
						break
				if hit == null:
					for h in huts:
						if h.built and Vector2(p.x - h.position.x, p.z - h.position.z).length() < 1.3:
							hit = h
							break
				if hit:
					break
	if hit == _hovered:
		return
	if is_instance_valid(_hovered):
		_hovered.set_hover(false)
	_hovered = hit
	if hit:
		hit.set_hover(true)


## Spielzeit vergehen lassen (normal 1 s pro Aufruf; nach dem Tod 60 s auf einmal).
func advance(dt: float) -> void:
	if _fire_dead:
		return
	# Gebäude produzieren – nur in der Arbeitszeit
	_update_solid()
	for h in huts:
		h.grow_garden(dt)                # Gemüse in den eigenen Gärten wächst
	for b in buildings:
		if b.is_field():
			b.grow(dt)                   # Getreide wächst auch nachts
		if b.is_stall():
			b.stall_tick(dt)             # Tiere geben rund um die Uhr
		if phase() != "work" and b.kind != "tower":
			continue
		# Gebäude arbeiten nur in der Arbeitszeit, dafür entsprechend schneller – pro Tag liefern sie so viel wie früher
		var bdt: float = dt / Config.work_share if b.kind != "tower" else dt
		if b.kind != "tower":
			bdt *= tool_speed()         # ohne Werkzeug arbeitet es sich langsamer
		var out: Dictionary = b.advance(bdt)   # Hergestelltes liegt am Gebäude, Träger bringen es zum Lagerplatz
		wear_tools(out["made"])
		if out.get("arrows", 0) > 0:
			add_good("pfeile", out["arrows"])   # der Bogner legt die Pfeile gleich ins Lager
		if out.get("bows", 0) > 0:
			bows += out["bows"]
			_bowyer_call(b)
			var got := _hand_out_bows()
			for r in got:
				if Sfx.audible(r.global_position):
					message.emit("%s holt sich den neuen Bogen." % r.res_name)
	_chatter_step(dt)
	patrol_points.clear()
	for r in residents:
		if is_instance_valid(r) and r.state == ResidentScript.State.PATROL and r.is_exposed():
			patrol_points.append(r.global_position)
	# Feuerstellen: Bewohner bringen Holz, wenn eine bald leer ist
	_courier_t += dt
	if _courier_t >= 1.0:
		_courier_t = 0.0
		_send_couriers()
	# Träger: Waren zwischen Gebäuden und Lagerplatz bewegen
	_transport_t += dt
	if _transport_t >= 1.0:
		_transport_t = 0.0
		_transport_step()
	# schlaue Bewohner: ruhende Gebäude, freie Bewohner helfen, wo das Lager etwas braucht
	_smart_t += dt
	if _smart_t >= Config.smart_interval:
		_smart_t = 0.0
		var changed := false
		for b in buildings:
			if b.built and b.update_need(self):
				changed = true
		if changed:
			_assign_jobs()
		_auto_jobs()
		house_animals()
		_unlock_step()
		_fill_empty_huts()
	_clock_step(dt)
	_needs_step(dt)
	_goods_step(dt)
	_mood_step(dt)
	# Feuer verbrennt Holz (Feuerhüter sparen etwas)
	_burn_acc += dt * fire_burn_factor()
	while _burn_acc >= Config.fire_seconds_per_wood:
		_burn_acc -= Config.fire_seconds_per_wood
		wood -= 1.0
	if wood <= 0.0:
		wood = 0.0
		_fire_dead = true
		fire_out.emit()
		return
	# Essen: jeder Bewohner isst selbst (am Feuer oder zu Hause), siehe resident.gd – Hunger in _needs_step
	if ration_t > 0.0:
		ration_t -= dt
	# Überlebende finden das Licht
	_survivor_acc += dt * (1.0 + Config.survivor_inn_bonus * tavern_level())   # ein Gasthaus spricht sich herum
	while _survivor_acc >= Config.survivor_interval:
		_survivor_acc -= Config.survivor_interval
		if has_room() and food >= Config.survivor_min_food:   # jetzt auch schon vor den Trupps
			var nr := _add_resident(Vector3(0, 0, -9.5))   # kommt durchs Tor herein
			_assign_jobs()
			Sfx.play_at("pickup", Vector3(0, 0, -9.5), 0.0, 0.0)
			message.emit("%s hat das Licht gefunden (+1 Bewohner)" % nr.title())
	# Unterwegs (Ereignis): zurückkehren
	_away_step(dt)


# --- Träger (Etappe 3 der Mauer) -----------------------------------------------------

## Passt noch etwas von diesem Gut ins Lager?
func room_for(id: String) -> float:
	match id:
		"holz": return wood_cap() - wood
		"stein": return stone_cap() - stone
		"getreide": return grain_cap() - amount(id)
		"bretter", "holzkohle", "eisenerz", "eisen", "stoff", "haeute", "leder", "heilkraeuter":
			return Config.good_cap - amount(id)
	if Goods.is_food(id):
		return food_cap() - food
	return 9999.0


## Einmal pro Sekunde: Was muss getragen werden? Die wichtigsten Aufträge zuerst an freie Bewohner,
## sonst trägt ein Arbeiter des Gebäudes seine Ware selbst weg (wenn sich genug angesammelt hat).
func _transport_step() -> void:
	for r in residents:
		if r.has_carry_job() and not r.is_carrying():
			r.drop_carry()            # Auftrag wurde unterbrochen (z. B. Belagerung): Reservierungen freigeben
	if phase() != "work":
		return
	var reqs := transport_requests()
	for q in reqs:
		# Karren (Wunsch Max): große Ladungen fährt ein Karrenfahrer, wenn einer frei ist
		if int(q.get("avail", q["n"])) >= Config.cart_job_min and not q.get("nocart", false):
			var drv := _free_driver(q)
			if drv:
				var qc: Dictionary = q.duplicate()
				qc["n"] = mini(int(q["avail"]), Config.cart_capacity)
				drv.start_carry(qc)
				continue
		var carrier := _find_carrier(q)
		if carrier == null:
			continue
		carrier.start_carry(q)
	_builder_step()


## Ein freier Karrenfahrer (Karrenschuppen) nahe der Abholstelle – oder null.
func _free_driver(q: Dictionary) -> Node3D:
	var src: Vector3 = q["from"].global_position
	var best: Node3D = null
	var best_d := INF
	for r in residents:
		if not r.is_driver() or r.state != 0 or not r._carry.is_empty() or r._cart_total() > 0 \
				or r.hp < r.max_hp() * 0.6 or r.satiety < Config.hungry_below + 8.0 or r.is_exposed():
			continue
		var d: float = r.global_position.distance_squared_to(src)
		if d < best_d:
			best_d = d
			best = r
	return best


## Alle offenen Transportaufträge, wichtigste zuerst.
## n = was ein Träger mitnimmt, avail = was insgesamt bereitliegt (so viel nimmt ein Karren).
## Auftrag: {from: Gebäude oder Lagerplatz, to: …, good, n, prio}
func transport_requests() -> Array:
	var reqs := []
	var fire_low := wood_seconds_left() < 180.0
	var food_low := food < residents.size() * 2.0
	# was die Baustellen nehmen dürfen (ohne das, was Träger gerade schon am Lagerplatz abholen wollen)
	var budget := {"holz": 0.0 if fire_low else float(spendable("wood")) - _pending_pickup("holz")}
	# Nachbarn beliefern sich direkt (Wunsch Max): liegt ein Abnehmer nah genug, geht die Ware gleich dorthin
	var near := _near_requests(fire_low)
	var near_out: Dictionary = near[1]   # Gebäude -> {Gut: true}: diese Ware geht gerade zum Nachbarn
	var near_in: Dictionary = near[2]    # Gebäude -> {Gut: Menge}, die der Nachbar schon bringt
	reqs.append_array(near[0])
	for b in buildings:
		if not b.built:
			# Baustelle: Material vom Lagerplatz hinbringen (Holz nur, was nicht fürs Feuer gebraucht wird)
			for g in b.build_cost():
				var miss: float = b.site_missing(g)
				if not budget.has(g):
					budget[g] = floorf(amount(g)) - _pending_pickup(g)
				var all := int(minf(minf(ceilf(miss), budget[g]), Config.cart_capacity))
				var n := mini(all, Config.carrier_load)
				if n >= 1:
					budget[g] -= all
					reqs.append({"from": stockpile, "to": b, "good": g, "n": n, "avail": all,
							"prio": Config.site_carry_prio + 4.0 * focus_eff("bau"), "site": true})
			continue
		for g in b.output:
			if near_out.has(b) and near_out[b].has(g):
				continue
			var dst: Node3D = stockpile
			var room := floorf(room_for(g))
			var n: float = minf(floorf(b.output_free(g)), room)
			if n < 1.0:
				continue
			var prio := 1.0 + n / 10.0
			var urgent: bool = (g == "holz" and fire_low) or (Goods.is_food(g) and food_low) or g == "ruestung"
			if g == "ruestung":
				prio += 3.0   # Rüstung für den Held: gleich ins Lager, dort legt er sie an
			if g == "holz":
				prio += 2.5 * focus_eff("holz") + (3.0 if below_minimum("holz") else 0.0)   # Fokus/Mindestwert: zuerst ins Lager
			elif Goods.is_food(g):
				prio += 2.5 * focus_eff("nahrung") + (3.0 if below_minimum("nahrung") else 0.0)
			elif g == "stein":
				prio += 3.0 if below_minimum("stein") else 0.0
			elif b.is_crafter():
				prio += 1.5 * focus_eff("handwerk")
			if g == "holz" and fire_low:
				prio += 3.0
			elif Goods.is_food(g) and food_low:
				prio += 2.0
			# normalerweise erst eine volle Ladung abwarten (oder bis das Gebäude stillsteht)
			if not urgent and n < Config.carrier_load and (not b.resting and b.output.get(g, 0.0) < b.output_cap()):
				continue
			reqs.append({"from": b, "to": dst, "good": g, "n": int(minf(n, Config.carrier_load)), "avail": int(n), "prio": prio})
		for ig in b.input_goods():
			var need: float = b.input_need(ig) - (near_in[b].get(ig, 0.0) if near_in.has(b) else 0.0)
			if need < 1.0:
				continue
			if ig == "holz":
				# Holz (Werkstatt, Backhaus, Brauerei, Zimmerei, Köhlerei): das Feuer geht vor
				var wood_ok := float(spendable("wood")) - _pending_pickup("holz")
				if wood_ok >= 1.0 and not fire_low:
					var n := int(minf(minf(need, wood_ok), Config.carrier_load))
					reqs.append({"from": stockpile, "to": b, "good": "holz", "n": n, "avail": int(minf(need, wood_ok)),
							"prio": 1.5 + (1.5 * focus_eff("handwerk") if b.is_crafter() else 0.0)})
			else:
				# Kochstelle/Backhaus: Getreide (wichtiger, wenn das Essen knapp wird) · Erz, Kohle, Eisen
				var have := floorf(amount(ig)) - _pending_pickup(ig)
				var n2 := int(minf(minf(need, have), Config.carrier_load))
				var pr := 1.6
				if b.kind == "kitchen" or b.kind == "bakery":
					pr = 2.5 if food_low else 1.6
				elif b.kind == "brewery":
					pr = 1.2 if food_low else 1.5   # Bier ist nicht so wichtig wie Brot
				if b.is_crafter():
					pr += 1.5 * focus_eff("handwerk")
				if n2 >= 1:
					reqs.append({"from": stockpile, "to": b, "good": ig, "n": n2, "avail": int(minf(need, have)), "prio": pr})
	# Pfeile einsammeln (Wunsch Max): nur, wenn keine Belagerung läuft und niemand zurückgerufen ist
	var sg := get_tree().get_first_node_in_group("siege")
	if not (sg and sg.get("active")) and not Zones.recalled(get_tree()):
		for p in get_tree().get_nodes_in_group("arrow_piles"):
			if p.is_queued_for_deletion():
				continue
			var na := int(minf(floorf(p.output_free("pfeile")), Config.arrow_carry))
			if na >= 1:
				reqs.append({"from": p, "to": stockpile, "good": "pfeile", "n": na, "avail": na, "prio": 1.7,
						"nocart": true})
		# Ausrüstung von Gefallenen (15. Chat)
		for p in get_tree().get_nodes_in_group("gear_drops"):
			if p.is_queued_for_deletion() or p.good() == "" or p.output_free(p.good()) < 1.0:
				continue
			reqs.append({"from": p, "to": stockpile, "good": p.good(), "n": 1, "avail": 1, "prio": 1.8, "nocart": true})
	reqs.sort_custom(func(a, b): return a["prio"] > b["prio"])
	return reqs


## Nachbarschaft (Wunsch Max): Gebäude, die voneinander abhängen, versorgen sich direkt, wenn sie nah beieinander
## stehen (Abstand Wand zu Wand höchstens `Config.neighbor_radius`). Z. B. Holzfäller → Zimmerei, Mine → Rennofen,
## Wiese → Stall, Stall → Feld (Mist). Getragen wird von den Arbeitern selbst (siehe _find_carrier).
## Rückgabe: [Aufträge, {Gebäude: {Gut: true}} für die Lieferanten, {Gebäude: {Gut: Menge}} für die Abnehmer]
func _near_requests(fire_low: bool) -> Array:
	var reqs := []
	var out_used := {}
	var in_given := {}
	if Config.neighbor_radius <= 0.0:
		return [reqs, out_used, in_given]
	for b in buildings:
		if not b.built or b.output.is_empty():
			continue
		for g in b.output:
			if g == "ruestung" or (g == "holz" and fire_low):
				continue                 # Rüstung zum Held, Holz zuerst ans Feuer
			var have: float = floorf(b.output_free(g))
			if have < 1.0:
				continue
			var best: Node3D = null
			var best_need := 0.0
			var best_d := INF
			for c in buildings:
				if c == b or not c.built:
					continue
				var need: float = _near_need(c, g) - (in_given[c].get(g, 0.0) if in_given.has(c) else 0.0)
				if need < 1.0:
					continue
				var d: float = near_gap(b, c)
				if d <= Config.neighbor_radius and d < best_d:
					best_d = d
					best = c
					best_need = need
			if best == null:
				continue
			var n := int(minf(minf(have, best_need), Config.carrier_load))
			if not out_used.has(b):
				out_used[b] = {}
			out_used[b][g] = true
			if not in_given.has(best):
				in_given[best] = {}
			in_given[best][g] = in_given[best].get(g, 0.0) + n
			reqs.append({"from": b, "to": best, "good": g, "n": n, "avail": n, "prio": 2.0, "near": true})
	return [reqs, out_used, in_given]


## So viel will dieses Gebäude von dem Gut haben (0 = braucht es nicht).
func _near_need(c: Node3D, g: String) -> float:
	if g in c.input_goods():
		return c.input_need(g)
	return 0.0


## Abstand zweier Gebäude von Wand zu Wand (0, wenn sie sich berühren).
static func near_gap(a: Node3D, b: Node3D) -> float:
	var ra: Array = a.rect()
	var rb: Array = b.rect()
	var dx := maxf(0.0, maxf(ra[0] - rb[2], rb[0] - ra[2]))
	var dz := maxf(0.0, maxf(ra[1] - rb[3], rb[1] - ra[3]))
	return Vector2(dx, dz).length()


## Für das Baumenü: welche gebauten Nachbarn würden diese Gebäudeart an dieser Stelle direkt beliefern
## bzw. von ihr beliefert? -> „Holz von Holzfällerhütte · Bretter an Schmiede“ ("" = keine)
func near_partners_text(kind: String, r: Array) -> String:
	if Config.neighbor_radius <= 0.0:
		return ""
	var parts := []
	var ins := BuildingScript.kind_inputs(kind)
	var outs := BuildingScript.kind_outputs(kind)
	for c in buildings:
		if c.kind == "gatework" or c.kind == "wallwork":
			continue
		var cr: Array = c.rect()
		var dx := maxf(0.0, maxf(r[0] - cr[2], cr[0] - r[2]))
		var dz := maxf(0.0, maxf(r[1] - cr[3], cr[1] - r[3]))
		if Vector2(dx, dz).length() > Config.neighbor_radius:
			continue
		var cn: String = BuildingScript.NAMES.get(c.kind, c.kind)
		for g in BuildingScript.kind_outputs(c.kind):
			if g in ins:
				var t := "%s von %s" % [Goods.name_of(g), cn]
				if not t in parts:
					parts.append(t)
		for g in outs:
			if g in BuildingScript.kind_inputs(c.kind):
				var t2 := "%s an %s" % [Goods.name_of(g), cn]
				if not t2 in parts:
					parts.append(t2)
	return " · ".join(parts)


## So viel von einem Gut wollen Träger gerade am Lagerplatz abholen (noch nicht aus dem Lager genommen).
func _pending_pickup(g: String) -> float:
	var n := 0.0
	for r in residents:
		var c: Dictionary = r._carry
		if not c.is_empty() and c["phase"] == 0 and c["from"] == stockpile and c["good"] == g:
			n += c["n"]
	return n


## Wer trägt? Zuerst ein freier Bewohner, der gerade am Feuer bummelt (der nächste zur Abholstelle).
## Sonst – nur beim Abholen an einem Gebäude, wenn genug zusammengekommen ist – einer der Arbeiter dort.
func _find_carrier(q: Dictionary) -> Node3D:
	if q.get("near", false):
		# Nachbarn (Wunsch Max): der Arbeiter des Abnehmers holt es sich selbst, sonst bringt es einer des Lieferanten
		for w in q["to"].workers + q["from"].workers:
			if is_instance_valid(w) and w.can_carry():
				return w
	var src: Vector3 = q["from"].global_position
	var best: Node3D = null
	var best_d := INF
	for r in residents:
		if not r.can_carry() or not r.is_free() or r.has_zone_job():
			continue
		var d: float = r.global_position.distance_squared_to(src)
		if d < best_d:
			best_d = d
			best = r
	if best:
		return best
	if q.get("site", false) and focus_eff("bau") >= 0.5:
		# Vorrang Baustellen: auch Gebäude-Arbeiter tragen das Material hin
		for r in residents:
			if not _site_hand(r) or r.is_free() or r.building_site() != null or r.is_carrying():
				continue
			var d2: float = r.global_position.distance_squared_to(src)
			if d2 < best_d:
				best_d = d2
				best = r
		if best:
			return best
	var b = q["from"]
	if b != stockpile and q["n"] >= mini(Config.carrier_load, int(b.output_cap()) - 2):
		for w in b.workers:
			if is_instance_valid(w) and w.can_carry():
				return w
	if b != stockpile and b.get("resting") == true:   # nur Gebäude (Pfeilhaufen haben kein „ruht“)
		return _resting_carrier(b)
	# Ware zum Verarbeiten (Kochstelle: Getreide, Werkstatt: Holz): ist kein Träger frei, holt ein Arbeiter sie selbst
	var dst = q["to"]
	if b == stockpile and dst != stockpile and dst.built:
		for w in dst.workers:
			if is_instance_valid(w) and w.can_carry():
				return w
	return null


## Wunsch Max (16. Chat): Ein Gebäude hat nichts zu tun, sitzt aber auf seinen Waren – dann bringt einer der Bewohner
## sie selbst ins Lager: zuerst wer zuletzt dort gearbeitet hat, sonst ein freier Helfer im Dorf, sonst der nächste
## Bewohner im Dorf, der gerade tragen kann (auch einer, der in einem anderen Gebäude arbeitet – nur für den einen Gang).
func _resting_carrier(b: Node3D) -> Node3D:
	for w in b.workers + b.last_workers:
		if is_instance_valid(w) and residents.has(w) and w.can_carry():
			return w
	var src: Vector3 = b.global_position
	var best: Node3D = null
	var best_d := INF
	var best_free := false
	for r in residents:
		if not r.can_carry() or (r.has_zone_job() and not r.auto_job):
			continue
		var free: bool = r.is_free()
		var d: float = r.global_position.distance_squared_to(src)
		if (free and not best_free) or (free == best_free and d < best_d):
			best = r
			best_d = d
			best_free = free
	return best


## Wie viel liegt gerade nicht im Lager: an Gebäuden zum Abholen und unterwegs in Händen.
func goods_outside_stock() -> Dictionary:
	var d := {}
	for b in buildings:
		for g in b.output:
			if b.output[g] >= 1.0:
				d[g] = d.get(g, 0.0) + b.output[g]
	for r in residents:
		var c: Dictionary = r.carried()
		if not c.is_empty():
			d[c["good"]] = d.get(c["good"], 0.0) + c["n"]
	return d


## Ein Bewohner stirbt. victim = null -> bevorzugt einer ohne Arbeit, sonst der letzte.
## reason darf "%s" für den Namen enthalten. Er bekommt ein Grab, alle trauern, der Verbundene am meisten.
func kill_resident(reason: String, victim: Node3D = null) -> void:
	if residents.is_empty():
		return
	if victim == null or not residents.has(victim):
		victim = residents[-1]
		for r in residents:
			if r.job == null and not r.has_zone_job() and not r.is_child():
				victim = r
				break
	if "%s" in reason:
		reason = reason % victim.res_name
	else:
		reason = "%s – %s" % [reason, victim.res_name]
	graves.append([victim.res_name, reason])
	burials.append(victim.res_name)   # 21. Chat: der Totengräber bestattet sie (Trauerfeier)
	if burials.size() > 6:
		burials.pop_front()
	_update_graves()
	remove_resident(victim, reason, true)


## Bewohner verlässt die Festung (tot, verbannt, fortgegangen). death = trauern die anderen?
func remove_resident(victim: Node3D, reason: String, death := false, keep_bond := false) -> void:
	if not residents.has(victim):
		return
	victim.drop_carry(death)   # Reservierungen freigeben; was er trug, landet im Lager (stirbt er, ist es weg)
	if death:
		victim.wgear_drop()        # 15. Chat: Ausrüstung bleibt zum Teil liegen
	else:
		victim.wgear_return()
	if death:
		for r in residents:
			if r == victim:
				continue
			r.mood = maxf(r.mood - Config.mood_on_death, 0.0)
			if r.bond_name == victim.res_name:
				r.grief = Config.grief_time
				r.mourns = victim.res_name   # für den Grabbesuch (Friedhof)
				r.mood = maxf(r.mood - 30.0, 0.0)
				message.emit("%s trauert um %s." % [r.res_name, victim.res_name])
	if victim.house:
		victim.house.move_out(victim)
	for h in huts:
		if h.claimed_by == victim:
			h.claimed_by = null
	if not keep_bond:
		for r in residents:
			if r.bond_name == victim.res_name:
				r.bond_name = ""
	# seine Zonen-Arbeit fällt weg (sonst würde einer aus einem Gebäude nachrücken)
	var key: String = victim.zone_key()
	if key != "" and zone_jobs.get(key, 0) > 0:
		zone_jobs[key] -= 1
	for b in buildings:
		if b.workers.has(victim):
			b.wanted = maxi(b.wanted - 1, 0)
	residents.erase(victim)
	victim.queue_free()   # sein Bogen geht mit verloren
	_assign_jobs()
	if death:
		resident_died.emit(reason)
	message.emit(reason)


# --- Pfeile (Wunsch Max, neunter Chat) -------------------------------------------------------

## Sind Pfeile im Lager? Sonst werfen die Schützen Steine (weniger Schaden, kürzere Reichweite).
func has_arrows() -> bool:
	return amount("pfeile") >= 1.0


## Reichweite eines Schützen: ohne Pfeile kürzer (Steinwurf).
func shot_range(r: float) -> float:
	return r if has_arrows() else r * Config.stone_throw_range


## Ein Bewohner (oder der Turm) schießt: verbraucht 1 Pfeil – ohne Pfeile fliegt ein Stein.
## by = wer den Treffer meldet (hit()), dmg = Schaden mit Pfeil.
func shoot(by: Node, from: Vector3, target: Node3D, dmg: float) -> void:
	var arrow := Node3D.new()
	arrow.set_script(ArrowScript)
	if has_arrows():
		add_good("pfeile", -1.0)
		arrow.spent_to = self
	else:
		arrow.stone = true
		dmg *= Config.stone_throw_damage
	add_child(arrow)
	arrow.global_position = from
	arrow.launch(target, dmg, {}, by)


## Ein verschossener Pfeil landet: ein Teil bleibt brauchbar liegen (Haufen in der Nähe, sonst ein neuer).
func arrow_spent(pos: Vector3) -> void:
	if _rng.randf() >= Config.arrow_recover:
		return
	pos.y = 0.0
	for p in get_tree().get_nodes_in_group("arrow_piles"):
		if not p.is_queued_for_deletion() and Vector2(p.global_position.x - pos.x, p.global_position.z - pos.z).length() < 3.0:
			p.add(1.0)
			return
	add_arrow_pile(pos, 1.0)


func add_arrow_pile(pos: Vector3, n: float) -> Node3D:
	var pile := Node3D.new()
	pile.set_script(ArrowPileScript)
	pile.output["pfeile"] = n
	add_child(pile)
	pile.global_position = Vector3(pos.x, 0.0, pos.z)
	return pile


## Pfeile, die noch draußen liegen (für Lager-Anzeige und Speicherstand).
func arrows_lying() -> int:
	var n := 0.0
	for p in get_tree().get_nodes_in_group("arrow_piles"):
		if not p.is_queued_for_deletion():
			n += p.output.get("pfeile", 0.0)
	return int(n)


## Alle Bögen: im Lager + von Bewohnern getragen.
func bows_total() -> int:
	return bows + armed_count()


func armed_count() -> int:
	var n := 0
	for r in residents:
		if r.has_bow:
			n += 1
	return n


## Der Bogner ruft, wenn ein Bogen fertig ist.
func _bowyer_call(workshop: Node3D) -> void:
	var calls := ["Ein Bogen ist fertig!", "Bogen fertig – wer will?", "Noch einer für die Mauer!", "Fertig! Holt ihn euch!"]
	var text: String = calls[_rng.randi() % calls.size()]
	var bowyer: Node3D = null
	for w in workshop.workers:
		if is_instance_valid(w):
			bowyer = w
			break
	var where: Vector3 = bowyer.global_position if bowyer else workshop.global_position
	if bowyer:
		bowyer.shout(text)
	Sfx.play_at("call", where, 0.0, 0.05)
	# Meldung nur, wenn der Hüter den Ruf hören kann (draußen hört man ihn nicht)
	if Sfx.audible(where):
		message.emit("%s (Bogner): „%s“" % [bowyer.res_name, text] if bowyer else "Werkstatt: „%s“" % text)


## Bögen verteilen: Bögen im Lager gehen automatisch an Bewohner ohne Bogen –
## wer draußen arbeitet, zuerst. Wer schon einen hat, behält ihn. Gibt die neuen Träger zurück.
func _hand_out_bows() -> Array:
	var got := []
	var order := residents.filter(func(r): return not r.has_bow)
	order.sort_custom(func(a, b): return (a.is_patrol() and not b.is_patrol()) \
			or (a.is_patrol() == b.is_patrol() and a.has_zone_job() and not b.has_zone_job()))   # Patrouillen zuerst
	for r in order:
		if bows <= 0:
			break
		r.has_bow = true
		bows -= 1
		got.append(r)
	return got


## Feuerstellen, die bald ausgehen: ein Bewohner aus der Festung bringt Holz.
func _send_couriers() -> void:
	if Zones.recalled(get_tree()):
		return
	_torch_couriers()
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		if not pit.needs_wood() or (pit.courier and is_instance_valid(pit.courier)):
			continue
		var n := mini(Config.firepit_courier_wood, pit.wood_space())
		if n <= 0 or spendable("wood") < n:
			continue
		# nur freie Bewohner (ohne Gebäude und ohne Zone) springen ein
		var best: Node3D = null
		for r in residents:
			if r.state == 0 and r.is_free() and r.hp >= r.max_hp() * 0.6:
				best = r
				break
		if best == null:
			return
		wood -= n
		best.start_delivery(pit, n)


## Fackeln (elfter Chat, Max: „gehen immer wieder aus“): Bisher legten nur Bewohner nach, die zufällig in der Zone
## arbeiteten. Jetzt bringt ein freier Bewohner von selbst Brennstoff, wenn eine Fackel unter Config.torch_courier_below ist
## (Holz – die Laterne Holzkohle), und er bringt eine fertige Laterne aus dem Lager zur bestellten Fackel.
func _torch_couriers() -> void:
	for t in get_tree().get_nodes_in_group("torches"):
		if not t.built or (t.courier and is_instance_valid(t.courier)) or (t.tender and is_instance_valid(t.tender)):
			continue
		var good := ""
		var n := 0
		if t.lantern_wanted and not t.lantern and amount("laterne") >= 1.0:
			good = "laterne"
			n = 1
		elif t.needs_wood():
			good = t.fuel_good()
			n = mini(Config.firepit_courier_wood, t.wood_space())
			n = mini(n, spendable("wood") if good == "holz" else int(amount(good)))
		if n <= 0:
			continue
		var best := _courier_candidate()
		if best == null:
			return
		add_good(good, -float(n))
		best.start_delivery(t, n, good)


## Wer kann Brennstoff bringen? Freie Bewohner – sonst einer, dessen Gebäude gerade ruht.
func _courier_candidate() -> Node3D:
	var alt: Node3D = null
	for r in residents:
		if r.state != 0 or r.is_child() or r.hp < r.max_hp() * 0.6 or r.refuses():
			continue
		if r.is_free():
			return r
		if alt == null and r.job and is_instance_valid(r.job) and r.job.resting and not r.has_zone_job():
			alt = r
	return alt


## Laternen, die die Schmiede noch machen soll: bestellt, nicht fertig, nicht im Lager und nicht unterwegs.
func lanterns_wanted() -> int:
	var n := 0
	for t in get_tree().get_nodes_in_group("torches"):
		if t.lantern_wanted and not t.lantern and not (t.courier and is_instance_valid(t.courier) and t.courier._delivery_good == "laterne"):
			n += 1
	return maxi(n - int(amount("laterne")), 0)


## Wie viele Bewohner sind insgesamt für Zonen eingeteilt?
func zone_workers_total() -> int:
	var n := 0
	for k in zone_jobs:
		n += zone_jobs[k]
	return n


## Zonen-Arbeit ändern (aus dem Einteilen-Menü). Gibt zurück, ob es geklappt hat.
func change_zone_job(zone_id: String, kind: String, delta: int) -> bool:
	var key := "%s:%s" % [zone_id, kind]
	var n: int = zone_jobs.get(key, 0) + delta
	if n < 0 or (delta > 0 and free_count() <= 0):
		return false   # einteilen nur, wenn ein Bewohner frei ist
	zone_jobs[key] = n
	_assign_jobs()
	return true


## Wie viele Bewohner sind gerade draußen vor der Mauer?
func residents_outside() -> int:
	var n := 0
	for r in residents:
		if r.is_exposed():
			n += 1
	return n


## Ladung (Trage des Hüters oder eines Bewohners) abgeben. Was über die Lagergrenze geht, bleibt in der Trage.
func deposit(carry: Dictionary) -> Dictionary:
	var gave := {"wood": 0, "food": 0, "stone": 0}
	var w := mini(carry.get("wood", 0), int(wood_cap() - wood))
	var f := mini(carry.get("food", 0), int(food_cap() - food))
	var st := mini(carry.get("stone", 0), int(stone_cap() - stone))
	wood += w
	food += f
	stone += st
	for k in ["wood", "food", "stone"]:
		if carry.has(k):
			carry[k] -= {"wood": w, "food": f, "stone": st}[k]
	gave["wood"] = w
	gave["food"] = f
	gave["stone"] = st
	return gave


## Verbessern möglich? Die Reserve (5 Holz) bleibt immer fürs Feuer.
## (Neu gebaut wird über Baustellen, siehe add_site.)
func can_build(b: Node3D) -> bool:
	if not (b.built and b.can_improve() and spendable("wood") >= improve_wood(b) and improve_blocker(b) == ""):
		return false
	var extra := improve_extra(b)
	for g in extra:
		if amount(g) < extra[g]:
			return false
	return true


## Holz für den nächsten Ausbau. 29. Chat: Haus-Reihe = nur die Differenz zum Neubau.
func improve_wood(b: Node3D) -> int:
	if b.upgrade_kind() != "":
		return int(b.upgrade_cost().get("holz", 0))
	return b.next_cost()


## 23. Chat: Was kostet der nächste Ausbau außer Holz? Werkstatt → Schmiede: Stein + Bretter (wie früher die Schmiede).
## 29. Chat: Bäckerei → Mühle: Stein + Bretter · Haus-Reihe: die Differenz zum Neubau des nächsten Hauses.
func improve_extra(b: Node3D) -> Dictionary:
	if b.kind == "workshop" and b.level == 1:
		return {"stein": Config.cost_smithy_stone, "bretter": Config.cost_smithy_boards}
	if b.kind == "bakery" and b.level == 1:
		return {"stein": Config.mill_cost_stone, "bretter": Config.mill_cost_boards}
	if b.upgrade_kind() != "":
		var d: Dictionary = b.upgrade_cost()
		d.erase("holz")
		return d
	return {}


## Alles, was der nächste Ausbau kostet (für den Knopf): „4 Holz, 4 Stein“.
func improve_cost_text(b: Node3D) -> String:
	var d := {}
	var w := improve_wood(b)
	if w > 0:
		d["holz"] = w
	d.merge(improve_extra(b))
	return BuildingScript.cost_text(d) if not d.is_empty() else "kostenlos"


## Warum kann dieses Gebäude (noch) nicht verbessert werden? "" = es geht (vom Holz abgesehen).
## Kochstelle → Gasthaus erst ab Ausbaustufe 2 (Wunsch Max).
func improve_blocker(b: Node3D) -> String:
	if b.kind == "kitchen" and b.level == 1 and not _has_built("farm"):
		return "Gasthaus braucht: Farm"
	if b.kind == "bakery" and b.level == 1 and not _has_built("sawmill"):
		return "Mühle braucht: Zimmerei"
	var nk: String = b.upgrade_kind()
	if nk != "" and not kind_unlocked(nk):
		return "%s %s" % [BuildingScript.NAMES[nk], kind_needs_text(nk)]
	if (b.kind == "bakery" and b.level == 1) or nk != "":
		var ex := improve_extra(b)
		for g in ex:
			if amount(g) < ex[g]:
				return "Es fehlt: %s" % BuildingScript.cost_text(ex)
	if b.kind == "woodcutter" and b.level == 2 and not _has_built("sawmill"):
		return "Försterei braucht: Zimmerei"
	if b.kind == "gatherer" and b.level == 2 and not _has_built("herbgarden"):
		return "Pilzzucht braucht: Kräutergarten"
	if b.kind == "workshop" and b.level == 1:
		if not _has_built("smelter"):
			return "Schmiede braucht: Rennofen"
		var extra := improve_extra(b)
		for g in extra:
			if amount(g) < extra[g]:
				return "Schmiede braucht: %s" % BuildingScript.cost_text(extra)
	return ""


## Eine Stufe verbessern (sofort, bezahlt mit Holz aus dem Lager).
func build(b: Node3D) -> void:
	if not can_build(b):
		return
	var c: int = improve_wood(b)
	wood -= c
	var extra := improve_extra(b)
	for g in extra:
		add_good(g, -float(extra[g]))
	var nk: String = b.upgrade_kind()
	if nk != "":
		# 29. Chat: Haus-Reihe – aus dem Haus wird das nächste (Unterstand → Hütte → Fachwerkhaus)
		var was: String = b.display_name()
		b.change_kind(nk)
		message.emit("%s ist jetzt %s (%s)" % [was, ("ein " if nk == "timber" else "eine ") + b.display_name(),
				improve_cost_text_paid(c, extra)])
		return
	b.improve()
	if b.kind == "cemetery":
		_update_graves()   # die Gräber ziehen auf den Friedhof
	b.wanted = b.capacity()   # neue Plätze: freie Bewohner rücken automatisch nach
	_assign_jobs()
	if b.level == 1:
		message.emit("%s gebaut (−%d Holz)" % [b.display_name(), c])
	elif b.kind == "kitchen" and b.level == 2:
		message.emit("Die Kochstelle ist jetzt ein Gasthaus – hier wird gegessen (−%d Holz)" % c)
	elif b.kind == "workshop" and b.level == 2:
		message.emit("Die Werkstatt ist jetzt eine Schmiede: Werkzeug, Waffen und Rüstung entstehen hier (−%d Holz, %s)" % [
				c, BuildingScript.cost_text(extra)])
	elif b.kind == "bakery" and b.level == 2:
		message.emit("Die Bäckerei hat jetzt eine Mühle: Getreide → Mehl → Brot, schneller und mehr (%s)" % improve_cost_text_paid(c, extra))
	else:
		message.emit("%s auf Stufe %d (−%d Holz)" % [b.display_name(), b.level, c])


## „−4 Holz, −4 Stein“
static func improve_cost_text_paid(w: int, extra: Dictionary) -> String:
	var parts := []
	if w > 0:
		parts.append("−%d Holz" % w)
	for g in extra:
		parts.append("−%d %s" % [extra[g], Goods.name_of(g)])
	return ", ".join(parts)


# --- Bauen (Etappe 4 der Mauer): Raster, Baustellen, Ruinen ---------------------------

const GRID := 2.0                  # Rasterfeld 2 × 2 m
const BUILD_MIN := Vector2(-46, -10)   # Baugebiet hinter der Mauer (x, z; Wunsch Max 30.11.: breiter, vorher ±28) …
const BUILD_MAX := Vector2(46, 44)     # … bis zum Hain im Süden (16. Chat, Wunsch Max: 20 m tiefer, vorher z = 24)
## Fester Kern: hier darf nichts gebaut werden (x0, z0, x1, z1)
const CORE_AREAS := [
	[-5.0, -5.0, 5.0, 5.0],        # Feuer und der Platz drumherum
	[-3.0, -10.5, 3.0, -5.0],      # Weg vom Tor zum Feuer
	[0.5, -7.6, 5.4, -2.4],        # Lagerplatz
	[-5.6, -10.0, -2.4, -8.0],     # Übungsplatz
	[3.4, -10.6, 6.6, -8.2],       # Platz für die Torverstärkung (Etappe 10, GATEWORK_POS)
	[-9.0, -10.6, -5.8, -8.2],     # Platz für den Wehrgang-Ausbau (22. Chat, WALLWORK_POS)
	[-11.4, -9.8, -9.2, 3.4],      # Gräber an der Westmauer
	[-29.5, 36.0, 29.5, 47.0],     # der Hain hinter dem Lager (16. Chat: 20 m nach hinten)
	[39.6, -10.5, 42.4, 47.0],     # der Bach an der Ostseite (Etappe 9, world.STREAM_X)
	[-42.8, 2.2, -39.2, 5.8],      # die Solequelle an der Westseite (world.SOLE_POS)
]
## Etappe 5: die Gebäude der Stufe 1 ersetzen die alten (Trümmerhof, Pilzkeller, Gasthaus, Karrenschuppen).
## Werkstatt und Wachturm entstehen aus den Ruinen; ältere Spielstände behalten ihre alten Gebäude.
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
	"kitchen": [], "woodcutter": [], "gatherer": [], "shelter": [], "storehouse": [],
	"farm": [], "tower": [], "cemetery": [], "fishpond": [], "cottage": [["woodcutter"]],
	"sawmill": [["woodcutter"]], "herbgarden": [["gatherer"]], "carts": [["storehouse"]],
	"henhouse": [["farm"]], "bakery": [["farm"]], "brewery": [["farm"]],
	"cattle": [["farm"]], "pigsty": [["farm"]], "sheepfold": [["farm"]],   # 29. Chat: Farm statt Getreidefeld + Scheune
	"charcoal": [["woodcutter"]],
	"outpost": [["tower"]],
	"fisherhut": [["fishpond"]], "orepit": [["sawmill"]],
	"mine": [["sawmill"]], "orchard": [["sawmill"]], "timber": [["sawmill"]],
	"smelter": [["mine"], ["charcoal"]],
	"church": [["sheepfold"]], "festground": [["sheepfold"]],   # brauchen Stoff (Schafstall)
	"tannery": [["cattle", "pigsty"]],                         # Häute aus den Ställen
	"smithy": [["smelter"]], "guardhouse": [["smithy"]], "infirmary": [["guardhouse"], ["herbgarden"]], "quarry": [["smithy"]],
}
## Reihenfolge im Baumenü: grob wie früher die Stufen (Abschnittstitel, Arten)
const BUILD_GROUPS := [["Grundversorgung", ["kitchen", "woodcutter", "gatherer", "storehouse", "carts", "cemetery", "fishpond", "fisherhut"]],
		["Wohnen", ["shelter", "cottage", "timber"]],
		["Felder und Vieh", ["farm", "henhouse", "cattle", "pigsty", "sheepfold"]],
		["Verteidigung", ["palisade", "tower", "outpost", "guardhouse", "infirmary"]],
		["Essen und Trinken", ["bakery", "brewery", "herbgarden"]],
		["Werkzeug und Bau", ["workshop", "sawmill", "charcoal", "mine", "orepit", "smelter", "quarry"]],
		["Textil und Gemeinschaft", ["tannery", "orchard", "church", "festground"]]]
const BUILD_KINDS := ["kitchen", "woodcutter", "gatherer", "shelter", "cottage", "storehouse", "carts", "farm",
		"cattle", "pigsty", "henhouse", "sheepfold", "tower", "bakery", "brewery",
		"sawmill", "charcoal", "mine", "smelter", "workshop", "timber",
		"quarry", "tannery", "church", "orchard", "fishpond", "festground", "herbgarden", "cemetery", "guardhouse",
		"infirmary", "outpost", "fisherhut", "orepit", "palisade"]
## Ruinen (Lage und Größe in world.gd): was daraus wird, wenn man sie repariert
const RUIN_REPAIR := {"lager": "storehouse", "wachhaus": "tower", "schmiede": "workshop"}


## Alle gesperrten Flächen: fester Kern, Häuser der Bewohner, Ruinen, Gebäude und Baustellen.
func blocked_areas() -> Array:
	var out: Array = CORE_AREAS.duplicate()
	for h in huts:
		var p: Vector3 = h.position
		out.append([p.x - 1.0, p.z - 1.0, p.x + 1.0, p.z + 1.0])
	for r in WorldScript.RUINS:
		var p: Vector3 = r["pos"]
		var sz: Vector3 = r["size"]
		out.append([p.x - sz.x / 2.0 - 0.4, p.z - sz.z / 2.0 - 0.4, p.x + sz.x / 2.0 + 0.4, p.z + sz.z / 2.0 + 1.0])
	for b in buildings:
		out.append(b.rect())
		if b.is_field():
			out.append_array(b.plot_rects())   # 29. Chat: die Felder der Farm
	for h in huts:
		if h.garden:
			out.append(h.garden_rect())
	return out


## Darf an diesem Haus ein Garten angelegt werden? (gebaut, noch keiner, und die Fläche daneben ist frei)
func garden_allowed(h: Node3D) -> bool:
	if h == null or not h.built or h.garden:
		return false
	var g: Array = h.garden_rect()
	if g[0] < BUILD_MIN.x or g[2] > BUILD_MAX.x or g[3] > BUILD_MAX.y:
		return false
	for a in blocked_areas():
		if g[0] < a[2] - 0.01 and g[2] > a[0] + 0.01 and g[1] < a[3] - 0.01 and g[3] > a[1] + 0.01:
			return false
	return not paths.road_in_rect(g)   # auf Wegen wird nichts angelegt


# --- Feste Gebäude (Wunsch Max): Bewohner laufen nicht mehr hindurch ----------------------
var _solid: Array = []             # [x0, z0, x1, z1] der festen Häuser (Felder, Wiesen, Gärten, Grube nicht)


func _update_solid() -> void:
	_solid.clear()
	var m := 0.3                     # so viel Abstand halten sie zur Wand
	for b in buildings:
		if not b.built or b.kind == "garden" or b.kind == "festground":
			continue   # darüber kann man laufen
		if b.kind == "palisade":
			var pr: Array = b.pal_rect()   # schräges Stück auf einer Sechseck-Seite
			_solid.append([pr[0] - m, pr[1] - m, pr[2] + m, pr[3] + m])
			continue
		var fp: Vector2 = b.footprint() / 2.0
		if b.kind == "tower" or b.kind == "outpost":
			fp = Vector2(1.0, 1.0)
		var p: Vector3 = b.position
		_solid.append([p.x - fp.x - m, p.z - fp.y - m, p.x + fp.x + m, p.z + fp.y + m])
	for h in huts:
		if h.built:
			var p: Vector3 = h.position
			_solid.append([p.x - 0.75 - m, p.z - 0.75 - m, p.x + 0.75 + m, p.z + 0.75 + m])
	_pal_solid.clear()
	for b in buildings:
		if b.kind == "palisade" and b.built:
			var a: Array = b.pal_rect()
			_pal_solid.append([a[0] - m, a[1] - m, a[2] + m, a[3] + m])


static func _inside(p: Vector3, r: Array) -> bool:
	return p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]


## Schritt eines Bewohners anpassen: Läuft er in ein Haus, geht er an der Wand entlang außen herum
## (zur Ecke, die näher am Ziel liegt). Liegt das Ziel im Haus (Schlafplatz, Unterstand) oder steht er
## schon darin, darf er durch.
func avoid(from: Vector3, target: Vector3, step: Vector3, only_palisades := false) -> Vector3:
	var list: Array = _pal_solid if only_palisades else _solid
	if list.is_empty():
		return step
	var o := global_position
	var pos := from - o
	var tgt := target - o
	var np := pos + step
	var len := step.length()
	for r in list:
		if not _inside(np, r) or _inside(tgt, r) or _inside(pos, r):
			continue
		if pos.x <= r[0] or pos.x >= r[2]:
			# kommt von links/rechts: an der Wand entlang in z
			var dz := signf(step.z) if absf(step.z) > len * 0.15 else (1.0 if tgt.z > (r[1] + r[3]) / 2.0 else -1.0)
			step = Vector3(0, 0, dz * len)
		else:
			var dx := signf(step.x) if absf(step.x) > len * 0.15 else (1.0 if tgt.x > (r[0] + r[2]) / 2.0 else -1.0)
			step = Vector3(dx * len, 0, 0)
		np = pos + step
	return step


func _rect_of(p: Vector3, hs := Vector3.ZERO) -> Array:
	var h := Vector2(BuildingScript.SIZE, BuildingScript.SIZE) / 2.0
	if hs != Vector3.ZERO:
		h = Vector2(hs.x / 2.0 + 0.3, hs.z / 2.0 + 0.3)
	return [p.x - h.x, p.z - h.y, p.x + h.x, p.z + h.y]


## Mitte eines 2 × 2-Gebäudes auf das Raster setzen (Ecken auf den Rasterlinien).
static func snap(p: Vector3) -> Vector3:
	return Vector3(roundf(p.x / GRID) * GRID, 0, roundf(p.z / GRID) * GRID)


## Mitte eines Gebäudes mit c Rasterfeldern (Kirche) so setzen, dass die Ränder auf den Rasterlinien liegen.
static func snap_cells(p: Vector3, c: Vector2i) -> Vector3:
	var h := Vector2(c) * GRID / 2.0
	return Vector3(roundf((p.x - h.x) / GRID) * GRID + h.x, 0, roundf((p.z - h.y) / GRID) * GRID + h.y)


## Frei gebaute Wachtürme (Wunsch Max: ein zweiter Turm neben dem aus der Wachhaus-Ruine), Baustellen mitgezählt.
func free_towers() -> int:
	var n := 0
	for b in buildings:
		if b.kind == "tower" and b.ruin_id == "":
			n += 1
	return n


## Baugebiet für diese Gebäudeart: der kleine Wachturm steht draußen vor der Mauer, alles andere im Lager.
const OUTPOST_MIN := Vector2(-45, -110)   # 21. Chat: größere Karte (vorher (-28, -70) … (28, -17))
const OUTPOST_MAX := Vector2(45, -17)


func area_min(kind: String) -> Vector2:
	return OUTPOST_MIN if BuildingScript.is_outside_kind(kind) else BUILD_MIN


func area_max(kind: String) -> Vector2:
	return OUTPOST_MAX if BuildingScript.is_outside_kind(kind) else BUILD_MAX


## Kleine Wachtürme (Baustellen mitgezählt).
func outposts() -> int:
	return buildings.filter(func(b): return b.kind == "outpost").size()


## Kleiner Wachturm (Wunsch Max, 4.12.): nur draußen, nicht vor dem Tor, nicht auf Bäumen/Felsen, mit Abstand.
func _outpost_blocker(p: Vector3) -> String:
	if not kind_unlocked("outpost"):
		return kind_needs_text("outpost")
	if p.x < OUTPOST_MIN.x or p.x > OUTPOST_MAX.x or p.z < OUTPOST_MIN.y or p.z > OUTPOST_MAX.y:
		return "nur draußen vor der Mauer (nicht zu weit weg)"
	if absf(p.x) < 5.0 and p.z > -27.0:
		return "vor dem Tor muss der Weg frei bleiben"
	if Vector2(p.x, p.z).distance_to(Vector2(WorldScript.MID_POS.x, WorldScript.MID_POS.z)) < 6.0:
		return "zu nah am Fackelplatz"
	var n := 0
	for b in buildings:
		if b.kind != "outpost":
			continue
		n += 1
		if Vector2(b.position.x - p.x, b.position.z - p.z).length() < Config.outpost_gap:
			return "zu nah am nächsten kleinen Wachturm"
	if n >= Config.outposts_max:
		return "es gibt schon %d kleine Wachtürme" % Config.outposts_max
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.0, 2.4)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "hier steht ein Baum oder Fels"
	return ""


## 22. Chat: Fischerhütte und Lehmstich – draußen, direkt am Bach (der Bach kommt vom Ostrand, ZoneDefs.STREAM_OUT).
func _outwork_blocker(p: Vector3, kind: String) -> String:
	if not kind_unlocked(kind):
		return kind_needs_text(kind)
	if p.x < OUTPOST_MIN.x or p.x > OUTPOST_MAX.x or p.z < OUTPOST_MIN.y or p.z > OUTPOST_MAX.y:
		return "nur draußen vor der Mauer (nicht zu weit weg)"
	var d := ZoneDefs.stream_out_dist(p)
	if kind == "orepit":
		# 23. Chat: Erzgrube nur direkt an einer Erzader (Graue Klippen); der Bach spielt keine Rolle
		var near := INF
		for rk in get_tree().get_nodes_in_group("rocks"):
			if rk.get("ore"):
				near = minf(near, Vector2(rk.global_position.x - p.x, rk.global_position.z - p.z).length())
		if near > Config.orepit_range:
			return "muss direkt an eine Erzader (Graue Klippen, rostrote Felsen)"
		d = 3.0
	if d > 3.6:
		return "muss direkt an den Bach (draußen am Ostrand)"
	if d < 2.0:
		return "zu nah am Wasser"
	for b in buildings:
		if BuildingScript.is_outside_kind(b.kind) \
				and Vector2(b.position.x - p.x, b.position.z - p.z).length() < Config.outwork_gap:
			return "zu nah an %s" % b.display_name()
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 2.4)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "hier steht ein Baum oder Fels"
	return ""


## Darf hier ein neues Gebäude stehen? "" = ja, sonst der Grund. half = halbe Größe (Feld), sonst 2 × 2 Rasterfelder.
func place_blocker(p: Vector3, half := Vector2.ZERO, kind := "") -> String:
	if BuildingScript.is_outside_kind(kind) and paths_out and paths_out.road_in_rect(_rect_of(p)):
		return "hier liegt ein Weg (erst entfernen: Bauen → Wege)"   # 23. Chat: Wege vor der Mauer
	if kind == "outpost":
		return _outpost_blocker(p)
	if BuildingScript.is_outwork(kind):
		return _outwork_blocker(p, kind)
	var r := _rect_of(p)
	if half == Vector2.ZERO and BuildingScript.kind_cells(kind) != Vector2i.ZERO:
		half = Vector2(BuildingScript.kind_cells(kind)) * GRID / 2.0   # 29. Chat: große Kirche
	if half != Vector2.ZERO:
		r = [p.x - half.x, p.z - half.y, p.x + half.x, p.z + half.y]
	if r[0] < BUILD_MIN.x or r[2] > BUILD_MAX.x or r[3] > BUILD_MAX.y:
		return "außerhalb des Lagers"
	if r[1] < BUILD_MIN.y:
		return "zu nah an der Mauer"
	if kind != "" and not kind_unlocked(kind):
		return kind_needs_text(kind)
	if kind == "tower" and free_towers() >= Config.towers_free_max:
		return "es gibt schon einen zweiten Wachturm"
	if (kind == "mine" or kind == "quarry") and r[1] > Config.mine_max_z:
		return "%s muss direkt an die Mauer (in den Fels darunter)" % ("die Mine" if kind == "mine" else "der Steinbruch")
	for a in blocked_areas():
		if r[0] < a[2] - 0.01 and r[2] > a[0] + 0.01 and r[1] < a[3] - 0.01 and r[3] > a[1] + 0.01:
			return "hier ist kein Platz"
	if paths.road_in_rect(r):
		return "hier liegt ein Weg (erst entfernen: Bauen → Wege)"
	if kind == "farm" and farm_free_plots(p).is_empty():
		return "ringsum kein Platz für Felder"
	return ""


## 29. Chat: Farm – auf welchen der 8 Plätze ringsum (Seiten und Ecken) ist Platz für ein Feld (4 × 4 m)?
func farm_free_plots(p: Vector3) -> Array:
	var out := []
	var areas := blocked_areas()
	for s in BuildingScript.PLOT_DIRS.size():
		var g: Array = BuildingScript.plot_rect(p, s)
		if g[0] < BUILD_MIN.x - 0.01 or g[2] > BUILD_MAX.x + 0.01 or g[3] > BUILD_MAX.y + 0.01 or g[1] < BUILD_MIN.y - 0.01:
			continue
		var free := true
		for a in areas:
			if g[0] < a[2] - 0.01 and g[2] > a[0] + 0.01 and g[1] < a[3] - 0.01 and g[3] > a[1] + 0.01:
				free = false
				break
		if free and not paths.road_in_rect(g):
			out.append(s)
	return out


## Baustelle anlegen (Material bringen die Träger). ruin_id = Ruine reparieren statt neu bauen.
## plots: nur Farm, beim Laden (sonst sucht die Farm selbst die freien Seiten).
## pal: nur Palisade – [Anfang, Ende der Sechseck-Seite (Vector2), Stück, Stücke der Seite] (32. Chat).
func add_site(kind: String, pos: Vector3, ruin_id := "", plots = null, pal = null) -> Node3D:
	var b := Node3D.new()
	b.set_script(BuildingScript)
	b.kind = kind
	if pal is Array:
		b.pal_a = pal[0]
		b.pal_b = pal[1]
		b.pal_k = pal[2]
		b.pal_n = pal[3]
	if kind == "farm":
		b.plots = plots.duplicate() if plots is Array else farm_free_plots(pos)
	b.ruin_id = ruin_id
	if ruin_id != "":
		for r in WorldScript.RUINS:
			if r["id"] == ruin_id:
				pos = r["pos"]
				b.house_size = Vector3(r["size"].x, 2.0, r["size"].z)
	b.name = "%s_%d" % [kind, Time.get_ticks_usec() % 1000000]
	b.position = pos
	if kind == "palisade":
		_palisades[_pal_key(b)] = b
	add_child(b)
	buildings.append(b)
	if kind == "palisade":
		palisade_changed(b)
	if ruin_id != "":
		_ruin_sign(ruin_id, false)   # das Schild der Ruine stört neben dem der Baustelle
	return b


## Baustelle aufgeben: das schon gebrachte Material kommt zurück ins Lager.
func cancel_site(b: Node3D) -> void:
	if b.built or not buildings.has(b):
		return
	for g in b.input:
		add_good(g, b.input[g])
	_drop_building(b)
	if b.kind != "palisade":
		message.emit("Baustelle %s aufgegeben – das Material ist zurück im Lager." % b.display_name())


## Gebäude bzw. Baustelle ganz entfernen.
func _drop_building(b: Node3D) -> void:
	buildings.erase(b)
	if b.ruin_id != "":
		_ruin_sign(b.ruin_id, true)
	for r in residents:
		r.leave_site(b)
	if b.kind == "palisade":
		_palisades.erase(_pal_key(b))
		palisade_changed(b)
	b.queue_free()


# --- Palisade (30./31./32. Chat, Wunsch Max) -------------------------------------------------------------
# 32. Chat: Feuerstellen draußen stehen in einem festen Wabenraster (Sechsecke, Ecken auf dem Lichtkreis, eine Seite
# parallel zur Mauer). Palisaden gibt es nur als ganze Seite eines Sechsecks: je Seite pal_n gerade Stücke (~2 m), die
# zusammen gebaut, abgerissen und beschädigt werden. Stücke auf Wegen lässt die Seite aus – der Weg bleibt frei.
var _palisades := {}               # [Seitenmitte gerundet, Stück] -> Palisaden-Stück (Baustelle oder fertig)
var _pal_solid: Array = []         # Rechtecke der fertigen Stücke – da gehen Bewohner nie hindurch (auch nicht „festgehangen“)
const HEX_TOP := -16.0             # z der oberen Seite der Wabe vor dem Tor (die Waben liegen in Reihen dahinter)


## Mitte der Wabe, in der p liegt (Weltposition, y = 0).
static func hex_center(p: Vector3) -> Vector3:
	var R := Config.firepit_light_radius
	var z0 := HEX_TOP - R * sqrt(3.0) / 2.0
	var q := (2.0 / 3.0 * p.x) / R
	var r := (-p.x / 3.0 + sqrt(3.0) / 3.0 * (p.z - z0)) / R
	var s := -q - r
	var rq := roundf(q)
	var rr := roundf(r)
	var rs := roundf(s)
	if absf(rq - q) > absf(rr - r) and absf(rq - q) > absf(rs - s):
		rq = -rr - rs
	elif absf(rr - r) > absf(rs - s):
		rr = -rq - rs
	return Vector3(R * 1.5 * rq, 0, z0 + R * sqrt(3.0) * (rr + rq / 2.0))


## Die sechs Ecken der Wabe um c (x/z).
static func hex_corners(c: Vector3) -> Array:
	var out := []
	for i in 6:
		var a := TAU * i / 6.0
		out.append(Vector2(c.x, c.z) + Vector2(cos(a), sin(a)) * Config.firepit_light_radius)
	return out


## Darf in die Wabe mit der Mitte c eine Feuerstelle? "" = ja, sonst der Grund. Nur draußen vor der Mauer.
func pit_blocker(c: Vector3) -> String:
	if c.z > -12.5:
		return "zu nah an der Mauer"
	if c.x < OUTPOST_MIN.x or c.x > OUTPOST_MAX.x or c.z < OUTPOST_MIN.y:
		return "zu weit draußen"
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		if Vector2(pit.global_position.x - c.x, pit.global_position.z - c.z).length() < 1.0:
			return "hier steht schon eine Feuerstelle"
	for t in get_tree().get_nodes_in_group("torches"):
		if Vector2(t.global_position.x - c.x, t.global_position.z - c.z).length() < 4.0:
			return "zu nah an einem Fackelpfahl"
	return ""


static func _side_key(side: Array, k: int) -> Vector3i:
	var m: Vector2 = (side[0] + side[1]) / 2.0
	return Vector3i(roundi(m.x * 10.0), roundi(m.y * 10.0), k)


static func _pal_key(b: Node3D) -> Vector3i:
	return _side_key([b.pal_a, b.pal_b], b.pal_k)


## Auf welcher Sechseck-Seite einer Feuerstelle steht p (Weltposition)? [Anfang, Ende (x/z), Stücke, Mitte des Stücks
## je Stück (Welt)] – oder [], wenn p nicht nah an einer Seite liegt.
func pal_side_at(p: Vector3) -> Array:
	var best := []
	var best_d := 1.4                # so weit neben der Linie darf der Held stehen
	var q := Vector2(p.x, p.z)
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		var cs: Array = hex_corners(pit.global_position)
		for i in 6:
			var a: Vector2 = cs[i]
			var b: Vector2 = cs[(i + 1) % 6]
			var d := q.distance_to(Geometry2D.get_closest_point_to_segment(q, a, b))
			if d < best_d:
				best_d = d
				if a.x > b.x + 0.01 or (absf(a.x - b.x) <= 0.01 and a.y > b.y):
					var t := a
					a = b
					b = t
				var n := maxi(1, roundi(a.distance_to(b) / 2.0))
				var mids := []
				for k in n:
					var m := a.lerp(b, (k + 0.5) / n)
					mids.append(Vector3(m.x, 0, m.y))
				best = [a, b, n, mids]
	return best


## Alle Stücke (Baustellen und fertige), die auf dieser Seite stehen.
func palisade_side(side: Array) -> Array:
	var out := []
	if side.is_empty():
		return out
	for k in side[2]:
		var b = _palisades.get(_side_key(side, k))
		if b != null and is_instance_valid(b):
			out.append(b)
	return out


## Die anderen Stücke derselben Seite (für gemeinsame Leben).
func palisade_siblings(b: Node3D) -> Array:
	return palisade_side([b.pal_a, b.pal_b, b.pal_n])


## Welche Stücke einer Seite würden gebaut? [Stücke (k), Grund] – Grund "" = geht. Stücke auf Wegen bleiben frei.
func palisade_plan(side: Array) -> Array:
	var ks := []
	var road := false
	for k in side[2]:
		var why := palisade_blocker(side[3][k])
		if why == "hier liegt ein Weg":
			road = true
		elif why != "":
			return [[], why]
		else:
			ks.append(k)
	return [ks, "hier liegt ein Weg" if ks.is_empty() and road else ""]


## Palisaden-Bauplätze auf einer ganzen Seite anlegen (ks aus palisade_plan).
func add_palisade(side: Array, ks: Array) -> Array:
	var out := []
	for k in ks:
		out.append(add_site("palisade", side[3][k], "", null, [side[0], side[1], k, side[2]]))
	return out


## Ein Stück kam dazu, wurde fertig, zerbrach oder verschwand: Sperrflächen und Wegsuche neu.
func palisade_changed(_b: Node3D) -> void:
	_update_solid()
	if paths:
		paths.refresh(0.0)
	if paths_out:
		paths_out.refresh(0.0)


## Palisade abreißen: Baustelle gibt das Material zurück, ein fertiges Stück 1 Holz.
func remove_palisade(b: Node3D) -> void:
	if b.built:
		add_good("holz", 1)
		_drop_building(b)
	else:
		cancel_site(b)


## Steht bei p (im Umkreis r) eine Palisade oder ihre Baustelle? Dann wachsen dort weder Bäume noch Felsen nach.
func palisade_near(p: Vector3, r := 0.0) -> bool:
	var lp := p - global_position
	for b in _palisades.values():
		if is_instance_valid(b):
			var a: Array = b.pal_rect()
			if lp.x > a[0] - r and lp.x < a[2] + r and lp.z > a[1] - r and lp.z < a[3] + r:
				return true
	return false


## Was muss auf dem Bauplatz (Mitte p) erst weg, bevor die Palisade steht (31. Chat, Wunsch Max)? Ein Baum bzw.
## Stumpf (Index im Wald) oder ein Fels – null = nichts.
func palisade_obstacle(p: Vector3):
	var forest := get_tree().get_first_node_in_group("forest")
	if forest:
		var t: int = forest.wood_in_square(p, GRID / 2.0 + 0.35)
		if t >= 0:
			return t
	for r in get_tree().get_nodes_in_group("rocks"):
		var reach: float = GRID / 2.0 + r.radius * 0.9
		if r.is_available() and absf(r.global_position.x - p.x) < reach and absf(r.global_position.z - p.z) < reach:
			return r
	return null


## Darf hier ein Palisaden-Stück (Mitte p, Weltposition) stehen? "" = ja, sonst der Grund.
## Nur draußen (nicht an der Mauer, nicht auf Wegen, vor dem Tor, in Gebäuden); Bäume und Felsen roden die Bauleute.
func palisade_blocker(p: Vector3) -> String:
	var lp := p - global_position
	var r := [lp.x - 1.0, lp.z - 1.0, lp.x + 1.0, lp.z + 1.0]
	if lp.z > BUILD_MIN.y - 3.0:
		return "zu nah an der Mauer"
	if r[0] < OUTPOST_MIN.x or r[2] > OUTPOST_MAX.x or r[1] < OUTPOST_MIN.y:
		return "zu weit draußen"
	if Vector2(lp.x, lp.z).distance_to(Vector2(0, -15)) < 3.2:
		return "vor dem Tor muss der Weg frei bleiben"
	for b in buildings:
		if BuildingScript.is_outside_kind(b.kind):
			var a: Array = b.rect()
			if r[0] < a[2] - 0.01 and r[2] > a[0] + 0.01 and r[1] < a[3] - 0.01 and r[3] > a[1] + 0.01:
				return "hier ist kein Platz"
	if paths_out.road_in_rect([lp.x - 0.7, lp.z - 0.7, lp.x + 0.7, lp.z + 0.7]):   # 32. Chat: Lücke ≈ Wegbreite
		return "hier liegt ein Weg"
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.6, 2.0, 1.6)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	for hit in get_world_3d().direct_space_state.intersect_shape(q, 8):
		var c: Node = hit["collider"]
		if not c.is_in_group("palisades") and not c.get_parent().is_in_group("forest") \
				and not c.get_parent().is_in_group("rocks"):
			return "hier ist kein Platz"
	return ""


## Die Ruine verschwindet (sie ist repariert).
func remove_ruin(ruin_id: String) -> void:
	for n in get_tree().get_nodes_in_group("ruins"):
		if n.get_meta("ruin_id", "") == ruin_id:
			n.queue_free()


func _ruin_sign(ruin_id: String, on: bool) -> void:
	for n in get_tree().get_nodes_in_group("ruins"):
		if n.get_meta("ruin_id", "") == ruin_id:
			for c in n.get_children():
				if c is Label3D:
					c.visible = on


## Wird gerade an dieser Ruine gebaut (oder ist sie schon repariert)?
func ruin_taken(ruin_id: String) -> bool:
	for b in buildings:
		if b.ruin_id == ruin_id:
			return true
	return false


func sites() -> Array:
	return buildings.filter(func(b): return not b.built)


## Wie viele Hände brauchen die Baustellen gerade im Lager? (Bauleute + ein Träger, wenn Material fehlt)
func site_hands_needed() -> int:
	var n := 0
	var carry := false
	for b in buildings:
		if b.built:
			continue
		if b.has_site_work():
			n += maxi(builders_per_site() - b.builders.size(), 0)
		if not b.materials_complete() and _site_can_get(b):
			carry = true
	n += 1 if carry else 0
	var gather := maxf(focus_eff("holz"), focus_eff("nahrung"))
	if below_minimum("holz") or below_minimum("nahrung") or below_minimum("stein"):
		return mini(n, 1)               # Mindestwert unterschritten: sammeln geht vor, einer bleibt für die Baustellen
	if focus_eff("bau") >= 0.5 and focus_eff("bau") >= gather and sites().size() > 0:
		return 999                      # alle freien bleiben im Lager, solange eine Baustelle offen ist
	if gather >= 0.5:
		return mini(n, 1)               # sammeln geht vor, einer bleibt für die Baustellen
	return n


## Liegt im Lager etwas, das die Baustelle noch braucht?
func _site_can_get(b: Node3D) -> bool:
	for g in b.build_cost():
		if b.site_missing(g) >= 1.0 and (spendable("wood") >= 1 if g == "holz" else amount(g) >= 1.0):
			return true
	return false


## Bauleute: Freie Bewohner im Lager gehen zu Baustellen, deren Material vollständig ist.
func _builder_step() -> void:
	for b in buildings:
		if b.built or not b.has_site_work():
			continue
		b.builders = b.builders.filter(func(w): return is_instance_valid(w) and w.building_site() == b)
		while b.builders.size() < builders_per_site():
			var best: Node3D = null
			var best_d := INF
			for r in residents:
				if not _site_hand(r) or r.building_site() != null or r.is_carrying():
					continue
				var d: float = r.global_position.distance_squared_to(b.global_position)
				if d < best_d:
					best_d = d
					best = r
			if best == null:
				return
			best.start_build(b)
			b.builders.append(best)
			b.update_label()


## Ein Bewohner hat an der Baustelle gearbeitet (Sekunden). Fertig -> Gebäude steht.
func site_work(b: Node3D, amount: float) -> void:
	wear_tools(amount / maxf(b.site_seconds(), 1.0) * 4.0)   # ein Bau nutzt so viel ab wie 4 Einheiten Arbeit
	if not b.add_work(amount):
		return
	for r in residents:
		r.leave_site(b)
	if b.kind == "gatework":
		_finish_gatework(b)
		return
	if b.kind == "wallwork":
		_finish_wallwork(b)
		return
	b.improve()
	if b.kind == "cemetery":
		_update_graves()   # die Gräber ziehen auf den Friedhof
	b.wanted = b.capacity()
	if b.ruin_id != "":
		remove_ruin(b.ruin_id)
	# den Helden nicht im neuen Haus einsperren
	var player := get_tree().get_first_node_in_group("player")
	if player and b.kind != "garden":   # über den Garten kann man laufen
		var r: Array = b.rect()
		var pp: Vector3 = player.global_position
		if pp.x > r[0] and pp.x < r[2] and pp.z > r[1] and pp.z < r[3]:
			player.global_position = b.work_spot()
	if b.is_stall():
		house_animals()
	_assign_jobs()
	Sfx.play_at("gate", b.global_position, 0.0, 0.0)
	message.emit(("%s repariert" if b.ruin_id != "" else "%s fertig gebaut") % b.display_name())


# --- Tor ausbauen (Etappe 10) ------------------------------------------------------------

const GATEWORK_POS := Vector3(5.0, 0, -9.4)   # Baustelle der Torverstärkung (innen, rechts neben dem Tor)
## Material je neuer Torstufe
const GATE_COSTS := {2: {"holz": 8, "stein": 6}, 3: {"bretter": 10, "eisen": 4}, 4: {"eisen": 8, "stein": 10, "bretter": 6}}


func gate_node() -> Node3D:
	return get_tree().get_first_node_in_group("gate")


func gate_level() -> int:
	var g := gate_node()
	return g.level if g else 1


## Welches Gebäude braucht Torstufe l? (fünfzehnter Chat, statt Ausbaustufe 2/5/6)
const GATE_NEEDS := {2: "sawmill", 3: "smelter", 4: "quarry"}


func gatework_site() -> Node3D:
	for b in buildings:
		if b.kind == "gatework":
			return b
	return null


## Warum kann das Tor gerade nicht verstärkt werden? "" = es geht.
func gate_upgrade_blocker() -> String:
	var l := gate_level()
	if l >= 4:
		return "Das Tor ist schon ein Eisentor"
	if gatework_site() != null:
		return "Die Torverstärkung ist schon in Arbeit"
	var need: String = GATE_NEEDS[l + 1]
	if not _has_built(need):
		return "%s braucht: %s" % [gate_node().level_name(l + 1), BuildingScript.NAMES[need]]
	return ""


## Baustelle für die nächste Torstufe anlegen – das Material tragen die Träger hin, die Bauleute verstärken das Tor.
func start_gate_upgrade() -> void:
	if gate_upgrade_blocker() != "":
		return
	add_site("gatework", GATEWORK_POS)
	message.emit("Torverstärkung: %s – Material: %s" % [gate_node().level_name(gate_level() + 1),
			BuildingScript.cost_text(GATE_COSTS[gate_level() + 1])])


func _finish_gatework(b: Node3D) -> void:
	buildings.erase(b)
	b.queue_free()
	var g := gate_node()
	if g:
		g.set_level(g.level + 1)
		Sfx.play_at("gate", g.global_position, 2.0, 0.0)
		message.emit("Das Tor ist jetzt ein %s (%d Leben)." % [g.level_name(), int(g.max_hp())])


# --- Wehrgang (22. Chat, Wunsch Max: „ganze Mauer auf einmal“) ------------------------------
## Ein Ausbau wie das Tor: danach ist die ganze Mauer begehbar, Schützen verteilen sich selbst auf die Posten.

const WallStairScript := preload("res://scripts/fortress/wall_stair.gd")
const WALLWORK_POS := Vector3(-7.4, 0, -9.4)   # Baustelle (innen, links neben dem Übungsplatz)
const WALLWORK_COST := {"bretter": 20, "stein": 16, "holz": 10}
const WALLWORK_NEEDS := "sawmill"
## Treppen hinauf: Fuß bei x, steigt in Richtung side an
const WALL_STAIRS := [[-9.0, -1.0], [9.0, 1.0], [-27.0, -1.0], [27.0, 1.0]]
## Posten oben (x); die Reihenfolge verteilt die Schützen von der Mitte nach außen, abwechselnd links/rechts
const WALL_POST_X := [8.0, -8.0, 14.0, -14.0, 20.0, -20.0, 26.0, -26.0, 32.0, -32.0, 38.0, -38.0, 44.0, -44.0]

var wallwalk := false
var _wall_stairs: Array = []
var _wall_visual: Node3D


func wallwork_site() -> Node3D:
	for b in buildings:
		if b.kind == "wallwork":
			return b
	return null


## Warum kann der Wehrgang gerade nicht gebaut werden? "" = es geht.
func wall_upgrade_blocker() -> String:
	if wallwalk:
		return "Der Wehrgang steht schon"
	if wallwork_site() != null:
		return "Der Wehrgang ist schon in Arbeit"
	if not _has_built(WALLWORK_NEEDS):
		return "Wehrgang braucht: %s" % BuildingScript.NAMES[WALLWORK_NEEDS]
	return ""


func start_wall_upgrade() -> void:
	if wall_upgrade_blocker() != "":
		return
	add_site("wallwork", WALLWORK_POS)
	message.emit("Wehrgang: Material %s – danach ist die ganze Mauer begehbar" % BuildingScript.cost_text(WALLWORK_COST))


func _finish_wallwork(b: Node3D) -> void:
	buildings.erase(b)
	b.queue_free()
	set_wallwalk(true)
	Sfx.play_at("gate", WALLWORK_POS, 2.0, 0.0)
	message.emit("Der Wehrgang ist fertig: Bei Belagerungen verteilen sich die Schützen über die ganze Mauer.")


## Wehrgang an/aus (auch beim Laden): Treppen und Bohlen oben auf der Mauer.
func set_wallwalk(on: bool) -> void:
	wallwalk = on
	for st in _wall_stairs:
		if is_instance_valid(st):
			st.queue_free()
	_wall_stairs.clear()
	if _wall_visual:
		_wall_visual.queue_free()
		_wall_visual = null
	if not on:
		return
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.42, 0.3, 0.2)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.3, 0.21, 0.14)
	_wall_visual = Node3D.new()
	_wall_visual.name = "Wehrgang"
	get_parent().add_child(_wall_visual)   # Weltkoordinaten (die Festung steht im Ursprung)
	var top := WallStairScript.WALL_TOP
	# Bohlen und Geländer zur Lagerseite, links und rechts vom Tor
	for sx in [-1.0, 1.0]:
		var x0 := 4.8
		var x1 := 47.0
		var cx: float = sx * (x0 + x1) / 2.0
		_wbox(Vector3(x1 - x0, 0.12, 1.6), Vector3(cx, top + 0.06, WallStairScript.WALK_Z), wood)
		_wbox(Vector3(x1 - x0, 0.1, 0.1), Vector3(cx, top + 0.95, -10.55), dark)
		var x := x0 + 1.0
		while x < x1:
			_wbox(Vector3(0.12, 0.95, 0.12), Vector3(sx * x, top + 0.48, -10.55), dark)
			x += 3.0
	# Treppen: schräge Bohlen an der Innenseite der Mauer
	for st_def in WALL_STAIRS:
		var st := Node3D.new()
		st.set_script(WallStairScript)
		st.side = st_def[1]
		get_parent().add_child(st)
		st.global_position = Vector3(st_def[0], 0, -9.9)
		_wall_stairs.append(st)
		var run: float = WallStairScript.RUN
		var n := 16
		for i in n:
			var k := (i + 0.5) / n
			_wbox(Vector3(run / n + 0.05, 0.25, 1.2),
					Vector3(st_def[0] + st_def[1] * run * k, top * k, -9.9), wood)
		_wbox(Vector3(0.25, top, 0.25), Vector3(st_def[0] + st_def[1] * run * 0.5, top * 0.25, -9.4), dark)


func _wbox(size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	_wall_visual.add_child(m)


## Posten oben auf dem Wehrgang: [Treppe, Platz] – nächste Treppe zum Posten.
func wall_posts() -> Array:
	var out := []
	if not wallwalk or _wall_stairs.is_empty():
		return out
	for i in mini(int(Config.wallwalk_posts), WALL_POST_X.size()):
		var x: float = WALL_POST_X[i]
		var best: Node3D = _wall_stairs[0]
		for st in _wall_stairs:
			if absf(st.top_position().x - x) < absf(best.top_position().x - x):
				best = st
		out.append([best, Vector3(x, WallStairScript.WALL_TOP, WallStairScript.WALK_Z)])
	return out


# --- Wachen (Etappe 10) ------------------------------------------------------------------

## Plätze für Wachen am Tor (mehr mit stärkerem Tor).
func guard_slots() -> int:
	return Config.guard_posts + 2 * (gate_level() - 1)


## So viele Wachen kann es geben: Plätze, aber nur so viele, wie Speere im Lager liegen.
func guard_count() -> int:
	return mini(guard_slots(), int(amount("speere")) + residents.filter(func(r): return r.patrol_spear).size())


## Patrouillen (elfter Chat): Wegpunkte draußen vor der Mauer – die Zonen, in denen gerade jemand arbeitet,
## sonst ein Bogen vor dem Tor.
func patrol_route() -> Array:
	var out := []
	var seen := {}
	# 22. Chat (Begleitschutz): zuerst zu Fischerhütte und Lehmstich, wenn dort gerade jemand arbeitet
	for b in buildings:
		if BuildingScript.is_outwork(b.kind) and b.built:
			for w in b.workers:
				if is_instance_valid(w) and w.is_on_watch():
					out.append(b.position + Vector3(-2.5, 0, 0))
					break
	for r in residents:
		if r.has_zone_job() and not r.zone_id.begins_with("b:") and not seen.has(r.zone_id):
			seen[r.zone_id] = true
			var c: Vector3 = Zones.center(get_tree(), r.zone_id)
			if c.z < -13.0:
				out.append(c)
	if out.is_empty():
		out = [Vector3(-9, 0, -20), Vector3(0, 0, -24), Vector3(9, 0, -20)]
	return out


## Die Schmiede schmiedet Speere statt Werkzeug, solange Wachen ohne Speer sind und genug Werkzeug da ist.
## Ausrüstung für den Held (Wunsch Max, achter Chat): bestellte Teile in der Reihenfolge der Bestellung.
## Jede Bestellung: {"slot": "kopf", "made": false}. Die Werkstatt fertigt das erste offene Teil, das sie kann;
## ist es fertig, wird es ins Lager getragen (Ware „Ausrüstung“) und der Held legt es an.
func gear_next(shop: String) -> String:
	var o := _gear_next_order(shop)
	return o["slot"] if not o.is_empty() else ""


## Werkstatt einer Bestellung: Runenwörter schmiedet immer der Schmied.
func _order_shop(o: Dictionary) -> String:
	return "smithy" if o.has("word") else GearData.DEFS[o["slot"]]["shop"]


func _gear_next_order(shop: String) -> Dictionary:
	for o in gear_orders:
		if not o["made"] and _order_shop(o) == shop:
			return o
	return {}


## Zutaten der nächsten Bestellung dieser Werkstatt (Teil oder Runenwort).
func gear_next_in(shop: String) -> Dictionary:
	var o := _gear_next_order(shop)
	if o.is_empty():
		return {}
	return RuneData.WORD_COST if o.has("word") else GearData.DEFS[o["slot"]]["in"]


## Eine Werkstatt hat ein Teil fertig.
func gear_crafted(shop: String) -> void:
	var o := _gear_next_order(shop)
	if not o.is_empty():
		o["made"] = true


## Runenwort beim Schmied bestellen (Wunsch Max, zehnter Chat). Die Runen werden gleich aus dem Beutel genommen.
func word_blocker(wid: String) -> String:
	var p := get_tree().get_first_node_in_group("player")
	var slot: String = RuneData.WORDS[wid]["slot"]
	if p == null:
		return "kein Held"
	if p.words.get(slot, "") == wid:
		return "eingeschmiedet"
	for o in gear_orders:
		if o.get("word", "") == wid:
			return "bestellt"
	if not p.gear.has(slot):
		return "erst %s anlegen" % GearData.DEFS[slot]["name"]
	if p.words.has(slot):
		return "%s trägt schon ein Runenwort" % GearData.DEFS[slot]["name"]
	for o in gear_orders:
		if o["slot"] == slot and o.has("word"):
			return "anderes Runenwort bestellt"
	if not p.can_make_word(wid):
		return "Runen fehlen"
	if not _has_built("smithy"):
		return "erst Werkstatt zur Schmiede ausbauen"
	return ""


func order_word(wid: String) -> bool:
	if word_blocker(wid) != "":
		return false
	var p := get_tree().get_first_node_in_group("player")
	if not p.reserve_word(wid):
		return false
	gear_orders.append({"slot": RuneData.WORDS[wid]["slot"], "made": false, "word": wid})
	message.emit("Beim Schmied bestellt: Runenwort „%s“ (%s + 2 Eisen + 1 Holzkohle)." % [RuneData.WORDS[wid]["name"],
			RuneData.word_runes_text(wid)])
	return true


func cancel_word(wid: String) -> void:
	for o in gear_orders:
		if o.get("word", "") == wid and not o["made"]:
			gear_orders.erase(o)
			var p := get_tree().get_first_node_in_group("player")
			if p:
				p.return_word_runes(wid)
			return


func gear_ordered(slot: String) -> bool:
	for o in gear_orders:
		if o["slot"] == slot and not o.has("word"):
			return true
	return false


## Warum kann dieses Teil gerade nicht bestellt werden? "" = es geht.
func gear_blocker(slot: String) -> String:
	var p := get_tree().get_first_node_in_group("player")
	if p == null:
		return "kein Held"
	if p.gear.has(slot):
		return "angelegt"
	if gear_ordered(slot):
		return "bestellt"
	var shop: String = GearData.DEFS[slot]["shop"]
	if not _has_built(shop):
		return "erst Werkstatt zur Schmiede ausbauen"
	return ""


func order_gear(slot: String) -> bool:
	if gear_blocker(slot) != "":
		return false
	gear_orders.append({"slot": slot, "made": false})
	message.emit("Bei der %s bestellt: %s (%s)." % [GearData.SHOP_NAMES[GearData.DEFS[slot]["shop"]],
			GearData.DEFS[slot]["name"], GearData.cost_text(slot)])
	return true


## Bestellung zurücknehmen (nur solange das Teil noch nicht gefertigt ist).
func cancel_gear(slot: String) -> void:
	for o in gear_orders:
		if o["slot"] == slot and not o["made"] and not o.has("word"):
			gear_orders.erase(o)
			return


# --- Ausrüstung für Patrouillen und Wachen (Wunsch Max, 15. Chat) ------------------------------------
## Nächstes bestelltes Teil dieser Werkstatt ("" = keins).
func watch_next(shop: String) -> String:
	for g in GearData.WATCH:
		if GearData.WATCH[g]["shop"] == shop and int(watch_orders.get(g, 0)) > 0:
			return g
	return ""


func watch_crafted(g: String) -> void:
	watch_orders[g] = maxi(int(watch_orders.get(g, 0)) - 1, 0)


## Bestellung ändern (+1 / −1). Gibt false zurück, wenn es nicht geht.
func order_watch(g: String, delta: int) -> bool:
	var n := int(watch_orders.get(g, 0)) + delta
	if n < 0 or n > 20:
		return false
	if delta > 0 and not _has_built(GearData.WATCH[g]["shop"]):
		return false
	watch_orders[g] = n
	return true


## So viele Teile dieser Art tragen Bewohner gerade.
func watch_worn(g: String) -> int:
	return residents.filter(func(r): return r.wgear.has(g)).size()


func add_gear_drop(pos: Vector3, g: String) -> Node3D:
	var d := Node3D.new()
	d.set_script(GearDropScript)
	d.output[g] = 1.0
	add_child(d)
	d.global_position = Vector3(pos.x, 0.0, pos.z)
	return d


func spears_wanted() -> int:
	if guard_slots() <= 0 or amount("werkzeug") < Config.smithy_spears_from_tools:
		return 0
	return maxi(guard_slots() - int(amount("speere")), 0)


func guard_posts_pos() -> Array:
	var g := gate_node()
	var out := []
	if g == null:
		return out
	var n := guard_count()
	for i in n:
		var row := i / 6
		var col := i % 6
		out.append(g.global_position + Vector3(-2.5 + col * 1.0, 0, 1.4 + row * 0.9))
	return out


## Bewohner, die gerade am Tor Wache stehen.
func guards() -> Array:
	return residents.filter(func(r): return r.state == 8 and r.on_post and r.is_guard())


## Bewohner verteilen. Grundsatz: Max teilt über das Menü ein – niemand wird automatisch
## aus einem Gebäude oder einer Zone abgezogen. Es passiert nur zweierlei:
##  1. Wer über die gewünschte Zahl hinaus eingeteilt ist (Max hat "−" gedrückt), wird frei.
##  2. Freie Bewohner füllen offene Plätze (gewünschte Zahl > besetzt): zuerst Gebäude
##     (Pilzkeller, Trümmerhof, Werkstatt, Wachturm), dann Zonen.
func _assign_jobs() -> void:
	# 1a. Zonen: überzählige werden frei
	var seen := {}
	for r in residents:
		var k: String = r.zone_key()
		if k == "":
			continue
		seen[k] = seen.get(k, 0) + 1
		if seen[k] > zone_jobs.get(k, 0):
			r.set_zone_job("", "")
	# 1b. Gebäude: Tote und Überzählige raus; ruhende Gebäude lassen ihre Arbeiter frei
	for b in buildings:
		if b.resting and not b.workers.is_empty():
			b.last_workers = b.workers.duplicate()   # sie bringen die liegen gebliebene Ware weg (16. Chat)
		var list: Array[Node3D] = []
		for w in b.workers:
			if residents.has(w) and not b.resting and (not w.has_zone_job() or w.zone_id.begins_with("b:")) \
					and list.size() < b.wanted_workers():
				list.append(w)
		b.set_workers(list)
	# 2. freie Bewohner auf offene Plätze (wer gerade in der Festung ist, zuerst)
	var free: Array[Node3D] = []
	for r in residents:
		if r.is_free() and not _in_building(r):
			free.append(r)
	free.sort_custom(func(a, b): return (a.state == 0 and not a.auto_job) and not (b.state == 0 and not b.auto_job))
	for kind in ["kitchen", "bakery", "farm", "cattle", "henhouse", "pigsty", "garden", "woodcutter",
			"gatherer", "smithy", "smelter", "mine", "charcoal", "sawmill", "brewery",
			"sheepfold", "quarry", "tannery",
			"orchard", "fishpond", "herbgarden", "mushroom", "scrapyard", "workshop", "carts", "guardhouse", "infirmary", "outpost", "tower",
			"cemetery", "fisherhut", "orepit"]:
		for b in buildings:
			if b.kind != kind:
				continue
			if b.resting:
				continue
			var list: Array[Node3D] = b.workers.duplicate()
			while list.size() < b.wanted_workers() and not free.is_empty():
				var w: Node3D = free.pop_front()
				w.set_zone_job("", "")   # selbstständiger Helfer kommt zurück
				list.append(w)
			b.set_workers(list)
	var keys := zone_jobs.keys()
	keys.sort()
	for k in keys:
		var have := 0
		for r in residents:
			if r.zone_key() == k:
				have += 1
		while have < zone_jobs[k] and not free.is_empty():
			var r: Node3D = free.pop_front()
			var parts: PackedStringArray = k.split(":")
			r.set_zone_job(parts[0], parts[1])
			have += 1
	for r in residents:
		var j: Node3D = null
		for b in buildings:
			if b.workers.has(r):
				j = b
		r.assign(j)
	_hand_out_bows()


func _in_building(r: Node3D) -> bool:
	for b in buildings:
		if b.workers.has(r):
			return true
	return false


## Bewohner ohne jede Arbeit.
func free_count() -> int:
	var n := 0
	for r in residents:
		if r.is_free():
			n += 1
	return n


## Freie Bewohner, die gerade selbstständig helfen – {Art: Anzahl}.
func helpers() -> Dictionary:
	var out := {}
	for r in residents:
		if r.auto_job:
			out[r.zone_kind] = out.get(r.zone_kind, 0) + 1
	return out


## Wie dringend braucht das Lager gerade Holz, Nahrung, Stein? (0 = gar nicht, >1 = dringend)
func needs() -> Dictionary:
	var w := 2.0 if wood_seconds_left() < 180.0 else 1.0 - wood / wood_cap()
	var days := food_days()
	var f := 2.0 if days < 2.0 else clampf(1.0 - days / 20.0, 0.0, 1.0)   # Etappe 5: nach Tagen, nicht nach Lagergrenze
	var st := 0.6 * (1.0 - stone / stone_cap())
	# Fokus-Matrix: je weiter außen, desto mehr freie Helfer holen das (bis das Lager voll ist); die anderen treten zurück
	var eh := focus_eff("holz")
	var en := focus_eff("nahrung")
	if wood < wood_cap() - 1:
		w += 2.5 * eh
	if food < food_cap() - 1:
		f += 2.5 * en
	if wood_seconds_left() >= 180.0:
		w *= 1.0 - 0.8 * en
	if days >= 2.0:
		f *= 1.0 - 0.8 * eh
	st *= 1.0 - 0.8 * maxf(eh, en)
	# Mindestwerte (Wunsch Max): darunter wird das zuerst geholt
	if below_minimum("holz") and wood < wood_cap() - 1:
		w = maxf(w, 3.0)
	if below_minimum("nahrung") and food < food_cap() - 1:
		f = maxf(f, 3.0)
	if below_minimum("stein") and stone < stone_cap() - 1:
		st = maxf(st, 3.0)
	return {"wood": w, "food": f, "stone": st}


## Gibt es in dieser Zone gerade etwas von dieser Art zu holen (und ist sie hell)?
## who = der fragende Bewohner: Stellen, die ein anderer schon reserviert hat, zählen nicht (zehnter Chat –
## sonst liefen alle „hilft bei: Nahrung“ zu einer belegten Stelle und wieder zurück).
func zone_has(id: String, kind: String, who: Node3D = null) -> bool:
	if id == "" or not Zones.is_lit(get_tree(), id):
		return false
	match kind:
		"wood":
			return Zones.nearest_tree(get_tree(), id) >= 0
		"food":
			for r in get_tree().get_nodes_in_group("resources"):
				if r.is_available() and not claimed_by_other(r, who) and Zones.node_in_zone(get_tree(), id, r):
					return true
		"stone":
			for r in get_tree().get_nodes_in_group("rocks"):
				if r.is_available() and not claimed_by_other(r, who) and Zones.node_in_zone(get_tree(), id, r):
					return true
	return false


## Hat ein anderer Bewohner (nicht who) diese Fundstelle reserviert und ist auf dem Weg/dabei?
static func claimed_by_other(node: Node3D, who: Node3D) -> bool:
	var c = node.get_meta("claim") if node.has_meta("claim") else null
	if c == null or not is_instance_valid(c) or c == who or not c.is_alive():
		return false
	return c._node == node or (typeof(c._own_target) == TYPE_OBJECT and c._own_target == node)


## Eine helle Zone, in der es gerade etwas von dieser Art zu holen gibt ("" = keine).
func _zone_with(kind: String) -> String:
	for z in ZoneDefs.all_zones():
		if zone_has(z["id"], kind):
			return z["id"]
	return ""


## Ausweich-Arbeit für einen Bewohner, dessen Zone leer ist: das Dringendste, was das Lager braucht –
## zuerst in seiner eigenen Zone, sonst in der nächsten hellen Zone. [] = nichts Sinnvolles zu tun.
func fallback_for(r: Node3D) -> Array:
	var need := needs()
	var kinds := ["wood", "food", "stone"]
	kinds.sort_custom(func(a, b): return need[a] > need[b])
	var zones: Array = []
	for z in ZoneDefs.all_zones():
		zones.append(z["id"])
	zones.sort_custom(func(a, b): return Zones.center(get_tree(), a).distance_to(r.global_position) \
			< Zones.center(get_tree(), b).distance_to(r.global_position))
	for k in kinds:
		if need[k] <= Config.smart_min_need:
			continue
		for z in zones:
			if zone_has(z, k, r):
				return [z, k]
	return []


## Freie Bewohner verteilen sich selbst auf das, was das Lager am dringendsten braucht.
## Wer schon unterwegs ist, wird nicht unterbrochen, solange seine Arbeit noch gebraucht wird.
func _auto_jobs() -> void:
	if Zones.recalled(get_tree()):
		return
	var need := needs()
	var zone_for := {}
	for k in need:
		zone_for[k] = _zone_with(k)
	var free := residents.filter(func(r): return r.is_free() and r.state != 4 and r.hp >= r.max_hp() * 0.6)
	# Baustellen brauchen Leute im Lager (Träger und Bauleute): so viele bleiben daheim bzw. kommen zurück
	var keep_home := site_hands_needed()
	if keep_home > 0:
		free.sort_custom(func(a, b): return not a.auto_job and b.auto_job)   # wer daheim ist, zuerst
		while keep_home > 0 and not free.is_empty():
			var r: Node3D = free.pop_front()
			if r.auto_job:
				r.set_zone_job("", "")
			keep_home -= 1
	# wer schon hilft, zuerst (damit er bleiben kann)
	free.sort_custom(func(a, b): return a.auto_job and not b.auto_job)
	for r in free:
		var keep: bool = r.auto_job and need.get(r.zone_kind, 0.0) > Config.smart_min_need \
				and zone_has(r.zone_id, r.zone_kind)   # nur bleiben, wenn es in SEINER Zone noch etwas gibt
		if keep:
			need[r.zone_kind] -= Config.smart_need_per_helper
			continue
		var best := ""
		var best_v := Config.smart_min_need
		for k in need:
			if need[k] > best_v and zone_for[k] != "":
				best_v = need[k]
				best = k
		if best == "":
			if r.auto_job:
				r.set_zone_job("", "")   # nichts zu tun: zurück ans Feuer
			continue
		r.set_zone_job(zone_for[best], best, true)
		need[best] -= Config.smart_need_per_helper


## Gebäude-Arbeiter ändern (aus dem Einteilen-Menü). "+" geht nur mit einem freien Bewohner.
func change_building_workers(b: Node3D, delta: int) -> bool:
	var n: int = (b.wanted_workers() if b.resting else b.workers.size()) + delta   # vom tatsächlich besetzten Stand aus
	if n < 0 or n > b.capacity() or (delta > 0 and free_count() <= 0):
		return false
	b.wanted = n
	_assign_jobs()
	return true



# --- Stimmung (v0.3) -------------------------------------------------------------

## Zielwert der Stimmung: satt, Feuer sicher, Prediger, Wahn des Hüters …
func mood_target() -> float:
	var t := 55.0
	if food <= 0.0:
		t -= 35.0
	elif food >= residents.size() * 2:
		t += 10.0
	if wood_seconds_left() < 180.0:
		t -= 15.0
	else:
		t += 5.0
	if ration_t > 0.0:
		t -= 10.0
	t += 8.0 * trait_count("prediger")
	# Etappe 9: Kirche, gute Kleidung, abwechslungsreiches Essen
	t += church_mood()   # Abwechslung beim Essen zählt jetzt je Bewohner (personal_mood)
	if feast_t > 0.0:
		t += Config.feast_mood   # Stufe 8: Dorffest
	for g in clothed:
		if clothed[g]:
			t += Config.clothes_mood / 2.0
	var player := get_tree().get_first_node_in_group("player")
	if player:
		t -= [0.0, 0.0, 12.0, 25.0][player.madness.stage()]   # die Bewohner fürchten den Wahn des Hüters
	return clampf(t, 5.0, 95.0)


func _mood_step(dt: float) -> void:
	var target := mood_target()
	for r in residents:
		var own := target - (30.0 if r.grief > 0.0 else 0.0) + personal_mood(r)
		r.mood = move_toward(r.mood, own, Config.mood_rate * dt)
		r.grief = maxf(r.grief - dt * grief_rate(), 0.0)   # Kirche und Friedhof: Trost
		r.pride = maxf(r.pride - Config.pride_decay * dt, 0.0)   # 24. Chat: Stolz klingt ab
		r.pride_cd -= dt
	# Verzweifelte verlassen vielleicht die Festung (einmal pro Minute würfeln)
	_desert_acc += dt
	while _desert_acc >= 60.0:
		_desert_acc -= 60.0
		for r in residents.duplicate():
			if r.mood < Config.desert_mood and r.state == 0 and _rng.randf() < Config.desert_chance:
				remove_resident(r, "%s hat die Festung verlassen – die Verzweiflung war zu groß." % r.res_name)
				mood_shock(-5.0)
				break


# --- Unterwegs (Ereignis „Suche nach Verwandten“) -----------------------------------

## Bewohner zieht los. Er kommt nach dt Sekunden zurück – vielleicht mit Begleitung, vielleicht nie.
func send_away(r: Node3D, seconds: float) -> void:
	var id: Dictionary = r.identity()
	away.append([id, seconds])
	remove_resident(r, "%s ist in die Dunkelheit aufgebrochen." % r.res_name, false, true)


func _away_step(dt: float) -> void:
	for a in away.duplicate():
		a[1] -= dt
		if a[1] > 0.0:
			continue
		away.erase(a)
		var id: Dictionary = a[0]
		var roll := _rng.randf()
		if roll < 0.2:
			graves.append([id["name"], "%s kehrte nie zurück." % id["name"]])
			_update_graves()
			message.emit("%s ist nicht zurückgekehrt …" % id["name"])
			mood_shock(-8.0)
			continue
		var r := _add_resident(Vector3(0, 0, -9.5), id)
		r.mood = minf(r.mood + 10.0, 100.0)
		if roll < 0.65:
			var kin := _add_resident(Vector3(0.8, 0, -9.5))
			bond(r, kin, "Geschwister")
			message.emit("%s ist zurück – und bringt %s mit!" % [r.res_name, kin.res_name])
			mood_shock(6.0)
		else:
			message.emit("%s ist allein zurückgekehrt." % r.res_name)
		_assign_jobs()


# --- Gräber -----------------------------------------------------------------------

## Grabsteine an der Westmauer (innen), mit Namen.
func _update_graves() -> void:
	var cem := _cemetery()
	var cap := 18 if cem == null else maxi(18, Config.cemetery_graves * cem.level)
	while _grave_nodes.size() < graves.size() and _grave_nodes.size() < cap:
		var i := _grave_nodes.size()
		var g := Node3D.new()
		add_child(g)
		g.position = Vector3(-10.6 + (i % 2) * 0.9, 0, -9.0 + (i / 2) * 1.3)
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.5, 0.7, 0.18)
		m.mesh = bm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = Color(0.4, 0.38, 0.4)
		m.material_override = mat
		m.position.y = 0.35
		m.rotation.y = PI / 2.0
		g.add_child(m)
		var l := Label3D.new()
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		l.fixed_size = true
		l.pixel_size = 0.0007
		l.font_size = 24
		l.outline_size = 6
		l.modulate = Color(0.8, 0.8, 0.85, 0.75)
		l.position.y = 1.0
		g.add_child(l)
		_grave_nodes.append(g)
	for i in _grave_nodes.size():
		_grave_nodes[i].position = _grave_pos(i, cem)
	for i in _grave_nodes.size():
		var idx := graves.size() - _grave_nodes.size() + i   # die jüngsten Gräber zeigen
		(_grave_nodes[i].get_child(1) as Label3D).text = "† " + str(graves[idx][0])


## Friedhof (elfter Chat): der erste fertige – oder null.
func _cemetery() -> Node3D:
	for b in buildings:
		if b.kind == "cemetery" and b.built:
			return b
	return null


## Platz des i-ten Grabsteins: auf dem Friedhof (4 nebeneinander) – ohne Friedhof an der Westmauer.
func _grave_pos(i: int, cem: Node3D) -> Vector3:
	if cem != null and i < Config.cemetery_graves * cem.level:
		var rows: int = 3 * cem.level
		var p: Vector3 = cem.global_position - global_position
		return p + Vector3(-1.2 + (i % 4) * 0.8, 0, -0.9 + (i / 4) * (2.6 / maxf(rows, 1)))
	return Vector3(-10.6 + (i % 2) * 0.9, 0, -9.0 + (i / 2) * 1.3)


## Wo liegt dieser Tote? Für den Grabbesuch – Vector3.INF, wenn es kein Grab (mehr zu sehen) gibt.
func grave_of(dead: String) -> Vector3:
	for i in _grave_nodes.size():
		var idx := graves.size() - _grave_nodes.size() + i
		if idx >= 0 and graves[idx][0] == dead:
			return _grave_nodes[i].global_position + Vector3(0, 0, 0.6)
	return Vector3.INF


## Trauer vergeht schneller: Kirche (doppelt), Friedhof (+50 %), Totengräber pflegt die Gräber (+50 %, 21. Chat).
func grief_rate() -> float:
	var cem := _cemetery()
	var dig: float = Config.gravedigger_grief if cem != null and not cem.workers.is_empty() else 0.0
	return 1.0 + (1.0 if church_mood() > 0.0 else 0.0) + (Config.cemetery_grief if cem != null else 0.0) + dig


## Trauerfeier (21. Chat): der Totengräber hat einen Verstorbenen bestattet – alle Trauernden fassen sich etwas.
func bury_next(_cem: Node3D) -> void:
	if burials.is_empty():
		return
	var dead: String = burials.pop_front()
	for r in residents:
		if r.grief > 0.0:
			r.grief = maxf(r.grief - Config.burial_grief, 0.0)
		r.mood = minf(r.mood + Config.burial_mood, 100.0)
	message.emit("%s wurde bestattet – die Trauerfeier tröstet alle ein wenig." % dead)


func update_graves() -> void:
	_update_graves()



# --- Werkzeuge -------------------------------------------------------------------

const TOOL_NAMES := {"wood": "Axt", "stone": "Spitzhacke", "food": "Sammelkorb"}
const TOOL_VERBS := {"wood": "Holz hacken", "stone": "Stein klopfen", "food": "Nahrung sammeln"}


## Faktor auf die Abbau-Zeit (1 = ohne Werkzeug, kleiner = schneller).
func tool_factor(kind: String) -> float:
	return 1.0 / (1.0 + Config.tool_speed_per_level * tools.get(kind, 0))


func _workshop_level() -> int:
	return _level_of("workshop")


## Kann das Werkzeug verbessert werden? "" = ja, sonst der Grund.
func tool_blocker(kind: String) -> String:
	var lvl: int = tools.get(kind, 0)
	if lvl >= 3:
		return "höchste Stufe"
	if _workshop_level() <= lvl:
		return "braucht Werkstatt Stufe %d" % (lvl + 1)
	if spendable("wood") < Config.tool_cost_wood[lvl] or stone < Config.tool_cost_stone[lvl]:
		return "zu wenig Holz/Stein – %d Holz bleiben fürs Feuer" % Config.vital_reserve
	return ""


func upgrade_tool(kind: String) -> bool:
	if tool_blocker(kind) != "":
		return false
	var lvl: int = tools[kind]
	wood -= Config.tool_cost_wood[lvl]
	stone -= Config.tool_cost_stone[lvl]
	tools[kind] = lvl + 1
	Sfx.play("gate", 0.0, 0.0)
	message.emit("%s Stufe %d: %s geht schneller" % [TOOL_NAMES[kind], lvl + 1, TOOL_VERBS[kind]])
	return true



# --- Karren & Lagerplätze (v0.3) ---------------------------------------------------

## Fährt mindestens ein Karren? Dann legen die Sammler ihre Ladung an der Fackel ab.
func has_carts() -> bool:
	for b in buildings:
		if b.kind == "carts" and b.built and not b.workers.is_empty():
			return true
	return false


func depot_of(zone_id: String) -> Node3D:
	for d in get_tree().get_nodes_in_group("depots"):
		if d.zone_id == zone_id:
			return d
	return null


## Lagerplatz für einen Karrenfahrer: hell, genug Vorrat, nicht schon von einem anderen angefahren – der vollste.
func pick_depot(driver: Node3D) -> Node3D:
	var best: Node3D = null
	for d in get_tree().get_nodes_in_group("depots"):
		if _useful(d) < Config.cart_min_load or not d.is_safe():
			continue
		if d.claimed_by != null and is_instance_valid(d.claimed_by) and d.claimed_by != driver:
			continue
		if best == null or _useful(d) > _useful(best):
			best = d
	return best


## Platz im Lager der Festung je Art.
func room() -> Dictionary:
	return {"wood": maxi(wood_cap() - int(wood), 0), "food": maxi(food_cap() - int(food), 0),
			"stone": maxi(stone_cap() - int(stone), 0)}


## Wie viel vom Lagerplatz passt gerade in die Festung? (Volles Holzlager -> Holz lohnt die Fahrt nicht.)
func _useful(d: Node3D) -> int:
	var r := room()
	var n := 0
	for k in r:
		n += mini(d.stock[k], r[k])
	return n


## Was soll der Karren zuerst aufladen? Das, was das Lager am dringendsten braucht.
func cart_order() -> Array:
	var n := needs()
	var order := ["wood", "food", "stone"]
	order.sort_custom(func(a, b): return n[a] > n[b])
	return order



# --- Belagerung: Bewohner auf den Wachturm ---------------------------------------------

## Plätze oben auf dem Wachturm: Stufe 1: 4, Stufe 2: 6, Stufe 3: 8. Ohne Turm schießt niemand.
func tower_posts() -> Array:
	var out := []
	for b in buildings:
		if b.kind == "tower" and b.built:
			var top: Vector3 = b.top_position()
			var offs := [Vector3(-0.8, 0, -0.8), Vector3(0.8, 0, -0.8), Vector3(-0.8, 0, 0.8), Vector3(0.8, 0, 0.8),
					Vector3(0, 0, -0.9), Vector3(0, 0, 0.9), Vector3(-0.9, 0, 0), Vector3(0.9, 0, 0)]
			for i in mini(2 + 2 * b.level, offs.size()):
				out.append([b, top + offs[i]])
	return out + wall_posts()   # 22. Chat: danach die Posten auf dem Wehrgang


## Wer gerade in der Festung ist (und nicht schwer verletzt), steigt auf einen freien Platz.
func update_defense() -> void:
	# Wachen zuerst ans Tor (mit Speeren aus dem Lager)
	var gposts := guard_posts_pos()
	var gtaken := 0
	for r in residents:
		if r.state == 8 and r.is_guard():
			gtaken += 1
	var spare := int(amount("speere"))   # Speere im Lager; Patrouillen bringen ihren eigenen mit (elfter Chat)
	var order := residents.duplicate()
	order.sort_custom(func(a, b): return a.patrol_spear and not b.patrol_spear)
	for r in order:
		if gtaken >= gposts.size():
			break
		if r.state in [0, 9] and r.hp >= r.max_hp() * 0.4 and not r.is_child():
			if not r.patrol_spear:
				if spare <= 0:
					continue
				spare -= 1
			if r.state == 9:
				r._end_life()
			r.defend(gate_node(), gposts[gtaken])
			r.wgear_take()   # 15. Chat: Wachen nehmen, was an Ausrüstung übrig ist
			gtaken += 1
	var posts := tower_posts()
	var taken := 0
	for r in residents:
		if r.state == 8 and not r.is_guard():
			taken += 1
	for r in residents:
		if taken >= posts.size():
			return
		if r.state in [0, 9] and r.hp >= r.max_hp() * 0.4 and not r.is_child():
			if r.state == 9:
				r._end_life()
			var p: Array = posts[taken]
			r.defend(p[0], p[1])
			taken += 1


func end_defense() -> void:
	for r in residents:
		r.stop_defend()


## Bewohner, die oben auf dem Turm stehen.
func defenders() -> Array:
	return residents.filter(func(r): return r.state == 8 and r.on_post and not r.is_guard())


# --- Eigenes Leben (v0.4): Tagesablauf, Bedürfnisse, Häuser, Paare, Kinder -------------

## "work" (Arbeitszeit), "free" (Freizeit) oder "night" (Nachtruhe)
func phase() -> String:
	var k := day_time / Config.day_length
	if k < Config.work_share:
		return "work"
	if k < Config.work_share + Config.free_share:
		return "free"
	return "night"


## Sekunden bis zum Ende der aktuellen Phase (für die Uhr im HUD).
func phase_left() -> float:
	var k := day_time / Config.day_length
	var end := 1.0
	if k < Config.work_share:
		end = Config.work_share
	elif k < Config.work_share + Config.free_share:
		end = Config.work_share + Config.free_share
	return end * Config.day_length - day_time


## Nacht-Anteil (v0.5): 0 = heller Tag, 1 = tiefe Nacht. Weich übergeblendet –
## Morgendämmerung zu Beginn der Arbeitszeit, Abenddämmerung über die ganze Freizeit, Nachtruhe = volle Nacht.
func night() -> float:
	var k := fposmod(day_time + _tick, Config.day_length) / Config.day_length
	if k < Config.dawn_share:
		return 1.0 - smoothstep(0.0, Config.dawn_share, k)
	if k < Config.work_share:
		return 0.0
	if k < Config.work_share + Config.free_share:
		return smoothstep(Config.work_share, Config.work_share + Config.free_share, k)
	return 1.0


func phase_name() -> String:
	return {"work": "Arbeitszeit", "free": "Freizeit", "night": "Nachtruhe"}[phase()]


var _night_hold := 0.0             # 23. Chat: so lange hält die Nacht schon an, weil noch belagert wird


func _clock_step(dt: float) -> void:
	# 23. Chat (Max: „Belagerung geht manchmal bis in den Arbeitstag“): Die Nacht endet erst, wenn die Belagerung
	# vorbei ist – höchstens Config.siege_night_hold s, dann ziehen sich die Übrigen im Morgengrauen zurück.
	var sg := get_tree().get_first_node_in_group("siege")
	if sg and sg.get("active") and day_time + dt >= Config.day_length - 0.5 and phase() == "night":
		_night_hold += dt
		if _night_hold < Config.siege_night_hold or sg.get("is_final"):
			return   # die letzte Nacht endet erst, wenn der letzte Sturm vorbei ist
		sg.dawn_retreat()
	_night_hold = 0.0
	day_time += dt
	while day_time >= Config.day_length:
		day_time -= Config.day_length
		day += 1
	var p := phase()
	_troops_step(p)
	if p != _last_phase:
		_last_phase = p
		match p:
			"work":
				message.emit("Tag %d – es wird hell, an die Arbeit" % day)
				Sfx.play("rooster", 0.0, 0.05)   # 25. Chat
			"free": message.emit("Feierabend – es dämmert")
			"night":
				message.emit("Nachtruhe – die Dunkelheit wird stärker")
				_night_births()
				_night_breeding()


## Hunger und Müdigkeit. Ohne jede Sättigung verliert man Leben – und verhungert.
func _needs_step(dt: float) -> void:
	var drain := Config.meal_satiety / Config.food_seconds_per_person
	var tired := 100.0 / maxf(Config.energy_awake_seconds, 1.0)
	for r in residents.duplicate():
		r.age += dt
		r.satiety = maxf(r.satiety - drain * r.appetite() * dt, 0.0)
		if r.is_working():   # Wunsch Max: Energie sinkt nur, wenn er etwas tut
			r.energy = maxf(r.energy - tired * dt, 0.0)
		if r.satiety <= 0.0:
			r.hp -= Config.starve_damage * dt
			if r.hp <= 0.0:
				kill_resident("%s ist verhungert.", r)


## Etappe 9: Frisches verdirbt langsam (Fleisch, Milch, Fisch),
## Kleidung und Schuhe nutzen sich ab (Stoff, Leder). Reicht es, sind alle gut gekleidet (Stimmung).
var _spoiled := 0.0
func _goods_step(dt: float) -> void:
	var f := dt / maxf(Config.day_length, 1.0)
	var spoil: float = Config.spoil_per_day
	for g in Goods.SPOILS:
		var have := amount(g)
		if have > 0.0:
			var lost := have * spoil * f
			stock[g] = have - lost
			_spoiled += lost
	for g in ["stoff", "leder"]:
		var per: float = Config.cloth_per_resident if g == "stoff" else Config.leather_per_resident
		var need := residents.size() * per * f
		if amount(g) >= need and need > 0.0:
			stock[g] = amount(g) - need
			clothed[g] = true
		else:
			clothed[g] = false


	_feast_step(dt)
	# Ausrüstung: liegt ein fertiges Teil im Lager, legt der Held es an
	if amount("ruestung") >= 1.0:
		var pl := get_tree().get_first_node_in_group("player")
		for o in gear_orders:
			if o["made"] and pl:
				add_good("ruestung", -1.0)
				gear_orders.erase(o)
				if o.has("word"):
					pl.apply_word(o["slot"], o["word"])
				else:
					pl.equip_gear(o["slot"])
				break


# --- Dorffest (Stufe 8) -----------------------------------------------------------

## Warum kann gerade kein Fest angesetzt werden? "" = es geht.
func feast_blocker() -> String:
	if not _has_built("festground"):
		return "Erst einen Festplatz bauen (Stufe 8)."
	if feast_planned:
		return "Das Fest ist angesetzt – gefeiert wird in der nächsten Freizeit."
	if feast_cool > 0.0:
		return "Das letzte Fest ist erst kurz her (wieder in %.1f Tagen)." % (feast_cool / Config.day_length)
	if food_total() - amount("bier") < Config.feast_food:
		return "Zu wenig Essen: %d Nahrung nötig (ohne Bier)." % Config.feast_food
	if amount("bier") < Config.feast_beer:
		return "Zu wenig Bier: %d nötig." % Config.feast_beer
	return ""


func plan_feast() -> bool:
	if feast_blocker() != "":
		return false
	feast_planned = true
	message.emit("Dorffest angesetzt – in der nächsten Freizeit wird am Festplatz gefeiert!")
	return true


func feast_active() -> bool:
	return feast_t > 0.0 and phase() == "free" and _has_built("festground")


func festground_pos() -> Vector3:
	for b in buildings:
		if b.kind == "festground" and b.built:
			return b.position
	return Vector3.ZERO


func _feast_step(dt: float) -> void:
	feast_cool = maxf(feast_cool - dt, 0.0)
	feast_t = maxf(feast_t - dt, 0.0)
	if not feast_planned or phase() != "free":
		return
	feast_planned = false
	var siege := get_tree().get_first_node_in_group("siege")
	if (siege and siege.get("active")) or food_total() - amount("bier") < Config.feast_food \
			or amount("bier") < Config.feast_beer or not _has_built("festground"):
		message.emit("Das Dorffest fällt aus – es fehlt an Essen oder Bier (oder es ist Belagerung).")
		return
	add_good("bier", -float(Config.feast_beer))
	# aufgetischt wird von allem etwas (Vielfalt!), nicht nur das, was zuerst verdirbt
	var need := float(Config.feast_food)
	var sorts := []
	for id in Goods.EAT_ORDER:
		if id != "bier" and amount(id) >= 1.0:
			sorts.append(id)
	while need > 0.01 and not sorts.is_empty():
		var each := need / sorts.size()
		for id in sorts.duplicate():
			var take := minf(each, amount(id))
			add_good(id, -take)
			need -= take
			if amount(id) < 0.01:
				sorts.erase(id)
	feasts_held += 1
	feast_t = Config.feast_days * Config.day_length
	feast_cool = Config.feast_cooldown_days * Config.day_length
	mood_shock(Config.feast_mood * 0.5)   # sofort spürbar, der Rest kommt über mood_target()
	Sfx.play_at("gate", festground_pos(), 0.0, 0.0)
	message.emit("Dorffest! Alle feiern am Festplatz – Stimmung +%d für %s Tage." % [int(Config.feast_mood),
			str(Config.feast_days)])


## Was isst ein Bewohner als Nächstes? (Wunsch Max, neunter Chat) Eine Sorte, die er zuletzt nicht gegessen hat –
## bei Gleichstand zuerst, was verdirbt, sonst in der alten Ess-Reihenfolge. Bier nicht (das gibt es zum Essen dazu).
func pick_meal(recent: Array) -> String:
	var best := ""
	var best_score := INF
	for i in Goods.EAT_ORDER.size():
		var id: String = Goods.EAT_ORDER[i]
		if id == "bier" or amount(id) < 0.05:
			continue
		var score: float = recent.count(id) * 100.0 + (0.0 if Goods.SPOILS.has(id) else 50.0) + i
		if score < best_score:
			best_score = score
			best = id
	return best


## Durchschnittliche Abwechslung der Erwachsenen (verschiedene Sorten in den letzten Mahlzeiten).
func diet_average() -> float:
	var n := 0
	var sum := 0
	for r in residents:
		if not r.is_child():
			n += 1
			sum += r.diet_sorts()
	return float(sum) / n if n > 0 else 0.0


## Stimmung durch die Kirche (höchste Stufe zählt).
func church_mood() -> float:
	var l := 0
	for b in buildings:
		if b.kind == "church" and b.built:
			l = maxi(l, b.level)
	return 0.0 if l == 0 else Config.church_mood + 2.0 * (l - 1)


## Persönliche Stimmung: Haus, Partner, Kinder heben sie – Hunger und Müdigkeit drücken sie.
func personal_mood(r: Node3D) -> float:
	var m := 0.0
	m += r.pride   # 24. Chat: Stolz (besser geworden, etwas geschafft)
	if r.satiety < 25.0:
		m -= 15.0
	if r.energy < 25.0:
		m -= 8.0
	if r.sleep_q >= 0.0:
		m += (minf(r.sleep_q, 1.0) - 0.8) * Config.sleep_mood   # Schlafqualität (elfter Chat): gut +4, am Feuer −6
	if r.is_child():
		return m + 5.0
	if r.house:
		m += 6.0
	elif bed_kind(r) == "timber":
		m += Config.timber_mood   # Fachwerkhaus: warm, trocken, sicher
	elif bed_kind(r) == "cottage":
		m += Config.cottage_mood  # 29. Chat: Hütte
	elif day > 1:
		m -= 4.0
	if r.bond_kind == "Paar":
		m += 5.0
	if children_of(r) > 0:
		m += 4.0
	return m


func children_of(r: Node3D) -> int:
	if r.house == null:
		return 0
	var n := 0
	for c in r.house.residents:
		if is_instance_valid(c) and c.is_child():
			n += 1
	return n


## Bauplatz für diesen Bewohner (sein reservierter, sonst ein freier – der wird reserviert).
func hut_for(r: Node3D) -> Node3D:
	if r.house != null:
		return null                  # wohnt schon (z. B. in ein leeres Haus gezogen, 17. Chat)
	for h in huts:
		if h.claimed_by == r and not h.built:
			return h
	for h in huts:
		if h.is_free():
			h.claimed_by = r
			return h
	return null


## Leere Häuser (Wunsch Max, 17. Chat): Sind alle Erwachsenen eines Hauses gestorben (oder fortgegangen), zieht ein
## Bewohner ohne Haus ein – Paare zuerst, sein Partner zieht mit. Leben dort nur noch Kinder, kümmert er sich um sie.
## Holz, das er schon für ein eigenes Haus gehackt hatte, bringt er ins Lager.
func _fill_empty_huts() -> void:
	for h in huts:
		if not h.built or h.adults() > 0:
			continue
		var homeless := residents.filter(func(x): return x.house == null and not x.is_child() and x.is_alive())
		if homeless.is_empty():
			return
		var pick: Node3D = homeless[0]
		for x in homeless:
			if x.bond_kind == "Paar":
				var p0: Node3D = find_resident(x.bond_name)
				if p0 and p0.house == null:
					pick = x
					break
		var kids: int = h.residents.size()
		_move_into(pick, h)
		var p: Node3D = find_resident(pick.bond_name) if pick.bond_kind == "Paar" else null
		if p and p.house == null and not p.is_child():
			_move_into(p, h)
			message.emit("%s und %s ziehen in ein leeres Haus%s." % [pick.res_name, p.res_name, " und kümmern sich um die Kinder" if kids > 0 else ""])
		else:
			message.emit("%s zieht in ein leeres Haus%s." % [pick.res_name, " und kümmert sich um die Kinder" if kids > 0 else ""])
		Sfx.play_at("gate", h.global_position, -4.0, 0.0)
	# Wohnt dort nur noch ein Erwachsener (Wunsch Max, 17. Chat), zieht einer ohne Haus dazu – sein Partner zuerst,
	# sonst jemand ohne Partner (Paare ohne Haus warten auf ein ganzes leeres Haus).
	for h in huts:
		if not h.built or h.adults() != 1:
			continue
		var host: Node3D = null
		for x in h.residents:
			if is_instance_valid(x) and not x.is_child():
				host = x
		if host == null:
			continue
		var pick: Node3D = null
		if host.bond_kind == "Paar":
			var p1: Node3D = find_resident(host.bond_name)
			if p1 and p1.house == null and not p1.is_child():
				pick = p1
		if pick == null:
			for x in residents:
				if x.house != null or x.is_child() or not x.is_alive():
					continue
				var xp: Node3D = find_resident(x.bond_name) if x.bond_kind == "Paar" else null
				if xp != null:
					continue             # hat einen Partner – lieber zusammen in ein leeres Haus
				pick = x
				break
		if pick == null:
			continue
		_move_into(pick, h)
		message.emit("%s zieht zu %s ins Haus." % [pick.res_name, host.res_name])
		Sfx.play_at("gate", h.global_position, -4.0, 0.0)


func _move_into(r: Node3D, h: Node3D) -> void:
	for o in huts:
		if o.claimed_by == r and not o.built:
			o.claimed_by = null        # sein angefangener Bauplatz wird wieder frei
	if r.house_wood > 0:
		add_good("holz", r.house_wood)
		r.house_wood = 0
	r.house = h
	h.move_in(r)


## Haus fertig: der Bewohner (und sein Partner, falls der noch keins hat) zieht ein.
func give_house(r: Node3D, hut: Node3D) -> void:
	hut.build_for(r)
	r.accomplish(Config.pride_free)   # 24. Chat: das eigene Haus steht
	r.house = hut
	Sfx.play_at("gate", hut.global_position, 0.0, 0.0)
	message.emit("%s hat sich ein Haus gebaut." % r.res_name)
	var p: Node3D = find_resident(r.bond_name) if r.bond_kind == "Paar" else null
	if p and p.house == null:
		p.house = hut
		hut.move_in(p)


## Nächste helle Zone, in der es gerade etwas von dieser Art gibt ("" = keine).
func nearest_zone_with(kind: String, from: Vector3) -> String:
	var best := ""
	var best_d := INF
	for z in ZoneDefs.all_zones():
		if zone_has(z["id"], kind):
			var d := Zones.center(get_tree(), z["id"]).distance_to(from)
			if d < best_d:
				best_d = d
				best = z["id"]
	return best


func training_spot() -> Vector3:
	return TRAINING_POS


## Gemeinsame Zeit am Feuer: zwei Erwachsene ohne Partner (und keine Geschwister) kommen sich näher.
var _court := {}                   # "A|B" -> Sekunden
func courtship_tick(r: Node3D, dt: float) -> void:
	if r.is_child() or r.bond_kind == "Paar" or r.mood < 40.0:
		return
	for o in residents:
		if o == r or o.state != 9 or o._act != "social" or o.is_child() or o.bond_kind == "Paar":
			continue
		if o.bond_name == r.res_name or o.mood < 40.0:
			continue
		if o.global_position.distance_to(r.global_position) > 4.0:
			continue
		var names := [r.res_name, o.res_name]
		names.sort()
		var key := "|".join(names)
		_court[key] = _court.get(key, 0.0) + dt * 0.5   # beide melden sich – also je die halbe Zeit
		if _court[key] >= Config.courtship_needed:
			_court.erase(key)
			bond(r, o, "Paar")
			message.emit("%s und %s sind jetzt ein Paar." % [r.res_name, o.res_name])
			r.mood = minf(r.mood + 15.0, 100.0)
			o.mood = minf(o.mood + 15.0, 100.0)
			# zusammenziehen: wer ein Haus hat, nimmt den anderen auf
			var h: Node3D = r.house if r.house else o.house
			if h:
				for x in [r, o]:
					if x.house and x.house != h:
						x.house.move_out(x)
					x.house = h
					h.move_in(x)
		return


## Nachts: Paare mit eigenem Haus bekommen manchmal ein Kind (wenn genug zu essen da ist).
func _night_births() -> void:
	var done := {}
	for r in residents.duplicate():
		if r.bond_kind != "Paar" or r.house == null or r.is_child() or done.has(r):
			continue
		var p := find_resident(r.bond_name)
		if p == null or p.house != r.house:
			continue
		done[p] = true
		done[r] = true
		if residents.size() >= Config.residents_max or food < residents.size() * 1.5:
			continue
		if (r.mood + p.mood) / 2.0 < 55.0 or _rng.randf() > Config.child_chance:
			continue
		var traits := []
		for t in [r.traits, p.traits]:
			if not t.is_empty():
				traits.append(t[_rng.randi() % t.size()])
		var id := new_identity()
		id["traits"] = traits.slice(0, 1) if (_rng.randf() < 0.6 and not traits.is_empty()) else ResidentData.roll_traits(_rng)
		id["age"] = 0.0
		id["satiety"] = 90.0
		var c := _add_resident(r.house.bed_pos(), id)
		c.house = r.house
		r.house.move_in(c)
		Sfx.play_at("levelup", r.house.global_position, -6.0, 0.0)
		message.emit("%s und %s haben ein Kind bekommen: %s" % [r.res_name, p.res_name, c.res_name])
		mood_shock(4.0)


## Übungsplatz: zwei Holzpfähle mit Querbalken.
func _make_training_post() -> void:
	var post := Node3D.new()
	add_child(post)
	post.position = TRAINING_POS
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.45, 0.33, 0.2)
	for x in [-0.6, 0.6]:
		var m := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.18, 1.6, 0.18)
		m.mesh = bm
		m.material_override = mat
		m.position = Vector3(x, 0.8, 0)
		post.add_child(m)
	var bar := MeshInstance3D.new()
	var bb := BoxMesh.new()
	bb.size = Vector3(1.5, 0.15, 0.15)
	bar.mesh = bb
	bar.material_override = mat
	bar.position = Vector3(0, 1.3, 0)
	post.add_child(bar)
	var l := Label3D.new()
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.fixed_size = true
	l.pixel_size = 0.0007
	l.font_size = 24
	l.outline_size = 6
	l.modulate = Color(1, 0.85, 0.65, 0.7)
	l.text = "Übungsplatz"
	l.position.y = 2.1
	post.add_child(l)



# --- Essen: Gasthaus oder Lager (v0.4) ---------------------------------------------------

func tavern_level() -> int:
	for b in buildings:
		if b.is_inn():
			return b.inn_level()
	return _level_of("tavern")


## Wo isst man? Im Gasthaus, sonst am Lager (Vorratslager, ohne das am Feuer). {"pos", "tavern": Stufe}
func eat_place() -> Dictionary:
	for b in buildings:
		if (b.kind == "tavern" and b.built) or b.is_inn():
			return {"pos": b.work_spot() + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)),
					"tavern": b.inn_level() if b.is_inn() else b.level}
	for b in buildings:
		if b.kind == "storehouse" and b.built:
			return {"pos": b.work_spot() + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)), "tavern": 0}
	var a := _rng.randf() * TAU
	return {"pos": Vector3(cos(a), 0, sin(a)) * 2.6, "tavern": 0}


## Haus-Reihe (29. Chat): Schlafplatz für einen Bewohner ohne eigenes Haus – oder Vector3.INF, wenn keiner frei ist.
## Die besten Häuser werden zuerst belegt: Fachwerkhaus, dann Hütte, dann Unterstand.
func shelter_bed(r: Node3D) -> Vector3:
	var hit := _bed_of(r)
	if hit.is_empty():
		return Vector3.INF
	var b: Node3D = hit[0]
	var idx: int = hit[1]
	if b.kind == "shelter":
		return b.global_position + Vector3(-1.2 + (idx % 4) * 0.8, 0, -0.5 + 1.0 * (idx / 4 % 2))
	# im Haus: nebeneinander an der Rückwand (das Haus ist fest, nur Bewohner, die hier schlafen, dürfen hinein)
	return b.global_position + Vector3(-1.2 + (idx % 4) * 0.8, 0, -0.6 + 0.9 * (idx / 4 % 2))


## [Haus, Platz-Nummer] des Bewohners ohne eigenes Haus, [] = kein Platz frei.
func _bed_of(r: Node3D) -> Array:
	if r.house != null:
		return []
	var idx := residents.filter(func(x): return x.house == null).find(r)
	if idx < 0:
		return []
	for want in ["timber", "cottage", "shelter"]:
		for b in buildings:
			if b.kind != want or not b.built:
				continue
			var beds: int = BuildingScript.house_beds(want)
			if idx < beds:
				return [b, idx]
			idx -= beds
	return []


## In welchem Haus der Reihe schläft dieser Bewohner? "timber", "cottage", "shelter" oder "".
func bed_kind(r: Node3D) -> String:
	var hit := _bed_of(r)
	return hit[0].kind if not hit.is_empty() else ""


## Wohnt dieser Bewohner (ohne eigenes Haus) im Fachwerkhaus? (Stimmung, Etappe 8)
func in_timber_house(r: Node3D) -> bool:
	return bed_kind(r) == "timber"


# --- Trupps und Ausbaustufe (Etappe 5 der Mauer) ----------------------------------------
## Die Karawane kommt in drei Trupps (Whiteboard von Max). Trupp 1 (Vorhut) ist am Start schon da:
## Config.residents_start Leute und start_stock(). Trupp 2 und 3 kommen am Morgen ihres Tages durchs Tor.
## Tiere (Hühner, Kuh, Schweine) kommen erst mit den Ställen und Feldern (Etappen 6–7).
## Etappe 7: Die Tiere kommen mit (Whiteboard): Hauptzug 2 Ochsen (am Karren) und 6 Hühner, Nachzügler Kuh, 2 Schweine.
const TROOPS := [
	{"name": "Vorhut"},
	{"name": "Hauptzug", "day": "troop2_day", "people": 5, "children": 0,
		"goods": {"getreide": 50, "holz": 25, "werkzeug": 5, "speere": 4, "boegen": 2,
			"pfeile": 120, "heilkraeuter": 10},
		"animals": {"ochse": 2, "huhn": 6}},
	{"name": "Nachzügler", "day": "troop3_day", "people": 4, "children": 1,
		"goods": {"getreide": 25, "werkzeug": 2, "speere": 2},
		"animals": {"kuh": 1, "schwein": 2}},
]

## Wohnplätze (fünfzehnter Chat, ersetzen die Höchstzahl je Ausbaustufe): am Lagerfeuer, im eigenen Haus (ein Paar,
## Kinder kommen dazu), im Unterstand und im Fachwerkhaus. Überlebende kommen nur, wenn ein Platz frei ist;
## die Trupps kommen trotzdem. Dazu eine Sicherheitsgrenze für die Leistung am Handy (Config.residents_max).
func places() -> int:
	var n := Config.fire_places
	for h in huts:
		if h.built:
			n += Config.hut_places
	for b in buildings:
		if not b.built:
			continue
		n += BuildingScript.house_beds(b.kind)   # 29. Chat: Unterstand 4, Hütte 5, Fachwerkhaus 6
	return n


func adults() -> int:
	return residents.filter(func(x): return not x.is_child()).size()


## Anzeige oben „Bw 12/16“: Kinder brauchen keinen eigenen Platz, deshalb zählen sie auf beiden Seiten mit.
func residents_cap() -> int:
	return mini(places() + residents.size() - adults(), Config.residents_max)


## Ist noch Platz für einen Erwachsenen (Überlebender, Fremder)?
func has_room() -> bool:
	return adults() < places() and residents.size() < Config.residents_max


## 23. Chat: Tempo-Faktor durch Wege an dieser Stelle (Dorf und draußen).
func road_speed_at(p: Vector3) -> float:
	return paths.speed_at(p) * (paths_out.speed_at(p) if paths_out else 1.0)


## Das Wege-Raster, zu dem diese Stelle gehört (nördlich der Mauer: draußen).
func paths_for(p: Vector3) -> Node3D:
	return paths_out if p.z - global_position.z < BUILD_MIN.y - 1.0 else paths


func has_built(kind: String) -> bool:
	return _has_built(kind)


## Arbeitsplatz des ersten fertigen Gebäudes dieser Art (z. B. Kirche für den Kirchgang) – sonst das Feuer.
func kind_spot(kind: String) -> Vector3:
	for b in buildings:
		if b.kind == kind and b.built:
			return b.work_spot()
	return Vector3(2.6, 0, 0)


## Was fehlt noch, damit diese Art baubar wird? Liste von Texten wie „Zimmerei“ oder „Rinderstall oder Schweinestall“.
func kind_needs(kind: String) -> Array:
	var out := []
	for group in UNLOCKS.get(kind, []):
		var ok := false
		for k in group:
			if _has_built(k):
				ok = true
				break
		if not ok:
			out.append(" oder ".join(group.map(func(k): return BuildingScript.NAMES.get(k, k))))
	return out


func kind_unlocked(kind: String) -> bool:
	return unlocked.has(kind) or kind_needs(kind).is_empty()


## „braucht: Zimmerei, Steinbruch“ ("" = baubar)
func kind_needs_text(kind: String) -> String:
	if kind_unlocked(kind):
		return ""
	return "braucht: " + ", ".join(kind_needs(kind))


func _has_built(kind: String) -> bool:
	for b in buildings:
		if b.kind == kind and b.built:
			return true
		if kind == "smithy" and b.built and b.has_method("has_forge") and b.has_forge():
			return true   # 23. Chat: die Schmiede ist jetzt die Werkstatt ab Stufe 2
	return false


## Wird diese Ware schon angezeigt? Grundwaren immer, alles andere, sobald es sie einmal gab.
func good_known(id: String) -> bool:
	return int(Goods.DEFS[id]["stage"]) <= 1 or seen_goods.has(id) or amount(id) >= 1.0


## Neu baubare Gebäude merken und melden (alle paar Sekunden). Beim ersten Mal (Spielstart, Laden) still.
func _unlock_step() -> void:
	var fresh := []
	for kind in BUILD_KINDS:
		if unlocked.has(kind):
			continue
		var has_one := buildings.any(func(b): return b.kind == kind)   # alte Spielstände: was schon steht, bleibt frei
		if has_one or kind_needs(kind).is_empty():
			unlocked[kind] = true
			if not UNLOCKS.get(kind, []).is_empty():
				fresh.append(BuildingScript.NAMES.get(kind, kind))
	for id in Goods.DEFS:
		if not seen_goods.has(id) and amount(id) >= 1.0:
			seen_goods[id] = true
	if not _unlock_init:
		_unlock_init = true
		return
	if not fresh.is_empty():
		Sfx.play_at("gate", Vector3.ZERO, 0.0, 0.0)
		message.emit("Neu baubar: %s" % ", ".join(fresh))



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
	if day >= next_troop_day():
		_troop_arrives(troops_arrived)


func _troop_arrives(i: int) -> void:
	var t: Dictionary = TROOPS[i]
	troops_arrived = i + 1
	var names := []
	for k in int(t["people"]):
		var id := new_identity()
		if k < int(t["children"]):
			id["age"] = 0.0   # ein Kind
		var r := _add_resident(Vector3(-1.5 + k * 1.0, 0, -9.0 + (k % 2) * 0.6), id)
		names.append(r.res_name)
	var parts := []
	for g in t["goods"]:
		add_good(g, float(t["goods"][g]))
		parts.append("%d %s" % [t["goods"][g], Goods.name_of(g)])
	_assign_jobs()
	Sfx.play_at("gate", Vector3(0, 0, -9.5), 0.0, 0.0)
	message.emit("Trupp %d (%s) ist angekommen: %s" % [i + 1, t["name"], ", ".join(names)])
	message.emit("Mitgebracht: " + ", ".join(parts))
	var an: Dictionary = t.get("animals", {})
	if not an.is_empty():
		var ap := []
		for sp in an:
			herd[sp] = herd.get(sp, 0) + int(an[sp])
			ap.append("%d %s" % [an[sp], animal_name(sp, an[sp])])
		house_animals()
		message.emit("Tiere: %s – ohne Stall grasen sie im Hain (Bauen → Stufe 3: Ställe)." % ", ".join(ap))
	if troops_arrived >= TROOPS.size():
		message.emit("Die Karawane ist vollständig.")



# --- Vieh (Etappe 7 der Mauer) -------------------------------------------------------------
## Alle Tiere stehen in herd. Ställe nehmen so viele auf, wie Platz ist (house_animals), der Rest grast im Hain:
## ohne Stall geben sie nichts und vermehren sich nicht. Im Stall (28. Chat): kein Futter nötig; überzählige Tiere
## schlachtet der Stall selbst (Fleisch, Häute). Schlachten im Lager-Menü geht weiterhin.

const ANIMAL_NAMES := {"ochse": ["Ochse", "Ochsen"], "kuh": ["Kuh", "Kühe"], "schwein": ["Schwein", "Schweine"],
		"huhn": ["Huhn", "Hühner"], "schaf": ["Schaf", "Schafe"]}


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
	if not sheep_came and _has_built("sheepfold"):
		# Etappe 9: Kein Trupp hat Schafe – ein Hirte hört vom Lager und bringt seine Herde
		sheep_came = true
		herd["schaf"] = herd.get("schaf", 0) + Config.sheep_arrive
		message.emit("Ein Hirte hat vom Schafstall gehört und bringt %d Schafe durchs Tor." % Config.sheep_arrive)
	var left := herd.duplicate()
	for b in buildings:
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
	for b in buildings:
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
	for b in buildings:
		if b.built and room.has(b.kind):
			room[b.kind] += b.stall_room()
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
	if herd.get(sp, 0) <= 0:
		return false
	herd[sp] -= 1
	var meat := meat_of(sp)
	add_good("fleisch", meat)
	add_good("haeute", hides_of(sp))
	house_animals()
	message.emit("%s geschlachtet: +%d Fleisch (noch %d %s)" % [animal_name(sp), meat, herd[sp], animal_name(sp, herd[sp])])
	return true


## Nachts: satte Tiere im Stall bekommen manchmal Nachwuchs (wenn Platz ist).
func _night_breeding() -> void:
	var born := []
	for b in buildings:
		if not b.is_stall() or not b.built or not b.fed:
			continue
		var free: int = b.stall_room() - b.animal_count()
		if free <= 0:
			continue
		var a: Dictionary = b.animals
		match b.kind:
			"cattle":
				if a.get("kuh", 0) >= 1 and a.get("ochse", 0) >= 1 and _rng.randf() < Config.breed_cattle_chance:
					var sp := "kuh" if _rng.randf() < 0.5 else "ochse"
					herd[sp] = herd.get(sp, 0) + 1
					born.append("ein Kalb (%s)" % animal_name(sp))
			"pigsty":
				if a.get("schwein", 0) >= 2 and _rng.randf() < Config.breed_pig_chance:
					herd["schwein"] = herd.get("schwein", 0) + 1
					born.append("ein Ferkel")
			"henhouse":
				if a.get("huhn", 0) >= 2 and _rng.randf() < Config.breed_hen_chance:
					herd["huhn"] = herd.get("huhn", 0) + 1
					born.append("ein Küken")
			"sheepfold":
				if a.get("schaf", 0) >= 2 and _rng.randf() < Config.breed_sheep_chance:
					herd["schaf"] = herd.get("schaf", 0) + 1
					born.append("ein Lamm")
	if not born.is_empty():
		house_animals()
		message.emit("Nachwuchs im Stall: " + ", ".join(born))
