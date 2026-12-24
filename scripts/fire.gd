## Das Feuer: großes warmes Licht. In seiner Nähe füllt sich die Laterne auf.
## Brennt nur, solange die Festung Holz hat. Wenig Holz -> kleinerer Lichtkreis.
## omen = true lässt es unruhig flackern (Vorzeichen einer Belagerung, Etappe 7).
extends Node3D

@export var light_radius := 10.0      # so weit reicht der Lichtkreis
@export var refill_range := 3.5       # so nah muss der Hüter ran, um aufzufüllen

var _light: OmniLight3D
var _flames: Array[MeshInstance3D] = []
var _ring: MeshInstance3D
var _t := 0.0
var omen := false
var _fort: Node


func _ready() -> void:
	light_radius = Config.fire_light_radius
	refill_range = Config.fire_refill_range
	_build()
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	if _fort == null:
		return light_radius
	if not _fort.is_fire_burning():
		return 0.0
	# unter 5 Holz schrumpft der Lichtkreis
	return light_radius * lerpf(0.55, 1.0, clampf(_fort.wood / 5.0, 0.0, 1.0))


func can_refill_at(pos: Vector3) -> bool:
	if _fort and not _fort.is_fire_burning():
		return false
	return Vector2(pos.x - global_position.x, pos.z - global_position.z).length() <= refill_range


func _build() -> void:
	# Kollision, damit man nicht durchs Feuer läuft
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.9
	cyl.height = 2.0
	shape.shape = cyl
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)

	# Feuerstelle: 3D-Modell mit Max' gemaltem Bild (41. Chat, Bild 4 m breit, Mitte 0,6 m hoch), drei Zungen
	# aus shaders/look_flame.gdshader
	add_child(LookProp.model("3d/feuerstelle", load("res://assets/look/3d/feuerstelle.res"), 4.0,
			Vector2(0.5, 0.5 + 0.6 * LookProp.CAM.y.y / 4.0)))
	for i in 3:
		var q := QuadMesh.new()
		q.size = Vector2(1.7, 2.5) * [1.0, 0.72, 0.55][i]
		q.center_offset.y = q.size.y * 0.5          # Fuß unten, damit die Flamme nach oben wächst
		var flame_mat := ShaderMaterial.new()
		flame_mat.shader = preload("res://shaders/look_flame.gdshader")
		flame_mat.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
		flame_mat.set_shader_parameter("seed", i * 0.37)
		var flame := MeshInstance3D.new()
		flame.mesh = q
		flame.material_override = flame_mat
		flame.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		flame.position = Vector3([0.0, 0.3, -0.28][i], 0.12, [0.0, 0.1, 0.12][i]) + LookProp.CAM.z * 1.1   # vor das Bild
		add_child(flame)
		_flames.append(flame)

	# Auffüll-Bereich als schwacher Ring am Boden
	_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = refill_range - 0.06
	torus.outer_radius = refill_range
	torus.rings = 32
	torus.ring_segments = 3
	_ring.mesh = torus
	var ring_mat := StandardMaterial3D.new()
	ring_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	ring_mat.albedo_color = Color(1, 0.6, 0.25, Config.range_ring_alpha)
	ring_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ring.material_override = ring_mat
	_ring.position.y = 0.03
	_ring.scale.y = 0.1
	add_child(_ring)

	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.6, 0.3)
	_light.omni_range = light_radius * 1.2
	_light.omni_attenuation = 0.7
	_light.light_energy = 2.2
	_light.shadow_enabled = false
	_light.position.y = 2.5
	add_child(_light)


func _process(delta: float) -> void:
	if _fort == null:
		_fort = get_tree().get_first_node_in_group("fortress")
	_t += delta
	var r := get_light_radius()
	if r <= 0.0:
		_light.visible = false
		for f in _flames:
			f.visible = false
		_ring.visible = false
		return
	var flicker := sin(_t * 8.0) * 0.08 + sin(_t * 19.0) * 0.05 + sin(_t * 31.0) * 0.03
	if omen:
		# unruhiges Flackern: Vorzeichen der Belagerung
		flicker += (sin(_t * 5.3) * sin(_t * 13.1)) * 0.45
	var size_k := r / light_radius
	_light.light_energy = 2.2 * (1.0 + flicker) * lerpf(0.6, 1.0, size_k)
	_light.omni_range = r * 1.2 * (1.0 + flicker * 0.3)
	for i in _flames.size():
		var f := _flames[i]
		f.scale = Vector3(size_k, size_k * (1.0 + sin(_t * (9.0 + i * 3.0) + i) * 0.12 + flicker * 0.5), size_k)
