## Glutsaat (20. Chat): ein Glutsamen am Boden. Kommt ein Gegner nahe, explodiert er (Schaden + Brand).
## Der Glockenschlag zündet alle Samen auf einmal (combat.gd → detonate_seeds). Liegt Config.seeds_life Sekunden.
extends Node3D

var combat: Node
var damage := 10.0
var radius := 1.8
var life := 15.0
var _t := 0.0
var _core: MeshInstance3D
var _gone := false


func _ready() -> void:
	add_to_group("ember_seeds")
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(1.0, 0.4, 0.08)
	_core = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.13 * sqrt(radius / 1.8)
	sm.height = sm.radius * 1.6
	_core.mesh = sm
	_core.material_override = m
	_core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_core.position.y = 0.1
	add_child(_core)


func _process(delta: float) -> void:
	if _gone:
		return
	_t += delta
	_core.scale = Vector3.ONE * (0.85 + 0.25 * sin(_t * 7.0))
	if _t >= life or combat == null or not is_instance_valid(combat):
		queue_free()
		return
	if _t < 0.3:
		return   # kurz scharf machen
	for e in combat.enemies():
		if Vector2(e.global_position.x - global_position.x, e.global_position.z - global_position.z).length() <= 0.7 + e.hit_radius:
			detonate()
			return


func detonate() -> void:
	if _gone:
		return
	_gone = true
	if combat and is_instance_valid(combat):
		combat.seed_burst(global_position, radius, damage)
	queue_free()
