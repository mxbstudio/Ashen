## Brecher (18. Chat): langsam, viel Leben, trägt einen Baumstamm als Ramme. Kennt nur ein Ziel: das Tor
## (macht dort ein Vielfaches des Schadens). Lässt sich vom Helden nicht ablenken. Zählt als 3 Angreifer.
## Gegenmittel: gezielt beschießen, Fußangel/Stachelgrube, der Held.
extends EnemyBase

var _ram: Node3D
var _swing := 0.0


func _build() -> void:
	max_hp = Config.hp_breaker
	speed = Config.breaker_speed
	hit_radius = 1.0
	gate_dps = Config.gate_dps_breaker
	_gate_slot = randf_range(-1.0, 1.0)
	xp = Config.xp_breaker
	weight = Config.breaker_weight
	hunts_residents = false
	hunt_damage = 8.0   # wehrt sich nur gegen Bekehrte
	# 16.12.: massiger Riese mit kleinem Kopf, trägt die Ramme mit beiden Armen vor sich
	use_figure("", 2.0, {"spine_02": Vector3(1.35, 1.0, 1.4), "clavicle_l": Vector3(1.0, 1.4, 1.0),
			"clavicle_r": Vector3(1.0, 1.4, 1.0), "upperarm_l": Vector3(1.5, 1.1, 1.5), "upperarm_r": Vector3(1.5, 1.1, 1.5),
			"Head": Vector3(0.55, 0.55, 0.55), "thigh_l": Vector3(1.3, 0.9, 1.3), "thigh_r": Vector3(1.3, 0.9, 1.3)}, 1.45,
			{"idle": "Walk_Carry", "walk": "Walk_Carry", "run": "Walk_Carry", "attack": "", "hurt": ""})
	# Ramme: Baumstamm mit eisernem Kopf, vor dem Körper getragen
	_ram = Node3D.new()
	model.add_child(_ram)
	_ram.position = Vector3(0, 1.4, 0.6)
	var log_mesh := CylinderMesh.new()
	log_mesh.top_radius = 0.22
	log_mesh.bottom_radius = 0.26
	log_mesh.height = 3.0
	log_mesh.radial_segments = 8
	var lg := add_mesh(log_mesh, make_mat(Color(0.35, 0.24, 0.13)), Vector3(0, 0, 0.6), _ram)
	lg.rotation.x = PI / 2.0
	var head := CylinderMesh.new()
	head.top_radius = 0.32
	head.bottom_radius = 0.32
	head.height = 0.4
	head.radial_segments = 8
	var hd := add_mesh(head, make_mat(Color(0.3, 0.3, 0.34)), Vector3(0, 0, 2.1), _ram)
	hd.rotation.x = PI / 2.0
	add_collision(0.9, 2.2)


func _bar_height() -> float:
	return 2.8


## Der Held lenkt ihn nicht ab: solange das Tor steht, gilt nur das Tor.
func _in_siege_mode() -> bool:
	return siege_gate != null and is_instance_valid(siege_gate) and siege_gate.is_intact()


func _siege_think(delta: float) -> Vector3:
	var v := super._siege_think(delta)
	if v == Vector3.ZERO:
		# Rammen: Stamm zurück und vor
		_swing += delta * 2.2
		_ram.position.z = 0.6 + sin(_swing * TAU) * 0.35
		model.rotation.x = 0.0
	else:
		_ram.position.z = lerpf(_ram.position.z, 0.6, 0.1)
	return v


## Ohne Tor (eingebrochen, oder außerhalb einer Belagerung): stapft auf den Helden zu und rammt ihn.
var _hit_cd := 0.0


func _think(delta: float) -> Vector3:
	if not player_available():
		return Vector3.ZERO
	_hit_cd -= delta
	var to_p := flat_to_player()
	if to_p.length() > 1.6 + hit_radius:
		return to_p.normalized() * speed
	if _hit_cd <= 0.0 and not shuns(player.global_position):
		_hit_cd = 2.2
		hurt_player(Config.lost_damage)
		if player.has_method("knockback"):
			player.knockback(to_p.normalized() * 8.0)
		Sfx.play_at("slam", global_position, -6.0)
	return Vector3.ZERO
