## Das Tor: lässt den Hüter durch, hält Gegner auf. Hat Leben (für Belagerungen in Etappe 7).
extends StaticBody3D

signal broken

var hp := 0.0
var _mat := StandardMaterial3D.new()
var _flash := 0.0
var _doors: Array[MeshInstance3D] = []
var shape: CollisionShape3D        # zerbrochen: Gegner laufen durch (Einbruch ins Lager)
var level := 1                     # 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor, 4 Eisentor (Etappe 10)
var _bands: Array[MeshInstance3D] = []   # Eisenbänder ab Stufe 3

const LEVEL_NAMES := ["", "Holztor", "Bohlentor", "Beschlagenes Tor", "Eisentor"]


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
	_mat.albedo_color = Color(0.3, 0.2, 0.12)
	for side in [-1, 1]:
		var d := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(2.9, 6.3, 0.3)
		d.mesh = bm
		d.material_override = _mat
		d.position = Vector3(side * 1.5, 3.15, 0)
		add_child(d)
		_doors.append(d)
		# Eisenbänder (sichtbar ab Stufe 3)
		var iron := StandardMaterial3D.new()
		iron.albedo_color = Color(0.32, 0.33, 0.36)
		iron.metallic = 0.6
		for y in [1.2, 3.1, 5.0]:
			for face in [-0.19, 0.19]:   # außen und innen
				var band := MeshInstance3D.new()
				var bb := BoxMesh.new()
				bb.size = Vector3(2.8, 0.28, 0.06)
				band.mesh = bb
				band.material_override = iron
				band.position = Vector3(0, y - 3.15, face)
				d.add_child(band)
				_bands.append(band)
	set_level(level)


## Leben des Tors auf seiner Stufe.
func max_hp() -> float:
	match level:
		2: return Config.gate_health_2
		3: return Config.gate_health_3
		4: return Config.gate_health_4
	return Config.gate_health


func level_name(l := -1) -> String:
	return LEVEL_NAMES[clampi(level if l < 0 else l, 1, 4)]


## Neue Stufe (Torverstärkung fertig, oder aus dem Spielstand). Das Tor ist danach heil.
func set_level(l: int) -> void:
	level = clampi(l, 1, 4)
	hp = max_hp()
	for b in _bands:
		b.visible = level >= 3
		b.scale = Vector3(1, 1.6 if level >= 4 else 1.0, 1)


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
		broken.emit()


func repair_full() -> void:
	hp = max_hp()
	shape.set_deferred("disabled", false)


func _process(delta: float) -> void:
	_flash -= delta
	var broken_look := hp <= 0.0
	var base := Color(0.3, 0.2, 0.12) if level == 1 else (Color(0.4, 0.27, 0.15) if level == 2 else
			(Color(0.34, 0.24, 0.15) if level == 3 else Color(0.28, 0.28, 0.3)))
	_mat.albedo_color = Color(1, 0.8, 0.7) if _flash > 0.0 else \
			(Color(0.15, 0.1, 0.07) if broken_look else base)
	for d in _doors:
		d.rotation.x = 1.3 if broken_look else 0.0   # zerbrochen: Türflügel liegen am Boden
		d.position.y = 0.3 if broken_look else 3.15
