## Die Festung: Holz (im Feuer und für Gebäude), Nahrung, Bewohner, Gebäude.
## Läuft ständig weiter – auch während der Hüter draußen ist.
## advance(dt) wird jede Sekunde aufgerufen und beim Tod des Hüters mit 60 s ("Zeitsprung").
## v0.3: Bewohner haben Namen, Eigenschaften und Stimmung. Die Stimmung strebt einem Zielwert zu
## (satt? Feuer sicher? Prediger? Wahn des Hüters?), Schocks (Tod, Tor gefallen, Belagerung gehalten)
## verschieben sie sofort. Tote bekommen ein Grab an der Westmauer.
class_name Fortress
extends Node3D

signal fire_out
signal resident_died(reason: String)
signal message(text: String)

const StockpileScript := preload("res://scripts/fortress/stockpile.gd")
const TraderScript := preload("res://scripts/fortress/trader.gd")
const RelicsScript := preload("res://scripts/fortress/relics.gd")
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
var stockpile: Node3D              # der Lagerplatz (Etappe 3)
var fire: Node3D                   # das Lagerfeuer (fire.gd meldet sich selbst)
var trader: Node3D                 # der Händler (59. Chat), steht neben dem Lagerplatz, wenn er da ist
var relics: Node3D                 # Reliquien draußen / im Kloster (59. Chat)
var council: Node                  # 19.12.: Dorfrat (council.gd)
var hearth := HearthRunes.new()    # 31.12.: Glutrunen am Dorffeuer (hearth_runes.gd)
var pleas: Node                    # 19.12.: Bitten an den Hüter (pleas.gd)
## Teilsysteme (20.12. aus dieser Datei ausgelagert, je eigene Datei in scripts/fortress/):
var transport := Transport.new(self)        # Lagerplatz-Raum, Transportaufträge, wer trägt, Träger des Helden
var construction := Construction.new(self)  # Ausbau, Baugebiet, Bauplatz prüfen, Baustellen, Umbau
var labor := Labor.new(self)                # Arbeit verteilen, Fundzonen, Freizeit-Pflicht, Eile
var life := VillageLife.new(self)           # Stimmung, Gräber, Fest, Mahlzeiten, Häuser, Paare, Kinder
var growth := Growth.new(self)              # Gebäude freischalten, Trupps der Karawane
var defense := Defense.new(self)            # Pfeile, Bögen, Tor ausbauen, Steg, Wachen, Sturmglocke, Belagerung
var musings := Musings.new(self)            # 30.12.: Sprüche über den Köpfen
var crafting := Crafting.new(self)          # Werkzeug, Ausrüstung bestellen, Techniken, Karren
var livestock := Livestock.new(self)        # Vieh, Ställe, Schlachten, Tiersuche
var mule: PackMule                 # Packtier des Helden (26.12.) oder null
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
var _smart_t := 0.0
var residents: Array[Node3D] = []
var buildings: Array[Node3D] = []

var _burn_acc := 0.0
var _eat_acc := 0.0
var _starve_acc := 0.0
var _survivor_acc := 0.0
var _tick := 0.0
var _fire_dead := false
var day := 1                       # Tag (v0.4)
var seen_goods := {}                # Waren, die es schon einmal gab (Lager-Anzeige zeigt sie dann immer)
var clothed := {"stoff": false, "leder": false}   # Etappe 9: genug Stoff/Leder für Kleidung und Schuhe?
var day_time := 0.0                # s seit Tagesbeginn
var huts: Array = []               # Bauplätze/Häuser der Bewohner
var _last_phase := "work"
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
	add_child(hearth)
	_rng.randomize()
	paths = PathsScript.new()       # Wege im Dorf (34. Chat: auf den Wabenkanten)
	paths.name = "Paths"
	add_child(paths)
	paths.setup(self)
	construction.lanes.lay()
	paths_out = PathsScript.new()
	paths_out.name = "PathsOutside"
	add_child(paths_out)
	paths_out.setup(self, true)
	life._make_training_post()
	get_parent().add_child.call_deferred(defense._nest)   # Schützensteg, Weltkoordinaten (die Festung steht im Ursprung)
	livestock._loose_herd = Livestock.AnimalsScript.new()
	add_child(livestock._loose_herd)
	livestock._loose_herd.position = Livestock.PASTURE_POS
	livestock._loose_herd.area = Rect2(-3.5, -2.0, 7.0, 4.0)
	for i in Config.residents_start:
		var a := TAU * i / Config.residents_start
		_add_resident(FIRE_POS + Vector3(cos(a), 0, sin(a)) * 3.5)
	# mindestens einer der Ersten ist klug genug für den Dorfrat (council.gd)
	if not residents.any(func(r): return r.wits >= Config.council_wits):
		residents[0].wits = Config.council_wits
	# zwei Paare/Geschwister am Start
	for k in mini(2, residents.size() / 2):
		bond(residents[k * 2], residents[k * 2 + 1], "Sibling" if k == 0 else "Partner")
	labor._assign_jobs()


## Neuer Bewohner. identity = gespeicherte/vorgegebene Daten, sonst wird gewürfelt.
func _add_resident(pos: Vector3, identity := {}) -> Node3D:
	var r := Node3D.new()
	r.set_script(Resident)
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
	for a in livestock.away:
		taken.append(a[0].get("name", ""))
	taken.append_array(life.graves.map(func(g): return g[0]))   # um die Toten trauern andere noch
	var t: Array = ResidentData.roll_traits(_rng)
	for e in extra_traits:
		if not t.has(e):
			t.append(e)
	return {"name": ResidentData.pick_name(_rng, taken), "traits": t}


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


## Etwas trifft alle: Freude, z. B. +10 nach einer gehaltenen Belagerung (what: daran gewöhnt man sich), oder ein Schreck.
func mood_shock(amount: float, what := "") -> void:
	for r in residents:
		if amount > 0.0:
			r.mind.joy(amount, what)
		else:
			r.mind.fear(-amount)


func under_siege() -> bool:
	var sg := get_tree().get_first_node_in_group("siege")
	return sg != null and sg.active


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
			"heilkraeuter": float(Config.herbs_start), "talg": float(Config.tallow_start),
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


func wood_cap() -> int:
	return Config.wood_cap + Config.storehouse_bonus * _levels_sum("storehouse")


func stone_cap() -> int:
	return Config.stone_cap + Config.storehouse_bonus * _levels_sum("storehouse")


func food_cap() -> int:
	return Config.food_cap + Config.storehouse_bonus * _levels_sum("storehouse")


## Bretter, Eisen, Stoff … (Transport.WARES), je Ware.
func good_cap() -> int:
	return Config.good_cap + Config.storehouse_bonus * _levels_sum("storehouse")


## Getreide: so viel passt ins Lager, jedes Vorratslager gibt mehr Platz (28. Chat: Kornspeicher entfernt).
func grain_cap() -> int:
	return Config.grain_cap + Config.granary_bonus * _levels_sum("storehouse")


## Stufe und Ausbauten dieser Gebäudeart (0 = steht nicht).
func _levels_sum(kind: String) -> int:
	var n := 0
	for b in buildings:
		if b.kind == kind:
			n += b.levels()
	return n


## Stufe des (ersten) Gebäudes dieser Art (0 = nicht gebaut).
func _level_of(kind: String) -> int:
	for b in buildings:
		if b.kind == kind and b.built:
			return b.level
	return 0


## Das Feuer geht aus – kein Holz mehr oder ausgetreten (fire.gd). Damit endet der Lauf.
func quench() -> void:
	if not _fire_dead:
		_fire_dead = true
		fire_out.emit()


func is_fire_burning() -> bool:
	return not _fire_dead


## Wie lange reicht das Holz noch (Sekunden, genau – das angebrannte Scheit zählt mit)?
func wood_seconds_left() -> float:
	return maxf(wood * Config.fire_seconds_per_wood - _burn_acc, 0.0) / maxf(fire_burn_factor(), 0.01)


## Feuerhüter sparen Holz.
func fire_burn_factor() -> float:
	return (0.9 if trait_count("feuerhueter") > 0 else 1.0) * hearth.wood_use()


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
			have -= transport._pending_pickup(g)
			for s in buildings:
				have -= s.site_missing(g)
		if have < c[g]:
			out[g] = ceili(c[g] - have)
	return out


## „Missing: 4 Planks, 2 Stone“ ("" = alles da)
func missing_text(c: Dictionary, sites := false) -> String:
	var m := cost_missing(c, sites)
	return "" if m.is_empty() else "Missing: " + BuildingData.cost_text(m)


var _chatter_t := 10.0


## 22. Chat (Klänge): In der Freizeit unterhalten sich Bewohner, die beisammen stehen – Gemurmel, ab und zu Lachen.
func _chatter_step(dt: float) -> void:
	_chatter_t -= dt
	if _chatter_t > 0.0:
		return
	_chatter_t = randf_range(9.0, 18.0)
	if phase() == "night":
		return
	var cands := residents.filter(func(r): return is_instance_valid(r) and r.state == Resident.State.LIFE \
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
	if cam and construction.placing == "":
		var mp := get_viewport().get_mouse_position()
		var o := to_local(cam.project_ray_origin(mp))
		var d := global_transform.basis.inverse() * cam.project_ray_normal(mp)
		if d.y < -0.001:
			for y in [3.0, 1.5, 0.0]:
				var p: Vector3 = o + d * ((y - o.y) / d.y)
				for b in construction.parts():
					var r: Array = b.rect()
					if p.x >= r[0] and p.x <= r[2] and p.z >= r[1] and p.z <= r[3]:
						hit = b.main if b is Wing else b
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
	construction._update_solid()
	for h in huts:
		h.grow_garden(dt)                # Gemüse in den eigenen Gärten wächst
	for b in buildings:
		if b.is_field():
			b.farming.grow(dt)                   # Getreide wächst auch nachts
		if b.is_stall():
			b.farming.stall_tick(dt)             # Tiere geben rund um die Uhr
		if b.shade <= 0.0 and not b.workers.any(func(w): return is_instance_valid(w) and w.on_shift()):
			continue
		# Gebäude arbeiten nur, solange jemand Arbeitszeit hat (52. Chat: jeder nach seinem Tagesablauf, Nachtschicht),
		# dafür entsprechend schneller – pro Tag liefern sie so viel wie früher
		var bdt: float = dt / Config.work_share * crafting.tool_speed()   # ohne Werkzeug arbeitet es sich langsamer
		var out: Dictionary = b.advance(bdt)   # Hergestelltes liegt am Gebäude, ein Arbeiter bringt es zum Lagerplatz
		crafting.wear_tools(out["made"])
		if out.get("arrows", 0) > 0:
			add_good("pfeile", out["arrows"])   # der Bogner legt die Pfeile gleich ins Lager
		if out.get("bows", 0) > 0:
			bows += out["bows"]
			defense._bowyer_call(b)
			var got := defense._hand_out_bows()
			for r in got:
				if Sfx.audible(r.global_position):
					message.emit("%s picks up the new bow." % r.res_name)
	_chatter_step(dt)
	# Tragen: Waren zwischen Gebäuden und Lagerplatz bewegen
	_transport_t += dt
	if _transport_t >= 1.0:
		_transport_t = 0.0
		transport._transport_step()
	# schlaue Bewohner: ruhende Gebäude, freie Bewohner helfen, wo das Lager etwas braucht
	_smart_t += dt
	if _smart_t >= Config.smart_interval:
		_smart_t = 0.0
		var changed := false
		for b in buildings:
			if b.built and b.update_need(self):
				changed = true
		if changed:
			labor._assign_jobs()
		labor._auto_jobs()
		livestock.house_animals()
		livestock.pair_searches()
		growth._unlock_step()
		life._fill_homes()
	_clock_step(dt)
	ledger.step(dt)
	council.step(dt)
	pleas.step(dt)
	hearth.step(dt)
	musings.step(dt)
	_needs_step(dt)
	_goods_step(dt)
	life._mood_step(dt)
	# Feuer verbrennt Holz (Feuerhüter sparen etwas)
	_burn_acc += dt * fire_burn_factor()
	while _burn_acc >= Config.fire_seconds_per_wood:
		_burn_acc -= Config.fire_seconds_per_wood
		wood -= 1.0
	if wood <= 0.0:
		wood = 0.0
		quench()
		return
	# Essen: jeder Bewohner isst selbst (am Feuer oder zu Hause), siehe resident.gd – Hunger in _needs_step
	# Überlebende finden das Licht
	_survivor_acc += dt * (1.0 + Config.survivor_inn_bonus * life.tavern_level())   # ein Wirtshaus spricht sich herum
	while _survivor_acc >= Config.survivor_interval:
		_survivor_acc -= Config.survivor_interval
		if has_room() and food >= Config.survivor_min_food:   # jetzt auch schon vor den Trupps
			var nr := _add_resident(Vector3(0, 0, -9.5))   # kommt durchs Tor herein
			labor._assign_jobs()
			Sfx.play_at("pickup", Vector3(0, 0, -9.5), 0.0, 0.0)
			message.emit("%s found the light (+1 resident)" % nr.title())
			hearth.fire("docht", nr.global_position)
	# Tiersuche: zurückkehren
	livestock._away_step(dt)
	defense._bell_step(dt)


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
	if way("infirmary_a") and way("infirmary_a").staff.take_in(victim):
		return   # Mercy Ward: überlebt schwer verletzt
	Run.count("dead")   # 19.12. Ahnengruft
	Chronicle.fell(victim, day, musings.place_at(victim.global_position), "hunger" if "starved" in reason else "slain")
	if "%s" in reason:
		reason = reason % victim.res_name
	else:
		reason = "%s – %s" % [reason, victim.res_name]
	life.graves.append([victim.res_name, reason])
	life.burials.append(victim.res_name)   # 21. Chat: der Totengräber bestattet sie (Trauerfeier)
	life.restless[victim.res_name] = day
	if life.burials.size() > 6:
		life.burials.pop_front()
	life._update_graves()
	if way("infirmary_b") and not victim.is_child():   # House of the Risen: steht sofort auf und kämpft bis zum Morgen
		life.burials.erase(victim.res_name)
		life.restless.erase(victim.res_name)
		get_tree().get_first_node_in_group("spawner").raise(victim.res_name, victim.global_position)
	remove_resident(victim, reason, true)


## Bewohner verlässt die Festung (tot, verbannt, fortgegangen). death = trauern die anderen?
func remove_resident(victim: Node3D, reason: String, death := false, keep_bond := false) -> void:
	if not residents.has(victim):
		return
	victim.haul.drop_carry(death)   # Reservierungen freigeben; was er trug, landet im Lager (stirbt er, ist es weg)
	if death:
		victim.body.wgear_drop()        # 15. Chat: Ausrüstung bleibt zum Teil liegen
	else:
		victim.body.wgear_return()
	if death:
		for r in residents:
			if r == victim:
				continue
			r.mind.fear(Config.mood_on_death * (Config.risen_grief if way("infirmary_b") else 1.0))
			r.mind.mourn(victim, life.close_to(r, victim))
			if r.bond_name == victim.res_name:
				r.grief = Config.grief_time
				r.mourns = victim.res_name   # für den Grabbesuch (Friedhof)
				r.mind.hurt(20.0)
				r.mind.fear(10.0)
				message.emit("%s mourns %s." % [r.res_name, victim.res_name])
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
	labor._assign_jobs()
	if death:
		resident_died.emit(reason)
	message.emit(reason)


## Vierte Stufe (26.12.): Gebäude auf diesem Weg ("altar_a" …) oder null.
var ways := {}

func way(id: String) -> Building:
	return ways.get(id)


func add_mule(pos: Vector3) -> void:
	mule = PackMule.new()
	mule.fort = self
	add_child(mule)
	mule.global_position = pos


## Lager in der Nähe von p (26.12., Max: kurze Wege): der Lagerplatz oder ein Vorratslager. Der Vorrat ist überall
## derselbe, nur der Weg wird kürzer.
func store_near(p: Vector3) -> Node3D:
	var best := stockpile
	for b in buildings:
		if b.built and b.kind == "storehouse" and _flat_sq(b.global_position, p) < _flat_sq(best.global_position, p):
			best = b
	return best


static func _flat_sq(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length_squared()


## 57. Chat (Gebäude-Menü, Wunsch Max): Knopf „Abholen“ – der Held packt, was am Gebäude wartet, in seine Trage
## (so viel hineinpasst) und lädt es am Feuer ins Lager ab. Holz und Stein liegen dann wie gesammelt in der Trage (auch
## für Baustellen). Ein Träger, der schon unterwegs ist, findet nichts mehr und sucht sich etwas anderes. Gut -> Menge.
func pick_up_from(b: Node3D, p: Node3D) -> Dictionary:
	var got := {}
	for g in b.output:
		var room: int = p.capacity() - p.carry_total()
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
	var room: int = p.capacity() - p.carry_total()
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
	var w := mini(carry.get("wood", 0), maxi(int(wood_cap() - wood), 0))
	var f := mini(carry.get("food", 0), maxi(int(food_cap() - food), 0))
	var st := mini(carry.get("stone", 0), maxi(int(stone_cap() - stone), 0))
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
		if _night_hold < Config.siege_night_hold or sg.avatar_storm():
			return   # die Nacht des Avatars endet erst, wenn sein Sturm vorbei ist
		sg.dawn_retreat()
	_night_hold = 0.0
	day_time += dt
	while day_time >= Config.day_length:
		day_time -= Config.day_length
		day += 1
		for r in residents:
			r.mind.new_day()
	var p := phase()
	growth._troops_step(p)
	if p != _last_phase:
		_last_phase = p
		match p:
			"work":
				defense.bell_on = false
				message.emit("Day %d – it's getting light, to work" % day)
				Sfx.play("rooster", 0.0, 0.05)   # 25. Chat
				trader.morning(day)
				relics.morning()
				hearth.morning()
				Unmaking.it.morning(day)
				hearth.hero.builds.powers["harvest"].dawn()
				get_tree().call_group("converts", "crumble")
				livestock._morning_searches()
				get_tree().call_group("save", "save_soon")   # 44. Chat (Max): jeden Morgen nach der Belagerung speichern
			"free":
				message.emit("End of work – dusk falls")
				trader.evening()
			"night":
				message.emit("Night's rest – the darkness grows stronger")
				hearth.slain = 0
				hearth.fire("stille", hearth.middle())
				life._restless_rise()
				life._night_births()
				livestock._night_breeding()


## Hunger und Müdigkeit. Ohne jede Sättigung verliert man Leben – und verhungert.
func _needs_step(dt: float) -> void:
	var drain := Config.meal_satiety / Config.food_seconds_per_person
	var tired := 100.0 / maxf(Config.energy_awake_seconds, 1.0)
	for r in residents.duplicate():
		r.age += dt
		if way("altar_a"):
			r.madness = maxf(r.madness - Config.dawn_calm * night() * dt, 0.0)
		if r.sick > 0.0:
			continue   # im Krankenbett wird er gefüttert
		r.satiety = maxf(r.satiety - (drain * r.appetite() * dt if hearth.sated <= 0.0 else 0.0), 0.0)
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
		if amount(g) - crafting.on_order(g) >= need and need > 0.0:   # 26.12.: was bestellte Ausrüstung braucht, tragen sie nicht auf
			add_good(g, -need)
			clothed[g] = true
		else:
			clothed[g] = false


	life._feast_step(dt)
	crafting.wish_step()
	# Ausrüstung: liegt ein fertiges Teil im Lager, legt der Held es an
	if amount("ruestung") >= 1.0:
		var pl := get_tree().get_first_node_in_group("player")
		for o in crafting.gear_orders:
			if o["made"] and pl:
				add_good("ruestung", -1.0)
				crafting.gear_orders.erase(o)
				pl.equip_gear(o["slot"])
				break


## Wohnplätze (fünfzehnter Chat, ersetzen die Höchstzahl je Ausbaustufe): am Lagerfeuer und in den Wohnhäusern
## (je Geschoss Config.hut_places). Seit 19.12. brauchen auch Kinder einen Platz. Überlebende und Kinder kommen nur,
## wenn ein Platz frei ist; die Trupps kommen trotzdem. Dazu eine Sicherheitsgrenze für die Leistung am Handy (Config.residents_max).
func places() -> int:
	return huts.reduce(func(n, h): return n + h.places(), Config.fire_places)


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
	return paths_out if p.z - global_position.z < Construction.BUILD_MIN.y - 1.0 else paths


func has_built(kind: String) -> bool:
	return _has_built(kind)


## Arbeitsplatz des ersten fertigen Gebäudes dieser Art (z. B. Kirche für den Kirchgang) – sonst das Feuer.
func kind_spot(kind: String) -> Vector3:
	for b in buildings:
		if b.kind == kind and b.built:
			return b.work_spot()
	return Vector3(2.6, 0, 0)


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

