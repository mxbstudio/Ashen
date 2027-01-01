## Die Räume der Gruft (31.12.): jeder mit eigener Form, eigenem Licht und einem Blickfang. Baut mit den Werkzeugen von
## GruftBau. Gänge laufen immer auf den Achsen durch die Raummitte; der Blickfang steht hinten in der Ecke (−x, −z), das ist
## im Bild oben und nie verstellt.
class_name GruftRaum

const WITH_STAIRS := ["gibbets", "guard"]
const MOON := Color(0.66, 0.74, 0.9)
const EMBER := Color(1.0, 0.42, 0.13)
const BACK := Vector2(-0.7071, -0.7071)      # von der Kamera weg


const SOUND := "res://sounds/gruft_%s.ogg"


static func shape(b: GruftBau, i: int) -> void:
	var m := b.rooms[i]
	var s := b._shapes
	match b.kinds[i]:
		"ring":
			s.append(["c", m, 5.6])
		"arena":
			s.append(["c", m, 7.0])
		"field":       # Saal der Vision (zones/vision.gd)
			s.append(["c", m, 12.0])
		"well":        # Rundgang um einen Schacht
			s.append(["c", m, 7.0])
			b._pits.append([m, 3.3, i, false])
		"span":        # Stege über dem Nichts, in der Mitte eine Insel
			s.append(["p", m, 2.9])
			b._pits.append([m, 7.4, i, true])
		"nave":        # langes, schmales Schiff, quer zum Hauptgang
			var along := b.leads(i, Vector2.RIGHT) or b.leads(i, Vector2.LEFT)
			s.append(["r", m, Vector2(4.3, 7.4) if along else Vector2(7.4, 4.3)])
		"vigil":       # Rund mit Apsis
			s.append(["c", m, 5.7])
			s.append(["c", m + BACK * 5.4, 3.0])
		"gibbets":
			s.append(["d", m, 8.6])
		"ashfall":     # eingestürzt: keine Ecke passt zur anderen
			s.append(["c", m, 4.8])
			s.append(["c", m + Vector2(-3.0, 1.4), 3.6])
			s.append(["c", m + Vector2(2.2, -2.8), 3.7])
		"guard":
			s.append(["c", m, 6.6])
		"choir":       # Halle mit tiefer Nische für die Orgel
			s.append(["c", m, 6.3])
			s.append(["c", m + BACK * 5.0, 4.0])
		"roost":       # Turm
			s.append(["c", m, 6.4])


## Platz für Gegner k von n; ohne k: die freie Stelle, an der ein Fund liegt.
static func spot(b: GruftBau, i: int, k := -1, n := 1) -> Vector2:
	var m := b.rooms[i]
	if b.kinds[i] == "well":   # auf dem Rundgang
		return m - BACK.rotated(0.0 if k < 0 else TAU * k / n) * 5.1
	if k < 0:
		return m
	return m + Vector2.from_angle(TAU * (k + 0.25) / n) * (0.0 if n == 1 else 1.7)


static func furnish(b: GruftBau, i: int) -> void:
	var m := b.rooms[i]
	var rng := b.rng
	match b.kinds[i]:
		"ring":
			for k in 8:
				b.rubble(m + Vector2.from_angle(TAU * (k + 0.5) / 8.0) * 4.7, 0.35, 3)
		"arena":
			for q in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
				b.pillar(m + q * 4.6, rng.randf_range(2.0, 4.8) if q.x + q.y < 1 else 0.7)
			b.skulls(Vector3(m.x - 5.2, 0, m.y + 1.4), 7)
		"field":
			for k in 9:
				b.pillar(m + Vector2.from_angle(TAU * (k + 0.5) / 9.0) * 11.2, rng.randf_range(1.0, 5.2))
			for a in [-PI * 0.75, -PI * 0.25, PI * 0.25, PI * 0.75]:
				var p := m + Vector2.from_angle(a) * 9.6
				b.bowl(Vector3(p.x, 0, p.y), true)
			light(b, Vector3(m.x, 0, m.y), MOON, 7.0, 20.0, 2.2, 13.0)
		"well":
			_well(b, m)
		"span":
			_span(b, m)
		"nave":
			_nave(b, i, m)
		"vigil":
			_vigil(b, m)
		"gibbets":
			_gibbets(b, m)
		"ashfall":
			_ashfall(b, i, m)
		"guard":
			_guard(b, i, m)
		"choir":
			_choir(b, i, m)
		"roost":
			_roost(b, i, m)
	if ResourceLoader.exists(SOUND % b.kinds[i]):
		b.root.add_child(Voice.new(b.kinds[i], m))


# --- The Well: Glut aus der Tiefe ---------------------------------------------------------------------------------

static func _well(b: GruftBau, m: Vector2) -> void:
	b.floor_mats[b.room_at(m)].set_shader_parameter("tint", Color(0.8, 0.74, 0.7))
	for k in 9:   # geborstener Rand
		var a := TAU * (k + b.rng.randf_range(-0.2, 0.2)) / 9.0
		b.rubble(m + Vector2.from_angle(a) * 3.75, 0.3, 3)
	light(b, Vector3(m.x, 0, m.y), EMBER, 2.4, 11.0, 5.0, 6.8)
	motes(b, Vector3(m.x, -3.0, m.y), 2.7, true)


# --- The Span: Stege über dem Nichts ------------------------------------------------------------------------------

static func _span(b: GruftBau, m: Vector2) -> void:
	for a in [-PI * 0.75, -PI * 0.25, PI * 0.75]:   # Ketten, an denen die Insel hängt
		var foot := m + Vector2.from_angle(a) * 2.4
		b.rubble(foot, 0.32, 3)
		chain(b, Vector3(foot.x, 0.6, foot.y), Vector3(m.x, 0, m.y) + Vector3(cos(a) * 5.0, 7.0, sin(a) * 5.0), 0.19)
	moonbeam(b, m, 2.9, 1.3)


## Wand des Schachts (Oberkante 8,6 m über dem Grund) und das Licht darin.
static func shaft(b: GruftBau, pit: Array, wall: Mesh) -> void:
	var deep: bool = pit[3]
	var glow := ShaderMaterial.new()
	glow.shader = preload("res://shaders/gruft_tiefe.gdshader")
	glow.set_shader_parameter("noise_tex", GruftBau.NOISE)
	glow.render_priority = 3
	if deep:
		glow.set_shader_parameter("low", Color(0.1, 0.12, 0.16))
		glow.set_shader_parameter("hot", Color(0.2, 0.235, 0.3))
		glow.set_shader_parameter("from_y", 1.0)   # von oben beschienen, nach unten verschluckt (y zählt vom Grund der Säulen)
		glow.set_shader_parameter("to_y", 8.8)
	else:
		glow.set_shader_parameter("from_y", 8.6)
		glow.set_shader_parameter("to_y", 5.2)
	var stone: ShaderMaterial = GruftBau.stone_mat("wall").duplicate()
	stone.set_shader_parameter("dark_from", -0.4)
	stone.set_shader_parameter("dark_to", -4.5)
	stone.next_pass = glow
	b._add(wall, stone, Vector3(0, -8.75, 0))
	if deep:
		return   # kein Grund
	var bottom: ShaderMaterial = glow.duplicate()
	bottom.set_shader_parameter("crust", 1.0)
	bottom.set_shader_parameter("from_y", 1.0)
	bottom.set_shader_parameter("to_y", 0.0)
	bottom.set_shader_parameter("disc", Vector4(pit[0].x, pit[0].y, pit[1] * 1.9, 0.0))
	var disc := CylinderMesh.new()
	disc.top_radius = pit[1] + 0.6
	disc.bottom_radius = disc.top_radius
	disc.height = 0.02
	b._add(disc, bottom, Vector3(pit[0].x, -3.3, pit[0].y))
	var hide := CylinderMesh.new()   # von außen schwarz: Der Rundgang schwebt, sonst sähe man unter ihm die Glut
	hide.top_radius = pit[1] + 0.9
	hide.bottom_radius = hide.top_radius
	hide.height = 9.0
	hide.cap_top = false
	hide.cap_bottom = false
	var black := StandardMaterial3D.new()
	black.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	black.albedo_color = Color.BLACK
	b._add(hide, black, Vector3(pit[0].x, -4.9, pit[0].y))


# --- The Nave: Mondlicht zwischen Säulen --------------------------------------------------------------------------

static func _nave(b: GruftBau, i: int, m: Vector2) -> void:
	var mat := b.floor_mats[i]
	mat.set_shader_parameter("wet", 0.85)
	mat.set_shader_parameter("tint", Color(0.88, 0.95, 1.08))
	var along := Vector2(0, 1) if b.leads(i, Vector2.RIGHT) or b.leads(i, Vector2.LEFT) else Vector2(1, 0)
	var side := Vector2(along.y, along.x)
	for k in [-5.9, -2.9, 2.9, 5.9]:
		b.pillar(m + along * k - side * 2.9, 5.6)       # hintere Reihe steht
		b.pillar(m + along * k + side * 3.2, b.rng.randf_range(0.3, 0.8))   # vordere ist abgebrochen
	for k in [-4.4, 0.0, 4.4]:
		moonbeam(b, m + along * k, 1.7, 1.5)
	for e in [-along, along]:   # am Ende des Schiffs wacht ein Riese, wo kein Gang weiterführt
		if not b.leads(i, e):
			statue(b, "ritter", m + e * 5.8, (-e).angle(), "statue", 2.3, 1.1)
			break


# --- The Vigil: die Toten beten noch -------------------------------------------------------------------------------

static func _vigil(b: GruftBau, m: Vector2) -> void:
	var altar := m + BACK * 6.6
	for r in [[1.9, 0.25], [1.35, 0.55], [0.8, 0.95]]:   # Stufen
		var st := GruftBau._tool()
		for k in 7:
			b._post(st, altar + (Vector2.ZERO if k == 0 else Vector2.from_angle(TAU * k / 6.0) * r[0] * 0.62), r[0] * 0.42, r[1] + b.rng.randf_range(-0.04, 0.04))
		b._add(st.commit(), GruftBau.stone_mat("pillar"), Vector3.ZERO)
	var block := CylinderShape3D.new()
	block.radius = 2.0
	block.height = 4.0
	b._block(block, altar)
	var at: Array[Vector3] = []
	for k in 34:   # Kerzen auf den Stufen …
		var r := sqrt(b.rng.randf()) * 1.95
		var p := altar + Vector2.from_angle(b.rng.randf() * TAU) * r
		at.append(Vector3(p.x, 0.95 if r < 0.75 else 0.55 if r < 1.3 else 0.25, p.y))
	for k in 46:   # … und am Rand des Raums
		var a := b.rng.randf() * TAU
		var p := m + Vector2.from_angle(a) * b.rng.randf_range(4.7, 5.5)
		if absf(sin(a * 2.0)) > 0.55:   # Gänge frei
			at.append(Vector3(p.x, 0, p.y))
	candles(b, at)
	light(b, Vector3(altar.x, 0, altar.y) + Vector3(0.9, 0, 0.9), EMBER, 2.3, 9.5, 4.5, 5.6)
	for row in 2:
		for k in [-1, 0, 1]:
			var off: float = k * (0.52 - 0.1 * row)
			if row == 1 and k == 0:
				continue   # Mitte frei
			var p: Vector2 = altar - BACK.rotated(off) * (3.4 + row * 1.9)
			statue(b, "beter_w" if (k + row) % 2 == 0 else "beter_m", p, (altar - p).angle(), "statue", 1.3, 0.5)


static func candles(b: GruftBau, at: Array[Vector3]) -> void:
	var stick := CylinderMesh.new()
	stick.top_radius = 0.045
	stick.bottom_radius = 0.06
	stick.height = 1.0
	stick.radial_segments = 6
	stick.rings = 1
	var spark := QuadMesh.new()
	spark.size = Vector2(0.42, 0.62)
	var fire: Material = Wegmarken.glow(Vector3.ZERO, Color(1.0, 0.5, 0.16), 1.0, 0.9).material_override
	for part in [[stick, GruftBau.stone_mat("wax")], [spark, fire]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = at.size()
		for i in at.size():
			var h := 0.14 + 0.3 * fposmod(at[i].x * 7.3 + at[i].z * 3.1, 1.0)
			mm.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3(1, h, 1)), at[i] + Vector3(0, h * 0.5, 0)) if part[0] == stick
					else Transform3D(Basis(), at[i] + Vector3(0, h + 0.07, 0)))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = part[1]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		b.root.add_child(mi)


# --- The Gibbets: Käfige und eine schwingende Glutschale ------------------------------------------------------------

static func _gibbets(b: GruftBau, m: Vector2) -> void:
	b.floor_mats[b.room_at(m)].set_shader_parameter("tint", Color(0.92, 0.82, 0.76))
	for e in [[Vector2(-2.7, -2.7), 1.5], [Vector2(3.1, -2.5), 2.0], [Vector2(-2.5, 3.1), 1.8], [Vector2(-5.0, -1.2), 2.6], [Vector2(2.9, 2.9), 0.0]]:
		b.root.add_child(Cage.new(b, m + e[0], e[1]))
	b.root.add_child(Censer.new(b, m))
	b.skulls(Vector3(m.x - 3.0, 0, m.y - 3.6), 5)


## Eisenkäfig an einer Kette mit dem, was von seinem Insassen blieb; pendelt träge. h = 0: abgestürzt.
class Cage extends Node3D:
	static var _mesh: ArrayMesh
	var _t := 0.0

	func _init(b: GruftBau, p: Vector2, h: float) -> void:
		_t = b.rng.randf() * 9.0
		if _mesh == null:
			_mesh = _build()
		var hang := 6.0
		position = Vector3(p.x, h + 1.9 + (hang if h > 0.0 else 0.0), p.y)
		var body := b._add(_mesh, GruftBau.stone_mat("iron"), Vector3(0, -1.9 - (hang if h > 0.0 else 0.0), 0), Vector3.ZERO, self)
		if h > 0.0:
			GruftRaum.chain(b, Vector3(0, -hang, 0), Vector3.ZERO, 0.1, self)
		else:
			body.rotation = Vector3(1.35, 0.6, 0)
			body.position.y = -1.5
			set_process(false)
			var c := CylinderShape3D.new()
			c.radius = 0.8
			c.height = 4.0
			b._block(c, p)
		Lights.register_occluder(GruftBau._Shade.make(b.root, p, 0.42))

	func _process(delta: float) -> void:
		_t += delta
		rotation = Vector3(sin(_t * 0.7) * 0.012, 0, sin(_t * 0.53) * 0.016)

	static func _build() -> ArrayMesh:
		var st := GruftBau._tool()
		var bar := BoxMesh.new()
		for k in 10:
			var a := TAU * k / 10.0
			bar.size = Vector3(0.05, 1.5, 0.05)
			st.append_from(bar, 0, Transform3D(Basis(Vector3.UP, -a), Vector3(cos(a) * 0.5, 0.75, sin(a) * 0.5)))
			bar.size = Vector3(0.66, 0.05, 0.05)   # Haube
			st.append_from(bar, 0, Transform3D(Basis(Vector3.UP, -a) * Basis(Vector3.BACK, -0.7), Vector3(cos(a) * 0.25, 1.71, sin(a) * 0.25)))
		for y in [0.02, 0.5, 1.0, 1.5]:
			var ring := TorusMesh.new()
			ring.inner_radius = 0.47
			ring.outer_radius = 0.55
			ring.rings = 14
			ring.ring_segments = 4
			st.append_from(ring, 0, Transform3D(Basis(), Vector3(0, y, 0)))
		var plate := CylinderMesh.new()
		plate.top_radius = 0.5
		plate.bottom_radius = 0.5
		plate.height = 0.05
		plate.radial_segments = 10
		st.append_from(plate, 0, Transform3D(Basis(), Vector3(0, 0.02, 0)))
		var skull := SphereMesh.new()      # zusammengesunkener Leib
		skull.radius = 0.5
		skull.height = 1.0
		skull.radial_segments = 8
		skull.rings = 5
		for e in [[Vector3(0, 0.3, 0), Vector3(0.6, 0.55, 0.6)], [Vector3(0.05, 0.68, 0.05), Vector3(0.44, 0.6, 0.36)], [Vector3(0.14, 1.02, 0.16), Vector3(0.24, 0.27, 0.26)]]:
			st.append_from(skull, 0, Transform3D(Basis.from_scale(e[1]), e[0]))
		return st.commit()


## Glutschale an drei Ketten in der Raummitte: Sie schwingt, und mit ihr alle Schatten im Raum.
class Censer extends Node3D:
	const LEN := 7.0
	var _t := 0.0
	var _pan: Node3D

	func _init(b: GruftBau, m: Vector2) -> void:
		position = Vector3(m.x, 2.7 + LEN, m.y)
		_pan = Node3D.new()
		_pan.position.y = -LEN
		add_child(_pan)
		var dish := CylinderMesh.new()
		dish.top_radius = 0.62
		dish.bottom_radius = 0.25
		dish.height = 0.3
		dish.radial_segments = 6
		b._add(dish, GruftBau.stone_mat("iron"), Vector3.ZERO, Vector3.ZERO, _pan)
		for k in 3:
			var a := TAU * k / 3.0
			GruftRaum.chain(b, Vector3(cos(a) * 0.55, 0.1, sin(a) * 0.55), Vector3(0, 1.5, 0), 0.07, _pan)
		GruftRaum.chain(b, Vector3(0, 1.5, 0), Vector3(0, LEN, 0), 0.11, _pan)
		for k in 2:
			_pan.add_child(LookProp.flame(Vector2(0.95, 1.3) * (1.0 - 0.35 * k), Vector3(0.12 * k, 0.1, 0.05 * k), 0.61 * k + 0.2))
		_pan.add_child(GruftRaum.Glow.new(GruftRaum.EMBER, 0.3, 11.0, 6.0, 6.8))

	func _process(delta: float) -> void:
		_t += delta
		rotation = Vector3(sin(_t * 1.05) * 0.085, 0, cos(_t * 1.05) * 0.13)   # ächzt an den Umkehrpunkten (gruft_gibbets.ogg)


# --- The Ashfall: die Decke ist eingestürzt, Mond und Asche fallen herein -------------------------------------------

static func _ashfall(b: GruftBau, i: int, m: Vector2) -> void:
	var c := m + BACK * 1.6
	b.floor_mats[i].set_shader_parameter("drift", Vector4(c.x, c.y, 8.5, 1.0))
	b.floor_mats[i].set_shader_parameter("wet", 0.0)
	dune(b, m + BACK * 4.0, 3.0, 1.15)
	dune(b, m + Vector2(-4.0, 2.7), 1.7, 0.45)
	dune(b, m + Vector2(3.4, -4.3), 1.8, 0.6)
	for e in [[BACK * 3.6 + Vector2(0.7, -0.3), 0.5, 2.6, 0.5], [BACK * 4.3 + Vector2(-0.6, 0.9), 0.42, 2.0, -0.65], [BACK * 2.7 + Vector2(-0.9, 1.4), 0.4, 1.7, 0.95]]:   # Säulen aus der Decke stecken schräg in der Asche
		var st := GruftBau._tool()
		b._post(st, Vector2.ZERO, e[1], e[2] + 1.0)
		b._add(st.commit(), GruftBau.stone_mat("pillar"), Vector3(m.x + e[0].x, -0.5, m.y + e[0].y), Vector3(e[3] * 0.7, 0, e[3]))
	moonbeam(b, m + BACK * 2.2, 3.4, 1.5)
	motes(b, Vector3(m.x + BACK.x * 2.0, 5.5, m.y + BACK.y * 2.0), 3.2, false)


## Flacher Aschehügel mit weichem Rand.
static func dune(b: GruftBau, p: Vector2, r: float, h: float) -> void:
	var st := GruftBau._tool()
	st.set_smooth_group(0)
	var seed_at := b.rng.randf() * 9.0
	var at := func(k: int, j: int) -> Vector3:
		var a := TAU * k / 28.0
		var t := j / 7.0
		var wide := r * (1.0 + 0.16 * sin(a * 3.0 + seed_at) + 0.09 * sin(a * 5.0 - seed_at))
		return Vector3(cos(a) * t * wide, h * pow(cos(t * PI * 0.5), 2.0) * (1.0 + 0.12 * sin(a * 2.0 + t * 4.0) * t) - 0.05, sin(a) * t * wide)
	for k in 28:
		for j in 7:
			for v in [[k, j], [k + 1, j + 1], [k, j + 1], [k, j], [k + 1, j], [k + 1, j + 1]]:
				st.add_vertex(at.call(v[0], v[1]))
	st.index()
	st.generate_normals()
	b._add(st.commit(), GruftBau.stone_mat("ash"), Vector3(p.x, 0, p.y))
	var c := CylinderShape3D.new()
	c.radius = r * 0.55
	c.height = 4.0
	b._block(c, p)


# --- The Silent Guard: Statuen, und nicht alle sind aus Stein -------------------------------------------------------

static func _guard(b: GruftBau, i: int, m: Vector2) -> void:
	b.floor_mats[i].set_shader_parameter("tint", Color(0.72, 0.76, 0.84))
	var spots: Array[Vector3] = []
	for k in 16:
		var a := TAU * (k + 0.5) / 16.0
		var p := m + Vector2.from_angle(a) * 5.4
		if absf(sin(a * 2.0)) < 0.6 or Vector2(b.stairs_at.x, b.stairs_at.z).distance_to(p) < 2.6:
			continue
		spots.append(Vector3(p.x, PI / 2.0 - (m - p).angle(), p.y))
	b.sleepers[i] = []
	for n in 3:
		if spots.size() > 4:
			b.sleepers[i].append(spots.pop_at(b.rng.randi() % spots.size()))
	for s in spots:
		statue(b, "ritter", Vector2(s.x, s.z), PI / 2.0 - s.y, "statue", 1.25, 0.7)
	light(b, Vector3(m.x, 0, m.y), MOON, 3.2, 9.5, 2.2, 0.0, 8.2, 0.8)


# --- The Choir (The Drowned Nave): die Orgel spielt noch, leise und von selbst ---------------------------------------

static func _choir(b: GruftBau, i: int, m: Vector2) -> void:
	b.floor_mats[i].set_shader_parameter("tint", Color(0.7, 0.84, 0.95))
	var foot := m + BACK * 7.4
	var side := Vector2(-BACK.y, BACK.x)
	var st := GruftBau._tool()
	for k in 17:                   # Prospekt: drei Türme, dazwischen niedrige Felder
		var x := (k - 8) * 0.56
		var tall := 3.2 + 2.9 * pow(absf(cos(k * PI / 8.0)), 2.0) + (1.7 if absi(k - 8) < 2 else 0.0)
		var p := foot + side * x - BACK * (0.9 - 0.045 * x * x)
		pipe(st, Transform3D(Basis(Vector3(1, 0, 1).normalized(), b.rng.randf_range(-0.03, 0.03)), Vector3(p.x, 0.9, p.y)), 0.2, tall)
	b._add(st.commit(), GruftBau.stone_mat("pipe"), Vector3.ZERO)
	var base := GruftBau._tool()
	for k in 9:
		var x := (k - 4) * 1.02
		var p := foot + side * x - BACK * (0.75 - 0.045 * x * x)
		b._post(base, p, 0.62, 0.95 + b.rng.randf_range(-0.05, 0.12))
		b._post(base, p - BACK * 0.8, 0.5, 0.42)
		var c := CylinderShape3D.new()
		c.radius = 0.8
		c.height = 4.0
		b._block(c, p)
	b._add(base.commit(), GruftBau.stone_mat("pillar"), Vector3.ZERO)
	b.root.add_child(Breath.new(Vector3(foot.x, 0, foot.y) - Vector3(BACK.x, 0, BACK.y) * 0.9, side))
	for e in [[-0.75, 4.2, 0.5], [0.75, 4.2, -0.4], [-0.25, 5.1, 0.2], [0.3, 5.3, 0.0]]:   # die Gemeinde kniet bis zur Brust im Wasser
		var p: Vector2 = foot - BACK.rotated(e[0]) * e[1]
		var s := statue(b, "beter_w" if e[2] > 0.0 else "beter_m", p, (foot - p).angle() + e[2] * 0.3, "statue", 1.3, 0.5)
		s.position.y = -0.3
	for q in [Vector2(-4.6, 2.9), Vector2(3.1, -4.4)]:
		b.pillar(m + q, b.rng.randf_range(0.5, 1.4))
	moonbeam(b, m + BACK * 3.0, 3.0, 1.5)


## Kaltes Leuchten in den Mündungen der Orgel, das atmet.
class Breath extends Node3D:
	var _t := 0.0
	var _glows: Array[MeshInstance3D] = []
	var _light := OmniLight3D.new()

	func _init(at: Vector3, side: Vector2) -> void:
		position = at
		for k in 5:
			var g := Wegmarken.glow(Vector3(side.x, 0, side.y) * (k - 2) * 1.5 + Vector3(0, 1.5, 0), Color(0.4, 0.7, 0.8), 2.0, 0.0)
			add_child(g)
			_glows.append(g)
		_light.light_color = Color(0.5, 0.75, 0.88)
		_light.omni_range = 8.0
		_light.position = Vector3(0, 2.0, 0) - Vector3(BACK.x, 0, BACK.y) * 1.2
		add_child(_light)

	func _process(delta: float) -> void:
		_t += delta
		for k in _glows.size():
			_glows[k].material_override.set_shader_parameter("strength", 0.16 + 0.14 * sin(_t * 0.8 - absf(k - 2) * 0.7))
		_light.light_energy = 1.5 + 0.7 * sin(_t * 0.8)


## Orgelpfeife: Fußkegel, Aufschnitt, Rohr, oben offen. at = Lage des Fußes (y = Richtung der Pfeife, z = vorn).
static func pipe(st: SurfaceTool, at: Transform3D, r: float, h: float) -> void:
	const N := 10
	var ring := [[0.0, r * 0.25, 0.6], [r * 2.6, r, 0.9], [r * 2.6, r, 0.9], [h - r * 1.1, r, 1.0], [h - r * 1.1, r * 1.12, 1.25], [h, r * 1.12, 1.25], [h, r * 0.86, 0.5], [h - r, r * 0.86, 0.02]]
	for j in ring.size() - 1:
		for k in N:
			for v in [[j, k], [j + 1, k + 1], [j + 1, k], [j, k], [j, k + 1], [j + 1, k + 1]]:
				var e: Array = ring[v[0]]
				var a: float = TAU * v[1] / N
				st.set_color(Color(e[2], e[2], e[2]))
				st.set_normal(at.basis * (Vector3(cos(a), 0.0, sin(a)) * (-1.0 if j == 6 else 1.0) + (Vector3.UP * 3.0 if j == 5 else Vector3.ZERO)).normalized())
				st.add_vertex(at * Vector3(cos(a) * e[1], e[0], sin(a) * e[1]))
	var lip := r * 3.0                 # Aufschnitt: schwarzer Schlitz, darüber ein heller Grat
	for e in [[lip, lip + r * 1.0, 0.0, 0.8, 1.03], [lip + r * 1.0, lip + r * 1.25, 1.7, 0.85, 1.08]]:
		for v in [[-1, 0], [-1, 1], [1, 1], [-1, 0], [1, 1], [1, 0]]:
			st.set_color(Color(e[2], e[2], e[2]))
			st.set_normal(at.basis.z)
			st.add_vertex(at * Vector3(v[0] * r * e[3] * 0.75, e[v[1]], r * e[4]))


# --- The Roost (The Rookery): ein Turm, von innen mit Nestern bewachsen --------------------------------------------------

static func _roost(b: GruftBau, i: int, m: Vector2) -> void:
	b.floor_mats[i].set_shader_parameter("tint", Color(0.78, 0.76, 0.74))
	var rng := b.rng
	var beams := GruftBau._tool()
	var twigs := GruftBau._tool()
	var box := BoxMesh.new()
	var sits: Array[Transform3D] = []
	for e in [[-PI * 0.75, 2.9, 5.2], [-PI * 0.52, 3.9, 4.4], [-PI * 0.98, 3.7, 4.2], [-PI * 0.63, 5.6, 5.0]]:   # Balken ragen aus der Wand hinten, darauf Nester
		var d := Vector2.from_angle(e[0])
		var from := m + d * 7.6
		var mid: Vector2 = from - d * e[2] * 0.5
		box.size = Vector3(e[2], 0.2, 0.24)
		beams.append_from(box, 0, Transform3D(Basis(Vector3.UP, -d.angle()) * Basis(Vector3.BACK, rng.randf_range(-0.09, 0.05)), Vector3(mid.x, e[1], mid.y)))
		_nest(twigs, rng, Vector3(from.x, e[1] + 0.1, from.y) - Vector3(d.x, 0, d.y) * 1.9, 0.72)
		for k in 3:
			var s: Vector2 = from - d * (e[2] * (0.62 + 0.16 * k))
			sits.append(Transform3D(Basis(Vector3.UP, rng.randf() * TAU), Vector3(s.x, e[1] + 0.3, s.y)))
	for p in [m + BACK * 4.9, m + Vector2(-4.9, 1.9), m + Vector2(2.0, -4.9)]:     # herabgefallene am Boden
		_nest(twigs, rng, Vector3(p.x, 0.0, p.y), 1.05)
		var c := CylinderShape3D.new()
		c.radius = 0.9
		c.height = 4.0
		b._block(c, p)
	b.skulls(Vector3(m.x + BACK.x * 4.9, 0.3, m.y + BACK.y * 4.9), 4)
	b._add(beams.commit(), GruftBau.stone_mat("timber"), Vector3.ZERO)
	b._add(twigs.commit(), GruftBau.stone_mat("timber"), Vector3.ZERO)
	for p in [Vector2(-3.4, -3.9), Vector2(-4.2, -2.6)]:
		chain(b, Vector3(m.x + p.x, 1.4, m.y + p.y), Vector3(m.x + p.x, 7.5, m.y + p.y), 0.1)
	var birds := MultiMesh.new()       # schlafend, Köpfe eingezogen
	birds.transform_format = MultiMesh.TRANSFORM_3D
	birds.use_custom_data = true
	birds.mesh = Flock._make_bird()
	birds.instance_count = sits.size()
	for k in sits.size():
		birds.set_instance_transform(k, sits[k] * Transform3D(Basis(Vector3.RIGHT, 0.9), Vector3.ZERO))
		birds.set_instance_custom_data(k, Color(rng.randf(), 0.8, 1.0, 0.0))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = birds
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://shaders/kraehen.gdshader")
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.root.add_child(mi)
	var high := m + BACK * 3.4         # Streulicht auf den Nestern
	light(b, Vector3(high.x, 0, high.y), MOON, 5.0, 9.0, 3.0, 5.6)
	moonbeam(b, m + BACK * 1.2, 2.7, 1.35)
	feathers(b, Vector3(m.x, 0, m.y))


## Nest: ein Kranz aus verkeilten Zweigen.
static func _nest(st: SurfaceTool, rng: RandomNumberGenerator, at: Vector3, r: float) -> void:
	var stick := BoxMesh.new()
	for k in 46:
		var a := rng.randf() * TAU
		var up := rng.randf()
		stick.size = Vector3(rng.randf_range(0.5, 1.15) * r, 0.045, 0.045)
		st.append_from(stick, 0, Transform3D(Basis(Vector3.UP, -a + PI / 2.0 + rng.randf_range(-0.5, 0.5)) * Basis(Vector3.BACK, rng.randf_range(-0.35, 0.35)),
				at + Vector3(cos(a), 0, sin(a)) * r * (0.62 + 0.3 * up) + Vector3(0, 0.06 + 0.42 * r * up, 0)))


## Schwarze Federn: liegen am Boden, und einzelne trudeln noch herab.
static func feathers(b: GruftBau, at: Vector3) -> void:
	var quill := GruftBau._tool()
	for v in [Vector3(0, 0, -0.17), Vector3(0.035, 0, 0.0), Vector3(0, 0, 0.17), Vector3(0, 0, -0.17), Vector3(0, 0, 0.17), Vector3(-0.035, 0, 0.0)]:
		quill.set_normal(Vector3.UP)
		quill.add_vertex(v)
	var mesh := quill.commit()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.035, 0.037, 0.042)
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.35
	mesh.surface_set_material(0, mat)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 90
	for k in 90:
		var p := Vector2.from_angle(b.rng.randf() * TAU) * 5.9 * sqrt(b.rng.randf())
		mm.set_instance_transform(k, Transform3D(Basis(Vector3.UP, b.rng.randf() * TAU).scaled(Vector3.ONE * b.rng.randf_range(0.8, 1.7)), at + Vector3(p.x, 0.06, p.y)))
	var lie := MultiMeshInstance3D.new()
	lie.multimesh = mm
	lie.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	b.root.add_child(lie)
	var p := CPUParticles3D.new()
	p.amount = Config.eco(14, 8)
	p.lifetime = 6.0
	p.preprocess = 6.0
	p.position = at + Vector3(0, 6.0, 0)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(3.5, 0.5, 3.5)
	p.direction = Vector3.DOWN
	p.spread = 25.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.8
	p.initial_velocity_max = 1.1
	p.particle_flag_rotate_y = true
	p.angular_velocity_min = -110.0
	p.angular_velocity_max = 110.0
	p.tangential_accel_min = -0.3
	p.tangential_accel_max = 0.3
	p.mesh = mesh
	b.root.add_child(p)


# --- Bausteine ------------------------------------------------------------------------------------------------------

## Gebackene Figur aus Stein (tools/look/gruft_statuen.gd). look = Blickrichtung als Winkel am Boden, solid = 0: nur Hülle.
static func statue(b: GruftBau, file: String, p: Vector2, look: float, mat: String, size: float, solid: float) -> Node3D:
	var mi := b._add(load("res://assets/look/gruft/%s.res" % file), GruftBau.stone_mat(mat), Vector3(p.x, 0, p.y), Vector3(0, PI / 2.0 - look, 0))
	mi.scale = Vector3.ONE * size
	if solid == 0.0:
		return mi
	var c := CylinderShape3D.new()
	c.radius = solid
	c.height = 4.0
	b._block(c, p)
	Lights.register_occluder(GruftBau._Shade.make(b.root, p, 0.35 * size))
	return mi


## Eisenkette zwischen zwei Punkten: Glieder abwechselnd hochkant und flach. w = Breite eines Glieds.
static func chain(b: GruftBau, from: Vector3, to: Vector3, w: float, par: Node3D = null) -> void:
	var ring := TorusMesh.new()
	ring.inner_radius = w * 0.55
	ring.outer_radius = w
	ring.rings = 8
	ring.ring_segments = 4
	var n := int(from.distance_to(to) / (w * 2.3)) + 1
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = ring
	mm.instance_count = n
	var up := (to - from).normalized()
	var side := up.cross(Vector3(0.3, 0.1, 1.0)).normalized()
	for i in n:
		var face := side.rotated(up, PI / 2.0 * (i % 2))
		mm.set_instance_transform(i, Transform3D(Basis(up * 1.5, face, up.cross(face)), from.lerp(to, float(i) / n)))
		mm.set_instance_color(i, Color(1, 1, 1, 1.0 if to.y - from.y < 3.0 else smoothstep(1.0, 0.35, float(i) / n)))
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = GruftBau.stone_mat("chain")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	(par if par else b.root).add_child(mi)


## Mondlicht durch ein Loch in der Decke: heller Fleck am Boden, Strahl darüber. r = Halbmesser.
static func moonbeam(b: GruftBau, p: Vector2, r: float, k := 1.0) -> void:
	var at := Vector3(p.x, 0, p.y)
	light(b, at, MOON, 4.2, r * 3.2, 1.9 * k, 0.0, r * 1.75, minf(0.85 * k, 1.0))
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/gruft_strahl.gdshader")
	m.set_shader_parameter("noise_tex", GruftBau.NOISE)
	m.set_shader_parameter("col", MOON)
	m.set_shader_parameter("strength", 0.3 * k)
	m.render_priority = 3
	var q := QuadMesh.new()
	q.size = Vector2(r * 4.0, 11.0)
	b._add(q, m, at + Vector3(0, 5.4, 0))


## Licht an einer Stelle. lit > 0: zählt im Spiel als Licht (man sieht Gegner darin); sonst nur kalter Schein mit
## Halbmesser shine und Stärke k.
static func light(b: GruftBau, at: Vector3, col: Color, y: float, reach: float, energy: float, lit: float, shine := 0.0, k := 0.0) -> void:
	var g := Glow.new(col, y, reach, energy, lit)
	g.position = at
	b.root.add_child(g)
	if shine > 0.0:
		GruftBau._shine(g, shine, col, k)


class Glow extends Node3D:
	var _lit := 0.0

	func _init(col: Color, y: float, reach: float, energy: float, lit: float) -> void:
		_lit = lit
		var l := OmniLight3D.new()
		l.light_color = col
		l.omni_range = reach
		l.omni_attenuation = 0.85
		l.light_energy = energy
		l.light_specular = 0.4
		l.position.y = y
		add_child(l)
		if lit > 0.0:
			set_meta("light_kind", 3.0 if col == MOON else 0.0)   # Mond fahl wie die Laterne, sonst Feuer

	func _enter_tree() -> void:
		if _lit > 0.0:
			Lights.register(self)

	func _exit_tree() -> void:
		Lights.unregister(self)

	func get_light_radius() -> float:
		return _lit


## Klang des Raums: eine Schleife, die man schon im Gang davor hört.
class Voice extends AudioStreamPlayer3D:
	const RANGE := 17.0
	var _age := 0.0

	func _init(kind: String, m: Vector2) -> void:
		stream = load(GruftRaum.SOUND % kind)
		(stream as AudioStreamOggVorbis).loop = true
		position = Vector3(m.x, 1.5, m.y)
		unit_size = 7.0
		max_distance = RANGE
		attenuation_model = ATTENUATION_INVERSE_DISTANCE
		panning_strength = 0.6

	func _process(delta: float) -> void:
		_age += delta
		volume_db = Sfx.volume_db + 8.0
		var near := get_viewport().get_camera_3d() != null and Sfx.ear().distance_to(global_position) < RANGE
		if near != playing:   # ferne Räume kosten nichts
			if near:
				play(fmod(_age, stream.get_length()))
			else:
				stop()


## Teilchen im Raum: up = Funken steigen aus der Tiefe, sonst rieselt fahle Asche von der Decke.
static func motes(b: GruftBau, at: Vector3, r: float, up: bool) -> void:
	var p := CPUParticles3D.new()
	p.amount = Config.eco(60, 24)
	p.lifetime = 4.5
	p.preprocess = 4.5
	p.position = at
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = Vector3(r * 0.7, 0.4, r * 0.7)
	p.direction = Vector3.UP if up else Vector3.DOWN
	p.spread = 14.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.7
	p.initial_velocity_max = 1.7
	p.tangential_accel_min = -0.25
	p.tangential_accel_max = 0.25
	p.scale_amount_min = 0.5
	p.scale_amount_max = 1.5
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.2, 0.75, 1.0])
	g.colors = PackedColorArray([Color(1, 0.6, 0.2, 0), Color(1, 0.5, 0.15, 1), Color(0.8, 0.15, 0.03, 0.8), Color(0.3, 0.05, 0.02, 0)]) if up \
			else PackedColorArray([Color(0.6, 0.63, 0.7, 0), Color(0.6, 0.63, 0.7, 0.5), Color(0.6, 0.63, 0.7, 0.5), Color(0.6, 0.63, 0.7, 0)])
	p.color_ramp = g
	var q := QuadMesh.new()
	q.size = Vector2.ONE * (0.06 if up else 0.05)
	q.material = ImpactFx.dot_material()
	p.mesh = q
	b.root.add_child(p)
