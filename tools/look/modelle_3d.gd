## 40. Chat (Max' Idee): 3D-Modelle aus einfachen Formen für Häuser und Gebäude. Max übermalt die Ton-Vorlagen im
## Spielwinkel in Midjourney („Retexture“, gern 6 auf einer Übersicht), das Bild wird per look_prop-Shader von vorn
## zurück aufs Modell gelegt (LookProp.model). Tür/Vorderseite auf +z, rechte Seite +x (die Seiten, die die Kamera sieht).
## 41. Chat: jede Ausbaustufe einzeln (<name>_2, <name>_3, siehe STAGES), je Bild ein eigener Prompt.
## Aufruf: godot --path . --rendering-driver opengl3 --resolution 1024x1024 -s tools/look/modelle_3d.gd [-- name …]
## → /tmp/vorlage_<name>.png (Ton-Bild, W m breit, Bildmitte C, siehe MODELS; Stufen 2 m breiter) und, sobald Max'
## Bild assets/look/3d/<name>.png da ist, das Mesh assets/look/3d/<name>.res dazu.
extends SceneTree

# Name, Bildbreite W (m), Bildmitte C. Häuser: Länge (x), Tiefe (z), Dachhöhe, Kamin (y < 0 = keiner), Türversatz, Extra
const HOUSES := [
	[4.0, 3.0, 2.3, Vector3(-1.2, 1, -0.6), 0.0, "fass"],
	[4.6, 3.0, 2.1, Vector3(1.4, 1, -0.6), -0.8, "schuppen"],
	[3.6, 3.0, 2.6, Vector3(0, -1, 0), 0.3, "vordach"],
	[4.2, 3.2, 2.3, Vector3(0.0, 1, -0.7), -1.0, "bank"],
	[4.0, 2.8, 2.4, Vector3(-1.3, 1, 0.5), 0.6, "kisten"],
	[4.4, 3.0, 2.2, Vector3(1.0, 1, 0.6), -0.4, "holz"],
]
const STD := [8.0, Vector3(0.3, 2.4, 0.3)]
const MODELS := {
	"haus_1": STD, "haus_2": STD, "haus_3": STD, "haus_4": STD, "haus_5": STD, "haus_6": STD,
	"brunnen": [5.0, Vector3(0, 1.2, 0)], "feuerstelle": [4.0, Vector3(0, 0.6, 0)],
	"kochstelle": STD, "holzfaeller": STD, "sammler": STD, "vorratslager": STD, "truemmerhof": STD, "pilzkeller": STD,
	"werkstatt": STD, "karrenschuppen": STD, "gasthaus": [9.0, Vector3(0.3, 2.8, 0.3)], "baeckerei": STD,
	"brauerei": STD, "zimmerei": STD, "koehlerei": STD, "eisenmine": STD, "rennofen": STD, "schmiede": STD,
	"steinbruch": STD, "gerberei": STD, "kirche": [12.0, Vector3(0, 4.0, 0)], "friedhof": STD, "wachstube": STD,
	"heilerstube": STD, "fischerhuette": STD, "wachturm": [8.0, Vector3(0.2, 3.0, 0.2)], "obstgarten": STD,
	"kraeutergarten": STD, "festplatz": STD, "hof": STD, "rinderstall": STD, "schweinestall": STD,
	"huehnerstall": STD, "schafstall": STD, "altar": [5.0, Vector3(0, 1.2, 0)],
	"tor": [13.0, Vector3(-0.6, 4.6, 0)],   # Tor in der Klippe mit Schützensteg, Stufen tor_2 … tor_4 (Mitte = Torachse)
}
# Ausbaustufen 2–3 (wie im Spiel: Stufe 2 bringt den Anbau und 2 Stück Ausstattung, Stufe 3 zwei weitere, Zaun und
# Laterne). Name → [Anbau, Ausstattung]. Anbau: schuppen (Pultdach links), gasthaus/schmiede/muehle (wie building.gd),
# kirche (Stufe 2: Sakristei, höherer Turm mit Glockenstube, Strebepfeiler; Stufe 3: Querschiff mit Rundfenster,
# zweiter Turm, Steinmauer mit Tor),
# "" (keiner – Ställe wachsen mit dem Pferch).
const STAGES := {
	"kochstelle": ["gasthaus", ["barrels", "woodpile", "sacks", "bench"]],
	"holzfaeller": ["schuppen", ["logs", "stump", "woodpile", "logs"]],
	"sammler": ["schuppen", ["baskets", "mushbed", "mushbed", "sacks"]],
	"vorratslager": ["schuppen", ["crates", "barrels", "sacks", "crates"]],
	"karrenschuppen": ["schuppen", ["cart", "barrels", "crates", "boards"]],
	"friedhof": ["schuppen", ["tree", "bench", "tree", "bed"]],
	"fischerhuette": ["schuppen", ["barrels", "rack", "crates", "rack"]],
	"steinbruch": ["schuppen", ["stones", "stones", "cart", "boards"]],
	"hof": ["schuppen", ["hay", "cart", "sacks", "hay"]],
	"huehnerstall": ["", ["hay", "coop", "trough", "coop"]],
	"rinderstall": ["", ["hay", "trough", "hay", "barrels"]],
	"schweinestall": ["", ["trough", "mud", "hay", "barrels"]],
	"schafstall": ["", ["hay", "trough", "hay", "sacks"]],
	"wachturm": ["schuppen", ["crates", "barrels", "rack", "target"]],
	"wachstube": ["schuppen", ["target", "rack", "crates", "target"]],
	"heilerstube": ["schuppen", ["bed", "bench", "rack", "barrels"]],
	"baeckerei": ["muehle", ["sacks", "woodpile", "sacks", "bench"]],
	"brauerei": ["schuppen", ["barrels", "sacks", "barrels", "bench"]],
	"kraeutergarten": ["schuppen", ["bed", "bed", "baskets", "bed"]],
	"werkstatt": ["schmiede", ["boards", "crates", "barrels", "rack"]],
	"zimmerei": ["schuppen", ["boards", "logs", "boards", "logs"]],
	"koehlerei": ["schuppen", ["woodpile", "coal", "logs", "coal"]],
	"eisenmine": ["schuppen", ["ore", "cart", "ore", "boards"]],
	"rennofen": ["schuppen", ["ore", "coal", "stones", "coal"]],
	"gerberei": ["schuppen", ["rack", "barrels", "rack", "hides"]],
	"obstgarten": ["schuppen", ["tree", "tree", "baskets", "tree"]],
	"kirche": ["kirche", ["tree", "bench", "bed", "tree"]],
	"festplatz": ["schuppen", ["bench", "barrels", "bench", "tree"]],
}
const SLOTS := [Vector3(-2.6, 0, 1.9), Vector3(2.7, 0, -0.9), Vector3(2.8, 0, 1.3), Vector3(-1.0, 0, 3.0)]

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
		for n in STAGES:
			names += [n + "_2", n + "_3"]
		names += ["tor_offen", "tor_2", "tor_2_offen", "tor_3", "tor_3_offen", "tor_4", "tor_4_offen"]
	for full in names:
		_open = full.ends_with("_offen")
		var name: String = full.trim_suffix("_offen")
		var base: String = name
		_lvl = 1
		if name.right(2) in ["_2", "_3", "_4"] and (STAGES.has(name.left(-2)) or name.begins_with("tor_") or name.begins_with("altar_")):
			base = name.left(-2)
			_lvl = int(name.right(1))
		var w: float = MODELS[base][0] + (2.0 if _lvl > 1 and STAGES.has(base) else 0.0)
		var c: Vector3 = MODELS[base][1]
		cam.size = w
		cam.position = c + cam.transform.basis.z * 80.0
		_r = CSGCombiner3D.new()
		_r.material_override = clay
		main.add_child(_r)
		if base.begins_with("haus_"):
			_house(HOUSES[int(base.right(1)) - 1])
		else:
			call("_m_" + base)
		if _lvl > 1 and STAGES.has(base):
			_stage(STAGES[base])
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


## Prisma aus einem Umriss (in der z-y-Ebene), entlang x von x0 bis x0 - depth, um (0, y, z0) verschoben
func _prism(poly: PackedVector2Array, x0: float, y: float, depth: float, z0 := 0.0) -> void:
	var p := CSGPolygon3D.new()
	p.polygon = poly
	p.depth = depth
	p.rotation.y = PI / 2
	p.position = Vector3(x0, y, z0)
	_r.add_child(p)


## Satteldach (First entlang x) über einem Körper L × D mit Mitte c, Traufe auf Höhe y
func _roof(c: Vector3, L: float, D: float, rh: float, y: float, e := 0.4) -> void:
	_prism(PackedVector2Array([Vector2(-D / 2 - e, -0.15), Vector2(0, rh), Vector2(D / 2 + e, -0.15)]),
			c.x + L / 2 + e * 0.8, y, L + e * 1.6, c.z)


## Pultdach als schräges Brett: hoch an der Seite -x, fällt nach +x ab
func _lean(c: Vector3, L: float, D: float, y: float, tilt := -0.3) -> void:
	_box(c + Vector3(0, y, 0), Vector3(L, 0.1, D)).rotation.z = tilt


## Fachwerkhaus: Sockel, Wände, Fachwerk auf +z und +x, Tür (+z), Fenster (+x), Satteldach
func _body(c: Vector3, L: float, D: float, H: float, rh: float, dx := 0.0, timber := true, stone := false) -> void:
	var x1 := L / 2.0
	var z1 := D / 2.0
	var top := 0.5 + H
	_box(c + Vector3(0, 0.25, 0), Vector3(L + 0.3, 0.5, D + 0.3))
	_box(c + Vector3(0, 0.5 + H / 2, 0), Vector3(L, H, D))
	if timber and not stone:
		var posts := maxi(1, int(round(L / 1.3)))
		for i in posts + 1:
			_box(c + Vector3(-x1 + 0.05 + i * (L - 0.1) / posts, 0.5 + H / 2, z1 + 0.03), Vector3(0.18, H, 0.08))
		for y in [0.6, top - 0.05]:
			_box(c + Vector3(0, y, z1 + 0.03), Vector3(L, 0.16, 0.08))
			_box(c + Vector3(x1 + 0.03, y, 0), Vector3(0.08, 0.16, D))
		for z in [-z1 + 0.05, 0.0, z1 - 0.05]:
			_box(c + Vector3(x1 + 0.03, 0.5 + H / 2, z), Vector3(0.08, H, 0.18))
	_box(c + Vector3(dx, 1.3, z1), Vector3(0.95, 1.6, 0.5), true)
	_box(c + Vector3(dx, 1.3, z1 - 0.2), Vector3(0.95, 1.6, 0.06))
	for k in [-0.25, 0.0, 0.25]:
		_box(c + Vector3(dx + k, 1.3, z1 - 0.16), Vector3(0.03, 1.6, 0.03))
	_box(c + Vector3(x1, 0.5 + H * 0.6, -D * 0.2), Vector3(0.2, 0.6, 0.7), true)
	if rh > 0.0:
		_roof(c, L, D, rh, top)


func _gate(p: Vector3, w: float, h: float) -> void:   # zweiflügeliges Tor mit Rahmen und Querbrettern
	_box(p + Vector3(0, 0.5 + h / 2, 0), Vector3(w, h, 0.4), true)
	_box(p + Vector3(0, 0.5 + h / 2, -0.12), Vector3(w, h, 0.06))
	_box(p + Vector3(0, 0.5 + h / 2, -0.08), Vector3(0.05, h, 0.04))
	_box(p + Vector3(0, 0.5 + h * 0.6, -0.08), Vector3(w, 0.1, 0.04)).rotation.z = 0.7
	for sx in [-1, 1]:
		_box(p + Vector3(sx * (w / 2 + 0.06), 0.5 + h / 2, 0.04), Vector3(0.14, h + 0.1, 0.1))
	_box(p + Vector3(0, 0.55 + h, 0.04), Vector3(w + 0.26, 0.14, 0.1))


func _chimney(p: Vector3, top: float) -> void:
	_box(Vector3(p.x, (top + p.y) / 2.0, p.z), Vector3(0.6, top - p.y, 0.6))


func _woodpile(p: Vector3, rows: int, along := "z") -> void:
	for i in rows:
		for j in rows - i:
			var o := (j + i * 0.5) * 0.25 - rows * 0.12
			_cyl(p + Vector3(0 if along == "z" else o, 0.12 + i * 0.21, o if along == "z" else 0), 0.12, 1.0,
					"x" if along == "z" else "z")


func _barrel(p: Vector3, s := 1.0) -> void:
	_cyl(p + Vector3(0, 0.45 * s, 0), 0.32 * s, 0.9 * s)


func _crate(p: Vector3, s := 0.6, a := 0.0) -> void:
	_box(p + Vector3(0, s / 2, 0), Vector3.ONE * s).rotation.y = a


func _posts(p: Vector3, L: float, D: float, h: float) -> void:   # vier Pfosten (offener Schuppen)
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(p + Vector3(sx * L / 2, h / 2, sz * D / 2), Vector3(0.18, h, 0.18))


func _fence(a: Vector3, b: Vector3, h := 0.8) -> void:
	var n := maxi(1, int(a.distance_to(b) / 0.8))
	for i in n + 1:
		_box(a.lerp(b, float(i) / n) + Vector3(0, h / 2, 0), Vector3(0.1, h, 0.1))
	for y in [h * 0.45, h * 0.85]:
		var m := CSGBox3D.new()
		m.size = Vector3(a.distance_to(b), 0.06, 0.05)
		m.position = (a + b) / 2.0 + Vector3(0, y, 0)
		m.rotation.y = -atan2(b.z - a.z, b.x - a.x)
		_r.add_child(m)


func _tree(p: Vector3, h := 2.2, r := 0.9) -> void:
	_cyl(p + Vector3(0, h / 2, 0), 0.12, h)
	_ball(p + Vector3(0, h, 0), r, 0.8)


func _shed(c: Vector3, L: float, D: float, H: float) -> void:   # offener Schuppen: Rückwand, Pfosten, Pultdach
	_box(c + Vector3(0, H / 2, -D / 2), Vector3(L, H, 0.15))
	_box(c + Vector3(-L / 2, H / 2, 0), Vector3(0.15, H, D))
	_posts(c, L, D, H)
	_box(c + Vector3(0, H + 0.15, 0), Vector3(L + 0.5, 0.1, D + 0.5)).rotation.x = 0.18


func _house(v: Array) -> void:
	var L: float = v[0]
	var D: float = v[1]
	var rh: float = v[2]
	var ch: Vector3 = v[3]
	var dx: float = v[4]
	var x1 := L / 2.0
	var z1 := D / 2.0
	_body(Vector3.ZERO, L, D, 2.0, 0.0, dx)
	if v[5] == "bank":
		_box(Vector3(dx + 1.6, 1.65, z1), Vector3(0.7, 0.6, 0.2), true)   # zweites Fenster vorn
	_roof(Vector3.ZERO, L, D, rh, 2.5, 0.45)
	if ch.y > 0.0:
		_chimney(Vector3(ch.x, 1.0, ch.z), 2.5 + rh * (1.0 - absf(ch.z) / (z1 + 0.45)) + 0.7)
	match v[5]:
		"fass":
			_barrel(Vector3(dx + 1.3, 0, z1 + 0.55))
			_woodpile(Vector3(x1 + 0.55, 0, 0.35), 3)
		"schuppen":   # Anbau mit Pultdach am Giebel
			_box(Vector3(x1 + 0.75, 0.9, -0.3), Vector3(1.5, 1.8, D - 0.8))
			_lean(Vector3(x1 + 0.8, 0, -0.3), 1.9, D - 0.4, 2.05)
			_barrel(Vector3(dx + 1.0, 0, z1 + 0.55))
		"vordach":   # kleines Dach auf zwei Pfosten über der Tür
			for k in [-0.7, 0.7]:
				_box(Vector3(dx + k, 1.15, z1 + 0.9), Vector3(0.14, 2.3, 0.14))
			_box(Vector3(dx, 2.4, z1 + 0.5), Vector3(1.9, 0.1, 1.2)).rotation.x = 0.3
			_barrel(Vector3(dx - 1.3, 0, z1 + 0.5))
		"bank":
			_box(Vector3(dx + 1.6, 0.95, z1 + 0.5), Vector3(1.4, 0.12, 0.45))
			for k in [-0.55, 0.55]:
				_box(Vector3(dx + 1.6 + k, 0.7, z1 + 0.5), Vector3(0.12, 0.5, 0.4))
			_woodpile(Vector3(x1 + 0.55, 0, -0.4), 2)
		"kisten":
			_crate(Vector3(dx - 1.3, 0, z1 + 0.6), 0.7)
			_crate(Vector3(dx - 1.25, 0.7, z1 + 0.6), 0.5, 0.4)
			_box(Vector3(x1 + 0.6, 0.3, 0.6), Vector3(0.6, 0.6, 0.9))
		"holz":   # großer Holzstapel unter einem Brett am Giebel, Regentonne
			_woodpile(Vector3(x1 + 0.55, 0, -0.2), 4)
			_box(Vector3(x1 + 0.6, 1.05, -0.2), Vector3(0.7, 0.06, 1.4))
			_barrel(Vector3(dx + 1.2, 0, z1 + 0.55), 1.1)


# --- Gebäude (Grundfläche 3,4 × 3,0 m wie building.footprint, Dinge vorn bei z ≈ 1,9) ------------------------------

func _m_brunnen() -> void:
	_cyl(Vector3(0, 0.4, 0), 0.65, 0.8)
	_cyl(Vector3(0, 0.5, 0), 0.5, 0.8, "y", true)
	for sx in [-1, 1]:
		_box(Vector3(sx * 0.6, 1.1, 0), Vector3(0.12, 1.4, 0.12))
	_cyl(Vector3(0, 1.45, 0), 0.08, 1.3, "x")
	_prism(PackedVector2Array([Vector2(-0.6, 0), Vector2(0, 0.5), Vector2(0.6, 0)]), 0.8, 1.8, 1.6)
	_cyl(Vector3(0.3, 0.2, 0.75), 0.18, 0.35)   # Eimer


func _m_feuerstelle() -> void:
	for i in 10:
		var a := TAU * i / 10.0
		_ball(Vector3(cos(a), 0.15, sin(a)) * Vector3(1.1, 1, 1.1) + Vector3(0, 0.15, 0), 0.28, 0.7)
	for i in 5:   # Scheite als Zelt
		var a := TAU * i / 5.0
		var l := _cyl(Vector3(cos(a) * 0.3, 0.45, sin(a) * 0.3), 0.08, 1.0)
		l.rotation = Vector3(-sin(a) * 0.5, 0, cos(a) * 0.5)


func _m_kochstelle() -> void:
	_posts(Vector3(0, 0, -0.3), 3.0, 2.2, 2.2)
	_roof(Vector3(0, 0, -0.3), 3.0, 2.2, 1.2, 2.2, 0.3)
	_box(Vector3(-0.6, 0.75, -0.6), Vector3(1.6, 0.1, 0.8))   # Tisch
	for sx in [-1, 1]:
		_box(Vector3(-0.6 + sx * 0.65, 0.35, -0.6), Vector3(0.1, 0.7, 0.7))
	_barrel(Vector3(1.0, 0, -1.0))
	for i in 3:   # Dreibein mit Kessel über der Glut
		var a := TAU * i / 3.0
		_cyl(Vector3(cos(a) * 0.35, 0.75, 1.9 + sin(a) * 0.35), 0.04, 1.6).rotation = Vector3(-sin(a) * 0.35, 0, cos(a) * 0.35)
	_ball(Vector3(0, 0.75, 1.9), 0.3, 0.9)
	for i in 6:
		var a := TAU * i / 6.0
		_ball(Vector3(cos(a) * 0.55, 0.08, 1.9 + sin(a) * 0.55), 0.15, 0.6)


func _m_holzfaeller() -> void:
	_body(Vector3(0, 0, -0.3), 3.2, 2.4, 1.9, 1.9, -0.5)
	_chimney(Vector3(-1.0, 1.0, -0.8), 4.3)
	_woodpile(Vector3(1.0, 0, 1.6), 4, "x")
	_cyl(Vector3(-0.9, 0.3, 1.7), 0.3, 0.6)   # Hackklotz mit Axt
	_box(Vector3(-0.85, 0.75, 1.7), Vector3(0.06, 0.6, 0.06)).rotation.z = 0.5


func _m_sammler() -> void:
	_body(Vector3(0, 0, -0.3), 3.0, 2.4, 1.9, 1.8, 0.4)
	for i in 3:
		_cyl(Vector3(-1.2 + i * 0.55, 0.25, 1.6), 0.24, 0.5)   # Körbe
	for sx in [-1, 1]:   # Trockengestell
		_box(Vector3(1.0 + sx * 0.5, 0.7, 1.7), Vector3(0.08, 1.4, 0.08))
	_cyl(Vector3(1.0, 1.35, 1.7), 0.04, 1.1, "x")


func _m_vorratslager() -> void:
	_body(Vector3(0, 0, -0.2), 3.4, 2.8, 2.4, 2.2, 0.0, false)
	_gate(Vector3(0, 0, 1.2), 1.6, 1.8)
	for i in 3:
		_crate(Vector3(-1.4 + i * 0.5, 0, 1.75), 0.5, i * 0.3)
	_ball(Vector3(1.2, 0.3, 1.7), 0.35, 0.8)   # Säcke
	_ball(Vector3(1.4, 0.55, 1.5), 0.3, 0.8)


func _m_truemmerhof() -> void:
	_shed(Vector3(-0.6, 0, -0.8), 2.0, 1.4, 1.8)
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	for i in 9:   # Haufen aus Brettern, Balken und Steinen
		var b := _box(Vector3(rng.randf_range(0.0, 1.4), rng.randf_range(0.1, 0.5), rng.randf_range(0.0, 1.4)),
				Vector3(rng.randf_range(0.3, 1.2), rng.randf_range(0.1, 0.3), rng.randf_range(0.2, 0.5)))
		b.rotation = Vector3(rng.randf_range(-0.3, 0.3), rng.randf_range(0, PI), rng.randf_range(-0.3, 0.3))
	_fence(Vector3(-1.7, 0, 1.9), Vector3(1.7, 0, 1.9))
	_fence(Vector3(1.7, 0, -1.4), Vector3(1.7, 0, 1.9))


func _m_pilzkeller() -> void:
	_ball(Vector3(0, 0, -0.3), 1.7, 0.75)   # Erdhügel
	_box(Vector3(0, 0.75, 1.2), Vector3(1.4, 1.5, 0.6))   # Eingang aus Stein
	_box(Vector3(0, 0.65, 1.4), Vector3(0.8, 1.2, 0.5), true)
	_box(Vector3(0, 0.65, 1.2), Vector3(0.8, 1.2, 0.06))
	for i in 5:
		var p := Vector3(-1.3 + i * 0.6, 0, 1.9 - (i % 2) * 0.3)
		_cyl(p + Vector3(0, 0.1, 0), 0.05, 0.2)
		_ball(p + Vector3(0, 0.22, 0), 0.14, 0.5)


func _m_werkstatt() -> void:
	_shed(Vector3(0, 0, -0.4), 3.2, 2.2, 2.2)
	_box(Vector3(0, 0.85, -0.4), Vector3(1.8, 0.12, 0.8))   # Werkbank
	for sx in [-1, 1]:
		_box(Vector3(sx * 0.8, 0.4, -0.4), Vector3(0.12, 0.8, 0.7))
	_box(Vector3(0, 1.6, -1.45), Vector3(1.8, 0.8, 0.06))   # Werkzeugbrett
	_barrel(Vector3(1.3, 0, 1.3))
	_crate(Vector3(-1.3, 0, 1.5), 0.6)


func _m_karrenschuppen() -> void:
	_shed(Vector3(0, 0, -0.3), 3.2, 2.4, 2.2)
	_box(Vector3(0, 0.7, 0.2), Vector3(1.8, 0.4, 1.1))   # Karren
	for sz in [-1, 1]:
		_cyl(Vector3(0, 0.4, 0.2 + sz * 0.6), 0.4, 0.08, "z")   # Räder
	for sz in [-0.3, 0.3]:
		_box(Vector3(1.4, 0.55, 0.2 + sz), Vector3(1.2, 0.08, 0.08))   # Deichsel
	_woodpile(Vector3(-1.0, 0, 1.6), 2, "x")


func _m_gasthaus() -> void:
	_body(Vector3(0, 0, -0.2), 3.6, 2.8, 3.2, 2.2, -0.6)
	_box(Vector3(0.9, 2.6, 1.2), Vector3(0.7, 0.6, 0.2), true)   # Fenster oben
	_box(Vector3(-0.6, 2.6, 1.2), Vector3(0.7, 0.6, 0.2), true)
	_chimney(Vector3(1.2, 2.0, -0.8), 6.4)
	_box(Vector3(2.1, 1.25, 1.5), Vector3(0.12, 2.5, 0.12))   # Schild am Pfosten
	_box(Vector3(2.1, 2.3, 1.2), Vector3(0.06, 0.06, 0.7))
	_box(Vector3(2.1, 1.95, 1.05), Vector3(0.05, 0.5, 0.5))
	_box(Vector3(-0.6, 0.45, 1.8), Vector3(1.4, 0.1, 0.4))   # Bank
	_barrel(Vector3(-1.7, 0, 1.4))


func _m_baeckerei() -> void:
	_body(Vector3(0, 0, -0.4), 3.2, 2.4, 2.0, 1.9, 0.6)
	_chimney(Vector3(-1.0, 1.0, -0.9), 4.8)
	_ball(Vector3(-0.6, 0.3, 1.6), 0.8, 0.75)   # Backofen-Kuppel
	_box(Vector3(-0.6, 0.35, 2.3), Vector3(0.45, 0.4, 0.3), true)
	_box(Vector3(1.0, 0.7, 1.6), Vector3(1.2, 0.08, 0.5))   # Brett mit Broten
	for i in 3:
		_ball(Vector3(0.6 + i * 0.4, 0.8, 1.6), 0.14, 0.6)


func _m_brauerei() -> void:
	_body(Vector3(0, 0, -0.4), 3.2, 2.4, 2.0, 2.0, -0.6)
	_chimney(Vector3(1.0, 1.0, -0.9), 4.9)
	_cyl(Vector3(1.0, 0.55, 1.5), 0.55, 1.1)   # Braukessel
	_cyl(Vector3(1.0, 0.6, 1.5), 0.45, 1.1, "y", true)
	for i in 3:
		_barrel(Vector3(-1.4 + i * 0.7, 0, 1.75), 0.8)
	_cyl(Vector3(-0.7, 1.0, 1.75), 0.26, 0.75, "x")   # liegendes Fass oben drauf


func _m_zimmerei() -> void:
	_shed(Vector3(0, 0, -0.6), 3.2, 1.8, 2.2)
	for x in [-1.2, 0.2]:   # Sägebock mit Stamm
		_box(Vector3(x, 0.35, 1.2), Vector3(0.12, 0.7, 0.5))
	_cyl(Vector3(-0.5, 0.85, 1.2), 0.22, 2.2, "x")
	for i in 5:
		_box(Vector3(1.1, 0.05 + i * 0.08, 1.6), Vector3(1.2, 0.07, 0.4))
	_box(Vector3(-0.6, 1.5, -0.6), Vector3(1.5, 0.1, 0.4))   # Bretter auf dem Querbalken


func _m_koehlerei() -> void:
	_ball(Vector3(0.5, 0, 0.9), 1.0, 0.8)   # Kohlenmeiler
	_cyl(Vector3(0.5, 0.85, 0.9), 0.1, 0.25)   # Rauchloch
	_body(Vector3(-0.8, 0, -1.0), 2.0, 1.4, 1.7, 1.3, 0.0, false)
	_woodpile(Vector3(1.4, 0, -0.8), 3)
	_box(Vector3(-0.7, 0.7, 1.5), Vector3(0.07, 1.4, 0.07)).rotation.z = 0.3   # Schaufel


func _m_eisenmine() -> void:
	_ball(Vector3(0, 0, -0.6), 1.9, 0.9)   # Fels
	_box(Vector3(0, 1.0, 0.9), Vector3(1.6, 2.0, 1.0), true)   # Stollen
	for sx in [-1, 1]:
		_box(Vector3(sx * 0.75, 0.95, 1.0), Vector3(0.2, 1.9, 0.2))
	_box(Vector3(0, 1.95, 1.0), Vector3(1.8, 0.22, 0.25))
	for sx in [-1, 1]:   # Schienen
		_box(Vector3(sx * 0.35, 0.04, 1.6), Vector3(0.06, 0.06, 1.6))
	_box(Vector3(0, 0.4, 1.8), Vector3(0.8, 0.45, 0.6))   # Lore
	_ball(Vector3(1.4, 0.2, 1.6), 0.35, 0.6)   # Erzhaufen


func _m_rennofen() -> void:
	_cyl(Vector3(-0.3, 0.7, 0.4), 0.9, 1.4)   # Ofen, oben schmaler
	_cyl(Vector3(-0.3, 1.8, 0.4), 0.65, 0.8)
	_box(Vector3(-0.3, 0.35, 1.2), Vector3(0.5, 0.5, 0.6), true)   # Abstich
	_lean(Vector3(0.9, 0, -0.9), 1.6, 1.4, 1.9, -0.25)
	_posts(Vector3(0.9, 0, -0.9), 1.4, 1.2, 1.8)
	_box(Vector3(0.8, 0.4, 0.6), Vector3(0.6, 0.3, 0.9)).rotation.y = 0.6   # Blasebalg
	_ball(Vector3(1.3, 0.2, 1.6), 0.35, 0.6)


func _m_schmiede() -> void:
	_body(Vector3(-0.5, 0, -0.5), 2.4, 2.0, 2.0, 1.7, -0.3)
	_box(Vector3(1.25, 0.45, 0.2), Vector3(0.9, 0.9, 1.2))   # Esse aus Stein an der Seite
	_chimney(Vector3(1.25, 0.9, -0.1), 3.6)
	_cyl(Vector3(0.6, 0.25, 1.6), 0.22, 0.5)   # Klotz und Amboss
	_box(Vector3(0.6, 0.58, 1.6), Vector3(0.6, 0.16, 0.25))
	_barrel(Vector3(-1.4, 0, 1.4), 0.8)   # Löschfass
	_box(Vector3(1.4, 0.45, 1.5), Vector3(0.9, 0.08, 0.5))   # Werkzeugbank
	for sx in [-1, 1]:
		_box(Vector3(1.4 + sx * 0.38, 0.22, 1.5), Vector3(0.08, 0.44, 0.45))


func _m_steinbruch() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for i in 7:   # Felswand aus schrägen Blöcken
		var h := rng.randf_range(1.6, 3.0)
		var b := _box(Vector3(-1.6 + i * 0.55, h / 2, -1.2 + rng.randf_range(-0.2, 0.2)), Vector3(0.9, h, 1.2))
		b.rotation = Vector3(rng.randf_range(-0.15, 0.1), rng.randf_range(-0.3, 0.3), rng.randf_range(-0.12, 0.12))
	for i in 4:   # gehauene Blöcke
		_box(Vector3(-1.0 + i * 0.7, 0.25, 0.7 + (i % 2) * 0.6), Vector3(0.6, 0.5, 0.5)).rotation.y = i * 0.4
	for i in 3:   # Dreibein-Kran
		var a := TAU * i / 3.0
		_cyl(Vector3(1.3 + cos(a) * 0.4, 1.2, 1.4 + sin(a) * 0.4), 0.06, 2.5).rotation = Vector3(-sin(a) * 0.3, 0, cos(a) * 0.3)
	_box(Vector3(1.3, 0.3, 1.4), Vector3(0.5, 0.4, 0.5))


func _m_gerberei() -> void:
	_body(Vector3(0, 0, -0.6), 3.0, 2.0, 1.9, 1.7, 0.6)
	for i in 2:   # Bottiche
		_cyl(Vector3(-1.1 + i * 0.8, 0.3, 1.4), 0.35, 0.6)
		_cyl(Vector3(-1.1 + i * 0.8, 0.4, 1.4), 0.28, 0.6, "y", true)
	for sx in [-1, 1]:   # Gestell mit aufgespannten Häuten
		_box(Vector3(1.1 + sx * 0.5, 0.8, 1.6), Vector3(0.08, 1.6, 0.08))
	_box(Vector3(1.1, 0.95, 1.6), Vector3(0.8, 1.0, 0.04))


func _m_kirche() -> void:
	_body(Vector3(0, 0, -0.5), 3.6, 6.0, 3.4, 0.0, 0.0, false, true)   # Schiff, längs z
	var roof := CSGPolygon3D.new()   # Dach mit First entlang z
	roof.polygon = PackedVector2Array([Vector2(-2.2, -0.15), Vector2(0, 2.6), Vector2(2.2, -0.15)])
	roof.depth = 6.6
	roof.position = Vector3(0, 3.9, 2.8)
	_r.add_child(roof)
	for z in [-2.4, -0.5, 1.4]:
		_box(Vector3(1.8, 2.4, z), Vector3(0.3, 1.6, 0.6), true)   # hohe Fenster rechts
	_box(Vector3(-1.3, 3.0, 3.0), Vector3(1.6, 6.0, 1.6))   # Turm vorn links
	if _lvl == 1:   # ab Stufe 2 sitzt die Glockenstube darauf
		_cyl(Vector3(-1.3, 7.2, 3.0), 1.15, 2.4, "y", false, true).sides = 4
	_box(Vector3(-1.3, 4.8, 3.81), Vector3(0.5, 0.8, 0.3), true)
	_box(Vector3(0.6, 1.4, 2.5), Vector3(1.2, 1.9, 0.6), true)   # Portal
	_box(Vector3(0.6, 1.4, 2.3), Vector3(1.2, 1.9, 0.06))


func _m_friedhof() -> void:
	_fence(Vector3(-1.7, 0, 1.6), Vector3(1.7, 0, 1.6), 0.6)
	_fence(Vector3(1.7, 0, -1.4), Vector3(1.7, 0, 1.6), 0.6)
	_box(Vector3(0, 0.3, -1.5), Vector3(3.4, 0.6, 0.3))   # Mauer hinten
	for i in 6:
		var p := Vector3(-1.1 + (i % 3) * 1.0, 0, -0.5 + (i / 3) * 1.1)
		_box(p + Vector3(0, 0.08, 0.3), Vector3(0.5, 0.16, 0.9))   # Grab
		_box(p + Vector3(0, 0.45, -0.15), Vector3(0.08, 0.9, 0.08))   # Kreuz
		_box(p + Vector3(0, 0.65, -0.15), Vector3(0.4, 0.08, 0.08))
	_box(Vector3(-1.4, 0.9, -1.0), Vector3(0.6, 1.8, 0.6))   # Bildstock


## Holzaltar (Beten senkt Wahnsinn). Stufe 1: Brett auf zwei Stümpfen, Glutscheibe am Pfahl, Kerzen. Stufe 2: kleines
## Dach auf vier Pfosten, Kniebank, Gebetsbänder. Stufe 3: Holzpodest mit Stufe, Flügel-Rückwand, zwei Laternenpfähle.
func _m_altar() -> void:
	var y0 := 0.0
	if _lvl >= 3:
		y0 = 0.3
		_box(Vector3(0, 0.15, -0.1), Vector3(3.2, 0.3, 2.6))   # Podest
		_box(Vector3(0, 0.08, 1.4), Vector3(1.8, 0.16, 0.5))   # Stufe
		for p in [Vector3(-1.9, 0, 1.2), Vector3(1.9, 0, -1.2)]:   # Laternenpfähle mit Haken
			_box(p + Vector3(0, 1.2, 0), Vector3(0.14, 2.4, 0.14))
			_canvas(p + Vector3(-0.3, 2.0, 0.3), 0.9, 1.1)   # Haken + Laterne (nur Max' Bild, Rest durchsichtig)
	var o := Vector3(0, y0, 0)
	for sx in [-1, 1]:   # Stümpfe + Altarbrett
		_cyl(o + Vector3(sx * 0.55, 0.35, 0), 0.22, 0.7)
	_box(o + Vector3(0, 0.75, 0), Vector3(1.6, 0.12, 0.7))
	_box(o + Vector3(0, 1.05, -0.45), Vector3(0.2, 2.1, 0.16))   # Pfahl hinten
	_cyl(o + Vector3(0, 1.75, -0.35), 0.38, 0.08, "z")   # Glutscheibe
	_cyl(o + Vector3(0, 1.75, -0.3), 0.22, 0.1, "z", true)
	for x in [-0.55, -0.35, 0.45]:   # Kerzen
		_cyl(o + Vector3(x, 0.92, 0.12 if x < 0 else -0.05), 0.04, 0.22 + absf(x) * 0.2)
	_cyl(o + Vector3(0.1, 0.86, 0.1), 0.16, 0.1)   # Opferschale
	if _lvl >= 2:   # schmales Giebeldach nur über der Rückseite, damit man den Altar sieht
		for sx in [-1, 1]:
			_box(o + Vector3(sx * 1.0, 1.15, -0.65), Vector3(0.16, 2.3, 0.16))
		var r := CSGPolygon3D.new()
		r.polygon = PackedVector2Array([Vector2(-1.35, -0.1), Vector2(0, 0.9), Vector2(1.35, -0.1)])
		r.depth = 1.3
		r.position = o + Vector3(0, 2.3, 0.05)
		_r.add_child(r)
		_box(o + Vector3(0, 2.25, -0.65), Vector3(2.2, 0.14, 0.14))   # Querbalken
		if _lvl == 2:   # Gebetsbänder an der vorderen Traufe
			_box(o + Vector3(0, 1.75, 0.1), Vector3(2.8, 0.9, 0.02))
		_box(o + Vector3(0, 0.22, 1.1), Vector3(1.4, 0.1, 0.4))   # Kniebank
		for sx in [-1, 1]:
			_box(o + Vector3(sx * 0.6, 0.09, 1.1), Vector3(0.1, 0.18, 0.35))
		_cyl(o + Vector3(0.65, 0.95, 0.05), 0.05, 0.35)
	if _lvl >= 3:
		_box(o + Vector3(0, 1.2, -0.62), Vector3(1.4, 1.3, 0.08))   # Rückwand
		for sx in [-1, 1]:   # Flügel, schräg nach vorn
			_box(o + Vector3(sx * 0.92, 1.2, -0.45), Vector3(0.5, 1.1, 0.06)).rotation.y = -sx * 0.6
		for x in [-0.15, 0.2, 0.3]:
			_cyl(o + Vector3(x, 0.95, 0.25), 0.04, 0.3)


## Dünne Leinwand zur Kamera hin: zeigt nur, was Max dort gemalt hat (look_prop verwirft Durchsichtiges).
func _canvas(p: Vector3, w: float, h: float) -> void:
	_box(p, Vector3(w, h, 0.02)).rotation.y = PI / 4


func _m_wachstube() -> void:
	_body(Vector3(-0.3, 0, -0.2), 2.8, 2.6, 2.2, 0.0, 0.3, false, true)
	_box(Vector3(-0.3, 2.85, -0.2), Vector3(2.8, 0.3, 2.6))   # Zinnen-Kranz
	for i in 4:
		_box(Vector3(-1.5 + i * 0.8, 3.1, 1.05), Vector3(0.35, 0.3, 0.3))
		_box(Vector3(1.05, 3.1, -1.3 + i * 0.75), Vector3(0.3, 0.3, 0.35))
	_box(Vector3(1.3, 0.8, 1.5), Vector3(0.12, 1.6, 0.12))   # Waffenständer
	for k in [-0.15, 0.15]:
		_box(Vector3(1.3 + k, 1.2, 1.5), Vector3(0.04, 2.0, 0.04))


func _m_heilerstube() -> void:
	_body(Vector3(0, 0, -0.4), 3.2, 2.4, 2.0, 1.9, -0.6)
	_chimney(Vector3(1.0, 1.0, -0.9), 4.7)
	for sx in [-1, 1]:   # Kräuter-Trockengestell
		_box(Vector3(0.9 + sx * 0.6, 0.8, 1.6), Vector3(0.08, 1.6, 0.08))
	for y in [1.0, 1.5]:
		_cyl(Vector3(0.9, y, 1.6), 0.03, 1.3, "x")
		for k in 4:
			_ball(Vector3(0.45 + k * 0.3, y - 0.18, 1.6), 0.1, 1.6)
	_box(Vector3(-0.9, 0.45, 1.6), Vector3(1.2, 0.1, 0.4))


func _m_fischerhuette() -> void:
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(sx * 1.2 - 0.2, 0.4, sz * 0.9 - 0.4), Vector3(0.18, 0.8, 0.18))   # Pfähle
	_box(Vector3(-0.2, 0.85, -0.4), Vector3(2.8, 0.12, 2.2))   # Plattform
	_box(Vector3(-0.2, 1.9, -0.6), Vector3(2.2, 2.0, 1.6))
	_roof(Vector3(-0.2, 0, -0.6), 2.2, 1.6, 1.4, 2.9, 0.35)
	_box(Vector3(-0.2, 1.6, 0.2), Vector3(0.7, 1.2, 0.3), true)
	for sx in [-1, 1]:   # Netzgestell
		_box(Vector3(1.0 + sx * 0.6, 0.8, 1.7), Vector3(0.08, 1.6, 0.08))
	_box(Vector3(1.0, 1.0, 1.7), Vector3(1.2, 1.1, 0.03))
	_box(Vector3(-1.0, 0.25, 1.6), Vector3(1.6, 0.35, 0.6)).rotation.y = 0.2   # umgedrehtes Boot


func _m_wachturm() -> void:
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(sx * 0.7, 2.0, sz * 0.7), Vector3(0.2, 4.0, 0.2))
	_box(Vector3(0, 3.9, 0), Vector3(1.9, 0.15, 1.9))
	for s in [Vector3(0, 4.2, 0.9), Vector3(0.9, 4.2, 0)]:
		_box(s, Vector3(1.9 if s.z != 0 else 0.08, 0.5, 0.08 if s.z != 0 else 1.9))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(Vector3(sx * 0.85, 4.7, sz * 0.85), Vector3(0.12, 1.4, 0.12))
	_roof(Vector3(0, 0, 0), 1.7, 1.7, 1.0, 5.4, 0.25)
	_box(Vector3(0.3, 1.95, 0.85), Vector3(0.5, 3.9, 0.06))   # Leiter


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


func _m_obstgarten() -> void:
	_shed(Vector3(-0.8, 0, -0.9), 1.6, 1.2, 1.8)
	for p in [Vector3(0.9, 0, -0.6), Vector3(-0.6, 0, 1.2), Vector3(1.2, 0, 1.3)]:
		_tree(p, 1.8, 0.75)
	for i in 2:
		_cyl(Vector3(0.2 + i * 0.45, 0.2, 1.9), 0.2, 0.4)   # Körbe
	_box(Vector3(0.6, 1.0, 0.3), Vector3(0.4, 2.0, 0.05)).rotation.x = 0.3   # Leiter


func _m_kraeutergarten() -> void:
	_shed(Vector3(-0.9, 0, -1.0), 1.5, 1.0, 1.7)
	for i in 3:   # Hochbeete
		_box(Vector3(-0.9 + i * 1.1, 0.2, 0.7), Vector3(0.9, 0.4, 1.8))
		for k in 3:
			_ball(Vector3(-0.9 + i * 1.1, 0.45, 0.1 + k * 0.6), 0.22, 0.7)
	_cyl(Vector3(1.4, 0.3, -1.0), 0.25, 0.6)   # Gießkanne/Bottich


func _m_festplatz() -> void:
	_cyl(Vector3(0, 2.5, -0.3), 0.1, 5.0)   # Maibaum
	_cyl(Vector3(0, 4.3, -0.3), 0.6, 0.06)   # Kranz
	_ball(Vector3(0, 5.0, -0.3), 0.35, 1.5)
	for z in [0.9, 1.7]:   # Tische und Bänke
		_box(Vector3(0, 0.75, z), Vector3(2.4, 0.08, 0.6))
		for sx in [-1, 1]:
			_box(Vector3(sx * 1.0, 0.37, z), Vector3(0.1, 0.74, 0.5))
	_barrel(Vector3(-1.5, 0, -0.8))
	_barrel(Vector3(1.5, 0, -1.0), 0.9)


func _m_hof() -> void:
	_body(Vector3(0, 0, -0.2), 3.4, 2.6, 2.2, 2.2, 0.0, false)
	_gate(Vector3(0, 0, 1.1), 1.6, 1.6)
	_ball(Vector3(1.5, 0.0, 1.6), 0.6, 1.0)   # Heuhaufen
	_cyl(Vector3(-1.4, 0.35, 1.7), 0.35, 0.7, "x")   # Strohballen
	_box(Vector3(-0.8, 0.5, 1.9), Vector3(0.06, 1.2, 0.06)).rotation.z = -0.4   # Heugabel


func _stall(h: float, deep := 1.4) -> void:   # Stall hinten (z ≈ -1,2), davor der Pferch (wächst je Stufe)
	_box(Vector3(0, h / 2, -1.2), Vector3(3.4, h, deep))
	_box(Vector3(0, h * 0.45, -1.2 + deep / 2), Vector3(1.0, h * 0.9, 0.3), true)
	_box(Vector3(0, h + 0.12, -1.2), Vector3(3.8, 0.1, deep + 0.4)).rotation.x = -0.2
	var pw: float = [1.8, 2.6, 3.3][_lvl - 1]   # wie building.pen_size
	var z0 := -1.2 + deep / 2
	_fence(Vector3(-pw, 0, z0), Vector3(-pw, 0, pw), 0.6)
	_fence(Vector3(-pw, 0, pw), Vector3(pw, 0, pw), 0.6)
	_fence(Vector3(pw, 0, pw), Vector3(pw, 0, z0), 0.6)
	if pw > 1.9:
		for sx in [-1, 1]:
			_fence(Vector3(sx * 1.7, 0, z0), Vector3(sx * pw, 0, z0), 0.6)


func _m_rinderstall() -> void:
	_stall(1.9)
	_box(Vector3(-1.0, 0.3, 0.2), Vector3(1.2, 0.35, 0.4))   # Trog
	_ball(Vector3(1.1, 0.0, 0.3), 0.6, 0.7)   # Heu


func _m_schweinestall() -> void:
	_stall(1.4)
	_box(Vector3(0.6, 0.15, 0.3), Vector3(1.0, 0.3, 0.35))
	_ball(Vector3(-0.8, -0.2, 0.5), 0.8, 0.3)   # Suhle


func _m_huehnerstall() -> void:
	_stall(1.3, 1.2)
	_box(Vector3(0.8, 0.35, -0.4), Vector3(0.6, 0.06, 0.9)).rotation.x = 0.6   # Hühnerleiter
	_box(Vector3(-1.0, 0.9, -0.55), Vector3(0.8, 0.4, 0.3))   # Nestkästen


func _m_schafstall() -> void:
	_stall(1.7)
	_box(Vector3(-0.8, 0.7, 0.0), Vector3(1.2, 0.8, 0.5))   # Heuraufe
	_box(Vector3(-0.8, 0.7, 0.0), Vector3(1.0, 0.6, 0.6), true)
	_ball(Vector3(1.1, 0.0, 0.4), 0.5, 0.7)


# --- Ausbaustufen (41. Chat) --------------------------------------------------------------------------------------

func _stage(st: Array) -> void:
	var props: Array = st[1]
	match st[0]:
		"schuppen":   # offener Anbau mit Pultdach an der linken Seite, darin ein Stück der Ausstattung
			_box(Vector3(-2.55, 0.95, -1.15), Vector3(1.6, 1.9, 0.15))
			_box(Vector3(-3.35, 0.95, -0.3), Vector3(0.15, 1.9, 1.8))
			for z in [-1.15, 0.55]:
				_box(Vector3(-1.8, 1.05, z), Vector3(0.16, 2.1, 0.16))
			_box(Vector3(-2.55, 2.0, -0.3), Vector3(2.0, 0.1, 2.2)).rotation.z = 0.25
			_prop(props[0], Vector3(-2.55, 0, -0.4))
		"gasthaus":   # Schankstube links, Tische mit Bänken und Schild davor
			_body(Vector3(-2.9, 0, -0.7), 2.0, 2.0, 1.9, 1.4, 0.0)
			for p in [Vector3(-1.0, 0, 2.9), Vector3(1.4, 0, 2.9)]:
				_box(p + Vector3(0, 0.72, 0), Vector3(1.2, 0.08, 0.7))
				_box(p + Vector3(0, 0.36, 0), Vector3(0.12, 0.72, 0.12))
				for s in [-1, 1]:
					_box(p + Vector3(0, 0.42, s * 0.6), Vector3(1.2, 0.08, 0.25))
			_box(Vector3(2.4, 1.3, 1.9), Vector3(0.12, 2.6, 0.12))
			_box(Vector3(2.4, 2.45, 1.6), Vector3(0.06, 0.06, 0.7))
			_box(Vector3(2.4, 2.05, 1.45), Vector3(0.05, 0.6, 0.6))
		"schmiede":   # Esse aus Stein mit Schornstein unter einem Pultdach, Amboss davor
			_box(Vector3(-2.5, 0.45, -0.3), Vector3(1.1, 0.9, 1.3))
			_chimney(Vector3(-2.6, 0.9, -0.8), 4.2)
			for z in [-1.15, 0.55]:
				_box(Vector3(-1.8, 1.05, z), Vector3(0.16, 2.1, 0.16))
			_box(Vector3(-2.55, 2.0, -0.3), Vector3(2.0, 0.1, 2.2)).rotation.z = 0.25
			_cyl(Vector3(-2.4, 0.25, 1.4), 0.22, 0.5)
			_box(Vector3(-2.4, 0.58, 1.4), Vector3(0.6, 0.16, 0.25))
		"kirche":
			_box(Vector3(-1.3, 7.0, 3.0), Vector3(1.6, 2.0, 1.6))   # Glockenstube auf dem Turm
			_box(Vector3(-1.3, 7.1, 3.8), Vector3(0.6, 1.1, 0.4), true)
			_box(Vector3(-0.5, 7.1, 3.0), Vector3(0.4, 1.1, 0.6), true)
			_cyl(Vector3(-1.3, 9.6, 3.0), 1.2, 3.2, "y", false, true).sides = 4
			for z in [-2.9, -1.45, 0.0, 1.45]:   # Strebepfeiler rechts
				_box(Vector3(2.0, 1.4, z), Vector3(0.5, 2.8, 0.4))
			if _lvl == 2:
				_body(Vector3(2.9, 0, -1.6), 2.0, 2.0, 2.2, 1.4, 0.0, false, true)   # Sakristei
			else:
				_body(Vector3(3.3, 0, -0.9), 3.0, 2.8, 3.4, 2.4, 0.0, false, true)   # Querschiff
				_cyl(Vector3(4.8, 3.0, -0.9), 0.6, 0.4, "x", true)   # Rundfenster im Giebel
				_box(Vector3(1.7, 2.6, 3.0), Vector3(1.0, 5.2, 1.0))   # zweiter, kleinerer Turm vorn rechts
				_cyl(Vector3(1.7, 6.2, 3.0), 0.75, 2.0, "y", false, true).sides = 4
				for x in [-1.6, 2.5]:   # niedrige Steinmauer vorn, Tor vor dem Portal
					_box(Vector3(x, 0.3, 5.2), Vector3(2.8 if x < 0 else 2.2, 0.6, 0.35))
				for x in [0.1, 1.2]:
					_box(Vector3(x, 0.6, 5.2), Vector3(0.45, 1.2, 0.45))
					_box(Vector3(x, 1.4, 5.2), Vector3(0.24, 0.32, 0.24))   # Laternen am Tor
		"muehle":   # Mühlturm aus Stein links neben dem Haus, vier Flügel nach vorn
			var m := Vector3(-2.7, 0, 0.0)
			_cyl(m + Vector3(0, 1.3, 0), 0.9, 2.6)
			_cyl(m + Vector3(0, 3.2, 0), 0.7, 1.2)
			_cyl(m + Vector3(0, 4.2, 0), 0.85, 0.8, "y", false, true)
			_box(m + Vector3(0, 0.9, 0.85), Vector3(0.7, 1.4, 0.3), true)
			for i in 4:
				var a := i * PI / 2.0 + 0.4
				var d := Vector3(sin(a), cos(a), 0)
				var hub := m + Vector3(0, 3.4, 0.85)
				_box(hub + d * 1.0, Vector3(0.1, 2.0, 0.08)).rotation.z = -a
				_box(hub + d * 1.15 + Vector3(cos(a), -sin(a), 0) * 0.3 + Vector3(0, 0, 0.02),
						Vector3(0.5, 1.5, 0.03)).rotation.z = -a
	for i in 2 * (_lvl - 1):
		_prop(props[i], SLOTS[i])
	if _lvl >= 3:
		if not st[0] in ["", "kirche"]:
			_fence(Vector3(3.7, 0, -2.0), Vector3(3.7, 0, 2.4), 0.6)
		if st[0] != "kirche":
			_box(Vector3(1.9, 0.9, 3.4), Vector3(0.1, 1.8, 0.1))   # Laterne am Pfosten
			_box(Vector3(1.9, 1.9, 3.4), Vector3(0.26, 0.32, 0.26))


## Ein Stück Ausstattung (Arten wie building.DECO) bei p
func _prop(k: String, p: Vector3) -> void:
	match k:
		"logs":
			_woodpile(p, 2, "x")
		"woodpile":
			_woodpile(p, 3, "x")
		"stump":   # Hackklotz mit Axt
			_cyl(p + Vector3(0, 0.22, 0), 0.28, 0.45)
			_box(p + Vector3(0.1, 0.65, 0), Vector3(0.06, 0.6, 0.06)).rotation.z = 0.5
		"boards":
			for i in 5:
				_box(p + Vector3(0, 0.04 + i * 0.07, 0), Vector3(1.4, 0.06, 0.45))
		"stones", "ore":
			var s := 1.0 if k == "stones" else 0.8
			_box(p + Vector3(-0.35, 0.22, 0) * s, Vector3(0.6, 0.45, 0.55) * s).rotation.y = 0.3
			_box(p + Vector3(0.35, 0.2, 0.05) * s, Vector3(0.55, 0.4, 0.5) * s).rotation.y = -0.4
			_box(p + Vector3(0, 0.62, 0) * s, Vector3(0.5, 0.35, 0.45) * s).rotation.y = 0.8
		"coal":
			_ball(p, 0.6, 0.55)
		"crates":
			_crate(p + Vector3(-0.35, 0, 0), 0.65)
			_crate(p + Vector3(0.35, 0, 0.1), 0.55, 0.4)
			_crate(p + Vector3(-0.3, 0.65, 0), 0.45, 0.7)
		"barrels":
			_barrel(p + Vector3(-0.35, 0, 0))
			_barrel(p + Vector3(0.35, 0, 0.1), 0.85)
		"sacks":
			for o in [Vector3(-0.3, 0.2, 0), Vector3(0.3, 0.2, 0.1), Vector3(0, 0.5, 0.05)]:
				_ball(p + o, 0.3, 0.8)
		"baskets":
			for i in 3:
				_cyl(p + Vector3(-0.5 + i * 0.5, 0.2, 0), 0.22, 0.4)
		"mushbed":
			_box(p + Vector3(0, 0.1, 0), Vector3(1.1, 0.2, 0.6))
			for i in 4:
				var q := p + Vector3(-0.4 + i * 0.27, 0.2, (i % 2) * 0.2 - 0.1)
				_cyl(q + Vector3(0, 0.08, 0), 0.04, 0.16)
				_ball(q + Vector3(0, 0.18, 0), 0.12, 0.5)
		"bench":
			_box(p + Vector3(0, 0.45, 0), Vector3(1.4, 0.1, 0.4))
			for sx in [-1, 1]:
				_box(p + Vector3(sx * 0.55, 0.22, 0), Vector3(0.1, 0.44, 0.35))
		"cart":
			_box(p + Vector3(0, 0.6, 0), Vector3(1.2, 0.35, 0.8))
			for sz in [-1, 1]:
				_cyl(p + Vector3(0, 0.35, sz * 0.45), 0.35, 0.08, "z")
			_box(p + Vector3(0.9, 0.5, 0), Vector3(0.8, 0.06, 0.06))
		"rack":   # Gestell mit Querstange und Hängendem
			for sx in [-1, 1]:
				_box(p + Vector3(sx * 0.55, 0.75, 0), Vector3(0.08, 1.5, 0.08))
			_cyl(p + Vector3(0, 1.4, 0), 0.03, 1.2, "x")
			for i in 3:
				_box(p + Vector3(-0.3 + i * 0.3, 1.1, 0), Vector3(0.2, 0.55, 0.04))
		"hides":
			for sx in [-1, 1]:
				_box(p + Vector3(sx * 0.45, 0.7, 0), Vector3(0.08, 1.4, 0.08))
			_box(p + Vector3(0, 0.85, 0), Vector3(0.8, 0.9, 0.04))
		"hay":
			_ball(p, 0.6, 0.8)
		"trough":
			_box(p + Vector3(0, 0.18, 0), Vector3(1.2, 0.36, 0.45))
			_box(p + Vector3(0, 0.25, 0), Vector3(1.05, 0.3, 0.3), true)
		"mud":
			_ball(p, 0.75, 0.15)
		"coop":
			_box(p + Vector3(0, 0.35, 0), Vector3(0.8, 0.5, 0.6))
			_prism(PackedVector2Array([Vector2(-0.4, 0), Vector2(0, 0.35), Vector2(0.4, 0)]), p.x + 0.45, 0.6, 0.9, p.z)
		"tree":
			_tree(p, 1.8, 0.7)
		"bed":   # Beet mit Pflanzen
			_box(p + Vector3(0, 0.15, 0), Vector3(1.1, 0.3, 0.6))
			for i in 3:
				_ball(p + Vector3(-0.35 + i * 0.35, 0.35, 0), 0.17, 0.7)
		"target":   # Zielscheibe auf Ständer
			_box(p + Vector3(0, 0.5, -0.1), Vector3(0.08, 1.0, 0.08)).rotation.x = 0.3
			_cyl(p + Vector3(0, 0.9, 0.05), 0.45, 0.12, "z")
