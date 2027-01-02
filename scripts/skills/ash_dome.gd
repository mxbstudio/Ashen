## Aschekuppel um den Träger des Segens „Bulwark“ (22.12.): steht, solange sein Schild hält. Ein abgefangener Treffer
## brennt einen Fleck in die Asche, beim Brechen zerstäubt sie. (Die weiße Kuppel „Dome of Light“ ist shield_dome.gd.)
class_name AshDome
extends Node3D

const RADIUS := 1.35
var _left := 0.0        # s
var _last := 0.0        # Schild im letzten Bild, um Treffer zu merken
var _flash := 0.0
var _form := 0.0
var _mat: ShaderMaterial
var _flakes: ShaderMaterial


static func on(carrier: Node3D, time: float) -> void:
	var d: AshDome = carrier.get_node_or_null("AshDome")
	if d == null:
		d = AshDome.new()
		d.name = "AshDome"
		carrier.add_child(d)
	d._left = time
	d._last = carrier._shield


func _ready() -> void:
	var s := SphereMesh.new()
	s.is_hemisphere = true
	s.radius = 1.0
	s.height = 1.0
	s.radial_segments = 40
	s.rings = 12
	_mat = AshFx.material(preload("res://shaders/asche_kuppel.gdshader"), 1)
	AshFx.node(self, s, _mat)
	_flakes = AshFx.flakes(self, 26, Vector3(RADIUS, RADIUS * 1.15, RADIUS), true)


func _process(delta: float) -> void:
	_left -= delta
	var shield: float = get_parent()._shield
	if shield < _last:
		_flash = 1.0
		var to_cam := get_viewport().get_camera_3d().global_basis.z   # Seite, die man sieht
		_mat.set_shader_parameter("hit_dir", Vector3(to_cam.x, 0.35, to_cam.z).rotated(Vector3.UP, randf_range(-1.0, 1.0)))
	_last = shield
	_flash = maxf(_flash - delta * 1.8, 0.0)
	if shield <= 0.0 or _left <= 0.0:
		if _form == 1.0:
			ImpactFx.ash(get_parent().get_parent(), global_position + Vector3(0, 0.8, 0), 1.2)
		_form -= delta * 4.0
		if _form <= 0.0:
			queue_free()
			return
	else:
		_form = minf(_form + delta * 5.0, 1.0)
	get_child(0).scale = Vector3(1.0, _form * 1.15, 1.0) * RADIUS   # wölbt sich aus dem Boden
	_mat.set_shader_parameter("strength", _form)
	_mat.set_shader_parameter("flash", _flash)
	_flakes.set_shader_parameter("form", _form)
