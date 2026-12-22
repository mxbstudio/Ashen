## Schleuderer (18. Chat, Wunsch Max „Schützen jagen“): schwach und flink. Bleibt in der Belagerung auf Abstand
## und wirft glimmende Ascheklumpen auf die Schützen im Wachturm, die Wachen am Tor und die Turmwachen draußen
## (findet er niemanden in Wurfweite, wirft er aufs Tor). Kommt der Held näher, läuft er weg.
## Gegenmittel: hinauslaufen, Patrouillen, Schilde, kleine Wachtürme an der Seite, Fallen.
extends EnemyBase

const ShotScript := preload("res://scripts/enemies/enemy_shot.gd")

var _target: Node3D = null
var _stand := Vector3.INF
var _pick_t := 0.0
var _throw_t := 1.5
var _side := 1.0


func _build() -> void:
	max_hp = Config.hp_slinger
	speed = Config.slinger_speed
	hit_radius = 0.4
	gate_dps = Config.gate_dps_crawler * 0.5
	_gate_slot = randf_range(-1.7, 1.7)
	xp = Config.xp_slinger
	hunts_residents = true
	hunt_damage = Config.slinger_damage * 0.5
	hunt_interval = 2.0
	_side = 1.0 if randf() < 0.5 else -1.0
	_throw_t = randf_range(1.0, Config.slinger_interval)
	# 16.12.: hagere Frau im Bauernkleid, Beutel mit Glut an der Hüfte
	use_figure("Female_Peasant", 0.9, {"spine_01": Vector3(0.85, 1.0, 0.85), "neck_01": Vector3(0.9, 1.4, 0.9)}, 0.95,
			{"idle": "Zombie_Idle", "walk": "Walk", "run": "Jog_Fwd"})
	var pouch := SphereMesh.new()
	pouch.radius = 0.1
	pouch.height = 0.2
	pouch.radial_segments = 6
	pouch.rings = 3
	var p := MeshInstance3D.new()
	p.mesh = pouch
	p.material_override = make_mat(Color(0.8, 0.35, 0.1))
	p.position = Vector3(0.16, -0.05, 0.05)
	_fig.attach("pelvis", p)
	add_collision(0.35, 1.3)


func _bar_height() -> float:
	return 1.8


## Außerhalb der Belagerung (oder der Held steht direkt daneben): weglaufen.
func _think(_delta: float) -> Vector3:
	if not player_available():
		return Vector3.ZERO
	return _flee()


func _flee() -> Vector3:
	var away := -flat_to_player()
	if away.length() < 0.05:
		away = Vector3(0, 0, -1)
	away = away.normalized()
	away.z = minf(away.z, 0.2) - 0.4   # weg von der Mauer, in die Dunkelheit
	return away.normalized() * speed * 1.15


## Wer steht gerade so, dass er ihn bewerfen kann? Schützen im Turm, Wachen am Tor, Turmwachen draußen,
## Bewohner vor der Mauer – der nächste zum Tor zuerst.
func _pick_target() -> void:
	_target = null
	_stand = Vector3.INF
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return
	var cands: Array = fort.defense.defenders() + fort.defense.guards()
	for r in fort.residents:
		if r.is_alive() and (r.fight.is_on_watch() or r.is_exposed()) and not cands.has(r):
			cands.append(r)
	var best_d := INF
	for r in cands:
		if not is_instance_valid(r) or not r.is_alive():
			continue
		var stand := _stand_for(r.global_position)
		if stand.distance_to(r.global_position) > Config.slinger_range:
			continue   # zu weit hinter der Mauer
		var d := global_position.distance_to(stand)
		if d < best_d:
			best_d = d
			_target = r
			_stand = stand


## Wurfplatz: draußen vor der Mauer, gut 14 m vom Ziel, etwas seitlich versetzt.
func _stand_for(t: Vector3) -> Vector3:
	var p := t + Vector3(_side * 4.0, 0, -13.0)
	p.z = minf(p.z, -16.0)
	p.x = clampf(p.x, -27.0, 27.0)
	return p


func _siege_think(delta: float) -> Vector3:
	if player_available() and flat_to_player().length() < Config.slinger_flee_range:
		return _flee()
	_pick_t -= delta
	if _pick_t <= 0.0 or (_target != null and (not is_instance_valid(_target) or not _target.is_alive())):
		_pick_t = 1.0
		_pick_target()
	var aim: Node3D = _target
	var stand := _stand
	if aim == null:
		# niemand in Wurfweite: aufs Tor werfen
		aim = siege_gate
		stand = siege_gate.global_position + Vector3(_side * 5.0, 0, -12.0)
	var v := stand - global_position
	v.y = 0
	if v.length() > 1.5 and global_position.distance_to(aim.global_position) > Config.slinger_range * 0.9:
		return v.normalized() * speed
	_throw_t -= delta
	if _throw_t <= 0.45 and not _fig.acting():
		pose("throw", _throw_t)   # holt aus, das Geschoss fliegt im Treffmoment los
	if _throw_t <= 0.0:
		_throw_t = Config.slinger_interval * randf_range(0.85, 1.15)
		_throw(aim)
	var face := aim.global_position - global_position
	model.rotation.y = atan2(face.x, face.z)   # stehen bleiben, zum Ziel schauen
	return Vector3.ZERO


func _throw(aim: Node3D) -> void:
	var shot := Node3D.new()
	shot.set_script(ShotScript)
	get_parent().add_child(shot)
	var is_gate := aim == siege_gate
	var dmg := Config.slinger_gate_damage if is_gate else Config.slinger_damage * power * Config.resident_damage_factor
	shot.launch(global_position + Vector3(0, 1.6, 0), aim, dmg, self, is_gate)
	Sfx.play_at("sling", global_position, 0.0, 0.12)   # 25. Chat (vorher Schuss)
