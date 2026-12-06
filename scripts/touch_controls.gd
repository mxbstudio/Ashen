## Touch-Steuerung fürs Handy:
## - untere Bildschirmhälfte: Joystick erscheint dort, wo der Daumen aufsetzt
## - rechts unten: großer Dash-Knopf, darüber der Trank-Knopf, links daneben „Leiste“ (Normal → Dauer → Aus)
## Die Eingaben werden als ganz normale "Aktionen" weitergegeben (wie Tasten),
## deshalb funktionieren Touch und Tastatur gleich.
extends Control

const IDLE_ALPHA := 0.35

var _joy_index := -1
var _joy_center := Vector2.ZERO
var _joy_vec := Vector2.ZERO
var _button_touch := {}     # Touch-Nummer -> Aktion ("dash"/"potion")
var _pressed := {"dash": false, "potion": false, "auto": false, "ult": false, "potsel": false}


func _ready() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


## Mittelpunkt der Knöpfe (abhängig von der Bildschirmgröße).
func button_center(action: String) -> Vector2:
	var s := size
	var r := Config.button_radius
	var right := UiStyle.column(s).end.x
	match action:
		"dash":
			return Vector2(right - r - 40, s.y - r - 40)
		"potion":
			return Vector2(right - r - 40 - r * 2.0, s.y - r * 0.7 - 30)
		"potsel":
			# 22. Chat: kleiner Knopf über dem Trank – Sorte wechseln
			return Vector2(right - r - 40 - r * 2.0, s.y - r * 0.7 - 30 - r * 1.25)
		"auto":
			# links neben dem Trank (ohne Trank-Knopf auf dessen Platz)
			var shift := r * 1.6 if actions().has("potion") else 0.0
			return Vector2(right - r - 40 - r * 2.0 - shift, s.y - r * 0.7 - 30)
		"ult":
			# Ultimate „Morgengrauen“ (20. Chat): rechts unter den Zoom-Knöpfen (zoom_buttons.gd) – dort deckt er
			# weder die Skill-Leiste noch den Joystick zu (Max, Handy-Bild #207)
			var ur := button_radius("ult")
			return Vector2(right - 16 - ur, s.y * 0.30 + 84 + 72 + 24 + ur)
	return Vector2.ZERO


## Runde Knöpfe rechts unten (Trank nur, wenn es Tränke gibt).
func actions() -> Array:
	var pl := get_tree().get_first_node_in_group("player") if is_inside_tree() else null
	var out := ["dash", "potion", "auto"] if pl != null and pl.potions_on() else ["dash", "auto"]
	if pl != null and pl.combat.ult_unlocked():
		out.append("ult")
	if pl != null and pl.potions_on() and pl.has_special_potions():
		out.append("potsel")
	return out


var _n_actions := -1
var _check_t := 0.0


## Trank-Knopf erscheint, sobald es einen Alchemisten gibt – dann einmal neu zeichnen.
func _process(delta: float) -> void:
	_check_t -= delta
	if _check_t > 0.0:
		return
	_check_t = 0.5
	var n := actions().size()
	if n != _n_actions:
		if n > _n_actions and _n_actions >= 0 and actions().has("ult"):
			get_tree().call_group("hud", "toast", "Neu: Morgengrauen – runder Knopf rechts unter dem Zoom (Taste U)", 6.0)
		_n_actions = n
		queue_redraw()
	elif actions().has("ult") or actions().has("potion"):
		queue_redraw()   # Abklingzeit bzw. gewählte Trank-Sorte anzeigen


func button_radius(action: String) -> float:
	return Config.button_radius * (1.0 if action == "dash" else (0.6 if action == "ult" else (0.42 if action == "potsel" else 0.7)))


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			_on_touch_down(event.index, event.position)
		else:
			_on_touch_up(event.index)
	elif event is InputEventScreenDrag and event.index == _joy_index:
		_update_joystick(event.position)


## Alle gedrückten Eingaben loslassen (z. B. bevor ein Menü das Spiel pausiert).
func reset() -> void:
	for a in ["dash", "potion", "move_left", "move_right", "move_up", "move_down"]:
		Input.action_release(a)
	_joy_index = -1
	_joy_vec = Vector2.ZERO
	_button_touch.clear()
	_pressed = {"dash": false, "potion": false, "auto": false}
	queue_redraw()


## Liegt die Stelle auf einem Knopf der Oberfläche (Gruppe "touch_blockers")?
func _blocked(pos: Vector2) -> bool:
	for c in get_tree().get_nodes_in_group("touch_blockers"):
		if c.is_visible_in_tree() and c.get_global_rect().has_point(pos):
			return true
	return false


func _on_touch_down(index: int, pos: Vector2) -> void:
	if _blocked(pos):
		return
	for action in actions():
		if pos.distance_to(button_center(action)) <= button_radius(action) * 1.2:
			if action == "ult":
				_fire_ult()
				get_viewport().set_input_as_handled()
				return
			if action == "potsel":
				var pl := get_tree().get_first_node_in_group("player")
				if pl:
					pl.cycle_potion()
				queue_redraw()
				get_viewport().set_input_as_handled()
				return
			if action == "auto":
				toggle_auto()          # Schalter, keine gedrückte Taste
				get_viewport().set_input_as_handled()
				return
			_button_touch[index] = action
			_pressed[action] = true
			Input.action_press(action)
			get_viewport().set_input_as_handled()
			queue_redraw()
			return
	if pos.y > size.y * 0.45 and _joy_index == -1:
		_joy_index = index
		_joy_center = pos
		_joy_vec = Vector2.ZERO
		get_viewport().set_input_as_handled()
		queue_redraw()


## Leiste umschalten (Wunsch Max, 17. Chat): Normal (nur bei Gegnern, wie immer) → Dauer (läuft durchgehend, auch
## ohne Gegner) → Aus (greift nicht an; Auren wirken weiter) → Normal.
func toggle_auto() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl == null or not pl.is_alive():
		return
	var m: String = pl.skill_bar.cycle_mode()
	get_tree().call_group("hud", "toast", {"Normal": "Angriff: normal (nur bei Gegnern)",
			"Dauer": "Angriff: läuft durchgehend", "Aus": "Angriff: aus"}[m])   # 23. Chat: „Leiste“ → „Angriff“
	queue_redraw()


func _fire_ult() -> void:
	var pl := get_tree().get_first_node_in_group("player")
	if pl and pl.is_alive():
		pl.combat.ultimate()
		queue_redraw()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("auto_attack") and not get_tree().paused:
		toggle_auto()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ultimate") and not get_tree().paused:
		_fire_ult()
		get_viewport().set_input_as_handled()


func _on_touch_up(index: int) -> void:
	if _button_touch.has(index):
		var action: String = _button_touch[index]
		_button_touch.erase(index)
		_pressed[action] = false
		Input.action_release(action)
		queue_redraw()
	elif index == _joy_index:
		_joy_index = -1
		_joy_vec = Vector2.ZERO
		_apply_joystick()
		queue_redraw()


func _update_joystick(pos: Vector2) -> void:
	var r := Config.joystick_radius
	var d := pos - _joy_center
	# Zieht man weiter als den Rand, wandert der Joystick mit
	if d.length() > r:
		_joy_center = pos - d.normalized() * r
		d = pos - _joy_center
	_joy_vec = d / r
	_apply_joystick()
	get_viewport().set_input_as_handled()
	queue_redraw()


func _apply_joystick() -> void:
	var v := _joy_vec
	if v.length() < Config.joystick_deadzone:
		v = Vector2.ZERO
	elif not Config.joystick_analog:
		v = v.normalized()   # sofort volle Kraft
	_set_axis("move_right", maxf(v.x, 0.0))
	_set_axis("move_left", maxf(-v.x, 0.0))
	_set_axis("move_down", maxf(v.y, 0.0))
	_set_axis("move_up", maxf(-v.y, 0.0))


func _set_axis(action: String, strength: float) -> void:
	if strength > 0.0:
		Input.action_press(action, strength)
	else:
		Input.action_release(action)


func _draw() -> void:
	var r := Config.joystick_radius
	if _joy_index != -1:
		draw_circle(_joy_center, r, Color(1, 1, 1, 0.12))
		draw_arc(_joy_center, r, 0, TAU, 48, Color(1, 0.8, 0.5, 0.5), 3.0)
		draw_circle(_joy_center + _joy_vec * r, r * 0.42, Color(1, 0.8, 0.5, 0.55))
	else:
		# Hinweis, wo der Joystick ist
		var c := Vector2(UiStyle.column(size).position.x + 40 + r, size.y - 40 - r)
		draw_arc(c, r, 0, TAU, 48, Color(1, 1, 1, 0.12), 2.0)
		draw_circle(c, r * 0.42, Color(1, 1, 1, 0.08))

	var font := get_theme_default_font()
	for action in actions():
		var c := button_center(action)
		var br := button_radius(action)
		var a := 0.75 if _pressed[action] else IDLE_ALPHA
		var col := Color(1, 0.75, 0.4, a) if action == "dash" else Color(0.6, 0.9, 0.6, a)
		var label := "Dash" if action == "dash" else "Trank"
		if action == "potion" or action == "potsel":
			var pp := get_tree().get_first_node_in_group("player")
			if pp and action == "potion":
				label = {"traenke": "Trank", "honigtrank": "Honig", "lichttrank": "Licht", "kampftrank": "Kampf"}[pp.potion_sel]
			elif action == "potsel":
				label = "Wahl"
		if action == "ult":
			var pl := get_tree().get_first_node_in_group("player")
			var cd: float = pl.combat.ult_cooldown_left() if pl else 0.0
			a = 0.35 if cd > 0.0 else 0.7
			col = Color(0.6, 0.6, 0.6, a) if cd > 0.0 else Color(1.0, 0.95, 0.65, a)
			label = "Morgen-\ngrauen" if cd <= 0.0 else "%d s" % ceili(cd)
		if action == "auto":
			var m := _auto_mode()
			a = 0.45 if m == "Aus" else 0.6
			col = {"Normal": Color(0.95, 0.8, 0.45, a), "Dauer": Color(1.0, 0.45, 0.3, a), "Aus": Color(0.6, 0.6, 0.6, a)}[m]
			label = "Angriff\n" + m
		draw_circle(c, br, Color(col, a * 0.5))
		draw_arc(c, br, 0, TAU, 48, col, 3.0)
		var fs := 30 if action == "dash" else (18 if action == "potsel" else 24)
		var ts := font.get_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
		if action == "auto" or (action == "ult" and label.contains("\n")):
			fs = 20 if action == "auto" else 17
			ts = font.get_multiline_string_size(label, HORIZONTAL_ALIGNMENT_CENTER, -1, fs)
			draw_multiline_string(font, c + Vector2(-ts.x / 2.0, -ts.y / 2.0 + fs * 0.85), label,
					HORIZONTAL_ALIGNMENT_CENTER, ts.x, fs, -1, Color(1, 1, 1, 0.85))
		else:
			draw_string(font, c + Vector2(-ts.x / 2.0, ts.y / 4.0), label,
					HORIZONTAL_ALIGNMENT_CENTER, -1, fs, Color(1, 1, 1, 0.85))
		var hint := UiStyle.key_hint({"dash": "Leertaste", "potion": "1", "auto": "V", "ult": "U", "potsel": "2"}[action]).strip_edges()
		if hint != "":
			var hs := font.get_string_size(hint, HORIZONTAL_ALIGNMENT_CENTER, -1, 16)
			var hy := (br + 18.0) if action == "auto" or action == "ult" else (ts.y / 4.0 + 24)
			draw_string(font, c + Vector2(-hs.x / 2.0, hy), hint,
					HORIZONTAL_ALIGNMENT_CENTER, -1, 16, Color(1, 1, 1, 0.5))


func _auto_mode() -> String:
	var pl := get_tree().get_first_node_in_group("player")
	return "Normal" if pl == null else pl.skill_bar.mode_name()


func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		queue_redraw()
