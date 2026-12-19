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
const TraderScript := preload("res://scripts/fortress/trader.gd")
const RelicsScript := preload("res://scripts/fortress/relics.gd")
const ArrowScript := preload("res://scripts/arrow.gd")
const ArrowPileScript := preload("res://scripts/fortress/arrow_pile.gd")
const GearDropScript := preload("res://scripts/fortress/gear_drop.gd")
const BuildingScript := preload("res://scripts/fortress/building.gd")
const WorldScript := preload("res://scripts/world.gd")
const PathsScript := preload("res://scripts/fortress/paths.gd")
const LedgerScript := preload("res://scripts/fortress/ledger.gd")
const CouncilScript := preload("res://scripts/fortress/council.gd")
const PleasScript := preload("res://scripts/fortress/pleas.gd")
const FIRE_POS := WorldScript.FIRE_POS        # Lagerfeuer (34. Chat: 5 m vom Tor weg, damit ein ganzer Ring Waben passt)
const STOCKPILE_POS := Vector3(9.0, 0, -8.2)   # Lagerplatz: Randwabe rechts neben dem Tor (34. Chat)
const TRAINING_POS := Vector3(-9.5, 0, -7.9)   # Übungsplatz: Randwabe links neben dem Tor

## Das Lager (Etappe 2 der Mauer): Gut -> Menge, siehe goods.gd.
## Die alten Werte wood/food/stone/bows sind nur noch Fenster auf das Lager, damit der übrige Code weiterläuft:
## wood = Holz, stone = Stein, bows = Bögen, food = alles Essbare zusammen (Zugang landet als Pilze,
## gegessen wird in der Reihenfolge Goods.EAT_ORDER).
var stock := {}
var ledger := LedgerScript.new()   # 19.12.: Dorfgedächtnis – was pro Tag ins Lager kommt und hinausgeht
var tool_wear := 0.0               # angesammelte Abnutzung; bei 1,0 zerbricht ein Werkzeug
var stockpile: Node3D              # der Lagerplatz (Etappe 3)
var trader: Node3D                 # der Händler (59. Chat), steht neben dem Lagerplatz, wenn er da ist
var relics: Node3D                 # Reliquien draußen / im Kloster (59. Chat)
var council: Node                  # 19.12.: Dorfrat (council.gd)
var pleas: Node                    # 19.12.: Bitten an den Hüter (pleas.gd)
var _transport_t := 0.0

var wood: float:                   # Holz im Feuer/Lager
	get: return stock.get("holz", 0.0)
	set(v):
		ledger.add("holz", v - stock.get("holz", 0.0))
		stock["holz"] = v
var food: float:
	get: return food_total()
	set(v): _set_food(v)
var stone: float:                  # Stein (für Feuerstellen)
	get: return stock.get("stein", 0.0)
	set(v):
		ledger.add("stein", v - stock.get("stein", 0.0))
		stock["stein"] = v
var bows: int:                     # Bögen im Lager (nicht verteilt)
	get: return int(stock.get("boegen", 0))
	set(v): stock["boegen"] = v
var armed_target := 0              # (alt, v0.2: im Menü eingestellt) – Bögen werden jetzt automatisch verteilt
var _courier_t := 0.0
var _smart_t := 0.0
var residents: Array[Node3D] = []
var buildings: Array[Node3D] = []

var _burn_acc := 0.0
var _eat_acc := 0.0
var _starve_acc := 0.0
var _survivor_acc := 0.0
var _tick := 0.0
var _fire_dead := false
var graves: Array = []             # [Name, Todesursache] – Gräber an der Westmauer
var burials: Array = []            # 21. Chat: Namen der Toten, die der Totengräber noch bestatten muss
var restless := {}                 # 16.12.: noch nicht bestattete Tote: Name → Todestag (stehen nachts als Wiedergänger auf)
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
const FOCUS_NAMES := {"bau": "Construction sites", "holz": "Wood", "nahrung": "Food", "handwerk": "Crafts", "wehr": "Defense"}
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
## wer in einem Gebäude arbeitet (er kehrt danach an seinen Platz zurück). Nicht: Zonen-Arbeiter draußen.
func _site_hand(r: Node3D) -> bool:
	if not r.can_carry() or r.is_child():
		return false
	if r.is_free() and not r.has_zone_job():
		return true
	return focus_eff("bau") >= 0.5 and r.job != null and is_instance_valid(r.job) \
			and not r.has_zone_job() and r.state in [0, 2] and not r.is_exposed()
var _loose_herd: Node3D            # sichtbare Tiere ohne Stall (im Hain)
const AnimalsScript := preload("res://scripts/fortress/animals.gd")
const PASTURE_POS := Vector3(0.0, 0, 39.5)   # hier grasen Tiere ohne Stall (Hain hinter dem Lager)
var day_time := 0.0                # s seit Tagesbeginn
var huts: Array = []               # Bauplätze/Häuser der Bewohner
var _last_phase := "work"
var _desert_acc := 0.0
var _grave_nodes: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()
var paths: Node3D                  # Wege im Dorf (17. Chat, paths.gd)
var paths_out: Node3D              # 23. Chat: Wege vor der Mauer (gleiches Skript; Wegsuche um die Türme)


func _ready() -> void:
	add_to_group("fortress")
	stock = start_stock()
	stockpile = StockpileScript.new()
	add_child(stockpile)
	stockpile.position = STOCKPILE_POS
	trader = TraderScript.new()
	trader.fortress = self
	add_child(trader)
	trader.position = STOCKPILE_POS + Vector3(2.0, 0, 2.2)
	relics = RelicsScript.new()
	relics.fortress = self
	add_child(relics)
	council = CouncilScript.new()
	add_child(council)
	pleas = PleasScript.new()
	add_child(pleas)
	_rng.randomize()
	paths = PathsScript.new()       # Wege im Dorf (34. Chat: auf den Wabenkanten)
	paths.name = "Paths"
	add_child(paths)
	paths.setup(self)
	paths_out = PathsScript.new()
	paths_out.name = "PathsOutside"
	add_child(paths_out)
	paths_out.setup(self, true)
	_make_training_post()
	get_parent().add_child.call_deferred(_nest)   # Schützensteg, Weltkoordinaten (die Festung steht im Ursprung)
	_loose_herd = AnimalsScript.new()
	add_child(_loose_herd)
	_loose_herd.position = PASTURE_POS
	_loose_herd.area = Rect2(-3.5, -2.0, 7.0, 4.0)
	for i in Config.residents_start:
		var a := TAU * i / Config.residents_start
		_add_resident(FIRE_POS + Vector3(cos(a), 0, sin(a)) * 3.5)
	# zwei Paare/Geschwister am Start
	for k in mini(2, residents.size() / 2):
		bond(residents[k * 2], residents[k * 2 + 1], "Sibling" if k == 0 else "Partner")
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


## 16.12.: Fällt heute Ascheregen? (siege.gd entscheidet morgens)
func ash_rain() -> bool:
	var sg := get_tree().get_first_node_in_group("siege")
	return sg != null and sg.rain_day == day


## Menge eines Guts im Lager.
func amount(id: String) -> float:
	return stock.get(id, 0.0)


## Gut ins Lager legen bzw. (negativ) herausnehmen. Nie unter 0.
func add_good(id: String, n: float) -> void:
	if id == "food" or id == "wood" or id == "stone":
		id = Goods.LEGACY[id]
	var v := maxf(stock.get(id, 0.0) + n, 0.0)
	ledger.add(id, v - stock.get(id, 0.0))
	stock[id] = v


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
					message.emit("They're plundering the stockpile!")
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
		add_good("pilze", delta)
		return
	var need := -delta
	for id in Goods.EAT_ORDER:
		if need <= 0.0:
			break
		var have: float = stock.get(id, 0.0)
		var take := minf(have, need)
		if take > 0.0:
			add_good(id, -take)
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
			message.emit("The last tool has broken – work is slow now.")
		else:
			message.emit("A tool has broken (%d left)." % left)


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


## Wie viel darf von Holz/Nahrung verbraucht werden? Unter Config.fire_wood_reserve bzw. vital_reserve bleibt alles
## für Feuer und Essen.
## Stein ist nicht überlebenswichtig.
func spendable(kind: String) -> int:
	match kind:
		"wood": return maxi(int(wood) - Config.fire_wood_reserve, 0)
		"food": return maxi(int(food) - Config.vital_reserve, 0)
		"stone": return int(stone)
	return 0


## 18.12. (Max: Mine ließ sich ohne Bretter anfangen): Was von diesen Kosten im Lager fehlt (Gut -> Menge, leer = alles
## da). Holz: die Reserve fürs Feuer bleibt. sites = true: was offene Baustellen noch brauchen, ist schon verplant.
func cost_missing(c: Dictionary, sites := false) -> Dictionary:
	var out := {}
	for g in c:
		var have := float(spendable("wood")) if g == "holz" else amount(g)
		if sites:
			have -= _pending_pickup(g)
			for s in buildings:
				have -= s.site_missing(g)
		if have < c[g]:
			out[g] = ceili(c[g] - have)
	return out


## „Missing: 4 Planks, 2 Stone“ ("" = alles da)
func missing_text(c: Dictionary, sites := false) -> String:
	var m := cost_missing(c, sites)
	return "" if m.is_empty() else "Missing: " + BuildingScript.cost_text(m)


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
			and not String(r.activity).contains("sleeping"))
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
	_label_t -= delta
	if _label_t <= 0.0:
		_label_t = 0.25
		_label_step()
	if _fire_dead:
		return
	_tick += delta
	if _tick >= 1.0:
		_tick -= 1.0
		advance(1.0)


## 60. Chat (Max: weniger Schrift): Namen über den Gebäuden nur nah am Helden, beim Bauen, über Baustellen und
## unter der Maus.
var _label_t := 0.0


func _label_step() -> void:
	var pl := get_tree().get_first_node_in_group("player") as Node3D
	for b in buildings:
		var near: bool = pl != null and Vector2(b.global_position.x - pl.global_position.x,
				b.global_position.z - pl.global_position.z).length() < Config.label_near
		b.show_name(not b.built or placing != "" or near)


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
	# Gebäude produzieren – nur wer gerade Arbeitszeit hat
	_update_solid()
	for h in huts:
		h.grow_garden(dt)                # Gemüse in den eigenen Gärten wächst
	for b in buildings:
		if b.is_field():
			b.grow(dt)                   # Getreide wächst auch nachts
		if b.is_stall():
			b.stall_tick(dt)             # Tiere geben rund um die Uhr
		if not b.workers.any(func(w): return is_instance_valid(w) and w.on_shift()):
			continue
		# Gebäude arbeiten nur, solange jemand Arbeitszeit hat (52. Chat: jeder nach seinem Tagesablauf, Nachtschicht),
		# dafür entsprechend schneller – pro Tag liefern sie so viel wie früher
		var bdt: float = dt / Config.work_share * tool_speed()   # ohne Werkzeug arbeitet es sich langsamer
		var out: Dictionary = b.advance(bdt)   # Hergestelltes liegt am Gebäude, ein Arbeiter bringt es zum Lagerplatz
		wear_tools(out["made"])
		if out.get("arrows", 0) > 0:
			add_good("pfeile", out["arrows"])   # der Bogner legt die Pfeile gleich ins Lager
		if out.get("bows", 0) > 0:
			bows += out["bows"]
			_bowyer_call(b)
			var got := _hand_out_bows()
			for r in got:
				if Sfx.audible(r.global_position):
					message.emit("%s picks up the new bow." % r.res_name)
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
	# Tragen: Waren zwischen Gebäuden und Lagerplatz bewegen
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
		_fill_homes()
	_clock_step(dt)
	ledger.step(dt)
	council.step(dt)
	pleas.step(dt)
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
	_survivor_acc += dt * (1.0 + Config.survivor_inn_bonus * tavern_level())   # ein Wirtshaus spricht sich herum
	while _survivor_acc >= Config.survivor_interval:
		_survivor_acc -= Config.survivor_interval
		if has_room() and food >= Config.survivor_min_food:   # jetzt auch schon vor den Trupps
			var nr := _add_resident(Vector3(0, 0, -9.5))   # kommt durchs Tor herein
			_assign_jobs()
			Sfx.play_at("pickup", Vector3(0, 0, -9.5), 0.0, 0.0)
			message.emit("%s found the light (+1 resident)" % nr.title())
	# Unterwegs (Ereignis): zurückkehren
	_away_step(dt)
	_bell_step(dt)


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


## Einmal pro Sekunde: Was muss getragen werden? Die wichtigsten Aufträge zuerst (wer trägt: _find_carrier).
func _transport_step() -> void:
	for r in residents:
		if r.has_carry_job() and not r.is_carrying():
			r.drop_carry()            # Auftrag wurde unterbrochen (z. B. Belagerung): Reservierungen freigeben
	_porter_step()
	# 18.12.: auch nachts – dann trägt nur, wer Arbeitszeit hat (Nachtarbeit, Nachtschicht; siehe can_carry)
	if not residents.any(func(r): return r.on_shift()):
		return
	var reqs := transport_requests()
	for q in reqs:
		var carrier := _find_carrier(q)
		if carrier == null:
			continue
		carrier.start_carry(q)
	if phase() == "work":
		_builder_step()


# --- Träger des Helden (18.12., Max) ------------------------------------------------------------------------------
var porters_wanted := 0            # Knopf „Porters“ (ui/gather_button.gd), im Spielstand


## Wie viele Träger folgen gerade (oder bringen gerade etwas weg)?
func porters_on() -> int:
	return residents.filter(func(r): return r.porter).size()


## Einmal pro Sekunde: so viele freie Bewohner zu Trägern machen, wie gewünscht (die dem Helden nächsten zuerst).
func _porter_step() -> void:
	var have := residents.filter(func(r): return r.porter)
	for r in have:
		if r.job != null or r.is_child():
			r.release_porter()   # hat Arbeit bekommen
	have = residents.filter(func(r): return r.porter)
	while have.size() > porters_wanted:
		have.pop_back().release_porter()
	var p := get_tree().get_first_node_in_group("player") as Node3D
	while have.size() < porters_wanted and p != null:
		var best: Node3D = null
		for r in residents:
			if r.is_free() and r.can_carry() and not r.has_zone_job() \
					and (best == null or r.global_position.distance_squared_to(p.global_position)
						< best.global_position.distance_squared_to(p.global_position)):
				best = r
		if best == null:
			return
		best.porter = true
		have.append(best)


## Alle offenen Transportaufträge, wichtigste zuerst.
## n = was ein Träger mitnimmt.
## Auftrag: {from: Gebäude oder Lagerplatz, to: …, good, n, prio}
func transport_requests() -> Array:
	var reqs := []
	var fire_low := wood_seconds_left() < 180.0
	var food_low := food < residents.size() * 2.0
	# 16.12. (Max: nichts soll lange herumliegen): kurz vor Feierabend bringen die Arbeiter auch halbe Ladungen weg
	var tidy := phase_left() < Config.carry_tidy_seconds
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
				var all := int(minf(ceilf(miss), budget[g]))
				var n := mini(all, carry_load())
				if n >= 1:
					budget[g] -= all
					reqs.append({"from": stockpile, "to": b, "good": g, "n": n,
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
			# normalerweise erst eine volle Ladung abwarten (oder bis das Gebäude stillsteht, voll ist oder Feierabend naht)
			if not (urgent or tidy) and n < carry_load(b) and (not b.resting and b.output.get(g, 0.0) < b.output_cap()):
				continue
			reqs.append({"from": b, "to": dst, "good": g, "n": int(minf(n, carry_load(b))), "prio": prio})
		for ig in b.input_goods():
			var need: float = b.input_need(ig) - (near_in[b].get(ig, 0.0) if near_in.has(b) else 0.0)
			if need < 1.0:
				continue
			if ig == "holz":
				# Holz (Werkstatt, Backhaus, Brauerei, Zimmerei, Köhlerei): das Feuer geht vor
				var wood_ok := float(spendable("wood")) - _pending_pickup("holz")
				if wood_ok >= 1.0 and not fire_low:
					var n := int(minf(minf(need, wood_ok), carry_load(b)))
					reqs.append({"from": stockpile, "to": b, "good": "holz", "n": n,
							"prio": 1.5 + (1.5 * focus_eff("handwerk") if b.is_crafter() else 0.0)})
			else:
				# Kochstelle/Backhaus: Getreide (wichtiger, wenn das Essen knapp wird) · Erz, Kohle, Eisen
				var have := floorf(amount(ig)) - _pending_pickup(ig)
				var n2 := int(minf(minf(need, have), carry_load(b)))
				var pr := 1.6
				if b.kind == "kitchen" or b.kind == "bakery":
					pr = 2.5 if food_low else 1.6
				elif b.kind == "brewery":
					pr = 1.2 if food_low else 1.5   # Bier ist nicht so wichtig wie Brot
				if b.is_crafter():
					pr += 1.5 * focus_eff("handwerk")
				if n2 >= 1:
					reqs.append({"from": stockpile, "to": b, "good": ig, "n": n2, "prio": pr})
	# Pfeile einsammeln (Wunsch Max): nur, wenn keine Belagerung läuft und niemand zurückgerufen ist
	var sg := get_tree().get_first_node_in_group("siege")
	if not (sg and sg.get("active")) and not Zones.recalled(get_tree()):
		for p in get_tree().get_nodes_in_group("arrow_piles"):
			if p.is_queued_for_deletion():
				continue
			var na := int(minf(floorf(p.output_free("pfeile")), Config.arrow_carry))
			if na >= 1:
				reqs.append({"from": p, "to": stockpile, "good": "pfeile", "n": na, "prio": 1.7})
		# Ausrüstung von Gefallenen (15. Chat)
		for p in get_tree().get_nodes_in_group("gear_drops"):
			if p.is_queued_for_deletion() or p.good() == "" or p.output_free(p.good()) < 1.0:
				continue
			reqs.append({"from": p, "to": stockpile, "good": p.good(), "n": 1, "prio": 1.8})
	for q in reqs:   # 18.12.: Vorrang aus dem Gebäude-Menü – Material dorthin zuerst
		if q["to"].get("priority") == true:
			q["prio"] += 4.0
	reqs.sort_custom(func(a, b): return a["prio"] > b["prio"])
	return reqs


## Direkt zum Abnehmer (Wunsch Max, 17.12.): Gebäude, die voneinander abhängen, versorgen sich direkt, wenn der
## Abnehmer näher liegt als der Lagerplatz (vorher nur bis 6 m). Z. B. Hof → Backhaus, Holzfäller → Zimmerei,
## Mine → Rennofen. Bei mehreren Abnehmern der nächste. Getragen wird von den Arbeitern selbst (siehe _find_carrier).
## Rückgabe: [Aufträge, {Gebäude: {Gut: true}} für die Lieferanten, {Gebäude: {Gut: Menge}} für die Abnehmer]
func _near_requests(fire_low: bool) -> Array:
	var reqs := []
	var out_used := {}
	var in_given := {}
	var tidy := phase_left() < Config.carry_tidy_seconds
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
				var d := _direct_dist(b.global_position, c)
				if d < best_d:
					best_d = d
					best = c
					best_need = need
			if best == null:
				continue
			var n := int(minf(minf(have, best_need), carry_load(b)))
			# erst eine volle Ladung (oder so viel, wie gebraucht wird) abwarten, wie beim Lager
			if n < mini(carry_load(b), int(best_need)) and not (tidy or b.resting) \
					and b.output.get(g, 0.0) < b.output_cap():
				continue
			if not out_used.has(b):
				out_used[b] = {}
			out_used[b][g] = true
			if not in_given.has(best):
				in_given[best] = {}
			in_given[best][g] = in_given[best].get(g, 0.0) + n
			reqs.append({"from": b, "to": best, "good": g, "n": n, "prio": 2.0, "near": true})
	return [reqs, out_used, in_given]


## So viel will dieses Gebäude von dem Gut haben (0 = braucht es nicht).
func _near_need(c: Node3D, g: String) -> float:
	if g in c.input_goods():
		return c.input_need(g)
	return 0.0


## Weg von p zum Abnehmer c (Luftlinie, Mitte zu Mitte), wenn c näher liegt als der Lagerplatz – sonst INF.
func _direct_dist(p: Vector3, c: Node3D) -> float:
	var d := Vector2(p.x - c.global_position.x, p.z - c.global_position.z).length()
	var ds := Vector2(p.x - stockpile.global_position.x, p.z - stockpile.global_position.z).length()
	return d if d < ds else INF


## Für das Baumenü: welche gebauten Nachbarn würden diese Gebäudeart an dieser Stelle direkt beliefern
## bzw. von ihr beliefert? -> „Holz von Holzfällerhütte · Bretter an Schmiede“ ("" = keine)
func near_partners_text(kind: String, r: Array) -> String:
	var parts := []
	var p := Vector3((r[0] + r[2]) * 0.5, 0.0, (r[1] + r[3]) * 0.5)
	var ins := BuildingScript.kind_inputs(kind)
	var outs := BuildingScript.kind_outputs(kind)
	for c in buildings:
		if c.kind == "gatework":
			continue
		var cn: String = BuildingScript.NAMES.get(c.kind, c.kind)
		var cp: Vector3 = c.global_position
		var d := Vector2(p.x - cp.x, p.z - cp.z).length()
		var s := stockpile.global_position
		var from_ok := d < Vector2(cp.x - s.x, cp.z - s.z).length()   # c liefert hierher statt ins Lager
		var to_ok := d < Vector2(p.x - s.x, p.z - s.z).length()       # das neue Gebäude liefert zu c
		for g in BuildingScript.kind_outputs(c.kind):
			if from_ok and g in ins:
				var t := "%s from %s" % [Goods.name_of(g), cn]
				if not t in parts:
					parts.append(t)
		for g in outs:
			if to_ok and g in BuildingScript.kind_inputs(c.kind):
				var t2 := "%s to %s" % [Goods.name_of(g), cn]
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


## Wer trägt? 39. Chat (Max): keine freien Träger mehr für die Gebäude – ihre Arbeiter bringen die Ware selbst zum
## Lagerplatz (sobald eine volle Ladung bereitliegt) und holen ihre Zutaten selbst (meist gleich auf dem Rückweg:
## gewählt wird der Arbeiter, der der Abholstelle am nächsten ist). Freie Bewohner tragen nur noch Baumaterial
## (sie sind die Bauleute), Pfeile und Ausrüstung von Gefallenen.
func _find_carrier(q: Dictionary) -> Node3D:
	if q.get("near", false):
		# Nachbarn (Wunsch Max): der Arbeiter des Abnehmers holt es sich selbst, sonst bringt es einer des Lieferanten
		for w in q["to"].workers + q["from"].workers:
			if is_instance_valid(w) and w.can_carry():
				return w
		return null
	var b = q["from"]
	var dst = q["to"]
	var src: Vector3 = b.global_position
	if b != stockpile and b.get("resting") != null:
		# Ware eines Gebäudes: einer seiner Arbeiter; steht es still (oder ist niemand da), ein anderer (_resting_carrier)
		var w := _nearest_carrier(b.workers, src)
		if w == null and (b.resting or b.workers.is_empty() or b.hut_kind() != ""):
			w = _resting_carrier(b)   # Hütten: Reste im Puffer (die Arbeiter sind draußen und tragen selbst heim)
		return w
	if b == stockpile and dst != stockpile and not q.get("site", false):
		return _nearest_carrier(dst.workers, src) if dst.built else null   # Zutaten: der Arbeiter holt sie selbst
	# Baumaterial, Pfeile, Ausrüstung: freie Bewohner
	var best: Node3D = null
	var best_d := INF
	for r in residents:
		if not r.can_carry() or not r.is_free() or r.has_zone_job():
			continue
		var d: float = r.global_position.distance_squared_to(src)
		if d < best_d:
			best_d = d
			best = r
	if best == null and q.get("site", false) and focus_eff("bau") >= 0.5:
		# Vorrang Baustellen: auch Gebäude-Arbeiter tragen das Material hin
		for r in residents:
			if not _site_hand(r) or r.is_free() or r.building_site() != null or r.is_carrying():
				continue
			var d2: float = r.global_position.distance_squared_to(src)
			if d2 < best_d:
				best_d = d2
				best = r
	return best


## Der Arbeiter aus list, der gerade tragen kann und src am nächsten ist (oder null).
func _nearest_carrier(list: Array, src: Vector3) -> Node3D:
	var best: Node3D = null
	var best_d := INF
	for w in list:
		if is_instance_valid(w) and residents.has(w) and w.can_carry():
			var d: float = w.global_position.distance_squared_to(src)
			if d < best_d:
				best_d = d
				best = w
	return best


## Ein Gebäude hat nichts zu tun, sitzt aber auf seinen Waren – dann bringt sie einer, der zuletzt dort gearbeitet
## hat (15.12., Max: jedes Gebäude bringt seine Waren selbst ins Lager, keine fremden Helfer mehr).
func _resting_carrier(b: Node3D) -> Node3D:
	for w in b.workers + b.last_workers:
		if is_instance_valid(w) and residents.has(w) and w.can_carry():
			return w
	return null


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
	Run.count("dead")   # 19.12. Ahnengruft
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
	restless[victim.res_name] = day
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
	if not keep_bond:
		for r in residents:
			if r.bond_name == victim.res_name:
				r.bond_name = ""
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
	return (r if has_arrows() else r * Config.stone_throw_range) * (1.25 if has_tech("fletching") else 1.0)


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
	# Brandpfeile (Technik): wer oben auf dem Schützensteg über dem Tor steht, setzt in Brand (resident.hit)
	var fire: bool = has_tech("fire_arrows") and not arrow.stone and from.y > 5.0
	arrow.launch(target, dmg, {"burn": Config.fire_arrow_dps} if fire else {}, by)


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
	var calls := ["A bow is ready!", "Bow's ready – who wants it?", "Another one for the wall!", "Done! Come and get it!"]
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
		message.emit("%s (bowyer): “%s”" % [bowyer.res_name, text] if bowyer else "Workshop: “%s”" % text)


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


## Wie viele Bewohner sind gerade draußen vor der Mauer?
func residents_outside() -> int:
	var n := 0
	for r in residents:
		if r.is_exposed():
			n += 1
	return n


## 57. Chat (Gebäude-Menü, Wunsch Max): Knopf „Abholen“ – der Held packt, was am Gebäude wartet, in seine Trage
## (so viel hineinpasst) und lädt es am Feuer ins Lager ab. Holz und Stein liegen dann wie gesammelt in der Trage (auch
## für Baustellen). Ein Träger, der schon unterwegs ist, findet nichts mehr und sucht sich etwas anderes. Gut -> Menge.
func pick_up_from(b: Node3D, p: Node3D) -> Dictionary:
	var got := {}
	for g in b.output:
		var room: int = Config.carry_capacity - p.carry_total()
		var fits: int = room
		if g == "pfeile":   # Pfeile im Bündel zu 10; ein angefangenes Bündel wird aufgefüllt
			fits = room * 10 + (10 - int(p.goods.get(g, 0)) % 10) % 10
		var n := mini(int(b.output[g]), fits)
		if n <= 0:
			continue
		b.output[g] -= n
		got[g] = n
		var k: String = {"holz": "wood", "stein": "stone"}.get(g, "")
		if k != "":
			p.carry[k] += n
		else:
			p.goods[g] = p.goods.get(g, 0) + n
	if not got.is_empty():
		b.update_label()
	return got


## 16.12. (Max): Im Vorratslager holt der Held Waren aus dem Lager in die Trage (Holz und Stein für Baustellen wie
## gesammelt; die Reserve fürs Feuer bleibt). Gibt zurück, wie viel er genommen hat.
func take_out(g: String, p: Node3D) -> int:
	var room: int = Config.carry_capacity - p.carry_total()
	var have: int = spendable("wood") if g == "holz" else int(amount(g))
	var n := mini(have, room * 10 if g == "pfeile" else room)   # Pfeile im Bündel zu 10
	if n <= 0:
		return 0
	add_good(g, -n)
	var k: String = {"holz": "wood", "stein": "stone"}.get(g, "")
	if k != "":
		p.carry[k] += n
	else:
		p.goods[g] = p.goods.get(g, 0) + n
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
	return b.built and b.can_improve() and improve_blocker(b) == ""


## 34. Chat: Was der nächste Ausbau kostet. Stufe 2 = Baukosten, Stufe 3 = 1,5 × Baukosten + Stein. Wohnwabe: je Stufe
## Config.cost_house_level Holz, ab Stufe 3 + Stein, Fachwerk + Bretter. Dazu (Stufe 2) Werkstatt → Schmiede und
## Bäckerei → Mühle: Stein + Bretter.
func improve_cost(b: Node3D) -> Dictionary:
	var d := {}
	var nl: int = b.level + 1
	if b.kind == "house":
		d["holz"] = Config.cost_house_level
		if nl >= 3:
			d["stein"] = Config.upgrade3_stone
		if nl >= Config.house_fine_level:
			d["bretter"] = Config.house_fine_boards
		return d
	var base: Dictionary = BuildingScript.kind_cost(b.kind)
	for g in base:
		d[g] = ceili(base[g] * (1.5 if nl >= 3 else 1.0))
	if nl >= 3:
		d["stein"] = d.get("stein", 0) + Config.upgrade3_stone
	if b.kind == "workshop" and nl == 2:
		d["stein"] = d.get("stein", 0) + Config.cost_smithy_stone
		d["bretter"] = d.get("bretter", 0) + Config.cost_smithy_boards
	if b.kind == "altar":
		d["bretter"] = d.get("bretter", 0) + Config.cost_altar_boards
	if b.kind == "bakery" and nl == 2:
		d["stein"] = d.get("stein", 0) + Config.mill_cost_stone
		d["bretter"] = d.get("bretter", 0) + Config.mill_cost_boards
	return d


func improve_wood(b: Node3D) -> int:
	return int(improve_cost(b).get("holz", 0))


## Was der nächste Ausbau außer Holz kostet.
func improve_extra(b: Node3D) -> Dictionary:
	var d := improve_cost(b)
	d.erase("holz")
	return d


## Alles, was der nächste Ausbau kostet (für den Knopf): „4 Holz, 4 Stein“.
func improve_cost_text(b: Node3D) -> String:
	var d := {}
	var w := improve_wood(b)
	if w > 0:
		d["holz"] = w
	d.merge(improve_extra(b))
	return BuildingScript.cost_text(d) if not d.is_empty() else "free of charge"


## Warum kann dieses Gebäude (noch) nicht verbessert werden? "" = es geht.
## Kochstelle → Wirtshaus erst ab Ausbaustufe 2 (Wunsch Max).
func improve_blocker(b: Node3D) -> String:
	if b.kind == "kitchen" and b.level == 1 and not _has_built("farm"):
		return "Tavern needs: Farm"
	if b.kind == "bakery" and b.level == 1 and not _has_built("sawmill"):
		return "Mill needs: Carpentry"
	if b.kind == "house" and b.level + 1 >= Config.house_fine_level and not _has_built("sawmill"):
		return "Timber framing needs: Carpentry (planks)"
	if b.kind == "woodcutter" and b.level == 2 and not _has_built("sawmill"):
		return "Forester's Lodge needs: Carpentry"
	if b.kind == "gatherer" and b.level == 2 and not _has_built("herbgarden"):
		return "Mushroom Farm needs: Herb Garden"
	if b.kind == "workshop" and b.level == 1 and not _has_built("smelter"):
		return "Smithy needs: Bloomery"
	return missing_text(improve_cost(b))


## Eine Stufe verbessern (sofort, bezahlt mit Holz aus dem Lager).
func build(b: Node3D) -> void:
	if not can_build(b):
		return
	var c: int = improve_wood(b)
	wood -= c
	var extra := improve_extra(b)
	for g in extra:
		add_good(g, -float(extra[g]))
	Run.count("built")   # 19.12. Ahnengruft (Bauen und Ausbauen)
	b.improve()
	if b.kind == "cemetery":
		_update_graves()   # die Gräber ziehen auf den Friedhof
	b.wanted = b.capacity()   # neue Plätze: freie Bewohner rücken automatisch nach
	_assign_jobs()
	if b.level == 1:
		message.emit("%s built (−%d wood)" % [b.display_name(), c])
	elif b.kind == "kitchen" and b.level == 2:
		message.emit("The Cookfire is now a Tavern – meals are eaten here (−%d wood)" % c)
	elif b.kind == "workshop" and b.level == 2:
		message.emit("The Workshop is now a Smithy: tools, weapons and armor are made here (−%d wood, %s)" % [
				c, BuildingScript.cost_text(extra)])
	elif b.kind == "house":
		message.emit("Houses at level %d: now %d houses%s (%s)" % [b.level, b.house_count(),
				", all timber-framed" if b.level == Config.house_fine_level else "", improve_cost_text_paid(c, extra)])
	elif b.kind == "bakery" and b.level == 2:
		message.emit("The Bakery now has a mill: grain → flour → bread, faster and more (%s)" % improve_cost_text_paid(c, extra))
	else:
		message.emit("%s at level %d (−%d wood)" % [b.display_name(), b.level, c])


## „−4 Holz, −4 Stein“
static func improve_cost_text_paid(w: int, extra: Dictionary) -> String:
	var parts := []
	if w > 0:
		parts.append("−%d wood" % w)
	for g in extra:
		parts.append("−%d %s" % [extra[g], Goods.name_of(g)])
	return ", ".join(parts)


# --- Bauen (Etappe 4 der Mauer): Raster, Baustellen ---------------------------

const GRID := 2.0                  # Rasterfeld 2 × 2 m
const BUILD_MIN := Vector2(-64, -10)   # Baugebiet hinter der Mauer (x, z; 49. Chat, Max: mehr Bauplätze, vorher ±46) …
const BUILD_MAX := Vector2(64, 74)     # … bis zum Südrand (49. Chat: 30 m tiefer, vorher z = 44)
## Natur im Lager: hier wird nichts gebaut (x0, z0, x1, z1)
const NATURE_AREAS := [
	[-29.5, 31.0, 29.5, 42.0],     # der Hain im Lager (55. Chat: 35 m näher ans Feuer)
	[39.6, -10.5, 42.4, 77.0],     # der Bach an der Ostseite (Etappe 9, world.STREAM_X)
	[-42.8, 2.2, -39.2, 5.8],      # die Solequelle an der Westseite (world.SOLE_POS)
]
## Kern des Dorfs – hier baut niemand (55. Chat, Max: Gebäude bis 2–3 m ans Feuer): rund ums Lagerfeuer
## (Config.fire_clear), der Weg vom Feuer zum Tor, rechts neben dem Tor Lagerplatz und Torverstärkung, links der
## Übungsplatz. [Mitte, Halbmesser, Grund]
const CORE_AREAS := [[STOCKPILE_POS, 3.5, "this is the stockpile"], [GATEWORK_POS, 2.8, "this is the gate square"],
		[TRAINING_POS, 3.5, "this is the training ground"]]
## 60. Chat (Max): feste Dorfstraßen – vom Tor übers Feuer bis vor den Hain, davor die Querstraße, und an beiden
## Seiten des Hains entlang nach Süden. Darauf baut niemand (Config.street_clear), sie verblassen nicht und man
## geht dort so schnell wie auf Kies (paths.gd). Linien auf geraden Metern, damit sie genau 2 Wegfelder breit sind.
const STREETS := [[Vector2(0, -10.5), Vector2(0, 26)], [Vector2(-64, 26), Vector2(38, 26)],
		[Vector2(-32, 26), Vector2(-32, 74)], [Vector2(32, 26), Vector2(32, 74)]]
## Viertel (60. Chat, nur als Anzeige beim Setzen): Name, Fläche [x0, z0, x1, z1], Lage in Worten, Gebäudearten.
const DISTRICTS := [
	["Housing", [-64, -10.5, 0, 26], "west of the main street", ["house", "kitchen", "infirmary"]],
	["Crafts", [0, -10.5, 40, 26], "east of the main street", ["woodcutter", "gatherer", "quarry", "mine", "workshop",
			"sawmill", "charcoal", "smelter", "smithy", "tannery", "guardhouse", "school", "storehouse"]],
	["Farmsteads", [-32, 26, 40, 74], "south of the cross street", ["farm", "stall", "cattle", "pigsty", "henhouse", "sheepfold", "bakery",
			"brewery", "herbgarden", "ashcatcher"]],
	["Monastery", [-64, 26, -32, 74], "in the southwest", ["church", "cemetery"]],
]
var placing := ""                  # 60. Chat: Gebäudeart, die gerade im Baumenü gesetzt wird ("" = keine)


## Abstand der Stelle (x, z) zur nächsten Dorfstraße.
static func street_dist(x: float, z: float) -> float:
	var best := INF
	for s in STREETS:
		best = minf(best, Geometry2D.get_closest_point_to_segment(Vector2(x, z), s[0], s[1]).distance_to(Vector2(x, z)))
	return best


## Viertel einer Gebäudeart ([] = passt überall).
static func district_of(kind: String) -> Array:
	for d in DISTRICTS:
		if d[3].has(kind):
			return d
	return []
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
	"farm": [], "cemetery": [], "altar": [], "outpost": [], "fisherhut": [], "quarry": [],   # 39. Chat (Max): Steinbruch von Anfang an
	"sawmill": [["woodcutter"]], "herbgarden": [["gatherer"]], "ashcatcher": [["woodcutter"]],
	"stall": [["farm"]], "bakery": [["farm"]], "brewery": [["farm"]],   # 29. Chat: Farm statt Getreidefeld + Scheune
	"charcoal": [["woodcutter"]],
	"mine": [["sawmill"]], "orchard": [["sawmill"]],
	"smelter": [["mine"], ["charcoal"]],
	"church": [["sheepfold"]], "festground": [["sheepfold"]],   # brauchen Stoff (Schafstall)
	"tannery": [["cattle", "pigsty"]],                         # Häute aus den Ställen
	"smithy": [["smelter"]], "guardhouse": [["smithy"]], "school": [["guardhouse"]], "infirmary": [["guardhouse"], ["herbgarden"]],
}
## Reihenfolge im Baumenü: grob wie früher die Stufen (Abschnittstitel, Arten)
const BUILD_GROUPS := [["Basic Supply", ["kitchen", "woodcutter", "gatherer", "storehouse", "cemetery", "altar", "fisherhut", "quarry"]],
		["Housing", ["house"]],
		["Fields and Livestock", ["farm", "stall"]],
		["Defense", ["outpost", "guardhouse", "school", "infirmary"]],
		["Food and Drink", ["bakery", "brewery", "herbgarden"]],
		["Ash", ["ashcatcher"]],
		["Tools and Building", ["workshop", "sawmill", "charcoal", "mine", "smelter"]],
		["Textiles and Community", ["tannery", "church"]]]   # 16.12.: Obstgarten/Festplatz entstehen durch Umbau
const BUILD_KINDS := ["kitchen", "woodcutter", "gatherer", "house", "storehouse", "farm",
		"stall", "bakery", "brewery",
		"sawmill", "charcoal", "mine", "smelter", "workshop",
		"quarry", "tannery", "church", "orchard", "festground", "herbgarden", "cemetery", "guardhouse",
		"school", "infirmary", "outpost", "fisherhut", "ashcatcher", "altar"]


## Alle gesperrten Flächen: Natur, Häuser der Wohnwaben, Gebäude und Baustellen (Haupthaus).
func blocked_areas() -> Array:
	var out: Array = NATURE_AREAS.duplicate()
	for h in huts:
		var p: Vector3 = h.position
		out.append([p.x - 1.0, p.z - 1.0, p.x + 1.0, p.z + 1.0])
	for b in buildings:
		out.append(b.rect())
	return out


## 34. Chat: Ist der Boden hier frei für Ausstattung (im Lager, keine Natur, keine Torverstärkung)? m = Abstand.
func is_free_ground(p: Vector3, m := 0.0) -> bool:
	var lp := p - global_position
	if lp.x < BUILD_MIN.x + m or lp.x > BUILD_MAX.x - m or lp.z > BUILD_MAX.y - m or lp.z < Hex.WALL_IN + m:
		return false
	var list: Array = NATURE_AREAS.duplicate()
	for b in buildings:
		if b.kind == "gatework":
			list.append(b.rect())
	for a in list:
		if lp.x > a[0] - m and lp.x < a[2] + m and lp.z > a[1] - m and lp.z < a[3] + m:
			return false
	return true


## Warum die kleine Wabe c zum Kern gehört ("" = nicht).
static func core_reason(c: Vector3) -> String:
	if Vector2(c.x - FIRE_POS.x, c.z - FIRE_POS.z).length() < Config.fire_clear:
		return "too close to the campfire"
	if street_dist(c.x, c.z) < Config.street_clear:
		return "a village street runs here"
	for a in CORE_AREAS:
		if Vector2(c.x - a[0].x, c.z - a[0].z).length() < a[1]:
			return a[2]
	return ""


## 55. Chat: welche kleine Wabe welches Gebäude (oder welche Baustelle) belegt – Schlüssel Hex.key.
var _used := {}
var _used_dirty := true


## Welches Gebäude belegt die Wabe mit der Mitte c? null = keins.
func hex_owner(c: Vector3) -> Node3D:
	if _used_dirty:
		_used_dirty = false
		_used.clear()
		for b in buildings:
			if b.kind != "gatework" and not BuildingScript.is_outside_kind(b.kind):
				for h in BuildingScript.plot_hexes(b.kind, b.position):
					_used[Hex.key(h)] = b
	return _used.get(Hex.key(c))


## Steht p auf dem Platz eines Gebäudes im Dorf? Bei der Försterei nur im Haus – ihre Bäume stehen auf ihrem Platz.
func on_building(p: Vector3) -> bool:
	var o := hex_owner(Hex.center(p))
	if o == null or not Hex.is_inside(p):
		return false
	var a: Array = o.rect()
	return o.kind != "woodcutter" or (p.x > a[0] and p.x < a[2] and p.z > a[1] and p.z < a[3])


## Wo ein Gebäude bei p steht: mitten auf einer (kleinen) Wabe, drinnen wie draußen (55. Chat).
func place_pos(_kind: String, p: Vector3) -> Vector3:
	return Hex.center(p)


## Darf an diesem Haus ein Garten angelegt werden? (gebaut, noch keiner, und die Fläche daneben ist frei)
func garden_allowed(h: Node3D) -> bool:
	return h != null and not h.garden   # 34. Chat: jedes Haus der Wohnwabe hat seinen Gartenplatz dahinter


# --- Feste Gebäude (Wunsch Max): Bewohner laufen nicht mehr hindurch ----------------------
var _solid: Array = []             # [x0, z0, x1, z1] der festen Häuser (Felder, Wiesen, Gärten, Grube nicht)


func _update_solid() -> void:
	_solid.clear()
	var m := 0.3                     # so viel Abstand halten sie zur Wand
	for b in buildings:
		if not b.built or b.kind == "festground":
			continue   # darüber kann man laufen
		var fp: Vector2 = b.footprint() / 2.0
		if b.kind == "outpost":
			fp = Vector2(1.0, 1.0)
		var p: Vector3 = b.position
		_solid.append([p.x - fp.x - m, p.z - fp.y - m, p.x + fp.x + m, p.z + fp.y + m])
	for h in huts:
		if h.built:
			var p: Vector3 = h.position
			var e := HutScript.W * 0.3
			_solid.append([p.x - e - m, p.z - e - m, p.x + e + m, p.z + e + m])


static func _inside(p: Vector3, r: Array) -> bool:
	return p.x > r[0] and p.x < r[2] and p.z > r[1] and p.z < r[3]


## Schritt eines Bewohners anpassen: Läuft er in ein Haus, geht er an der Wand entlang außen herum
## (zur Ecke, die näher am Ziel liegt). Liegt das Ziel im Haus (Schlafplatz, Unterstand) oder steht er
## schon darin, darf er durch.
func avoid(from: Vector3, target: Vector3, step: Vector3) -> Vector3:
	if _solid.is_empty():
		return step
	var o := global_position
	var pos := from - o
	var tgt := target - o
	var np := pos + step
	var len := step.length()
	for r in _solid:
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
		return "only outside the wall (not too far away)"
	if absf(p.x) < 5.0 and p.z > -27.0:
		return "the path in front of the gate must stay clear"
	if Vector2(p.x, p.z).distance_to(Vector2(WorldScript.MID_POS.x, WorldScript.MID_POS.z)) < 6.0:
		return "too close to the torch square"
	var n := 0
	for b in buildings:
		if b.kind != "outpost":
			continue
		n += 1
		if Vector2(b.position.x - p.x, b.position.z - p.z).length() < Config.outpost_gap:
			return "too close to the next small watchtower"
	if n >= Config.outposts_max:
		return "there are already %d small watchtowers" % Config.outposts_max
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.4, 2.0, 2.4)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "a tree or rock is here"
	return ""


## 22. Chat: Fischerhütte – draußen, direkt am Bach (der Bach kommt vom Ostrand, ZoneDefs.STREAM_OUT).
func _outwork_blocker(p: Vector3, kind: String) -> String:
	if not kind_unlocked(kind):
		return kind_needs_text(kind)
	if p.x < OUTPOST_MIN.x or p.x > OUTPOST_MAX.x or p.z < OUTPOST_MIN.y or p.z > OUTPOST_MAX.y:
		return "only outside the wall (not too far away)"
	var d := ZoneDefs.stream_out_dist(p)
	if d > 3.6:
		return "must be right by the brook (outside, east edge)"
	if d < 2.0:
		return "too close to the water"
	for b in buildings:
		if BuildingScript.is_outside_kind(b.kind) \
				and Vector2(b.position.x - p.x, b.position.z - p.z).length() < Config.outwork_gap:
			return "too close to %s" % b.display_name()
	var q := PhysicsShapeQueryParameters3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(2.6, 2.0, 2.4)
	q.shape = box
	q.transform = Transform3D(Basis(), p + Vector3(0, 1.0, 0))
	q.collision_mask = 1
	if not get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
		return "a tree or rock is here"
	return ""


## Darf hier ein neues Gebäude stehen? "" = ja, sonst der Grund. half = halbe Größe (Feld), sonst 2 × 2 Rasterfelder.
func place_blocker(p: Vector3, kind := "") -> String:
	if kind != "" and not kind_unlocked(kind):
		return kind_needs_text(kind)
	var miss := missing_text(BuildingScript.kind_cost(kind), true) if kind != "" else ""
	if miss != "":
		return miss
	if kind == "outpost":
		return _outpost_blocker(p)
	if BuildingScript.is_outwork(kind):
		return _outwork_blocker(p, kind)
	if not Hex.is_inside(p) or p.z < Hex.WALL_IN:
		return "only in the village behind the wall"
	# 55. Chat: das Gebäude belegt mehrere kleine Waben (Max: Plätze dürfen aneinanderstoßen, man läuft über das
	# Gelände – fest sind nur die Häuser selbst)
	for c in BuildingScript.plot_hexes(kind, p):
		var why := core_reason(c)
		if why != "":
			return why
		if c.z < Hex.WALL_IN + 0.5 or not is_free_ground(c, 0.0):
			return "no room here (wall, camp edge, grove or brook)"
		var o := hex_owner(c)
		if o != null:
			return "already here: %s" % o.display_name()
	if (kind == "mine" or kind == "quarry") and BuildingScript.plot_rect(kind, p)[1] > Hex.WALL_IN + 1.0:
		return "%s must be right at the wall (in the rock below)" % ("the mine" if kind == "mine" else "the quarry")
	return ""


## Baustelle anlegen (Material bringen die Träger).
func add_site(kind: String, pos: Vector3) -> Node3D:
	var b := Node3D.new()
	b.set_script(BuildingScript)
	b.kind = kind
	b.name = "%s_%d" % [kind, Time.get_ticks_usec() % 1000000]
	b.position = pos
	add_child(b)
	buildings.append(b)
	if paths:
		paths.hex_dirty = true       # 34. Chat: Waben belegt – Wegsuche nimmt die Wege dazwischen
	_used_dirty = true
	return b


## Baustelle aufgeben: das schon gebrachte Material kommt zurück ins Lager.
func cancel_site(b: Node3D) -> void:
	if b.built or not buildings.has(b):
		return
	for g in b.input:
		add_good(g, b.input[g])
	_drop_building(b)
	message.emit("Site %s abandoned – the materials are back in storage." % b.display_name())


## Gebäude bzw. Baustelle ganz entfernen.
func _drop_building(b: Node3D) -> void:
	buildings.erase(b)
	for r in residents:
		r.leave_site(b)
	if paths:
		paths.hex_dirty = true
	_used_dirty = true
	b.queue_free()


# --- Feuerstellen draußen (32. Chat; 55. Chat: Palisaden gestrichen, kleine Waben auch draußen) ---------------
## Darf in die Wabe mit der Mitte c eine Feuerstelle? "" = ja, sonst der Grund. Nur draußen vor der Mauer.
func pit_blocker(c: Vector3) -> String:
	if c.z > Hex.WALL_OUT - 2.5:
		return "too close to the wall"
	if c.x < OUTPOST_MIN.x or c.x > OUTPOST_MAX.x or c.z < OUTPOST_MIN.y:
		return "too far out"
	for pit in get_tree().get_nodes_in_group("fire_pits"):
		if Vector2(pit.global_position.x - c.x, pit.global_position.z - c.z).length() < Config.firepit_spacing:
			return "too close to the next fire pit"
	for t in get_tree().get_nodes_in_group("torches"):
		if Vector2(t.global_position.x - c.x, t.global_position.z - c.z).length() < 4.0:
			return "too close to a torch post"
	return ""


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
	Run.count("built")
	b.improve()
	if b.kind == "cemetery":
		_update_graves()   # die Gräber ziehen auf den Friedhof
	b.wanted = b.capacity()
	if b.is_stall():
		house_animals()
	_assign_jobs()
	Sfx.play_at("gate", b.global_position, 0.0, 0.0)
	message.emit("%s finished" % b.display_name() + (" – choose the animals in the building menu" if b.kind == "stall" else ""))


## 16.12. (Max): Der fertige Stall bekommt seine Tierart (Gebäude-Menü).
func choose_stall(b: Node3D, k: String) -> void:
	b.change_kind(k)
	b.wanted = b.capacity()
	house_animals()
	_assign_jobs()
	message.emit("The stall becomes a %s" % b.display_name())


# --- Umbauen statt neu bauen (16.12., Max): Kräutergarten → Obstgarten, Lagerfeuer → Festplatz ---------------
const FEST_POS := FIRE_POS + Vector3(-4.0, 0, 4.0)   # der Festplatz liegt links neben dem Feuer (in Spielsicht)
const CONVERT_HINT := {"orchard": " (convert the Herb Garden)", "festground": " (upgrade at the campfire)"}


## Was der Umbau kostet: die Baukosten der neuen Art, je Stufe einmal (der Obstgarten behält die Stufe).
func convert_cost(to: String, lvl := 1) -> Dictionary:
	var d := BuildingScript.kind_cost(to)
	for g in d:
		d[g] *= lvl
	return d


## Warum geht der Umbau (noch) nicht? "" = es geht.
func convert_blocker(to: String, lvl := 1) -> String:
	if not kind_unlocked(to):
		return "%s %s" % [BuildingScript.NAMES[to], kind_needs_text(to)]
	if to == "festground":
		for h in BuildingScript.plot_hexes(to, FEST_POS):
			if hex_owner(h) != null:
				return "Already next to the fire: %s" % hex_owner(h).display_name()
	return missing_text(convert_cost(to, lvl))


func _pay(c: Dictionary) -> void:
	for g in c:
		if g == "holz":
			wood -= c[g]
		else:
			add_good(g, -float(c[g]))


## Das Lagerfeuer wird zum Festplatz ausgebaut (sofort, bezahlt aus dem Lager) – er steht dann neben dem Feuer.
func fire_to_fest() -> void:
	if _has_built("festground") or convert_blocker("festground") != "":
		return
	_pay(convert_cost("festground"))
	add_site("festground", FEST_POS).improve()
	message.emit("The campfire is now a Feast Ground – hold the village feast in the Feast Ground's menu")


## Der Kräutergarten wird zum Obstgarten (gleiche Stufe, gleiche Arbeiter): Obst statt Heilkräuter.
func herb_to_orchard(b: Node3D) -> void:
	if b.kind != "herbgarden" or not b.built or convert_blocker("orchard", b.level) != "":
		return
	_pay(convert_cost("orchard", b.level))
	b.change_kind("orchard")
	b.wanted = b.capacity()
	_assign_jobs()
	message.emit("The Herb Garden is now an Orchard (level %d)" % b.level)


# --- Tor ausbauen (Etappe 10) ------------------------------------------------------------

const NIGHTWATCH_POS := Vector3(-3.0, 0, -9.5)  # 52. Chat: hier steht die Nachtwache der Wachstube (innen, links neben dem Tor)
const GATEWORK_POS := Vector3(4.6, 0, -9.0)   # Baustelle der Torverstärkung (innen, rechts neben dem Tor)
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
		return "The gate is already an iron gate"
	if gatework_site() != null:
		return "The gate reinforcement is already underway"
	var need: String = GATE_NEEDS[l + 1]
	if not _has_built(need):
		return "%s needs: %s" % [gate_node().level_name(l + 1), BuildingScript.NAMES[need]]
	return missing_text(GATE_COSTS[l + 1], true)


## Baustelle für die nächste Torstufe anlegen – das Material tragen die Träger hin, die Bauleute verstärken das Tor.
func start_gate_upgrade() -> void:
	if gate_upgrade_blocker() != "":
		return
	add_site("gatework", GATEWORK_POS)
	message.emit("Gate reinforcement: %s – materials: %s" % [gate_node().level_name(gate_level() + 1),
			BuildingScript.cost_text(GATE_COSTS[gate_level() + 1])])


func _finish_gatework(b: Node3D) -> void:
	buildings.erase(b)
	b.queue_free()
	var g := gate_node()
	if g:
		g.set_level(g.level + 1)
		Sfx.play_at("gate", g.global_position, 2.0, 0.0)
		message.emit("The gate is now a %s (%d health)." % [g.level_name(), int(g.max_hp())])


# --- Schützensteg über dem Tor (37. Chat, ersetzt den Wehrgang) ----------------------------

const GateNestScript := preload("res://scripts/fortress/gate_nest.gd")

var _nest: Node3D = GateNestScript.new()


## Plätze auf dem Steg: 2 je Torstufe.
func nest_posts() -> Array:
	var out := []
	for i in 2 * gate_level():
		out.append([_nest, _nest.post(i)])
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
		return "no hero"
	if p.words.get(slot, "") == wid:
		return "forged in"
	for o in gear_orders:
		if o.get("word", "") == wid:
			return "ordered"
	if not p.gear.has(slot):
		return "equip %s first" % GearData.DEFS[slot]["name"]
	if p.words.has(slot):
		return "%s already bears a runeword" % GearData.DEFS[slot]["name"]
	for o in gear_orders:
		if o["slot"] == slot and o.has("word"):
			return "another runeword ordered"
	if not p.can_make_word(wid):
		return "runes missing"
	if not _has_built("smithy"):
		return "upgrade the workshop to a smithy first"
	return ""


func order_word(wid: String) -> bool:
	if word_blocker(wid) != "":
		return false
	var p := get_tree().get_first_node_in_group("player")
	if not p.reserve_word(wid):
		return false
	gear_orders.append({"slot": RuneData.WORDS[wid]["slot"], "made": false, "word": wid})
	message.emit("Ordered from the smith: runeword “%s” (%s + 2 iron + 1 charcoal)." % [RuneData.WORDS[wid]["name"],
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
		return "no hero"
	if p.gear.has(slot):
		return "equipped"
	if gear_ordered(slot):
		return "ordered"
	var shop: String = GearData.DEFS[slot]["shop"]
	if not _has_built(shop):
		return "upgrade the workshop to a smithy first"
	return ""


func order_gear(slot: String) -> bool:
	if gear_blocker(slot) != "":
		return false
	gear_orders.append({"slot": slot, "made": false})
	message.emit("Ordered from the %s: %s (%s)." % [GearData.SHOP_NAMES[GearData.DEFS[slot]["shop"]],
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
## aus einem Gebäude abgezogen. Es passiert nur zweierlei:
##  1. Wer über die gewünschte Zahl hinaus eingeteilt ist (Max hat "−" gedrückt), wird frei.
##  2. Freie Bewohner füllen offene Gebäudeplätze (gewünschte Zahl > besetzt).
## In Zonen draußen gehen nur noch selbstständige Helfer (Einteilen dorthin gestrichen, 51. Chat).
func _assign_jobs() -> void:
	# 1. Gebäude: Tote und Überzählige raus; ruhende Gebäude lassen ihre Arbeiter frei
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
	# 18.12.: Gebäude mit Vorrang zuerst – fehlt dort dann noch jemand, kommt er aus einem Gebäude ohne Vorrang
	for b in buildings:
		if not b.priority or b.resting:
			continue
		var list: Array[Node3D] = b.workers.duplicate()
		while list.size() < b.wanted_workers():
			var w: Node3D = free.pop_front() if not free.is_empty() else _spare_worker()
			if w == null:
				break
			w.set_zone_job("", "")
			list.append(w)
		b.set_workers(list)
	for kind in ["kitchen", "bakery", "farm", "cattle", "henhouse", "pigsty", "woodcutter",
			"gatherer", "smithy", "smelter", "mine", "charcoal", "sawmill", "brewery",
			"sheepfold", "quarry", "tannery",
			"orchard", "herbgarden", "workshop", "guardhouse", "infirmary", "outpost",
			"cemetery", "fisherhut", "ashcatcher"]:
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
	for r in residents:
		var j: Node3D = null
		for b in buildings:
			if b.workers.has(r):
				j = b
		r.assign(j)
	_hand_out_bows()


## Vorrang: ein Arbeiter aus einem Gebäude ohne Vorrang (das unwichtigste zuerst, Küche und Backhaus zuletzt).
func _spare_worker() -> Node3D:
	var order := ["ashcatcher", "fisherhut", "cemetery", "outpost", "infirmary", "workshop", "herbgarden", "orchard",
			"tannery", "quarry", "sheepfold", "brewery", "sawmill", "charcoal", "mine", "smelter", "smithy", "gatherer",
			"woodcutter", "pigsty", "henhouse", "cattle", "farm", "bakery", "kitchen"]
	for kind in order:
		for b in buildings:
			if b.kind == kind and not b.priority and not b.workers.is_empty():
				var list: Array[Node3D] = b.workers.duplicate()
				var w: Node3D = list.pop_back()
				b.set_workers(list)
				return w
	return null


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
			if r.mood < Config.desert_mood and r.state == 0 and _rng.randf() < Config.desert_chance * (1.5 - r.loyalty / 100.0):
				remove_resident(r, "%s has left the fortress – the despair was too great." % r.res_name)
				mood_shock(-5.0)
				break


# --- Unterwegs (Ereignis „Suche nach Verwandten“) -----------------------------------

## Bewohner zieht los. Er kommt nach dt Sekunden zurück – vielleicht mit Begleitung, vielleicht nie.
func send_away(r: Node3D, seconds: float) -> void:
	var id: Dictionary = r.identity()
	away.append([id, seconds])
	remove_resident(r, "%s has set out into the darkness." % r.res_name, false, true)


func _away_step(dt: float) -> void:
	for a in away.duplicate():
		if a.size() <= 2:
			a[1] -= dt
			if a[1] > 0.0:
				continue
		if a.size() > 2:   # Tiersuche (59. Chat, Max): zur Abenddämmerung kommt er zurück, a[1] = Erfolgschance
			if phase() != "work":
				away.erase(a)
				_search_back(a[0], a[2], a[1])
			continue
		away.erase(a)
		var id: Dictionary = a[0]
		var roll := _rng.randf()
		if roll < 0.2:
			graves.append([id["name"], "%s never returned." % id["name"]])
			_update_graves()
			message.emit("%s has not returned …" % id["name"])
			mood_shock(-8.0)
			continue
		var r := _add_resident(Vector3(0, 0, -9.5), id)
		r.mood = minf(r.mood + 10.0, 100.0)
		if roll < 0.65:
			var kin := _add_resident(Vector3(0.8, 0, -9.5))
			bond(r, kin, "Sibling")
			message.emit("%s is back – and brings %s along!" % [r.res_name, kin.res_name])
			mood_shock(6.0)
		else:
			message.emit("%s returned alone." % r.res_name)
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
		g.position = Vector3(-13.6 + (i % 3) * 0.8, 0, -9.8 + (i / 3) * 0.9)   # 34. Chat: Randwabe links vom Tor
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
	return Vector3(-12.0 + (i % 3) * 0.9, 0, -7.6 + (i / 3) * 1.2)   # 34. Chat: Kern-Wabe links hinter dem Tor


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
	restless.erase(dead)
	_comfort("%s was buried – the funeral comforts everyone a little." % dead)


## Trauernde fassen sich etwas, alle schöpfen Mut (Trauerfeier, erlöster Wiedergänger).
func _comfort(text: String) -> void:
	for r in residents:
		if r.grief > 0.0:
			r.grief = maxf(r.grief - Config.burial_grief, 0.0)
		r.mood = minf(r.mood + Config.burial_mood, 100.0)
	message.emit(text)


## 16.12. (Max): Wer seit dem Vortag tot und noch nicht bestattet ist, steht heute Nacht draußen als Wiedergänger auf.
func _restless_rise() -> void:
	var sp := get_tree().get_first_node_in_group("spawner")
	for dead in restless.keys():
		if restless[dead] < day and sp:
			restless.erase(dead)
			burials.erase(dead)
			sp.spawn_restless(dead)
			message.emit("%s found no rest and walks outside." % dead)


## Ein Wiedergänger wurde erschlagen: er findet Ruhe, das Dorf fasst sich wie bei einer Trauerfeier.
func restless_rest(dead: String) -> void:
	_comfort("%s has found rest." % dead)


func update_graves() -> void:
	_update_graves()



# --- Werkzeuge -------------------------------------------------------------------

const TOOL_NAMES := {"wood": "Axe", "stone": "Pickaxe", "food": "Gathering Basket"}
const TOOL_VERBS := {"wood": "Chop wood", "stone": "Stone Knapping", "food": "Gather food"}


## Faktor auf die Abbau-Zeit (1 = ohne Werkzeug, kleiner = schneller).
func tool_factor(kind: String) -> float:
	return 1.0 / (1.0 + Config.tool_speed_per_level * tools.get(kind, 0)) / (1.25 if kind == "wood" and has_tech("double_axe") else 1.0)


# --- Sturmglocke (59. Chat, Vorbild Stadtglocke aus Age of Empires 2) ----------------------------------------
## Läutet man sie, gehen alle Bewohner heim wie zur Nachtruhe (resident._ph) und schießen aus den Häusern: jedes Haus
## schießt so oft, wie Bewohner darin sind. Entwarnung per Knopf oder von selbst am Morgen.
var bell_on := false
var _bell_cd := {}


func ring_bell(on: bool) -> void:
	bell_on = on
	_bell_cd.clear()
	Sfx.play("gate")
	message.emit("Alarm bell! Everyone into the houses – they shoot from the windows" if on else "All clear – back to work")


func _bell_step(dt: float) -> void:
	if not bell_on:
		return
	for h in huts:
		var inside: Array = h.residents.filter(func(r): return is_instance_valid(r) and not r.is_child() \
				and r.global_position.distance_to(h.global_position) < Config.bell_house_reach)
		if inside.is_empty():
			continue
		_bell_cd[h] = _bell_cd.get(h, 0.0) - dt
		if _bell_cd[h] > 0.0:
			continue
		var from: Vector3 = h.global_position + Vector3(0, 2.5, 0)
		var best: Node3D = null
		var best_d := shot_range(Config.resident_bow_range)
		for e in get_tree().get_nodes_in_group("enemies"):
			var d: float = from.distance_to(e.global_position)
			if e.is_alive() and d < best_d and Lights.can_see(e.global_position, from):
				best_d = d
				best = e
		if best == null:
			continue
		_bell_cd[h] = Config.resident_bow_interval / inside.size()
		shoot(inside[0], from, best, Config.resident_bow_damage)
		Sfx.play_at("shoot", from, -10.0)


# --- Techniken (59. Chat, Wunsch Max, Vorbild Age of Empires 2) -------------------------------------------
## Einmal kaufen, gilt dann fürs ganze Dorf. Gekauft im Gebäude-Menü des Gebäudes (ab der Stufe).
## [Name, Gebäude, ab Stufe, Kosten, Wirkung]
const TECHS := {
	"double_axe": ["Double Axe", "woodcutter", 1, {"holz": 12, "werkzeug": 1}, "Trees are felled 25 % faster"],
	"heavy_plough": ["Heavy Plow", "farm", 2, {"holz": 15, "eisen": 2}, "+1 grain per grid field and harvest"],
	"stonecraft": ["Masonry Craft", "quarry", 2, {"holz": 10, "werkzeug": 2}, "Quarry works 30 % faster"],
	"wheelbarrow": ["Wheelbarrow", "workshop", 1, {"holz": 20, "bretter": 4}, "Residents carry 50 % more and walk 10 % faster"],
	"fletching": ["Fletched Arrows", "workshop", 2, {"holz": 10, "eisen": 2}, "Residents, guards and patrols shoot 25 % farther"],
	"masonry": ["Stonework", "guardhouse", 1, {"stein": 20}, "Gate +30 % health"],
	"fire_arrows": ["Fire Arrows", "guardhouse", 2, {"holzkohle": 6, "eisen": 2}, "Archers on the walkway above the gate set enemies on fire"],
	"market": ["Market", "storehouse", 1, {"bretter": 10, "stoff": 4}, "The trader comes every 2 days, brings 4 offers and gives better rates"],
}
var techs := {}                    # gekaufte Techniken (Kennung -> true)


func has_tech(id: String) -> bool:
	return techs.has(id)


## Warum diese Technik gerade nicht geht ("" = kaufen geht).
func tech_blocker(id: String, b: Node3D) -> String:
	var t: Array = TECHS[id]
	if b.level < t[2]:
		return "from level %d" % t[2]
	return missing_text(t[3])


func buy_tech(id: String, b: Node3D) -> void:
	if techs.has(id) or tech_blocker(id, b) != "":
		return
	_pay(TECHS[id][3])
	techs[id] = true
	if id == "masonry":
		var g: Node3D = gate_node()
		g.hp = g.max_hp()
	message.emit("%s researched: %s" % [TECHS[id][0], TECHS[id][4]])


## Schubkarre: so viel trägt ein Bewohner auf einmal, so viel schneller geht er.
## Mit Gebäude b: hat es einen eigenen Karren (Gebäude-Menü), tragen seine Arbeiter Config.cart_factor-mal so viel.
func carry_load(b: Node3D = null) -> int:
	return roundi(Config.carrier_load * (1.5 if has_tech("wheelbarrow") else 1.0)
			* (Config.cart_factor if b != null and b.cart else 1.0))


## Karren fürs Gebäude anschaffen (Holz aus dem Lager).
func buy_cart(b: Node3D) -> void:
	if b.cart or spendable("wood") < Config.cart_wood or amount("eisen") < Config.cart_iron:
		return
	wood -= Config.cart_wood
	add_good("eisen", -Config.cart_iron)
	b.cart = true
	message.emit("%s now has a cart – the workers carry %d× as much" % [b.display_name(), roundi(Config.cart_factor)])


func walk_factor() -> float:
	return 1.1 if has_tech("wheelbarrow") else 1.0


func _workshop_level() -> int:
	return _level_of("workshop")


## Kann das Werkzeug verbessert werden? "" = ja, sonst der Grund.
func tool_blocker(kind: String) -> String:
	var lvl: int = tools.get(kind, 0)
	if lvl >= 3:
		return "highest level"
	if _workshop_level() <= lvl:
		return "needs Workshop level %d" % (lvl + 1)
	if spendable("wood") < Config.tool_cost_wood[lvl] or stone < Config.tool_cost_stone[lvl]:
		return "not enough wood/stone – %d wood stays for the fire" % Config.fire_wood_reserve
	return ""


func upgrade_tool(kind: String) -> bool:
	if tool_blocker(kind) != "":
		return false
	var lvl: int = tools[kind]
	wood -= Config.tool_cost_wood[lvl]
	stone -= Config.tool_cost_stone[lvl]
	tools[kind] = lvl + 1
	Sfx.play("gate", 0.0, 0.0)
	message.emit("%s level %d: %s goes faster" % [TOOL_NAMES[kind], lvl + 1, TOOL_VERBS[kind]])
	return true



# --- Belagerung: Bewohner auf den Schützensteg über dem Tor (37. Chat; 39. Chat: Wachturm im Dorf gestrichen) ---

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
	var posts := nest_posts()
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

## "work" (Arbeitszeit), "free" (Freizeit) oder "night" (Nachtruhe). shift: eigener Tagesablauf eines Bewohners
## (resident.shift(), 52. Chat: etwas früher/später, Nachtschicht), sonst der des Dorfs.
func phase(shift := 0.0) -> String:
	var k := fposmod(day_time - shift, Config.day_length) / Config.day_length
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
## Morgendämmerung zu Beginn der Arbeitszeit, Abenddämmerung über die ersten 30 s der Freizeit (Config.dusk_share).
func night() -> float:
	var k := fposmod(day_time + _tick, Config.day_length) / Config.day_length
	if k < Config.dawn_share:
		return 1.0 - smoothstep(0.0, Config.dawn_share, k)
	if k < Config.work_share:
		return 0.0
	return smoothstep(Config.work_share, Config.work_share + Config.dusk_share, k)


func phase_name() -> String:
	return {"work": "Work time", "free": "Free time", "night": "Night's rest"}[phase()]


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
				bell_on = false
				message.emit("Day %d – it's getting light, to work" % day)
				Sfx.play("rooster", 0.0, 0.05)   # 25. Chat
				trader.morning(day)
				relics.morning()
				_morning_searches()
				get_tree().call_group("save", "morning_save")   # 44. Chat (Max): jeden Morgen nach der Belagerung speichern
			"free":
				message.emit("End of work – dusk falls")
				trader.evening()
			"night":
				message.emit("Night's rest – the darkness grows stronger")
				_restless_rise()
				_night_births()
				_night_breeding()


# --- Freizeit-Pflicht (19.12., Max: „Feuer und Nahrung im Blick haben und sich drum kümmern, wenn es knapp wird“) ---

## 19.12.: Was das Dorf den Hüter gerade fragt ({} = nichts) – für ui/request_card.gd (läuft ohne Pause weiter).
## Vorschläge des Rats trägt der Vorsteher vor, wenn der Held im Dorf ist (pleas.gd).
func current_request() -> Dictionary:
	return pleas.request()


## Sieht r, dass Feuer oder Essen knapp werden, und hilft er? [Tätigkeit, Dringlichkeit 0–1, Gedanke] oder [].
## Wie früh er es merkt, hängt an der Klugheit: 1 nie, 2 erst wenn es brennt, 3 wenn es heute knapp wird, 4–5 Tage
## voraus (Bilanz aus dem Dorfgedächtnis). Müde (Energie < Config.duty_min_energy) und Kinder nie; höchstens
## Config.duty_helpers der Bewohner je Pflicht. Nachts nur Holz, und nur im Hain.
func duty_for(r: Node3D) -> Array:
	if r.is_child() or r.energy < Config.duty_min_energy or r.porter or r.wits <= 1:
		return []
	var cap := maxi(2, int(residents.size() * Config.duty_helpers))
	var w: int = r.wits
	# Holz: brennt das Feuer bis zum Morgen (+ Rand)? Kluge rechnen einen halben bzw. ganzen Tag weiter.
	var need := Config.day_length - day_time + Config.duty_fire_margin
	var thr: float = need * [0.0, 0.6, 1.0, 1.0, 1.0][w - 1] + Config.day_length * [0.0, 0.0, 0.0, 0.5, 1.0][w - 1]
	var left := wood_seconds_left()
	if left < thr and _on_duty("duty_wood") < cap and duty_zone("wood", r) != "":
		return ["duty_wood", clampf(1.3 - left / thr, 0.0, 1.0),
				"The fire won't last the night. I'll fetch wood." if left < need
				else "The woodpile shrinks faster than it grows. Better now than in the dark."]
	if r._ph() == "night" or _on_duty("duty_cook") + _on_duty("duty_food") >= cap:
		return []
	# Essen: reicht es noch Config.duty_food_days (Kluge: länger, wenn mehr hinaus- als hereinkommt)?
	var days := food_days()
	var dthr: float = Config.duty_food_days * [0.0, 0.5, 1.0, 1.0, 1.0][w - 1]
	if w >= 4 and ledger.ready() and ledger.net("food") < 0.0:
		dthr += w - 2.0
	if days >= dthr:
		return []
	var u := clampf(1.3 - days / dthr, 0.0, 1.0)
	var soon := "" if days < Config.duty_food_days else "The stores won't last much longer. "
	if amount("getreide") >= 1.0:
		return ["duty_cook", u, soon + "There's grain in the stores and nothing in the pot. I'll cook."]
	if duty_zone("food", r) != "":
		return ["duty_food", u, soon + "The stores are thin. I'll gather what the land still gives."]
	return []


## Wo holt r in der Freizeit Holz bzw. Essen? Nachts nur im Hain hinter dem Lager.
func duty_zone(kind: String, r: Node3D) -> String:
	if r._ph() == "night":
		return "hain" if zone_has("hain", kind, r) else ""
	return nearest_zone_with(kind, r.global_position)


func _on_duty(act: String) -> int:
	return residents.filter(func(x): return x._act == act and x.state == ResidentScript.State.LIFE).size()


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
				kill_resident("%s has starved.", r)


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
			add_good(g, -lost)
			_spoiled += lost
	for g in ["stoff", "leder"]:
		var per: float = Config.cloth_per_resident if g == "stoff" else Config.leather_per_resident
		var need := residents.size() * per * f
		if amount(g) >= need and need > 0.0:
			add_good(g, -need)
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
		return "Upgrade the campfire to a Feast Ground first."
	if feast_planned:
		return "The feast is set – it will be celebrated in the next free time."
	if feast_cool > 0.0:
		return "The last feast was only recently (again in %.1f days)." % (feast_cool / Config.day_length)
	if food_total() - amount("bier") < Config.feast_food:
		return "Not enough food: %d food needed (not counting ale)." % Config.feast_food
	if amount("bier") < Config.feast_beer:
		return "Not enough ale: %d needed." % Config.feast_beer
	return ""


func plan_feast() -> bool:
	if feast_blocker() != "":
		return false
	feast_planned = true
	message.emit("Village feast set – in the next free time there'll be a celebration at the Feast Ground!")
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
		message.emit("The village feast is off – there's not enough food or ale (or there's a siege).")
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
	message.emit("Village feast! Everyone celebrates at the Feast Ground – mood +%d for %s days." % [int(Config.feast_mood),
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


## Stimmung durch das Kloster (höchste Stufe zählt; 59. Chat: + Reliquien).
## Höchste Stufe eines fertigen Holzaltars (0 = keiner).
func altar_level() -> int:
	var l := 0
	for b in buildings:
		if b.kind == "altar" and b.built:
			l = maxi(l, b.level)
	return l


func church_mood() -> float:
	var l := 0
	for b in buildings:
		if b.kind == "church" and b.built:
			l = maxi(l, b.level)
	return 0.0 if l == 0 else Config.church_mood + 2.0 * (l - 1) + Config.relic_mood * relics.kept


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
		m += 6.0 + (Config.timber_mood if r.house.fine else 0.0)   # Fachwerk: warm, trocken, sicher
	elif day > 1:
		m -= 4.0
	if r.bond_kind == "Partner":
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
## Wohnwabe (34. Chat): fehlende Häuser im Kreis um den Brunnen anlegen, ab Stufe Config.house_fine_level Fachwerk.
func add_homes(b: Node3D) -> void:
	var mine := huts.filter(func(h): return h.get_meta("wabe", null) == b)
	for i in range(mine.size(), b.house_count()):
		var h := Node3D.new()
		h.set_script(HutScript)
		var p: Vector3 = b.home_spot(i)
		h.face = (b.global_position - p).normalized()
		h.fine = b.level >= Config.house_fine_level
		h.set_meta("wabe", b)
		add_child(h)
		h.global_position = p
		huts.append(h)
		mine.append(h)
	for h in mine:
		h.set_fine(b.level >= Config.house_fine_level)
	_update_solid()
	_fill_homes()


## Wer noch kein Haus hat, zieht in ein Haus mit freiem Platz – Paare zusammen (wenn beide Platz finden), dann die
## übrigen. Leben in einem Haus nur noch Kinder, kümmern sich die Neuen um sie.
func _fill_homes() -> void:
	for x in residents:
		if x.house != null or x.is_child() or not x.is_alive():
			continue
		var p: Node3D = find_resident(x.bond_name) if x.bond_kind == "Partner" else null
		var need := 2 if p != null and p.house == null and not p.is_child() else 1
		var best: Node3D = null
		for h in huts:
			if Config.hut_places - h.adults() < need:
				continue
			if p != null and p.house == h:
				best = h
				break
			if best == null or h.adults() > best.adults():
				best = h                 # lieber zu anderen dazu als allein in ein leeres Haus
		if best == null and p != null and p.house != null and Config.hut_places - p.house.adults() >= 1:
			best = p.house               # zum Partner
		if best == null:
			continue
		var kids: int = best.residents.size() - best.adults()
		_move_into(x, best)
		var with := ""
		if need == 2:
			_move_into(p, best)
			with = " and " + p.res_name
		message.emit("%s%s move into a house%s." % [x.res_name, with, " and look after the children" if kids > 0 and best.adults() <= need else ""] if need == 2
				else "%s moves into a house%s." % [x.res_name, " and looks after the children" if kids > 0 and best.adults() <= 1 else ""])
		Sfx.play_at("gate", best.global_position, -4.0, 0.0)


func _move_into(r: Node3D, h: Node3D) -> void:
	r.house = h
	h.move_in(r)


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
	if r.is_child() or r.bond_kind == "Partner" or r.mood < 40.0:
		return
	for o in residents:
		if o == r or o.state != 9 or o._act != "social" or o.is_child() or o.bond_kind == "Partner":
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
			bond(r, o, "Partner")
			message.emit("%s and %s are now a couple." % [r.res_name, o.res_name])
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


## Nachts: Paare mit eigenem Haus bekommen manchmal ein Kind (wenn Platz ist und das Essen reicht).
func _night_births() -> void:
	var done := {}
	for r in residents.duplicate():
		if r.bond_kind != "Partner" or r.house == null or r.is_child() or done.has(r):
			continue
		var p := find_resident(r.bond_name)
		if p == null or p.house != r.house:
			continue
		done[p] = true
		done[r] = true
		# 19.12. (Dorf-Simulation: Boom 31 → 95): ein Kind braucht einen freien Wohnplatz und mehr Essen herein als hinaus
		if not has_room() or not ledger.ready() or ledger.net("food") <= 0.0:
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
		id["wits"] = clampi(roundi((r.wits + p.wits) / 2.0) + _rng.randi_range(-1, 1), 1, 5)   # 19.12.: Klugheit wird vererbt
		var c := _add_resident(r.house.bed_pos(), id)
		c.house = r.house
		r.house.move_in(c)
		Sfx.play_at("levelup", r.house.global_position, -6.0, 0.0)
		message.emit("%s and %s have had a child: %s" % [r.res_name, p.res_name, c.res_name])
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
	l.text = "Training Ground"
	l.position.y = 2.1
	post.add_child(l)



# --- Essen: Wirtshaus oder Lager (v0.4) ---------------------------------------------------

func tavern_level() -> int:
	for b in buildings:
		if b.is_inn():
			return b.inn_level()
	return 0


## Wo isst man? Im Wirtshaus, sonst am Lager (Vorratslager, ohne das am Feuer). {"pos", "tavern": Stufe}
## r: wer essen geht – im Wirtshaus bekommt er einen Platz am Tisch („seat“, „face“), solange einer frei ist.
func eat_place(r: Node3D = null) -> Dictionary:
	for b in buildings:
		if b.is_inn() and r:
			var i: int = b.take_seat(r)
			if i >= 0:
				return {"pos": b.seats[i][0], "tavern": b.inn_level(), "seat": b, "face": b.seats[i][1],
						"mood": b.helper("mood")}
		if b.is_inn():
			return {"pos": b.work_spot() + Vector3(_rng.randf_range(-0.8, 0.8), 0, _rng.randf_range(-0.8, 0.8)),
					"tavern": b.inn_level(), "mood": b.helper("mood")}
	for b in buildings:
		if b.kind == "storehouse" and b.built:
			return {"pos": b.work_spot() + Vector3(_rng.randf_range(-0.6, 0.6), 0, _rng.randf_range(-0.6, 0.6)), "tavern": 0}
	var a := _rng.randf() * TAU
	return {"pos": FIRE_POS + Vector3(cos(a), 0, sin(a)) * 2.6, "tavern": 0}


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

## Wohnplätze (fünfzehnter Chat, ersetzen die Höchstzahl je Ausbaustufe): am Lagerfeuer und in den Häusern der
## Wohnwaben (je Config.hut_places). Seit 19.12. brauchen auch Kinder einen Platz. Überlebende und Kinder kommen nur,
## wenn ein Platz frei ist; die Trupps kommen trotzdem. Dazu eine Sicherheitsgrenze für die Leistung am Handy (Config.residents_max).
func places() -> int:
	return Config.fire_places + huts.size() * Config.hut_places   # 34. Chat: Häuser der Wohnwaben


## Anzeige oben „Pop 12/16“.
func residents_cap() -> int:
	return mini(places(), Config.residents_max)


## Ist noch ein Wohnplatz frei (Überlebender, Fremder, Kind)?
func has_room() -> bool:
	return residents.size() < residents_cap()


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
	for group in UNLOCKS.get(kind, []) + _cost_needs(kind):
		var ok := false
		for k in group:
			if _has_built(k):
				ok = true
				break
		var t := " or ".join(group.map(func(k): return BuildingScript.NAMES.get(k, k)))
		if not ok and not out.has(t):   # Freischaltung und Baukosten nennen oft dasselbe Gebäude
			out.append(t)
	return out


## 16.12. (Max): Für jede Ware der Baukosten muss das Gebäude stehen, das sie herstellt (Bretter → Zimmerei,
## Stein → Steinbruch, Stoff → Schafstall …). Holz nicht: das braucht jedes Gebäude, es kommt mit der Vorhut.
static func _cost_needs(kind: String) -> Array:
	var out := []
	for g in BuildingScript.kind_cost(kind):
		if g == "holz":
			continue
		var makers: Array = (BUILD_KINDS + BuildingScript.STALLS + ["smithy"]).filter(func(k): return k != kind and BuildingScript.kind_outputs(k).has(g))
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
				fresh.append(BuildingScript.NAMES.get(kind, kind) + CONVERT_HINT.get(kind, ""))
	for id in Goods.DEFS:
		if not seen_goods.has(id) and amount(id) >= 1.0:
			seen_goods[id] = true
	if not _unlock_init:
		_unlock_init = true
		return
	if not fresh.is_empty():
		Sfx.play_at("gate", Vector3.ZERO, 0.0, 0.0)
		message.emit("Now buildable: %s" % ", ".join(fresh))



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
	for k in Run.troop_people(i, int(t["people"])):   # 16.12.: Herkunft
		var id := new_identity()
		if k < int(t["children"]):
			id["age"] = 0.0   # ein Kind
		var r := _add_resident(Vector3(-1.5 + k * 1.0, 0, -9.0 + (k % 2) * 0.6), id)
		names.append(r.res_name)
	var parts := []
	for g in t["goods"]:
		var n := Run.troop_good(g, float(t["goods"][g]))
		if n >= 1.0:
			add_good(g, n)
			parts.append("%d %s" % [n, Goods.name_of(g)])
	_assign_jobs()
	Sfx.play_at("gate", Vector3(0, 0, -9.5), 0.0, 0.0)
	message.emit("Wave %d (%s) has arrived: %s" % [i + 1, t["name"], ", ".join(names)])
	if not parts.is_empty():
		message.emit("Brought along: " + ", ".join(parts))
	var an: Dictionary = t.get("animals", {}).duplicate()
	var extra := Run.troop_animals(i)
	for sp in extra:
		an[sp] = an.get(sp, 0) + extra[sp]
	if not an.is_empty():
		var ap := []
		for sp in an:
			herd[sp] = herd.get(sp, 0) + int(an[sp])
			ap.append("%d %s" % [an[sp], animal_name(sp, an[sp])])
		house_animals()
		message.emit("Animals: %s – without a stall they graze in the grove (Build → level 3: stalls)." % ", ".join(ap))
	if troops_arrived >= TROOPS.size():
		message.emit("The caravan is complete.")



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
	if not sheep_came and _has_built("sheepfold"):
		# Etappe 9: Kein Trupp hat Schafe – ein Hirte hört vom Lager und bringt seine Herde
		sheep_came = true
		herd["schaf"] = herd.get("schaf", 0) + Config.sheep_arrive
		message.emit("A shepherd has heard of the sheepfold and brings %d sheep through the gate." % Config.sheep_arrive)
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
	add_good("fleisch", meat)
	add_good("haeute", hides_of(sp))
	house_animals()
	message.emit("%s slaughtered: +%d meat (%d %s left)" % [animal_name(sp), meat, herd[sp], animal_name(sp, herd[sp])])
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
	for b in buildings:
		if b.kind == stall and b.built:
			for w in b.workers:
				if is_instance_valid(w) and residents.has(w):
					return w
	for r in residents:
		if r.job == null and not r.is_child():
			return r
	return null


## Warum gerade keiner suchen kann ("" = es geht).
func search_blocked(stall: String) -> String:
	if not _has_built(stall):
		return "no stall"
	if searching(stall) != "":
		return "%s is already searching" % searching(stall)
	if phase() != "work":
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
	remove_resident(r, "%s sets out to search for %s." % [r.res_name, SEARCH_NAMES[stall]], false, true)
	_assign_jobs()


## Max (16.12.): Hat ein Stall zwei Arbeiter, zieht der zweite jeden Morgen von selbst los – außer der Stall ist voll.
func _morning_searches() -> void:
	for b in buildings:
		if SEARCH_NAMES.has(b.kind) and b.built and b.workers.size() > 1 and b.animal_count() < b.stall_room():
			var w: Node3D = b.workers[1]
			if is_instance_valid(w) and residents.has(w):
				send_search(b.kind, w)


## Je früher am Tag er loszieht, desto eher findet er Tiere: Anteil der übrigen Arbeitszeit (59. Chat, Max).
func search_chance() -> float:
	var k := fposmod(day_time, Config.day_length) / Config.day_length
	return clampf(1.0 - k / Config.work_share, Config.animal_search_min, 1.0)


func _search_back(id: Dictionary, stall: String, chance: float) -> void:
	var r := _add_resident(Vector3(0, 0, -9.5), id)
	_assign_jobs()
	var f: Array = SEARCH_FINDS[stall]
	if _rng.randf() >= chance:
		message.emit("%s is back, but found no %s." % [r.res_name, SEARCH_NAMES[stall]])
		return
	var sp: String = f[0]
	if sp == "rind":
		sp = "kuh" if herd.get("kuh", 0) == 0 or _rng.randf() < 0.5 else "ochse"
	var n := _rng.randi_range(f[1], f[2])
	herd[sp] = herd.get(sp, 0) + n
	house_animals()
	Sfx.play_at("gate", Vector3(0, 0, -9.5), 0.0, 0.0)
	message.emit("%s is back and brings %d %s!" % [r.res_name, n, animal_name(sp, n)])


## Lager-Menü: das letzte Zuchtpaar bleibt (Rinder: 1 Kuh + 1 Ochse, sonst 2 Tiere).
func can_slaughter(sp: String) -> bool:
	return herd.get(sp, 0) > (1 if sp == "kuh" or sp == "ochse" else 2)


## Nachts: satte Tiere im Stall bekommen manchmal Nachwuchs (Hühner nur, wenn Platz ist).
func _night_breeding() -> void:
	var born := []
	for b in buildings:
		if not b.is_stall() or not b.built or not b.fed or not b.breed:
			continue
		# 41. Chat (Max): auch volle Ställe bekommen Junge – der Stall schlachtet sie (Fleisch, Häute). Hühner nicht
		# (werden nie geschlachtet), und nur, solange kein überzähliges Tier mehr auf den Schlachter wartet.
		if b.keep_room() <= b.animal_count() and (b.kind == "henhouse" or butcher_pick(b.kind) != ""):
			continue
		var a: Dictionary = b.animals
		match b.kind:
			"cattle":
				if a.get("kuh", 0) >= 1 and a.get("ochse", 0) >= 1 and _rng.randf() < Config.breed_cattle_chance:
					var sp := "kuh" if _rng.randf() < 0.5 else "ochse"
					herd[sp] = herd.get(sp, 0) + 1
					born.append("a calf (%s)" % animal_name(sp))
			"pigsty":
				if a.get("schwein", 0) >= 2 and _rng.randf() < Config.breed_pig_chance:
					herd["schwein"] = herd.get("schwein", 0) + 1
					born.append("a piglet")
			"henhouse":
				if a.get("huhn", 0) >= 2 and _rng.randf() < Config.breed_hen_chance:
					herd["huhn"] = herd.get("huhn", 0) + 1
					born.append("a chick")
			"sheepfold":
				if a.get("schaf", 0) >= 2 and _rng.randf() < Config.breed_sheep_chance:
					herd["schaf"] = herd.get("schaf", 0) + 1
					born.append("a lamb")
	if not born.is_empty():
		house_animals()
		message.emit("New young in the stall: " + ", ".join(born))
