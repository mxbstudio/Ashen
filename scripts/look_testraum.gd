## Look-Testraum (Etappe 1 der Umgebungs-Pipeline, 35. Chat): ein Raum aus Waben (7 Stück), 6 Bausteine, Held mit
## Kante, Fackellicht, Schatten – mit der echten Spielkamera (CameraRig). Gebaut wird alles hier im Code, die
## Texturen sind Platzhalter (Rauschen); später kommen die Illustrationen aus assets/tiles/ an dieselben Stellen
## (`_mat` → albedo_texture). Starten: `godot --path . scenes/look_testraum.tscn` oder im Editor F6.
## Steuerung: Pfeiltasten oder Maus/Finger gedrückt halten (Richtung = vom Bildschirmmittelpunkt weg). Drei Knöpfe
## unten schalten Kante, Schatten und Fackellicht aus (Leistung vergleichen: FPS steht oben links).
## Im Web-Build erreichbar über `…/Ashen/?raum` (main.gd).
extends Node3D

const WALL_H := 3.0                # m, siehe docs/ASSET_PIPELINE.md
const WALL_T := 0.5

var hero: Node3D
var rig: Node3D
var bm: BlenderModel
var _outline: ShaderMaterial
var _sun: DirectionalLight3D
var _torch_light: OmniLight3D
var _mats := {}


func _ready() -> void:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color(0.01, 0.01, 0.015)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.3, 0.32, 0.45)
	env.ambient_light_energy = 0.5
	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)
	_sun = DirectionalLight3D.new()
	_sun.rotation_degrees = Vector3(-50, -30, 0)
	_sun.light_color = Color(0.55, 0.6, 0.8)
	_sun.light_energy = 0.5
	_sun.shadow_enabled = true
	add_child(_sun)
	_build_room()
	_make_hero()
	rig = load("res://scripts/camera_rig.gd").new()
	rig.target = hero
	add_child(rig)
	var ui := CanvasLayer.new()
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_CENTER_BOTTOM, Control.PRESET_MODE_MINSIZE, 12)
	row.grow_horizontal = Control.GROW_DIRECTION_BOTH
	row.grow_vertical = Control.GROW_DIRECTION_BEGIN
	for b in [["Kante", _toggle_outline], ["Schatten", _toggle_shadow], ["Fackel", _toggle_torch]]:
		var btn := Button.new()
		btn.text = b[0]
		btn.custom_minimum_size = Vector2(150, 90)
		btn.pressed.connect(b[1])
		row.add_child(btn)
	ui.add_child(row)
	add_child(ui)


func _build_room() -> void:
	var cells: Array = [Vector3.ZERO]
	cells.append_array(Hex.ring(Vector3.ZERO))
	var keys := {}
	for c in cells:
		keys[Hex.key(c)] = true
	var i := 0
	for c in cells:
		_floor(c, i % 3)
		i += 1
		for k in 6:
			var a := 30.0 + 60.0 * k
			if keys.has(Hex.key(Hex.spot(c, a, Hex.height()))):
				continue
			# Außenkante: Wände nur auf der Rückseite (von der Kamera aus gesehen: x + z < 0), sonst offen
			var mid := Hex.spot(c, a, Hex.height() / 2.0)
			if mid.x + mid.z < 0.0:
				_wall(mid, a)
				_pillar(Hex.spot(c, a - 30.0, Hex.radius()))
				_pillar(Hex.spot(c, a + 30.0, Hex.radius()))
	_torch(Vector3(-2.6, 0, -2.6))
	_barrel(Vector3(-5.0, 0, -1.2))
	_barrel(Vector3(-4.2, 0, -1.9), 0.8)
	_crate(Vector3(2.0, 0, -6.6), 0.4)
	_bones(Vector3(3.5, 0, 1.5))


## Bodenplatte: eine Wabe, die Oberseite mit planarer UV (so wie später "Project from View" von oben).
func _floor(c: Vector3, variant: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var R := Hex.radius()
	var pts: Array = Hex.corners(c)
	for i in 6:
		for p in [Vector2(c.x, c.z), pts[i], pts[(i + 1) % 6]]:
			st.set_uv((p - Vector2(c.x, c.z)) / (2.0 * R) + Vector2(0.5, 0.5))
			st.add_vertex(Vector3(p.x, 0, p.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _mat("floor%d" % variant, Color(0.34, 0.31, 0.28).lerp(Color(0.28, 0.3, 0.3), variant * 0.5), variant)
	add_child(mi)


func _wall(mid: Vector3, normal_deg: float) -> void:
	var a := deg_to_rad(normal_deg)
	var m := _box(Vector3(Hex.radius(), WALL_H, WALL_T), Color(0.3, 0.28, 0.26), 4)
	m.position = mid + Vector3(0, WALL_H / 2.0, 0)
	m.rotation.y = atan2(-cos(a), -sin(a))
	add_child(m)


func _pillar(p: Vector3) -> void:
	var m := _box(Vector3(0.9, WALL_H + 0.4, 0.9), Color(0.36, 0.33, 0.3), 5)
	m.position = p + Vector3(0, (WALL_H + 0.4) / 2.0, 0)
	m.rotation.y = 0.4
	add_child(m)


func _barrel(p: Vector3, s := 1.0) -> void:
	var m := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.38 * s
	cm.bottom_radius = 0.32 * s
	cm.height = 0.95 * s
	m.mesh = cm
	m.material_override = _mat("holz", Color(0.32, 0.2, 0.12), 6)
	m.position = p + Vector3(0, cm.height / 2.0, 0)
	add_child(m)


func _crate(p: Vector3, rot: float) -> void:
	var m := _box(Vector3(0.9, 0.8, 0.9), Color(0.33, 0.22, 0.13), 6)
	m.position = p + Vector3(0, 0.4, 0)
	m.rotation.y = rot
	add_child(m)


func _bones(p: Vector3) -> void:
	for k in 5:
		var m := _box(Vector3(0.5, 0.07, 0.07), Color(0.62, 0.58, 0.5), 7)
		m.position = p + Vector3(0.18 * k - 0.4, 0.05 + 0.04 * (k % 2), 0.12 * (k % 3) - 0.1)
		m.rotation = Vector3(0, 0.7 * k, 0.15 * k)
		add_child(m)


## Fackel: Pfosten, Flamme (leuchtend) und warmes Licht mit Schatten.
func _torch(p: Vector3) -> void:
	var post := _box(Vector3(0.12, 1.6, 0.12), Color(0.25, 0.17, 0.1), 6)
	post.position = p + Vector3(0, 0.8, 0)
	add_child(post)
	var fl := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.12
	sm.height = 0.3
	fl.mesh = sm
	var fm := StandardMaterial3D.new()
	fm.albedo_color = Color(1, 0.6, 0.2)
	fm.emission_enabled = true
	fm.emission = Color(1, 0.5, 0.15)
	fm.emission_energy_multiplier = 2.0
	fl.material_override = fm
	fl.position = p + Vector3(0, 1.7, 0)
	add_child(fl)
	var l := OmniLight3D.new()
	l.light_color = Color(1, 0.6, 0.3)
	l.light_energy = 2.5
	l.omni_range = 11.0
	l.shadow_enabled = true
	l.position = p + Vector3(0, 1.9, 0)
	add_child(l)
	_torch_light = l


func _make_hero() -> void:
	hero = Node3D.new()
	hero.position = Vector3(1.0, 0, 1.0)
	add_child(hero)
	bm = BlenderModel.make(hero, "held_b", 1.0, {"Waffe": "ArmR", "Laterne": "ArmL"})
	_outline = ShaderMaterial.new()
	_outline.shader = load("res://shaders/outline.gdshader")
	for m in bm.mats:
		m.next_pass = _outline
	for n in bm.root.find_children("*", "MeshInstance3D", true, false):
		(n as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON


func _process(delta: float) -> void:
	var v := Input.get_vector("ui_left", "ui_right", "ui_up", "ui_down")
	var vp := get_viewport()
	var m := vp.get_mouse_position()
	if Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and m.y < vp.get_visible_rect().size.y - 130.0:
		v = ((m - vp.get_visible_rect().size / 2.0) / 120.0).limit_length(1.0)
	var d: Vector3 = rig.screen_to_ground(v)
	hero.position += d * 4.0 * delta
	if d.length() > 0.1:
		hero.rotation.y = lerp_angle(hero.rotation.y, atan2(d.x, d.z), 12.0 * delta)
	bm.update(delta, d.length() * 4.0, 4.0)


func _toggle_outline() -> void:
	_outline.set_shader_parameter("width", 0.0 if _outline.get_shader_parameter("width") != 0.0 else 0.035)


func _toggle_shadow() -> void:
	_sun.shadow_enabled = not _sun.shadow_enabled
	_torch_light.shadow_enabled = _sun.shadow_enabled


func _toggle_torch() -> void:
	_torch_light.visible = not _torch_light.visible


func _box(size: Vector3, tint: Color, seed_i: int) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = size
	m.mesh = bx
	m.material_override = _mat("box%d_%s" % [seed_i, tint.to_html()], tint, seed_i)
	return m


## Platzhalter-Material: Rauschen × Farbe, mit Weltkoordinaten projiziert. Die echte Illustration ersetzt `tex`.
func _mat(key: String, tint: Color, seed_i: int) -> StandardMaterial3D:
	if _mats.has(key):
		return _mats[key]
	var n := FastNoiseLite.new()
	n.seed = seed_i
	n.frequency = 0.06
	var img := Image.create(128, 128, false, Image.FORMAT_RGB8)
	for y in 128:
		for x in 128:
			var g := 0.75 + 0.25 * n.get_noise_2d(x, y)
			if x % 32 == 0 or y % 32 == 0:
				g *= 0.6                                   # Fugen
			img.set_pixel(x, y, Color(g, g, g))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.albedo_color = tint
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * 0.25
	m.roughness = 0.9
	_mats[key] = m
	return m
