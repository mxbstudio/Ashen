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
const Crawler := preload("res://scripts/enemies/crawler.gd")
const LightEater := preload("res://scripts/enemies/lighteater.gd")
const Lost := preload("res://scripts/enemies/lost.gd")
const BossScript := preload("res://scripts/enemies/boss.gd")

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
		_defend(delta)
		_check_end()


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
		_to_spawn = mini(Config.siege_size + Config.siege_growth * (count - 1) + Config.siege_per_stage * (fortress.stage() - 1),
				maxi(Config.siege_size_max, Config.siege_size))
	_boss_tier = boss_tier(fortress.day)
	_mini = mini_boss(count, fortress.day)
	_boss_t = 9.0 if _boss_tier > 0 or _mini > 0 else -1.0   # der Boss kommt nach den ersten Gruppen
	_spawn_t = 0.0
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
	_spawn_t = Config.siege_batch_interval
	# Platz: nur Angreifer zählen (nicht der Hauptmann, nicht herumstreifende Gegner) – sonst konnte der
	# letzte Angreifer nie erscheinen und die Anzeige blieb bei „1 Angreifer“ stehen.
	var room := Config.max_enemies - attackers_alive()
	var n := mini(mini(Config.siege_batch, _to_spawn), room)
	for i in n:
		var roll := _rng.randf()
		var script: Script = Crawler if roll < 0.6 else (LightEater if roll < 0.8 else Lost)
		var e: EnemyBase = script.new()
		e.player = player
		e.siege_gate = gate
		e.raider = raiding
		spawner.add_child(e)
		e.global_position = Vector3(_rng.randf_range(-8, 8), 0, _rng.randf_range(-34, -28))
		_enemies.append(e)
		_to_spawn -= 1


func _spawn_boss() -> void:
	var b: EnemyBase = BossScript.new()
	b.configure(maxi(_boss_tier, 1), _mini if _boss_tier == 0 else 0)
	b.player = player
	b.siege_gate = gate
	b.raider = raiding
	spawner.add_child(b)
	b.global_position = Vector3(0, 0, -36)
	b.home = b.global_position
	_enemies.append(b)
	get_tree().call_group("hud", "bell")
	Sfx.play("omen", 3.0, 0.0)
	get_tree().call_group("hud", "toast", "%s erscheint vor dem Tor!" % b.boss_name, 5.0)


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
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
			var d: float = e.global_position.distance_to(shooter.global_position)
			if d < best_d:
				best_d = d
				best = e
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
	if _to_spawn > 0 or _boss_t >= 0.0:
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
	fortress.plunder_started()
	fortress.mood_shock(-8.0)
	get_tree().call_group("hud", "toast", "Das Tor ist gefallen – sie dringen ins Lager ein!")
	Sfx.play("bell", 0.0, 0.0)
	for e in _enemies:
		if is_instance_valid(e) and e.is_alive():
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
	spawner.enabled = true
	gate.repair_full()
	_omen_announced = false
	var was_final := is_final
	if was_final and held:
		won = true
	if held:
		get_tree().call_group("hud", "toast", "Belagerung überstanden!")
	elif was_raid:
		var loot: String = fortress.plunder_summary()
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
