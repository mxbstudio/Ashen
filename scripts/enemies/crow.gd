## Aschkrähe (18. Chat, Wunsch Max „Lager plündern“): kommt im Schwarm (Config.crow_flock) und fliegt über die Mauer
## zum Lagerplatz, holt sich dort eine Ware und fliegt damit wieder in die Dunkelheit.
## - Eine Vogelscheuche im Dorf (Config.scarecrow_radius) verscheucht sie sofort.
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
var _wings: Array[MeshInstance3D] = []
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
	var black := make_mat(Color(0.06, 0.06, 0.07))
	var body := SphereMesh.new()
	body.radius = 0.2
	body.height = 0.36
	body.radial_segments = 6
	body.rings = 3
	var b := add_mesh(body, black, Vector3(0, 0, 0))
	b.scale = Vector3(0.8, 0.8, 1.5)
	var wing := BoxMesh.new()
	wing.size = Vector3(0.55, 0.03, 0.22)
	for side in [-1, 1]:
		var w := add_mesh(wing, black, Vector3(side * 0.3, 0.02, 0))
		_wings.append(w)
	var ware := BoxMesh.new()
	ware.size = Vector3(0.14, 0.14, 0.14)
	_carry = add_mesh(ware, make_mat(Color(0.75, 0.6, 0.3)), Vector3(0, -0.2, 0.05))
	_carry.visible = false
	add_eyes(0.06, 0.24, 0.06, 0.035)
	model.position.y = 2.6
	# keine Kollision: fliegt über Mauer, Häuser und Fallen hinweg (Treffer gehen über den Abstand)


func _ready() -> void:
	super._ready()
	collision_mask = 0
	_home = global_position
	Sfx.play_at("crow", global_position, 0.0, 0.15)   # 21. Chat


func _bar_height() -> float:
	return 3.2


func take_damage(amount: float, from: Node3D = null) -> void:
	super.take_damage(amount, from)
	if is_alive() and _state != State.OUT:
		_flee()   # getroffen: lieber weg


func _flee() -> void:
	_state = State.OUT


func _think(delta: float) -> Vector3:
	_t += delta
	for i in _wings.size():
		_wings[i].rotation.z = sin(_t * 18.0) * 0.6 * (1 if i == 0 else -1)
	model.position.y = 2.6 + sin(_t * 2.5) * 0.25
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
			model.position.y = 1.2 + sin(_t * 6.0) * 0.15
			if _steal_t <= 0.0:
				if fort.plunder(1) > 0:
					_loot += 1
					_carry.visible = true
					Sfx.play_at("gate", global_position, -16.0)
				_state = State.OUT
			return Vector3.ZERO
		State.OUT:
			var out := Vector3(_home.x, 0, minf(_home.z, -40.0) - 30.0)
			if global_position.z < -75.0:
				if _loot > 0:
					get_tree().call_group("siege", "raider_escaped", self)
				queue_free()
				return Vector3.ZERO
			return (out - global_position).normalized() * speed * 1.1
	return Vector3.ZERO


## Vogelscheuche in der Nähe, oder (mit etwas Glück) im Licht einer Fackel/Feuerstelle im Dorf?
func _scared(fort: Node) -> bool:
	var p := global_position
	if p.z < -14.0:
		return false   # noch draußen vor der Mauer
	for b in fort.buildings:
		if b.kind == "scarecrow" and b.built \
				and Vector2(b.global_position.x - p.x, b.global_position.z - p.z).length() < Config.scarecrow_radius:
			return true
	var src := Lights.fixed_source_at(p)
	if src != null and (src.is_in_group("small_torches") or src.is_in_group("fire_pits") or src.is_in_group("torches")):
		return randf() < Config.crow_light_scare * 0.4
	return false
