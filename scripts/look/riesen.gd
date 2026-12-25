## Ashen V2: die Landschaft aus Max' Vorbild. Gemalte Stücke (Ruine, Altarhügel, Mooshang, Riesenstämme, Felsen, Büsche) stehen als
## flache Bilder in der Welt, der Kamera zugewandt; das geht, weil sie nie dreht. Bilder und Maße: tools/look/bild/kulisse.py.
## Innen ersetzen sie Klippe und Kartenrand, draußen steht neben manchem Baum ein Riese (wood), am Boden wachsen Büsche (put).
class_name Riesen

const TEILE := preload("res://scripts/look/kulisse_daten.gd").TEILE
const TALL := 1.0 / 0.8746         # 1 / cos(Neigung): Die Kamera staucht Aufrechtes, das Bild soll seine Form behalten
const WALL := -10.4                # hier steht der Fuß der gemalten Mauer
static var mat: ShaderMaterial
static var _body: StaticBody3D
static var _spots := {}            # Baum -> steht neben ihm ein Riese? [Teil, Ort, Maß, gespiegelt, Halbmesser] oder []
static var near: Array = []        # Riesen im Wald rund um den Helden (forest.hides)


static func edge(world: Node3D) -> void:
	mat = ShaderMaterial.new()
	mat.shader = preload("res://shaders/kulisse.gdshader")
	mat.set_shader_parameter("bild", load("res://assets/look/tusche/kulisse.webp"))
	_body = null
	_spots = {}
	near = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 2512
	var at: Array = []             # [Teil, Fuß, Maß, gespiegelt, verschwindet wenn der Held draußen ist, Dunst]
	# Am Tor: links die Ruine mit der glühenden Tür, rechts der große Baum und der Altarhügel, dahinter Stämme im Dunst
	at.append_array([["ruine", Vector3(-10.6, 0, WALL + 0.9), 1.0, false, true, 0.0], ["bank", Vector3(-14.5, -5.0, WALL - 0.8), 0.9, false, true, 0.1],
			["riese_g", Vector3(9.4, 0, WALL - 0.5), 1.0, false, true, 0.12], ["altar", Vector3(17.5, 0, WALL + 1.2), 1.0, false, true, 0.0],
			["bank", Vector3(13.0, -6.0, WALL - 1.0), 0.9, true, true, 0.1], ["fels_r", Vector3(5.4, 0, WALL + 1.1), 0.75, false, false, 0.0],
			["busch_u", Vector3(-4.6, 0, WALL + 1.4), 0.6, true, false, 0.0], ["pfahl_l", Vector3(-4.0, 0, WALL + 0.4), 0.9, false, true, 0.0]])
	for side in [-1.0, 1.0]:
		var x := 18.0 if side < 0 else 25.0
		var k := 0
		while x < world.CAMP_HALF_X + 45.0:       # Mauer: Mooshänge schließen die Reihe, jeder dritte zeigt seine Mauerbögen
			at.append(["bank", Vector3(side * x, 0.0 if k % 3 == 1 else -rng.randf_range(5.0, 7.0), WALL - rng.randf_range(0.3, 1.2)), rng.randf_range(0.85, 1.1), k % 2 == 0, true, 0.05])
			at.append([["riese_a", "riese_b", "riese_g", "riese_a", "riese_c"][k % 5], Vector3(side * (x + rng.randf_range(3.0, 8.0)), 0, WALL - 2.6), rng.randf_range(0.85, 1.1), rng.randf() < 0.5, true, 0.25])
			at.append([["riese_b", "buckel", "riese_a", "ruine", "dorn"][(k + (2 if side > 0 else 0)) % 5], Vector3(side * (x + rng.randf_range(6.0, 9.0)), 0, WALL + 0.3), rng.randf_range(0.8, 1.0), rng.randf() < 0.5, true, 0.0])
			x += rng.randf_range(11.0, 14.0)
			k += 1
		x = 9.0
		while x < world.CAMP_HALF_X + 45.0:       # Ferne: zwei Reihen Stämme, nach hinten heller
			for row in 2:
				at.append([["riese_a", "riese_b", "riese_g"][rng.randi() % 3], Vector3(side * (x + rng.randf_range(0.0, 5.0)), 0, WALL - 6.0 - 6.0 * row), rng.randf_range(0.8, 1.15), rng.randf() < 0.5, true, 0.55 + 0.25 * row])
			x += rng.randf_range(5.0, 8.0)
		x = 5.5
		while x < world.CAMP_HALF_X + 40.0:       # Saum: Felsen und Büsche, bleiben auch von draußen gesehen stehen
			if absf(side * x - world.STREAM_X) > 3.0:
				at.append([_low(rng), Vector3(side * x, 0, WALL + rng.randf_range(0.2, 1.4)), rng.randf_range(0.7, 1.05), rng.randf() < 0.5, false, 0.0])
			x += rng.randf_range(1.8, 4.2)
		var z := -6.0
		while z < world.CAMP_MAX_Z + 14.0:        # Seiten: nach außen immer höher und dichter
			var hx: float = side * world.CAMP_HALF_X
			at.append([_low(rng), Vector3(hx + side * rng.randf_range(1.0, 2.5), 0, z), rng.randf_range(0.8, 1.2), rng.randf() < 0.5, false, 0.0])
			at.append([["buckel", "riese_c", "links", "riese_b", "dorn", "bank"][rng.randi() % 6], Vector3(hx + side * rng.randf_range(8.0, 12.0), 0, z + 1.0), rng.randf_range(0.8, 1.1), side > 0, false, 0.1])
			at.append([["riese_a", "riese_g", "riese_b"][rng.randi() % 3], Vector3(hx + side * rng.randf_range(13.0, 24.0), 0, z + 2.0), rng.randf_range(0.8, 1.2), rng.randf() < 0.5, false, 0.4])
			z += rng.randf_range(4.0, 6.5)
	var s: float = -world.CAMP_HALF_X - 6.0
	while s < world.CAMP_HALF_X + 6.0:            # Süden: nur Niedriges, davor darf nichts den Helden verdecken
		at.append([_low(rng), Vector3(s, 0, world.CAMP_MAX_Z + rng.randf_range(1.0, 2.0)), rng.randf_range(0.8, 1.1), rng.randf() < 0.5, false, 0.0])
		at.append([["grabstein", "busch_v"][rng.randi() % 2], Vector3(s, 0, world.CAMP_MAX_Z + rng.randf_range(4.5, 8.0)), 1.1, rng.randf() < 0.5, false, 0.0])
		at.append([["bank", "buckel"][rng.randi() % 2], Vector3(s, -8.0, world.CAMP_MAX_Z + rng.randf_range(12.0, 16.0)), 1.1, rng.randf() < 0.5, false, 0.0])
		s += rng.randf_range(4.0, 7.0)
	var mm := multimesh(world)
	mm.instance_count = at.size()
	for i in at.size():
		put(mm, i, at[i][0], at[i][1], at[i][2], at[i][3], at[i][4], at[i][5])


static func _low(rng: RandomNumberGenerator) -> String:
	return ["busch_l", "fels_r", "busch_t", "fels_l", "busch_r", "fels_m", "busch_n", "busch_m", "block", "grab", "busch_u"][rng.randi() % 11]


## Reihe aus Felsen und Büschen (Torschlucht, wegmarken.gd).
static func row(parent: Node3D, at: Array[Vector3]) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var mm := multimesh(parent)
	mm.instance_count = at.size()
	for i in at.size():
		put(mm, i, _low(rng), at[i], rng.randf_range(0.55, 0.85), rng.randf() < 0.5)


static func multimesh(parent: Node3D, title := "Kulisse") -> MultiMesh:
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.use_colors = true
	mm.mesh = q
	var mi := MultiMeshInstance3D.new()
	mi.name = title
	mi.multimesh = mm
	mi.material_override = mat
	mi.extra_cull_margin = 1000.0
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mm


static func put(mm: MultiMesh, i: int, part: String, at: Vector3, s := 1.0, mirrored := false, wall := false, mist := 0.0) -> void:
	var t: Array = TEILE[part]
	mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(t[1].x * s, t[1].y * s * TALL, 1.0)), at - Vector3(0, t[1].z * s * TALL, 0)))
	mm.set_instance_custom_data(i, Color(t[0].x, t[0].y, t[0].z, t[0].w))
	mm.set_instance_color(i, Color(1.0 if mirrored else 0.0, 1.0 if wall else 0.0, mist, 1.0 if t[1].z * s - at.y > 0.3 else 0.0))


## Riesen im Wald: neben jedem 23. Baum, nie an Pfaden oder Wegmarken. Fest je Baum, gezeichnet nur rund um den Helden.
static var _wood_mm: MultiMesh


static func wood(forest: Node3D, trees: Array, pos: PackedVector3Array) -> void:
	if _body == null:
		_wood_mm = multimesh(forest)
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
		put(_wood_mm, i, near[i][0], near[i][1], near[i][2], near[i][3])
		_body.add_child(_shape(near[i][1], near[i][4]))


static func _spot(i: int, tree: Vector3) -> Array:
	var h := hash(i)
	var p := tree + Vector3(1.8 if h % 2 else -1.8, 0, -1.6)
	var q := Vector2(p.x, p.z)
	for t in Outland.trails():
		for k in t.size() - 1:
			if Geometry2D.get_closest_point_to_segment(q, t[k], t[k + 1]).distance_to(q) < 6.0:
				return []
	for m in Wegmarken.MARKS:
		if q.distance_to(Vector2(m[2].x, m[2].z)) < 15.0:
			return []
	if q.distance_to(Vector2(Gruft.MOUTH.x, Gruft.MOUTH.z)) < 15.0:
		return []
	return [["riese_a", "riese_b", "riese_c"][h / 3 % 3], p, 0.7 + (h / 7 % 100) / 400.0, h / 11 % 2 == 0, 0.95]


## Steht ein Riese oder das Tor im Bild vor dieser Stelle?
static func hides(p: Vector3) -> bool:
	if absf(p.x) < 4.0 and p.z < Outland.World.WALL_Z and p.z > Outland.World.WALL_Z - 10.0:
		return true
	return near.any(func(g): return g[1].z - p.z > 0.2 and absf(g[1].x - p.x) < g[4] + 0.9)


static func _shape(at: Vector3, r: float) -> CollisionShape3D:
	var c := CylinderShape3D.new()
	c.radius = r
	c.height = 3.0
	var s := CollisionShape3D.new()
	s.shape = c
	s.position = at + Vector3(0, 1.5, 0)
	return s


## Gemalte Büsche und Steine am Fuß der Bäume und auf freien Flächen (nur Bild). Was wo steht, hängt fest an der Nummer.
const BUSH := ["busch_t", "busch_n", "busch_m", "fels_m", "busch_q", "busch_u", "stumpf", "busch_r", "strauch", "fels_l"]
static var _bushes: MultiMesh


static func undergrowth(forest: Node3D, trees: Array, pos: Array) -> void:
	if _bushes == null or not is_instance_valid(forest.get_node_or_null("Busch")):
		_bushes = multimesh(forest, "Busch")
	var at := []                   # [Teil, Fuß, Maß, gespiegelt]
	for i in trees:
		var h := hash(i * 7)
		if h % 5 < 2:
			at.append([BUSH[h / 5 % 8], pos[i] + Vector3(((h / 40) % 20) / 10.0 - 1.0, 0, 0.5 + (h / 800 % 10) / 14.0), 0.35 + (h / 8000 % 100) / 300.0, h % 2 == 0])
	var f := forest.get_tree().get_first_node_in_group("fortress")
	var mid: Vector3 = forest._focus
	for x in range(-11, 12) if mid.z > -10.0 else []:       # freie Fläche im Lager, wo nichts gebaut ist
		for z in range(1, 13):
			var h := hash(x * 57 + z * 911)
			var p := Vector3(x * 5.8 + (h % 40) / 10.0 - 2.0, 0, z * 5.8 + (h / 40 % 40) / 10.0 - 2.0)
			if h / 1600 % 5 > 1 or p.distance_to(mid) > forest._r or absf(p.x) > 63.0 or p.z > 73.0 or absf(p.x) < 5.0 or absf(p.x - 41.0) < 4.0 \
					or Vector2(p.x, p.z - 5.0).length() < 15.0 or f and f.construction.on_building(p):
				continue
			for k in 1 + h % 2:
				at.append([BUSH[(h / 3 + k * 3) % BUSH.size()], p + Vector3(k * 1.9, 0, k * 0.7), 0.45 + (h / (7 + k) % 100) / 300.0, (h + k) % 3 == 0])
	if _bushes.instance_count < at.size():
		_bushes.instance_count = at.size() + 32
	_bushes.visible_instance_count = at.size()
	for i in at.size():
		put(_bushes, i, at[i][0], at[i][1], at[i][2], at[i][3])
