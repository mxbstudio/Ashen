## Baut eine Etage der Gruft (24.12.): Räume aus acht Bausteinen, entlang eines gewürfelten Wegs verbunden, Boden aus
## Sechseck-Platten, Wände aus Basaltsäulen. Jede Wandsäule ist nur so hoch, dass sie keinen Boden hinter sich verdeckt.
## Nur Bauen; was darin geschieht, steht in zones/gruft.gd. Alle Orte relativ zu root.
class_name GruftBau
extends RefCounted

const S := 0.78                    # Halbmesser einer Bodenplatte (m)
const CELL := 15.5                 # Abstand der Raummitten
const DEPTH := 3                   # Wand: so viele Säulenreihen
const NOISE := preload("res://shaders/smoke_noise.png")
const KINDS := ["pillars", "coffins", "round", "heap", "gallery", "cross", "rubble", "ring"]

var root: Node3D
var rng := RandomNumberGenerator.new()
var rooms: Array[Vector2] = []     # Mitten; 0 = Ankunft, main - 1 = letzter Raum des Wegs, danach Seitenräume
var main := 0
var floor_mat: ShaderMaterial
var glow_mat: ShaderMaterial       # Glut in den Fugen (für das Portal)
var stairs_at := Vector3.ZERO      # davor steht der Held, um hinabzusteigen

var path_mat: ShaderMaterial       # Boden im Dunkeln lesbar, helle Kante an der Wand
var floor_tiles := {}              # begehbare Platten (Vector2i)
var seen := {}                     # davon schon entdeckt (Karte)

var _shapes: Array = []            # ["r", Mitte, halbe Größe] · ["c", Mitte, Halbmesser] · ["l", von, bis, halbe Breite]
var _hole := Rect2()               # Treppenschacht: weder Boden noch Wand
var _kinds: Array = []
var _solid: StaticBody3D

static var _mats := {}


func _init(parent: Node3D, main_rooms: int, side_rooms: int, stairs: bool) -> void:
	root = parent
	rng.randomize()
	main = main_rooms
	_solid = StaticBody3D.new()
	root.add_child(_solid)
	if main_rooms == 0:
		return   # nur einzelne Stücke (mouth)
	_plan(main_rooms, side_rooms, stairs)
	_build_ground()
	for i in rooms.size():
		_furnish(i)
	if stairs:
		_stairs(Vector3(_hole.get_center().x, 0, _hole.end.y))


# --- Grundriss -------------------------------------------------------------------------------------------------

func _plan(main_rooms: int, side_rooms: int, stairs: bool) -> void:
	var cells: Array[Vector2i] = [Vector2i.ZERO]
	var links := []
	const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while cells.size() < main_rooms:
		var free := DIRS.filter(func(d): return not cells.has(cells[-1] + d))
		if free.is_empty():   # im Kreis gelaufen: noch einmal
			cells = [Vector2i.ZERO]
			links.clear()
			continue
		links.append([cells.size() - 1, cells.size()])
		cells.append(cells[-1] + free[rng.randi() % free.size()])
	var tries := 0
	while cells.size() < main_rooms + side_rooms and tries < 60:
		tries += 1
		var at := rng.randi_range(0, main_rooms - 2)
		var c := cells[at] + DIRS[rng.randi() % 4]
		if not cells.has(c):
			links.append([at, cells.size()])
			cells.append(c)
	var bag := KINDS.duplicate()
	for i in cells.size():
		rooms.append(Vector2(cells[i]) * CELL)
		if bag.is_empty():
			bag = KINDS.duplicate()
		var kind: String = "ring" if i == 0 else "arena" if i == main - 1 and not stairs else bag.pop_at(rng.randi() % bag.size())
		_kinds.append(kind)
		var m := rooms[i]
		match kind:
			"round", "ring":
				_shapes.append(["c", m, 5.6])
			"arena":
				_shapes.append(["c", m, 7.0])
			"gallery":
				_shapes.append(["r", m, Vector2(6.0, 3.6) if rng.randf() < 0.5 else Vector2(3.6, 6.0)])
			"cross":
				_shapes.append(["r", m, Vector2(6.2, 2.9)])
				_shapes.append(["r", m, Vector2(2.9, 6.2)])
			_:
				_shapes.append(["r", m, Vector2(rng.randf_range(4.9, 5.9), rng.randf_range(4.9, 5.9))])
	for l in links:
		_shapes.append(["l", rooms[l[0]], rooms[l[1]], rng.randf_range(1.5, 2.1)])
	if stairs:   # Schacht an der Rückwand des letzten Raums, nach hinten hinab
		var e := rooms[main - 1]
		var x := e.x + (0.0 if not cells.has(cells[main - 1] + Vector2i(0, -1)) else 4.0)
		_shapes.append(["r", Vector2(x, e.y - 5.0), Vector2(1.9, 2.0)])
		_hole = Rect2(x - 1.6, e.y - 10.2, 3.2, 4.0)
		stairs_at = Vector3(x, 0, e.y - 4.6)


func inside(p: Vector2) -> bool:
	for s in _shapes:
		match s[0]:
			"c":
				var d: Vector2 = p - s[1]
				if d.length() < s[2] + 0.5 * sin(d.angle() * 5.0 + s[1].x):
					return true
			"r":
				if absf(p.x - s[1].x) < s[2].x and absf(p.y - s[1].y) < s[2].y:
					return true
			"l":
				if Geometry2D.get_closest_point_to_segment(p, s[1], s[2]).distance_to(p) < s[3]:
					return true
	return false


static func _ctr(t: Vector2i) -> Vector2:
	return Vector2(S * sqrt(3.0) * (t.x + 0.5 * (t.y & 1)), S * 1.5 * t.y)


static func _around(t: Vector2i) -> Array:
	var o := t.y & 1
	return [t + Vector2i(1, 0), t + Vector2i(-1, 0), t + Vector2i(o, -1), t + Vector2i(o - 1, -1), t + Vector2i(o, 1), t + Vector2i(o - 1, 1)]


# --- Boden und Wände -------------------------------------------------------------------------------------------

func _build_ground() -> void:
	var box := Rect2(rooms[0], Vector2.ZERO)
	for r in rooms:
		box = box.expand(r)
	box = box.grow(12.0)
	var tiles := {}
	for y in range(floori(box.position.y / (S * 1.5)), ceili(box.end.y / (S * 1.5)) + 1):
		for x in range(floori(box.position.x / (S * sqrt(3.0))) - 1, ceili(box.end.x / (S * sqrt(3.0))) + 1):
			var t := Vector2i(x, y)
			var c := _ctr(t)
			if inside(c) and not _hole.has_point(c):
				tiles[t] = 0
	floor_tiles = tiles.duplicate()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for t in tiles:
		_tile(st, t)
	var ground := MeshInstance3D.new()
	ground.mesh = st.commit()
	ground.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	floor_mat = ShaderMaterial.new()
	floor_mat.shader = preload("res://shaders/gruft_boden.gdshader")
	floor_mat.set_shader_parameter("top_tex", preload("res://assets/look/basalt_kopf.png"))
	floor_mat.set_shader_parameter("nrm_tex", preload("res://assets/look/boden_steine_nrm.jpg"))
	floor_mat.set_shader_parameter("noise_tex", NOISE)
	floor_mat.set_shader_parameter("gain", 2.7)
	floor_mat.set_shader_parameter("tint", Color(1.06, 1.0, 0.92))   # Knochenstaub: der Weg ist hell, die Wand schwarz
	glow_mat = ShaderMaterial.new()
	glow_mat.shader = preload("res://shaders/gruft_glut.gdshader")
	glow_mat.set_shader_parameter("noise_tex", NOISE)
	glow_mat.render_priority = 4
	path_mat = ShaderMaterial.new()
	path_mat.shader = preload("res://shaders/gruft_pfad.gdshader")
	path_mat.set_shader_parameter("noise_tex", NOISE)
	path_mat.render_priority = 3
	floor_mat.next_pass = path_mat
	ground.material_override = floor_mat
	root.add_child(ground)
	# Wand: Ring um Ring nach außen
	var back := SurfaceTool.new()
	back.begin(Mesh.PRIMITIVE_TRIANGLES)
	var post := CylinderShape3D.new()
	post.radius = S * 1.05
	post.height = 5.0
	var edge: Array = tiles.keys()
	for ring in range(1, DEPTH + 1):
		var next := []
		for t in edge:
			for n in _around(t):
				if tiles.has(n):
					continue
				tiles[n] = ring
				next.append(n)
				var c := _ctr(n)
				if ring == 1:
					_block(post, c)
				if not _hole.grow(0.2).has_point(c):
					_wall(back, c, ring)
		edge = next
	var wall := MeshInstance3D.new()
	wall.mesh = back.commit()
	wall.material_override = stone_mat("wall")
	wall.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	root.add_child(wall)


## Ecke k einer Platte; die Seite von Ecke k zu k + 1 grenzt an _around(t)[SIDE[k]].
static func corner(k: int) -> Vector2:
	return Vector2.from_angle(TAU * k / 6.0 + PI / 6.0) * S


const SIDE := [4, 5, 1, 3, 2, 0]


## Begehbare Platte unter p (sonst die nächste daneben).
func tile_at(p: Vector2) -> Vector2i:
	var best := Vector2i.ZERO
	var near := INF
	var row := roundi(p.y / (S * 1.5))
	for y in [row - 1, row, row + 1]:
		var t := Vector2i(roundi(p.x / (S * sqrt(3.0)) - 0.5 * (y & 1)), y)
		var d := _ctr(t).distance_to(p)
		if d < near and floor_tiles.has(t):
			near = d
			best = t
	return best


## Was der Held von at aus erlaufen könnte (so viele Platten weit), kommt auf die Karte. Wände halten auf.
func explore(at: Vector2, steps: int) -> void:
	var edge := [tile_at(at)]
	var reached := {edge[0]: true}
	for i in steps:
		var next := []
		for t in edge:
			for n in _around(t):
				if floor_tiles.has(n) and not reached.has(n):
					reached[n] = true
					next.append(n)
		edge = next
	seen.merge(reached)


func _tile(st: SurfaceTool, t: Vector2i) -> void:
	var c := _ctr(t)
	var around := _around(t)
	var y := rng.randf_range(-0.05, 0.03) - (0.1 if rng.randf() < 0.05 else 0.0)
	var col := Color(rng.randf_range(0.7, 1.12), rng.randf(), rng.randf())
	var tilt := Vector2(rng.randf_range(-0.025, 0.025), rng.randf_range(-0.025, 0.025))
	st.set_tangent(Plane(1, 0, 0, 1))
	for k in 6:
		var a := corner(k) * 0.985
		var b := corner(k + 1) * 0.985
		var wall := 0.0 if floor_tiles.has(around[SIDE[k]]) else 1.0
		var va := Vector3(c.x + a.x, y + a.dot(tilt), c.y + a.y)
		var vb := Vector3(c.x + b.x, y + b.dot(tilt), c.y + b.y)
		st.set_color(col)
		st.set_normal(Vector3.UP)
		for v in [[Vector3(c.x, y, c.y), S * 0.85, 0.0], [va, 0.0, wall], [vb, 0.0, wall]]:
			st.set_uv(Vector2(v[1], v[2]))
			st.add_vertex(v[0])
		st.set_color(Color(col.r * 0.5, col.g, col.b))
		st.set_normal(Vector3(b.y - a.y, 0, a.x - b.x).normalized())
		st.set_uv(Vector2(0.2, 0))
		var down := Vector3(0, -0.5, 0)
		for v in [va, va + down, vb, vb, va + down, vb + down]:
			st.add_vertex(v)


## Eine Wandsäule (hinten mit einer dünneren daneben). Höhe: höchstens so, dass sie den nächsten Boden dahinter freilässt.
func _wall(st: SurfaceTool, c: Vector2, ring: int) -> void:
	var h := rng.randf_range(2.6, 4.6) + ring * 0.9
	for i in range(1, 13):
		var p := c - Vector2(Tusche.front.x, Tusche.front.z) * i * 0.75
		if inside(p) or _hole.has_point(p):
			h = minf(h, maxf((i * 0.75 - 1.2) * (0.5 if Tusche.on else 0.707), 0.0) + rng.randf_range(0.05, 0.3))
			break
	_post(st, c + Vector2(rng.randf_range(-0.2, 0.2), rng.randf_range(-0.2, 0.2)), S * 1.08, h)
	if h > 1.5:
		_post(st, c + Vector2.from_angle(rng.randf() * TAU) * 0.55, S * 0.6, h * rng.randf_range(0.45, 1.05))


func _post(st: SurfaceTool, c: Vector2, r: float, h: float) -> void:
	var rim := PackedVector2Array()
	var off := rng.randf() * TAU
	for k in 6:
		rim.append(c + Vector2.from_angle(off + TAU * k / 6.0) * r * rng.randf_range(0.9, 1.12))
	Basalt.column(st, rim, h, rng)


func _block(shape: Shape3D, c: Vector2, yaw := 0.0) -> void:
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position = Vector3(c.x, 1.5, c.y)
	cs.rotation.y = yaw
	_solid.add_child(cs)


# --- Einrichtung -----------------------------------------------------------------------------------------------

## Die Achsen durch die Raummitte bleiben frei, dort laufen die Gänge.
func _furnish(i: int) -> void:
	var m := rooms[i]
	var quarters := [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]
	match _kinds[i]:
		"ring":
			for k in 8:
				var a := TAU * (k + 0.5) / 8.0
				rubble(m + Vector2.from_angle(a) * 4.7, 0.35, 3)
			bowl(Vector3(m.x - 2.6, 0, m.y - 2.6), true)
		"arena":
			for q in quarters:
				pillar(m + q * 4.6, rng.randf_range(2.0, 4.8) if q.x + q.y < 1 else 0.7)
			skulls(Vector3(m.x - 5.2, 0, m.y + 1.4), 7)
		"pillars":
			for q in quarters:
				pillar(m + q * 3.3, rng.randf_range(3.4, 5.0) if q.x + q.y < 1 else rng.randf_range(0.5, 1.1))
		"coffins":
			for q in quarters:
				coffin(Vector3(m.x + q.x * 3.4, 0, m.y + q.y * 3.1), rng.randf_range(-0.12, 0.12), 0.7 if rng.randf() < 0.4 else 0.0)
		"round":
			pillar(m + Vector2(-3.4, -2.6), 4.6)
			coffin(Vector3(m.x + 3.2, 0, m.y + 2.6), rng.randf() * TAU, 0.6)
			skulls(Vector3(m.x - 2.8, 0, m.y + 3.2), 6)
		"heap":
			for q in quarters:
				skulls(Vector3(m.x + q.x * 3.6, 0, m.y + q.y * 3.4), rng.randi_range(4, 9))
			pillar(m + Vector2(3.6, -3.6), 4.2)
		"gallery":
			for k in [-1.0, 1.0]:
				coffin(Vector3(m.x + 2.4 * k, 0, m.y - 2.3 * k), rng.randf_range(-0.2, 0.2), 0.0 if k < 0 else 0.8)
		"cross":
			skulls(Vector3(m.x - 4.6, 0, m.y + 1.8), 5)
			rubble(m + Vector2(4.4, -1.9), 0.4, 6)
		"rubble":
			for q in quarters:
				rubble(m + q * 3.4, 0.45, 9)
			skulls(Vector3(m.x + 1.8, 0, m.y - 4.0), 4)


func pillar(p: Vector2, h: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 7:
		_post(st, p + (Vector2.ZERO if k == 0 else Vector2.from_angle(TAU * k / 6.0) * 0.62), 0.44, h * (1.0 if k == 0 else rng.randf_range(0.72, 1.0)))
	for k in 7:
		_post(st, p + Vector2.from_angle(TAU * k / 7.0) * 1.15, 0.3, rng.randf_range(0.12, 0.5))
	_add(st.commit(), stone_mat("pillar"), Vector3.ZERO)
	var c := CylinderShape3D.new()
	c.radius = 1.1
	c.height = 4.0
	_block(c, p)
	Lights.register_occluder(_Shade.make(root, p, 0.95))


## Wirft im Licht der Laterne einen Schatten auf den Boden (Lights.occluders_for).
class _Shade extends Node3D:
	var r := 1.0

	static func make(parent: Node3D, p: Vector2, radius: float) -> _Shade:
		var s := _Shade.new()
		s.r = radius
		parent.add_child(s)
		s.position = Vector3(p.x, 0, p.y)
		return s

	func shadow_radius() -> float:
		return r

	func _exit_tree() -> void:
		Lights.unregister_occluder(self)


func rubble(p: Vector2, r: float, n: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in n:
		_post(st, p + Vector2.from_angle(rng.randf() * TAU) * rng.randf_range(0.0, 1.0) * sqrt(n) * 0.35, r * rng.randf_range(0.6, 1.0), rng.randf_range(0.1, 0.9))
	_add(st.commit(), stone_mat("pillar"), Vector3.ZERO)
	var c := CylinderShape3D.new()
	c.radius = sqrt(n) * 0.32 + 0.15
	c.height = 4.0
	_block(c, p)


func _add(mesh: Mesh, mat: Material, at: Vector3, rot := Vector3.ZERO, par: Node3D = null) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(par if par else root).add_child(mi)
	return mi


static func stone_mat(kind: String) -> Material:
	if _mats.has(kind):
		return _mats[kind]
	var m: Material
	if kind in ["wall", "pillar"]:
		m = Basalt.material()
		m.set_shader_parameter("tint", Color(0.95, 0.98, 1.08) if kind == "wall" else Color(1.35, 1.36, 1.42))
		m.set_shader_parameter("side_m", 4.5 if kind == "wall" else 2.6)
	elif kind == "glass":
		m = ShaderMaterial.new()
		m.shader = preload("res://shaders/schwarzglas.gdshader")
	else:
		m = StandardMaterial3D.new()
		m.albedo_color = {"slab": Color(0.62, 0.62, 0.64), "lintel": Color(0.4, 0.42, 0.46), "bone": Color(0.95, 0.88, 0.8), "iron": Color(0.07, 0.065, 0.06),
				"socket": Color(0.01, 0.01, 0.01), "coal": Color(0.03, 0.025, 0.022)}[kind]
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.roughness = 0.5 if kind == "iron" else 0.8
		if kind in ["slab", "bone", "lintel"]:
			m.albedo_texture = preload("res://assets/look/basalt_kopf.png")
			m.normal_enabled = true
			m.normal_texture = preload("res://assets/look/boden_steine_nrm.jpg")
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.45
		elif kind == "coal":
			m.emission_enabled = true
			m.emission = Color(0.9, 0.2, 0.03) * 0.7
	_mats[kind] = m
	return m


## Sarkophag, Kopfende breiter; Deckel mit Grat, shift > 0: halb heruntergeschoben.
func coffin(p: Vector3, yaw: float, shift := 0.0) -> void:
	var g := Node3D.new()
	g.position = p
	g.rotation.y = yaw
	root.add_child(g)
	_add(_loft([[1.16, 0.0], [1.16, 0.12], [1.0, 0.18], [1.0, 0.58], [1.07, 0.64], [1.07, 0.7], [0.84, 0.7], [0.84, 0.25], [0.01, 0.25]]),
			stone_mat("slab"), Vector3.ZERO, Vector3.ZERO, g)
	_add(_loft([[1.1, 0.0], [1.1, 0.1], [0.86, 0.2], [0.8, 0.17], [0.2, 0.3], [0.01, 0.31]]), stone_mat("slab"),
			Vector3(shift * 0.75, 0.7 - shift * 0.12, shift * 0.2), Vector3(0, shift * 0.45, -shift * 0.16), g)
	var b := BoxShape3D.new()
	b.size = Vector3(1.5, 3.0, 2.6)
	_block(b, Vector2(p.x, p.z), yaw)


static func _loft(steps: Array) -> ArrayMesh:
	const RIM: Array[Vector2] = [Vector2(-0.42, -1.15), Vector2(0.42, -1.15), Vector2(0.62, -0.45), Vector2(0.42, 1.15),
			Vector2(-0.42, 1.15), Vector2(-0.62, -0.45)]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s in steps.size() - 1:
		for i in 6:
			var q := []
			for e in [[i, s], [i, s + 1], [(i + 1) % 6, s + 1], [(i + 1) % 6, s]]:
				q.append(Vector3(RIM[e[0]].x * steps[e[1]][0], steps[e[1]][1], RIM[e[0]].y * steps[e[1]][0]))
			for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


func skulls(p: Vector3, n: int) -> void:
	var head := SphereMesh.new()
	head.radius = 0.15
	head.height = 0.27
	head.radial_segments = 14
	head.rings = 8
	var jaw := BoxMesh.new()
	jaw.size = Vector3(0.15, 0.11, 0.12)
	var eye := SphereMesh.new()
	eye.radius = 0.04
	eye.height = 0.08
	eye.radial_segments = 8
	eye.rings = 4
	var parts := {"bone": SurfaceTool.new(), "socket": SurfaceTool.new()}
	for i in n:
		var g := Transform3D(Basis.from_euler(Vector3(rng.randf_range(-0.4, 0.4), deg_to_rad(Tusche.yaw) + rng.randf_range(-1.0, 1.0), rng.randf_range(-0.5, 0.5))),
				p + Vector3(rng.randf_range(-0.7, 0.7), 0.09 + 0.12 * int(i > n * 0.6), rng.randf_range(-0.5, 0.5)))
		parts["bone"].append_from(head, 0, g * Transform3D(Basis.from_scale(Vector3(0.9, 1, 1.15)), Vector3(0, 0.05, -0.03)))
		parts["bone"].append_from(jaw, 0, g * Transform3D(Basis(), Vector3(0, -0.06, 0.09)))
		for e in [-0.055, 0.055]:
			parts["socket"].append_from(eye, 0, g * Transform3D(Basis(), Vector3(e, 0.03, 0.125)))
	for k in parts:
		_add(parts[k].commit(), stone_mat(k), Vector3.ZERO)


## Eiserne Glutschale; lit(true) zündet sie an (Bowl).
func bowl(p: Vector3, lit: bool, refill := false) -> Bowl:
	var b := Bowl.new()
	b.refill = refill
	b.position = p
	root.add_child(b)
	const PROFILE := [[0.5, 0.0], [0.5, 0.1], [0.32, 0.16], [0.13, 0.3], [0.1, 0.75], [0.17, 0.86], [0.46, 0.98], [0.66, 1.2], [0.72, 1.23],
			[0.66, 1.18], [0.4, 1.05], [0.0, 1.0]]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PROFILE.size() - 1:
		for k in 6:
			var q := []
			for e in [[k, i], [k, i + 1], [k + 1, i + 1], [k + 1, i]]:
				var a: float = TAU * e[0] / 6.0
				q.append(Vector3(cos(a) * PROFILE[e[1]][0], PROFILE[e[1]][1], sin(a) * PROFILE[e[1]][0]))
			for v in [q[0], q[1], q[2], q[0], q[2], q[3]]:
				st.add_vertex(v)
	st.generate_normals()
	_add(st.commit(), stone_mat("iron"), Vector3.ZERO, Vector3.ZERO, b)
	var c := CylinderShape3D.new()
	c.radius = 0.6
	c.height = 4.0
	_block(c, Vector2(p.x, p.z))
	if lit:
		b.ignite()
	return b


class Bowl extends Node3D:
	var burning := false
	var refill := false            # Ankerfeuer: hier füllt sich die Laterne

	func ignite() -> void:
		burning = true
		var coal := SphereMesh.new()
		coal.radius = 0.12
		coal.height = 0.17
		coal.radial_segments = 6
		coal.rings = 3
		for k in 9:
			var c := MeshInstance3D.new()
			c.mesh = coal
			c.material_override = GruftBau.stone_mat("coal")
			c.position = Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * 0.13 * sqrt(k) + Vector3(0, 1.15, 0)
			add_child(c)
		for i in 3:
			add_child(LookProp.flame(Vector2(1.15, 1.75) * [1.0, 0.72, 0.55][i],
					Vector3([0.0, 0.18, -0.18][i], 1.08, [0.0, 0.05, 0.1][i]), i * 0.37))
		var l := OmniLight3D.new()
		l.light_color = Color(1.0, 0.5, 0.2)
		l.omni_range = 11.0
		l.omni_attenuation = 0.85
		l.light_energy = 6.0
		l.light_specular = 0.45
		l.position = Vector3(0.6, 2.8, 0.6)
		add_child(l)
		set_meta("light_kind", 0.0)
		Lights.register(self)

	func get_light_radius() -> float:
		return 5.6 if burning else 0.0

	func refills_lantern_at(p: Vector3) -> bool:
		return refill and burning and p.distance_to(global_position) < 3.0

	func _exit_tree() -> void:
		Lights.unregister(self)


## Schwarzglas: mannshohe, dunkle Splitter, die aus dem Boden ragen, mit kaltem Lichtstrahl.
func glass(p: Vector3) -> Node3D:
	var g := Node3D.new()
	g.position = p
	root.add_child(g)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	for k in 10:
		var lean := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * (0.0 if k == 0 else 0.34 + 0.02 * k)
		var tip := lean * 2.2 + Vector3(0, 2.1 if k == 0 else rng.randf_range(0.6, 1.5), 0)
		var r := 0.32 if k == 0 else 0.2
		for i in 4:
			var a := lean + Vector3(cos(TAU * i / 4.0), 0, sin(TAU * i / 4.0)) * r
			var b := lean + Vector3(cos(TAU * (i + 1) / 4.0), 0, sin(TAU * (i + 1) / 4.0)) * r
			for v in [[a, Vector2(0, 0)], [tip, Vector2(1, 0)], [b, Vector2(0, 1)]]:
				st.set_uv(v[1])
				st.add_vertex(v[0])
	st.generate_normals()
	_add(st.commit(), stone_mat("glass"), Vector3.ZERO, Vector3.ZERO, g)
	g.add_child(Wegmarken.glow(Vector3(0, 0.5, 0), Color(0.45, 0.5, 1.0), 4.4, 0.4))
	beam(g, Vector3.ZERO, Color(0.5, 0.56, 1.0), 0.45)
	_shine(g, 3.4, Color(0.5, 0.55, 1.0), 0.8)
	return g


## Lichtsäule über einem Ziel, von weitem zu sehen.
static func beam(on: Node3D, at: Vector3, col: Color, strength: float) -> void:
	var b := Wegmarken.glow(at + Vector3(0, 2.6, 0), col, 1.0, strength)
	(b.mesh as QuadMesh).size = Vector2(1.7, 11.0)
	(b.material_override as ShaderMaterial).set_shader_parameter("upright", 1.0)
	on.add_child(b)


## Schwacher Schein über der Dunkelheit (darkness._update_cold): zeigt ein Ziel von weitem, zählt nicht als Licht.
static func _shine(n: Node3D, r: float, col: Color, k: float) -> void:
	n.set_meta("r", r)
	n.set_meta("col", col)
	n.set_meta("k", k)
	n.add_to_group("wegmarke")


## Glühendes, über der Dunkelheit gezeichnet.
static func _ember_mat(k: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(1.0, 0.4, 0.12) * k
	return m


## Treppe hinab in den Schacht (nach hinten, −z).
func _stairs(p: Vector3) -> void:
	for i in 9:
		var b := BoxMesh.new()
		b.size = Vector3(3.1, 0.5, 0.5)
		var m: StandardMaterial3D = stone_mat("slab").duplicate()
		m.albedo_color = Color(0.95, 0.95, 0.98) * pow(0.72, i) * 0.6
		var at := p + Vector3(0, -0.24 - i * 0.22, 0.1 - i * 0.46)
		_add(b, m, at)
		var lip := BoxMesh.new()   # glühende Stufenkante (hinten: von vorn verdeckt sie die Stufe darüber), nach unten heller
		lip.size = Vector3(2.9, 0.03, 0.045)
		_add(lip, _ember_mat(0.3 + 0.06 * i), at + Vector3(0, 0.26, -0.2))
	for x in [-1.0, 1.0]:   # zwei Glutschalen links und rechts der Treppe
		var at := Vector2(p.x + 2.35 * x, p.z + 2.5)
		if inside(at):
			bowl(Vector3(at.x, 0, at.y), true)
	beam(root, p + Vector3(0, 0, -1.2), Color(1.0, 0.6, 0.3), 0.4)
	var l := OmniLight3D.new()   # Glut von unten: so findet man die Treppe
	l.light_color = Color(1.0, 0.5, 0.22)
	l.omni_range = 6.0
	l.light_energy = 0.5
	l.light_specular = 0.0
	l.position = p + Vector3(0.6, 1.4, -2.0)
	root.add_child(l)
	_shine(l, 4.0, Color(1.0, 0.55, 0.28), 0.8)
	var c := BoxShape3D.new()
	c.size = Vector3(4.0, 5.0, 1.0)
	_block(c, Vector2(p.x, p.z - 0.4))


## Eingang draußen: ein Tor aus Basaltsäulen mit schwerem Sturz, dahinter führen Stufen ins Schwarze. Teil der Oberwelt.
static func mouth(parent: Node3D, at: Vector3) -> void:
	var g := Node3D.new()
	g.position = at
	g.rotation.y = deg_to_rad(Tusche.yaw)            # zur Kamera
	parent.add_child(g)
	var b := GruftBau._bare(g)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x in [-1.0, 1.0]:              # Torpfosten, davor und daneben abfallend
		for e in [[1.75, 0.0, 0.5, 3.5], [2.45, -0.3, 0.46, 3.0], [2.25, 0.6, 0.4, 1.7], [3.1, 0.1, 0.44, 2.1], [3.0, 0.9, 0.36, 0.9],
				[3.75, -0.2, 0.4, 1.3], [1.8, 1.0, 0.3, 0.6], [4.3, 0.4, 0.34, 0.6], [3.6, -1.0, 0.45, 2.4], [2.7, -1.2, 0.5, 3.6]]:
			b._post(st, Vector2(x * e[0], e[1]), e[2], e[3] * b.rng.randf_range(0.85, 1.12))
	for k in 9:                        # Rückwand hinter dem Schacht, in der Mitte am höchsten
		b._post(st, Vector2(-2.6 + k * 0.65, -3.4 - 0.5 * (k % 2)), 0.5, 4.9 - 0.45 * absf(k - 4.0) + b.rng.randf_range(-0.4, 0.4))
	for x in [-1.0, 1.0]:
		for k in 4:
			b._post(st, Vector2(x * 1.75, -0.8 - k * 0.7), 0.45, 3.0 + k * 0.4)
	b._add(st.commit(), Basalt.material(), Vector3.ZERO)
	for e in [[3.45, 0.42, 4.7, 0.02], [4.05, 0.3, 3.1, -0.05]]:   # Sturz: liegende Säulen
		var beam := SurfaceTool.new()
		beam.begin(Mesh.PRIMITIVE_TRIANGLES)
		b._post(beam, Vector2.ZERO, e[1], e[2])
		b._add(beam.commit(), stone_mat("lintel"), Vector3(e[2] * 0.5, e[0], 0.1), Vector3(0, 0, PI / 2.0 + e[3]))
	for i in 7:   # der Boden der Oberwelt lässt sich nicht öffnen: Stufen, die flacher, schmaler und schwarz werden
		var s := BoxMesh.new()
		s.size = Vector3(2.9, 0.34 - i * 0.045, 0.5)
		var m: StandardMaterial3D = stone_mat("slab").duplicate()
		m.albedo_color = Color(0.5, 0.49, 0.5) * pow(0.55, i)
		b._add(s, m, Vector3(0, 0.02, 0.75 - i * 0.48))
	for e in [[Vector3(3.6, 0.04, 3.6), Vector3(0, 0.04, -1.7)], [Vector3(3.6, 3.4, 0.05), Vector3(0, 1.7, -2.7)]]:   # Finsternis dahinter
		var dark := BoxMesh.new()
		dark.size = e[0]
		b._add(dark, stone_mat("socket"), e[1])
	b.skulls(Vector3(-2.0, 0, 1.9), 6)
	b.skulls(Vector3(2.4, 0, 2.0), 4)
	var wide := BoxShape3D.new()
	wide.size = Vector3(8.6, 4.0, 4.2)
	b._block(wide, Vector2(0, -1.5))


## Leerer Baumeister ohne Grundriss, für einzelne Stücke.
static func _bare(parent: Node3D) -> GruftBau:
	var b: GruftBau = GruftBau.new(parent, 0, 0, false)
	b.rng.seed = 11
	return b
