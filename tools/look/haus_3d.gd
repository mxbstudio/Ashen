## 40. Chat (Max' Idee): 3D-Häuser aus einfachen Formen, 6 ähnliche Varianten. Max übermalt die Ton-Vorlagen im
## Spielwinkel in Midjourney („Retexture“), das Bild wird per look_prop-Shader von vorn zurück aufs Modell gelegt
## (LookProp.model). Tür auf +z, Giebel mit Fenster auf +x (die Seiten, die die Kamera sieht).
## Aufruf: godot --path . --rendering-driver opengl3 --resolution 1024x1024 -s tools/look/haus_3d.gd
## → assets/look/haus_3d_<n>.res (Mesh) und /tmp/haus_vorlage_<n>.png (Ton-Bild, 8 m breit, Bildmitte C).
extends SceneTree

const W := 8.0
const C := Vector3(0.3, 2.4, 0.3)
# Länge (x), Tiefe (z), Dachhöhe, Kamin (x, z; y < 0 = keiner), Türversatz, Extra
const VARIANTS := [
	[4.0, 3.0, 2.3, Vector3(-1.2, 1, -0.6), 0.0, "fass"],
	[4.6, 3.0, 2.1, Vector3(1.4, 1, -0.6), -0.8, "schuppen"],
	[3.6, 3.0, 2.6, Vector3(0, -1, 0), 0.3, "vordach"],
	[4.2, 3.2, 2.3, Vector3(0.0, 1, -0.7), -1.0, "bank"],
	[4.0, 2.8, 2.4, Vector3(-1.3, 1, 0.5), 0.6, "kisten"],
	[4.4, 3.0, 2.2, Vector3(1.0, 1, 0.6), -0.4, "holz"],
]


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
	main.add_child(sun)
	sun.look_at_from_position(Vector3(8, 20, 18), Vector3.ZERO)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.keep_aspect = Camera3D.KEEP_WIDTH
	cam.size = W
	cam.far = 100
	cam.rotation_degrees = Vector3(-35.264, 45, 0)
	cam.position = C + cam.transform.basis.z * 40.0
	main.add_child(cam)
	for c in root.find_children("*", "CanvasLayer", true, false):
		c.visible = false
	print("anchor ", Vector2(0.5 - C.dot(cam.transform.basis.x) / W, 0.5 + C.dot(cam.transform.basis.y) / W))
	for n in VARIANTS.size():
		var house := build(clay, main, VARIANTS[n])
		for i in 10:
			await process_frame
		ResourceSaver.save(house.bake_static_mesh(), "res://assets/look/haus_3d_%d.res" % (n + 1))
		root.get_viewport().get_texture().get_image().save_png("/tmp/haus_vorlage_%d.png" % (n + 1))
		house.free()
	quit()


func _box(p: Vector3, s: Vector3, parent: Node, cut := false) -> CSGBox3D:
	var b := CSGBox3D.new()
	b.size = s
	b.position = p
	if cut:
		b.operation = CSGShape3D.OPERATION_SUBTRACTION
	parent.add_child(b)
	return b


## Prisma aus einem Umriss (in der z-y-Ebene), entlang x von x0 bis x0 - depth
func _prism(poly: PackedVector2Array, x0: float, y: float, depth: float, parent: Node) -> void:
	var p := CSGPolygon3D.new()
	p.polygon = poly
	p.depth = depth
	p.rotation.y = PI / 2
	p.position = Vector3(x0, y, 0)
	parent.add_child(p)


func _cyl(p: Vector3, r: float, h: float, parent: Node, lying := false) -> void:
	var c := CSGCylinder3D.new()
	c.radius = r
	c.height = h
	c.sides = 12
	c.position = p
	if lying:
		c.rotation.x = PI / 2
	parent.add_child(c)


func build(mat: Material, parent: Node, v: Array) -> CSGCombiner3D:
	var L: float = v[0]
	var D: float = v[1]
	var rh: float = v[2]
	var ch: Vector3 = v[3]
	var dx: float = v[4]
	var extra: String = v[5]
	var root := CSGCombiner3D.new()
	root.material_override = mat
	parent.add_child(root)
	var x1 := L / 2.0
	var z1 := D / 2.0
	_box(Vector3(0, 0.25, 0), Vector3(L + 0.3, 0.5, D + 0.3), root)             # Steinsockel
	_box(Vector3(0, 1.5, 0), Vector3(L, 2.0, D), root)                        # Wände
	# Fachwerk auf den sichtbaren Seiten (+z, +x)
	var posts := int(round(L / 1.3))
	for i in posts + 1:
		_box(Vector3(-x1 + 0.05 + i * (L - 0.1) / posts, 1.5, z1 + 0.03), Vector3(0.18, 2.0, 0.08), root)
	for y in [0.6, 2.45]:
		_box(Vector3(0, y, z1 + 0.03), Vector3(L, 0.16, 0.08), root)
		_box(Vector3(x1 + 0.03, y, 0), Vector3(0.08, 0.16, D), root)
	for z in [-z1 + 0.05, 0.0, z1 - 0.05]:
		_box(Vector3(x1 + 0.03, 1.5, z), Vector3(0.08, 2.0, 0.18), root)
	_box(Vector3(dx, 1.3, z1), Vector3(0.95, 1.6, 0.5), root, true)          # Türloch
	_box(Vector3(dx, 1.3, z1 - 0.2), Vector3(0.95, 1.6, 0.06), root)          # Tür (zurückgesetzt)
	for k in [-0.25, 0.0, 0.25]:
		_box(Vector3(dx + k, 1.3, z1 - 0.16), Vector3(0.03, 1.6, 0.03), root)
	_box(Vector3(x1, 1.65, -0.6), Vector3(0.2, 0.6, 0.7), root, true)         # Fenster im Giebel
	if extra == "bank":
		_box(Vector3(dx + 1.6, 1.65, z1), Vector3(0.7, 0.6, 0.2), root, true)  # zweites Fenster vorn
	# Dach: volles Prisma (keine Lücke zwischen Dach und Wand), Überstand rundum
	var e := 0.45
	_prism(PackedVector2Array([Vector2(-z1 - e, -0.15), Vector2(0, rh), Vector2(z1 + e, -0.15)]), x1 + 0.35, 2.5, L + 0.7, root)
	if ch.y > 0.0:
		var top := 2.5 + rh * (1.0 - absf(ch.z) / (z1 + e)) + 0.7
		_box(Vector3(ch.x, top / 2.0 + 1.0, ch.z), Vector3(0.6, top - 2.0, 0.6), root)   # Kamin
	match extra:
		"fass":
			_cyl(Vector3(dx + 1.3, 0.45, z1 + 0.55), 0.32, 0.9, root)
			_woodpile(Vector3(x1 + 0.55, 0, 0.35), 3, root)
		"schuppen":   # Anbau mit Pultdach am Giebel
			_box(Vector3(x1 + 0.75, 0.9, -0.3), Vector3(1.5, 1.8, D - 0.8), root)
			_box(Vector3(x1 + 0.8, 2.05, -0.3), Vector3(1.9, 0.1, D - 0.4), root).rotation.z = -0.3
			_cyl(Vector3(dx + 1.0, 0.45, z1 + 0.55), 0.32, 0.9, root)
		"vordach":   # kleines Dach auf zwei Pfosten über der Tür
			for k in [-0.7, 0.7]:
				_box(Vector3(dx + k, 1.15, z1 + 0.9), Vector3(0.14, 2.3, 0.14), root)
			_box(Vector3(dx, 2.4, z1 + 0.5), Vector3(1.9, 0.1, 1.2), root).rotation.x = 0.3
			_cyl(Vector3(dx - 1.3, 0.45, z1 + 0.5), 0.32, 0.9, root)
		"bank":
			_box(Vector3(dx + 1.6, 0.95, z1 + 0.5), Vector3(1.4, 0.12, 0.45), root)
			for k in [-0.55, 0.55]:
				_box(Vector3(dx + 1.6 + k, 0.7, z1 + 0.5), Vector3(0.12, 0.5, 0.4), root)
			_woodpile(Vector3(x1 + 0.55, 0, -0.4), 2, root)
		"kisten":
			_box(Vector3(dx - 1.3, 0.35, z1 + 0.6), Vector3(0.7, 0.7, 0.7), root)
			_box(Vector3(dx - 1.25, 0.95, z1 + 0.6), Vector3(0.5, 0.5, 0.5), root).rotation.y = 0.4
			_box(Vector3(x1 + 0.6, 0.3, 0.6), Vector3(0.6, 0.6, 0.9), root)
		"holz":   # großer Holzstapel unter einem Brett am Giebel, Regentonne
			_woodpile(Vector3(x1 + 0.55, 0, -0.2), 4, root)
			_box(Vector3(x1 + 0.6, 1.05, -0.2), Vector3(0.7, 0.06, 1.4), root)
			_cyl(Vector3(dx + 1.2, 0.5, z1 + 0.55), 0.36, 1.0, root)
	return root


func _woodpile(p: Vector3, rows: int, parent: Node) -> void:
	for i in rows:
		for j in rows - i:
			var c := CSGCylinder3D.new()
			c.radius = 0.12
			c.height = 1.0
			c.sides = 8
			c.rotation.z = PI / 2
			c.rotation.y = PI / 2
			c.position = p + Vector3(0, 0.12 + i * 0.21, (j + i * 0.5) * 0.25 - rows * 0.12)
			parent.add_child(c)
