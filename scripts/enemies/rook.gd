## Krähe aus The Rookery (1.1.): schläft, bis der Held nah ist, stürzt sich auf ihn und trägt Licht aus seiner Laterne davon. Solange sie
## lebt, ist sein Lichtkreis kleiner (Gruft.light_factor). Mit der Glut in den Fängen hockt sie irgendwo in der Nähe: Daran findet man sie.
extends "res://scripts/enemies/crow.gd"

enum Doing { CIRCLE, DIVE, CARRY, PERCH }

var _doing := Doing.CIRCLE
var _wait := 0.0
var _nest := Vector3.ZERO
var _ember: MeshInstance3D
var _has := false


func _build() -> void:
	super._build()
	max_hp = Config.hp_rook
	speed = Config.rook_speed
	xp = Config.xp_rook
	_wait = randf_range(0.6, 2.2)
	_ember = Wegmarken.glow(Vector3(0, -0.3, 0.1), Color(1.0, 0.5, 0.18), 1.5, 1.3)
	_ember.visible = false
	add_child(_ember)              # nicht am Modell: Die Glut sieht man auch, wenn die Krähe selbst im Dunkeln sitzt


func _ready() -> void:
	super._ready()
	set_meta("light_kind", 0.0)
	Lights.register(self)


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	return 1.9 if _has and is_alive() else 0.0


func _die() -> void:
	if _has:
		_has = false
		_ember.visible = false
		get_tree().call_group("gruft", "give_back", model.global_position)
	super._die()


func _think(delta: float) -> Vector3:
	_flap(delta)
	_ember.position = model.position + Vector3(0, -0.35, 0)
	if not player_available():
		return Vector3.ZERO
	var to := flat_to_player()
	match _doing:
		Doing.CIRCLE:
			_wait -= delta
			if _wait <= 0.0 and to.length() < 9.0:
				_doing = Doing.DIVE
				Sfx.play_at("crow", global_position, 4.0, 0.15)
			return (Vector3(-to.z, 0, to.x).normalized() + to.normalized() * (to.length() - 5.0) * 0.4) * speed * 0.6
		Doing.DIVE:
			if to.length() < 0.7:
				_snatch()
				return Vector3.ZERO
			return to.normalized() * speed * 1.5
		Doing.CARRY:
			var v := _nest - global_position
			v.y = 0.0
			if v.length() < 0.6:
				_doing = Doing.PERCH
				_state = State.STEAL   # steht rüttelnd in der Luft
				return Vector3.ZERO
			return v.normalized() * speed
	return Vector3.ZERO


## Getroffen bleibt sie: Das Licht gibt sie nur tot wieder her.
func _flee() -> void:
	pass


func _snatch() -> void:
	_has = true
	_doing = Doing.CARRY
	_ember.visible = true
	_nest = get_tree().get_first_node_in_group("gruft").steal(global_position)
	Sfx.play_at("crow", global_position, 4.0, 0.15)
