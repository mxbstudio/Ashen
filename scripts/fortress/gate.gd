## Das Tor: lässt den Hüter durch, hält Gegner auf. Hat Leben (für Belagerungen in Etappe 7).
extends StaticBody3D

signal broken
signal blocked(amount: float)      # der Basalt hat etwas abgefangen

var hp := 0.0
var _mat: ShaderMaterial
var _flash := 0.0
var shape: CollisionShape3D        # zerbrochen: Gegner laufen durch (Einbruch ins Lager)
var level := 1                     # 1 Holztor, 2 Bohlentor, 3 beschlagenes Tor (Feuerpfeile), 4 Eisentor, 5 Torhaus (zweiter Steg)
var brace := 0.0                   # First Night: tiefer als dieser Anteil fällt es nicht
var low := 1.0                     # tiefster Stand (Anteil) in der letzten Belagerung – danach richtet sich der Dorfrat
var shell := 0.0                   # Basalt aus dem Dorffeuer (hearth_runes.gd): fängt Schläge ab, bis er bricht
var _look: Node3D                  # Tor + Schützensteg, je Stufe ein Modell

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


## Modell der Stufe (tools/look/aschenbau.gd: tor, zerbrochen tor_offen). Eigenes Material, damit Treffer aufblitzen.
func _update_look() -> void:
	if _look:
		_look.free()
	_look = LookProp.building(("tor" if hp > 0.0 else "tor_offen") + ("_%d" % level if level > 1 else ""))
	var mi: MeshInstance3D = _look.get_child(0)
	_mat = mi.material_override.duplicate()
	mi.material_override = _mat
	add_child(_look)


## Innen vor dem Tor (dort sammeln sich die Wachen).
func work_spot() -> Vector3:
	return global_position + Vector3(0, 0, 2.5)


func is_intact() -> bool:
	return hp > 0.0


func take_damage(amount: float) -> void:
	if hp <= 0.0:
		return
	_flash = 0.1
	var held := minf(shell, amount)
	shell -= held
	amount -= held
	if held > 0.0:
		blocked.emit(held)
	hp = maxf(hp - amount, brace * max_hp())
	low = minf(low, hp / max_hp())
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
	_mat.set_shader_parameter("flash", 0.12 if _flash > 0.0 else 0.0)
