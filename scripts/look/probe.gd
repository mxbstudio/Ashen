## Look-Prototyp „2,5D“ (36. Chat): kleine Probe-Szene für den Ziel-Look (docs/konzept/zielbild_basalt.jpg).
## Mauerstück aus Basaltsäulen, Boden aus Gras und Weg, freigestellte KI-Bilder auf Proxys (Hütte, Feuerstelle,
## Felsen, Geröll), Held mit Umrisslinie, Nachtlicht und Lagerfeuer. Im Web-Build über `?look` erreichbar.
## Bilder: tools/look/freistellen.py → assets/look/. Steuerung: tippen/klicken oder Pfeiltasten = Held läuft.
extends Node3D

const PITCH := -35.264
const YAW := 45.0
const WALL_Z := -7.0        # Südkante der Mauer
const COL_R := 0.85         # Säulen-Halbmesser (Mitte → Ecke)

var cam: Camera3D
var hero: Node3D
var hero_bm: BlenderModel
var goal := Vector3.ZERO
var blockers: Array[Vector3] = []   # x, z = Mitte, y = Halbmesser: dort kommt der Held nicht hinein
var fire_light: OmniLight3D
var noise: Texture2D = preload("res://shaders/smoke_noise.png")
var rng := RandomNumberGenerator.new()
var t := 0.0


func _ready() -> void:
	rng.seed = 36
	_environment()
	_ground()
	_wall()
	_props()
	_fire(Vector3.ZERO)
	_hero(Vector3(2.2, 0, -1.0))


func _environment() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.03, 0.06, 0.07)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.32, 0.5, 0.55)
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 1.1
	env.fog_enabled = true
	env.fog_light_color = Color(0.1, 0.2, 0.23)
	env.fog_density = 0.006
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 0.9
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	var moon := DirectionalLight3D.new()
	moon.light_color = Color(0.55, 0.75, 0.85)
	moon.light_energy = 0.55
	moon.look_at_from_position(Vector3(8, 20, 18), Vector3.ZERO)   # von vorn links: Mauerseite bekommt Licht
	moon.shadow_enabled = true
	moon.directional_shadow_max_distance = 60.0
	add_child(moon)
	cam = Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.rotation_degrees = Vector3(PITCH, YAW, 0)
	cam.near = 1.0
	cam.far = 120.0
	add_child(cam)


func _ground() -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/look_ground.gdshader")
	m.set_shader_parameter("grass_tex", load("res://assets/look/gras.png"))
	m.set_shader_parameter("path_tex", load("res://assets/look/weg.png"))
	m.set_shader_parameter("noise_tex", noise)
	m.set_shader_parameter("wall_z", WALL_Z)
	m.set_shader_parameter("path_pts", PackedVector2Array([Vector2(-30, 14), Vector2(-14, 9), Vector2(-5, 5),
			Vector2(0, 1.5), Vector2(8, -2), Vector2(26, -4)]))
	var plane := PlaneMesh.new()
	plane.size = Vector2(80, 80)
	var mi := MeshInstance3D.new()
	mi.mesh = plane
	mi.material_override = m
	add_child(mi)


## Mauerstück: sechseckige Basaltsäulen in 4 Reihen, hinten hoch, vorn abgebrochene Stümpfe.
func _wall() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dx := COL_R * 1.5
	var dz := COL_R * sqrt(3.0)
	for i in range(-22, 23):
		for row in 5:
			var x := i * dx
			var z := WALL_Z - dz * 0.5 - row * dz - (dz * 0.5 if i % 2 != 0 else 0.0)
			var h := 9.0 + row * 2.5 + rng.randf_range(-2.5, 3.5) + sin(i * 0.4) * 2.0
			if row == 0 and rng.randf() < 0.45:
				h = rng.randf_range(1.2, 5.5)     # abgebrochen
			_column(st, Vector2(x, z), h)
		if rng.randf() < 0.3:                  # einzelne Stümpfe vor der Mauer
			_column(st, Vector2(i * dx, WALL_Z + dz * 0.5 + rng.randf_range(0, 0.6)), rng.randf_range(0.5, 2.5))
	st.generate_tangents()
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/basalt.gdshader")
	m.set_shader_parameter("side_tex", load("res://assets/look/basalt_seite.png"))
	m.set_shader_parameter("top_tex", load("res://assets/look/basalt_kopf.png"))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	add_child(mi)


func _column(st: SurfaceTool, c: Vector2, h: float) -> void:
	blockers.append(Vector3(c.x, COL_R, c.y))
	var tilt := Vector2(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.6, 0.6))   # schräg abgebrochener Kopf
	var bright := rng.randf_range(0.8, 1.1)
	var off := rng.randf_range(0.0, 20.0)
	var rim: Array[Vector3] = []
	for k in 6:
		var a := TAU * k / 6.0
		var p := Vector2(cos(a), sin(a)) * COL_R
		rim.append(Vector3(c.x + p.x, h + p.dot(tilt), c.y + p.y))
	var apothem := COL_R * sqrt(3.0) * 0.5
	for k in 6:
		var a := rim[k]
		var b := rim[(k + 1) % 6]
		var a0 := Vector3(a.x, -0.3, a.z)
		var b0 := Vector3(b.x, -0.3, b.z)
		var n := Vector3((a.x + b.x) * 0.5 - c.x, 0, (a.z + b.z) * 0.5 - c.y).normalized()
		var u := off + k * COL_R
		# Seite: zwei Dreiecke (Godot: im Uhrzeigersinn = Vorderseite)
		for v in [[a0, 0.0, a.y], [b, COL_R, b.y], [a, 0.0, a.y], [a0, 0.0, a.y], [b0, COL_R, b.y], [b, COL_R, b.y]]:
			st.set_normal(n)
			st.set_color(Color(v[2] / 32.0, bright, 0))
			st.set_uv(Vector2(u + v[1], COL_R))
			st.set_uv2(Vector2(v[1], 0))
			st.add_vertex(v[0])
		# Kopf: Fächer zur Mitte
		var top_n := Vector3(-tilt.x, 1, -tilt.y).normalized()
		for v in [[Vector3(c.x, h, c.y), apothem], [a, 0.0], [b, 0.0]]:
			st.set_normal(top_n)
			st.set_color(Color(h / 32.0, bright, 0))
			st.set_uv(Vector2.ZERO)
			st.set_uv2(Vector2(v[1], 1))
			st.add_vertex(v[0])


## Freigestellte KI-Bilder auf Proxys. w = Bildbreite in Metern. Der Proxy ist eine Kiste entlang der Iso-Achsen
## (wie im Bild), so groß, dass sie die Zeichnung aus Kamerasicht ganz abdeckt; der Bild-Anker liegt am Fuß.
func _props() -> void:
	_prop("huette", Vector3(-7.0, 0, 1.0), 7.0)
	_prop("feuerstelle", Vector3.ZERO, 3.2)
	_prop("7_felsbrocken_6", Vector3(6.5, 0, -5.4), 4.6)
	_prop("7_felsbrocken_4", Vector3(-1.5, 0, -6.0), 3.6)
	_prop("7_felsbrocken_1", Vector3(4.5, 0, 3.5), 2.2)
	_prop("8_geroell_3", Vector3(2.5, 0, -6.2), 3.6)
	_prop("8_geroell_1", Vector3(-11.0, 0, -5.6), 3.6)
	_prop("8_geroell_6", Vector3(10.5, 0, -5.8), 3.2)
	_prop("8_geroell_2", Vector3(-3.5, 0, 4.5), 2.6)


func _prop(file: String, pos: Vector3, w: float) -> MeshInstance3D:
	var tex: Texture2D = load("res://assets/look/%s.png" % file)
	var aspect := float(tex.get_height()) / tex.get_width()
	var up := cam.global_basis.y
	var s := w * 0.72                                 # Grundfläche: Breite im Bild = s · √2
	var below := -up.dot(Vector3(s, 0, s) * 0.5)      # so weit reicht die vordere Ecke im Bild nach unten
	var anchor := Vector2(0.5, 1.0 - below / (w * aspect))
	var h := maxf(0.2, (anchor.y * w * aspect - up.dot(Vector3(-s, 0, -s) * 0.5)) / up.y)
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/look_prop.gdshader")
	m.set_shader_parameter("tex", tex)
	m.set_shader_parameter("width_m", w)
	m.set_shader_parameter("aspect", aspect)
	m.set_shader_parameter("anchor", anchor)
	m.set_shader_parameter("cam_right", cam.global_basis.x)
	m.set_shader_parameter("cam_up", up)
	m.set_shader_parameter("lift", h * 0.5)
	var box := BoxMesh.new()
	box.size = Vector3(s, h, s)
	var mi := MeshInstance3D.new()
	mi.mesh = box
	mi.material_override = m
	mi.position = pos + Vector3(0, h * 0.5, 0)
	# Die Zeichnung hat ihre Schatten schon; Kisten-Schatten sähen zufällig aus. Schatten werfen nur Mauer und Held.
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	blockers.append(Vector3(pos.x, s * 0.4, pos.z))
	add_child(mi)
	return mi


func _fire(pos: Vector3) -> void:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/look_flame.gdshader")
	m.set_shader_parameter("noise_tex", noise)
	for i in 2:
		var q := QuadMesh.new()
		q.size = Vector2(1.5, 1.9) * (1.0 - i * 0.3)
		var f := MeshInstance3D.new()
		f.mesh = q
		f.material_override = m
		f.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		f.position = pos + Vector3((i - 0.5) * 0.3, q.size.y * 0.5 + 0.3, 0) + cam.basis.z * 1.1   # vor den Proxy
		add_child(f)
	var sparks := CPUParticles3D.new()
	sparks.amount = 24
	sparks.lifetime = 1.6
	sparks.position = pos + Vector3(0, 0.6, 0)
	sparks.direction = Vector3.UP
	sparks.spread = 20.0
	sparks.initial_velocity_min = 1.0
	sparks.initial_velocity_max = 2.5
	sparks.gravity = Vector3(0.3, 0.4, 0)
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.albedo_color = Color(1.0, 0.6, 0.2)
	var sp := SphereMesh.new()
	sp.radius = 0.03
	sp.height = 0.06
	sp.material = sm
	sparks.mesh = sp
	add_child(sparks)
	fire_light = OmniLight3D.new()
	fire_light.light_color = Color(1.0, 0.42, 0.12)
	fire_light.omni_range = 18.0
	fire_light.omni_attenuation = 1.0
	fire_light.light_energy = 4.0
	fire_light.shadow_enabled = true
	fire_light.position = pos + Vector3(0, 2.2, 0)
	add_child(fire_light)


func _hero(pos: Vector3) -> void:
	hero = Node3D.new()
	hero.position = pos
	add_child(hero)
	hero_bm = BlenderModel.make(hero, "held_b", 1.0, {"Waffe": "ArmR", "Laterne": "ArmL"})
	var ol := ShaderMaterial.new()
	ol.shader = preload("res://shaders/outline.gdshader")
	for mat in hero_bm.mats:
		mat.next_pass = ol
	for mi in hero_bm.parts.values():
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	goal = pos


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var from := cam.project_ray_origin(event.position)
		var dir := cam.project_ray_normal(event.position)
		if absf(dir.y) > 0.01:
			goal = from + dir * (-from.y / dir.y)


func _process(delta: float) -> void:
	t += delta
	fire_light.light_energy = 4.0 * (1.0 + sin(t * 8.0) * 0.08 + sin(t * 19.0) * 0.05 + sin(t * 31.0) * 0.03)
	var key := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	if key != Vector2.ZERO:   # Bildschirm-Richtung → Boden (Kamera 45° gedreht)
		goal = hero.position + Vector3(key.x + key.y, 0, key.y - key.x).normalized() * 0.5
	var to := goal - hero.position
	to.y = 0
	var speed := 0.0
	if to.length() > 0.1:
		speed = 4.0
		hero.position += to.normalized() * minf(speed * delta, to.length())
		for b in blockers:   # aus Säulen und Einzelstücken hinausschieben
			var d := Vector2(hero.position.x - b.x, hero.position.z - b.z)
			if d.length() < b.y + 0.35:
				d = d.normalized() * (b.y + 0.35)
				hero.position = Vector3(b.x + d.x, 0, b.z + d.y)
				goal = hero.position if key == Vector2.ZERO else goal   # angestoßen: stehen bleiben statt zappeln
		hero.rotation.y = atan2(to.x, to.z)
	hero_bm.update(delta, speed, 4.0)
	# Kamera folgt dem Helden, etwas zur Mauer versetzt. Hochformat: 16 m breit, Querformat: 15 m hoch
	var vp := get_viewport().get_visible_rect().size
	cam.keep_aspect = Camera3D.KEEP_WIDTH if vp.y >= vp.x else Camera3D.KEEP_HEIGHT
	cam.size = 16.0 if vp.y >= vp.x else 15.0
	var look := hero.position + Vector3(-1.0, 0, -2.5)
	cam.position = cam.position.lerp(look + cam.basis.z * 35.0, minf(1.0, delta * 3.0)) if t > 0.1 \
			else look + cam.basis.z * 35.0
