## Belagerungen kommen nachts: ab Nacht 2 jede Nacht (Balancing 30.11., vorher 2, 4, 6, 8) und immer in der letzten Nacht (Config.nights_to_win).
## Ablauf:
##   1. Warnung: Steht eine Hundehütte, bellt der Hund Config.dog_warning (5 s) vor der Nachtruhe (Wunsch Max,
##      achter Chat – ersetzt das unruhige Flackern und Grollen). Ohne Hund gibt es nur die Meldung am Morgen.
##      Die Bewohner draußen kommen weiterhin Config.siege_warning (30 s) vorher heim.
##   2. Mit der Nachtruhe läutet die Glocke: Gegner erscheinen vor dem Tor und schlagen darauf ein.
##   3. Bewohner steigen auf den Wachturm und schießen von dort (ohne Turm: niemand). Der Hüter kann draußen mitkämpfen.
##   4. Ende: alle Angreifer tot -> überstanden. Tor fällt -> Einbruch (Balancing 30.11.): die Angreifer dringen
##      ins Lager ein, jagen Bewohner und plündern den Lagerplatz, bis sie erschlagen sind oder nach
##      Config.raid_time Sekunden mit ihrer Beute abziehen.
## Hält das Tor in der letzten Nacht, ist das Spiel gewonnen. Fällt es, kommen sie in der nächsten Nacht wieder.
## Wer vorher den Hauptmann besiegt, hat es im letzten Sturm leichter.
## Boss-Nächte (Wunsch Max 2.12.): alle Config.boss_night_every Nächte (10, 20, 30, 40) kommt ein Nacht-Boss mit,
## in der letzten Nacht (50) der Avatar der Dunkelheit (siehe enemies/boss.gd). Die Belagerung endet erst, wenn auch er fällt.
extends Node

signal siege_started(final: bool)
signal siege_ended(held: bool, final: bool)

const ArrowScript := preload("res://scripts/arrow.gd")
const WorldScript := preload("res://scripts/world.gd")
const Crawler := preload("res://scripts/enemies/crawler.gd")
const LightEater := preload("res://scripts/enemies/lighteater.gd")
const Lost := preload("res://scripts/enemies/lost.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")
const Slinger := preload("res://scripts/enemies/slinger.gd")
const Breaker := preload("res://scripts/enemies/breaker.gd")
const Shield := preload("res://scripts/enemies/shieldbearer.gd")
const Crow := preload("res://scripts/enemies/crow.gd")
const Ladder := preload("res://scripts/enemies/ladder.gd")
const SquadScript := preload("res://scripts/enemies/squad.gd")
const TorchScript := preload("res://scripts/enemies/enemy_torch.gd")

## Angriffsformen (18. Chat): jede Belagerung folgt einer davon (erste Hälfte der Angreifer), ohne Ansage.
const FORMS := ["sturm", "zange", "pluender", "jagd", "ramm", "schwarm"]
const FORM_NAMES := {"sturm": "Sturm aufs Tor", "zange": "Zange", "pluender": "Plünderzug", "jagd": "Schützenjagd",
		"ramm": "Rammnacht", "schwarm": "Schwarm"}

@export var fortress: Node3D
@export var fire: Node3D
@export var gate: Node3D
@export var spawner: Node3D
@export var player: Node3D

var active := false
var won := false                   # letzter Sturm gehalten
var last_night := 0                # in dieser Nacht (= Tag) gab es zuletzt eine Belagerung
var is_final := false
var count := 0                     # wie viele Belagerungen schon waren
var _to_spawn := 0
var _spawn_t := 0.0
var _enemies: Array[Node3D] = []
var _defense_t := 0.0
var raiding := false               # Tor gefallen: Angreifer sind im Lager
var raid_left := 0.0               # s, bis sie mit der Beute abziehen
var _escaped := 0                  # so viele sind mit Beute entkommen
var _omen_announced := false
var _announced_day := 1            # für die Morgen-Meldung „Heute Nacht: Belagerung!“
var _rng := RandomNumberGenerator.new()
var _boss_tier := 0                # Boss dieser Belagerung (0 = keiner) …
var _boss_t := -1.0                # … erscheint nach so vielen Sekunden (−1 = schon da / keiner)
var _mini := 0                     # kleiner Boss dieser Belagerung (die wievielte, 0 = keiner)
var form := "sturm"                # Angriffsform dieser Belagerung (siehe FORMS)
var _last_form := ""
var _form_left := 0                # so viele Angreifer (Punkte) folgen noch der Form
var _zange_side := 1.0
var _rams := 0                     # Rammnacht: so viele Brecher sind schon da
var _ladders_left := 0             # Sturmleitern, die noch kommen …
var _ladder_t := 0.0               # … die nächste nach so vielen Sekunden
var _crow_flocks := 0              # Krähenschwärme, die noch kommen …
var _crow_t := 0.0
var _assign_t := 0.0
var _climb_announced := false
var _depot_lost := {}              # Plünderzug: draußen geraubte Waren (wood/food/stone -> Menge)
var _squads: Array = []            # 24. Chat: Trupps, die gerade anrücken (siehe enemies/squad.gd)
var _horn_ms := -100000              # 25. Chat: letztes Kriegshorn
var _column_done := false          # 27. Chat: der lange Zug dieser Belagerung ist schon aufgebrochen
var _open_squad = null             # … dieser nimmt gerade neue Angreifer auf


func _ready() -> void:
	add_to_group("siege")
	_rng.randomize()
	gate.broken.connect(_on_gate_broken)


## Kommt in Nacht n eine Belagerung? Die letzte Nacht (und jede danach, falls das Tor fiel) immer.
func is_siege_night(n: int) -> bool:
	if n >= Config.nights_to_win:
		return true
	return n >= Config.siege_first_night and (n - Config.siege_first_night) % maxi(Config.siege_every, 1) == 0


## Kommt heute Nacht noch eine Belagerung?
func siege_tonight() -> bool:
	return not won and is_siege_night(fortress.day) and last_night < fortress.day


func is_final_night() -> bool:
	return fortress.day >= Config.nights_to_win


## Welcher Boss kommt in Nacht n? 0 = keiner, 1–4 = Nacht-Bosse, 5 = Avatar der Dunkelheit (letzte Nacht).
## Kommt in dieser Belagerung ein Boss oder Rottenführer? (für den Dunkelheits-Look: Boss-Nacht rötlich, 19. Chat)
func has_boss() -> bool:
	return active and (_boss_tier > 0 or _mini > 0)


func boss_tier(n: int) -> int:
	if n >= Config.nights_to_win:
		return 5
	if Config.boss_night_every <= 0 or n % Config.boss_night_every != 0:
		return 0
	return clampi(n / Config.boss_night_every, 1, 4)


## Kommt bei der n-ten Belagerung (in Nacht night) ein kleiner Boss? Gibt seine Nummer zurück (0 = nein).
## Jede Config.miniboss_every-te Belagerung, wenn nicht schon ein großer Boss oder der Avatar kommt.
func mini_boss(n: int, night: int) -> int:
	if Config.miniboss_every <= 0 or n <= 0 or n % Config.miniboss_every != 0 or boss_tier(night) > 0:
		return 0
	return n / Config.miniboss_every


func boss_name(t: int) -> String:
	return BossScript.TIERS[t][0] if BossScript.TIERS.has(t) else ""


func omen_active() -> bool:
	return not active and siege_tonight() and fortress.phase() == "free" \
			and fortress.phase_left() <= Config.siege_warning


var _rumble_t := 0.0


func _process(delta: float) -> void:
	if not fortress.is_fire_burning():
		return
	_update_omen()
	if fortress.day != _announced_day:
		_announced_day = fortress.day
		# Keine Morgen-Meldung mehr für normale Belagerungen, Rottenführer und Nacht-Bosse (Wunsch Max, zehnter Chat):
		# „wer es verpennt, ist selbst schuld“ – gewarnt wird nur noch vom Hund kurz vorher. Nur die letzte Nacht wird angesagt.
		if siege_tonight() and is_final_night():
			get_tree().call_group("hud", "toast", "Die letzte Nacht – der Avatar der Dunkelheit kommt!", 6.0)
	if not active and siege_tonight() and fortress.phase() == "night":
		_start()
	if active and raiding:
		raid_left -= delta
		if raid_left <= 0.0:
			_raid_over()
			return
	if active:
		_spawn_step(delta)
		_squad_step(delta)
		_extras_step(delta)
		_defend(delta)
		_mark_last()
		_check_end()


## 23. Chat: Sind nur noch wenige Angreifer übrig (und keiner kommt mehr nach), sind sie markiert:
## auch im Dunkeln sichtbar – sonst führte der rote Pfeil zu einem Gegner, den man nicht sah.
func _mark_last() -> void:
	if attackers_left() > Config.siege_mark_left:
		return
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive() and not e.get("siege_marked"):
			e.siege_marked = true


## 23. Chat: Die Nacht hielt lange genug an – im Morgengrauen ziehen sich die Übrigen zurück (das Tor hat gehalten).
func dawn_retreat() -> void:
	if not active:
		return
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			e.queue_free()
	_crow_flocks = 0
	_ladders_left = 0
	_squads.clear()
	get_tree().call_group("hud", "toast", "Morgengrauen – die Übrigen ziehen sich in die Dunkelheit zurück.")
	_end(not raiding)


## Bellt der Hund gerade? (Belagerung kommt gleich, und es gibt eine Hundehütte)
func dog_warning_active() -> bool:
	return not active and siege_tonight() and fortress.phase() == "free" \
			and fortress.phase_left() <= Config.dog_warning and fortress.has_built("doghouse")


func _update_omen() -> void:
	var bark := dog_warning_active()
	for d in get_tree().get_nodes_in_group("dogs"):
		d.barking = bark
	if bark:
		fortress.update_defense()   # Wunsch Max (elfter Chat): beim Bellen schon auf den Turm und ans Tor
	if bark and not _omen_announced:
		_omen_announced = true
		get_tree().call_group("hud", "toast", "Der Hund bellt – sie kommen!", 5.0)


func _start() -> void:
	active = true
	fire.omen = false
	is_final = is_final_night()
	last_night = fortress.day
	count += 1
	if is_final:
		_to_spawn = Config.final_siege_size_boss if get_parent().get("boss_defeated") else Config.final_siege_size
	else:
		_to_spawn = mini(Config.siege_size + Config.siege_growth * (count - 1),
				maxi(Config.siege_size_max, Config.siege_size))
	_boss_tier = boss_tier(fortress.day)
	_mini = mini_boss(count, fortress.day)
	_setup_form()
	_boss_t = 9.0 if _boss_tier > 0 or _mini > 0 else -1.0   # der Boss kommt nach den ersten Gruppen
	_spawn_t = 0.0
	_column_done = false
	_enemies.clear()
	spawner.enabled = false
	# herumstreifende Gegner weit weg vom Hüter ziehen sich zurück – die Dunkelheit sammelt sich zum Sturm
	for e in get_tree().get_nodes_in_group("enemies"):
		if not e.is_in_group("boss") and e.siege_gate == null and e.global_position.distance_to(player.global_position) > 20.0:
			e.queue_free()
	get_tree().call_group("hud", "bell")
	Sfx.play("bell", 2.0, 0.0)
	get_tree().call_group("hud", "toast",
			"Die Glocke läutet – letzte Belagerung!" if is_final else "Die Glocke läutet – Belagerung!")
	siege_started.emit(is_final)


func _spawn_step(delta: float) -> void:
	if _boss_t >= 0.0:
		_boss_t -= delta
		if _boss_t < 0.0:
			_spawn_boss()
	if _to_spawn <= 0:
		return
	_spawn_t -= delta
	if _spawn_t > 0.0:
		return
	var swarm := form == "schwarm"
	# Platz: nur Angreifer zählen (nicht der Hauptmann, nicht herumstreifende Gegner) – sonst konnte der
	# letzte Angreifer nie erscheinen und die Anzeige blieb bei „1 Angreifer“ stehen.
	var room := Config.max_enemies - attackers_alive()
	if Config.siege_squads and Config.siege_column and not raiding and not _column_done and form != "zange":
		# 27. Chat (Max): ein langer Belagerungszug – alle (so viele wie gleichzeitig dürfen) in einer Kolonne,
		# schmal und tief, manche mit Fackeln. Wer danach noch kommt, rückt wie bisher in Trupps nach.
		var cap := maxi(Config.siege_column_max, Config.max_enemies)
		var n := mini(_to_spawn, cap - attackers_alive())
		if n < mini(3, _to_spawn):
			_spawn_t = 1.0
			return
		_column_done = true
		_spawn_t = Config.siege_squad_interval * 2.0
		_open_squad = _new_squad(true)
		for i in n:
			if _to_spawn <= 0:
				break
			_spawn_one()
		var col = _open_squad
		_open_squad = null
		if not col.members.is_empty():
			col.arrange()
			_squads.append(col)
			_give_torches(col.members)
			_horn_ms = Time.get_ticks_msec()
			Sfx.play("horn", 0.0, 0.03)
		return
	if Config.siege_squads and not raiding:
		# 24. Chat: ein ganzer Trupp auf einmal, weit draußen im Dunkeln – er marschiert dann geschlossen heran
		var size := Config.siege_squad_size + (Config.siege_squad_size / 2 if swarm else 0)
		var n := mini(mini(size, _to_spawn), room)
		if n < mini(3, _to_spawn):
			_spawn_t = 1.0   # warten, bis Platz für einen richtigen Trupp ist (kein Grüppchen aus 1–2)
			return
		_spawn_t = Config.siege_squad_interval * (0.5 if swarm else 1.0)
		_open_squad = _new_squad()
		for i in n:
			if _to_spawn <= 0:
				break
			_spawn_one()
		var sq = _open_squad
		_open_squad = null
		if not sq.members.is_empty():
			sq.arrange()
			_squads.append(sq)
			_give_torches(sq.members)
			var now := Time.get_ticks_msec()
			if now - _horn_ms > 15000:   # 25. Chat: Kriegshorn beim Aufbruch (höchstens alle 15 s)
				_horn_ms = now
				Sfx.play("horn", 0.0, 0.03)
		return
	_spawn_t = 2.0 if swarm else Config.siege_batch_interval
	var n := mini(mini(6 if swarm else Config.siege_batch, _to_spawn), room)
	for i in n:
		if _to_spawn <= 0:
			break
		_spawn_one()


## 24. Chat: neuer Trupp – Sammelplatz weit draußen im Dunkeln, Marschziel das Tor (Zange: die Mauerecke ihrer Seite).
func _new_squad(column := false):
	var sq = SquadScript.new()
	var g: Vector3 = gate.global_position
	g.y = 0.0
	if column:   # 27. Chat: langer Zug – fast gerade von vorn, damit das Ende des Zugs noch auf der Karte liegt
		sq.column = true
		sq.per_row_fix = Config.siege_column_width
		sq.row_gap = Config.siege_column_gap
		sq.center = _dark_spot(_column_pick)
		sq.goal = g + Vector3(0, 0, -2.0)
		sq.charge_dist = Config.siege_charge_dist
		return sq
	if form == "zange" and _form_left > 0:
		_zange_side = -_zange_side
		sq.center = _dark_spot(_flank_pick)
		sq.goal = Vector3(_zange_side * 7.0, 0, -17.0)
		sq.charge_dist = 16.0   # dann einzeln an der Mauer entlang, vorbei an den Wachtürmen (wie bisher)
	else:
		sq.center = _dark_spot(_column_pick if Config.siege_column else _front_pick)   # 27. Chat: Nachschub auf demselben Weg
		sq.goal = g + Vector3(0, 0, -2.0)
		sq.charge_dist = Config.siege_charge_dist
		if Config.siege_column:
			sq.per_row_fix = Config.siege_column_width
			sq.row_gap = Config.siege_column_gap
	return sq


func _front_pick() -> Vector3:
	var a := deg_to_rad(_rng.randf_range(-Config.siege_march_spread, Config.siege_march_spread))
	var g: Vector3 = gate.global_position
	g.y = 0.0
	return g + Vector3(sin(a), 0, -cos(a)) * (Config.siege_march_dist + _rng.randf_range(-2.0, 4.0))


func _column_pick() -> Vector3:
	var a := deg_to_rad(_rng.randf_range(-Config.siege_column_spread, Config.siege_column_spread))
	var g: Vector3 = gate.global_position
	g.y = 0.0
	return g + Vector3(sin(a), 0, -cos(a)) * (Config.siege_march_dist + _rng.randf_range(0.0, 4.0))


## 27. Chat (Max): manche Belagerer tragen Fackeln – im Zug gleichmäßig verteilt (nicht alle vorn).
func _give_torches(members: Array) -> void:
	if Config.siege_torch_share <= 0.0:
		return
	var every := maxi(1, roundi(1.0 / Config.siege_torch_share))
	var k := _rng.randi_range(0, every - 1)
	for e in members:
		k += 1
		if k % every != 0 or not is_instance_valid(e):
			continue
		var t := TorchScript.new()
		t.setup(e, e._bar_height() * 0.62, -1.0 if _rng.randf() < 0.5 else 1.0)
		e.get_parent().add_child(t)


func _flank_pick() -> Vector3:
	return Vector3(_zange_side * _rng.randf_range(36.0, 44.0), 0, _rng.randf_range(-26.0, -18.0))


## Sucht mit pick (liefert einen Vorschlag) eine Stelle draußen, die nicht im Licht und nicht beim Helden liegt.
## Findet sich keine, nimmt sie den letzten Vorschlag (die Belagerung darf auch im Licht beginnen).
func _dark_spot(pick: Callable) -> Vector3:
	var p: Vector3 = pick.call()
	for attempt in 14:
		if WorldScript.is_outside(p, 3.0) and Lights.fixed_source_at(p, 3.0) == null \
				and p.distance_to(player.global_position) >= Config.spawn_min_distance:
			return p
		p = pick.call()
	return p


## 25. Chat: Mitte des nächsten anrückenden Trupps (für die Marschtrommel) – null, wenn keiner marschiert.
func marching_center(from: Vector3):
	var best = null
	var bd := INF
	for sq in _squads:
		if sq.charging:
			continue
		var d: float = sq.center.distance_to(from)
		if d < bd:
			bd = d
			best = sq.center
	return best


## 24. Chat: Trupps bewegen; wer losgestürmt ist, fällt aus der Liste.
func _squad_step(delta: float) -> void:
	for sq in _squads.duplicate():
		sq.step(delta)
		if sq.charging:
			_squads.erase(sq)


# --- Angriffsformen, neue Gegner, Krähen, Sturmleitern (18. Chat) ------------------------------------

## Welche Form kommt heute? Boss-Nächte und die letzte Nacht: immer Sturm. Sonst zufällig unter denen, die schon
## dran sind (ab Config.form_*_night), aber nie zweimal dieselbe hintereinander. Config.siege_form_test erzwingt eine.
func pick_form(night: int) -> String:
	if not Config.siege_forms:
		return "sturm"   # 27. Chat (Max): erstmal nur der große Hauptzug
	if Config.siege_form_test > 0:
		return FORMS[clampi(Config.siege_form_test - 1, 0, FORMS.size() - 1)]
	if boss_tier(night) > 0 or night >= Config.nights_to_win:
		return "sturm"
	var c := ["sturm"]
	if night >= Config.form_zange_night:
		c.append("zange")
	if night >= Config.form_plunder_night:
		c.append("pluender")
	if night >= Config.form_hunt_night and night >= Config.slinger_night:
		c.append("jagd")
	if night >= Config.form_ram_night and night >= Config.breaker_night:
		c.append("ramm")
	if night >= Config.form_swarm_night:
		c.append("schwarm")
	if c.size() > 1:
		c.erase(_last_form)
	return c[_rng.randi() % c.size()]


func _setup_form() -> void:
	var d: int = fortress.day
	form = pick_form(d)
	_last_form = form
	if form == "schwarm":
		_to_spawn = roundi(_to_spawn * Config.swarm_count_factor)
	_form_left = _to_spawn / 2
	_zange_side = 1.0 if _rng.randf() < 0.5 else -1.0
	_rams = 0
	_depot_lost.clear()
	_climb_announced = false
	fortress.plunder_started()
	# Krähen: im Plünderzug immer (ab Nacht 20 zwei Schwärme), sonst manchmal
	_crow_flocks = 0
	if form == "pluender":
		_crow_flocks = 2 if d >= 20 else 1
	elif d >= Config.crow_night and _boss_tier == 0 and _rng.randf() < Config.crow_sturm_chance:
		_crow_flocks = 1
	_crow_t = 6.0
	# Sturmleitern
	_ladders_left = 0
	if d >= Config.ladder_night and _boss_tier == 0 and not is_final:
		if _rng.randf() < Config.ladder_chance:
			_ladders_left = 1
		if d >= Config.ladder_two_night and _rng.randf() < Config.ladder_chance:
			_ladders_left += 1
	_ladder_t = 12.0
	_assign_t = 1.0
	print("Belagerung %d (Nacht %d): %s, %d Angreifer, Krähen %d, Leitern %d" % [count, d, FORM_NAMES[form], _to_spawn, _crow_flocks, _ladders_left])


func _make(script: Script) -> EnemyBase:
	var e: EnemyBase = script.new()
	e.player = player
	e.siege_gate = gate
	e.raider = raiding
	return e


func _place(e: EnemyBase, pos: Vector3) -> void:
	spawner.add_child(e)
	e.global_position = pos
	# 24. Chat: in den Trupp – außer Plünderer (die schleichen einzeln zu ihrer Fackel bzw. ihrem Lagerplatz)
	if _open_squad != null and e.depot_target == null and e.get("torch_target") == null:
		_open_squad.add(e)
		e.global_position = _open_squad.center
	_enemies.append(e)
	_to_spawn -= e.weight
	_form_left -= e.weight


func _front_pos(z0 := -34.0, z1 := -28.0) -> Vector3:
	return Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(z0, z1))


## Gewohnte Mischung fürs Tor – mit den neuen Gegnern, sobald ihre Nacht gekommen ist.
func _sturm_script() -> Script:
	var d: int = fortress.day
	var table := [[Crawler, 0.6], [LightEater, 0.2], [Lost, 0.2]]
	if d >= Config.slinger_night:
		table.append([Slinger, 0.1])
	if d >= Config.breaker_night and _to_spawn >= Config.breaker_weight:
		table.append([Breaker, 0.05])
	if d >= Config.shield_night:
		table.append([Shield, 0.08])
	var total := 0.0
	for t in table:
		total += t[1]
	var r := _rng.randf() * total
	for t in table:
		r -= t[1]
		if r < 0.0:
			return t[0]
	return Crawler


func _spawn_one() -> void:
	if _form_left <= 0 or form == "sturm":
		var sc := _sturm_script()
		_place(_make(sc), _front_pos())
		return
	match form:
		"zange":
			# von den Rändern an der Mauer entlang zum Tor – vorbei an den kleinen Wachtürmen
			if _open_squad == null:
				_zange_side = -_zange_side   # mit Trupp: die Seite hat schon _new_squad() gewählt
			var e := _make(Crawler if _rng.randf() < 0.7 else Lost)
			e.siege_waypoint = Vector3(_zange_side * 7.0, 0, -17.0)
			e.siege_hunt_range = Config.zange_hunt_range
			_place(e, Vector3(_zange_side * _rng.randf_range(28.0, 42.0), 0, _rng.randf_range(-24.0, -17.0)))   # 21. Chat: aus den breiteren Flanken
		"pluender":
			_spawn_plunderer()
		"jagd":
			_place(_make(Slinger if _rng.randf() < 0.5 else Crawler), _front_pos(-38.0, -30.0))
		"ramm":
			if _rams < 3 and _to_spawn >= Config.breaker_weight:
				_rams += 1
				_place(_make(Breaker), _front_pos(-36.0, -32.0))
			elif _rng.randf() < 0.5:
				_place(_make(Shield), _front_pos(-30.0, -27.0))   # vorneweg
			else:
				_place(_make(Crawler), _front_pos())
		"schwarm":
			var e := _make(Crawler)
			e.hp_scale = Config.swarm_hp_factor
			_place(e, _front_pos())
		_:
			_place(_make(_sturm_script()), _front_pos())


## Plünderzug: Lichtfresser zu den Fackeln draußen, Kriecher zu den Lagerplätzen draußen (wo etwas liegt).
func _spawn_plunderer() -> void:
	var torches: Array = []
	for t in get_tree().get_nodes_in_group("torches") + get_tree().get_nodes_in_group("outpost_torches"):
		if t.is_burning():
			torches.append(t)
	var depots: Array = []
	for dp in get_tree().get_nodes_in_group("depots"):
		if dp.total() > 0 and WorldScript.is_outside(dp.global_position):
			depots.append(dp)
	if not torches.is_empty() and (depots.is_empty() or _rng.randf() < 0.35):
		var t: Node3D = torches[_rng.randi() % torches.size()]
		var e := _make(LightEater)
		e.siege_gate = null   # erst die Fackel, dann ans Tor (siehe _assign_step)
		e.set("torch_target", t)
		_place(e, _dark_near(t.global_position))
	elif not depots.is_empty():
		var dp: Node3D = depots[_rng.randi() % depots.size()]
		var e := _make(Crawler)
		e.depot_target = dp
		_place(e, _dark_near(dp.global_position))
	else:
		_place(_make(_sturm_script()), _front_pos())


## Startpunkt im Dunkeln, 16–24 m von p (draußen, nicht direkt beim Helden).
func _dark_near(p: Vector3) -> Vector3:
	for attempt in 16:
		var a := _rng.randf() * TAU
		var q := p + Vector3(cos(a), 0, sin(a)) * _rng.randf_range(16.0, 24.0)
		if not WorldScript.is_outside(q, 2.0) or q.z > -18.0:
			continue
		if q.distance_to(player.global_position) < Config.spawn_min_distance:
			continue
		if Lights.fixed_source_at(q, 2.0) != null:
			continue
		return q
	return _front_pos()


## Läuft neben dem Spawnen: Krähenschwärme, Sturmleitern, und wer seine Aufgabe erledigt hat, geht ans Tor.
func _extras_step(delta: float) -> void:
	if _crow_flocks > 0:
		_crow_t -= delta
		if _crow_t <= 0.0:
			_crow_t = 25.0
			_crow_flocks -= 1
			_spawn_crows()
	if _ladders_left > 0:
		_ladder_t -= delta
		if _ladder_t <= 0.0 and attackers_alive() < Config.max_enemies:
			_ladder_t = 20.0
			_ladders_left -= 1
			var e = Ladder.new()
			e.player = player
			e.siege_gate = gate
			e.raider = raiding
			var side := 1.0 if _rng.randf() < 0.5 else -1.0
			e.spot_x = side * _rng.randf_range(9.0, 25.0)
			spawner.add_child(e)
			e.global_position = Vector3(e.spot_x * 0.6, 0, -46.0 if Config.siege_squads else -34.0)   # 24. Chat: kommt aus dem Dunkeln
			_enemies.append(e)
	_assign_t -= delta
	if _assign_t <= 0.0:
		_assign_t = 1.0
		for e in _enemies:
			if not is_instance_valid(e) or not e.is_alive() or e.is_converted() or e.raider or e.flying:
				continue
			if e.siege_gate == null and e.depot_target == null:
				var tt = e.get("torch_target")
				if not (tt is Node3D and is_instance_valid(tt) and tt.is_burning()):
					e.siege_gate = gate   # Fackel ist aus: jetzt ans Tor


func _spawn_crows() -> void:
	var room := Config.max_enemies + Config.crow_flock - attackers_alive()
	var n := mini(Config.crow_flock, room)
	if n <= 0:
		return
	var c := Vector3(_rng.randf_range(-20, 20), 0, _rng.randf_range(-45, -38))
	for i in n:
		var e: EnemyBase = Crow.new()
		e.player = player
		spawner.add_child(e)
		e.global_position = c + Vector3(_rng.randf_range(-2, 2), 0, _rng.randf_range(-2, 2))
		_enemies.append(e)


## Eine Leiter steht: der nächste Kriecher klettert hinüber ins Dorf (false = gerade kein Platz).
func ladder_climb(_ladder: Node3D, inside: Vector3, escape: Vector3) -> bool:
	if not active or attackers_alive() >= Config.max_enemies + 2:
		return false
	var e: EnemyBase = Crawler.new()
	e.player = player
	e.raider = true
	e.escape_pos = escape
	spawner.add_child(e)
	e.global_position = inside + Vector3(_rng.randf_range(-0.8, 0.8), 0, 0)
	_enemies.append(e)
	if not _climb_announced:
		_climb_announced = true
		get_tree().call_group("hud", "toast", "Sie klettern über die Mauer!", 4.0)
		fortress.mood_shock(-3.0)
	return true


## Plünderzug: ein Gegner hat draußen am Lagerplatz Ware geraubt.
func depot_plundered(kind: String, n: int) -> void:
	_depot_lost[kind] = _depot_lost.get(kind, 0) + n


## „12 Getreide, 5 Holz (draußen: 4 Holz)“ – was diese Belagerung gekostet hat.
func _loss_text() -> String:
	var t: String = fortress.plunder_summary()
	var outside := []
	for k in [["wood", "Holz"], ["food", "Nahrung"], ["stone", "Stein"]]:
		if _depot_lost.get(k[0], 0) > 0:
			outside.append("%d %s" % [_depot_lost[k[0]], k[1]])
	if not outside.is_empty():
		t += ("; " if t != "" else "") + "draußen: " + ", ".join(outside)
	return t


func _spawn_boss() -> void:
	var b: EnemyBase = BossScript.new()
	b.configure(maxi(_boss_tier, 1), _mini if _boss_tier == 0 else 0)
	b.player = player
	b.siege_gate = gate
	b.raider = raiding
	spawner.add_child(b)
	b.global_position = Vector3(0, 0, -48 if Config.siege_squads else -36)   # 24. Chat: schreitet aus dem Dunkeln heran
	b.home = b.global_position
	_enemies.append(b)
	get_tree().call_group("hud", "bell")
	Sfx.play("omen", 3.0, 0.0)
	Sfx.play("roar", 0.0, 0.05)   # 25. Chat
	get_tree().call_group("hud", "toast", "%s naht aus der Dunkelheit!" % b.boss_name, 5.0)


## Ein Boss ruft Kriecher aus der Dunkelheit (zählen als Angreifer).
func summon(pos: Vector3, n: int) -> void:
	if not active:
		return
	n = mini(n, Config.max_enemies + 4 - attackers_alive())
	for i in n:
		var e: EnemyBase = Crawler.new()
		e.player = player
		e.siege_gate = gate
		e.raider = raiding
		spawner.add_child(e)
		var a := _rng.randf() * TAU
		e.global_position = pos + Vector3(cos(a), 0, sin(a)) * 3.0
		_enemies.append(e)


## Bewohner steigen auf den Wachturm und schießen von oben (nicht mehr unsichtbar „von der Mauer“).
## Ohne Wachturm schießt niemand – je höher der Turm, desto mehr Plätze (4 / 6 / 8).
func _defend(delta: float) -> void:
	fortress.update_defense()   # wer heimkommt, steigt hinauf
	_guard_step(delta)
	var shooters: Array = fortress.defenders()
	if shooters.is_empty():
		return
	# Bewohner mit Bogen und gute Schützen zählen doppelt
	var n := 0.0   # Bewohner mit Bogen und gute Schützen zählen doppelt, Ungeübte schießen seltener
	for r in shooters:
		n += (1.0 + (1.0 if r.has_bow else 0.0) + (1.0 if r.has_trait("schuetze") else 0.0)) / r.attack_interval_factor()
	_defense_t -= delta
	if _defense_t > 0.0:
		return
	_defense_t = Config.resident_defense_interval / n
	var shooter: Node3D = shooters[_rng.randi() % shooters.size()]
	var best: Node3D = null
	var best_d: float = fortress.shot_range(20.0)   # ohne Pfeile: Steinwurf, kürzer
	var wall: bool = shooter.on_wall()   # 22. Chat: vom Wehrgang aus zählt der Abstand am Boden (+ Höhenbonus)
	if wall:
		best_d += Config.wallwalk_range_bonus
	var ladder_d := best_d
	var ladder: Node3D = null
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			var d: float = e.global_position.distance_to(shooter.global_position)
			if wall:
				d = Vector2(e.global_position.x - shooter.global_position.x, e.global_position.z - shooter.global_position.z).length()
				if e is Ladder and d < ladder_d:   # Sturmleitern zuerst – sie stehen ja direkt an der Mauer
					ladder_d = d
					ladder = e
			if d < best_d:
				best_d = d
				best = e
	if ladder != null:
		best = ladder
	if best == null:
		return
	var dmg := Config.resident_bow_damage if shooter.has_bow else Config.resident_defense_damage
	if shooter.has_trait("schuetze"):
		dmg *= 2.0
	dmg *= shooter.combat_factor()   # Kampftraining (v0.4)
	shooter.train("kampf", Config.combat_xp_per_shot)   # wer kämpft, wird besser (Wunsch Max)
	fortress.shoot(self, shooter.global_position + Vector3(0, 1.2, 0), best, dmg)   # 1 Pfeil (sonst Stein)
	Sfx.play_at("shoot", shooter.global_position, -10.0)


var _guard_cd := {}               # Wache -> s bis zum nächsten Stich


## Wachen am Tor (Etappe 10): stechen mit dem Speer nach dem nächsten Angreifer in Reichweite (auch durchs Tor).
func _guard_step(delta: float) -> void:
	for g in fortress.guards():
		var cd: float = _guard_cd.get(g, 0.0) - delta
		if cd > 0.0:
			_guard_cd[g] = cd
			continue
		var best: Node3D = null
		var best_d := Config.guard_reach
		for e in _enemies:
			if is_instance_valid(e) and e.is_alive():
				var d: float = Vector2(e.global_position.x - g.global_position.x, e.global_position.z - g.global_position.z).length() - e.hit_radius
				if d < best_d:
					best_d = d
					best = e
		if best == null:
			_guard_cd[g] = 0.3
			continue
		_guard_cd[g] = Config.guard_interval * g.attack_interval_factor() * randf_range(0.85, 1.15)
		var dmg: float = Config.guard_damage * g.combat_factor()
		g.train("kampf", Config.combat_xp_per_shot)
		g.stab()
		best.take_damage(dmg, null)
		Sfx.play_at("hit", g.global_position, -12.0)


## Ein Angreifer wurde bekehrt (Aura „Bekehren“): zählt nicht mehr zur Belagerung.
func forget_enemy(e: Node3D) -> void:
	_enemies.erase(e)


## Wird vom Pfeil der Bewohner aufgerufen.
func hit(target: Node3D, amount: float, _heal: Dictionary) -> void:
	if is_instance_valid(target) and target.is_alive():
		target.take_damage(amount, null)


func _check_end() -> void:
	if _to_spawn > 0 or _boss_t >= 0.0 or _crow_flocks > 0 or _ladders_left > 0:
		return
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			return
	_end(not raiding)


func _on_gate_broken() -> void:
	if not active:
		return
	raiding = true
	_escaped = 0
	raid_left = Config.raid_time
	_to_spawn = mini(_to_spawn, Config.raid_extra)   # ein paar strömen noch nach
	_ladders_left = 0
	for sq in _squads:
		sq.charge()
	_squads.clear()
	fortress.mood_shock(-8.0)
	get_tree().call_group("hud", "toast", "Das Tor ist gefallen – sie dringen ins Lager ein!")
	Sfx.play("bell", 0.0, 0.0)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive() and not e.flying:
			e.raider = true


## Ein Eindringling ist mit seiner Beute durchs Tor entkommen.
func raider_escaped(_e: Node3D) -> void:
	_escaped += 1


## Die Zeit des Einbruchs ist um: wer noch lebt, zieht mit seiner Beute ab.
func _raid_over() -> void:
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			e.queue_free()
	_end(false)


func _end(held: bool) -> void:
	var was_raid := raiding
	raiding = false
	active = false
	fortress.end_defense()   # alle steigen vom Turm
	_guard_cd.clear()
	_to_spawn = 0
	_boss_t = -1.0
	_squads.clear()
	spawner.enabled = true
	gate.repair_full()
	_omen_announced = false
	var was_final := is_final
	if was_final and held:
		won = true
	if held:
		var lost := _loss_text()
		get_tree().call_group("hud", "toast", "Belagerung überstanden!" + (" Geraubt: " + lost if lost != "" else ""))
	elif was_raid:
		var loot: String = _loss_text()
		get_tree().call_group("hud", "toast", ("Die Eindringlinge sind fort." if attackers_alive() + _escaped > 0 \
				else "Alle Eindringlinge sind erschlagen.") + (" Geraubt: " + loot if loot != "" else ""))
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("runes_wear"):
		pl.runes_wear()   # verborgene Runen halten nur ein paar Belagerungen
	siege_ended.emit(held, was_final)


## Angreifer, die gerade leben (ohne die noch nicht erschienenen).
func attackers_alive() -> int:
	var n := 0
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n


## Lebende Angreifer (für das HUD).
func attackers_left() -> int:
	var n := _to_spawn + (1 if _boss_t >= 0.0 else 0)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			n += 1
	return n
