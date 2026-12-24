## Kleine Bauten aus Code ohne Klötze (24.12.): krumme Stangen mit der Rinde der Kiefern, gedrehte Körper (Fässer, Urnen)
## und durchhängendes Leder. Nur zwei Materialien, darum fasst MeshMerge ein ganzes Gerüst zu zwei Zeichenaufrufen zusammen.
class_name Holzbau

const Outline := preload("res://scripts/look/baum_umriss.gd")
const IRON := Color(0.13, 0.12, 0.12)
const HIDE := Color(0.27, 0.19, 0.14)
const ASH := Color(0.5, 0.48, 0.46)
const CLAY := Color(0.24, 0.17, 0.13)
const STAVE := Color(0.2, 0.145, 0.1)
const STRAW := Color(0.36, 0.29, 0.18)

static var _bark: ShaderMaterial
static var _paint: StandardMaterial3D


## Rinde aus dem Baum-Atlas: ein gerades Stück des ersten entasteten Stamms.
static func bark() -> ShaderMaterial:
	if _bark == null:
		_bark = ShaderMaterial.new()
		_bark.shader = preload("res://shaders/rundholz.gdshader")
		_bark.set_shader_parameter("col_tex", preload("res://assets/look/wald/baum_farbe.webp"))
		var at := func(h: float) -> float: return (0.5 - (h * 0.8165 - Outline.RECT.y) / Outline.RECT.w) / Outline.GRID.y
		var u: float = (0.14 - Outline.RECT.x) / Outline.RECT.z + 0.5 - Outline.STRIPS[0]
		_bark.set_shader_parameter("strip", Vector4((Outline.GRID.x - 1.0 + u) / Outline.GRID.x,
				0.2 / Outline.RECT.z / Outline.GRID.x, at.call(2.2), at.call(4.4)))
	return _bark


## Leder, Ton, Eisen, Asche: Farbe je Ecke, fleckig durch Rauschen.
static func paint() -> StandardMaterial3D:
	if _paint == null:
		_paint = StandardMaterial3D.new()
		_paint.vertex_color_use_as_albedo = true
		var n := FastNoiseLite.new()
		n.frequency = 0.03
		_paint.albedo_color = Color(1.7, 1.7, 1.7)
		_paint.albedo_texture = ImageTexture.create_from_image(n.get_seamless_image(128, 128))
		_paint.uv1_triplanar = true
		_paint.uv1_scale = Vector3.ONE * 0.9
		_paint.cull_mode = BaseMaterial3D.CULL_DISABLED
		_paint.roughness = 0.95
	return _paint


static func _put(root: Node3D, mesh: Mesh, mat: Material, xf: Transform3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.transform = xf
	root.add_child(mi)
	return mi


## Stange von a nach b, oben etwas dünner. flat < 1: gespaltenes Brett (quer zur Achse r breit, r · flat dick).
static func pole(root: Node3D, a: Vector3, b: Vector3, r: float, flat := 1.0) -> void:
	var c := CylinderMesh.new()
	c.bottom_radius = r
	c.top_radius = r * 0.85
	c.height = a.distance_to(b)
	c.radial_segments = 8
	c.rings = 1
	var y := (b - a).normalized()
	var z := (Vector3.UP if absf(y.y) < 0.9 else Vector3.BACK).slide(y).normalized()
	_put(root, c, bark(), Transform3D(Basis(y.cross(z), y, z * flat), (a + b) * 0.5))


## Gedrehter Körper um die Hochachse. prof = von unten nach oben [Halbmesser, Höhe, Farbe].
static func turned(root: Node3D, at: Transform3D, prof: Array, sides := 14) -> void:
	var f := func(u: float, v: float) -> Array:
		var p: Array = prof[roundi(v * (prof.size() - 1))]
		return [Vector3(cos(u * TAU) * p[0], p[1], sin(u * TAU) * p[0]), p[2]]
	_put(root, _surface(f, Vector2i(sides, prof.size() - 1)), paint(), at)


## Tuch: f(u, v) → [Punkt, Farbe], u und v von 0 bis 1.
static func cloth(root: Node3D, at: Transform3D, f: Callable, n := 10) -> void:
	_put(root, _surface(f, Vector2i(n, n)), paint(), at)


static func _surface(f: Callable, n: Vector2i) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in n.y + 1:
		for i in n.x + 1:
			var q: Array = f.call(float(i) / n.x, float(j) / n.y)
			st.set_color(q[1])
			st.add_vertex(q[0])
	var w := n.x + 1
	for j in n.y:
		for i in n.x:
			for k in [0, 1, w, 1, w + 1, w]:
				st.add_index(j * w + i + k)
	st.generate_normals()
	return st.commit()


static func barrel(root: Node3D, at: Transform3D) -> void:
	turned(root, at, [[0.24, 0.0, STAVE], [0.27, 0.12, STAVE], [0.285, 0.12, IRON], [0.295, 0.2, IRON], [0.285, 0.2, STAVE],
			[0.31, 0.38, STAVE], [0.29, 0.56, STAVE], [0.3, 0.56, IRON], [0.29, 0.64, IRON], [0.27, 0.64, STAVE],
			[0.245, 0.76, STAVE], [0.215, 0.76, STAVE], [0.21, 0.7, STAVE * 0.5], [0.0, 0.7, STAVE * 0.6]])


## Gestell mit zwei hängenden Häuten.
static func rack(root: Node3D, at: Transform3D) -> void:
	for s in [-1.0, 1.0]:
		pole(root, at * Vector3(s * 0.78, 0, 0.1), at * Vector3(s * 0.66, 1.45, 0), 0.055)
		cloth(root, at, func(u: float, v: float) -> Array:
			var x := (u - 0.5) * lerpf(0.42, 0.56, sin(v * PI))
			var rag := 0.1 * sin(u * 17.0 + s * 2.0) * smoothstep(0.7, 1.0, v)
			return [Vector3(s * 0.31 + x, 1.34 - v * 0.85 + rag, 0.07 + 0.05 * sin(u * 7.0 + s) * v), HIDE * (0.75 + 0.5 * absf(u - 0.5))])
	pole(root, at * Vector3(-0.92, 1.33, 0.02), at * Vector3(0.9, 1.38, 0), 0.045)


## Abgestorbener Baum mit kahlen Ästen.
static func dead_tree(root: Node3D, at: Transform3D) -> void:
	var top := at * Vector3(0.15, 1.5, 0.05)
	pole(root, at.origin, top, 0.13)
	pole(root, top, at * Vector3(-0.1, 2.5, 0.1), 0.085)
	for b in [[0.9, 0.7, 1.7, 0.2], [1.3, -0.75, 2.1, -0.1], [1.5, 0.6, 2.4, -0.4], [1.9, -0.6, 2.7, 0.35]]:
		pole(root, at * Vector3(0.05, b[0], 0.04), at * Vector3(b[1], b[2], b[3]), 0.045)


## Halber Stamm auf zwei Klötzen.
static func bench(root: Node3D, at: Transform3D) -> void:
	pole(root, at * Vector3(-0.75, 0.42, 0), at * Vector3(0.75, 0.42, 0), 0.2, 0.45)
	for s in [-0.5, 0.5]:
		pole(root, at * Vector3(s, 0, 0), at * Vector3(s, 0.38, 0), 0.13)


## Offener Unterstand mit Bretterdach und Holzstapel.
static func shed(root: Node3D, at: Transform3D) -> void:
	for sx in [-0.7, 0.7]:
		pole(root, at * Vector3(sx, 0, -0.5), at * Vector3(sx, 1.65, -0.5), 0.06)
		pole(root, at * Vector3(sx, 0, 0.5), at * Vector3(sx, 1.25, 0.5), 0.06)
	for i in 6:
		var x := -0.8 + i * 0.32
		pole(root, at * Vector3(x, 1.76 + 0.03 * (i % 2), -0.75), at * Vector3(x + 0.03, 1.2 + 0.03 * (i % 2), 0.8), 0.18, 0.2)
	for i in 6:
		pole(root, at * Vector3(-0.55, 0.13 + (i / 3) * 0.23, -0.3 + (i % 3) * 0.25), at * Vector3(0.55, 0.13 + (i / 3) * 0.23, -0.28 + (i % 3) * 0.25), 0.12)


## Aschefänger (16.12., Idee Max): vier Stangen, dazwischen ein Trichter aus Leder, der die Asche in die Urne führt.
static func ash_catcher(root: Node3D) -> void:
	for sx in [-1.0, 1.0]:
		for sz in [-1.0, 1.0]:
			pole(root, Vector3(sx * 1.75, 0, sz * 1.5), Vector3(sx * 1.5, 2.55, sz * 1.3), 0.085)
			pole(root, Vector3(sx * 1.68, 0.75, sz * 1.44), Vector3(sx * 0.5, 0.05, sz * 0.42), 0.05)   # Strebe
	for s in [-1.0, 1.0]:
		pole(root, Vector3(-1.75, 2.3, s * 1.33), Vector3(1.75, 2.36, s * 1.33), 0.055)
		pole(root, Vector3(s * 1.53, 2.26, -1.6), Vector3(s * 1.53, 2.3, 1.6), 0.055)
	cloth(root, Transform3D.IDENTITY, func(u: float, v: float) -> Array:
		var p := Vector2(u, v) * 2.0 - Vector2.ONE
		var r := maxf(absf(p.x), absf(p.y))
		var sag := (1.0 - minf(absf(p.x), absf(p.y)) / maxf(r, 0.01)) * r * r   # zwischen den Stangen hängt der Rand durch
		var y := 1.05 + 1.25 * pow(r, 1.5) - 0.2 * sag + 0.03 * sin(p.angle() * 9.0) * r
		return [Vector3(p.x * 1.48, y, p.y * 1.28), ASH.lerp(HIDE, smoothstep(0.25, 0.8, r + 0.12 * sin(p.angle() * 5.0)))], 16)
	turned(root, Transform3D.IDENTITY, [[0.26, 0.0, CLAY], [0.42, 0.22, CLAY], [0.47, 0.45, CLAY], [0.485, 0.45, IRON],
			[0.48, 0.53, IRON], [0.46, 0.53, CLAY], [0.33, 0.78, CLAY], [0.31, 0.86, CLAY], [0.38, 0.93, CLAY * 1.3],
			[0.33, 0.93, CLAY * 0.6], [0.3, 0.88, ASH], [0.0, 0.96, ASH * 1.15]], 18)
	turned(root, Transform3D(Basis.IDENTITY, Vector3(0.62, 0, 0.4)), [[0.42, 0.0, ASH * 0.55], [0.2, 0.1, ASH * 0.8], [0.0, 0.17, ASH]])


## Übungsplatz: zwei Strohmänner am Kreuz und ein Ständer mit Speeren.
static func training(root: Node3D) -> void:
	for s in [-1.0, 1.0]:
		var at := Transform3D(Basis(Vector3.UP, 0.5 * s) * Basis(Vector3.BACK, 0.06 * s), Vector3(s * 0.95, 0, 0.15 * s))
		pole(root, at.origin, at * Vector3(0, 1.75, 0), 0.075)
		pole(root, at * Vector3(-0.62, 1.32, 0), at * Vector3(0.62, 1.36, 0), 0.05)
		turned(root, at, [[0.05, 0.62, STRAW * 0.6], [0.24, 0.7, STRAW], [0.23, 0.92, HIDE], [0.25, 0.94, IRON], [0.25, 1.0, IRON],
				[0.24, 1.02, HIDE], [0.29, 1.28, HIDE], [0.17, 1.46, HIDE * 0.8], [0.06, 1.5, STRAW]])
		turned(root, at * Transform3D(Basis.IDENTITY, Vector3(0.02, 1.52, 0)), [[0.05, 0.0, STRAW * 0.6], [0.15, 0.08, STRAW],
				[0.17, 0.17, STRAW], [0.185, 0.17, IRON], [0.15, 0.3, IRON], [0.0, 0.38, IRON * 1.3]])
	pole(root, Vector3(-0.6, 0, -1.0), Vector3(-0.55, 1.0, -1.0), 0.06)
	pole(root, Vector3(0.6, 0, -1.0), Vector3(0.55, 1.0, -1.0), 0.06)
	pole(root, Vector3(-0.75, 0.92, -1.0), Vector3(0.75, 0.95, -1.0), 0.045)
	for x in [-0.4, -0.12, 0.2, 0.42]:
		var foot := Vector3(x, 0, -0.72)
		var tip := Vector3(x + 0.08, 1.8, -1.12)
		pole(root, foot, tip, 0.024)
		turned(root, Transform3D(Basis(Quaternion(Vector3.UP, (tip - foot).normalized())), tip), [[0.02, -0.04, IRON], [0.045, 0.05, IRON * 1.6], [0.0, 0.26, IRON * 2.0]], 6)


## Niedriger Zaun von a nach b.
static func fence(root: Node3D, a: Vector3, b: Vector3) -> void:
	var n := maxi(roundi(a.distance_to(b) / 0.8), 1)
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		pole(root, p, p + Vector3(0.05 * sin(k * 2.7), 0.62 + 0.1 * sin(k * 4.1), 0.05 * cos(k * 3.3)), 0.055)
	for y in [0.25, 0.48]:
		pole(root, a + Vector3.UP * (y - 0.02), b + Vector3.UP * (y + 0.03), 0.032)
