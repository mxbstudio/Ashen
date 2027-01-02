## Ultimate „Morgengrauen“ (20. Chat): eine echte Lichtquelle um den Helden – taghell für Config.ult_time Sekunden.
## Zählt für Sicht und Logik wie ein Feuer (Gegner darin sichtbar), füllt aber die Laterne nicht. Folgt dem Helden.
extends Node3D

var follow: Node3D
var radius := 10.0
var duration := 5.0
var _t := 0.0
var _omni: OmniLight3D


func _ready() -> void:
	set_meta("light_kind", 3.4)   # Farbe im Dunkelheits-Shader: fahl und stark wie die Laternen der Straße
	Lights.register(self)
	_omni = OmniLight3D.new()     # echtes, fahl-goldenes Licht in der Szene (sonst nur „kein Schwarz“)
	_omni.light_color = Color(1.0, 0.93, 0.78)
	_omni.omni_range = radius * 1.3
	_omni.omni_attenuation = 0.6
	_omni.shadow_enabled = false
	_omni.position.y = 5.0
	add_child(_omni)


func _exit_tree() -> void:
	Lights.unregister(self)


func get_light_radius() -> float:
	var k := clampf(_t / 0.4, 0.0, 1.0) * clampf((duration - _t) / 0.8, 0.0, 1.0)
	return radius * k


func can_refill_at(_pos: Vector3) -> bool:
	return false


func _process(delta: float) -> void:
	_t += delta
	if follow and is_instance_valid(follow):
		global_position = follow.global_position
	var k := get_light_radius() / maxf(radius, 0.01)
	_omni.light_energy = 3.5 * k
	if _t >= duration:
		queue_free()
