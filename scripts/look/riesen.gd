## Ashen V2: der Rand der Karte wie in Max' Vorbild. Hinter der Lagergrenze bricht der Boden in eine Schlucht ab, daraus und am Fuß der
## Klippe wachsen Riesenstämme mit der gemalten Rinde (shaders/riese.gdshader); auch im Wald steht hier und da einer (_wood).
class_name Riesen

const DEEP := 15.0                 # m tief stehen Klippe und Stämme in der Schlucht
static var mat: ShaderMaterial
static var _mesh: ArrayMesh
static var _wood_mm: MultiMesh
static var _body: StaticBody3D
static var _spots := {}            # Baum -> steht neben ihm ein Riese? [Ort, Halbmesser] oder []
static var near: Array = []        # Riesen im Wald rund um den Helden (forest.hides)


static func edge(world: Node3D) -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/riese.gdshader")
	mat.set_shader_parameter("rinde_tex", load("res://assets/look/tusche/rinde.webp"))
	mat.set_shader_parameter("cam_right", Tusche.right)
	_mesh = _trunk()
	_wood_mm = null
	_spots = {}
	near = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2512
	var hx: float = world.CAMP_HALF_X
	var hz: float = world.CAMP_MAX_Z
	_rim(world, rng, hx, hz)
	var at: Array = []             # [Fuß, Halbmesser, Bruchhöhe]
	for side in [-1.0, 1.0]:
		var x := 17.0
		while x < hx + 40.0:       # am Fuß der Klippe
			if absf(side * x - world.STREAM_X) > 4.0:
				at.append([Vector3(side * x, 0, world.WALL_Z + world.WALL_THICK * 0.5 - 0.5 + rng.randf_range(-0.3, 0.2)), rng.randf_range(1.0, 1.7), 0.0])
			x += rng.randf_range(8.0, 15.0)
		var z := -4.0
		while z < hz + 6.0:        # seitlich in der Schlucht
			for row in 2:
				at.append([Vector3(side * (hx + 7.0 + row * 9.0 + rng.randf_range(0.0, 5.0)), -DEEP, z + rng.randf_range(-3.0, 3.0)), rng.randf_range(1.3, 2.7), 0.0])
			z += rng.randf_range(8.0, 13.0)
	var s := -hx
	while s < hx:                  # vorn nur Stümpfe: Zwischen Kamera und Held darf nichts Hohes stehen
		at.append([Vector3(s, -DEEP, hz + rng.randf_range(7.0, 16.0)), rng.randf_range(1.2, 2.2), rng.randf_range(-6.0, -0.5)])
		s += rng.randf_range(7.0, 13.0)
	var mm := _multimesh(world, at.size())
	for i in at.size():
		_put(mm, i, at[i][0], at[i][1], rng.randi(), at[i][2])
		if at[i][0].y == 0.0:
			_solid(world, at[i][0], at[i][1])


## Felskante: Säulen, die nach außen in die Tiefe fallen. In Stücken, damit nur Sichtbares gezeichnet wird.
static func _rim(world: Node3D, rng: RandomNumberGenerator, hx: float, hz: float) -> void:
	var m := Basalt.material()
	var strips := []
	var x := -hx - 9.0
	while x < hx + 9.0:
		strips.append(Rect2(x, hz - 2.2, 25.0, 11.2))
		x += 25.0
	for side in [-1.0, 1.0]:
		var z: float = world.WALL_Z
		while z < hz - 2.2:
			strips.append(Rect2(hx - 2.2 if side > 0 else -hx - 9.0, z, 11.2, minf(22.0, hz - 2.2 - z)))
			z += 22.0
	for r: Rect2 in strips:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var pts := Basalt.scatter(r, func(_p): return 1.7, rng)
		var hs := PackedFloat32Array()
		for p in pts:
			var d := maxf(absf(p.x) - hx, p.y - hz)      # so weit außerhalb
			var h := rng.randf_range(0.15, 1.0) if d < 1.2 else rng.randf_range(-0.5, 0.5) - pow(d - 1.2, 1.35) * 0.9
			if d < -0.3 and rng.randf() < 0.65 or d < -1.3:
				h = -DEEP - 1.0                              # zackiger Anfang
			elif p.y > hz - 3.0 and absf(p.x - world.STREAM_X) < 2.0:
				h = minf(h, -1.3)                            # hier fällt der Bach hinab
			hs.append(DEEP + minf(h, 1.0))
		var all := Basalt.cells(pts, r)
		for i in pts.size():
			if hs[i] > 0.0:
				var covered := []
				for j in all[i][1]:
					covered.append(j >= 0 and hs[j] >= hs[i] + 1.5)
				Basalt.column(st, all[i][0], hs[i], rng, covered)
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = m
		mi.position.y = -DEEP
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		world.add_child(mi)


## Riesen im Wald: neben jedem 23. Baum, nie an Pfaden oder Wegmarken. Fest je Baum, gezeichnet nur rund um den Helden.
static func wood(forest: Node3D, trees: Array, pos: PackedVector3Array) -> void:
	if _wood_mm == null:
		_wood_mm = _multimesh(forest, 0)
		_body = StaticBody3D.new()
		forest.add_child(_body)
	var now := []
	for i in trees:
		if i % 23 == 3 and pos[i].z < -26.0:
			if not _spots.has(i):
				_spots[i] = _spot(i, pos[i])
			if not _spots[i].is_empty():
				now.append(_spots[i])
	if now == near:
		return
	near = now
	for c in _body.get_children():
		c.queue_free()
	if _wood_mm.instance_count < near.size():
		_wood_mm.instance_count = near.size() + 8
	_wood_mm.visible_instance_count = near.size()
	for i in near.size():
		_put(_wood_mm, i, near[i][0], near[i][1], near[i][2], 0.0)
		_body.add_child(_shape(near[i][0], near[i][1]))


static func _spot(i: int, tree: Vector3) -> Array:
	var h := hash(i)
	var p := tree + Vector3(1.3 if h % 2 else -1.3, 0, -1.4)
	var q := Vector2(p.x, p.z)
	for t in Outland.trails():
		for k in t.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, t[k], t[k + 1]).distance_to(q) < 5.0:
				return []
	for m in Wegmarken.MARKS:
		if q.distance_to(Vector2(m[2].x, m[2].z)) < 14.0:
			return []
	if q.distance_to(Vector2(Gruft.MOUTH.x, Gruft.MOUTH.z)) < 14.0:
		return []
	return [p, 0.75 + (h / 7 % 100) / 200.0, h]


## Steht ein Riese oder das Tor im Bild vor dieser Stelle?
static func hides(p: Vector3) -> bool:
	if absf(p.x) < 4.0 and p.z < Outland.World.WALL_Z and p.z > Outland.World.WALL_Z - 10.0:
		return true
	return near.any(func(g): return (g[0] - p).dot(Tusche.front) > 0.2 and absf((g[0] - p).dot(Tusche.right)) < g[1] + 0.8)


static func _shape(at: Vector3, r: float) -> CollisionShape3D:
	var c := CylinderShape3D.new()
	c.radius = r * 1.15
	c.height = 3.0
	var s := CollisionShape3D.new()
	s.shape = c
	s.position = at + Vector3(0, 1.5, 0)
	return s


static func _solid(parent: Node3D, at: Vector3, r: float) -> void:
	var b := StaticBody3D.new()
	b.add_child(_shape(at, r))
	b.add_to_group("no_detour")
	parent.add_child(b)


static func _multimesh(parent: Node3D, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = _mesh
	mm.instance_count = n
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 1000.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mm


static func _put(mm: MultiMesh, i: int, at: Vector3, r: float, h: int, broken: float) -> void:
	mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, (h % 628) / 100.0).scaled(Vector3(r, r, r)), at))
	mm.set_instance_custom_data(i, Color(h / 628 % 4, broken, 0, 0))


## Ein Stamm mit Halbmesser 1 am Fuß, 62 hoch: ragt immer oben aus dem Bild: Wurzelanlauf, leichte Unruhe, Baumpilze, einzelne kahle Äste.
static func _trunk() -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 8
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const N := 14
	var hs := [-0.4, 0.0, 0.3, 0.7, 1.3, 2.2, 4.0, 6.0, 8.0, 10.0, 13.0, 17.0, 22.0, 32.0, 62.0]
	var ring := func(h: float) -> Array:
		var flare := 1.1 * exp(-maxf(h, 0.0) / 0.55)
		var base := lerpf(1.0, 0.6, clampf(h / 62.0, 0.0, 1.0)) * (1.0 + 0.03 * sin(h * 2.1))
		var out := []
		for k in N + 1:
			var a := TAU * k / N
			var r := base * (1.0 + 0.03 * sin(a * 3.0 + h) + flare * maxf(0.25, 0.5 + 0.5 * sin(a * 5.0 + 0.7)))
			out.append(Vector3(cos(a) * r, h, sin(a) * r))
		return [out, base * (1.0 + flare * 0.85)]
	for j in hs.size() - 1:
		var lo: Array = ring.call(hs[j])
		var hi: Array = ring.call(hs[j + 1])
		for k in N:
			for v in [[lo, k], [hi, k + 1], [hi, k], [lo, k], [lo, k + 1], [hi, k + 1]]:
				var p: Vector3 = v[0][0][v[1]]
				st.set_normal(Vector3(p.x, 0.12, p.z).normalized())
				st.set_uv(Vector2(v[0][1], 0))
				st.add_vertex(p)
	for _i in 15:                  # Pilze in kleinen Treppen
		var a := rng.randf() * TAU
		var h := rng.randf_range(0.9, 9.0)
		for k in rng.randi_range(1, 3):
			var s := rng.randf_range(0.16, 0.32)
			_shelf(st, Vector3(cos(a), 0, sin(a)) * 0.95 + Vector3(0, h, 0), a, s, rng.randf_range(0.8, 1.15))
			h += s * rng.randf_range(0.6, 1.1)
			a += rng.randf_range(-0.35, 0.35)
	for _i in 11:                  # Äste
		var a := rng.randf() * TAU
		var o := Vector3(cos(a), 0, sin(a)) * 0.85 + Vector3(0, rng.randf_range(6.0, 40.0), 0)
		_branch(st, rng, o, Vector3(cos(a), rng.randf_range(-0.1, 0.4), sin(a)), rng.randf_range(1.6, 3.0), 0.14, 2)
	return st.commit()


static func _shelf(st: SurfaceTool, at: Vector3, a: float, s: float, tone: float) -> void:
	var out := Vector3(cos(a), 0, sin(a))
	var side := Vector3(-out.z, 0, out.x)
	for k in 6:
		var p := [k, k + 1].map(func(q): return at + (side * cos(PI * q / 6.0) * 1.2 + out * sin(PI * q / 6.0)) * s)
		for v in [[at + Vector3(0, s * 0.32, 0), 1.15], [p[1], 1.0], [p[0], 1.0], [at - Vector3(0, s * 0.35, 0), 0.6], [p[0], 0.7], [p[1], 0.7]]:
			st.set_normal((out + Vector3.UP * (1.0 if v[1] > 0.8 else -1.0)).normalized())
			st.set_uv(Vector2(0, v[1] * tone))
			st.add_vertex(v[0])


static func _branch(st: SurfaceTool, rng: RandomNumberGenerator, o: Vector3, d: Vector3, l: float, r: float, deep: int) -> void:
	d = d.normalized()
	var u := d.cross(Vector3.UP).normalized()
	var w := u.cross(d)
	var tip := o + d * l * 0.55
	var ring := func(c: Vector3, rr: float) -> Array:
		return range(4).map(func(k): return c + (u * cos(TAU * k / 4.0) + w * sin(TAU * k / 4.0)) * rr)
	var a: Array = ring.call(o, r)
	var b: Array = ring.call(tip, r * 0.6)
	for k in 4:
		var n := (k + 1) % 4
		for v in [a[k], b[k], b[n], a[k], b[n], a[n]]:
			st.set_normal((v - o).slide(d).normalized())
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)
	for _i in 2 if deep > 0 else 0:
		_branch(st, rng, tip, d + Vector3(rng.randf_range(-0.7, 0.7), rng.randf_range(-0.25, 0.6), rng.randf_range(-0.7, 0.7)), l * 0.7, r * 0.6, deep - 1)
