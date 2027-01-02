## Kampf eines Bewohners (aus resident.gd ausgelagert, 20.12.): mit Bogen schießen, auf dem Steg und als Wache
## verteidigen, einander zu Hilfe kommen, Fischer-Wache am Bach, Heiler. me = der Bewohner.
class_name ResidentFight
extends RefCounted

var _help_target: Node3D = null     # Gegner, gegen den er einem anderen Bewohner hilft
var _help_t := 0.0
var _hit_cd := 0.0
var iron := false                   # Iron Guard: schwere Rüstung, steht vor dem Tor (defense._post_iron)
var _shoot_cd := 0.0

var me: Resident


func _init(host: Resident) -> void:
	me = host


# --- Bogen ------------------------------------------------------------------------

## Mit Bogen: auf den nächsten Gegner in Reichweite schießen.
func _defend(delta: float) -> void:
	_shoot_cd -= delta
	if _shoot_cd > 0.0:
		return
	var best: Node3D = null
	var best_d: float = Config.resident_bow_range if me._fort() == null else me._fort().defense.shot_range(Config.resident_bow_range)
	for e in me.get_tree().get_nodes_in_group("enemies"):
		var d: float = me.global_position.distance_to(e.global_position) - me._fort().hearth.hero.builds.powers["pyre"].heat(e)
		if d < best_d and e.is_alive() and Lights.can_see(e.global_position, me.global_position) and e.threatens(me.global_position):   # nur, was man sieht und was etwas vorhat
			best_d = d
			best = e
	if best == null:
		return
	_shoot_cd = Config.resident_bow_interval * me.attack_interval_factor()
	var fo := me._fort()
	if fo == null:
		return
	fo.defense.shoot(me, me.global_position + Vector3(0, 1.2, 0), best,
			Config.resident_bow_damage * (2.0 if me.has_trait("schuetze") else 1.0) * me.combat_factor())   # 1 Pfeil (sonst Stein)
	me.train("kampf", Config.combat_xp_per_shot)
	Sfx.play_at("shoot", me.global_position, -10.0)


# --- Belagerung: vom Wachturm aus verteidigen (v0.3) --------------------------------

var _post := Vector3.ZERO           # Platz oben auf dem Turm
var _post_tower: Node3D = null
var on_post := false                # steht oben und schießt


## Zum Wachturm gehen und hinaufsteigen.
func defend(tower: Node3D, post: Vector3) -> void:
	_post_tower = tower
	_post = post
	on_post = false
	me.state = Resident.State.DEFEND
	me._path.clear()
	me._path.append(tower.work_spot())


## Steht er auf dem Schützensteg über dem Tor (37. Chat)?
func on_nest() -> bool:
	return me.state == Resident.State.DEFEND and on_post and is_instance_valid(_post_tower) and _post_tower.get("kind") == "gatenest"


## Steht er als Wache am Tor (statt auf dem Wachturm)?
func is_guard() -> bool:
	return me.state == Resident.State.DEFEND and is_instance_valid(_post_tower) and _post_tower.is_in_group("gate")


## Wache am Tor oder Schütze auf dem Steg: stirbt nicht, solange das Tor steht (29.12., Max).
func behind_gate() -> bool:
	return me.state == Resident.State.DEFEND and me._fort().defense.gate_node().is_intact()


func stop_defend() -> void:
	iron = false
	me.remove_from_group("iron")
	if me.state != Resident.State.DEFEND:
		return
	me.body.wgear_return()   # 15. Chat: Wache vorbei – Ausrüstung zurück ins Lager
	if on_post and is_instance_valid(_post_tower):
		me.global_position = _post_tower.work_spot()   # wieder herunter
	on_post = false
	_post_tower = null
	if _spear:
		_spear.visible = false
	me.state = Resident.State.HOME
	me._wait = 1.0
	me._pick_home_target()


func _defend_step(delta: float) -> void:
	if not is_instance_valid(_post_tower):
		stop_defend()
		return
	if not on_post:
		if me._follow_path(delta, me._speed() * 1.3):
			me.global_position = _post
			on_post = true
		return
	me.global_position = _post
	if iron:   # wendet sich dem zu, den er schlägt
		_stab_t = maxf(_stab_t - delta, 0.0)
		me.rotation.y = lerp_angle(me.rotation.y, _aim, 1.0 - exp(-10.0 * delta))
		return
	me.rotation.y = 0.0 if on_nest() else PI   # nach Norden (Steg: aus der Schlucht hinaus)
	if is_guard():
		_spear_anim(delta)


var _stab_t := 0.0


## Die Wache hat zugestochen (vom Siege-Skript aufgerufen): kurz nach vorn stoßen.
func stab(at: Vector3) -> void:
	_stab_t = Axthieb.LENGTH if iron else 0.25
	_aim = atan2(at.x - me.global_position.x, at.z - me.global_position.z)


var _aim := PI


func is_swinging() -> bool:
	return iron and _stab_t > 0.0


var _spear: MeshInstance3D


func _spear_anim(delta: float, at_post := true) -> void:
	if _spear == null:
		_spear = MeshInstance3D.new()
		var c := CylinderMesh.new()
		c.top_radius = 0.03
		c.bottom_radius = 0.03
		c.height = 2.2
		c.radial_segments = 5
		_spear.mesh = c
		var m := StandardMaterial3D.new()
		m.albedo_color = Color(0.55, 0.45, 0.32)
		_spear.material_override = m
		_spear.position = Vector3(0.3, 1.1, 0.3)
		_spear.rotation.x = 0.5
		me.add_child(_spear)
	_spear.visible = true
	_stab_t = maxf(_stab_t - delta, 0.0)
	if at_post:
		me.global_position = _post + Vector3(0, 0, -0.5 * sin(_stab_t / 0.25 * PI))
	else:
		_spear.position.z = 0.3 + 0.5 * sin(_stab_t / 0.25 * PI)   # Patrouille: nur der Speer stößt vor


## ---------------------------------------------------------------- Hilfe (zehnter Chat)
## Wird ein Bewohner von einem Gegner getroffen, kommen andere in der Nähe ihm zu Hilfe (höchstens Config.help_max):
## mit Bogen schießen sie, mit Dolch stechen sie, sonst schlagen sie mit den Fäusten (schwach).
## Nicht: Kinder, Wachen, Schützen auf Turm/Mauer, Fliehende, Ängstliche bei schlechter Stimmung, Verletzte, Schlafende im Haus.
func _call_help(enemy: Node3D) -> void:
	var f := me._fort()
	if f == null:
		return
	var n := 0
	for r in f.residents:
		if r.state == Resident.State.HELP and r.fight._help_target == enemy:
			n += 1
	for r in f.residents:
		if n >= Config.help_max:
			return
		if r == me or not r.is_alive() or r.is_child() or r.fight.is_guard() or r._fleeing or r.is_sheltered() \
				or r.state in [Resident.State.DEFEND, Resident.State.HELP] or r.hp < r.max_hp() * 0.6 or r.refuses():
			continue
		if (r.global_position.z > -12.0) != (me.global_position.z > -12.0):
			continue
		if r.global_position.distance_to(me.global_position) > Config.help_range:
			continue
		r.fight.start_help(enemy)
		n += 1


func start_help(enemy: Node3D) -> void:
	if me.state == Resident.State.LIFE:
		me.routine._end_life()
	if me.state == Resident.State.BUILD:
		me.haul._stop_build()
	me.haul.drop_carry()
	if me.on_break:
		me._end_break(false)
	me._stand_up()
	me.rotation.z = 0.0
	me._path.clear()
	me.state = Resident.State.HELP
	_help_target = enemy
	_help_t = Config.help_time
	_hit_cd = 0.3
	me._number("helping!", Color(1, 0.8, 0.4))


func _help_step(delta: float) -> void:
	_help_t -= delta
	var e := _help_target
	if e == null or not is_instance_valid(e) or not e.is_alive() or not e.is_in_group("enemies") or _help_t <= 0.0:
		_help_target = null
		me.state = Resident.State.HOME
		me._wait = 1.0
		me._go_home()
		return
	var d := me.global_position.distance_to(e.global_position)
	if me.has_bow:
		var rng: float = me._fort().defense.shot_range(Config.resident_bow_range) * 0.8
		if d > rng:
			me._step_towards(e.global_position, me._speed() * 1.3, delta)
		else:
			_defend(delta)
		return
	var reach: float = 1.2 + (e.hit_radius if "hit_radius" in e else 0.5)
	if d > reach:
		me._step_towards(e.global_position, me._speed() * 1.3, delta)
		return
	_hit_cd -= delta
	if _hit_cd > 0.0:
		return
	_hit_cd = Config.help_melee_interval * me.attack_interval_factor()
	var dmg: float = (Config.dagger_damage if me.has_dagger else Config.fist_damage) * me.combat_factor()
	e.take_damage(dmg, me)
	me.train("kampf", Config.combat_xp_per_shot)
	me.rotation.z = 0.25
	me.get_tree().create_timer(0.15).timeout.connect(func(): if is_instance_valid(me): me.rotation.z = 0.0)
	Sfx.play_at("swing", me.global_position, -12.0)


## ---------------------------------------------------------------- Arbeit draußen am Bach (22. Chat)
## Fischer gehen in der Arbeitszeit hinaus. Abends, hungrig oder schwer verletzt kommen sie heim (19.12.: Wachtürme gestrichen).
var _on_watch := false


func is_watch() -> bool:
	return me.job != null and is_instance_valid(me.job) and BuildingData.is_outwork(me.job.kind) and me.job.built


func is_on_watch() -> bool:
	return _on_watch and me.state == Resident.State.WATCH


func _watch_ready() -> bool:
	var f := me._fort()
	return f != null and me._ph() == "work" and not Zones.recalled(me.get_tree()) and me.hp >= me.max_hp() * 0.6 \
			and me.satiety >= Config.hungry_below and not me.is_child()


func _start_watch() -> void:
	me._stand_up()
	me.state = Resident.State.WATCH
	me._path_to(me.job.global_position + me.job.outwork_spot(me))
	me.activity = "goes out to the brook (%s)" % me.job.display_name()


func _watch_step(delta: float) -> void:
	var f := me._fort()
	if not is_watch() or f == null or me._ph() != "work" or Zones.recalled(me.get_tree()) \
			or me.satiety < Config.hungry_below or me.hp < me.max_hp() * Config.outwork_flee_hp:
		_leave_watch()
		me.activity = ""
		me._go_home()
		return
	if _on_watch:
		me.activity = "fishing at the brook"
		me.rotation.z = sin(Time.get_ticks_msec() / 1000.0 * 5.0) * 0.06
		return
	if not me._follow_path(delta, me._speed()):
		return
	_on_watch = true
	me.global_position = me.job.global_position + me.job.outwork_spot(me)
	me.rotation.y = PI / 2.0   # Fischer schaut aufs Wasser (Osten)


func _leave_watch() -> void:
	if not _on_watch:
		return
	_on_watch = false
	me.position.y = 0.0


## ---------------------------------------------------------------- Heiler (27. Chat, Wunsch Max)
## Arbeitet er in der Heilerstube? Dann lernt er dort erst das Heilen (Stufe Config.healer_train), danach läuft er
## in der Arbeitszeit mit der Patrouille mit (hinterher, mit Abstand) und heilt Verletzte in der Nähe: Bewohner,
## Wachen und Patrouillen. Ohne Patrouille bleibt er im Dorf und kümmert sich dort um Verletzte.
var _heal_cd := 0.0
var _heal_target: Node3D = null
var _heal_repath := 0.0


func is_healer() -> bool:
	return me.job != null and is_instance_valid(me.job) and me.job.kind == "infirmary" and me.job.built


func _healer_ready() -> bool:
	var f := me._fort()
	return f != null and me._ph() == "work" and not Zones.recalled(me.get_tree()) and me.hp >= me.max_hp() * 0.6 \
			and me.satiety >= Config.hungry_below and not me.is_child()


func _start_heal() -> void:
	me._stand_up()
	me.state = Resident.State.HEAL
	_heal_target = null
	_heal_repath = 0.0
	me._path.clear()
	me.activity = "Healer"


func _heal_power() -> float:
	return Config.healer_amount * (1.0 + 0.15 * me.skill_level("heilen"))


func _heal_step(delta: float) -> void:
	var f := me._fort()
	if f == null or not is_healer() or me._ph() != "work" or Zones.recalled(me.get_tree()) \
			or me.satiety < Config.hungry_below or me.hp < me.max_hp() * Config.outwork_flee_hp:
		me.activity = ""
		me._go_home()
		return
	# Ausbildung in der Heilerstube
	if me.skill_level("heilen") < Config.healer_train:
		me.activity = "learning to heal"
		if me._path.is_empty() and me.global_position.distance_to(me.job.work_spot()) > 2.0:
			me._path_to(me.job.work_spot())
		if not me._follow_path(delta, me._speed()):
			return
		me.train("heilen", delta)
		if me.skill_level("heilen") >= Config.healer_train:
			me._number("trained!", Color(0.6, 1.0, 0.7))
		return
	me.train("heilen", delta * 0.2)
	_heal_cd -= delta
	_heal_repath -= delta
	# Verletzte in der Nähe: der schlimmste zuerst
	if _heal_repath <= 0.0:
		_heal_target = null
		var worst := 0.97
		for r in f.residents:
			if not is_instance_valid(r) or r.hp <= 0.0:
				continue
			var k: float = r.hp / maxf(r.max_hp(), 1.0)
			if k < worst and r.global_position.distance_to(me.global_position) < Config.healer_seek:
				worst = k
				_heal_target = r
		# niemand in der Nähe: schwer Verletzte im Lager (hinter der Mauer) auch weiter weg aufsuchen
		if _heal_target == null and not me.is_exposed():
			var bd2 := INF
			for r in f.residents:
				if not is_instance_valid(r) or r.hp <= 0.0 or r.is_exposed():
					continue
				var dd2: float = r.global_position.distance_to(me.global_position)
				if r.hp < r.max_hp() * 0.7 and dd2 < bd2:
					bd2 = dd2
					_heal_target = r
	if _heal_target != null and is_instance_valid(_heal_target) and _heal_target.hp < _heal_target.max_hp():
		var d := me.global_position.distance_to(_heal_target.global_position)
		me.activity = "Healer: tending %s" % _heal_target.res_name
		if d > Config.healer_range:
			if _heal_repath <= 0.0:
				_heal_repath = 1.0
				me._path_to(_heal_target.global_position)
			me._follow_path(delta, me._speed() * 1.1)
			return
		me._path.clear()
		if _heal_cd <= 0.0:
			_heal_cd = Config.healer_interval
			var h := minf(_heal_power(), _heal_target.max_hp() - _heal_target.hp)
			_heal_target.hp += h
			_heal_target._update_hp_bar()
			_heal_target._number("+%d" % roundi(h), Color(0.4, 1, 0.5))
			Lights.cold_flash(_heal_target.global_position, 1.6, Color(0.55, 1.0, 0.7), 0.8)
			Sfx.play_at("shimmer", me.global_position, -14.0, 0.1)
			me.train("heilen", 1.0)
		return
	# niemand verletzt: an der Heilerstube warten
	if _heal_repath <= 0.0:
		_heal_repath = 1.0
		me.activity = "Healer: waiting for the wounded"
		if me.global_position.distance_to(me.job.work_spot()) > 3.0:
			me._path_to(me.job.work_spot())
	me._follow_path(delta, me._speed())
