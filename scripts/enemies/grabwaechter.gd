## Grabwächter (24.12.): bewacht das Ankerfeuer auf der letzten Etage der Gruft. Ein Schildträger von fast drei Metern;
## von vorn richtet man kaum etwas aus. Holt er aus, dreht er sich nicht mehr: dann hinter ihn.
extends "res://scripts/enemies/shieldbearer.gd"


func _build() -> void:
	super._build()
	max_hp *= Config.warden_hp
	hit_radius = 1.0
	xp *= 6
	light_shy = false
	hunts_residents = false


func _body() -> void:
	use_figure("schild", 3.2, 1.5, {"idle": "Idle_Shield", "walk": "Walk", "run": "Walk", "attack": "bash", "windup": "bash"})


func _bar_height() -> float:
	return 3.3


func _think(delta: float) -> Vector3:
	var was := _state
	var v := super._think(delta)
	if was == State.WINDUP and _state == State.RECOVER:
		_t = 1.5   # nach dem Schlag steckt der Streitkolben im Boden
	return v


func take_damage(amount: float, from: Node3D = null) -> void:
	if not is_staggered() and _from_front(from):
		amount *= Config.warden_block / Config.shield_block_hero
	super.take_damage(amount, from)
