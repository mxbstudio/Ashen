## Glutrunen im Bild (24.12.): die Steine aus Max' Midjourney-Bild, am Boden ihre glühenden Symbole und Siegel.
## Bilder: tools/runen/runen_backen.py.
class_name RuneFx

const WorldScript := preload("res://scripts/world.gd")
const SEALS := 6                  # so viele Siegel höchstens zugleich, danach verlischt das älteste
const CARVE := preload("res://assets/look/runen/kerbe.png")
static var _slab: ArrayMesh
static var _seals := []


## Runenstein, h m hoch, Vorderseite +z. Shader-Werte: fill (0…1 gefüllt), heat (0,6 ruhig … 2 weißglühend).
static func stone(id: String, h: float) -> MeshInstance3D:
	if _slab == null:   # fünf Lagen des Umrisses hintereinander: von vorn ein Stein mit dicker Bruchkante
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for i in 5:
			for v: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]:
				st.set_color(Color(i / 4.0, 0, 0))
				st.set_uv(v)
				st.add_vertex(Vector3(v.x - 0.5, 0.5 - v.y, (i - 2) * 0.034) * (1.0 if i in [1, 2, 3] else 0.985))
		_slab = st.commit()
	var m := _material(preload("res://shaders/rune_stein.gdshader"), id, 2)
	var mi := MeshInstance3D.new()
	mi.mesh = _slab
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.scale = Vector3.ONE * h
	return mi


## Derselbe Stein im Menü; id "" = leerer Stein.
static func picture(id: String, size: float, fill := 1.0, heat := 1.2, dim := 1.0) -> ColorRect:
	var r := ColorRect.new()
	r.custom_minimum_size = Vector2(size, size)
	r.size = r.custom_minimum_size
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	var m := _material(preload("res://shaders/rune_bild.gdshader"), id if id != "" else "stein", 0)
	m.set_shader_parameter("blank", id == "")
	m.set_shader_parameter("fill", fill)
	m.set_shader_parameter("heat", heat)
	m.set_shader_parameter("dim", dim)
	r.material = m
	return r


## Glutsymbol der Rune id im Boden; size = m Kantenlänge. Shader-Werte wie beim Stein.
static func symbol(id: String, size: float) -> MeshInstance3D:
	return _floor(preload("res://shaders/rune_symbol.gdshader"), id, size * 1.5, 1)   # das Feld im Bild hat Rand; über den Siegeln


## Siegel der Rune id glimmt bei `at` im Boden auf (Halbmesser r) und verlischt nach `life` s.
static func seal(parent: Node, at: Vector3, id: String, r: float, life := 1.6, power := 1.0) -> void:
	var mi := _floor(preload("res://shaders/rune_siegel.gdshader"), id, r * 3.0, 0)   # der Ring liegt bei zwei Dritteln, Risse reichen weiter
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("siegel", preload("res://assets/look/runen/siegel.png"))
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("power", power)
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, 0.06, at.z)
	mi.rotation.y = PI / 4.0   # aufrecht für die Spielkamera
	AshFx._run(mi, m, "age", life, life)
	_seals = _seals.filter(is_instance_valid)
	_seals.append(mi)
	if _seals.size() > SEALS:
		_seals.pop_front().queue_free()


## Der Schlag läuft als feine Glutlinie bis `r` durch den Boden (inward: von dort zur Mitte).
static func ripple(parent: Node, at: Vector3, r: float, delay := 0.0, power := 1.5, inward := false) -> void:
	var life := 0.7 + r * 0.08
	var mi := _floor(preload("res://shaders/rune_welle.gdshader"), "glut", r * 2.3, 0)
	var m: ShaderMaterial = mi.material_override
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("life", life)
	m.set_shader_parameter("heat", power)
	m.set_shader_parameter("age", 0.0)
	m.set_shader_parameter("inward", inward)
	parent.add_child(mi)
	mi.global_position = Vector3(at.x, 0.06, at.z)
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("age", v), 0.0, life, life).set_delay(delay)
	tw.tween_callback(mi.queue_free)


## Glutlinie durch den Boden entlang pts (Dorffeuer). Gibt zurück, nach wie vielen s sie am Ziel ist.
static func vein(parent: Node, pts: PackedVector3Array) -> float:
	var c := Curve3D.new()   # weiche Ecken
	for i in pts.size():
		var t := (pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]) * 0.18
		c.add_point(Vector3(pts[i].x, 0.065, pts[i].z), -t.limit_length(1.5), t.limit_length(1.5))
	var long := c.get_baked_length()
	var n := maxi(int(long / 0.7), 2)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in n + 1:
		var a := c.sample_baked(long * i / n)
		var side := (c.sample_baked(minf(long * i / n + 0.3, long)) - c.sample_baked(maxf(long * i / n - 0.3, 0.0))).cross(Vector3.UP).normalized()
		for k in [-1.1, 1.1]:
			st.set_uv(Vector2(k, long * i / n))
			st.add_vertex(a + side * k)
	var m := _ground(preload("res://shaders/rune_ader.gdshader"), "glut", 1)
	var mi := AshFx.node(parent, st.commit(), m)
	var secs := 0.25 + long / 26.0
	var tw := mi.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("head", v), 0.0, long + 1.0, secs)
	tw.tween_interval(0.9)
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("fade", v), 1.0, 0.0, 1.3)
	tw.tween_callback(mi.queue_free)
	return secs


## Feuerstoß: n Aschefahnen aus dem Boden, bei einem vollen Stoß dazu die Glutlinie im Boden
static func fire(parent: Node, at: Vector3, r: float, n := 0) -> void:
	var cells := []
	for i in n if n > 0 else Config.eco(8, 5):
		cells.append(at + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + randf()) * r * sqrt(randf_range(0.0, 0.7)))
	AshFx.plumes(parent, cells, cells.map(func(_c): return 2 if n > 0 else 4), HexField.clock("ring", {"cells": cells, "center": at, "dir": Vector3.RIGHT}), 0.0)
	if n == 0:
		ripple(parent, at, r)


static func spikes(parent: Node, at: Vector3, r: float) -> void:
	var list := []
	var n: int = Config.eco(int(r * 7.0), int(r * 4.0))
	for i in n:
		var out := Vector3.RIGHT.rotated(Vector3.UP, i * 2.4)
		var k := sqrt((i + 0.5) / n)   # innen hoch, außen klein und nach außen geneigt
		var h := lerpf(1.9, 0.7, k) * randf_range(0.8, 1.2)
		list.append([Vector3(at.x, -0.1, at.z) + out * r * k * 0.9, (Vector3.UP + out * k * 0.7).normalized(), h * 0.14, h, k * 0.16])
	AshFx.spikes(parent, list, 1.1)
	ImpactFx.dust(parent, at, Vector3.UP)


## Basalt wächst zu beiden Seiten des Tors hoch (Dorffeuer), w m nach links und rechts
static func basalt(parent: Node, at: Vector3, w: float) -> void:
	var list := []
	var n: int = Config.eco(34, 20)
	for i in n:
		var x := lerpf(-w, w, float(i / 2) / (n / 2 - 1)) + randf_range(-0.12, 0.12)
		var side := 1.0 if i % 2 else -1.0
		var h := randf_range(1.3, 2.6)
		list.append([Vector3(at.x + x, -0.1, at.z + side * randf_range(0.6, 0.95)), Vector3(randf_range(-0.12, 0.12), 1.0, -side * 0.18).normalized(),
				h * 0.13, h, absf(x) * 0.08])
	AshFx.spikes(parent, list, 4.0)
	for s in [-1.0, 1.0]:
		ImpactFx.dust(parent, at + Vector3(0, 0, s), Vector3.UP)


## Bone: Die Asche eines Gefallenen glüht auf und zerspringt, Rippen brechen im Kreis r heraus.
static func burst(parent: Node, at: Vector3, r: float) -> void:
	seal(parent, at, "knochen", r * 0.6, 1.4, 1.4)
	Lights.cold_flash(at, r * 1.6, AshFx.EMBER, 0.5)
	ImpactFx.sparks(parent, at + Vector3(0, 0.4, 0), 14)
	ImpactFx.ash(parent, at + Vector3(0, 0.6, 0), 1.6)
	var list := []
	var n: int = Config.eco(14, 9)
	for i in n:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / n + randf_range(-0.15, 0.15))
		var h := r * randf_range(0.55, 0.85)
		list.append([Vector3(at.x, -0.05, at.z) + out * 0.3, (out + Vector3.UP * randf_range(0.5, 1.3)).normalized(), h * 0.06, h, 0.02 * (i % 3)])
	AshFx.spikes(parent, list, 0.6)


## Maw: Zähne wachsen im Kreis r und neigen sich nach innen, von `from` m her zieht es den Boden zusammen.
static func maw(parent: Node, at: Vector3, from: float, r: float) -> void:
	ripple(parent, at, from, 0.0, 1.5, true)
	var list := []
	var n: int = Config.eco(22, 14)
	for i in n:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / n + randf_range(-0.08, 0.08))
		var h := (1.9 if i % 2 else 1.25) * randf_range(0.85, 1.15)
		list.append([Vector3(at.x, -0.1, at.z) + out * r * (1.0 if i % 2 else 0.8), (Vector3.UP - out * 0.95).normalized(), h * 0.11, h, 0.12 + 0.05 * (i % 2)])
	AshFx.spikes(parent, list, 0.8, 0.7)


## Schwere Kette zwischen a und b (Körper, h m über dem Boden), hält `secs` s oder bis einer fällt.
static func bind(parent: Node, a: Node3D, b: Node3D, secs: float, h := 0.8) -> void:
	var n := clampi(int(a.global_position.distance_to(b.global_position) / 0.27), 4, 40)
	var m := AshFx.material(preload("res://shaders/asche_dorn.gdshader"), 1)
	m.set_shader_parameter("life", secs)
	var mm := AshFx.links(n)
	var mi := AshFx._multi_node(parent, mm, m)
	mm.custom_aabb = AABB(a.global_position - Vector3(30, 1, 30), Vector3(60, 8, 60))
	var ends := [weakref(a), weakref(b)]
	var tw := mi.create_tween()
	tw.tween_method(func(t: float) -> void:
		m.set_shader_parameter("age", t + 0.12)
		var p: Node3D = ends[0].get_ref()
		var q: Node3D = ends[1].get_ref()
		if p == null or q == null:
			mi.queue_free()
			return
		AshFx.lay_links(mm, p.global_position + Vector3(0, h, 0), q.global_position + Vector3(0, h, 0), 0.35, 0.0), 0.0, secs + 0.5, secs + 0.5)
	tw.tween_callback(mi.queue_free)


## Asche- und Nebelschleier: weiche Schwaden im Quader `size` um `at` (Ort am parent), `secs` s lang, `big` m groß
static func veil(parent: Node3D, at: Vector3, size: Vector3, secs: float, n: int, big: float) -> void:
	var p := CPUParticles3D.new()
	p.amount = maxi(n / Config.eco(1, 2), 1)
	p.lifetime = 1.8
	p.local_coords = false
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	p.emission_box_extents = size
	p.direction = Vector3(1, 0.15, 0)
	p.spread = 180.0
	p.gravity = Vector3.ZERO
	p.initial_velocity_min = 0.15
	p.initial_velocity_max = 0.5
	p.scale_amount_min = 0.7
	p.scale_amount_max = 1.3
	var fade := Gradient.new()
	fade.set_color(0, Color(0.46, 0.48, 0.53, 0.0))
	fade.add_point(0.3, Color(0.44, 0.46, 0.51, 0.34))
	fade.set_color(fade.get_point_count() - 1, Color(0.34, 0.35, 0.4, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2.ONE * big
	q.material = ImpactFx.dot_material()
	p.mesh = q
	parent.add_child(p)
	p.position = at
	var tw := p.create_tween()
	tw.tween_interval(secs)
	tw.tween_callback(func() -> void: p.emitting = false)
	tw.tween_interval(p.lifetime)
	tw.tween_callback(p.queue_free)


## Oath: Brandpfeile stürzen bei `at` in den Kreis r.
static func arrows(parent: Node, at: Vector3, r: float) -> void:
	var cells := []
	for i in 7:
		cells.append(at + Vector3.RIGHT.rotated(Vector3.UP, i * 2.4 + randf()) * r * sqrt((i + 0.4) / 7.0))
	AshFx.meteors(parent, cells, HexField.clock("rain", {"cells": cells, "center": at, "dir": Vector3.RIGHT}), 0.0)
	ripple(parent, at, r, 0.45)


static func pillar(parent: Node, at: Vector3, r: float) -> void:
	var b := ImpactFx.beam(AshFx.BONE, 12.0, r * 0.7)
	parent.add_child(b)
	b.global_position = at + Vector3(0, 6.0, 0)
	var m: ShaderMaterial = b.material_override
	var tw := b.create_tween()
	tw.tween_method(func(v: float) -> void: m.set_shader_parameter("energy", v), 1.3, 0.0, 0.8).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_callback(b.queue_free)
	ripple(parent, at, r * 3.2)


## Strahlenkranz: fahle Splitter schießen flach nach außen
static func sunburst(parent: Node, at: Vector3, r: float) -> void:
	ripple(parent, at, r)
	var list := []
	var n: int = Config.eco(26, 14)
	for i in n:
		var out := Vector3.RIGHT.rotated(Vector3.UP, TAU * i / n + randf_range(-0.06, 0.06))
		var h := r * (0.75 if i % 2 else 0.45) * randf_range(0.85, 1.15)
		list.append([Vector3(at.x, 0.1, at.z) + out * 0.35, (out + Vector3.UP * (0.12 if i % 2 else 0.5)).normalized(), h * 0.07, h, 0.03 * (i % 2)])
	AshFx.spikes(parent, list, 0.5, 1.0)


## Hauchdünner Schnitt durch einen Gegner; bleibt `hold` s stehen, dann reißt er auf.
static func cut(parent: Node, e: Node3D, hold := 0.05) -> void:
	var eye := e.get_viewport().get_camera_3d().global_basis
	var m := AshFx.material(preload("res://shaders/combo_schnitt.gdshader"), 5)
	var h: float = e._bar_height()
	var q := QuadMesh.new()
	q.size = Vector2(h * 1.5 + 0.7, 0.34)
	var mi := AshFx.node(parent, q, m)
	mi.global_transform = Transform3D(eye * Basis(Vector3.BACK, randf_range(-0.55, 0.55)), e.global_position + Vector3(0, h * 0.5, 0) + eye.z)
	var t := mi.create_tween()
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("k", v), 0.0, 1.0, 0.12).set_delay(0.05 + randf() * 0.12)
	t.tween_interval(maxf(hold, 0.0))
	t.tween_method(func(v: float) -> void: m.set_shader_parameter("open", v), 0.0, 1.0, 0.22)
	t.tween_callback(mi.queue_free)


## Der Schatten des Helden steht neben dem Gegner und schneidet durch ihn.
static func shadow(hero: Node3D, e: Node3D) -> void:
	var side := Vector3.RIGHT.rotated(Vector3.UP, randf() * TAU)
	ImpactFx.ghost(hero.get_parent(), hero.fig.body, _beside(hero, e.global_position + side * (e.hit_radius + 0.7), -side), 0.6)
	cut(hero.get_parent(), e)


## Gefallener Wächter: fahle Gestalt (pale 0 = dunkler Schatten) bei `at`, die sich `to` zuwendet
static func guard(hero: Node3D, at: Vector3, to: Vector3, pale := 1.0) -> void:
	var dir := to - at
	ImpactFx.ghost(hero.get_parent(), hero.fig.body, _beside(hero, at, dir), 0.8, pale)


## Lage der Heldenfigur, versetzt nach `at` mit Blick nach dir
static func _beside(hero: Node3D, at: Vector3, dir: Vector3) -> Transform3D:
	var turn := Basis(Vector3.UP, atan2(dir.x, dir.z) - hero.model.rotation.y)
	var body: Transform3D = hero.fig.body.global_transform
	return Transform3D(turn * body.basis, at + turn * (body.origin - hero.global_position))



## Fläche im Boden: legt sich im Shader auf das Gelände und die Rippen der Asche (rune_boden.gdshaderinc)
static func _floor(shader: Shader, id: String, size: float, over: int) -> MeshInstance3D:
	var q := PlaneMesh.new()
	q.size = Vector2.ONE * size
	q.subdivide_width = int(size * 3.0)
	q.subdivide_depth = q.subdivide_width
	var m := _ground(shader, id, over)
	m.set_shader_parameter("size", size)
	var mi := MeshInstance3D.new()
	mi.mesh = q
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 1.0
	return mi


## Material, das auf dem Gelände liegt
static func _ground(shader: Shader, id: String, over: int) -> ShaderMaterial:
	var m := _material(shader, id, over)
	m.set_shader_parameter("ash_tex", preload("res://assets/look/asche.png"))
	if WorldScript.height_tex:
		m.set_shader_parameter("height_tex", WorldScript.height_tex)
		m.set_shader_parameter("height_rect", Vector4(WorldScript.H_MIN.x, WorldScript.H_MIN.y, WorldScript.H_SIZE.x, WorldScript.H_SIZE.y))
		m.set_shader_parameter("bed_depth", WorldScript.BED_DEPTH)
	return m


static func _material(shader: Shader, id: String, over: int) -> ShaderMaterial:
	var m := AshFx.material(shader, over)
	m.set_shader_parameter("kerbe", CARVE)
	m.set_shader_parameter("symbol", preload("res://assets/look/runen/symbol.png"))
	m.set_shader_parameter("stein", preload("res://assets/look/runen/stein.webp"))
	m.set_shader_parameter("cell", float(RuneData.ORDER.find(id)))
	return m
