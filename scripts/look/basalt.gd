## Basaltsäulen als ein Mesh (Look-Prototyp 36. Chat, große Mauer 37. Chat). Shader: shaders/basalt.gdshader.
## Säulen mit beliebigem Umriss: Sechsecke in der Probe-Szene, unregelmäßige 5- bis 7-Ecke (Voronoi) in der Mauer.
class_name Basalt


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/basalt.gdshader")
	m.set_shader_parameter("side_tex", preload("res://assets/look/basalt_seite.png"))
	m.set_shader_parameter("top_tex", preload("res://assets/look/basalt_kopf.png"))
	return m


## Eine Säule mit Umriss rim (Ecken nach steigendem Winkel in x/z) und Höhe h; der Kopf ist schräg abgebrochen.
## covered[k] = true: Die Seite rim[k] → rim[k+1] verdeckt eine höhere Nachbarsäule – sie wird weggelassen.
static func column(st: SurfaceTool, rim: PackedVector2Array, h: float, rng: RandomNumberGenerator,
		covered: Array = [], cap := false) -> void:
	var c := Vector2.ZERO
	for p in rim:
		c += p
	c /= rim.size()
	var tilt := Vector2(rng.randf_range(-0.5, 0.5), rng.randf_range(-0.5, 0.5))
	var bright := rng.randf_range(0.8, 1.1)
	var u := rng.randf_range(0.0, 20.0)
	var top := Vector3(c.x, h, c.y)
	var top_n := Vector3(-tilt.x, 1, -tilt.y).normalized()
	var n := rim.size()
	for k in n:
		var pa := rim[k]
		var pb := rim[(k + 1) % n]
		var a := Vector3(pa.x, h + (pa - c).dot(tilt), pa.y)
		var b := Vector3(pb.x, h + (pb - c).dot(tilt), pb.y)
		var w := pa.distance_to(pb)
		if k >= covered.size() or not covered[k]:
			var a0 := Vector3(a.x, -0.3, a.z)
			var b0 := Vector3(b.x, -0.3, b.z)
			var nn := Vector3(pb.y - pa.y, 0, pa.x - pb.x).normalized()
			# Seite: zwei Dreiecke (Godot: im Uhrzeigersinn = Vorderseite); UV2.y = −Kopfhöhe für die Tusche oben
			for v in [[a0, 0.0, a.y], [b, w, b.y], [a, 0.0, a.y], [a0, 0.0, a.y], [b0, w, b.y], [b, w, b.y]]:
				st.set_normal(nn)
				st.set_color(Color(0, bright, 0))
				st.set_uv(Vector2(u + v[1], w))
				st.set_uv2(Vector2(v[1], -v[2]))
				st.add_vertex(v[0])
		u += w
		# Kopf: Dreieck zur Mitte; UV2.x = Abstand zur Kante a–b (in der Mitte: Abstand der Mitte zu dieser Kante)
		var inner := absf((pb - pa).normalized().cross(c - pa))
		for v in [[top, inner], [a, 0.0], [b, 0.0]]:
			st.set_normal(top_n)
			st.set_color(Color(0, bright, 0))
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2(v[1], 1))
			st.add_vertex(v[0])
		if cap:   # zweiter Kopf für die abgeschnittene Mauer, die Höhe setzt basalt.gdshader
			for v in [[c, inner], [pa, 0.0], [pb, 0.0]]:
				st.set_normal(Vector3.UP)
				st.set_color(Color(1, bright, 0))
				st.set_uv(Vector2(h, 0))
				st.set_uv2(Vector2(v[1], 1))
				st.add_vertex(Vector3(v[0].x, 0, v[0].y))


## Punkte mit wechselndem Abstand (Poisson-Scheiben nach Bridson): spacing(p) gibt den Mindestabstand an der Stelle p.
static func scatter(rect: Rect2, spacing: Callable, rng: RandomNumberGenerator) -> PackedVector2Array:
	var cell := 1.0
	var grid := {}
	var pts := PackedVector2Array()
	var rad := PackedFloat32Array()
	var active: Array[int] = []
	var first := rect.get_center()
	pts.append(first)
	rad.append(spacing.call(first))
	grid[Vector2i((first / cell).floor())] = [0]
	active.append(0)
	while not active.is_empty():
		var ai := rng.randi() % active.size()
		var i := active[ai]
		var found := false
		for _k in 12:
			var q: Vector2 = pts[i] + Vector2.from_angle(rng.randf() * TAU) * rad[i] * rng.randf_range(1.0, 1.6)
			if not rect.has_point(q):
				continue
			var rq: float = spacing.call(q)
			var g := Vector2i((q / cell).floor())
			var ok := true
			for gx in range(g.x - 2, g.x + 3):
				for gy in range(g.y - 2, g.y + 3):
					for j in grid.get(Vector2i(gx, gy), []):
						if pts[j].distance_to(q) < (rad[j] + rq) * 0.5:
							ok = false
							break
					if not ok:
						break
				if not ok:
					break
			if ok:
				pts.append(q)
				rad.append(rq)
				grid.get_or_add(g, []).append(pts.size() - 1)
				active.append(pts.size() - 1)
				found = true
				break
		if not found:
			active.remove_at(ai)
	return pts


## Voronoi-Zellen um die Punkte, begrenzt auf rect: je Punkt [Umriss, Nachbar je Seite (−1 = Rand)].
## reach: weiter als der größte Abstand zweier Nachbarpunkte.
static func cells(pts: PackedVector2Array, rect: Rect2, reach := 4.0) -> Array:
	var grid := {}
	for i in pts.size():
		grid.get_or_add(Vector2i((pts[i] / reach).floor()), []).append(i)
	var out := []
	for i in pts.size():
		var p := pts[i]
		var poly := [[rect.position, -1], [Vector2(rect.end.x, rect.position.y), -1], [rect.end, -1],
				[Vector2(rect.position.x, rect.end.y), -1]]
		var g := Vector2i((p / reach).floor())
		for gx in range(g.x - 1, g.x + 2):
			for gy in range(g.y - 1, g.y + 2):
				for j in grid.get(Vector2i(gx, gy), []):
					if j != i:
						var nv := pts[j] - p
						poly = _clip(poly, nv, nv.dot((p + pts[j]) * 0.5), j)
		var rim := PackedVector2Array()
		var nb := []
		for v in poly:
			rim.append(v[0])
			nb.append(v[1])
		out.append([rim, nb])
	return out


## Sutherland–Hodgman: behält, wo n·x ≤ d. Jede Ecke trägt die Marke der Seite, die bei ihr beginnt.
static func _clip(poly: Array, n: Vector2, d: float, label: int) -> Array:
	var out := []
	var cnt := poly.size()
	for i in cnt:
		var cur: Array = poly[i]
		var nxt: Array = poly[(i + 1) % cnt]
		var dc: float = n.dot(cur[0]) - d
		var dn: float = n.dot(nxt[0]) - d
		if dc <= 0.0:
			out.append(cur)
			if dn > 0.0:
				out.append([cur[0].lerp(nxt[0], dc / (dc - dn)), label])
		elif dn <= 0.0:
			out.append([cur[0].lerp(nxt[0], dc / (dc - dn)), cur[1]])
	return out
