## Das Tor: lässt den Hüter durch, hält Gegner auf. Hat Leben (für Belagerungen in Etappe 7).
extends StaticBody3D

signal broken

var hp := 0.0
var _mat := StandardMaterial3D.new()
var _flash := 0.0
var _doors: Array[MeshInstance3D] = []
var shape: CollisionShape3D        # zerbrochen: Gegner laufen durch (Einbruch ins Lager)
var level := 1                     # 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor, 4 Eisentor (Etappe 10)
var _look: Node3D                  # 48. Chat: 3D-Modell mit Max' Midjourney-Bild (Tor + Schützensteg, je Stufe)

const LEVEL_NAMES := ["", "Wooden Gate", "Plank Gate", "Studded Gate", "Iron Gate"]


func _ready() -> void:
	hp = max_hp()
	add_to_group("gate")
	collision_layer = 16           # Ebene 5: nur Gegner stoßen dagegen
	collision_mask = 0
	shape = CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(6.0, 3.0, 0.6)
	shape.shape = box
	shape.position.y = 1.5
	add_child(shape)
	_mat.albedo_color = Color(0.15, 0.1, 0.07)
	for side in [-1, 1]:   # Flügel am Boden, nur wenn das Tor zerbrochen ist
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.9, 6.3, 0.3)
		d.mesh = bm
		d.material_override = _mat
		d.position = Vector3(side * 1.5, 0.3, 0)
		d.rotation.x = 1.3
		add_child(d)
		_doors.append(d)
	set_level(level)


## Leben des Tors auf seiner Stufe.
func max_hp() -> float:
	var f := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	var m := 1.3 if f and f.has_tech("masonry") else 1.0   # Technik Mauerwerk
	match level:
		2: return Config.gate_health_2 * m
		3: return Config.gate_health_3 * m
		4: return Config.gate_health_4 * m
	return Config.gate_health * m


func level_name(l := -1) -> String:
	return LEVEL_NAMES[clampi(level if l < 0 else l, 1, 4)]


## Neue Stufe (Torverstärkung fertig, oder aus dem Spielstand). Das Tor ist danach heil.
func set_level(l: int) -> void:
	level = clampi(l, 1, 4)
	hp = max_hp()
	_update_look()


## Modell der Stufe (tools/look/modelle_3d.gd: tor, tor_2 … tor_4; zerbrochen ohne Flügel: …_offen).
func _update_look() -> void:
	if _look:
		_look.free()
	var file := "tor" + ("_%d" % level if level > 1 else "")
	_look = LookProp.model("3d/" + file, load("res://assets/look/3d/%s%s.res" % [file, "_offen" if hp <= 0.0 else ""]),
			13.0, Vector2(0.533, 0.808))
	add_child(_look)
	for d in _doors:
		d.visible = hp <= 0.0


## Innen vor dem Tor (dort sammeln sich die Wachen).
func work_spot() -> Vector3:
	return global_position + Vector3(0, 0, 2.5)


func is_intact() -> bool:
	return hp > 0.0


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.has_method("rune_stat") and pl.is_alive() and pl.rune_stat("gate_guard") > 0.0 \
			and pl.global_position.distance_to(global_position) < Config.rune_gate_range:
		amount *= maxf(1.0 - pl.rune_stat("gate_guard"), 0.3)   # Runen „Mauer“, „Torwacht“
	hp = maxf(hp - amount, 0.0)
	_flash = 0.1
	if hp <= 0.0:
		shape.set_deferred("disabled", true)
		_update_look()
		broken.emit()


func repair_full() -> void:
	hp = max_hp()
	shape.set_deferred("disabled", false)
	_update_look()


func _process(delta: float) -> void:
	_flash -= delta   # Treffer: Tor blitzt kurz hell auf
	var m: ShaderMaterial = _look.get_child(0).material_override
	m.set_shader_parameter("tint", Vector3(1.6, 1.3, 1.1) if _flash > 0.0 else Vector3(0.85, 0.85, 0.85))
