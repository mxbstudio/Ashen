## Zoom (Wunsch Max): Kamera-Breite verstellen – rein- und herauszoomen.
## - Handy: zwei Finger auseinander/zusammen ziehen (Pinch) oder die Knöpfe „+“ / „−“ am rechten Rand
## - PC: Mausrad, Tasten + / − (auch Ziffernblock), Touchpad-Geste
## Der Wert ist Config.camera_width (auch im Werte-Menü) und wird im Browser gemerkt.
extends Control

const MIN_W := 8.0
const MAX_W := 32.0
const STEP := 1.15            # pro Knopfdruck / Mausrad-Raste

@export var touch_controls: Control

var _plus: Button
var _minus: Button
var _touches := {}            # Touch-Nummer -> Position (nur Finger, die nicht auf Knöpfen liegen)
var _pinch := false
var _pinch_dist := 0.0
var _pinch_width := 0.0
var _save_t := -1.0           # Sekunden bis zum Speichern (gesammelt, nicht bei jeder Bewegung)


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	process_mode = Node.PROCESS_MODE_ALWAYS   # auch im Pausenzustand Finger-Loslassen mitbekommen
	_plus = _make_button("+", 1.0 / STEP)
	_minus = _make_button("−", STEP)


func _make_button(label: String, factor: float) -> Button:
	var b := Button.new()
	b.text = label
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(72, 72)
	b.add_theme_font_size_override("font_size", 40)
	var col := Color(0.85, 0.85, 0.85)
	b.add_theme_stylebox_override("normal", UiStyle.box(Color(0, 0, 0, 0.35), Color(col, 0.6), 3))
	b.add_theme_stylebox_override("hover", UiStyle.box(Color(0, 0, 0, 0.45), Color(col, 0.9), 3, "hover"))
	b.add_theme_stylebox_override("pressed", UiStyle.box(Color(col, 0.4), Color.WHITE, 3))
	b.add_theme_stylebox_override("focus", StyleBoxEmpty.new())
	b.add_to_group("touch_blockers")
	b.pressed.connect(func(): zoom_by(factor))
	add_child(b)
	return b


## Breite mit einem Faktor ändern (>1 = weiter weg / herauszoomen).
func zoom_by(factor: float) -> void:
	set_width(Config.camera_width * factor)


func set_width(w: float) -> void:
	w = clampf(w, MIN_W, MAX_W)
	if absf(w - Config.camera_width) < 0.01:
		return
	Config.camera_width = w
	_save_t = 1.0


func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var show: bool = not get_tree().paused and (player == null or not player.has_method("is_alive") or player.is_alive())
	for b in [_plus, _minus]:
		if b.visible != show:   # nur bei Bedarf ändern, sonst geht ein Fingertipp verloren
			b.visible = show
	# rechter Rand, etwas über der Mitte (über dem Joystick-Bereich)
	var right := UiStyle.column(size).end.x
	_plus.size = _plus.custom_minimum_size
	_minus.size = _minus.custom_minimum_size
	_plus.position = Vector2(right - 72 - 16, size.y * 0.30)
	_minus.position = Vector2(right - 72 - 16, size.y * 0.30 + 84)
	_plus.disabled = Config.camera_width <= MIN_W + 0.01
	_minus.disabled = Config.camera_width >= MAX_W - 0.01
	if _save_t > 0.0:
		_save_t -= delta
		if _save_t <= 0.0:
			Config.save_settings({"sfx": Sfx.volume_db})


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			if get_tree().paused or _blocked(event.position):
				return
			_touches[event.index] = event.position
			if _touches.size() == 2:
				_pinch_dist = _finger_dist()   # erst wenn sich die Finger bewegen, wird gezoomt
		else:
			_touches.erase(event.index)
			if _touches.size() < 2:
				_pinch = false
	elif event is InputEventScreenDrag and _touches.has(event.index):
		_touches[event.index] = event.position
		if not _pinch and _touches.size() == 2 and absf(_finger_dist() - _pinch_dist) > 40.0:
			_start_pinch()
		if _pinch:
			var d := _finger_dist()
			if d > 10.0 and _pinch_dist > 10.0:
				set_width(_pinch_width * _pinch_dist / d)   # Finger auseinander = näher heran
			get_viewport().set_input_as_handled()
	elif event is InputEventMagnifyGesture and not get_tree().paused:
		zoom_by(1.0 / event.factor)
		get_viewport().set_input_as_handled()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			zoom_by(1.0 / STEP)
			get_viewport().set_input_as_handled()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			zoom_by(STEP)
			get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed:
		match event.keycode:
			KEY_PLUS, KEY_KP_ADD, KEY_EQUAL:
				zoom_by(1.0 / STEP)
				get_viewport().set_input_as_handled()
			KEY_MINUS, KEY_KP_SUBTRACT:
				zoom_by(STEP)
				get_viewport().set_input_as_handled()


func _start_pinch() -> void:
	_pinch = true
	_pinch_dist = _finger_dist()
	_pinch_width = Config.camera_width
	if touch_controls and touch_controls.has_method("reset"):
		touch_controls.reset()   # erster Finger war evtl. der Joystick – Held bleibt stehen


func _finger_dist() -> float:
	var p: Array = _touches.values()
	return (p[0] as Vector2).distance_to(p[1]) if p.size() >= 2 else 0.0


## Liegt die Stelle auf einem Knopf der Oberfläche (oder auf Dash/Trank)?
func _blocked(pos: Vector2) -> bool:
	if touch_controls and touch_controls.has_method("button_center"):
		for action in touch_controls.actions():
			if pos.distance_to(touch_controls.button_center(action)) <= touch_controls.button_radius(action) * 1.2:
				return true
	for c in get_tree().get_nodes_in_group("touch_blockers"):
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false
