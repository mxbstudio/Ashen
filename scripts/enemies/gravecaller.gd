## The Gravecaller (31.12.): steht weit draußen vor dem Tor und kommt nicht näher. Solange er lebt, reißt er die Glut der
## Gefallenen an sich (enemy_base._die → siege.thief) und ruft jeden einmal zurück (siege._call_step). Stirbt er, bricht alles aus ihm heraus.
## Wer ihm nahe kommt, dem greift er aus dem Boden nach den Füßen: Kreis am Boden, dann stoßen die Hände heraus.
extends EnemyBase

var _t := 0.0                      # > 0: holt aus, < 0: ruht
var _warn: MeshInstance3D
var _call: Call


func _build() -> void:
	max_hp = Config.hp_gravecaller
	speed = 0.0
	hit_radius = 0.7
	xp = Config.xp_gravecaller
	siege_marked = true
	bleeds = 0.0
	hunts_residents = false
	_call = Call.new()
	model.add_child(_call)
	ground_shadow(1.2)
	add_collision(0.6, 2.8)
	_warn = make_warning()
	model.global_rotation.y = deg_to_rad(preload("res://scripts/camera_rig.gd").YAW_DEG)


func _bar_height() -> float:
	return 3.7


func _ready() -> void:
	super._ready()
	set_meta("light_kind", 1.0)
	set_meta("tall", 4.0)          # so hoch reicht er für die Aschewelt (darkness.gd)
	Lights.register(self)
	Sfx.play("choir", -4.0, 0.0, 0.0, 0.55)


func _exit_tree() -> void:
	Lights.unregister(self)


## Sein Leib leuchtet, je mehr geraubte Glut in ihm steckt: Daran sieht man ihn weit draußen.
func get_light_radius() -> float:
	return minf(2.5 + 0.03 * xp, 6.0) if is_alive() else 0.0


## Dorthin fliegt die geraubte Glut: in die Kugel.
func goal() -> Node3D:
	return _call.goal


func hoard(ember: int) -> void:
	xp += ember
	_call.fill = minf(0.012 * xp, 1.0)


## Er ruft einen Gefallenen zurück.
func beckon() -> void:
	_call.reach = 1.0
	RuneFx.seal(get_parent(), global_position, "nacht", 2.4, 1.6)


func _die() -> void:
	_warn.visible = false
	_call.fall = 0.0
	_call.ball.visible = false
	var at := _call.ball.global_position
	ImpactFx.chips(get_parent(), at)
	Sfx.play("choir", 0.0, 0.0, 0.0, 0.8)
	for i in 5:   # alles, was er geraubt hat, bricht aus ihm heraus
		EmberStream.release(player, global_position + Vector3(0, 1.0 + 0.4 * i, 0), 0, Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 5.0))
	add_to_group("thief")          # bleibt für die Aschewelt eine Figur, solange das Gewand daliegt
	super._die()


## Er blickt immer zur Kamera (sein Bild ist von dort gemalt) und wendet sich nur ein Stück dem Hüter zu.
func _update_visuals(delta: float) -> void:
	if _flash > 0.0:
		_call.flash = 1.0
	super._update_visuals(delta)
	var to := flat_to_player().rotated(Vector3.UP, -model.global_rotation.y)
	_call.aim = clampf(atan2(to.x, to.z), -1.0, 1.0) * 0.16


## Tot: Das leere Gewand fällt zusammen, liegt kurz da und zerfällt dann zu Asche.
func _physics_process(delta: float) -> void:
	if is_alive():
		super._physics_process(delta)
		return
	if _call.fall > 4.3:
		queue_free()


func _siege_think(delta: float) -> Vector3:
	return _think(delta)


func _think(delta: float) -> Vector3:
	if not player_available():
		_warn.visible = false
		_t = 0.0
		return Vector3.ZERO
	var to_p := flat_to_player()
	if _t < 0.0:
		_t = minf(_t + delta, 0.0)
	elif _t > 0.0:
		_t -= delta
		show_warning(_warn, Config.gravecaller_grasp, 1.0 - _t / Config.lost_windup)
		if _t <= 0.0:
			_grasp()
	elif to_p.length() < Config.gravecaller_reach:
		_t = Config.lost_windup
		_warn.global_position = player.global_position * Vector3(1, 0, 1) + Vector3(0, 0.03, 0)
		_warn.visible = true
	return Vector3.ZERO


func _grasp() -> void:
	_t = -Config.gravecaller_pause
	_warn.visible = false
	Sfx.play_at("slam", _warn.global_position, -4.0)
	Lights.cold_flash(_warn.global_position, 2.0, Color(0.6, 0.72, 1.0), 1.2)
	ImpactFx.shockwave(get_parent(), _warn.global_position, Config.gravecaller_grasp)
	if (player.global_position - _warn.global_position).length() < Config.gravecaller_grasp:
		hurt_player(Config.lost_damage)


## Körper und Bewegung: Max' Bild (31.12.) in Lagen mit echter Tiefe, bewegt im Shader (shaders/gravecaller.gdshader). Hier entsteht nur,
## was der Shader braucht: Alles läuft über Federn, darum gibt es keinen Ruck. Ruft er einen Toten, hebt er die Hände, die Kugel steigt
## vor die Maske und das Gewand bläht sich; stirbt er, fällt das leere Gewand in sich zusammen und zerfällt zu Asche.
class Call extends MeshInstance3D:
	const SIZE := 1.65
	const BALL := Vector3(0.062, 1.262, 0.37)
	var reach := 0.0               # 1 = ruft gerade, klingt ab
	var fill := 0.0                # geraubte Glut, 0–1
	var fall := -1.0               # Sekunden seit dem Tod (−1 = lebt)
	var flash := 0.0
	var ball := MeshInstance3D.new()
	var goal := Node3D.new()       # 1 m unter der Kugel (EmberStream zielt 1 m über den Knoten)
	var aim := 0.0                 # dorthin wendet er sich (Bogenmaß, vom Betrachter aus)
	var _t := randf() * 60.0
	var _fill := 0.0
	var _call := Vector2.ZERO      # x = Wert, y = Tempo (Feder)
	var _wind := Vector2.ZERO
	var _yaw := Vector2.ZERO
	var _nod := Vector2.ZERO
	var _swing := Vector2.ZERO
	var _lift := Vector2.ZERO

	func _init() -> void:
		mesh = preload("res://assets/look/gravecaller/gravecaller.res")
		scale = Vector3.ONE * SIZE
		var m := ShaderMaterial.new()
		m.shader = preload("res://shaders/gravecaller.gdshader")
		m.set_shader_parameter("tex", preload("res://assets/look/gravecaller/gravecaller.png"))
		m.set_shader_parameter("form", preload("res://assets/look/gravecaller/gravecaller_n.png"))
		m.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
		material_override = m
		var s := SphereMesh.new()
		s.radius = 0.096
		s.height = 0.192
		s.radial_segments = 32
		s.rings = 16
		ball.mesh = s
		var g := ShaderMaterial.new()
		g.shader = preload("res://shaders/seelenkugel.gdshader")
		g.set_shader_parameter("noise_tex", preload("res://shaders/smoke_noise.png"))
		ball.material_override = g
		ball.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(ball)
		goal.add_to_group("thief")
		goal.position.y = -1.0 / SIZE
		ball.add_child(goal)

	## Gedämpfte Feder: zieht v.x weich zum Ziel, w = Tempo, z = Dämpfung (1 = ohne Überschwingen).
	static func _spring(v: Vector2, to: float, w: float, z: float, delta: float) -> Vector2:
		var speed := (v.y + w * w * (to - v.x) * delta) / (1.0 + 2.0 * z * w * delta + w * w * delta * delta)
		return Vector2(v.x + speed * delta, speed)

	func _process(delta: float) -> void:
		_t += delta
		reach = maxf(reach - delta * 0.42, 0.0)
		var up := smoothstep(0.0, 0.35, reach)
		_call = _spring(_call, up, 3.4, 0.85, delta)
		_lift = _spring(_lift, up, 2.6, 0.7, delta)
		_wind = _spring(_wind, up, 2.0, 1.0, delta)
		_yaw = _spring(_yaw, aim + 0.05 * sin(_t * 0.29) + 0.025 * sin(_t * 0.71), 1.6, 1.0, delta)
		_nod = _spring(_nod, 0.03 * sin(_t * 1.15 - 0.7) - 0.09 * up, 2.4, 0.9, delta)
		_swing = _spring(_swing, -0.20 * _yaw.y - 0.05 * _call.y, 3.2, 0.22, delta)   # der Stoff schwingt lange nach
		_fill = lerpf(_fill, fill, 1.0 - exp(-2.0 * delta))
		flash = maxf(flash - delta * 7.0, 0.0)
		if fall >= 0.0:
			fall += delta
		var m: ShaderMaterial = material_override
		m.set_shader_parameter("t", _t)
		m.set_shader_parameter("call", _call.x)
		m.set_shader_parameter("wind", _wind.x)
		m.set_shader_parameter("swing", Vector2(_swing.x, _call.y * -0.03))
		m.set_shader_parameter("look", Vector2(_yaw.x, _nod.x))
		m.set_shader_parameter("fill", _fill)
		m.set_shader_parameter("flash", flash)
		m.set_shader_parameter("fall", clampf((fall - 0.12) / 1.15, 0.0, 1.0))
		m.set_shader_parameter("ash", smoothstep(1.5, 4.2, fall))
		rotation.y = _yaw.x * 0.6
		var at := BALL + Vector3(0.012 * sin(_t * 0.57), 0.010 * sin(_t * 1.15 - 0.5) + 0.006 * sin(_t * 0.83) + 0.30 * _lift.x, 0.06 * _lift.x)
		ball.position = at + Vector3(0.0, 0.0, 0.36 * (0.75 - at.y))
		ball.rotation.y = _t * 0.25
		ball.material_override.set_shader_parameter("fill", _fill)
		ball.material_override.set_shader_parameter("crack", _call.x * 0.6)
