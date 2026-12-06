## Sturmleiter (18. Chat, Max: „passt alles“): zwei geduckte Träger schleppen eine Leiter an eine Stelle der Mauer
## (nicht ans Tor). Dort richten sie sie auf (Config.ladder_raise s) – danach klettern nacheinander
## Config.ladder_climbers Kriecher hinüber ins Dorf. Sie jagen dort wache Bewohner und plündern den Lagerplatz und
## klettern mit der Beute über die Leiter wieder hinaus. Wer die Leiter (oder die Träger) vorher erschlägt, stoppt das.
## Leiter und Träger sind ein einziger Gegner (spart Leistung); die Leiter steht deutlich sichtbar an der Mauer.
extends EnemyBase

enum State { CARRY, RAISE, CLIMB }

var spot_x := 15.0                 # hier an die Mauer (vom Belagerungs-Skript gesetzt)
var _state := State.CARRY
var _t := 0.0
var _climbed := 0
var _ladder: Node3D
var _carriers: Array[MeshInstance3D] = []
var _rung_mat: StandardMaterial3D

const WALL_OUTER_Z := -13.6        # Außenseite der Mauer (world.gd: WALL_Z − WALL_THICK/2)


func _build() -> void:
	max_hp = Config.hp_ladder
	speed = Config.ladder_speed
	hit_radius = 0.7
	gate_dps = 0.0
	xp = Config.xp_ladder
	hunts_residents = false
	hunt_damage = 4.0
	var skin := make_mat(Color(0.16, 0.14, 0.15))
	var body := CapsuleMesh.new()
	body.radius = 0.3
	body.height = 1.1
	body.radial_segments = 8
	body.rings = 2
	for side in [-1, 1]:
		var c := add_mesh(body, skin, Vector3(side * 0.45, 0.65, side * 0.9))
		c.rotation.x = 0.4
		_carriers.append(c)
	# Leiter: zwei Holme und Sprossen, flach getragen
	_ladder = Node3D.new()
	model.add_child(_ladder)
	_ladder.position = Vector3(0, 1.1, 0)
	var wood := make_mat(Color(0.4, 0.29, 0.16))
	var rail := BoxMesh.new()
	rail.size = Vector3(0.1, 0.1, 6.0)
	for sx in [-0.35, 0.35]:
		add_mesh(rail, wood, Vector3(sx, 0, 0), _ladder)
	var rung := BoxMesh.new()
	rung.size = Vector3(0.7, 0.06, 0.06)
	for i in 9:
		add_mesh(rung, wood, Vector3(0, 0, -2.6 + i * 0.65), _ladder)
	add_eyes(1.15, 1.2, 0.09, 0.045)
	add_collision(0.6, 1.2)


func _bar_height() -> float:
	return 2.0 if _state == State.CARRY else 3.0


## Sie lassen sich vom Helden nicht ablenken (die Leiter muss an die Mauer).
func _in_siege_mode() -> bool:
	return siege_gate != null and is_instance_valid(siege_gate) and siege_gate.is_intact()


func _siege_think(delta: float) -> Vector3:
	match _state:
		State.CARRY:
			var target := Vector3(spot_x, 0, WALL_OUTER_Z - 1.0)
			var v := target - global_position
			v.y = 0
			if v.length() > 0.6:
				return v.normalized() * speed
			_state = State.RAISE
			_t = 0.0
			model.rotation.y = 0.0   # zur Mauer
			get_tree().call_group("hud", "toast", "Eine Sturmleiter an der Mauer!", 4.0)
			Sfx.play_at("ladder", global_position, 0.0)   # 25. Chat (vorher Holz-Schlag)
		State.RAISE:
			_t += delta
			var k := clampf(_t / Config.ladder_raise, 0.0, 1.0)
			# langsam aufrichten, bis sie schräg an der Mauer lehnt
			_ladder.rotation.x = -lerpf(0.0, 1.25, k)
			_ladder.position = Vector3(0, 1.1 + k * 2.6, lerpf(0.0, 0.2, k))
			for c in _carriers:
				c.rotation.x = 0.4 + sin(_t * 6.0) * 0.1
			if k >= 1.0:
				_state = State.CLIMB
				_t = Config.ladder_climb_interval * 0.5
		State.CLIMB:
			_t -= delta
			if _t <= 0.0 and _climbed < Config.ladder_climbers:
				var siege := get_tree().get_first_node_in_group("siege")
				if siege and siege.ladder_climb(self, Vector3(spot_x, 0, -9.6), Vector3(spot_x, 0, -10.2)):
					_climbed += 1
					_t = Config.ladder_climb_interval
				else:
					_t = 1.0   # kein Platz (zu viele Gegner): gleich nochmal
	return Vector3.ZERO


## Außerhalb einer Belagerung (oder das Tor ist gefallen): wie ein schwacher Kriecher auf den Helden los.
func _think(_delta: float) -> Vector3:
	if _state != State.CARRY or not player_available():
		return Vector3.ZERO
	return flat_to_player().normalized() * speed


func _raid_think(delta: float) -> Vector3:
	if _state == State.CARRY:
		return super._raid_think(delta)
	return _siege_think(delta)   # steht die Leiter schon (oder wird aufgerichtet): weitermachen
