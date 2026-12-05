## Aschesturm (20. Chat): Wirbel aus Glut und Asche. Schadet allen Gegnern darin über Zeit, verlangsamt sie,
## und Brand springt im Sturm von einem Gegner auf die anderen über. Mit „Wanderwirbel“ folgt er dem Helden.
extends Node3D

var combat: Node
var radius := 3.0
var time_left := 3.0
var dps := 6.0
var follow: Node3D = null          # Wanderwirbel: folgt dem Helden
var ctx := {}
var _tick := 0.0
var _mesh: MeshInstance3D
var _mat: StandardMaterial3D
var _total := 3.0


func _ready() -> void:
	add_to_group("ash_storms")
	_total = time_left
	_mat = StandardMaterial3D.new()
	_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mat.albedo_color = Color(0.55, 0.3, 0.15, 0.32)
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mesh = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = radius * 1.05
	cm.bottom_radius = radius * 0.8
	cm.height = 2.2
	cm.radial_segments = 24
	cm.cap_top = false
	cm.cap_bottom = false
	_mesh.mesh = cm
	_mesh.material_override = _mat
	_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_mesh.position.y = 1.1
	add_child(_mesh)
	# Glutfetzen, die im Kreis wirbeln
	var em := StandardMaterial3D.new()
	em.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	em.albedo_color = Color(1.0, 0.45, 0.1)
	for i in 10:
		var b := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.12, 0.12, 0.12)
		b.mesh = bm
		b.material_override = em
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var a := TAU * i / 10.0
		var r := radius * (0.4 + 0.55 * fmod(i * 0.37, 1.0))
		b.position = Vector3(cos(a) * r, 0.3 + fmod(i * 0.61, 1.0) * 1.8, sin(a) * r)
		_mesh.add_child(b)


func _process(delta: float) -> void:
	time_left -= delta
	if follow and is_instance_valid(follow):
		global_position = global_position.lerp(Vector3(follow.global_position.x, 0, follow.global_position.z), minf(1.0, delta * 6.0))
	_mesh.rotation.y += delta * 5.0
	_mat.albedo_color.a = 0.32 * clampf(time_left / 0.5, 0.0, 1.0) * clampf((_total - time_left) / 0.2, 0.0, 1.0)
	if time_left <= 0.0 or combat == null or not is_instance_valid(combat):
		queue_free()
		return
	_tick -= delta
	if _tick > 0.0:
		return
	_tick = 0.5
	var inside := []
	var burn_dps := 0.0
	for e in combat.enemies():
		var d := Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length()
		if d <= radius + e.hit_radius:
			inside.append(e)
			if e.is_burning():
				burn_dps = maxf(burn_dps, 3.0)
	for e in inside:
		if not is_instance_valid(e) or not e.is_alive():
			continue
		combat.hit(e, dps * 0.5, ctx)
		if is_instance_valid(e) and e.is_alive():
			if e.has_method("slow"):
				e.slow(Config.ashstorm_slow)
			if burn_dps > 0.0 and not e.is_burning():
				e.ignite(burn_dps, Config.ember_burn_time)   # Brand springt über
