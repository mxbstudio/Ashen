## Erscheinen (18.12., Max, Video „Make spawns juicy“): 1 Glutrisse im Boden warnen, 2 ein dunkler Aschestrudel öffnet
## sich und saugt Funken ein, 3 die Gegner steigen aus dem Boden (EnemyBase.rise), 4 Asche spritzt im Ring auf, nah am
## Helden mit Kamerastoß, 5 erst dann glühen ihre Augen auf. Räumt sich selbst ab.
class_name SpawnRift
extends Node3D

const WARN := 1.0                  # s Glutrisse, bevor jemand kommt
const LIFE := 2.8                  # s bis der Strudel verloschen ist

var _t := 0.0
var _mat: ShaderMaterial
var _arrive: Callable              # erzeugt die Gegner (vom Spawner)
var _size := 1.0
var _burst := false


## Öffnet an pos einen Riss; nach WARN ruft er arrive auf (dort steigen die Gegner auf).
static func open_at(parent: Node, pos: Vector3, arrive: Callable, size := 1.0) -> void:
	var r := SpawnRift.new()
	r._arrive = arrive
	r._size = size
	parent.add_child(r)
	r.global_position = pos
	if Config.impact <= 0.0:   # Wucht aus: sofort, ohne Bild
		r._t = WARN
		arrive.call()
		r.queue_free()


func _ready() -> void:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * 4.2 * _size
	var mi := MeshInstance3D.new()
	mi.mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/rift.gdshader")
	_mat.set_shader_parameter("seed", randf() * 50.0)
	_mat.render_priority = Material.RENDER_PRIORITY_MIN + 2   # nach der Dunkelheit: Glut glimmt auch im Finstern
	mi.material_override = _mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.05
	add_child(mi)
	Sfx.play_at("omen", global_position, -10.0, 0.15)


func _process(delta: float) -> void:
	var was := _t
	_t += delta
	_mat.set_shader_parameter("open", clampf(_t / WARN, 0.0, 1.0))
	var sw := clampf((_t - WARN * 0.75) / 0.35, 0.0, 1.0)
	_mat.set_shader_parameter("swirl", sw * clampf((LIFE - _t) / 0.9, 0.0, 1.0))
	_mat.set_shader_parameter("fade", clampf((LIFE - _t) / 0.6, 0.0, 1.0))
	if was < WARN * 0.75 and _t >= WARN * 0.75:   # Strudel öffnet sich: Funken werden hineingezogen
		_suck()
	if was < WARN and _t >= WARN:
		_arrive.call()
	if not _burst and _t >= WARN + EnemyBase.RISE_UP:   # alle sind oben: Asche spritzt im Ring auf
		_burst = true
		ImpactFx.shockwave(get_parent(), global_position + Vector3(0, 0.2, 0), 0.45 * _size)
		ImpactFx.dust(get_parent(), global_position, Vector3.UP)
		Sfx.play_at("slam", global_position, -8.0, 0.1)
		var pl := get_tree().get_first_node_in_group("player") as Node3D
		if pl and pl.global_position.distance_to(global_position) < 12.0:
			get_tree().call_group("camera", "impact", 0.35)
	if _t >= LIFE:
		queue_free()


## Glutfunken ringsum, die in die Mitte gezogen werden.
func _suck() -> void:
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.amount = 26
	p.lifetime = 0.6
	p.explosiveness = 0.6
	p.local_coords = true
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3.UP
	p.emission_ring_radius = 2.0 * _size
	p.emission_ring_inner_radius = 1.4 * _size
	p.emission_ring_height = 0.1
	p.gravity = Vector3.ZERO
	p.radial_accel_min = -9.0
	p.radial_accel_max = -6.0
	p.direction = Vector3.UP
	p.spread = 20.0
	p.initial_velocity_min = 0.3
	p.initial_velocity_max = 0.8
	var fade := Gradient.new()
	fade.set_color(0, Color(1.0, 0.6, 0.2, 0.0))
	fade.add_point(0.3, Color(1.0, 0.7, 0.3, 1.0))
	fade.set_color(fade.get_point_count() - 1, Color(1.0, 0.4, 0.1, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(0.09, 0.09)
	q.material = ImpactFx.dot_material()
	p.mesh = q
	p.position.y = 0.15
	add_child(p)
	p.emitting = true
