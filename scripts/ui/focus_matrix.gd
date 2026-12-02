## Fokus-Matrix (Wunsch Max, 2.12.): ein Netz mit 5 Achsen (Baustellen, Holz, Nahrung, Handwerk, Verteidigung).
## Auf jeder Achse sitzt ein Punkt: Mitte = egal, außen = sehr wichtig. Ziehen irgendwo im Netz verschiebt den Punkt
## der Achse, die dem Finger am nächsten liegt. Doppeltipp = alles zurück in die Mitte (ausgewogen).
## Es zählt nur das Verhältnis – darunter steht, wie sich das aufteilt.
extends Control

signal changed

var fortress: Node3D
var _axis := -1                    # gerade gezogene Achse
var _last_tap := -10.0
var _last_tap_pos := Vector2.ZERO


func _ready() -> void:
	custom_minimum_size = Vector2(0, 540)
	mouse_filter = Control.MOUSE_FILTER_STOP


func _center() -> Vector2:
	return Vector2(size.x / 2.0, 270)


func _radius() -> float:
	return minf(size.x / 2.0 - 120.0, 205.0)


func _dir(i: int) -> Vector2:
	var a: float = -PI / 2.0 + TAU * i / fortress.FOCUS_KEYS.size()
	return Vector2(cos(a), sin(a))


func _draw() -> void:
	if fortress == null:
		return
	var c := _center()
	var r := _radius()
	var keys: Array = fortress.FOCUS_KEYS
	var n := keys.size()
	draw_circle(c, r + 14.0, Color(0, 0, 0, 0.35))
	# Ringe (25 / 50 / 75 / 100 %)
	for ring in [0.25, 0.5, 0.75, 1.0]:
		var pts := PackedVector2Array()
		for i in n + 1:
			pts.append(c + _dir(i % n) * r * ring)
		draw_polyline(pts, Color(1, 1, 1, 0.12 if ring < 1.0 else 0.3), 2.0)
	# Achsen und Beschriftung
	var font := get_theme_default_font()
	for i in n:
		draw_line(c, c + _dir(i) * r, Color(1, 1, 1, 0.25), 2.0)
		var k: String = keys[i]
		var txt: String = fortress.FOCUS_NAMES[k]
		var fs := 26
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var lp := c + _dir(i) * (r + 34.0)
		var col: Color = fortress.FOCUS_COLORS[k]
		draw_string(font, lp - Vector2(tw / 2.0, -8.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
	# Fläche
	var poly := PackedVector2Array()
	for i in n:
		poly.append(c + _dir(i) * r * maxf(fortress.focus[keys[i]], 0.03))
	draw_colored_polygon(poly, Color(0.6, 1.0, 0.7, 0.22))
	var outline := poly.duplicate()
	outline.append(poly[0])
	draw_polyline(outline, Color(0.6, 1.0, 0.7, 0.8), 3.0)
	# Griffe
	for i in n:
		var k2: String = keys[i]
		var p: Vector2 = c + _dir(i) * r * fortress.focus[k2]
		draw_circle(p, 22.0 if i == _axis else 18.0, Color(0, 0, 0, 0.6))
		draw_circle(p, 16.0 if i == _axis else 13.0, fortress.FOCUS_COLORS[k2])


func _gui_input(event: InputEvent) -> void:
	# Nur Maus-Ereignisse auswerten: Ein Fingertipp kommt in Godot zusätzlich als Maus-Ereignis an, ein Mausklick
	# (emulate_touch_from_mouse) zusätzlich als Touch-Ereignis. Beide auszuwerten machte aus jedem Tipp einen
	# „Doppeltipp“ – das Netz sprang sofort auf ausgewogen zurück (Fehler aus Build #115).
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		accept_event()                  # nicht ans Menü weiterreichen (sonst scrollt es beim Ziehen)
		return
	var pos := Vector2.ZERO
	var down := false
	var moved := false
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		pos = event.position
		down = event.pressed
		if not down:
			_axis = -1
			queue_redraw()
			accept_event()
			return
	elif event is InputEventMouseMotion and _axis >= 0:
		pos = event.position
		moved = true
	else:
		return
	var c := _center()
	var v := pos - c
	if down:
		if v.length() > _radius() + 60.0:
			return                      # außerhalb des Netzes: nicht festhalten (Menü scrollt weiter)
		var now := Time.get_ticks_msec() / 1000.0
		if now - _last_tap < 0.35 and pos.distance_to(_last_tap_pos) < 60.0:
			fortress.reset_focus()      # Doppeltipp: ausgewogen
			_last_tap = -10.0
			_axis = -1
			changed.emit()
			queue_redraw()
			accept_event()
			return
		_last_tap = now
		_last_tap_pos = pos
		if v.length() < 12.0:
			accept_event()              # genau in der Mitte: keine Richtung erkennbar
			return
		# Achse, die dem Finger am nächsten liegt (nach Richtung)
		var best := 0
		var best_dot := -INF
		for i in fortress.FOCUS_KEYS.size():
			var d := v.normalized().dot(_dir(i))
			if d > best_dot:
				best_dot = d
				best = i
		_axis = best
	if _axis < 0 or not (down or moved):
		return
	var val := clampf(v.dot(_dir(_axis)) / _radius(), 0.0, 1.0)
	val = roundf(val * 20.0) / 20.0    # in 5-%-Schritten
	fortress.set_focus(fortress.FOCUS_KEYS[_axis], val)
	changed.emit()
	queue_redraw()
	accept_event()
