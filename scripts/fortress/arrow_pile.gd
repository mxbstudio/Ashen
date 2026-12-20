## Pfeilhaufen (Wunsch Max, neunter Chat): verschossene Pfeile, die liegen geblieben sind.
## Bei Tag in der Arbeitszeit holen freie Bewohner sie und bringen sie zum Lagerplatz zurück.
## Für die Träger sieht er aus wie ein Gebäude mit Ware zum Abholen (output / reserved / output_free).
extends Node3D

var output := {"pfeile": 0.0}
var reserved := {}
var workers: Array = []            # keiner arbeitet hier (für fortress.transport._find_carrier)
var _sticks: Array = []
var _label: Label3D
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	add_to_group("arrow_piles")
	_rng.seed = hash(Vector2i(roundi(global_position.x * 10), roundi(global_position.z * 10)))
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.62, 0.5, 0.33)
	for i in 8:
		var m := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3(0.04, 0.04, 0.7)
		m.mesh = box
		m.material_override = mat
		m.position = Vector3(_rng.randf_range(-0.7, 0.7), 0.18, _rng.randf_range(-0.7, 0.7))
		m.rotation = Vector3(_rng.randf_range(-1.2, -0.6), _rng.randf() * TAU, 0)
		m.visible = false
		add_child(m)
		_sticks.append(m)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.font_size = 40
	_label.pixel_size = 0.006
	_label.outline_size = 8
	_label.position.y = 0.9
	_label.modulate = Color(1, 0.9, 0.7)
	_label.no_depth_test = true
	add_child(_label)
	update_label()


func add(n: float) -> void:
	output["pfeile"] = output.get("pfeile", 0.0) + n
	update_label()


func output_free(g: String) -> float:
	return output.get(g, 0.0) - reserved.get(g, 0.0)


func output_cap() -> float:
	return 9999.0


func drop_spot(rng: RandomNumberGenerator) -> Vector3:
	return global_position + Vector3(rng.randf_range(-0.4, 0.4), 0, rng.randf_range(-0.4, 0.4))


## Anzeige: ein paar Pfeile im Boden + Zahl. Leer (und keiner unterwegs) -> verschwindet.
func update_label() -> void:
	var n: float = output.get("pfeile", 0.0)
	if n < 1.0 and reserved.get("pfeile", 0.0) <= 0.0:
		queue_free()
		return
	var shown := clampi(ceili(n / 4.0), 1, _sticks.size()) if n >= 1.0 else 0
	for i in _sticks.size():
		_sticks[i].visible = i < shown
	_label.text = "%d arrows" % int(n) if n >= 1.0 else ""
