## 60. Chat (Wucht): kurze Partikel-Stöße – Glutfunken bei Treffern (Asche statt Blut), Ascheflocken beim Tod.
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


## Dash: Nachbild – die Figur in ihrer jetzigen Haltung als dunkler Schemen mit Glutrand, verblasst in 0,35 s.
static func ghost(parent: Node, body: MeshInstance3D) -> void:
	if Config.impact <= 0.0 or parent == null or body == null:
		return
	var g := MeshInstance3D.new()
	g.mesh = body.bake_mesh_from_current_skeleton_pose()
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/ghost.gdshader")
	m.render_priority = Material.RENDER_PRIORITY_MIN + 3
	g.material_override = m
	parent.add_child(g)
	g.global_transform = body.global_transform
	var tw := g.create_tween()
	tw.tween_method(func(f: float) -> void: m.set_shader_parameter("fade", f), 1.0, 0.0, 0.35)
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


static func _burst(parent: Node, pos: Vector3, n: int, life: float, speed: float, sz: float, c1: Color, c2: Color,
		grav: float) -> CPUParticles3D:
	if Config.impact <= 0.0 or n <= 0 or parent == null:
		return null
	var p := CPUParticles3D.new()
	p.one_shot = true
	p.explosiveness = 0.95
	p.amount = n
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
