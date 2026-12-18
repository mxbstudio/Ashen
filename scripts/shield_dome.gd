## Schild-Kuppel (18.12., Max): solange Schutzwall/Schildwelle hält, steht eine weiß leuchtende Halbkugel um den Träger.
## Blitzt bei abgefangenen Treffern auf, wird mit dem Rest des Schilds blasser und zerspringt hell, wenn er bricht.
## Der Träger braucht shield_left() und shield_max(); ally_shield() ruft on(), take_damage() ruft hit().
class_name ShieldDome
extends Node3D

const MAT := preload("res://shaders/shield_dome.gdshader")
var _dome: ShaderMaterial
var _disc: ShaderMaterial
var _t := 0.0
var _flash := 0.0
var _fade := 1.0


static func on(carrier: Node3D, radius: float) -> void:
	var d: ShieldDome = carrier.get_node_or_null("ShieldDome")
	if d == null:
		d = ShieldDome.new()
		d.name = "ShieldDome"
		d.scale = Vector3.ONE * radius
		carrier.add_child(d)
	d._t = 0.0
	d._fade = 1.0


static func hit(carrier: Node3D) -> void:
	var d: ShieldDome = carrier.get_node_or_null("ShieldDome")
	if d:
		d._flash = 1.0


func _ready() -> void:
	var noise := preload("res://shaders/smoke_noise.png")
	var sphere := SphereMesh.new()
	sphere.is_hemisphere = true
	sphere.radius = 1.0
	sphere.height = 1.0
	sphere.radial_segments = 40
	sphere.rings = 12
	_dome = _add(sphere, noise, false)
	var quad := PlaneMesh.new()
	quad.size = Vector2(3.6, 3.6)
	_disc = _add(quad, noise, true)
	get_child(1).position.y = 0.03


func _add(mesh: Mesh, noise: Texture2D, ground: bool) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = MAT
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("ground", ground)
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return m


func _process(delta: float) -> void:
	var p := get_parent()
	var left: float = p.shield_left()
	if left <= 0.0 and _fade == 1.0:
		_flash = 1.6   # bricht: grell aufblitzen, dann weg
	if left <= 0.0:
		_fade -= delta * 3.0
		if _fade <= 0.0:
			queue_free()
			return
	_t += delta
	_flash = maxf(_flash - delta * 5.0, 0.0)
	var pop := minf(_t / 0.25, 1.0)
	get_child(0).scale = Vector3.ONE * (1.0 + 0.15 * sin(pop * PI)) * pop   # wächst mit kleinem Überschwingen auf
	var s := (0.55 + 0.45 * clampf(left / maxf(p.shield_max(), 1.0), 0.0, 1.0)) * maxf(_fade, 0.0)
	for m in [_dome, _disc]:
		m.set_shader_parameter("strength", s * pop)
		m.set_shader_parameter("flash", _flash)
