## The Choirmaster (1.1.), Endboss von The Drowned Nave: eine gebeugte Kutte, aus deren Rücken Orgelpfeifen wachsen. Solange er singt,
## stehen die Ertrunkenen aus dem Wasser auf, und im Takt schlägt es dort ein, wo der Hüter steht. Nimmt man ihm während eines Liedes
## genug Leben (Config.choir_breath), verstummt er: Alle Ertrunkenen fallen, und er steht eine Weile wehrlos da.
extends "res://scripts/enemies/portal_boss.gd"

const Drowned := preload("res://scripts/enemies/drowned.gd")

var _robe := Robe.new()
var _song := 0.0                   # Schaden in diesem Lied
var _quiet := 0.0                  # > 0: verstummt, so lange noch
var _raise := 1.0
var _beat := 1.6
var _verse := 0                    # mit jedem Lied wird es dichter
var _side := 1.0


func _build() -> void:
	super._build()
	boss_name = "The Choirmaster"
	max_hp = Config.hp_choirmaster
	speed = 2.1
	hit_radius = 0.9
	model.add_child(_robe)
	_base_colors.append(_robe.cloth.albedo_color)
	_mats.append(_robe.cloth)
	ground_shadow(1.3)
	add_collision(0.8, 3.0)


func _bar_height() -> float:
	return 4.2


func _ready() -> void:
	super._ready()
	set_meta("light_kind", 1.0)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	return 2.2 + 2.2 * _robe.song if is_alive() else 0.0


func take_damage(amount: float, from: Node3D = null) -> void:
	if _quiet > 0.0:
		amount *= 1.5
	super.take_damage(amount, from)
	if is_alive() and _quiet <= 0.0:
		_song += amount
		if _song >= max_hp * Config.choir_breath:
			_fall_silent()


func _fall_silent() -> void:
	_song = 0.0
	_quiet = Config.choir_silence
	_verse += 1
	_robe.sings = false
	Sfx.play_at("chain", global_position, 2.0, 0.0)
	Sfx.hush(0.8, 1.0)
	get_tree().call_group("camera", "impact", 0.5)
	if _verse == 1:
		get_tree().call_group("hud", "toast", "He has lost his breath. Strike him now.", 3.5)
	for e in _choir():
		e.player = null
		e.hp = 0.0
		e._die()


func _choir() -> Array:
	return get_tree().get_nodes_in_group("enemies").filter(func(e): return e.get_script() == Drowned and e.is_alive())


func _die() -> void:
	_robe.sings = false
	_robe.fall = 0.0
	Sfx.play("choir", 0.0, 0.0, 0.6)
	super._die()


func _think(delta: float) -> Vector3:
	if not player_available():
		return Vector3.ZERO
	if _quiet > 0.0:
		_quiet -= delta
		if _quiet <= 0.0:
			_robe.sings = true
			_raise = 0.4
			Sfx.play("choir", -2.0, 0.0, 0.75)
			if world.flood:
				world.flood.ring(global_position, 9.0)
		return Vector3.ZERO
	_raise -= delta
	_beat -= delta
	if _raise <= 0.0:
		_raise = maxf(2.6 - 0.25 * _verse, 1.5)
		if _choir().size() < clampi(3 + _verse, 3, 6):
			_robe.stroke()
			world.step_out(1, Drowned)
			if world.flood:
				world.flood.ring(global_position, 7.0)
	if _beat <= 0.0:
		_beat = maxf(2.8 - 0.2 * _verse, 1.9)
		_chord()
	var to := flat_to_player()       # hält Abstand und umkreist den Hüter
	var d := to.length()
	if world.to_local(global_position).length() > Monsterwelt.RADIUS - 2.5:
		_side = -signf((-world.to_local(global_position)).cross(to).y)
	var v := Vector3(-to.z, 0, to.x).normalized() * 0.55 * (_side if _side != 0.0 else 1.0)
	if d < 4.5:
		v -= to.normalized() * 0.8
	elif d > 7.0:
		v += to.normalized() * 0.6
	return v * speed


## Ein Akkord: drei Schläge nacheinander, der erste auf den Hüter, die nächsten dorthin, wohin er ausweicht.
func _chord() -> void:
	_robe.stroke()
	var lead: Vector3 = player.velocity * Vector3(1, 0, 1)
	for i in 3:
		get_tree().create_timer(0.32 * i).timeout.connect(func() -> void:
			if is_alive() and _quiet <= 0.0 and is_instance_valid(player):
				world.strike(self, player.global_position + lead * [0.0, 0.6, 0.95][i], 1.7, 0.95, Config.boss_melee_damage * 0.75, _splash))


func _splash(at: Vector3) -> void:
	Sfx.play_at("splash", at, 4.0, 0.2)
	Sfx.play_at("slam", at, -5.0)
	Lights.cold_flash(at, 1.6, Color(0.5, 0.75, 0.85), 0.9)
	if world.flood:
		world.flood.ring(at, 4.0)


func _update_visuals(delta: float) -> void:
	super._update_visuals(delta)
	_robe.pace = Vector2(velocity.x, velocity.z).length()


func _physics_process(delta: float) -> void:
	if not is_alive() and _robe.fall < 2.2:   # die Kutte sinkt leer ins Wasser, erst dann zerfällt sie
		_robe.fall += delta
		return
	super._physics_process(delta)
	# die Kamera sieht ihn von vorn oder von der Seite: So bleiben Pfeifen und Kapuze lesbar
	if is_alive():
		var to := flat_to_player()
		model.rotation.y = lerp_angle(model.rotation.y, atan2(to.x, to.z), 1.0 - exp(-4.0 * delta))


## Körper und Bewegung: nasse Kutte aus gedrehten Falten, leere Kapuze, lange Arme mit Knochenfingern, dazu neun Orgelpfeifen auf dem
## Rücken, in denen es kalt leuchtet, wenn er singt.
class Robe extends Node3D:
	const COLD := Color(0.42, 0.72, 0.82)
	var sings := true
	var song := 0.0                # 0 stumm … 1 singt
	var pace := 0.0
	var fall := -1.0
	var cloth: StandardMaterial3D
	var _t := 0.0
	var _hit := 0.0                # Schlag mit dem Arm, klingt ab
	var _hand := 1.0
	var _body: Node3D
	var _head: Node3D
	var _arms: Array = []
	var _mouths: Array[MeshInstance3D] = []
	var _rise := 0.0

	func _init() -> void:
		cloth = StandardMaterial3D.new()
		cloth.albedo_color = Color(0.72, 0.80, 0.84)
		cloth.cull_mode = BaseMaterial3D.CULL_DISABLED
		cloth.albedo_texture = preload("res://assets/look/basalt_kopf.png")
		cloth.normal_enabled = true
		cloth.normal_texture = preload("res://assets/look/boden_steine_nrm.jpg")
		cloth.normal_scale = 0.5
		cloth.uv1_triplanar = true
		cloth.uv1_scale = Vector3(0.9, 0.25, 0.9)
		cloth.vertex_color_use_as_albedo = true
		cloth.roughness = 0.42     # nass
		_body = Node3D.new()
		add_child(_body)
		# Saum breit und zerfetzt, hohler Bauch, gebeugte Schultern
		_part(_lathe([[0.0, 1.02, 0.0], [0.25, 0.92, 0.0], [0.8, 0.66, -0.02], [1.45, 0.47, -0.05], [1.95, 0.45, 0.0], [2.3, 0.50, 0.07], [2.55, 0.40, 0.13], [2.72, 0.16, 0.20]], 11, 0.17), _body)
		_head = Node3D.new()
		_head.position = Vector3(0, 2.62, 0.24)
		_body.add_child(_head)
		_part(_lathe([[-0.12, 0.30, 0.02], [0.12, 0.34, 0.04], [0.34, 0.30, 0.02], [0.55, 0.17, -0.07], [0.72, 0.03, -0.22]], 7, 0.07), _head)
		var dark := StandardMaterial3D.new()
		dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dark.albedo_color = Color(0.004, 0.006, 0.008)
		var hole := SphereMesh.new()
		hole.radius = 0.235
		hole.height = 0.56
		hole.radial_segments = 14
		hole.rings = 8
		var h := _mesh(hole, dark, _head)
		h.position = Vector3(0, 0.15, 0.17)
		var bone := StandardMaterial3D.new()
		bone.albedo_color = Color(0.80, 0.78, 0.70)
		for s in [-1.0, 1.0]:
			var up := Node3D.new()
			up.position = Vector3(0.42 * s, 2.38, 0.1)
			_body.add_child(up)
			_part(_lathe([[-0.95, 0.15, 0.0], [-0.4, 0.17, 0.0], [0.06, 0.19, 0.0]], 5, 0.12), up)
			var low := Node3D.new()
			low.position.y = -0.9
			up.add_child(low)
			_part(_lathe([[-0.98, 0.29, 0.05], [-0.7, 0.24, 0.03], [-0.3, 0.16, 0.0], [0.05, 0.14, 0.0]], 6, 0.16), low)
			var hand := Node3D.new()
			hand.position.y = -0.95
			low.add_child(hand)
			for f in 4:
				var fm := CylinderMesh.new()
				fm.top_radius = 0.036
				fm.bottom_radius = 0.012
				fm.height = 0.56
				fm.radial_segments = 5
				fm.rings = 1
				var fi := _mesh(fm, bone, hand)
				fi.position = Vector3(0.065 * (f - 1.5), -0.25, 0.02)
				fi.rotation = Vector3(-0.2 + 0.1 * f, 0, 0.16 * (f - 1.5))
			_arms.append([up, low, hand, s])
		var st := GruftBau._tool()
		for k in 9:                # Orgel: in der Mitte am höchsten, nach außen gefächert
			var x := (k - 4) * 0.165
			var tall := 1.95 - 0.27 * absf(k - 4) + (0.16 if k % 2 else 0.0)
			var lean := Basis(Vector3.BACK, -x * 0.62) * Basis(Vector3.RIGHT, -0.3)
			var at := Transform3D(lean, Vector3(x, 1.75, -0.36))
			GruftRaum.pipe(st, at, 0.098 - 0.007 * absf(k - 4), tall)
			var g := Wegmarken.glow(at * Vector3(0, tall + 0.04, 0), COLD, 0.55, 0.0)
			_body.add_child(g)
			_mouths.append(g)
		_mesh(st.commit(), GruftBau.stone_mat("pipe"), _body)

	func _mesh(mesh: Mesh, mat: Material, par: Node3D) -> MeshInstance3D:
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		par.add_child(mi)
		return mi

	func _part(mesh: Mesh, par: Node3D) -> void:
		_mesh(mesh, cloth, par)

	## Rotationskörper mit Falten: rings = [Höhe, Halbmesser, Versatz nach vorn], unten laufen die Falten tief aus.
	static func _lathe(rings: Array, folds: int, deep: float) -> ArrayMesh:
		const N := 44
		var st := GruftBau._tool()
		st.set_smooth_group(0)
		var lo: float = rings[0][0]
		var hi: float = rings[-1][0]
		var at := func(j: int, k: int) -> Array:
			var r: Array = rings[j]
			var a := TAU * (k % N) / N
			var down := 1.0 - (float(r[0]) - lo) / (hi - lo)
			var w := sin(a * folds + down * 1.7) + 0.5 * sin(a * (folds * 2 - 3) - down * 2.6)
			var rad: float = r[1] * (1.0 + deep * (0.25 + 0.75 * down) * w)
			var y: float = r[0] - (0.10 * absf(sin(a * 9.0 + 1.3)) + 0.07 * absf(sin(a * 23.0)) if j == 0 else 0.0) * float(r[1])
			return [Vector3(cos(a) * rad, y, sin(a) * rad * 0.92 + float(r[2])), clampf(0.62 + 0.30 * w, 0.18, 1.0) * lerpf(1.0, 0.55, down)]
		for j in rings.size() - 1:
			for k in N:
				for v in [[j, k], [j + 1, k + 1], [j + 1, k], [j, k], [j, k + 1], [j + 1, k + 1]]:
					var p: Array = at.call(v[0], v[1])
					st.set_color(Color(p[1], p[1], p[1]))
					st.add_vertex(p[0])
		st.index()
		st.generate_normals()
		return st.commit()

	## Ein Schlag mit der Hand: Einsatz.
	func stroke() -> void:
		_hit = 1.0
		_hand = -_hand

	func _process(delta: float) -> void:
		_t += delta
		song = move_toward(song, 1.0 if sings else 0.0, delta * (0.9 if sings else 3.0))
		_hit = maxf(_hit - delta * 1.5, 0.0)
		_rise = lerpf(_rise, song, 1.0 - exp(-3.0 * delta))
		var bow := 1.0 - _rise             # stumm: zusammengesunken
		var snap := sin(PI * _hit) * _hit
		_body.rotation = Vector3(0.10 + 0.42 * bow + 0.04 * sin(_t * 1.3) - 0.14 * snap, 0, 0.05 * sin(_t * 0.9))
		_body.position.y = -0.28 * bow + 0.03 * sin(_t * 1.6)
		_body.scale = Vector3(1.0 + 0.02 * sin(_t * 2.4) * song, 1.0, 1.0 + 0.03 * sin(_t * 2.4) * song)
		_head.rotation = Vector3(0.35 * bow - 0.28 * _rise + 0.08 * sin(_t * 2.1) * song, 0.16 * sin(_t * 0.7), 0.1 * sin(_t * 1.1))
		for a in _arms:
			var s: float = a[3]
			var lead := 1.0 if s == _hand else 0.35
			var wave := sin(_t * 1.9 + s * 1.1)
			var high := _rise * (1.75 + 0.28 * wave + 0.75 * snap * lead)
			a[0].rotation = a[0].rotation.lerp(Vector3(-0.55 * high - 0.35 * bow, 0.0, s * (0.16 + 0.62 * high)), 1.0 - exp(-9.0 * delta))
			a[1].rotation = a[1].rotation.lerp(Vector3(-0.35 - 0.95 * _rise - 0.25 * wave * _rise + 0.9 * snap * lead, 0, s * 0.18 * _rise), 1.0 - exp(-7.0 * delta))
			a[2].rotation = Vector3(0.5 * sin(_t * 1.9 + s * 1.1 - 0.9) * _rise, 0, 0)
		for k in _mouths.size():
			var puls := 0.55 + 0.45 * sin(_t * (2.2 + 0.37 * k) + k * 1.9)
			_mouths[k].material_override.set_shader_parameter("strength", song * (0.35 + 0.75 * puls + 0.9 * snap))
		if fall >= 0.0:
			var k := minf(fall / 1.5, 1.0)
			scale = Vector3(1.0 + 0.5 * k * k, maxf(1.0 - k * k, 0.04), 1.0 + 0.5 * k * k)
