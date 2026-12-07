## 27. Chat (Wunsch Max): Fackel eines Belagerers. Hängt nicht am Gegner selbst, sondern folgt ihm (eigener Knoten in der
## Welt) – so bleibt sie sichtbar, auch wenn sein Körper im Dunkeln ausgeblendet ist, und fällt bei seinem Tod zu Boden,
## wo sie noch ein paar Sekunden brennt. Zählt als Licht (Lights): darin sieht man die Angreifer kommen.
extends Node3D

var holder: Node3D = null
var _side := 1.0
var _height := 1.8
var _dropped := 0.0                # > 0: liegt am Boden, brennt noch so lange
var _flame: MeshInstance3D
var _t := 0.0


func setup(e: Node3D, height: float, side: float) -> void:
	holder = e
	_height = height
	_side = side


func _ready() -> void:
	set_meta("light_kind", 1.0)   # wie eine Fackel (Farbe im Dunkelheits-Shader)
	var stick := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.045
	cm.bottom_radius = 0.035
	cm.height = 1.1
	cm.radial_segments = 5
	cm.rings = 1
	stick.mesh = cm
	var wm := StandardMaterial3D.new()
	wm.albedo_color = Color(0.12, 0.08, 0.05)
	stick.material_override = wm
	stick.position.y = -0.55
	add_child(stick)
	_flame = MeshInstance3D.new()
	var fm := SphereMesh.new()
	fm.radius = 0.14
	fm.height = 0.4
	fm.radial_segments = 6
	fm.rings = 3
	_flame.mesh = fm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.55, 0.15)
	_flame.material_override = m
	_flame.position.y = 0.12
	add_child(_flame)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	var r := Config.siege_torch_radius * (0.95 + 0.05 * sin(_t * 9.0))
	if _dropped > 0.0:
		r *= clampf(_dropped / 3.0, 0.0, 1.0) * 0.7
	return r


func _process(delta: float) -> void:
	_t += delta
	_flame.scale = Vector3(1.0, 1.0 + 0.15 * sin(_t * 13.0), 1.0)
	if _dropped > 0.0:
		_dropped -= delta
		if _dropped <= 0.0:
			queue_free()
		return
	if holder == null or not is_instance_valid(holder) or not holder.is_alive():
		_drop()
		return
	var model: Node3D = holder.get("model")
	var a: float = model.rotation.y if model else 0.0
	var right := Vector3(cos(a), 0, -sin(a))
	var fwd := Vector3(sin(a), 0, cos(a))
	var k: float = model.scale.x if model else 1.0
	global_position = holder.global_position + right * (-_side) * (holder.hit_radius + 0.15) + fwd * 0.2 \
			+ Vector3(0, _height * k, 0)
	rotation = Vector3(0.25, a, 0)


func _drop() -> void:
	_dropped = Config.siege_torch_burn
	holder = null
	global_position.y = 0.15
	rotation = Vector3(PI / 2.0 - 0.1, randf() * TAU, 0)
