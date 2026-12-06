## Knopf „Tor verstärken“ (Etappe 10): erscheint, wenn der Held innen am Tor steht.
## Legt eine Baustelle neben dem Tor an – die Träger bringen das Material, die Bauleute verstärken das Tor.
## 22. Chat: links neben dem Übungsplatz zeigt er „Wehrgang bauen“ (fortress.start_wall_upgrade).
## Stufen: Holztor → Bohlentor → beschlagenes Tor → Eisentor (siehe fortress.GATE_COSTS).
extends Button

@export var player: Node3D
@export var fortress: Node3D
@export var siege: Node

var _wall := false                 # zeigt gerade „Wehrgang bauen“ statt „Tor verstärken“


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(460, 80)
	add_theme_font_size_override("font_size", 22)
	var col := Color(0.75, 0.55, 0.35)
	add_theme_stylebox_override("normal", UiStyle.box(Color(col, 0.4), Color(col, 0.9)))
	add_theme_stylebox_override("pressed", UiStyle.box(Color(col, 0.8), Color.WHITE, 3))
	add_theme_stylebox_override("hover", UiStyle.box(Color(col, 0.5), Color(col, 1.0)))
	add_theme_stylebox_override("disabled", UiStyle.box(Color(0.25, 0.25, 0.25, 0.4), Color(0.5, 0.5, 0.5, 0.5)))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pressed.connect(_on_pressed)
	visible = false


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(_delta: float) -> void:
	var show := false
	_wall = false
	if player.is_alive() and not get_tree().paused and not siege.active:
		var p: Vector3 = player.global_position
		if absf(p.x) < 3.5 and p.z > -11.5 and p.z < -7.0 and fortress.gatework_site() == null \
				and fortress.gate_level() < 4:
			show = true
			var to: int = fortress.gate_level() + 1
			var why: String = fortress.gate_upgrade_blocker()
			var g: Node3D = fortress.gate_node()
			if why != "":
				text = why
			else:
				text = "Tor verstärken: %s (%s)" % [g.level_name(to), fortress.BuildingScript.cost_text(fortress.GATE_COSTS[to])] \
						+ UiStyle.key_hint("T")
			if disabled != (why != ""):
				disabled = why != ""
		# 22. Chat: Wehrgang – links neben dem Übungsplatz an der Mauer
		elif not fortress.wallwalk and fortress.wallwork_site() == null \
				and Vector2(p.x - fortress.WALLWORK_POS.x, p.z - fortress.WALLWORK_POS.z).length() < 2.8:
			show = true
			_wall = true
			var why: String = fortress.wall_upgrade_blocker()
			if why != "":
				text = why
			else:
				text = "Wehrgang bauen (%s)" % fortress.BuildingScript.cost_text(fortress.WALLWORK_COST) + UiStyle.key_hint("T")
			if disabled != (why != ""):
				disabled = why != ""
	if show:
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		position = Vector2((vp.x - size.x) / 2.0, vp.y - 780.0)   # über „Schnellreise“ (lag vorher genau darauf)
	if visible != show:
		visible = show


func _on_pressed() -> void:
	if _wall:
		fortress.start_wall_upgrade()
	else:
		fortress.start_gate_upgrade()
