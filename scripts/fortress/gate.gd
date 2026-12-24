## Das Tor: lässt den Hüter durch, hält Gegner auf. Hat Leben (für Belagerungen in Etappe 7).
extends StaticBody3D

signal broken

var hp := 0.0
var _mat := StandardMaterial3D.new()
var _flash := 0.0
var _doors: Array[MeshInstance3D] = []
var shape: CollisionShape3D        # zerbrochen: Gegner laufen durch (Einbruch ins Lager)
var level := 1                     # 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor (Feuerpfeile), 4 Eisentor, 5 Torhaus (zweiter Steg)
var low := 1.0                     # tiefster Stand (Anteil) in der letzten Belagerung – danach richtet sich der Dorfrat
var _look: Node3D                  # 48. Chat: 3D-Modell mit Max' Midjourney-Bild (Tor + Schützensteg, je Stufe)

const LEVEL_NAMES := ["", "Wooden Gate", "Plank Gate", "Studded Gate", "Iron Gate", "Gatehouse"]
const MAX_LEVEL := 5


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
	match level:
		2: return Config.gate_health_2
		3: return Config.gate_health_3
		4: return Config.gate_health_4
		5: return Config.gate_health_5
	return Config.gate_health


func level_name(l := -1) -> String:
	return LEVEL_NAMES[clampi(level if l < 0 else l, 1, MAX_LEVEL)]


## Neue Stufe (Torverstärkung fertig, oder aus dem Spielstand). Das Tor ist danach heil.
func set_level(l: int) -> void:
	level = clampi(l, 1, MAX_LEVEL)
	hp = max_hp()
	low = 1.0
	_update_look()


## Modell der Stufe (tools/look/modelle_3d.gd: tor, tor_2 … tor_4; zerbrochen ohne Flügel: …_offen).
func _update_look() -> void:
	if _look:
		_look.free()
	var file := "tor" + ("_%d" % mini(level, 4) if level > 1 else "")
	_look = LookProp.model("3d/" + file, load("res://assets/look/3d/%s%s.res" % [file, "_offen" if hp <= 0.0 else ""]),
			13.0, Vector2(0.533, 0.808))
	add_child(_look)
	if level >= 5:
		_look.add_child(_upper_deck())
	for d in _doors:
		d.visible = hp <= 0.0


## Torhaus (19.12., Max: mehr Bogenschützen): zweiter Steg über dem ersten, dunkles Holz mit Brüstung.
## Platzhalter aus Kästen, bis es ein eigenes Bild gibt. Lage wie gate_nest.TOP2 (Weltmaße, Tor steht bei z = −12).
func _upper_deck() -> Node3D:
	var root := Node3D.new()
	var wood := StandardMaterial3D.new()
	wood.albedo_color = Color(0.13, 0.09, 0.06)
	wood.roughness = 0.95
	var parts := [[Vector3(7.2, 0.25, 1.5), Vector3(0, 8.3, -0.6)],     # Bohlen
			[Vector3(7.2, 0.8, 0.12), Vector3(0, 8.85, -1.3)],           # Brüstung vorn
			[Vector3(0.3, 2.0, 0.3), Vector3(-3.4, 7.3, -1.2)], [Vector3(0.3, 2.0, 0.3), Vector3(3.4, 7.3, -1.2)],
			[Vector3(0.3, 2.0, 0.3), Vector3(-3.4, 7.3, 0.0)], [Vector3(0.3, 2.0, 0.3), Vector3(3.4, 7.3, 0.0)]]
	for p in parts:
		var m := MeshInstance3D.new()
		var b := BoxMesh.new()
		b.size = p[0]
		m.mesh = b
		m.position = p[1]
		m.material_override = wood
		root.add_child(m)
	root.top_level = true
	root.position = global_position if is_inside_tree() else Vector3(0, 0, -12)
	return root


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
	low = minf(low, hp / max_hp())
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
