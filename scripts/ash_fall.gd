## Asche als echte 3D-Teilchen (20. Chat, Wunsch Max): ein Netz aus Config.look_ash_count kleinen Vierecken, die der
## Shader shaders/ash.gdshader allein aus Zeit und Nummer bewegt (trudeln, landen, verglimmen). Das Skript baut nur das
## Netz und gibt dem Shader jedes Bild Lichter, Held und Kamera. Die Lichter bekommt es von
## darkness.gd (dieselben Werte wie die Dunkelheit, damit Asche genau dort leuchtet, wo es hell ist).
extends MeshInstance3D

const MAX_LIGHTS := 12

var _mat: ShaderMaterial
var _count := -1
var _buf: Array[Vector4] = []
# Funken über Feuern (20. Chat): eigenes kleines Netz mit shaders/sparks.gdshader, 8 Flammen × bis zu 40 Funken
const SPARK_MAX := 40
var _sparks: MeshInstance3D
var _spark_mat: ShaderMaterial
var _spark_src: Array[Vector4] = []


func _ready() -> void:
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/ash.gdshader")
	_mat.render_priority = Material.RENDER_PRIORITY_MIN + 3   # nach der Dunkelheit (MIN+1) zeichnen: liegt im Licht darüber
	material_override = _mat
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	custom_aabb = AABB(Vector3(-5000, -50, -5000), Vector3(10000, 100, 10000))   # nie wegschneiden
	_buf.resize(MAX_LIGHTS)
	top_level = true
	global_transform = Transform3D.IDENTITY
	_spark_mat = ShaderMaterial.new()
	_spark_mat.shader = load("res://shaders/sparks.gdshader")
	_spark_mat.render_priority = Material.RENDER_PRIORITY_MIN + 3
	_sparks = MeshInstance3D.new()
	_sparks.mesh = _quads(8 * SPARK_MAX)
	_sparks.material_override = _spark_mat
	_sparks.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sparks.custom_aabb = custom_aabb
	_sparks.top_level = true
	add_child(_sparks)
	_sparks.global_transform = Transform3D.IDENTITY
	_spark_src.resize(8)


## Netz neu bauen, wenn sich die Anzahl ändert (Werte-Menü). Jede Flocke = 2 Dreiecke, ihre Nummer steht in UV2.x.
func _build(n: int) -> void:
	_count = n
	if n <= 0:
		mesh = null
		return
	mesh = _quads(n)
	_mat.set_shader_parameter("count", n)


## n Vierecke (je 2 Dreiecke) mit der Nummer in UV2.x – für Asche und Funken.
func _quads(n: int) -> ArrayMesh:
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var uv2s := PackedVector2Array()
	var idx := PackedInt32Array()
	verts.resize(n * 4)
	uvs.resize(n * 4)
	uv2s.resize(n * 4)
	idx.resize(n * 6)
	var corners := [Vector2(-0.5, -0.5), Vector2(0.5, -0.5), Vector2(0.5, 0.5), Vector2(-0.5, 0.5)]
	for i in n:
		for c in 4:
			var p: Vector2 = corners[c]
			verts[i * 4 + c] = Vector3(p.x, p.y, 0.0)
			uvs[i * 4 + c] = Vector2(p.x + 0.5, 0.5 - p.y)
			uv2s[i * 4 + c] = Vector2(float(i), 0.0)
		var b := i * 4
		idx[i * 6] = b
		idx[i * 6 + 1] = b + 1
		idx[i * 6 + 2] = b + 2
		idx[i * 6 + 3] = b
		idx[i * 6 + 4] = b + 2
		idx[i * 6 + 5] = b + 3
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_TEX_UV2] = uv2s
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	m.custom_aabb = custom_aabb
	return m


## Von darkness.gd jedes Bild aufgerufen. lights = Lichter nach Abstand zum Helden sortiert (Vector4 x, z, Radius, Art).
func update(lights: Array[Vector4], n: int, hero: Vector3, lamp_pos: Vector2, lamp_r: float, sparks: Array = []) -> void:
	_update_sparks(sparks)
	var on: bool = Config.look_ash and Config.look_ash_count > 0
	if mesh and not on:
		mesh = null   # Netz weg, Funken (Kind) bleiben sichtbar
		_count = -1
	if not on:
		return
	var fort := get_tree().get_first_node_in_group("fortress")
	var rain: bool = fort != null and fort.ash_rain()   # 16.12.: Ascheregen – dichter
	var want := clampi(roundi(Config.look_ash_count * (Config.rain_flakes if rain else 1.0) * Config.eco(1.0, 0.5) * (0.4 if Lights.below else 1.0)), 0, 6000)
	if want != _count:
		_build(want)
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	var k := mini(n, MAX_LIGHTS)
	for i in MAX_LIGHTS:
		_buf[i] = lights[i] if i < k else Vector4.ZERO
	_mat.set_shader_parameter("lights", _buf)
	_mat.set_shader_parameter("light_count", k)
	_mat.set_shader_parameter("lamp_pos", lamp_pos)
	_mat.set_shader_parameter("lamp_r", lamp_r)
	_mat.set_shader_parameter("hero", hero)
	# Kasten an der Kamera ausrichten: rechts und oben im Bild, auf den Boden gelegt
	var bx := cam.global_transform.basis
	var r := Vector2(bx.x.x, bx.x.z).normalized()
	var f := Vector2(-bx.z.x, -bx.z.z).normalized()
	_mat.set_shader_parameter("axis_r", r)
	_mat.set_shader_parameter("axis_f", f)
	var vp := get_viewport().get_visible_rect().size
	var aspect: float = 1.0 if cam.keep_aspect == Camera3D.KEEP_WIDTH else vp.x / maxf(vp.y, 1.0)
	# Kasten nach dem Zoom ohne Dash-Kick (20.12., Max): ändert sich der Kasten, rutschen alle Flocken mit –
	# der Kick (camera_rig.kick) ließ die Asche beim Dash kurz schneller fallen
	var w: float = Config.camera_width * aspect
	var h: float = w * vp.y / maxf(vp.x, 1.0)
	var sin_p := maxf(absf(bx.z.y), 0.2)   # Neigung der Kamera
	# Bildhöhe am Boden = h / sin(Neigung); dazu Platz für Flocken hoch oben, die weiter unten im Bild erscheinen
	var cot := sqrt(maxf(1.0 - sin_p * sin_p, 0.0)) / sin_p
	var depth := h / sin_p + Config.look_ash_top * cot * 1.2 + 3.0
	_mat.set_shader_parameter("box", Vector2(w + 3.0, depth))
	# hoch fliegende Flocken erscheinen im Bild weiter oben als ihr Fußpunkt -> Kasten zur Kamera hin verschieben
	_mat.set_shader_parameter("box_shift", Vector2(0.0, -Config.look_ash_top * cot * 0.5 - 0.05 * h / sin_p))
	_mat.set_shader_parameter("px_world", cam.size * aspect / maxf(vp.x, 1.0))
	_mat.set_shader_parameter("fall", Config.look_ash_fall)
	_mat.set_shader_parameter("top", Config.look_ash_top)
	_mat.set_shader_parameter("flake", Config.look_ash_size)
	_mat.set_shader_parameter("bright", Config.look_ash_bright)
	_mat.set_shader_parameter("lie", Config.look_ash_lie)
	_mat.set_shader_parameter("night", Lights.night)
	_mat.set_shader_parameter("tilt_on", 1.0 if Config.miniature else 0.0)
	_mat.set_shader_parameter("tilt_inner", Config.miniature_inner)
	_mat.set_shader_parameter("tilt_soft", Config.miniature_soft)


## Funken: Flammen-Stellen (x, y, z, Art) der nächsten Feuer, von darkness.gd.
func _update_sparks(src: Array) -> void:
	var per := clampi(Config.look_sparks / Config.eco(1, 2), 0, SPARK_MAX)
	_sparks.visible = per > 0 and not src.is_empty()
	if not _sparks.visible:
		return
	var k := mini(src.size(), 8)
	for i in 8:
		_spark_src[i] = src[i] if i < k else Vector4.ZERO
	_spark_mat.set_shader_parameter("src", _spark_src)
	_spark_mat.set_shader_parameter("src_count", k)
	_spark_mat.set_shader_parameter("per_src", per)
	_spark_mat.set_shader_parameter("night", Lights.night)
	var cam := get_viewport().get_camera_3d()
	if cam:
		var vp := get_viewport().get_visible_rect().size
		var w: float = cam.size if cam.keep_aspect == Camera3D.KEEP_WIDTH else cam.size * vp.x / maxf(vp.y, 1.0)
		_spark_mat.set_shader_parameter("px_world", w / maxf(vp.x, 1.0))
	_spark_mat.set_shader_parameter("tilt_on", 1.0 if Config.miniature else 0.0)
	_spark_mat.set_shader_parameter("tilt_inner", Config.miniature_inner)
	_spark_mat.set_shader_parameter("tilt_soft", Config.miniature_soft)
