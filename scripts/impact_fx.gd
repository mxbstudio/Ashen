## 60. Chat (Wucht): kurze Partikel-Stöße – Glutfunken bei Treffern (Blut: blood.gd), Ascheflocken beim Tod.
## Einmal-Partikel auf der CPU (Web/Handy), räumen sich selbst ab.
class_name ImpactFx

static var _mats := {}


## Glutfunken am Treffpunkt; n wächst mit der Wucht des Treffers.
static func sparks(parent: Node, pos: Vector3, n: int) -> void:
	_burst(parent, pos, n, 0.45, 6.0, 0.16, Color(1.0, 0.55, 0.15), Color(1.0, 0.85, 0.4), 6.0)


## Ascheflocken: steigen langsam auf und verglühen.
static func ash(parent: Node, pos: Vector3, size: float) -> void:
	_burst(parent, pos, int(24 * size), 1.3, 2.2, 0.22, Color(0.55, 0.52, 0.5), Color(1.0, 0.45, 0.1), -1.2)


## Druckwelle aus Asche (Stufenaufstieg, 16.12.): flacher Ring, der sich am Boden ausbreitet und liegen bleibt.
## size < 1: kleiner Ring (Erscheinen von Gegnern).
static func shockwave(parent: Node, pos: Vector3, size := 1.0) -> void:
	var p := _burst(parent, pos, int(90 * size), 0.9, 14.0 * size, 0.45, Color(0.45, 0.42, 0.4), Color(1.0, 0.7, 0.3), 0.0)
	if p:
		p.direction = Vector3.RIGHT
		p.spread = 180.0
		p.flatness = 1.0
		p.initial_velocity_min = 12.0 * size
		p.damping_min = 14.0
		p.damping_max = 18.0


## Dash (18.12.): Aschestaub am Boden, weht in Richtung dir (beim Abstoßen nach hinten, beim Rutschen nach vorn).
static func dust(parent: Node, pos: Vector3, dir: Vector3) -> void:
	var p := _burst(parent, pos + Vector3(0, 0.15, 0), 22, 0.6, 4.5, 0.4, Color(0.4, 0.38, 0.36), Color(0.75, 0.7, 0.64), -0.4)
	if p:
		p.direction = (dir + Vector3(0, 0.5, 0)).normalized()
		p.spread = 50.0
		p.damping_min = 6.0
		p.damping_max = 9.0


## Nachbild (Dash, Runen) – die Figur in ihrer jetzigen Haltung als dunkler Schemen mit Glutrand, verblasst in `time` s.
## at = andere Stelle, pale 1 = fahl wie Knochen.
static func ghost(parent: Node, body: MeshInstance3D, at := Transform3D(), time := 0.35, pale := 0.0) -> void:
	if Config.impact <= 0.0 or parent == null or body == null:
		return
	var g := MeshInstance3D.new()
	g.mesh = body.mesh
	g.lod_bias = body.lod_bias
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ghost.gdshader")
	m.render_priority = AshFx.OVER_DARK + 2   # auch über den Siegeln
	g.material_override = m
	parent.add_child(g)
	g.global_transform = body.global_transform if at == Transform3D() else at
	m.set_shader_parameter("pale", pale)
	var from := body.get_skin_reference().get_skeleton()   # Haltung einfrieren: nur die Knochen kopieren, nicht das Netz
	var pose := RenderingServer.skeleton_create()
	RenderingServer.skeleton_allocate_data(pose, RenderingServer.skeleton_get_bone_count(from))
	for i in RenderingServer.skeleton_get_bone_count(from):
		RenderingServer.skeleton_bone_set_transform(pose, i, RenderingServer.skeleton_bone_get_transform(from, i))
	RenderingServer.instance_attach_skeleton(g.get_instance(), pose)
	g.tree_exited.connect(RenderingServer.free_rid.bind(pose))
	var tw := g.create_tween()
	tw.tween_method(func(f: float) -> void: m.set_shader_parameter("fade", f), 1.0, 0.0, time)
	tw.tween_callback(g.queue_free)


## Dash: Speedlines – dünne Aschestriche, die hinter dem Helden herziehen und verwehen.
static func streaks(parent: Node, hero: Node3D, dir: Vector3) -> void:
	if Config.impact <= 0.0 or parent == null:
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	m.albedo_color = Color(0.8, 0.76, 0.7, 0.45)
	var root := Node3D.new()
	parent.add_child(root)
	root.global_position = hero.global_position
	root.look_at(root.global_position + dir, Vector3.UP)
	for i in 8:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new()
		var l := randf_range(1.0, 2.2)
		b.size = Vector3(0.04, 0.04, l)
		mi.mesh = b
		mi.material_override = m
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		root.add_child(mi)
		mi.position = Vector3(randf_range(-0.5, 0.5), randf_range(0.3, 1.7), l * 0.5 + randf_range(0.2, 1.2))
	var tw := root.create_tween().set_parallel()
	tw.tween_property(root, "global_position", hero.global_position + dir * Config.dash_speed * Config.dash_duration, \
			Config.dash_duration).set_ease(Tween.EASE_OUT)
	tw.tween_property(m, "albedo_color:a", 0.0, 0.35).set_delay(0.08)
	tw.chain().tween_callback(root.queue_free)


## Holzhacken: ein paar helle Späne am Schnitt.
static func chips(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 7, 0.5, 3.2, 0.09, Color(0.4, 0.28, 0.17), Color(0.62, 0.45, 0.28), 4.0)


## Entasten (23.12.): Nadeln stieben auf, ein paar Zweige springen weg.
static func twigs(parent: Node, pos: Vector3) -> void:
	_burst(parent, pos, 16, 0.9, 2.6, 0.1, Color(0.14, 0.08, 0.05), Color(0.36, 0.2, 0.11), 3.0)
	if Config.impact <= 0.0:
		return
	var bark := StandardMaterial3D.new()
	bark.albedo_color = Color(0.2, 0.16, 0.13)
	bark.roughness = 1.0
	for i in 3:
		var t := _log(randf_range(0.35, 0.8), randf_range(0.015, 0.03), 5, bark)
		parent.add_child(t)
		var out := Vector3(randf_range(-1, 1), 0, randf_range(-1, 1)).normalized()
		_toss(t, pos, out * randf_range(0.5, 1.1), randf_range(0.4, 0.9), 0.03, 6.0)


## Ein Stück Stamm ist durchgehackt: es fällt zu Boden, rollt ein Stück zur Seite und bleibt kurz liegen.
static func log_piece(parent: Node, a: Vector3, b: Vector3, r: float, out: Vector3, bark: Texture2D, strip: Vector4) -> void:
	if Config.impact <= 0.0:
		return
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/rundholz.gdshader")
	m.set_shader_parameter("col_tex", bark)
	m.set_shader_parameter("strip", strip)
	var l := _log(a.distance_to(b), maxf(r, 0.05), 12, m)
	parent.add_child(l)
	var axis := (b - a).slide(Vector3.UP).normalized()
	l.basis = Basis(axis.cross(Vector3.UP), axis, Vector3.UP).orthonormalized()
	var side := axis.cross(Vector3.UP)
	side *= signf(side.dot(out)) * randf_range(0.35, 0.6)
	var mid := (a + b) * 0.5
	var tw := l.create_tween()
	l.global_position = mid
	tw.tween_property(l, "global_position", Vector3(mid.x, r, mid.z) + side * 0.4, 0.22).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
	tw.tween_property(l, "global_position", Vector3(mid.x, r, mid.z) + side, 0.7).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(l, "rotation:y", l.rotation.y + randf_range(-0.12, 0.12), 0.7)
	tw.tween_interval(5.0)
	tw.tween_property(l, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(l.queue_free)
	_burst(parent, Vector3(mid.x, 0.15, mid.z), 14, 0.9, 1.6, 0.35, Color(0.22, 0.19, 0.17), Color(0.34, 0.3, 0.27, 0.4), -0.1)


## Rundholz (Achse = y).
static func _log(length: float, r: float, sides: int, mat: Material) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r * 0.93
	c.bottom_radius = r
	c.height = length
	c.radial_segments = sides
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi


## Im Bogen wegspringen, liegen bleiben, verschwinden.
static func _toss(n: Node3D, from: Vector3, way: Vector3, hop: float, ground: float, stay: float) -> void:
	n.global_position = from
	n.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
	var tw := n.create_tween()
	var to := Vector3(from.x, ground, from.z) + way
	tw.tween_method(func(t: float) -> void: n.global_position = from.lerp(to, t) + Vector3.UP * hop * 4.0 * t * (1.0 - t), 0.0, 1.0, 0.5)
	tw.parallel().tween_property(n, "rotation", Vector3(PI / 2.0, randf() * TAU, 0), 0.5)
	tw.tween_interval(stay)
	tw.tween_property(n, "scale", Vector3.ONE * 0.01, 0.4)
	tw.tween_callback(n.queue_free)


## Nadeln rieseln aus einer Krone.
static func needles(parent: Node, pos: Vector3, n: int) -> void:
	var p := _burst(parent, pos, n, 2.0, 1.8, 0.16, NEEDLE, NEEDLE, 0.7)
	if p:
		p.explosiveness = 0.3
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
		p.emission_sphere_radius = 1.6


const NEEDLE := Color(0.05, 0.055, 0.05)


## Baum schlägt auf (23.12., 31.12.): Der Stamm drückt die Asche zu beiden Seiten weg, aus der Krone platzen Nadeln und
## Zweige; feine Asche hängt noch eine Weile in der Luft.
static func timber(parent: Node, foot: Vector3, dir: Vector3, length: float) -> void:
	var across := dir.cross(Vector3.UP)
	var big := clampf(length / 12.0, 0.5, 1.3)
	var ash := Color(0.72, 0.72, 0.74).lerp(Color(0.16, 0.18, 0.23), Lights.night)   # leuchtet nicht: so hell wie der Boden
	for k in 7:
		var at := foot + dir * length * (k + 0.6) / 7.0
		for s in [-1.0, 1.0]:
			var p := _burst(parent, at + across * s * 0.4 + Vector3(0, 0.8 * big, 0), 16, 2.0, 7.0 * big, 1.5 * big, ash, Color(ash, 0.3), -0.12)
			if p:
				p.direction = across * s + Vector3(0, 0.45, 0)
				p.spread = 34.0
				p.damping_min = 4.0
				p.damping_max = 7.0
		if k > 1:
			_burst(parent, at + Vector3(0, 0.6, 0), ceili(22 * big), 1.3, 8.0 * big, 0.12 + 0.03 * big, NEEDLE, NEEDLE, 2.6)
			twigs(parent, at + Vector3(0, 0.6, 0))
	var haze := _burst(parent, foot + dir * length * 0.6 + Vector3(0, 2.0 * big, 0), 30, 4.5, 1.4, 3.0 * big, ash, Color(ash, 0.1), -0.03)
	if haze:
		haze.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
		haze.emission_box_extents = Vector3(length * 0.35, 0.3, length * 0.35)


## Das Tor birst (31.12.): Bohlen fliegen ins Lager, Staub rollt nach, Glutfunken stieben hinterher.
static func gate_burst(parent: Node, at: Vector3) -> void:
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.17, 0.13, 0.1)
	wood.roughness = 1.0
	for i in 26:
		var t := _log(randf_range(0.7, 2.6), randf_range(0.05, 0.13), 5, wood)
		parent.add_child(t)
		_toss(t, at + Vector3(randf_range(-2.8, 2.8), randf_range(0.4, 3.0), 0.4), Vector3(randf_range(-3.0, 3.0), 0, randf_range(2.0, 9.0)), randf_range(0.5, 1.9), 0.1, 9.0)
	for i in 5:
		var p := _burst(parent, at + Vector3(i * 1.2 - 2.4, 0.5, 0.6), 34, 2.6, 7.5, 1.5, Color(0.3, 0.27, 0.25), Color(0.6, 0.5, 0.42, 0.5), -0.12)
		if p:
			p.direction = Vector3(0, 0.25, 1)
			p.spread = 38.0
			p.damping_min = 3.0
			p.damping_max = 6.0
	sparks(parent, at + Vector3(0, 1.4, 0.8), 60)


## Abbauen (18.12.): der Fels zerbricht in Brocken, die in Bögen davonfliegen, zweimal aufschlagen und versinken.
static func chunks(parent: Node, pos: Vector3, r: float, ore: bool) -> void:
	if Config.impact <= 0.0 or parent == null:
		return
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.26, 0.17, 0.13) if ore else Color(0.2, 0.19, 0.18)
	m.roughness = 1.0
	for i in 9:
		var c := MeshInstance3D.new()
		var b := SphereMesh.new()   # grob kantig: wenige Segmente, ungleich gestaucht
		b.radial_segments = 5
		b.rings = 2
		var s := randf_range(0.07, 0.16) * r
		b.radius = s
		b.height = s * 2.0
		c.mesh = b
		c.scale = Vector3(randf_range(0.7, 1.3), randf_range(0.5, 0.9), randf_range(0.7, 1.3))
		c.material_override = m
		parent.add_child(c)
		c.global_position = pos
		c.rotation = Vector3(randf() * TAU, randf() * TAU, 0)
		var a := randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var at := Vector3(pos.x, 0.08, pos.z)
		var tw := c.create_tween()
		var hop := [randf_range(1.2, 2.2) * r, 0.5, 0.18]   # Weite der Sprünge (m), dann halbe Höhe …
		var hgt := randf_range(1.0, 1.8)
		var from := pos
		for j in 3:
			var to: Vector3 = at + dir * (hop[0] * (1.0 + 0.45 * j))
			var hh := hgt * pow(0.35, j)
			var f0 := from
			tw.tween_method(func(t: float) -> void:
				c.global_position = f0.lerp(to, t) + Vector3(0, 4.0 * hh * t * (1.0 - t), 0)
				c.rotation.x += 0.25, 0.0, 1.0, 0.42 * pow(0.6, j))
			from = to
		tw.tween_interval(1.2)
		tw.tween_property(c, "position:y", -0.4, 0.8)
		tw.tween_callback(c.queue_free)


## Abbauen: Steinsplitter springen auf und fliegen zum Helden (Erzader: rostrot glühend).
static func splinters(parent: Node, pos: Vector3, hero: Node3D, ore: bool) -> void:
	if Config.impact <= 0.0 or parent == null:
		return
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.45, 0.15) if ore else Color(0.75, 0.72, 0.68)
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for i in 6:
		var s := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = Vector3.ONE * randf_range(0.06, 0.1)
		s.mesh = b
		s.material_override = m
		s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		parent.add_child(s)
		s.global_position = pos
		var up := pos + Vector3(randf_range(-1.2, 1.2), randf_range(1.0, 1.8), randf_range(-1.2, 1.2))
		var tw := s.create_tween()
		tw.tween_property(s, "global_position", up, 0.25).set_ease(Tween.EASE_OUT).set_trans(Tween.TRANS_QUAD)
		tw.tween_method(func(t: float) -> void:
			if is_instance_valid(hero):
				s.global_position = up.lerp(hero.global_position + Vector3(0, 1.0, 0), t * t), 0.0, 1.0, 0.3 + i * 0.04)
		tw.tween_callback(s.queue_free)


## Schmale Lichtsäule (Beute, Heilen): unten hell, nach oben verlöschend. Stärke über shader_parameter "energy".
static func beam(col: Color, height: float, radius: float) -> MeshInstance3D:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius * 0.5
	cyl.bottom_radius = radius
	cyl.height = height
	cyl.rings = 1
	cyl.radial_segments = 16
	cyl.cap_top = false
	cyl.cap_bottom = false
	var bm := MeshInstance3D.new()
	bm.mesh = cyl
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/loot_beam.gdshader")
	m.set_shader_parameter("col", Vector3(col.r, col.g, col.b))
	m.set_shader_parameter("height", height)
	m.set_shader_parameter("energy", 0.0)
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	bm.material_override = m
	bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bm.position = Vector3(0, height * 0.48, 0)
	return bm


## Heilen (18.12.): blasse warme Lichtfunken steigen am Helden auf, dazu kurz eine schwache Lichtsäule.
static func heal_glow(hero: Node3D, amount: float) -> void:
	if Config.impact <= 0.0 or hero == null:
		return
	var p := _burst(hero.get_parent(), hero.global_position + Vector3(0, 0.3, 0), int(clampf(amount, 8.0, 30.0)),
			1.3, 1.6, 0.09, Color(0.9, 0.85, 0.55), Color(1.0, 0.95, 0.75), -1.0)
	if p:
		p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
		p.emission_ring_axis = Vector3.UP
		p.emission_ring_radius = 0.7
		p.emission_ring_inner_radius = 0.3
		p.emission_ring_height = 1.2
		p.spread = 10.0
		p.explosiveness = 0.3
	var b := beam(Color(0.95, 0.85, 0.55), 4.0, 0.75)
	hero.add_child(b)
	var m := b.material_override as ShaderMaterial
	var tw := b.create_tween()
	tw.tween_method(func(e: float) -> void: m.set_shader_parameter("energy", e), 0.0, 0.55, 0.15)
	tw.tween_method(func(e: float) -> void: m.set_shader_parameter("energy", e), 0.55, 0.0, 0.7)
	tw.tween_callback(b.queue_free)


static func _burst(parent: Node, pos: Vector3, n: int, life: float, speed: float, sz: float, c1: Color, c2: Color,
		grav: float) -> CPUParticles3D:
	if Config.impact <= 0.0 or n <= 0 or parent == null:
		return null
	var p := CPUParticles3D.new()
	p.emitting = false   # 19.12.: sprühte sonst einen Moment am Weltursprung (Dash-Staub an fester Stelle)
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = maxi(n / Config.eco(1, 2), 1)   # Akku sparen: halb so viele
	p.lifetime = life
	p.local_coords = false
	p.direction = Vector3.UP
	p.spread = 70.0
	p.initial_velocity_min = speed * 0.4
	p.initial_velocity_max = speed
	p.gravity = Vector3(0, -grav * 3.0, 0)
	p.damping_min = 1.0
	p.damping_max = 3.0
	p.scale_amount_min = 0.6
	p.scale_amount_max = 1.4
	var fade := Gradient.new()
	fade.set_color(0, c2)
	fade.set_color(1, Color(c1, 0.0))
	p.color_ramp = fade
	var q := QuadMesh.new()
	q.size = Vector2(sz, sz)
	q.material = dot_material()
	p.mesh = q
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## Leuchtet ohne Licht und kommt nach der Dunkelheits-Maske (wie die Augen der Gegner).
static func dot_material() -> StandardMaterial3D:
	if not _mats.has(0):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.vertex_color_use_as_albedo = true
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true   # sonst liegen noch nicht gestartete Teilchen als schwarzer Fleck am Ursprung
		m.render_priority = Material.RENDER_PRIORITY_MIN + 3
		var dot := GradientTexture2D.new()   # runder, weicher Punkt statt Quadrat
		dot.width = 32
		dot.height = 32
		dot.fill = GradientTexture2D.FILL_RADIAL
		dot.fill_from = Vector2(0.5, 0.5)
		dot.fill_to = Vector2(1.0, 0.5)
		var g := Gradient.new()
		g.set_color(0, Color.WHITE)
		g.set_color(1, Color(1, 1, 1, 0))
		dot.gradient = g
		m.albedo_texture = dot
		_mats[0] = m
	return _mats[0]
