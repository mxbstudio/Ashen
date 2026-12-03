## Eine Rune liegt am Boden (von einem Gegner fallen gelassen). Leuchtet schwach; der Held hebt sie auf,
## wenn er nah genug kommt. Bleibt im Spielstand (save_game.gd, Gruppe "rune_pickups").
extends Node3D

var rune_id := "asch"
var _label: Label3D
var _t := 0.0


func _ready() -> void:
	add_to_group("rune_pickups")
	var col: Color = RuneData.TIER_COLORS[RuneData.tier(rune_id)]
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.3, 0.12, 0.4)
	m.mesh = bm
	m.material_override = mat
	m.position.y = 0.1
	add_child(m)
	var light := OmniLight3D.new()
	light.light_color = col
	light.light_energy = 0.6
	light.omni_range = 2.0
	light.shadow_enabled = false
	light.position.y = 0.5
	add_child(light)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 26
	_label.outline_size = 8
	_label.modulate = col
	_label.position.y = 0.8
	_label.text = "Rune: " + RuneData.name_of(rune_id)
	add_child(_label)


func _process(delta: float) -> void:
	_t += delta
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null:
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	_label.visible = d < 10.0
	if d < 1.6 and pl.is_alive():
		pl.add_rune(rune_id)
		get_tree().call_group("hud", "toast", "Rune aufgehoben: " + RuneData.name_of(rune_id))
		Sfx.play("pickup", 0.0, 0.0)
		queue_free()
