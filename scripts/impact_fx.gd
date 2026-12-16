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
static func shockwave(parent: Node, pos: Vector3) -> void:
	var p := _burst(parent, pos, 90, 0.9, 14.0, 0.45, Color(0.45, 0.42, 0.4), Color(1.0, 0.7, 0.3), 0.0)
	if p:
		p.direction = Vector3.RIGHT
		p.spread = 180.0
		p.flatness = 1.0
		p.initial_velocity_min = 12.0
		p.damping_min = 14.0
		p.damping_max = 18.0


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
	q.material = _mat()
	p.mesh = q
	parent.add_child(p)
	p.global_position = pos
	p.emitting = true
	p.finished.connect(p.queue_free)
	return p


## Leuchtet ohne Licht und kommt nach der Dunkelheits-Maske (wie die Augen der Gegner).
static func _mat() -> StandardMaterial3D:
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
