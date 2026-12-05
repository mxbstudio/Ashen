## Runenstein draußen vor der Mauer (Wunsch Max, zehnter Chat). 1,5 s daneben stehen → der Held nimmt die Rune.
## - normale Steine geben eine zufällige häufige oder mittlere Rune
## - verborgene Steine tragen immer dieselbe verborgene Rune; ihr Zeichen ist nur unter einer Bedingung zu sehen
##   (Wahn 25/50/75, Laterne voll oder leer, siehe RuneData.can_see) – sonst ist der Stein „stumm“
## Geleert leuchtet ein Stein nach Config.runestone_recharge_days Tagen wieder (damit es nach einer Woche weitergeht).
extends Node3D

## [Position, verborgene Rune oder ""]
const SPOTS := [
	[Vector3(-8, 0, -18), "sonne"],
	[Vector3(11, 0, -31), ""],
	[Vector3(-21, 0, -23), "fluester"],
	[Vector3(-17, 0, -37), ""],
	[Vector3(20, 0, -60), "riss"],
	[Vector3(6, 0, -65), ""],
	[Vector3(-17, 0, -64), "leere"],
	[Vector3(25, 0, -87), "finster"],
	# 21. Chat: größere Karte – hinten angehängt (Reihenfolge im Spielstand)
	[Vector3(-41, 0, -50), ""],
	[Vector3(41, 0, -62), ""],
	[Vector3(2, 0, -112), ""],
]

var hidden_rune := ""
var ready_day := 0                 # ab diesem Tag trägt der Stein (wieder) eine Rune; 0 = von Anfang an
var _t := 0.0
var _glow: OmniLight3D
var _glyph_mat := StandardMaterial3D.new()
var _label: Label3D
var _seen := false


func _ready() -> void:
	add_to_group("rune_stones")
	var stone := StandardMaterial3D.new()
	stone.albedo_color = Color(0.3, 0.3, 0.32)
	var m := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.9, 1.9, 0.45)
	m.mesh = bm
	m.material_override = stone
	m.position.y = 0.95
	m.rotation.z = 0.06
	add_child(m)
	_glyph_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	var g := MeshInstance3D.new()
	var gm := BoxMesh.new()
	gm.size = Vector3(0.12, 0.9, 0.5)
	g.mesh = gm
	g.material_override = _glyph_mat
	g.position.y = 1.1
	add_child(g)
	var g2 := MeshInstance3D.new()
	var gm2 := BoxMesh.new()
	gm2.size = Vector3(0.5, 0.1, 0.5)
	g2.mesh = gm2
	g2.material_override = _glyph_mat
	g2.position.y = 1.3
	g2.rotation.z = 0.6
	add_child(g2)
	_glow = OmniLight3D.new()
	_glow.light_energy = 0.7
	_glow.omni_range = 3.0
	_glow.shadow_enabled = false
	_glow.position = Vector3(0, 1.3, 0.6)
	add_child(_glow)
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.9, 2.0, 0.45)
	shape.shape = box
	shape.position.y = 1.0
	body.add_child(shape)
	add_child(body)
	_label = Label3D.new()
	_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_label.fixed_size = true
	_label.pixel_size = 0.0009
	_label.font_size = 28
	_label.outline_size = 8
	_label.position.y = 2.5
	add_child(_label)
	_update_look(false)


func charged() -> bool:
	var f := get_tree().get_first_node_in_group("fortress") if is_inside_tree() else null
	return f == null or int(f.day) >= ready_day


func _update_look(seen: bool) -> void:
	var on := charged() and (hidden_rune == "" or seen)
	var col: Color = RuneData.TIER_COLORS[4 if hidden_rune != "" else 2]
	_glow.visible = on
	_glow.light_color = col
	_glyph_mat.albedo_color = col if on else Color(0.2, 0.2, 0.22)
	if not charged():
		_label.text = "Runenstein (erloschen)"
		_label.modulate = Color(0.6, 0.6, 0.6, 0.8)
	elif hidden_rune != "" and not seen:
		_label.text = "Stummer Runenstein"
		_label.modulate = Color(0.6, 0.6, 0.7, 0.8)
	elif hidden_rune != "":
		_label.text = "Runenstein: " + RuneData.name_of(hidden_rune)
		_label.modulate = col
	else:
		_label.text = "Runenstein"
		_label.modulate = col


func _process(delta: float) -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null or not pl.has_method("add_rune"):
		return
	var d := Vector2(pl.global_position.x - global_position.x, pl.global_position.z - global_position.z).length()
	_label.visible = d < 12.0
	if d > 14.0:
		return
	var seen := hidden_rune == "" or RuneData.can_see(hidden_rune, pl)
	if seen != _seen or Engine.get_process_frames() % 30 == 0:
		_seen = seen
		_update_look(seen)
	if not charged() or not seen:
		_t = 0.0
		return
	_glow.light_energy = 0.7 + 0.3 * sin(Time.get_ticks_msec() / 260.0)
	if d < 2.2 and pl.is_alive():
		_t += delta
		_label.text = "Runenstein … %d %%" % int(minf(_t / Config.runestone_time, 1.0) * 100)
		if _t >= Config.runestone_time:
			_t = 0.0
			var id := hidden_rune
			if id == "":
				id = RuneData.random_of_tier(2 if randf() < 0.3 else 1)
			else:
				get_tree().call_group("hud", "whisper", "… du hast es gesehen … nun gehört es dir …")
			pl.add_rune(id, "einem Runenstein")
			var f := get_tree().get_first_node_in_group("fortress")
			ready_day = (int(f.day) if f else 0) + Config.runestone_recharge_days
			_update_look(seen)
	elif _t > 0.0:
		_t = 0.0
		_update_look(seen)
