## Ascheklumpen des Schleuderers (18. Chat): fliegt im Bogen auf ein Ziel (Bewohner oder Tor) und trifft es,
## wenn es noch lebt. Sehr einfach gehalten (eine Kugel, keine Physik) – schont die Leistung am Handy.
extends Node3D

var _target: Node3D
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _damage := 0.0
var _by: Node3D
var _t := 0.0
var _dur := 1.0
var _gate := false


func launch(from: Vector3, target: Node3D, damage: float, by: Node3D, gate := false) -> void:
	_from = from
	_target = target
	_damage = damage
	_by = by
	_gate = gate
	_to = _aim()
	_dur = clampf(from.distance_to(_to) / 14.0, 0.5, 1.6)
	var mesh := MeshInstance3D.new()
	var s := SphereMesh.new()
	s.radius = 0.16
	s.height = 0.32
	s.radial_segments = 6
	s.rings = 3
	mesh.mesh = s
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = Color(0.95, 0.45, 0.15)   # glimmende Asche – im Dunkeln zu erkennen
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA   # nach der Dunkelheits-Maske zeichnen
	mesh.material_override = mat
	mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mesh)
	global_position = from


func _aim() -> Vector3:
	if is_instance_valid(_target):
		return _target.global_position + Vector3(0, 1.0, 0)
	return _to


func _process(delta: float) -> void:
	_t += delta
	var k := minf(_t / _dur, 1.0)
	var to := _aim()
	var p := _from.lerp(to, k)
	p.y += sin(k * PI) * (2.0 + _from.distance_to(to) * 0.15)   # Wurfbogen
	global_position = p
	var dome := ShieldDome.at(get_tree(), p)   # Lichtkuppel (18.12.): zerschellt am Rand
	if dome:
		dome.hit_shot()
		if dome.reflect and is_instance_valid(_by) and _by.has_method("take_damage"):
			_by.take_damage(_damage, dome.get_parent())
		queue_free()
		return
	if k < 1.0:
		return
	if is_instance_valid(_target):
		if _gate:
			if _target.has_method("is_intact") and _target.is_intact():
				_target.take_damage(_damage)
				Sfx.play_at("gate", global_position, -12.0)
		elif _target.has_method("is_alive") and _target.is_alive():
			_target.take_damage(_damage, _by if is_instance_valid(_by) else null)
			Sfx.play_at("hit", global_position, -10.0)
	queue_free()
