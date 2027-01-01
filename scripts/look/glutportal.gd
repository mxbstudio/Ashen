## Glutportal (24.12., Max: „noch nicht professionell genug“): zwei Klauen aus Basaltsäulen brechen aus dem Boden, zwischen
## ihnen reißt die Luft auf (shaders/glutportal.gdshader). Losgebrochene Steine schweben um die Spitze, Asche wird hineingezogen.
## Nur Bild und Licht; was es auslöst, steht in zones/gruft.gd. set_open(Klauen und Fugen 0…1, Riss 0…1).
class_name Glutportal
extends Node3D

var home: Texture2D = preload("res://assets/look/gruft/lagerfeuer.jpg")   # was man dahinter sieht
var bare := false                  # nur der Riss, ohne Klauen (am Lagerfeuer)
var crack := 0.0
var open := 0.0
var floor_glow: ShaderMaterial      # Glut in den Bodenfugen (gruft_glut.gdshader)
var _veil: MeshInstance3D
var _mat: ShaderMaterial
var _claws: Array = []              # [Knoten, Höhe, Verzug]
var _shards: Array = []             # [Knoten, Ort, Phase]
var _light: OmniLight3D
var _dust: CPUParticles3D
var _t := 0.0


func _ready() -> void:
	rotation.y = PI / 4.0            # zur Kamera
	if not bare:
		_build_claws()
	_mat = ShaderMaterial.new()
	_mat.shader = preload("res://shaders/glutportal.gdshader")
	_mat.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
	_mat.set_shader_parameter("home", home)
	_mat.render_priority = 5         # über der Dunkelheit
	var q := QuadMesh.new()
	q.size = Vector2(4.6, 5.8)
	_veil = MeshInstance3D.new()
	_veil.mesh = q
	_veil.material_override = _mat
	_veil.position = Vector3(0, 2.6, 0)
	_veil.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_veil)
	_light = OmniLight3D.new()
	_light.light_color = Color(1.0, 0.4, 0.13)
	_light.omni_range = 11.0
	_light.omni_attenuation = 0.9
	_light.light_specular = 0.6
	_light.position = Vector3(0, 1.7, 0.7)
	add_child(_light)
	_dust = _build_dust()
	set_meta("light_kind", 0.0)
	Lights.register(self)
	set_open(0.0, 0.0)


## Fällt in sich zusammen und verschwindet.
func collapse(time := 0.8) -> void:
	var c := crack
	var o := open
	var tw := create_tween()
	tw.tween_method(func(k: float) -> void: set_open(c * minf(k * 1.6, 1.0), o * k), 1.0, 0.0, time)
	tw.tween_callback(queue_free)


func _exit_tree() -> void:
	Lights.unregister(self)


func set_open(c: float, o: float) -> void:
	crack = c
	open = o
	_veil.visible = o > 0.0
	_mat.set_shader_parameter("open", o)
	_light.light_energy = 1.4 * c + 6.5 * o
	_light.visible = c > 0.0
	_dust.emitting = o > 0.5
	for e in _claws:
		var k := smoothstep(e[2], e[2] + 0.5, c)
		e[0].visible = k > 0.0
		e[0].position.y = -(e[1] as float) * (1.0 - k * (1.0 + 0.06 * sin(k * PI))) - 0.05
	if floor_glow:
		floor_glow.set_shader_parameter("heat", minf(c * 0.75 + o * 0.35, 1.1))


## Für Lights: das Portal leuchtet wie ein Feuer, füllt die Laterne aber nicht.
func get_light_radius() -> float:
	return 1.4 * crack + 4.4 * open


func can_refill_at(_p: Vector3) -> bool:
	return false


func _process(delta: float) -> void:
	_t += delta
	for e in _shards:
		var s: MeshInstance3D = e[0]
		s.visible = open > 0.15
		var k := smoothstep(0.15, 1.0, open)
		s.position = (e[1] as Vector3) * Vector3(1, k, 1) + Vector3(0, 0.07 * sin(_t * 0.9 + e[2]), 0)
		s.rotation = Vector3(0.3 * sin(_t * 0.31 + e[2]), _t * 0.12 + e[2], 0.25 * cos(_t * 0.27 + e[2]))
	if open > 0.0:
		_light.light_energy = (1.4 * crack + 6.5 * open) * (0.94 + 0.06 * sin(_t * 7.3) * sin(_t * 4.1))


## Beide Klauen: je sieben Säulen, die äußeren kurz, die inneren hoch und nach innen geneigt.
func _build_claws() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var mat := Basalt.material()
	mat.set_shader_parameter("tint", Color(1.75, 1.7, 1.72))
	mat.set_shader_parameter("side_m", 1.6)
	mat.set_shader_parameter("ink_m", 0.035)
	# x (außen +), z, Höhe, Radius, Neigung nach innen, Verzug
	var plan := [[1.62, -0.15, 5.0, 0.33, 0.2, 0.22], [2.12, -0.3, 3.9, 0.37, 0.19, 0.16], [1.78, 0.4, 2.7, 0.29, 0.13, 0.1],
			[2.6, 0.08, 2.5, 0.34, 0.16, 0.08], [2.2, 0.62, 1.3, 0.31, 0.1, 0.04], [3.05, -0.3, 1.2, 0.28, 0.12, 0.02],
			[2.85, 0.6, 0.6, 0.27, 0.1, 0.0], [1.5, 0.85, 0.45, 0.22, 0.06, 0.0], [3.5, 0.2, 0.4, 0.24, 0.1, 0.0]]
	for side in [-1.0, 1.0]:
		for p in plan:
			var h: float = p[2] * rng.randf_range(0.86, 1.08) * (1.0 if side > 0 else 0.88)
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var rim := PackedVector2Array()
			var off := rng.randf() * TAU
			for k in 6:
				rim.append(Vector2.from_angle(off + TAU * k / 6.0) * p[3] * rng.randf_range(0.88, 1.1))
			# aus gebrochenen Trommeln geschichtet, jede etwas weiter nach innen gekippt: die Klaue krümmt sich
			var at := Transform3D(Basis(Vector3.BACK, side * p[4] * -0.5), Vector3.ZERO)
			var left := h
			while left > 0.05:
				var part := minf(rng.randf_range(0.7, 1.25), left)
				var drum := SurfaceTool.new()
				drum.begin(Mesh.PRIMITIVE_TRIANGLES)
				Basalt.column(drum, rim, part, rng)
				st.append_from(drum.commit(), 0, at)
				at = at * Transform3D(Basis(Vector3.BACK, side * p[4] * rng.randf_range(0.55, 0.95)) * Basis(Vector3.UP, rng.randf_range(-0.12, 0.12)),
						Vector3(rng.randf_range(-0.05, 0.05), part + 0.02, rng.randf_range(-0.05, 0.05)))
				at.basis = at.basis.scaled_local(Vector3(0.93, 1, 0.93))
				left -= part
			var mi := MeshInstance3D.new()
			mi.mesh = st.commit()
			mi.material_override = mat
			mi.position = Vector3(side * p[0], -h, p[1])
			add_child(mi)
			_claws.append([mi, h + 0.3, p[5]])
	for i in 9:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_shard(st, rng.randf_range(0.07, 0.19), rng)
		st.generate_normals()
		var mi := MeshInstance3D.new()
		mi.mesh = st.commit()
		mi.material_override = _shard_mat()
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
		var a := PI * (0.12 + 0.76 * i / 8.0)
		_shards.append([mi, Vector3(cos(a) * rng.randf_range(1.0, 1.35), 3.55 + sin(a) * rng.randf_range(0.9, 1.5), rng.randf_range(-0.2, 0.3)), rng.randf() * TAU])


static func _shard_mat() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(0.17, 0.165, 0.17)
	m.roughness = 0.7
	return m


## Bruchstück: unregelmäßiger Achtflächner.
static func _shard(st: SurfaceTool, r: float, rng: RandomNumberGenerator) -> void:
	var ring := []
	for k in 5:
		ring.append(Vector3(cos(TAU * k / 5.0), rng.randf_range(-0.25, 0.25), sin(TAU * k / 5.0)) * r * rng.randf_range(0.6, 1.1))
	var top := Vector3(rng.randf_range(-0.3, 0.3), 1.5, 0) * r
	var low := Vector3(rng.randf_range(-0.3, 0.3), -1.9, 0) * r
	for k in 5:
		var a: Vector3 = ring[k]
		var b: Vector3 = ring[(k + 1) % 5]
		for v in [top, a, b, low, b, a]:
			st.set_smooth_group(-1)
			st.add_vertex(v)


## Asche und Funken, die der Riss einsaugt.
func _build_dust() -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.amount = 46 / Config.eco(1, 2)
	p.lifetime = 1.7
	p.preprocess = 1.0
	p.local_coords = true
	p.position = Vector3(0, 2.0, 0.25)
	p.emission_shape = CPUParticles3D.EMISSION_SHAPE_RING
	p.emission_ring_axis = Vector3(0, 0, 1)
	p.emission_ring_radius = 3.1
	p.emission_ring_inner_radius = 1.9
	p.emission_ring_height = 1.2
	p.gravity = Vector3.ZERO
	p.spread = 180.0
	p.initial_velocity_max = 0.25
	p.radial_accel_min = -2.6
	p.radial_accel_max = -1.3
	p.tangential_accel_min = 0.4
	p.tangential_accel_max = 1.1
	var g := Gradient.new()
	g.offsets = PackedFloat32Array([0.0, 0.25, 0.8, 1.0])
	g.colors = PackedColorArray([Color(0.3, 0.26, 0.24, 0), Color(0.45, 0.36, 0.32, 0.6), Color(1.0, 0.5, 0.16, 1), Color(1, 0.7, 0.3, 0)])
	p.color_ramp = g
	p.scale_amount_min = 0.4
	p.scale_amount_max = 1.2
	var q := QuadMesh.new()
	q.size = Vector2(0.055, 0.055)
	q.material = ImpactFx.dot_material()
	p.mesh = q
	add_child(p)
	return p
