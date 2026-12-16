## Schildträger (18. Chat): kämpft wie ein Verlorener (holt sichtbar aus), trägt aber einen großen Schild nach vorn.
## Pfeile und Speerstiche von vorn machen nur einen Bruchteil, Schläge des Helden von vorn die Hälfte. Von der Seite
## oder von hinten trifft alles voll – und erschüttert (Glockenschlag) hält er den Schild nicht hoch.
## Er geht vorn in seiner Gruppe und fängt so die Pfeile vom Turm ab.
extends "res://scripts/enemies/lost.gd"

func _build() -> void:
	super._build()
	is_lost = false   # lässt keinen Talisman fallen
	max_hp = Config.hp_shield
	speed = Config.shield_speed
	hit_radius = 0.8
	gate_dps = Config.gate_dps_shield
	xp = Config.xp_shield
	hunt_damage = Config.shield_damage


## 16.12.: gefallener Wächter (Waldläufer-Gewand) mit einer Tür als Schild in der linken Hand.
func _body() -> void:
	use_figure("ranger", 0.7, {"spine_03": Vector3(1.15, 1.0, 1.1)}, 1.05,
			{"idle": "Idle_Shield", "walk": "Walk", "run": "Walk", "attack": "Shield_OneShot", "windup": "Shield_OneShot"})
	var board := BoxMesh.new()
	board.size = Vector3(1.0, 0.7, 0.07)
	var b := MeshInstance3D.new()
	b.mesh = board
	b.material_override = make_mat(Color(0.3, 0.23, 0.16))
	b.position = Vector3(-0.1, 0.05, 0.0)
	b.rotation.y = PI / 2.0
	var band := BoxMesh.new()   # zwei Eisenbänder quer
	band.size = Vector3(0.07, 0.74, 0.09)
	var iron := make_mat(Color(0.3, 0.3, 0.33))
	for x in [-0.3, 0.3]:
		var r := MeshInstance3D.new()
		r.mesh = band
		r.material_override = iron
		r.position.x = x
		b.add_child(r)
	_fig.attach("hand_l", b)


func _bar_height() -> float:
	return 2.4


## Kommt der Treffer von vorn? Ohne bekannten Schützen: von der Mauer her (Turm, Tor).
func _from_front(from: Node3D) -> bool:
	var fwd := Vector3(sin(model.rotation.y), 0, cos(model.rotation.y))
	var dir := Vector3(0, 0, 1)   # die Mauer liegt in +z
	if from != null and is_instance_valid(from):
		dir = from.global_position - global_position
		dir.y = 0
		if dir.length() < 0.05:
			return false
		dir = dir.normalized()
	return fwd.dot(dir) > 0.35


func take_damage(amount: float, from: Node3D = null) -> void:
	if is_alive() and not is_converted() and not is_staggered() and _from_front(from):
		var hero := from != null and is_instance_valid(from) and from.is_in_group("player")
		amount *= Config.shield_block_hero if hero else Config.shield_block_ranged
		if randf() < 0.5:
			Sfx.play_at("gate", global_position, -14.0)   # klong
	super.take_damage(amount, from)
