## The Rook Mother (1.1.), Endboss von The Rookery: eine Gestalt aus lauter Krähen (look/flock.gd) um einen leeren, schwarzen Kern. Nach
## jedem schweren Treffer (Config.rook_burst) zerstiebt sie und setzt sich anderswo zusammen; dabei löst sich eine Krähe und holt sich Licht.
## Greift an, indem sie sich als Ganzes über eine Linie wirft oder den Hüter einkreist und herabstößt.
extends "res://scripts/enemies/portal_boss.gd"

const Rook := preload("res://scripts/enemies/rook.gd")
const BIRDS := 260

enum State { STALK, DIVE, MURDER, GONE }

var _state := State.STALK
var _next := 2.4
var _hurt := 0.0                   # Schaden, seit sie sich zusammengesetzt hat
var _flock := Flock.new(BIRDS)
var _core: MeshInstance3D
var _eyes: Array[MeshInstance3D] = []
var _whole := 0.0                  # 1 = zusammengesetzt
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _turn := 0


func _build() -> void:
	super._build()
	boss_name = "The Rook Mother"
	max_hp = Config.hp_rook_mother
	speed = 2.6
	hit_radius = 1.0
	flying = true
	_flock.anchor = model
	_flock.shape(_form(0.0))
	add_child(_flock)
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.006, 0.007, 0.009)
	_core = MeshInstance3D.new()
	_core.mesh = preload("res://scripts/enemies/choirmaster.gd").Robe._lathe([[0.15, 0.62, 0.0], [0.9, 0.42, 0.0], [1.9, 0.30, 0.04], [2.5, 0.36, 0.08], [2.95, 0.25, 0.16], [3.3, 0.05, 0.1]], 7, 0.3)
	_core.material_override = m
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	model.add_child(_core)
	for s in [-1.0, 1.0]:
		var e := Wegmarken.glow(Vector3(0.1 * s, 2.98, 0.42), Color(1.0, 0.34, 0.08), 0.42, 1.5)
		model.add_child(e)
		_eyes.append(e)
	ground_shadow(1.5)


func _bar_height() -> float:
	return 4.4


func _chest() -> Vector3:
	return global_position + Vector3(0, 2.0, 0)


func take_damage(amount: float, from: Node3D = null) -> void:
	if _state == State.GONE:
		return
	super.take_damage(amount, from)
	_flock.hot = 0.7
	_hurt += amount
	if is_alive() and _hurt >= max_hp * Config.rook_burst:
		_scatter()


func _die() -> void:
	_flock.burst(_chest(), 9.0)
	_flock.reparent(get_parent())
	_flock.scatter()
	_core.visible = false
	for e in _eyes:
		e.visible = false
	Sfx.play("crow", 4.0, 0.0, 0.6)
	super._die()


## Die Gestalt: Kutte aus Gefieder, Kopf mit Schnabel, zwei Schwingen. lift 0 = gesenkt, 1 = hoch aufgerissen.
func _form(lift: float) -> PackedVector3Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	var out := PackedVector3Array()
	for i in BIRDS:
		var k := i % 20
		if k < 8:                  # Leib
			var h := pow(rng.randf(), 0.85)
			var a := rng.randf() * TAU
			var r := lerpf(0.95, 0.38, pow(h, 0.7)) * rng.randf_range(0.85, 1.1)
			out.append(Vector3(cos(a) * r, 0.25 + 2.35 * h, sin(a) * r * 0.85))
		elif k < 10:               # Kopf und Schnabel
			var a := rng.randf() * TAU
			var h := rng.randf()
			out.append(Vector3(cos(a) * 0.28, 2.75 + 0.5 * h, 0.12 + sin(a) * 0.28) if k == 8 else Vector3(rng.randf_range(-0.06, 0.06), 2.95 - 0.25 * h, 0.35 + 0.55 * h))
		else:                      # Schwingen: gebogener Rand, daran hängt Gefieder herab
			var s := 1.0 if k % 2 else -1.0
			var u := pow(rng.randf(), 0.8)
			var hang := rng.randf()
			var edge := Vector3(0.35 + 2.5 * u, 2.45 + sin(u * 2.3) * lerpf(0.35, 1.25, lift) - u * u * lerpf(0.9, -0.1, lift), -0.15 - 0.5 * u)
			out.append(Vector3(edge.x * s, edge.y - hang * (0.35 + 1.25 * sin(u * 2.6 + 0.3)), edge.z - 0.15 * hang))
	return out


func _scatter() -> void:
	_hurt = 0.0
	_state = State.GONE
	_t = 2.0
	_flock.burst(_chest(), 1.25)
	remove_from_group("enemies")
	collision_layer = 0
	Sfx.play_at("crow", global_position, 6.0, 0.0)
	Sfx.play_at("crow", global_position, 2.0, 0.3)
	get_tree().call_group("camera", "impact", 0.45)
	_turn += 1
	var away := world.to_local(player.global_position).normalized().rotated(Vector3.UP, PI + randf_range(-1.0, 1.0)) * (Monsterwelt.RADIUS - 4.0)
	_to = world.to_global(Vector3(away.x, 0, away.z))
	_from = global_position
	var out := get_tree().get_nodes_in_group("enemies").filter(func(e): return e.get_script() == Rook).size()
	for i in mini(1 + int(_turn >= 3), 3 - out):   # eine aus dem Schwarm will das Licht
		var r: EnemyBase = Rook.new()
		r.player = player
		r.set_meta("gruft", true)
		get_parent().add_child(r)
		r.global_position = global_position + Vector3(randf_range(-2, 2), 0, randf_range(-2, 2))


func _gather() -> void:
	add_to_group("enemies")
	collision_layer = 4
	_state = State.STALK
	_next = 1.5
	_flock.pull = 26.0
	Sfx.play_at("crow", global_position, 4.0, 0.0)


func _think(delta: float) -> Vector3:
	var all := _state != State.GONE
	_whole = move_toward(_whole, 1.0 if all else 0.0, delta * (1.6 if all else 5.0))
	_core.scale = Vector3.ONE * maxf(smoothstep(0.35, 1.0, _whole), 0.01)
	for e in _eyes:
		e.visible = _whole > 0.8
	_t -= delta
	match _state:
		State.GONE:
			global_position = _to
			if _t <= 0.0:
				_gather()
			return Vector3.ZERO
		State.DIVE:
			if _t > 0.0:               # hebt die Schwingen, der Weg glüht schon am Boden
				return Vector3.ZERO
			var k := minf(-_t / 0.42, 1.0)
			global_position = _from.lerp(_to, k * k * (3.0 - 2.0 * k))
			if k >= 1.0:
				_rest(1.1)
			return Vector3.ZERO
		State.MURDER:
			if _t <= 0.0:
				_rest(1.3)
			return Vector3.ZERO
	if not player_available():
		return Vector3.ZERO
	var to := flat_to_player()
	_next -= delta
	if _next <= 0.0:
		if _turn % 2 == 0:
			_dive(to)
		else:
			_murder()
		_turn += 1
		return Vector3.ZERO
	return to.normalized() * speed * clampf(to.length() - 2.6, -0.5, 1.0) + Vector3(-to.z, 0, to.x).normalized() * 1.1


func _rest(t: float) -> void:
	_state = State.STALK
	_next = t + 0.8
	_flock.shape(_form(0.0))


func _dive(to: Vector3) -> void:
	_state = State.DIVE
	_t = 0.95
	_from = global_position
	_to = world.inside(global_position + to.normalized() * (to.length() + 3.2), 1.5)
	_flock.shape(_form(1.0))
	Sfx.play_at("crow", global_position, 5.0, 0.0)
	var n := 1 + int(_from.distance_to(_to) / 1.9)
	for i in n:
		var k := (i + 0.5) / n
		world.strike(self, _from.lerp(_to, k), 1.25, 0.98 + 0.34 * k, Config.boss_melee_damage * (0.9 if _once(i) else 0.0), _feathers if i % 2 == 0 else Callable())


## Die Kreise überlappen sich: Nur jeder zweite schlägt zu, sonst träfe ein Sturz doppelt.
func _once(i: int) -> bool:
	return i % 2 == 0


func _feathers(at: Vector3) -> void:
	Sfx.play_at("dust", at, 0.0, 0.3)
	ImpactFx.dust(get_parent(), at, Vector3.UP)


func _murder() -> void:
	_state = State.MURDER
	_t = 2.3
	_flock.shape(_form(1.0))
	Sfx.play_at("crow", global_position, 5.0, 0.2)
	for i in 4:
		get_tree().create_timer(0.38 * i).timeout.connect(func() -> void:
			if is_alive() and _state == State.MURDER:
				world.strike(self, player.global_position + player.velocity * Vector3(0.3, 0, 0.3), 1.7, 0.9, Config.boss_melee_damage * 0.8, _feathers))
