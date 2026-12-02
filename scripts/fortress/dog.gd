## Hund (Wunsch Max, achter Chat): wohnt in der Hundehütte und läuft um sie herum.
## 15 s vor einer Belagerung (Config.dog_warning) rennt er zum Tor und bellt – das ist die einzige Warnung
## (das unruhige Flackern und Grollen gibt es nicht mehr). Ohne Hund kommt nur die Meldung am Morgen.
extends Node3D

var barking := false
var _target := Vector3.ZERO
var _wait := 0.0
var _bark_t := 0.0
var _hop := 0.0
var _body: Node3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("dogs")
	_rng.randomize()
	_body = Node3D.new()
	add_child(_body)
	var fur := StandardMaterial3D.new()
	fur.albedo_color = Color(0.55, 0.38, 0.22)
	var dark := StandardMaterial3D.new()
	dark.albedo_color = Color(0.2, 0.14, 0.1)
	_box(Vector3(0.28, 0.26, 0.6), Vector3(0, 0.36, 0), fur)          # Rumpf
	_box(Vector3(0.24, 0.24, 0.26), Vector3(0, 0.55, 0.36), fur)      # Kopf
	_box(Vector3(0.12, 0.1, 0.14), Vector3(0, 0.5, 0.53), dark)       # Schnauze
	for sx in [-0.08, 0.08]:
		_box(Vector3(0.06, 0.12, 0.05), Vector3(sx, 0.71, 0.33), dark) # Ohren
	for sx in [-0.1, 0.1]:
		for sz in [-0.2, 0.2]:
			_box(Vector3(0.07, 0.24, 0.07), Vector3(sx, 0.12, sz), fur)  # Beine
	_box(Vector3(0.05, 0.05, 0.25), Vector3(0, 0.48, -0.38), fur)    # Schwanz
	_target = position


func _box(size: Vector3, pos: Vector3, mat: Material) -> void:
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	m.mesh = bm
	m.material_override = mat
	m.position = pos
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_body.add_child(m)


## Wohin rennt er, wenn er bellt? Kurz vor das Tor (innen), sonst bleibt er an der Hütte.
func _alarm_spot() -> Vector3:
	var gate := get_tree().get_first_node_in_group("gate")
	if gate is Node3D:
		var home: Vector3 = get_parent().global_position
		var d: Vector3 = home - gate.global_position
		d.y = 0.0
		return gate.global_position + d.normalized() * 3.5   # innen vor dem Tor (auf der Seite des Dorfs)
	return get_parent().global_position + Vector3(0, 0, -2.0)


func _process(delta: float) -> void:
	var home: Vector3 = get_parent().global_position if get_parent() is Node3D else global_position
	var speed := 1.2
	if barking:
		_target = _alarm_spot()
		speed = 5.0
		_bark_t -= delta
		if _bark_t <= 0.0:
			_bark_t = 1.6
			Sfx.play("bark", 2.0, 0.1)
			_hop = 0.25
	else:
		_wait -= delta
		if _wait <= 0.0 and global_position.distance_to(_target) < 0.3:
			_wait = _rng.randf_range(1.5, 5.0)
			_target = home + Vector3(_rng.randf_range(-5.0, 5.0), 0, _rng.randf_range(2.5, 6.0))
	var to := _target - global_position
	to.y = 0.0
	if to.length() > 0.15:
		var step := minf(speed * delta, to.length())
		global_position += to.normalized() * step
		_body.rotation.y = atan2(to.x, to.z)
		_body.position.y = absf(sin(Time.get_ticks_msec() / 90.0)) * 0.05
	else:
		_body.position.y = 0.0
	if _hop > 0.0:
		_hop -= delta
		_body.position.y = sin((0.25 - _hop) / 0.25 * PI) * 0.25
