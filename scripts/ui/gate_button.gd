## Knopf „Tor verstärken“ (Etappe 10): erscheint, wenn der Held innen am Tor steht.
## Legt eine Baustelle neben dem Tor an – die Träger bringen das Material, die Bauleute verstärken das Tor.
## Stufen: Holztor → Bohlentor → beschlagenes Tor (Feuerpfeile) → Eisentor → Torhaus (zweiter Steg), siehe Defense.GATE_COSTS.
extends Button

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var _bell: Button                  # Sturmglocke (59. Chat): oben in der Mitte, solange belagert wird


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(460, 80)
	add_theme_font_size_override("font_size", 22)
	var col := Color(0.75, 0.55, 0.35)
	add_theme_stylebox_override("normal", UiStyle.box(Color(col, 0.4), Color(col, 0.9)))
	add_theme_stylebox_override("pressed", UiStyle.box(Color(col, 0.8), Color.WHITE, 3))
	add_theme_stylebox_override("hover", UiStyle.box(Color(col, 0.5), Color(col, 1.0), 2, "hover"))
	add_theme_stylebox_override("disabled", UiStyle.box(Color(0.25, 0.25, 0.25, 0.4), Color(0.5, 0.5, 0.5, 0.5)))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pressed.connect(_on_pressed)
	visible = false
	_bell = UiStyle.button("", Color(1, 0.55, 0.35), 22, Vector2(330, 70))
	_bell.add_to_group("touch_blockers")
	_bell.visible = false
	_bell.pressed.connect(func(): fortress.defense.ring_bell(not fortress.defense.bell_on))
	add_sibling.call_deferred(_bell)


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var ring: bool = player.is_alive() and not get_tree().paused and (siege.active or fortress.defense.bell_on)
	if ring:
		_bell.text = "All clear" if fortress.defense.bell_on else "Ring the alarm bell"
		_bell.position = Vector2((get_viewport_rect().size.x - _bell.size.x) / 2.0, maxf(190.0 + UiStyle.safe_top(get_viewport()), get_tree().get_first_node_in_group("hud").top_end + 8.0))
	if _bell.visible != ring:
		_bell.visible = ring
	var show := false
	if player.is_alive() and not get_tree().paused and not siege.active:
		var p: Vector3 = player.global_position
		if absf(p.x) < 3.5 and p.z > -11.5 and p.z < -7.0 and fortress.defense.gatework_site() == null \
				and fortress.defense.gate_level() < fortress.defense.gate_node().MAX_LEVEL:
			show = true
			var to: int = fortress.defense.gate_level() + 1
			var why: String = fortress.defense.gate_upgrade_blocker()
			var g: Node3D = fortress.defense.gate_node()
			if why != "":
				text = why
			else:
				text = "Reinforce gate: %s – %s (%s)" % [g.level_name(to), Defense.GATE_GAIN[to], BuildingData.cost_text(Defense.GATE_COSTS[to])] \
						+ UiStyle.key_hint("T")
			if disabled != (why != ""):
				disabled = why != ""
	if show:
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		position = Vector2((vp.x - size.x) / 2.0, vp.y - 780.0)   # über „Schnellreise“ (lag vorher genau darauf)
	if visible != show:
		visible = show


func _on_pressed() -> void:
	fortress.defense.start_gate_upgrade()
