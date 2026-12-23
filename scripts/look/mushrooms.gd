## Düstere Pilze aus Code (23.12., Max' Wahl aus drei Entwürfen, Projektordner look/pilze/): in den Beeten der Sammlerhütte
## „Wundkappen“ (aufgerissene dunkle Hüte), an wilden Stellen „Schädelbrut“ (graue Pilze um einen Schädel).
## make() gibt eine Stelle aus PARTS Teilen, die beim Pflücken nach und nach verschwinden (resource_node.gd).
class_name Mushrooms
extends RefCounted

const PARTS := 5
const VARIANTS := 3
const BONE := Color(0.17, 0.155, 0.135, 0.0)
const GILL := Color(0.055, 0.115, 0.105)
const BLOOD := [BONE, Color(0.085, 0.03, 0.028, 0.0), Color(0.13, 0.075, 0.06, 0.0), GILL]   # Stiel, Hut, Rand, Lamellen
const ASH := [BONE, Color(0.11, 0.095, 0.075, 0.0), Color(0.17, 0.14, 0.11, 0.0), GILL]

static var _mat: ShaderMaterial
static var _halo_mesh: PlaneMesh
static var _shapes := {}           # [wild, Variante] -> Netze (einmal gebaut, für alle Stellen)
static var _skull_mesh: ArrayMesh
static var _tuft_mesh: ArrayMesh


## wild = Schädelbrut, sonst Wundkappen. Kinder 0…PARTS−1 = die Pilze, dahinter der Schein und (wild) der Schädel.
static func make(wild: bool) -> Node3D:
	var v := randi() % VARIANTS
	var key := [wild, v]
	if not _shapes.has(key):
		_shapes[key] = _build(wild, v)
	var root := Node3D.new()
	for m: ArrayMesh in _shapes[key]:
		_add(root, m)
	root.add_child(_halo())
	if wild:
		if _skull_mesh == null:
			_skull_mesh = _skull()
		var skull := _add(root, _skull_mesh)
		skull.transform = Transform3D(Basis(Vector3.UP, 0.62) * Basis(Vector3.RIGHT, -0.62) * Basis(Vector3.BACK, 0.2) * Basis.from_scale(Vector3.ONE * 1.12), Vector3(0.02, 0.12, 0.02))
	root.rotation.y = randf_range(-0.35, 0.35) if wild else randf() * TAU   # der Schädel schaut zur Kamera
	return root


## Büschel in den Körben der Sammlerhütte (LookProp._mark): alles in einem Netz, weil dort nichts einzeln gepflückt wird.
static func tuft() -> Node3D:
	if _tuft_mesh == null:
		var st := _begin()
		for m: ArrayMesh in _build(false, 0):
			st.append_from(m, 0, Transform3D())
		_tuft_mesh = st.commit()
	var root := Node3D.new()
	_add(root, _tuft_mesh)
	root.add_child(_halo())
	root.rotation.y = randf() * TAU
	return root


static func _add(root: Node3D, m: ArrayMesh) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = _material()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(mi)
	return mi


static func _material() -> ShaderMaterial:
	if _mat == null:
		var glow := ShaderMaterial.new()
		glow.shader = preload("res://shaders/pilz_glut.gdshader")
		glow.render_priority = LookProp.OVER_DARK
		_mat = ShaderMaterial.new()
		_mat.shader = preload("res://shaders/pilz.gdshader")
		_mat.next_pass = glow
		_mat.set_shader_parameter("n", preload("res://shaders/smoke_noise.png"))
	return _mat


## Schein auf dem Boden.
static func _halo() -> MeshInstance3D:
	if _halo_mesh == null:
		var g := Gradient.new()
		g.colors = PackedColorArray([Color.WHITE, Color(1, 1, 1, 0.35), Color(1, 1, 1, 0)])
		g.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
		var tex := GradientTexture2D.new()
		tex.gradient = g
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1, 0.5)
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
		m.albedo_texture = tex
		m.albedo_color = Color(0.1, 0.36, 0.3, 0.45)
		m.render_priority = LookProp.OVER_DARK
		_halo_mesh = PlaneMesh.new()
		_halo_mesh.size = Vector2(1.9, 1.9)
		_halo_mesh.material = m
	var mi := MeshInstance3D.new()
	mi.mesh = _halo_mesh
	mi.position.y = 0.04
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


static func _build(wild: bool, v: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 95 + v * 31
	var list := []
	for i in PARTS:
		var a := TAU * i / PARTS + rng.randf_range(-0.3, 0.3)
		var out := Vector3(cos(a), 0, sin(a))
		var far := rng.randf_range(0.27, 0.46)
		var side := out.cross(Vector3.UP).normalized()
		var st := _begin()
		for j in (4 if wild else 3):
			if wild:
				var k := rng.randf_range(0.4, 1.0) * (0.6 if out.dot(Vector3(1, 0, 1)) > 0.5 else 1.0)   # vorn niedrig: das Gesicht bleibt frei
				var at := out * 0.36 + Vector3(rng.randf_range(-0.12, 0.12), 0, rng.randf_range(-0.12, 0.12))
				_hat(st, Transform3D(Basis(side, -rng.randf_range(0.15, 0.4)), at), 0.36 * k, 0.17 * k, out * 0.6, rng, ASH)
			else:   # ein großer, zwei kleine
				var k := 1.0 if j == 0 else rng.randf_range(0.4, 0.65)
				var at := out * far + (Vector3(rng.randf_range(-0.17, 0.17), -0.02, rng.randf_range(-0.17, 0.17)) if j else Vector3.ZERO)
				_hat(st, Transform3D(Basis(side, -rng.randf_range(0.15, 0.4)), at), rng.randf_range(0.26, 0.46) * k, rng.randf_range(0.18, 0.25) * k, out * 0.4, rng, BLOOD)
		if wild and i == 0:   # brechen aus dem Hinterkopf
			for q in [[Vector3(-0.08, 0.2, -0.1), 0.26, 0.15], [Vector3(0.05, 0.22, -0.12), 0.15, 0.09], [Vector3(-0.14, 0.16, 0.02), 0.12, 0.07]]:
				_hat(st, Transform3D(Basis(Vector3(1, 0, -1).normalized(), -0.25), q[0]), q[1], q[2], Vector3(-0.4, 0, -0.4), rng, ASH)
		list.append(_done(st))
	return list


static func _begin() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st


static func _done(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_normals()
	return st.commit()


static func _quad(st: SurfaceTool, p: Array, c: Array, wet: float, ang := Vector2.ZERO, rad := Vector2.ZERO, cap := 0.0) -> void:
	for i in [0, 1, 3, 0, 3, 2]:
		st.set_color(c[i])
		st.set_uv(Vector2(wet, ang[i % 2]))
		st.set_uv2(Vector2(rad[i / 2], cap))
		st.add_vertex(p[i])


## Rotationskörper entlang einer gebogenen Achse. prof = [Höhe, Radius, Farbe(a = Glut), nass]; wob = welliger Rand
static func _lathe(st: SurfaceTool, base: Transform3D, prof: Array, seg: int, bend: Vector3, wob := 0.0, seed := 0.0, gills := false, cap := 0.0) -> void:
	var ring := func(k: int, i: int) -> Vector3:
		var q: Array = prof[k]
		var a := TAU * i / seg
		var r: float = q[1] * (1.0 + wob * (sin(a * 3.0 + seed) * 0.6 + sin(a * 5.0 + seed * 2.0) * 0.4))
		var y: float = q[0] + wob * q[1] * 0.35 * sin(a * 2.0 + seed * 1.7)
		return base * (Vector3(cos(a) * r, y, sin(a) * r) + bend * q[0] * q[0])
	for k in prof.size() - 1:
		for i in seg:
			var f := 1.0 if not gills or i % 2 == 0 else 0.35
			var c0: Color = prof[k][2]
			var c1: Color = prof[k + 1][2]
			c0 = Color(c0.r * f, c0.g * f, c0.b * f, c0.a * f)
			c1 = Color(c1.r * f, c1.g * f, c1.b * f, c1.a * f)
			_quad(st, [ring.call(k, i), ring.call(k, i + 1), ring.call(k + 1, i), ring.call(k + 1, i + 1)], [c0, c0, c1, c1], prof[k][3], Vector2(i, i + 1) / seg, Vector2(prof[k][1], prof[k + 1][1]) / prof[0][1], cap)


## Hutpilz mit Lamellen, Ring und schwerem Rand
static func _hat(st: SurfaceTool, at: Transform3D, h: float, r: float, bend: Vector3, rng: RandomNumberGenerator, col: Array) -> void:
	const bell := 0.35   # so tief hängt der Hut
	var stem: Color = col[0]
	var top: Color = col[1]
	var rim: Color = col[2]
	var gill: Color = col[3]
	var t := r * 0.17
	_lathe(st, at, [[0.0, t * 1.9, stem * 0.5, 0.1], [h * 0.12, t * 1.2, stem * 0.75, 0.1], [h * 0.5, t * 0.85, stem, 0.2], [h * 0.95, t * 0.8, Color(stem, 0.3), 0.2]], 6, bend)
	var sd := rng.randf() * 9.0
	_lathe(st, at, [[h * 0.66, t * 2.0, stem * 0.6, 0.1], [h * 0.72, t * 0.9, stem * 0.9, 0.1]], 7, bend, 0.25, sd)   # zerfetzter Ring
	# Unterseite: Lamellen
	_lathe(st, at, [[h * 0.93, t * 0.8, Color(gill, 1.0), 0.0], [h * (0.93 - bell * 0.15), r * 0.6, Color(gill, 0.75), 0.0], [h * (0.93 - bell * 0.42), r * 0.97, Color(gill * 0.7, 0.3), 0.0]], 16, bend, 0.1, sd, true)
	# Hut: breit, eingesunken, der Rand reißt auf
	_lathe(st, at, [[h * (0.92 - bell * 0.46), r * 1.0, rim, 0.3], [h * (0.97 - bell * 0.28), r * 0.96, rim, 0.5], [h * (1.0 - bell * 0.08), r * 0.74, top, 0.7],
			[h + r * 0.1, r * 0.42, top * 0.8, 0.8], [h + r * 0.13, r * 0.18, top * 0.7, 0.8], [h + r * 0.1, 0.002, top * 0.5, 0.8]], 18, bend, 0.13, sd, false, 1.0)


static func _skull() -> ArrayMesh:
	var st := _begin()
	var seg := 60
	var rows := 40
	var f := func(i: int, j: int) -> Array:
		var a := TAU * i / seg
		var b := PI * j / rows
		var v := Vector3(sin(b) * sin(a), cos(b), sin(b) * cos(a))
		var p := Vector3(v.x * 0.15, v.y * 0.155, v.z * 0.19)
		if v.y < -0.1 and v.z > 0.0: p.x *= 0.78; p.y *= 1.15   # Kiefer
		if v.z < 0.0: p *= 1.06
		var dark := 0.0
		var hole := 0.0
		for e in [[Vector3(0.4, 0.02, 0.9), 0.31, 0.07], [Vector3(-0.4, 0.02, 0.9), 0.31, 0.07], [Vector3(0.05, -0.38, 0.95), 0.12, 0.04], [Vector3(-0.05, -0.38, 0.95), 0.12, 0.04]]:
			var q := v.distance_to(e[0].normalized())
			var u := 1.0 - smoothstep(e[1] * 0.7, e[1], q)
			p -= v * e[2] * u
			dark = maxf(dark, u)
			if e[1] > 0.2: hole = maxf(hole, 1.0 - smoothstep(0.0, e[1] * 0.75, q))
		for e in [Vector3(0.75, -0.45, 0.55), Vector3(-0.75, -0.45, 0.55)]:   # hohle Wangen
			var u := 1.0 - smoothstep(0.1, 0.34, v.distance_to(e.normalized()))
			p -= v * 0.035 * u
			dark = maxf(dark, u * 0.55)
		if v.y < -0.62 and v.y > -0.88 and v.z > 0.25: dark = maxf(dark, 0.85 if absf(v.y + 0.75) < 0.025 or absf(sin(v.x * 34.0)) < 0.3 else 0.0)   # Zähne
		var c := Color(0.17, 0.14, 0.105).lerp(Color(0.012, 0.012, 0.012), dark)
		return [p, Color(c, 0.8 * hole)]
	var g := []
	for i in seg + 1:
		g.append(range(rows + 1).map(func(j): return f.call(i, j)))
	for i in seg:
		for j in rows:
			var q := [g[i][j], g[i + 1][j], g[i][j + 1], g[i + 1][j + 1]]
			_quad(st, q.map(func(x): return x[0]), q.map(func(x): return x[1]), 0.25)
	return _done(st)
