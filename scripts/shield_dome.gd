## Lichtkuppel (18.12., Max: „knallweiße, leuchtende Halbkugel um den Helden“, eigener Segen „Dome of Light“):
## steht, solange der Schild des Helden hält. Blitzt bei abgefangenen Treffern auf, wird mit dem Rest des Schilds
## blasser und blitzt beim Brechen grell. Stößt Gegner hinaus; Geschosse (enemy_shot.gd) zerschellen am Rand.
## Der Träger braucht shield_left() und shield_max(); player.light_dome() ruft on(), take_damage() ruft hit().
class_name ShieldDome
extends Node3D

const MAT := preload("res://shaders/shield_dome.gdshader")
var _dome: ShaderMaterial
var _disc: ShaderMaterial
var _t := 0.0
var _flash := 0.0
var _fade := 1.0
var radius := 1.0
var reflect := false   # Abzweigung „Mirror Dome“: zerschellte Geschosse treffen den Werfer


static func on(carrier: Node3D, r: float, mirror: bool) -> void:
	var d: ShieldDome = carrier.get_node_or_null("ShieldDome")
	if d == null:
		d = ShieldDome.new()
		d.name = "ShieldDome"
		d.add_to_group("light_domes")
		carrier.add_child(d)
	d.radius = r
	d.reflect = mirror
	d.scale = Vector3.ONE * r
	d._t = 0.0
	d._fade = 1.0


## Liegt `pos` in einer stehenden Kuppel? Gibt sie zurück (für Geschosse), sonst null.
static func at(tree: SceneTree, pos: Vector3) -> ShieldDome:
	for d: ShieldDome in tree.get_nodes_in_group("light_domes"):
		if d._fade == 1.0 and d.global_position.distance_to(pos) <= d.radius:
			return d
	return null


func hit_shot() -> void:
	_flash = 1.0
	Sfx.play_at("hit", global_position, -8.0)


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
	_push()
	_flash = maxf(_flash - delta * 5.0, 0.0)
	var pop := minf(_t / 0.25, 1.0)
	get_child(0).scale = Vector3.ONE * (1.0 + 0.15 * sin(pop * PI)) * pop   # wächst mit kleinem Überschwingen auf
	var s := (0.55 + 0.45 * clampf(left / maxf(p.shield_max(), 1.0), 0.0, 1.0)) * maxf(_fade, 0.0)
	for m in [_dome, _disc]:
		m.set_shader_parameter("strength", s * pop)
		m.set_shader_parameter("flash", _flash)


## Gegner, die in die Kuppel kommen, prallen ab (jeder höchstens einmal pro Sekunde, damit sie dazwischen zuschlagen können).
func _push() -> void:
	var c := global_position
	var now := Time.get_ticks_msec() / 1000.0
	for e: Node3D in get_tree().get_nodes_in_group("enemies"):
		var to := e.global_position - c
		to.y = 0.0
		if to.length() < radius and e.has_method("knockback") and now >= float(e.get_meta("dome_t", 0.0)):
			e.set_meta("dome_t", now + 1.0)
			e.knockback((to.normalized() if to.length() > 0.1 else Vector3.FORWARD) * Config.dome_push)
			_flash = maxf(_flash, 0.5)
