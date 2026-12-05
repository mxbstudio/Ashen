## Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): legt shaders/darkness.gdshader über das 3D-Bild und gibt ihm
## jedes Bild die Lichtquellen (die 48 nächsten zur Kamera), den Nacht-Anteil und die Stelle des Helden.
## An/aus im Werte-Menü (Config.darkness).
extends MeshInstance3D

const MAX_LIGHTS := 48

var player: Node3D
var _mat: ShaderMaterial
var _buf: Array[Vector4] = []
var _view_dir := Vector2(0, 1)       # geglättete Blickrichtung des Helden (dreht weich mit)


func _ready() -> void:
	var q := QuadMesh.new()
	q.size = Vector2(1, 1)
	mesh = q
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/darkness.gdshader")
	_mat.render_priority = Material.RENDER_PRIORITY_MIN   # vor Schrift, Flammen und Augen zeichnen
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	extra_cull_margin = 16384.0   # nie wegschneiden (die Ecken setzt der Shader)
	_buf.resize(MAX_LIGHTS)


func _process(_delta: float) -> void:
	visible = Config.darkness
	if not visible:
		return
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	global_position = cam.global_position + (-cam.global_transform.basis.z) * 2.0   # immer vor der Kamera
	var focus: Vector3 = player.global_position if is_instance_valid(player) else cam.global_position
	var list := []
	var lamp_r := 0.0
	for s in Lights._sources:
		if not is_instance_valid(s):
			continue
		if s.is_in_group("hero_lantern"):
			lamp_r = s.get_light_radius()   # die Laterne des Helden leuchtet nur in sein Blickfeld (Shader)
			continue
		var r: float = s.get_light_radius()
		if r <= 0.0:
			continue
		var p: Vector3 = s.global_position
		list.append([Vector2(p.x - focus.x, p.z - focus.z).length() - r, Vector4(p.x, p.z, r, 1.0)])
	if list.size() > MAX_LIGHTS:
		list.sort_custom(func(a, b): return a[0] < b[0])
	var n := mini(list.size(), MAX_LIGHTS)
	for i in MAX_LIGHTS:
		_buf[i] = list[i][1] if i < n else Vector4.ZERO
	_mat.set_shader_parameter("lights", _buf)
	_mat.set_shader_parameter("light_count", n)
	_mat.set_shader_parameter("night", Lights.night)
	_mat.set_shader_parameter("hero", focus)
	if is_instance_valid(player) and player.get("view_dir") is Vector3:
		var f: Vector3 = player.view_dir   # dieselbe Richtung wie in der Logik (Lights.in_hero_view)
		_view_dir = Vector2(f.x, f.z).normalized()
	_mat.set_shader_parameter("view_dir", _view_dir)
	_mat.set_shader_parameter("view_cos", cos(deg_to_rad(minf(Config.hero_view_angle, 360.0) * 0.5)))
	_mat.set_shader_parameter("view_back", Config.hero_view_back)
	_mat.set_shader_parameter("lamp_r", lamp_r)
	_mat.set_shader_parameter("lamp_behind", Config.hero_lamp_behind)
	_mat.set_shader_parameter("lamp_all", 1.0 if Config.hero_lamp_all else 0.0)
	_mat.set_shader_parameter("view_only", 1.0 if Config.hero_view_only else 0.0)
	_mat.set_shader_parameter("view_offset", Config.hero_view_offset)
	_mat.set_shader_parameter("day_sight", Config.day_sight)
	_mat.set_shader_parameter("night_dark", Config.darkness_night)
	_mat.set_shader_parameter("day_dark", Config.darkness_day)
	_mat.set_shader_parameter("village_dark", Config.darkness_village)
