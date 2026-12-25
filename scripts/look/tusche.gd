## Ashen V2 (25.12., Max): dasselbe Spiel, komplett im Tusche-Stil. Beide Fassungen kommen aus demselben Build. Im Web ist V2 eine
## eigene Seite (v2/index.html startet mit „-- --v2“), in der App merkt sich die Datei MARK die Wahl aus dem Hauptmenü (swap). Hier steht alles, was V2 anders macht, außer dem Bild selbst
## (shaders/tusche.gdshader, eingesetzt von darkness.gd). Eigener Spielstand, siehe file().
class_name Tusche

const MARK := "user://v2_an"
static var on := "--v2" in OS.get_cmdline_user_args() or not OS.has_feature("web") and FileAccess.file_exists(MARK)

## Shader, die in V2 mit „#define TUSCHE“ laufen: flache Farben statt Foto-Texturen
const FLAT := ["aschenhaus", "look_ground", "basalt", "impostor", "paths", "nadelteppich", "look_prop", "waechter", "rundholz", "look_flame"]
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
const WIDTH := 26.0               # m im Bild (alte Fassung 14): der Held ist klein in einem großen Wald; Hochformat 22, sonst wird er am Handy zu klein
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
		_shaders.append(s)


static func width() -> float:
	var s := DisplayServer.window_get_size()
	return WIDTH if s.x > s.y else WIDTH * 0.85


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
