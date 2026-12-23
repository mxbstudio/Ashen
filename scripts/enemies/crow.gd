## Aschkrähe (18. Chat, Wunsch Max „Lager plündern“): kommt im Schwarm (Config.crow_flock) und fliegt über die Mauer
## zum Lagerplatz, holt sich dort eine Ware und fliegt damit wieder in die Dunkelheit.
## - Fackeln und Feuerstellen im Dorf (nicht das große Feuer) verscheuchen sie mit etwas Glück (Config.crow_light_scare je s).
## - Getroffen fliegt sie davon (ohne Beute). Schützen auf dem Turm und der Held können sie abschießen.
## Leistung: kein Kollisionskörper, keine Wegsuche; nachgesehen wird nur alle 0,4 s.
extends EnemyBase

enum State { IN, STEAL, OUT }

var _state := State.IN
var _t := 0.0
var _check := 0.0
var _steal_t := 0.0
var _home := Vector3.ZERO          # hierhin fliegt sie zurück (wo sie herkam)
var _offset := Vector3.ZERO        # jede Krähe des Schwarms etwas versetzt
var _wings := []                   # je Seite [Arm, Hand]
var _beat := 0.0                   # Stelle im Flügelschlag
var _glide := 0.0                  # 1 = segelt
var _carry: MeshInstance3D


func _build() -> void:
	max_hp = Config.hp_crow
	speed = Config.crow_speed
	hit_radius = 0.45
	xp = Config.xp_crow
	flying = true
	light_shy = false        # Licht prüft sie selbst (siehe oben)
	hunts_residents = false
	hunt_damage = 0.0
	_t = randf() * 10.0
	_offset = Vector3(randf_range(-1.2, 1.2), 0, randf_range(-1.2, 1.2))
	# 23.12.: zerrupfter Aaskörper aus Formeln; Flügel aus Arm und Hand (rechts gespiegelt), die Hand schlägt nach
	rim = false
	var body := add_part("kraehe", Vector3.ZERO)
	for side in [-1, 1]:
		var arm := add_part("kraehe_arm", Vector3(side * 0.07, 0.05, 0.06))
		arm.scale.x = side
		_wings.append([arm, add_part("kraehe_hand", Vector3(0.4, 0, 0.02), arm)])
	_carry = add_part("kraehe_sack", Vector3(0, -0.28, 0.0), body)   # am Leib: enemy_sight schaltet nur die obersten Teile
	_carry.visible = false
	add_eyes(0.11, 0.4, 0.05, 0.02)
	model.position.y = 2.6
	# keine Kollision: fliegt über Mauer, Häuser und Fallen hinweg (Treffer gehen über den Abstand)


func _ready() -> void:
	super._ready()
	collision_mask = 0
	_home = global_position
	Sfx.play_at("crow", global_position, 0.0, 0.15)   # 21. Chat


func _bar_height() -> float:
	return 3.2


func _chest() -> Vector3:   # blutet dort, wo sie fliegt
	return model.global_position


func take_damage(amount: float, from: Node3D = null) -> void:
	super.take_damage(amount, from)
	if is_alive() and _state != State.OUT:
		_flee()   # getroffen: lieber weg


func _flee() -> void:
	_state = State.OUT


## 33. Chat: am Tag fliegen Krähen davon.
func _calm_think(delta: float) -> Vector3:
	_flee()
	return _think(delta)


## Flügelschlag: Abschlag schnell und gestreckt, Aufschlag mit angewinkelter Hand, dazwischen kurzes Segeln. Beim
## Stehlen rüttelt sie tief und aufgerichtet über dem Lager, die Fänge voran.
func _flap(delta: float) -> void:
	_t += delta
	var steal := _state == State.STEAL
	_glide = move_toward(_glide, 1.0 if not steal and sin(_t * 1.3) > 0.55 else 0.0, delta * 4.0)
	_beat += delta * (17.0 if steal else 12.0) * (1.0 - 0.85 * _glide)
	var swing := sin(_beat + 0.45 * sin(_beat)) * (1.0 - 0.9 * _glide)
	var bend := (0.25 + 0.6 * cos(_beat + 0.3)) * (1.0 - _glide)
	for i in 2:
		var s := -1.0 if i == 0 else 1.0
		_wings[i][0].rotation = Vector3(0.18 * swing, s * 0.25 * bend, s * (0.2 + 0.72 * swing))
		_wings[i][1].rotation = Vector3(0, 0.35 * maxf(bend, 0.0), -0.12 - 0.75 * bend)
	var k := 1.0 - exp(-5.0 * delta)
	model.position.y = lerpf(model.position.y, (1.2 if steal else 2.6 + sin(_t * 1.7) * 0.25) - 0.07 * swing, k * 2.0)
	model.rotation.x = lerp_angle(model.rotation.x, -0.75 if steal else 0.12 + 0.12 * _glide, k)
	model.rotation.z = sin(_t * 1.1) * 0.22 * (0.4 + _glide)


func _think(delta: float) -> Vector3:
	_flap(delta)
	var fort := get_tree().get_first_node_in_group("fortress")
	if fort == null:
		return Vector3.ZERO
	_check -= delta
	match _state:
		State.IN:
			if _check <= 0.0:
				_check = 0.4
				if _scared(fort):
					_flee()
					return Vector3.ZERO
			var v: Vector3 = fort.stockpile.global_position + _offset - global_position
			v.y = 0
			if v.length() < 0.8:
				Sfx.play_at("crow", global_position, 0.0, 0.15)   # 21. Chat: krächzt beim Landen im Dorf
				_state = State.STEAL
				_steal_t = 1.2
				return Vector3.ZERO
			return v.normalized() * speed
		State.STEAL:
			_steal_t -= delta
			if _steal_t <= 0.0:
				if fort.plunder(1) > 0:
					_loot += 1
					_carry.visible = true
					Sfx.play_at("gate", global_position, -16.0)
				_state = State.OUT
			return Vector3.ZERO
		State.OUT:
			var out := Vector3(_home.x, 0, minf(_home.z, -45.0) - 35.0)   # hinter der Grenze unten, sonst kreist sie ewig davor
			if global_position.z < -75.0:
				if _loot > 0:
					get_tree().call_group("siege", "raider_escaped", self)
				queue_free()
				return Vector3.ZERO
			return (out - global_position).normalized() * speed * 1.1
	return Vector3.ZERO


## (Mit etwas Glück) im Licht einer Fackel/Feuerstelle im Dorf?
func _scared(_fort: Node) -> bool:
	var p := global_position
	if p.z < -14.0:
		return false   # noch draußen vor der Mauer
	var src := Lights.fixed_source_at(p)
	if src != null and src.get_script() == preload("res://scripts/fire.gd"):
		return randf() < Config.crow_light_scare * 0.4
	return false
