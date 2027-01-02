## The Grave Warden (24.12.): bewacht das Portal auf der letzten Etage von The Ossuary. Ein Schildträger von fast drei Metern;
## von vorn richtet man kaum etwas aus. Holt er aus, dreht er sich nicht mehr: dann hinter ihn.
## Hinter dem Portal steht er noch einmal auf (again): schneller, er rammt den Schild in den Boden und ruft Marschierer aus der Reihe.
extends "res://scripts/enemies/shieldbearer.gd"

var boss_name := "The Grave Warden"
var tier := 0                      # wie boss.gd: für Balken und Beute
var mini := 1
var again := false
var world: Monsterwelt
var _ram := 4.0                    # s bis zum nächsten Rammen
var _calls := 2


func _build() -> void:
	super._build()
	max_hp *= Config.warden_hp
	hit_radius = 1.0
	xp *= 6
	light_shy = false
	hunts_residents = false
	if again:
		max_hp *= Config.warden_again
		speed *= 1.3


func is_engaged() -> bool:
	return again and is_alive()


func _body() -> void:
	use_figure("schild", 3.2, 1.5, {"idle": "Idle_Shield", "walk": "Walk", "run": "Walk", "attack": "bash", "windup": "bash"})


func _bar_height() -> float:
	return 3.3


func _think(delta: float) -> Vector3:
	if again:
		_ram -= delta
		if hp < max_hp * 0.33 * _calls:
			_calls -= 1
			Sfx.play_at("toll", global_position, 2.0, 0.0)
			world.step_out(3, preload("res://scripts/enemies/crawler.gd"))
		if _ram <= 0.0 and _state == State.WALK and flat_to_player().length() < 5.0:
			_ram = Config.warden_ram_every
			_state = State.RECOVER
			_t = 3.1               # so lange steckt der Schild im Boden: jetzt hinter ihn
			pose("windup", 1.1)
			world.strike(self, global_position, Config.warden_ram_reach, 1.1, Config.boss_melee_damage, func(at: Vector3) -> void:
				Sfx.play_at("slam", at, 2.0)
				AshFx.wave(get_parent(), at, Config.warden_ram_reach)
				get_tree().call_group("camera", "impact", 0.5))
	var was := _state
	var v := super._think(delta)
	if was == State.WINDUP and _state == State.RECOVER:
		_t = 1.5   # nach dem Schlag steckt der Streitkolben im Boden
	return v


func take_damage(amount: float, from: Node3D = null) -> void:
	if not is_staggered() and _from_front(from):
		amount *= Config.warden_block / Config.shield_block_hero
	super.take_damage(amount, from)
