## Tor und Feuerstelle (die übrigen Gebäude: aschenbau.gd): 3D-Modelle aus einfachen Formen. Max übermalt die Ton-Vorlagen im
## Spielwinkel in Midjourney („Retexture“), das Bild wird per look_prop-Shader von vorn zurück aufs Modell gelegt
## (LookProp.model). Aufruf: godot --path . --rendering-driver opengl3 --resolution 1024x1024 -s tools/look/modelle_3d.gd [-- name …]
## → /tmp/vorlage_<name>.png (Ton-Bild, W m breit, Bildmitte C, siehe MODELS) und, sobald Max' Bild
## assets/look/3d/<name>.png da ist, das Mesh assets/look/3d/<name>.res dazu.
extends SceneTree

# Name, Bildbreite W (m), Bildmitte C
const MODELS := {
	"feuerstelle": [4.0, Vector3(0, 0.6, 0)],
	"tor": [13.0, Vector3(-0.6, 4.6, 0)],   # Tor in der Klippe mit Schützensteg, Stufen tor_2 … tor_4 (Mitte = Torachse)
}

var _r: CSGCombiner3D   # das Modell, an dem gerade gebaut wird
var _lvl := 1           # Ausbaustufe des Modells
var _open := false      # Tor ohne Flügel (…_offen, gleiches Bild wie das ganze Tor)


func _initialize() -> void:
	var main := Node3D.new()
	root.add_child(main)
	var clay := StandardMaterial3D.new()
	clay.albedo_color = Color(0.62, 0.6, 0.57)
	clay.roughness = 1.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(1, 1, 1)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(1, 1, 1)
	env.ambient_light_energy = 0.4
	var we := WorldEnvironment.new()
	we.environment = env
	main.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_energy = 0.75
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = 40.0
	main.add_child(sun)
	sun.look_at_from_position(Vector3(8, 20, 18), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.far = 200
	cam.rotation_degrees = Vector3(-35.264, 45, 0)
	main.add_child(cam)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	var names: Array = OS.get_cmdline_user_args()
	if names.is_empty():
		names = MODELS.keys()
		names += ["tor_offen", "tor_2", "tor_2_offen", "tor_3", "tor_3_offen", "tor_4", "tor_4_offen"]
	for full in names:
		_open = full.ends_with("_offen")
		var name: String = full.trim_suffix("_offen")
		var base: String = name
		_lvl = 1
		if name.begins_with("tor_"):
			base = name.left(-2)
			_lvl = int(name.right(1))
		var w: float = MODELS[base][0]
		var c: Vector3 = MODELS[base][1]
		cam.size = w
		cam.position = c + cam.transform.basis.z * 80.0
		_r = CSGCombiner3D.new()
		_r.material_override = clay
		main.add_child(_r)
		call("_m_" + base)
		for i in 10:
			await process_frame
		if FileAccess.file_exists("res://assets/look/3d/%s.png" % name):
			ResourceSaver.save(_r.bake_static_mesh(), "res://assets/look/3d/%s.res" % full, ResourceSaver.FLAG_COMPRESS)
		root.get_viewport().get_texture().get_image().save_png("/tmp/vorlage_%s.png" % full)
		print(name, " W ", w, " anchor ", Vector2(0.5 - c.dot(cam.transform.basis.x) / w, 0.5 + c.dot(cam.transform.basis.y) / w))
		_r.free()
	quit()


# --- Bausteine ---------------------------------------------------------------------------------------------------

func _box(p: Vector3, s: Vector3, cut := false) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = s
	b.position = p
	if cut:
		b.operation = CSGShape3D.OPERATION_SUBTRACTION
	_r.add_child(b)
	return b


func _cyl(p: Vector3, r: float, h: float, axis := "y", cut := false, cone := false) -> CSGCylinder3D:
	var c := CSGCylinder3D.new()
	c.radius = r
	c.height = h
	c.sides = 12
	c.position = p
	c.cone = cone   # Turmdach
	if axis == "x":
		c.rotation.z = PI / 2
	elif axis == "z":
		c.rotation.x = PI / 2
	if cut:
		c.operation = CSGShape3D.OPERATION_SUBTRACTION
	_r.add_child(c)
	return c


func _ball(p: Vector3, r: float, squash := 1.0) -> void:
	var s := CSGSphere3D.new()
	s.radius = r
	s.radial_segments = 14
	s.rings = 8
	s.position = p
	s.scale.y = squash
	_r.add_child(s)


func _barrel(p: Vector3, s := 1.0) -> void:
	_cyl(p + Vector3(0, 0.45 * s, 0), 0.32 * s, 0.9 * s)


func _m_feuerstelle() -> void:
	for i in 10:
		var a := TAU * i / 10.0
		_ball(Vector3(cos(a), 0.15, sin(a)) * Vector3(1.1, 1, 1.1) + Vector3(0, 0.15, 0), 0.28, 0.7)
	for i in 5:   # Scheite als Zelt
		var a := TAU * i / 5.0
		var l := _cyl(Vector3(cos(a) * 0.3, 0.45, sin(a) * 0.3), 0.08, 1.0)
		l.rotation = Vector3(-sin(a) * 0.5, 0, cos(a) * 0.5)


## Das Tor in der Klippe (gate.gd, Stufe 1 Holztor … 4 Eisentor) mit dem Schützensteg darüber (gate_nest.gd, 2 Plätze
## je Stufe). Ursprung = Tormitte am Boden (im Spiel z = -12), +z = Lagerseite (die sieht die Kamera). Die Vorlage hatte
## links noch ein Stück Basaltwand (nur als Hilfe für Midjourney). tor[_N]_offen = ohne Flügel (Tor zerbrochen).
func _m_tor() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var plank := 0.29 if _lvl == 1 else 0.36
	for side in [-1, 1]:   # zwei Flügel, je 2,9 m breit, 6,3 m hoch
		var x0: float = side * 1.5
		if _lvl >= 2:   # Torpfosten
			_box(Vector3(side * 3.1, 3.4, 0.1), Vector3(0.4, 6.8, 0.5))
		if _open:
			continue
		var n := int(2.9 / plank)
		for i in n:   # senkrechte Bohlen, Stufe 1 grob und ungleich lang
			var hgt := 6.3 - (rng.randf_range(0.0, 0.35) if _lvl == 1 else 0.0)
			_box(Vector3(x0 - 1.45 + plank * (i + 0.5), hgt / 2.0, 0), Vector3(plank - 0.03, hgt, 0.22 + 0.06 * mini(_lvl, 2)))
		var face := 0.16 + 0.03 * mini(_lvl, 2)
		var bars := [0.9, 5.2] if _lvl == 1 else [0.7, 3.1, 5.5]
		for y in bars:   # Querriegel innen
			_box(Vector3(x0, y, face), Vector3(2.8, 0.3 if _lvl > 1 else 0.24, 0.12))
		for k in range(bars.size() - 1):   # Strebe (Z-Form)
			var a: float = bars[k] + 0.2
			var b: float = bars[k + 1] - 0.2
			var st := _box(Vector3(x0, (a + b) / 2.0, face), Vector3(0.22, sqrt(pow(b - a, 2) + 6.0), 0.1))
			st.rotation.z = -side * atan2(2.45, b - a)
		if _lvl >= 3:   # Eisenbänder, Nägel, große Angeln
			for y in [1.2, 3.1, 5.0]:
				_box(Vector3(x0, y, face + 0.08), Vector3(2.8, 0.28 if _lvl == 3 else 0.45, 0.04))
				for j in 7:
					_ball(Vector3(x0 - 1.2 + j * 0.4, y, face + 0.11), 0.05)
				_box(Vector3(side * 2.75, y, face + 0.1), Vector3(0.5, 0.4, 0.06))
		if _lvl >= 4:   # Eisenplatten mit Nietreihen, Eckbeschläge
			for y in [2.15, 4.05]:
				_box(Vector3(x0, y, face + 0.07), Vector3(2.7, 1.3, 0.03))
				for j in 5:
					_ball(Vector3(x0 - 1.1 + j * 0.55, y + 0.5, face + 0.1), 0.06)
					_ball(Vector3(x0 - 1.1 + j * 0.55, y - 0.5, face + 0.1), 0.06)
			for y in [0.3, 6.0]:
				_box(Vector3(x0 + side * 1.2, y, face + 0.1), Vector3(0.5, 0.5, 0.05))
	if _lvl >= 2 and not _open:   # Sperrbalken in Haken über beide Flügel
		_box(Vector3(0, 2.6, 0.55), Vector3(5.2, 0.32, 0.3))
		for x in [-2.2, -0.6, 0.6, 2.2]:
			_box(Vector3(x, 2.45, 0.45), Vector3(0.14, 0.5, 0.5))
	if _lvl >= 4 and not _open:   # zweiter Balken
		_box(Vector3(0, 4.4, 0.55), Vector3(5.2, 0.32, 0.3))
	# Schützensteg (im Spiel z = -12,5 → hier -0,5)
	var top := 6.8
	var deep := 1.2 if _lvl == 1 else (1.8 if _lvl < 3 else 2.6)
	var zc := -1.4 + deep / 2.0
	_box(Vector3(0, top - 0.09, zc), Vector3(6.4, 0.18, deep))   # Bohlen
	for z in [-1.3, -1.4 + deep - 0.1]:
		_box(Vector3(0, top - 0.35, z), Vector3(6.4, 0.3, 0.3))   # Tragbalken
	for x in [-2.6, 2.6]:   # Streben in den Fels
		_box(Vector3(x, top - 1.6, zc), Vector3(0.2, 3.2, 0.2)).rotation.z = signf(x) * 0.5
	if _lvl == 1:   # Brüstung: Pfosten und eine Stange
		_box(Vector3(0, top + 1.0, -1.35), Vector3(6.4, 0.12, 0.12))
		for x in [-2.8, -1.5, 0.0, 1.5, 2.8]:
			_box(Vector3(x, top + 0.5, -1.35), Vector3(0.14, 1.0, 0.14))
	else:   # Brustwehr aus Bohlen, Stufe 3 mit Schilden, Stufe 4 mit Zinnen
		_box(Vector3(0, top + 0.6, -1.35), Vector3(6.4, 1.2, 0.14))
		if _lvl >= 4:
			for x in [-2.6, -1.3, 0.0, 1.3, 2.6]:
				_box(Vector3(x, top + 1.45, -1.35), Vector3(0.7, 0.5, 0.16))
		if _lvl >= 3:
			for x in [-2.0, 0.65, 2.3]:
				_cyl(Vector3(x, top + 0.65, -1.22), 0.36, 0.08, "z")
			_box(Vector3(0, top + 0.5, 1.15), Vector3(6.4, 0.1, 0.1))   # Geländer hinten
			for x in [-2.8, 0.0, 2.8]:
				_box(Vector3(x, top + 0.25, 1.15), Vector3(0.1, 0.5, 0.1))
			_barrel(Vector3(2.4, top, 0.5), 0.7)   # Pfeilfass
			for k in 4:
				_box(Vector3(2.4 + k * 0.05 - 0.08, top + 0.8, 0.5), Vector3(0.03, 0.5, 0.03))
	if _lvl >= 4:   # Schutzdach auf Pfosten und Kohlebecken
		for x in [-2.9, 2.9]:
			_box(Vector3(x, top + 1.4, 1.0), Vector3(0.16, 2.8, 0.16))
		_box(Vector3(0, top + 2.65, -0.1), Vector3(6.8, 0.12, 2.9)).rotation.x = -0.25
		_cyl(Vector3(-1.4, top + 0.5, 0.4), 0.08, 1.0)
		_cyl(Vector3(-1.4, top + 1.1, 0.4), 0.35, 0.3, "y", false, true).rotation.x = PI
	for y in range(1, int(top)):   # Leiter an der Westwand
		_box(Vector3(-2.85, y, 0.8), Vector3(0.08, 0.06, 0.6))
	for z in [0.5, 1.1]:
		_box(Vector3(-2.85, top / 2.0, z), Vector3(0.1, top, 0.1))
