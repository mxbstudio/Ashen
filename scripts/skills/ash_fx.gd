## Asche-Skills (22.12., Max: Reel „Aurea Fyllo“ als dunkle Asche): Sichelhieb, Strahl mit Dornenkranz, Dornen aus dem
## Boden, Sturm und Kuppel. Nur Bild, kein Schaden. Alles liegt über der Dunkelheits-Maske und räumt sich selbst ab.
class_name AshFx

const OVER_DARK := Material.RENDER_PRIORITY_MIN + 3
const EMBER := Color(1.0, 0.36, 0.1)
const BONE := Color(0.95, 0.88, 0.7)
static var _spike: ArrayMesh
static var _funnel: ArrayMesh


static func material(shader: Shader, over := 0) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = shader
	m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	m.render_priority = OVER_DARK + over
	return m


static func node(parent: Node, mesh: Mesh, m: ShaderMaterial) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Shader-Wert `key` in `time` Sekunden von 0 auf `to` laufen lassen, dann den Knoten löschen.
static func _run(n: Node, m: ShaderMaterial, key: String, to: float, time: float) -> void:
	m.set_shader_parameter(key, 0.0)
	var tw := n.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter(key, v), 0.0, to, time)
	tw.tween_callback(n.queue_free)


## Hieb: Aschesichel vom Helden aus, `arc` Grad breit, bis `reach` Meter. flip: schlägt von der anderen Seite.
static func slash(parent: Node, pos: Vector3, dir: Vector3, reach: float, arc: float, flip := false) -> void:
	var mesh := _arc_mesh(deg_to_rad(arc), reach * 0.42, reach)
	for smoke in [1, 0]:
		var m := material(preload("res://shaders/asche_hieb.gdshader"), 1 - smoke)
		m.set_shader_parameter("smoke", float(smoke))
		m.set_shader_parameter("taper", 0.0 if arc >= 360.0 else 1.0)
		m.set_shader_parameter("len", deg_to_rad(arc) * reach)
		var mi := node(parent, mesh, m)
		mi.global_position = pos + Vector3(0, 1.0 - 0.25 * smoke, 0)
		mi.basis = Basis(Vector3.UP, atan2(dir.x, dir.z)) * Basis(Vector3.BACK, (-0.2 if flip else 0.2) * (0.0 if arc >= 360.0 else 1.0))
		if flip:
			mi.basis = mi.basis * Basis.from_scale(Vector3(-1, 1, 1))
		_run(mi, m, "t", 1.0, 0.5 + 0.25 * smoke)
	ImpactFx.ash(parent, pos + dir * reach * 0.7 + Vector3(0, 0.9, 0), 0.6)
	ImpactFx.sparks(parent, pos + dir * reach * 0.8 + Vector3(0, 0.9, 0), 10)
	Lights.cold_flash(pos + dir * reach * 0.6, reach, EMBER, 0.45)


## Strahl vom Helden aus, dahinter öffnet sich ein Kranz aus verkohlten Dornen. Fahles Knochenlicht statt Glut (Max: die
## Lanze ist ein Licht-Skill).
static func beam(parent: Node, pos: Vector3, dir: Vector3, length: float) -> void:
	var time := 0.75   # s
	var from := pos + dir * 0.9 + Vector3(0, 1.1, 0)
	var cam := parent.get_viewport().get_camera_3d()
	var side := dir.cross(cam.global_basis.z).normalized()   # Fläche immer zur festen Kamera gedreht
	var m := material(preload("res://shaders/asche_strahl.gdshader"), 1)
	m.set_shader_parameter("len", length)
	m.set_shader_parameter("pale", 1.0)
	var mi := node(parent, PlaneMesh.new(), m)   # 2 × 2 m
	mi.global_transform = Transform3D(Basis(side * 1.25, dir.cross(side), dir * length * 0.5), from + dir * length * 0.5)
	_run(mi, m, "t", 1.0, time)
	var list := []
	for ring in 3:
		for i in 9:
			var a: float = TAU * (i + ring * 0.5) / 9.0 + randf_range(-0.1, 0.1)
			var out: Vector3 = side * cos(a) + side.cross(dir) * sin(a)
			var up := (out - dir * (0.5 - 0.45 * ring)).normalized()   # Blätter öffnen sich nach hinten
			var h: float = [1.35, 1.05, 0.7][ring] * randf_range(0.8, 1.15)
			list.append([from + out * 0.16, up, 0.2, h, ring * 0.03 + randf() * 0.03])
	spikes(parent, list, time - 0.15, 1.0)
	var end := from + dir * length
	ImpactFx.sparks(parent, end, 22)
	ImpactFx.ash(parent, end, 1.0)
	Lights.cold_flash(from, 3.0, BONE, time)
	Lights.cold_flash(end, 3.5, BONE, time)


## Dornenreihe: in jeder Wabe brechen Dornen aus dem Boden, nah beim Helden zuerst. Größe nach Schadensfarbe (1–4).
static func thorns(parent: Node, pos: Vector3, cells: Array, tiers: Array) -> void:
	var list := []
	for i in cells.size():
		var c := Vector3(cells[i].x, 0, cells[i].z)
		var away := c - Vector3(pos.x, 0, pos.z)
		var delay := away.length() * 0.028
		away = away.normalized()
		var big: float = 1.25 + 0.3 * tiers[i]
		for j in Config.eco(7, 4):
			var a: float = TAU * j / 6.0 + randf_range(-0.5, 0.5)
			var out := Vector3(cos(a), 0, sin(a)) * (0.0 if j == 0 else randf_range(0.35, 0.75))
			var h := big * (randf_range(1.35, 1.7) if j == 0 else randf_range(0.5, 0.95))
			var up := (Vector3.UP + away * 0.5 + out * 0.6).normalized()
			list.append([c + out - Vector3(0, 0.15, 0), up, h * randf_range(0.12, 0.17), h, delay + randf() * 0.05])
		if i % 2 == 0:
			ImpactFx.ash(parent, c + Vector3(0, 0.3, 0), 0.35)
		Lights.cold_flash(c, 1.8, EMBER, 0.9)
	spikes(parent, list, 0.85)


## Dornen als ein MultiMesh. list: [Fuß, Richtung, Halbmesser, Höhe, Verzögerung (s)].
static func spikes(parent: Node, list: Array, life: float, pale := 0.0) -> void:
	if _spike == null:
		_spike = _spike_mesh()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _spike
	mm.instance_count = list.size()
	var late := 0.0
	for i in list.size():
		var s: Array = list[i]
		var up: Vector3 = s[1]
		var b := Basis(Quaternion(Vector3.UP, up)) * Basis(Vector3.UP, randf() * TAU)
		mm.set_instance_transform(i, Transform3D(b * Basis.from_scale(Vector3(s[2], s[3], s[2])), s[0]))
		mm.set_instance_custom_data(i, Color(s[4], randf(), 0, 0))
		late = maxf(late, s[4])
	var m := material(preload("res://shaders/asche_dorn.gdshader"))
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("pale", pale)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	var end := late + life + 0.7
	_run(mi, m, "age", end, end)


## Verkohlte Flocken, die den Sturm umkreisen oder an der Kuppel treiben. Shader-Wert „form“ blendet sie.
static func flakes(parent: Node, n: int, size: Vector3, dome: bool) -> ShaderMaterial:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q
	mm.instance_count = Config.eco(n, n / 2)
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	mm.custom_aabb = AABB(Vector3(-size.x, 0, -size.z) * 1.3, Vector3(size.x * 2.6, size.y * 1.3, size.z * 2.6))
	var m := material(preload("res://shaders/asche_flocken.gdshader"), 2)
	m.set_shader_parameter("dome", dome)
	m.set_shader_parameter("size", size)
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return m


## Trichter in Einheitsgröße; die Form macht der Shader (asche_sturm).
static func funnel() -> ArrayMesh:
	if _funnel == null:
		_funnel = _grid(36, 14, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU)))
	return _funnel


static func _arc_mesh(arc: float, r0: float, r1: float) -> ArrayMesh:
	return _grid(48, 1, func(u: float, v: float) -> Vector3:
		var a := (u - 0.5) * arc
		return Vector3(sin(a), 0, cos(a)) * lerpf(r0, r1, v))


static func _grid(nu: int, nv: int, at: Callable) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in nv + 1:
		for i in nu + 1:
			st.set_uv(Vector2(float(i) / nu, float(j) / nv))
			st.set_normal(Vector3.UP)
			st.add_vertex(at.call(float(i) / nu, float(j) / nv))
	for j in nv:
		for i in nu:
			var a := j * (nu + 1) + i
			for k in [a, a + 1, a + nu + 1, a + 1, a + nu + 2, a + nu + 1]:
				st.add_index(k)
	return st.commit()


## Kantiger Dorn: fünf Seiten, leicht schief, Fuß bei 0, Spitze bei 1. UV.x läuft über jede Seite (Kantenglut).
static func _spike_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rad := [1.0, 0.72, 0.95, 0.8, 0.66]
	var foot := []
	for i in 5:
		foot.append(Vector3(cos(TAU * i / 5.0), 0, sin(TAU * i / 5.0)) * rad[i])
	var top := Vector3(0.15, 1, 0.1)
	for i in 5:
		var a: Vector3 = foot[i]
		var b: Vector3 = foot[(i + 1) % 5]
		st.set_normal((top - a).cross(b - a).normalized())
		for p in [[a, 0.0], [b, 1.0], [top, 0.5]]:
			st.set_uv(Vector2(p[1], 0))
			st.add_vertex(p[0])
	return st.commit()
