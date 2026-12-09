## 34. Chat (Beakman-Methode, Skill iso-2d-in-3d-game-pipeline): eine Zeichnung auf einem groben 3D-Körper (Proxy).
## Der Körper wird aus dem Umriss der Zeichnung gebaut (je Höhe ein Oval so breit wie die Zeichnung), die Textur aus
## Sicht der festen Spielkamera daraufgelegt („Project from View“). Von der Kamera aus sieht man genau die Zeichnung,
## aber Licht, Schatten und Kollision sind echt. Gilt nur für die feste Kamera (45° gedreht, ~35° geneigt).
## Die Zeichnung: PNG mit freigestelltem Motiv (Alpha), frontal gezeichnet.
class_name PaintedProp
extends Node3D

const CamRig := preload("res://scripts/camera_rig.gd")
const RINGS := 28                  # Höhenschnitte des Körpers
const SIDES := 14                  # Ecken je Oval

@export var texture: Texture2D
@export var height := 2.4          # Höhe des gezeichneten Motivs in Metern
@export var depth := 0.6           # Tiefe des Körpers im Verhältnis zur Breite
@export var base_size := Vector3(1.1, 0.6, 1.1)   # Sockel (Stein); Höhe 0 = keiner


func _ready() -> void:
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.24, 0.23, 0.23)
	stone.roughness = 0.95
	if base_size.y > 0.0:
		var base := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = base_size
		base.mesh = bm
		base.material_override = stone
		base.position.y = base_size.y / 2.0
		add_child(base)
	var mi := MeshInstance3D.new()
	mi.mesh = _proxy(texture.get_image())
	mi.position.y = base_size.y
	var m := StandardMaterial3D.new()
	m.albedo_texture = texture
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.alpha_scissor_threshold = 0.5
	m.cull_mode = BaseMaterial3D.CULL_DISABLED   # Alpha schneidet Löcher – innen nicht durchsichtig werden lassen
	m.roughness = 0.85
	m.texture_repeat = false
	mi.material_override = m
	add_child(mi)
	# Kollision: Säule so breit wie der Sockel
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = maxf(base_size.x, base_size.z) * 0.5
	cyl.height = base_size.y + height
	shape.shape = cyl
	shape.position.y = cyl.height / 2.0
	body.add_child(shape)
	add_child(body)
	Lights.register_occluder.call_deferred(self)   # wirft im Feuerschein Schatten (Dunkelheits-Maske)


func _exit_tree() -> void:
	Lights.unregister_occluder(self)


func shadow_radius() -> float:
	return maxf(base_size.x, base_size.z) * 0.5


## Körper aus dem Umriss + UV aus Kamerasicht.
func _proxy(img: Image) -> ArrayMesh:
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	# Kamera-Achsen im eigenen Raum (falls der Knoten gedreht ist)
	var cam := global_basis.inverse() * Basis.from_euler(Vector3(deg_to_rad(CamRig.PITCH_DEG), deg_to_rad(CamRig.YAW_DEG), 0))
	var right := cam.x
	var up := cam.y
	var fwd := Vector3(cam.z.x, 0, cam.z.z).normalized()   # waagrecht zur Kamera hin
	var screen_h := height * up.y                          # so hoch erscheint der Körper im Bild
	var px := screen_h / h                                 # Meter je Bildpunkt
	var top := Vector3(0, height, 0).dot(up)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings: Array = []
	for r in RINGS:
		var k := float(r) / (RINGS - 1)                     # 0 unten … 1 oben
		var row := clampi(int((1.0 - k) * (h - 1)), 0, h - 1)
		# breiteste Ausdehnung in einem kleinen Fenster um die Zeile (dünne Spitzen nicht verlieren)
		var lo := w
		var hi := -1
		for y in range(maxi(row - h / RINGS, 0), mini(row + h / RINGS, h - 1) + 1):
			for x in w:
				if img.get_pixel(x, y).a > 0.5:
					lo = mini(lo, x)
					hi = maxi(hi, x)
		var hw := 0.02
		var cx := 0.0
		if hi >= lo:
			hw = (hi - lo + 1) * 0.5 * px * 1.08
			cx = ((lo + hi) * 0.5 - w * 0.5) * px
		var ring: Array[Vector3] = []
		for s in SIDES:
			var a := TAU * s / SIDES
			ring.append(right * (cx + cos(a) * hw) + fwd * (sin(a) * hw * depth) + Vector3(0, k * height, 0))
		rings.append(ring)
	var uv := func(p: Vector3) -> Vector2:
		return Vector2(0.5 + p.dot(right) / (w * px), (top - p.dot(up)) / screen_h)
	for r in RINGS - 1:
		for s in SIDES:
			var a: Vector3 = rings[r][s]
			var b: Vector3 = rings[r][(s + 1) % SIDES]
			var c: Vector3 = rings[r + 1][(s + 1) % SIDES]
			var d: Vector3 = rings[r + 1][s]
			for p in [a, c, b, a, d, c]:
				st.set_uv(uv.call(p))
				st.add_vertex(p)
	st.generate_normals()
	return st.commit()
