## Dunkelheits-Maske (Wunsch Max, dreizehnter Chat): legt shaders/darkness.gdshader über das 3D-Bild und gibt ihm
## jedes Bild die Lichtquellen (die 48 nächsten zur Kamera), den Nacht-Anteil und die Stelle des Helden.
## An/aus im Werte-Menü (Config.darkness).
extends MeshInstance3D

const MAX_LIGHTS := 48

var player: Node3D
var _mat: ShaderMaterial
var _buf: Array[Vector4] = []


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
	for s in Lights._sources:
		if not is_instance_valid(s):
			continue
		var r: float = s.get_light_radius()
		if is_instance_valid(player) and s.owner == player:
			# Laterne des Helden (vierzehnter Chat, Max: „ich laufe oft im Schwarzen“): auch fast leer zeigt das Bild
			# mindestens den Nahbereich, in dem man Gegner ohnehin sieht (sight_near). Gegner scheuen weiter nur r.
			r = maxf(r, Config.lantern_view_min)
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
	_mat.set_shader_parameter("day_sight", Config.day_sight)
	_mat.set_shader_parameter("night_dark", Config.darkness_night)
	_mat.set_shader_parameter("day_dark", Config.darkness_day)
	_mat.set_shader_parameter("village_dark", Config.darkness_village)
