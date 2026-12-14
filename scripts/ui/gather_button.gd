## Knopf „Holz hacken“ / „Nahrung sammeln“ / „Stein abbauen“ / „Mitbauen“ an Baustellen (55. Chat) (Wunsch Max, 17. Chat): Sammeln nur noch auf Knopfdruck,
## nicht mehr automatisch beim Stehenbleiben (das unterbrach ständig den Angriff). Während er sammelt: „Aufhören“.
## Taste C. Der Knopf sucht sich einen freien Platz über den anderen Kontext-Knöpfen (Turm, Reise, Tor, Bauen).
extends Button

@export var player: Node3D

const ROWS := [580.0, 680.0, 780.0, 880.0]   # Abstand vom unteren Rand, wie die anderen Kontext-Knöpfe
const NAMES := {"drop": "Material abladen", "build": "Mitbauen", "wood": "Holz hacken", "food": "Nahrung sammeln", "stone": "Stein abbauen"}

var _check_t := 0.0
var _kind := ""


func _ready() -> void:
	add_to_group("touch_blockers")
	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = Vector2(360, 80)
	add_theme_font_size_override("font_size", 24)
	add_theme_stylebox_override("normal", UiStyle.box(Color(0.45, 0.7, 0.4, 0.4), Color(0.7, 0.95, 0.6)))
	add_theme_stylebox_override("pressed", UiStyle.box(Color(0.45, 0.7, 0.4, 0.8), Color.WHITE, 3))
	add_theme_stylebox_override("hover", UiStyle.box(Color(0.45, 0.7, 0.4, 0.5), Color(0.7, 0.95, 0.6), 2, "hover"))
	add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	pressed.connect(_on_pressed)
	visible = false


## Wichtig: Sichtbarkeit nur ändern, wenn nötig – sonst geht ein Fingertipp verloren.
func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t <= 0.0:
		_check_t = 0.15                # die Suche nach Bäumen/Felsen nicht in jedem Bild
		_kind = player.gather_kind() if player.is_alive() and not player.on_tower else ""
	var show: bool = _kind != "" and not get_tree().paused
	if show:
		text = ("Aufhören" if player.gather_on else NAMES.get(_kind, "Sammeln")) + UiStyle.key_hint("C")
		var vp := get_viewport_rect().size
		size = custom_minimum_size
		position = Vector2((vp.x - size.x) / 2.0, vp.y - _free_row(vp))
	if visible != show:
		visible = show


## Erste Zeile, auf der kein anderer Knopf steht.
func _free_row(vp: Vector2) -> float:
	for r in ROWS:
		var taken := false
		for c in get_parent().get_children():
			if c != self and c is Button and c.visible and absf(c.position.y - (vp.y - r)) < 40.0 \
					and absf(c.position.x + c.size.x / 2.0 - vp.x / 2.0) < 200.0:
				taken = true
				break
		if not taken:
			return r
	return ROWS[0]


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("gather") and visible:
		_on_pressed()
		get_viewport().set_input_as_handled()


func _on_pressed() -> void:
	player.toggle_gather()
	_check_t = 0.0
