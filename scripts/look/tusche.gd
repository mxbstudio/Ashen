## Ashen V2 (25.12., Max): dasselbe Spiel, komplett im Tusche-Stil. Beide Fassungen kommen aus demselben Build. Im Web ist V2 eine
## eigene Seite (v2/index.html startet mit „-- --v2“), in der App merkt sich die Datei MARK die Wahl aus dem Hauptmenü (swap). Hier steht alles, was V2 anders macht, außer dem Bild selbst
## (shaders/tusche.gdshader, eingesetzt von darkness.gd). Eigener Spielstand, siehe file().
class_name Tusche

const MARK := "user://v2_an"
static var on := "--v2" in OS.get_cmdline_user_args() or not OS.has_feature("web") and FileAccess.file_exists(MARK)

## Shader, die in V2 mit „#define TUSCHE“ laufen: flache Farben statt Foto-Texturen
const FLAT := ["aschenhaus", "look_ground", "basalt", "impostor", "paths", "nadelteppich", "look_prop", "waechter"]
## Kamera: flacher als in der alten Fassung und mit Tiefe (Blick wie in Max' Vorbild). Die lange Bildseite spannt LONG Grad auf; der Abstand folgt daraus,
## damit beim Helden so viele Meter ins Bild passen wie camera.size sagt (damit rechnet der Rest des Spiels weiter).
const PITCH := -29.0
const LONG := 18.0
## V2 schaut gerade auf das Tor: Es steht oben in der Mitte und das Dorf zieht sich im Bild nach unten. Drehung in Grad, dazu die
## Richtungen am Boden: im Bild nach rechts und zur Kamera hin (sie dreht sich nie).
static var yaw := 0.0 if on else 45.0
static var right := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(yaw))
static var front := Vector3.BACK.rotated(Vector3.UP, deg_to_rad(yaw))
static var label := 1.0           # Schriften mit fester Größe: Maß der Linse, siehe lens()
const WIDTH := 19.0               # m im Bild (alte Fassung 14): mehr Platz um den Helden
const STARTED := "user://v2_gestartet"
const OWN := ["user://mauer_spielstand.json", "user://aschen_erbe.json", "user://einstellungen.json"]
static var _shaders: Array[Shader] = []
static var _tree: SceneTree


## Vor allem anderen (Config._ready): Shader sind geteilt, jedes Material bekommt so die flache Fassung.
static func setup(tree: SceneTree) -> void:
	if not on:
		return
	_tree = tree
	tree.node_added.connect(func(n: Node):
		if n is Label3D or n is Sprite3D:
			_fit.call_deferred(n))
	if not FileAccess.file_exists(STARTED):   # beim ersten Start geht es mit dem Dorf der alten Fassung weiter
		for p in OWN:
			if FileAccess.file_exists(p):
				DirAccess.copy_absolute(p, file(p))
		FileAccess.open(STARTED, FileAccess.WRITE).store_string("1")
	for n in FLAT:
		var s: Shader = load("res://shaders/%s.gdshader" % n)
		s.code = "#define TUSCHE\n" + s.code.replace("blend_mul, fog_disabled, depth_draw_never", "fog_disabled")
		s.set_default_texture_parameter("striche_tex", load("res://assets/look/tusche/striche.png"))
		s.set_default_texture_parameter("rinde_tex", load("res://assets/look/tusche/rinde.webp"))
		_shaders.append(s)


## V2 führt eigene Dateien, damit sich die beiden Dörfer nicht überschreiben.
static func file(path: String) -> String:
	return path.replace(".json", "_v2.json") if on else path


## Zur anderen Fassung wechseln. false = Neustart ging nicht, die App muss von Hand neu geöffnet werden.
static func swap() -> bool:
	if OS.has_feature("web"):
		JavaScriptBridge.eval("location.href = '%s'" % ("./" if on else "v2/"))   # v2/index.html zählt von der Hauptseite aus
		return true
	if on:
		DirAccess.remove_absolute(MARK)
	else:
		FileAccess.open(MARK, FileAccess.WRITE).store_string("1")
	return OS.create_instance([]) != -1


## So weit dreht sich ein Gebäude zur Dorfmitte (höchstens 24°).
static func turn(at: Vector3) -> float:
	return -clampf(at.x / 12.0, -1.0, 1.0) * deg_to_rad(24.0) if on else 0.0


static func dress(m: ShaderMaterial) -> void:
	m.set_shader_parameter("boden_tex", load("res://assets/look/tusche/boden.webp"))
	m.set_shader_parameter("weg_tex", load("res://assets/look/tusche/weg.webp"))
	m.set_shader_parameter("stein_tex", load("res://assets/look/tusche/pflaster.webp"))


static func lens(cam: Camera3D, long_side: float) -> void:
	var half := tan(deg_to_rad(LONG) * 0.5) / long_side        # kurze Bildseite, auf die sich size bezieht
	cam.fov = rad_to_deg(atan(half)) * 2.0
	var dist := cam.size * 0.5 / half
	cam.position = cam.basis.z * dist + Vector3.UP * 0.8
	cam.near = maxf(dist - 75.0, 3.0)
	cam.far = dist + 170.0
	var k := half if cam.keep_aspect == Camera3D.KEEP_HEIGHT else half * long_side
	if not is_equal_approx(k, label):   # Handy gedreht
		label = k
		for n in _tree.root.find_children("*", "SpriteBase3D", true, false) + _tree.root.find_children("*", "Label3D", true, false):
			_fit(n)


## Stelle am Boden unter einem Bildpunkt.
static func ground(cam: Camera3D, at: Vector2) -> Vector3:
	var o := cam.project_ray_origin(at)
	var d := cam.project_ray_normal(at)
	return o + d * (o.y / -minf(d.y, -0.15))


## Schrift und Symbole mit fester Größe wären mit Tiefe im Bild viel zu groß.
static func _fit(n: Variant) -> void:
	if is_instance_valid(n) and n.fixed_size and n.get_script() == null:
		n.pixel_size *= label / n.get_meta("label_k", 1.0)
		n.set_meta("label_k", label)


## Rote und fahle Büsche am Fuß der Bäume (nur Bild). Welcher Baum einen hat, steht mit seiner Nummer fest.
const BUSH := [Color(0.30, 0.085, 0.070), Color(0.37, 0.120, 0.095), Color(0.14, 0.215, 0.215)]
static var _bushes: MultiMesh


static func undergrowth(forest: Node3D, trees: Array, pos: Array) -> void:
	if _bushes == null or not is_instance_valid(forest.get_node_or_null("Busch")):
		_bushes = MultiMesh.new()
		_bushes.transform_format = MultiMesh.TRANSFORM_3D
		_bushes.use_colors = true
		_bushes.mesh = _bush_mesh()
		var mi := MultiMeshInstance3D.new()
		mi.name = "Busch"
		mi.multimesh = _bushes
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 1000.0
		forest.add_child(mi)
	var at: Array[Transform3D] = []
	var col: Array[Color] = []
	for i in trees:
		for k in [0, 0, 1, 0, 2][i % 5]:
			var h := hash(i * 7 + k * 101)
			var a := (h % 628) / 100.0
			var s := 0.75 + (h / 628 % 100) / 140.0
			at.append(Transform3D(Basis(Vector3.UP, a * 3.0).scaled(Vector3(s, s * (0.8 + 0.3 * sin(a)), s)), pos[i] + Vector3(cos(a), 0.0, sin(a)) * (0.9 + 0.5 * s)))
			col.append(BUSH[0 if h % 7 < 3 else 1 if h % 7 < 5 else 2])
	var f := forest.get_tree().get_first_node_in_group("fortress")
	var mid: Vector3 = forest._focus
	for x in range(-11, 12) if mid.z > -10.0 else []:       # freie Fläche im Lager: einzelne Büsche, wo nichts gebaut ist
		for z in range(1, 13):
			var h := hash(x * 57 + z * 911)
			var p := Vector3(x * 5.8 + (h % 40) / 10.0 - 2.0, 0, z * 5.8 + (h / 40 % 40) / 10.0 - 2.0)
			if h / 1600 % 5 > 1 or p.distance_to(mid) > forest._r or absf(p.x) > 63.0 or p.z > 73.0 or absf(p.x) < 5.0 or absf(p.x - 41.0) < 4.0 \
					or Vector2(p.x, p.z - 5.0).length() < 15.0 or f and f.construction.on_building(p):
				continue
			for k in 1 + h % 3:
				var s := 0.8 + (h / (7 + k) % 100) / 150.0
				at.append(Transform3D(Basis(Vector3.UP, float(h % 628 + k)).scaled(Vector3.ONE * s), p + Vector3(k * 1.1, 0, (k % 2) * 0.6)))
				col.append(BUSH[(h / 3 + k / 2) % 3])
	if _bushes.instance_count < at.size():
		_bushes.instance_count = at.size() + 32
	_bushes.visible_instance_count = at.size()
	for i in at.size():
		_bushes.set_instance_transform(i, at[i])
		_bushes.set_instance_color(i, col[i])


## Drei Laubballen, deren abstehende Blätter den gezeichneten Rand machen (rund 1,1 m breit).
static func _bush_mesh() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ball := SphereMesh.new()
	ball.radial_segments = 12
	ball.rings = 6
	ball.radius = 1.0
	ball.height = 2.0
	var arr := ball.get_mesh_arrays()
	for b in [[Vector3(0, 0.26, 0), 0.44], [Vector3(0.36, 0.20, 0.16), 0.33], [Vector3(-0.26, 0.17, 0.30), 0.29]]:
		var stretch: Vector3 = Vector3(1.1, 0.85, 1.1) * b[1]
		var tone := rng.randf_range(0.85, 1.05)
		for i in arr[Mesh.ARRAY_INDEX]:
			st.set_color(Color.WHITE * tone)
			st.set_normal(arr[Mesh.ARRAY_NORMAL][i])
			st.add_vertex(arr[Mesh.ARRAY_VERTEX][i] * stretch + b[0])
		for k in int(110 * b[1] / 0.44):
			var d := Vector3(rng.randfn(), absf(rng.randfn()) * 1.1 - 0.2, rng.randfn()).normalized()
			var o: Vector3 = d * stretch * rng.randf_range(0.93, 1.07) + b[0]
			var tip := (d + Vector3(rng.randfn(), rng.randfn(), rng.randfn()) * 0.7).normalized() * rng.randf_range(0.09, 0.15)
			var side := tip.cross(Vector3(rng.randfn(), rng.randfn(), rng.randfn())).normalized() * tip.length() * 0.4
			st.set_color(Color.WHITE * tone * rng.randf_range(0.7, 1.5))
			st.set_normal(d)
			for q in [o - side, o + tip, o + side]:
				st.add_vertex(q)
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.roughness = 1.0
	m.metallic_specular = 0.0
	st.set_material(m)
	return st.commit()
