## Asche-Skills (22.12., Max: Reel „Aurea Fyllo“ als dunkle Asche): Sichelhieb, Strahl, Dornen, Aschefahnen, Welle, Kette,
## Sturm und Kuppel. strike() wählt je Skill und Form. Nur Bild, kein Schaden. Alles liegt über der Dunkelheits-Maske und räumt sich selbst ab.
class_name AshFx

const OVER_DARK := Material.RENDER_PRIORITY_MIN + 3
const EMBER := Color(1.0, 0.36, 0.1)
const BONE := Color(0.95, 0.88, 0.7)
static var _spike: ArrayMesh
static var _funnel: ArrayMesh
static var _link: TorusMesh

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


## Licht-Skills und der Lichtpfeil leuchten fahl wie Knochen (1), alles andere glüht (0).
static func pale(id: String) -> float:
	return 1.0 if SkillData.is_light(id) or id == "bow" else 0.0


## Gemeinsame Uhr von Bodenfeld und Effekt (HexField.clock).
static func clock(id: String, f: String, area: Dictionary) -> Dictionary:
	return HexField.clock(f, area, is_blade(id, f))


static func is_blade(id: String, f: String) -> bool:
	return id in ["sickle", "scythe"] and f in ["cone", "ring", "crescent"]


## Das Bild eines Angriffs. Jeder Effekt füllt genau die Waben und läuft mit derselben Front wie das Bodenfeld.
static func strike(parent: Node, hero: Node3D, id: String, f: String, area: Dictionary, c: Dictionary) -> void:
	var cells: Array = area["cells"]
	var p: float = c.get("pale", pale(id))   # der Ahne schlägt immer fahl
	var col := EMBER if p == 0.0 else BONE
	var every := maxi(ceili(cells.size() / 4.0), 1)
	for i in range(0, cells.size(), every):   # Schein auf dem Boden, über das Feld verteilt
		Lights.cold_flash(cells[i], 2.4, col, c["hit"] + 0.5)
	if is_blade(id, f):
		slash(parent, cells, c)
		return
	if id == "rift" or id == "bind":   # Shadowrend: Basaltdornen; Binding Light: fahle Fesseln aus Knochensplittern
		thorns(parent, cells, area["tiers"], c, p)
		return
	if id == "bell":
		slam(parent, cells, c, p)
		if f == "far":
			meteors(parent, cells, c, p)
		return
	plumes(parent, cells, area["tiers"], c, p)
	if f in ["far", "rain"]:
		meteors(parent, cells, c, p)
	if id != "hook" and f in ["line", "trident", "star"] and SkillData.KIND.get(id, "") != "N":
		for end: Vector3 in _rays(cells, c["origin"]):
			beam(parent, c["origin"], end, p, id == "lance" and f == "line", 0.6 if id == "bow" or f == "star" else 1.0)
	if SkillData.KIND.get(id, "") == "R" and f in ["ring", "far", "outer", "ripple"]:
		var edge := _outline(cells, c.merged({"lo": -PI, "hi": PI}, true))
		var r: float = edge.max()
		var rim := _grid(48, 6, func(u: float, v: float) -> Vector3:
			return c["dir"].rotated(Vector3.UP, u * TAU - PI) * edge[roundi(u * 48)] / r + Vector3(0, v, 0))
		wave(parent, c["origin"], r, p, c["sweep"], c["hit"], 1.3, rim)
		if f == "ripple":   # zweiter Schlag hallt nach
			wave(parent, c["origin"], r * 0.8, p, c["sweep"] * 1.3, c["hit"] + 0.14, 0.8, rim)


## Ende jedes Strahls: die Waben nach Richtung gebündelt, je die fernste (bis zu ihrem Rand).
static func _rays(cells: Array, origin: Vector3) -> Array:
	var far := {}
	for p: Vector3 in cells:
		var off := Vector3(p.x - origin.x, 0, p.z - origin.z)
		var k := roundi(rad_to_deg(atan2(off.z, off.x)) / 30.0)
		if not far.has(k) or off.length() > far[k].length():
			far[k] = off
	return far.values().map(func(o: Vector3) -> Vector3: return origin + o + o.normalized() * Hex.height() * 0.4)


## Hieb: Aschesichel, deren Schneide dem Umriss der Waben folgt. Dicht über dem Boden, damit sie auf dem Feld liegt.
static func slash(parent: Node, cells: Array, c: Dictionary) -> void:
	var total := 0.46   # s
	var full: bool = absf(c["hi"] - c["lo"]) > 6.2
	var edge := _outline(cells, c, 11)
	var reach: float = edge.max()
	var mesh := _grid(48, 1, func(u: float, v: float) -> Vector3:
		var a := lerpf(c["lo"], c["hi"], u)
		return c["dir"].rotated(Vector3.UP, a) * edge[roundi(u * 48)] * lerpf(0.42, 1.0, v))
	for smoke in [1, 0]:
		var m := material(preload("res://shaders/asche_hieb.gdshader"), 1 - smoke)
		m.set_shader_parameter("smoke", float(smoke))
		m.set_shader_parameter("pale", c.get("pale", 0.0))
		m.set_shader_parameter("taper", 0.0 if full else 1.0)
		m.set_shader_parameter("len", absf(c["hi"] - c["lo"]) * reach)
		var time: float = total + 0.25 * smoke
		m.set_shader_parameter("rate", time / c["sweep"])
		var mi := node(parent, mesh, m)
		mi.global_position = c["origin"] + Vector3(0, 0.22 - 0.1 * smoke, 0)
		_run(mi, m, "t", 1.0, time)
	ImpactFx.sparks(parent, c["origin"] + c["dir"] * reach * 0.8 + Vector3(0, 0.5, 0), 10)


## Schwerer Schlag: der Stab reißt vor dem Helden den Boden auf. Was herausbricht, sind einzelne Pinseltupfer auf eigenen
## Bahnen, gebündelt in wenige zufällige Garben statt rundum gleich; danach spuckt es noch aus den Rissen nach.
static func slam(parent: Node, cells: Array, c: Dictionary, p: float) -> void:
	var o := HexField.ground(Vector2(c["origin"].x, c["origin"].z))
	var tip: Vector3 = c["dir"] * (1.5 if c["hit"] == 0.0 else 0.0)   # hier trifft die Stabspitze, die Salve schlägt in der Mitte ein
	var hub := HexField.ground(Vector2(o.x + tip.x, o.z + tip.z))
	var span: Dictionary = c if c["angle"] else c.merged({"lo": -PI, "hi": PI}, true)
	var edge := _outline(cells, span)
	var reach: float = edge.max()
	var m := material(preload("res://shaders/asche_riss.gdshader"))
	m.set_shader_parameter("origin", Vector2(hub.x, hub.z))
	m.set_shader_parameter("sweep", c["sweep"])
	m.set_shader_parameter("hit", c["hit"])
	m.set_shader_parameter("fan", c["angle"])
	var crack := node(parent, _grid(48, 8, func(u: float, v: float) -> Vector3:
		var d: Vector3 = c["dir"].rotated(Vector3.UP, lerpf(span["lo"], span["hi"], u)) * edge[roundi(u * 48)] * v * 1.25
		return HexField.ground(Vector2(o.x + d.x, o.z + d.z)) - o), m)
	crack.global_position = o + Vector3(0, 0.03, 0)
	_run(crack, m, "age", 2.1 + c["hit"], 2.1 + c["hit"])
	var cam := parent.get_viewport().get_camera_3d().global_basis.z
	var low := 0.7 if Vector2(cam.x, cam.z).dot(Vector2(c["dir"].x, c["dir"].z)) > 0.3 else 1.0   # Einschlag vor dem Helden: flacher, sonst verdeckt er ihn
	var jets := range(5).map(func(i: int) -> Array:   # [Richtung, Kraft]
		var turn: float = randf_range(-1.0, 1.0) * (0.7 if i < 2 else PI)
		return [(c["dir"].rotated(Vector3.UP, turn) + Vector3.UP * randf_range(1.0, 3.0) * low).normalized(), randf_range(0.7, 1.25)])
	var list := []
	# Je Lage [Anzahl, Hitze, Länge, Breite, Tempo, Streuung, Fallkraft, Dauer]; hinten liegt die Asche, vorn Kern und Spritzer
	for l: Array in [[16, 0.0, 1.5, 0.75, 6.0, 0.8, -0.6, 1.5], [20, 0.62, 1.3, 0.55, 9.0, 0.55, 3.0, 0.75], [14, -1.0, 0.55, 0.5, 9.0, 0.6, 13.0, 1.1],
			[18, 0.85, 1.0, 0.36, 10.0, 0.45, 5.0, 0.6], [10, 1.15, 0.8, 0.34, 6.0, 0.7, 3.0, 0.32], [34, 0.0, 0.22, 0.07, 12.0, 0.8, 12.0, 1.0], [30, 1.0, 0.2, 0.06, 13.0, 0.8, 11.0, 0.85]]:
		for i in Config.eco(l[0], l[0] / 2):
			var jet: Array = jets.pick_random() if l[1] != 0.0 else jets[i % 2]   # Asche nur nach vorn, der Held bleibt frei
			var dir: Vector3 = (jet[0] + Vector3(randfn(0, l[5]), randf_range(0.0, l[5]) * low, randfn(0, l[5]))).normalized()
			var pace: float = l[4] * 2.5 * jet[1] * randf_range(0.35, 1.15) * reach / 3.5
			_dab(list, hub + Vector3(dir.x, 0.25, dir.z) * randf_range(0.1, 0.7), dir * pace, l, c["hit"] + randf() * 0.07)
	for i in Config.eco(4, 2):   # Nachbeben: aus den Rissen bricht es noch einmal kleiner hervor
		var u := randf()
		var d: Vector3 = c["dir"].rotated(Vector3.UP, lerpf(span["lo"], span["hi"], u)) * edge[roundi(u * 48)] * randf_range(0.45, 0.85)
		var foot := HexField.ground(Vector2(o.x + d.x, o.z + d.z)) + Vector3(0, 0.15, 0)
		var late: float = c["hit"] + 0.18 + 0.13 * i + randf() * 0.06
		for l: Array in [[2, 0.0, 0.9, 0.45, 4.0, 0.3, -0.5, 1.1], [4, 0.85, 0.7, 0.24, 6.0, 0.35, 6.0, 0.5], [5, 1.0, 0.16, 0.05, 7.0, 0.5, 11.0, 0.7], [2, -1.0, 0.3, 0.26, 5.5, 0.4, 13.0, 0.8]]:
			for j in l[0]:
				_dab(list, foot, Vector3(randfn(0, l[5]), 1.0, randfn(0, l[5])).normalized() * l[4] * randf_range(0.8, 1.8), l, late + randf() * 0.06)
	var q := QuadMesh.new()
	q.subdivide_width = 6
	var mm := _multi(q, list.size())
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	mm.custom_aabb = AABB(o - Vector3(20, 1, 20), Vector3(40, 14, 40))
	var ink := material(preload("res://shaders/asche_strich.gdshader"), 1)
	ink.set_shader_parameter("pale", p)
	_run(_multi_node(parent, mm, ink), ink, "age", 2.1 + c["hit"], 2.1 + c["hit"])


## Ein Pinseltupfer für slam(): Startpunkt, Geschwindigkeit, Lage und Verzögerung (s) → Instanz für asche_strich.gdshader.
static func _dab(list: Array, foot: Vector3, v: Vector3, l: Array, late: float) -> void:
	var s := randf_range(0.55, 1.35)
	list.append([Transform3D(Basis(v, Vector3(l[2] * s, l[3] * s * randf_range(0.7, 1.3), l[6]), Vector3.BACK), foot),
			Color(late, randf(), l[1] * (randf_range(0.8, 1.1)), l[7] * randf_range(0.7, 1.25))])


## Halbmesser des Feldes je Richtung (49 Werte von lo bis hi), geglättet.
static func _outline(cells: Array, c: Dictionary, soft := 4) -> Array:
	var raw := []
	var half := Hex.height() * 0.5
	for i in 49:
		var d: Vector3 = c["dir"].rotated(Vector3.UP, lerpf(c["lo"], c["hi"], i / 48.0))
		var r := 0.0
		for p: Vector3 in cells:
			var off := Vector3(p.x - c["origin"].x, 0, p.z - c["origin"].z)
			var along := off.dot(d)
			var side := (off - d * along).length()
			if along > 0.0 and side < half * 1.15:
				r = maxf(r, along + sqrt(maxf(half * half * 1.33 - side * side, 0.0)))
		raw.append(r)
	var most: float = raw.max()
	raw = raw.map(func(r: float) -> float: return maxf(r, most * 0.7))
	return range(49).map(func(i: int) -> float:
		var sum := 0.0
		for j in range(-soft, soft + 1):
			sum += raw[clampi(i + j, 0, 48)]
		return sum / (2.0 * soft + 1.0))


## Strahl von der Hand des Helden bis `end` am Boden. Mit Kranz: dahinter öffnen sich verkohlte Dornen.
static func beam(parent: Node, pos: Vector3, end: Vector3, p: float, wreath: bool, width := 1.0) -> void:
	var time := 0.75   # s
	var from := HexField.ground(Vector2(pos.x, pos.z)) + Vector3.UP * 0.15   # liegt auf den Waben
	var to := HexField.ground(Vector2(end.x, end.z)) + Vector3.UP * 0.15
	var dir := (to - from).normalized()
	from += dir * 0.5
	var length := from.distance_to(to)
	var side := dir.cross(Vector3.UP).normalized()   # flach: gekippt verschwände die untere Hälfte im Boden
	var m := material(preload("res://shaders/asche_strahl.gdshader"), 1)
	m.set_shader_parameter("len", length)
	m.set_shader_parameter("pale", p)
	m.set_shader_parameter("rate", time / HexField.SWEEP)
	var mi := node(parent, PlaneMesh.new(), m)   # 2 × 2 m
	mi.global_transform = Transform3D(Basis(side * 1.25 * width, dir.cross(side), dir * length * 0.5), from + dir * length * 0.5)
	_run(mi, m, "t", 1.0, time)
	ImpactFx.sparks(parent, to, 14)
	if not wreath:
		return
	var list := []
	for ring in 3:
		for i in 9:
			var a: float = TAU * (i + ring * 0.5) / 9.0 + randf_range(-0.1, 0.1)
			var out: Vector3 = side * cos(a) + side.cross(dir) * sin(a)
			var up := (out - dir * (0.5 - 0.45 * ring)).normalized()   # Blätter öffnen sich nach hinten
			var h: float = [1.35, 1.05, 0.7][ring] * randf_range(0.8, 1.15)
			list.append([from + out * 0.16, up, 0.2, h, ring * 0.03 + randf() * 0.03])
	spikes(parent, list, time - 0.15, p)


## Dornen brechen aus den Waben, wenn die Front ankommt. Größe nach Schadensfarbe (1–4).
static func thorns(parent: Node, cells: Array, tiers: Array, c: Dictionary, p: float) -> void:
	var list := []
	var n: int = Config.eco(7, 4) if cells.size() < 14 else Config.eco(4, 3)
	for i in cells.size():
		var at := Vector3(cells[i].x, 0, cells[i].z)
		var away := (at - Vector3(c["origin"].x, 0, c["origin"].z)).normalized()
		var big: float = 1.25 + 0.3 * tiers[i]
		for j in n:
			var a: float = TAU * j / (n - 1) + randf_range(-0.4, 0.4)
			var out := Vector3(cos(a), 0, sin(a)) * (0.0 if j == 0 else randf_range(0.4, 0.8))
			var h := big * (randf_range(1.35, 1.7) if j == 0 else randf_range(0.5, 0.95))
			var up := (Vector3.UP + away * 0.5 + out * 0.6).normalized()
			if p > 0.0:   # Fesseln: kleiner, neigen sich nach innen
				h *= 0.75
				up = (Vector3.UP - out * 0.9).normalized()
			list.append([at + out - Vector3(0, 0.15, 0), up, h * randf_range(0.12, 0.17) * (1.0 + 0.5 * p), h,
					HexField.arrive(c, at + out, i) + randf() * 0.03])
	spikes(parent, list, 0.85, p)


## Aschefahnen: aus jeder Wabe schießt Glut und Asche, wenn die Front ankommt. Höhe und Hitze nach Schadensfarbe.
static func plumes(parent: Node, cells: Array, tiers: Array, c: Dictionary, p: float) -> void:
	var list := []
	var n: int = Config.eco(3, 2) if cells.size() < 20 else Config.eco(2, 1)
	for i in cells.size():
		for j in n:
			var at := Vector3(cells[i].x + randf_range(-0.6, 0.6), 0.02, cells[i].z + randf_range(-0.6, 0.6))
			var size: float = (0.75 + 0.2 * tiers[i]) * randf_range(0.8, 1.2)
			list.append([Transform3D(Basis.from_scale(Vector3(1.7 * size, 2.3 * size, 1.0)), at),
					Color(HexField.arrive(c, at, i) + randf() * 0.04, randf(), 0.5 + 0.13 * tiers[i], 0)])
	_cards(parent, list, p, 0.0, c)


## Salve: Glutbrocken stürzen in die Waben und schlagen mit der Front ein.
static func meteors(parent: Node, cells: Array, c: Dictionary, p: float) -> void:
	var way := Vector3(-0.45, 1.0, -0.1).normalized()
	var side := way.cross(parent.get_viewport().get_camera_3d().global_basis.z).normalized()
	var list := []
	for i in mini(cells.size() * 2, Config.eco(18, 9)):
		var k := i % cells.size()
		var at := Vector3(cells[k].x + randf_range(-0.5, 0.5), 0.1, cells[k].z + randf_range(-0.5, 0.5))
		list.append([Transform3D(Basis(side * randf_range(0.3, 0.5), way * randf_range(1.6, 2.4), side.cross(way)), at),
				Color(HexField.arrive(c, at, k), randf(), 1.0, 0)])
	_cards(parent, list, p, 0.3, c)


static func _cards(parent: Node, list: Array, p: float, fall: float, c: Dictionary) -> void:
	var q := QuadMesh.new()
	q.center_offset = Vector3(0, 0.5, 0)
	var mm := _multi(q, list.size())
	for i in list.size():
		mm.set_instance_transform(i, list[i][0])
		mm.set_instance_custom_data(i, list[i][1])
	mm.custom_aabb = AABB(c["origin"] - Vector3(30, 1, 30), Vector3(60, 14, 60))
	var m := material(preload("res://shaders/asche_fahne.gdshader"), 1)
	m.set_shader_parameter("pale", p)
	m.set_shader_parameter("fall", fall)
	var time: float = c["hit"] + c["sweep"] + c["step"] * list.size() + 0.75
	_run(_multi_node(parent, mm, m), m, "age", time, time)


## Druckwelle aus Asche bis `radius` (rund oder mit dem Umriss `rim`); `sweep` s bis zum Rand, danach zerstäubt sie.
static func wave(parent: Node, pos: Vector3, radius: float, p := 0.0, sweep := 0.25, delay := 0.0, height := 1.0, rim: Mesh = null) -> void:
	var m := material(preload("res://shaders/asche_welle.gdshader"), 1)
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("sweep", sweep)
	m.set_shader_parameter("delay", delay)
	m.set_shader_parameter("height", height)
	m.set_shader_parameter("pale", p)
	var mi := node(parent, rim if rim else funnel(), m)
	mi.custom_aabb = AABB(Vector3(-1.3, 0, -1.3) * radius, Vector3(2.6 * radius, 2, 2.6 * radius))
	mi.global_position = Vector3(pos.x, 0.05, pos.z)
	_run(mi, m, "age", delay + sweep + 0.4, delay + sweep + 0.4)


## Kette aus verkohlten Gliedern: schießt vom Helden zu `target` (Gegner, sonst Punkt `end`) und reißt ihn zurück.
static func chain(parent: Node, hero: Node3D, target: Node3D, end: Vector3) -> void:
	var mm := links(clampi(int(hero.global_position.distance_to(end) / 0.27), 4, 44))
	mm.custom_aabb = AABB(hero.global_position - Vector3(30, 1, 30), Vector3(60, 8, 60))
	var m := material(preload("res://shaders/asche_dorn.gdshader"), 1)
	m.set_shader_parameter("life", 0.5)
	var mi := _multi_node(parent, mm, m)
	var aim: WeakRef = weakref(target)   # der Gegner kann sterben, solange die Kette fliegt
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.set_shader_parameter("age", t + 0.12)   # Glieder sind gleich voll da
		if not is_instance_valid(hero):
			return
		var prey: Node3D = aim.get_ref()
		var a := hero.global_position + Vector3(0, 1.1, 0)
		var goal := prey.global_position if prey else end
		var out := minf(t / HexField.SWEEP, 1.0)
		var back := 0.0 if prey else smoothstep(HexField.SWEEP, 0.6, t)
		var b := a.lerp(Vector3(goal.x, 0.8, goal.z), (1.0 - pow(1.0 - out, 2.0)) * (1.0 - back))
		lay_links(mm, a, b, 0.35 * (1.0 - out), 0.12 * (1.0 - out), t * 30.0), 0.0, 0.9, 0.9)
	tw.tween_callback(mi.queue_free)


## n Kettenglieder …
static func links(n: int) -> MultiMesh:
	if _link == null:
		_link = TorusMesh.new()
		_link.inner_radius = 0.07
		_link.outer_radius = 0.14
		_link.rings = 10
		_link.ring_segments = 5
	var mm := _multi(_link, n)
	for i in n:
		mm.set_instance_custom_data(i, Color(0, randf(), 0, 0))
	return mm


## … von a nach b gelegt: sag m Durchhang, wave m Schlängeln
static func lay_links(mm: MultiMesh, a: Vector3, b: Vector3, sag: float, wave: float, phase := 0.0) -> void:
	var n := mm.instance_count
	var way := b - a
	var look := Basis.IDENTITY if way.length() < 0.05 else Basis.looking_at(way, Vector3.UP)
	for i in n:
		var f := (i + 0.5) / n
		var slack := Vector3(0, -sin(f * PI) * sag, 0) + look.x * sin(f * 12.0 - phase) * wave
		var turn := look * Basis(Vector3.BACK, PI * 0.5 * (i % 2)) * Basis.from_scale(Vector3(1, 1, clampf(way.length() / n / 0.2, 0.2, 1.7)))
		mm.set_instance_transform(i, Transform3D(turn, a + way * f + slack))


static func _multi(mesh: Mesh, n: int) -> MultiMesh:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = mesh
	mm.instance_count = n
	return mm


static func _multi_node(parent: Node, mm: MultiMesh, m: ShaderMaterial) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = mm
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


## Dornen als ein MultiMesh. list: [Fuß, Richtung, Halbmesser, Höhe, Verzögerung (s)].
static func spikes(parent: Node, list: Array, life: float, p := 0.0) -> void:
	if _spike == null:
		_spike = _spike_mesh()
	var mm := _multi(_spike, list.size())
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
	m.set_shader_parameter("pale", p)
	var end := late + life + 0.7
	_run(_multi_node(parent, mm, m), m, "age", end, end)


## Verkohlte Flocken, die den Sturm umkreisen oder an der Kuppel treiben. Shader-Wert „form“ blendet sie.
static func flakes(parent: Node, n: int, size: Vector3, dome: bool) -> ShaderMaterial:
	var q := QuadMesh.new()
	q.size = Vector2.ONE * 2.0
	var mm := _multi(q, Config.eco(n, n / 2))
	for i in mm.instance_count:
		mm.set_instance_transform(i, Transform3D.IDENTITY)
		mm.set_instance_custom_data(i, Color(randf(), randf(), randf(), randf()))
	mm.custom_aabb = AABB(Vector3(-size.x, 0, -size.z) * 1.3, Vector3(size.x * 2.6, size.y * 1.3, size.z * 2.6))
	var m := material(preload("res://shaders/asche_flocken.gdshader"), 2)
	m.set_shader_parameter("dome", dome)
	m.set_shader_parameter("size", size)
	_multi_node(parent, mm, m)
	return m


## Trichter in Einheitsgröße; die Form macht der Shader (asche_sturm).
static func funnel() -> ArrayMesh:
	if _funnel == null:
		_funnel = _grid(36, 14, func(u: float, v: float) -> Vector3: return Vector3(cos(u * TAU), v, sin(u * TAU)))
	return _funnel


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
