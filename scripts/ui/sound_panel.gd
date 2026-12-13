## Klang-Menü (vierzehnter Chat): je Klang zwischen dem alten Platzhalter („Alt“) und den Splice-Kandidaten
## 1–3 wählen, anhören und die Lautstärke einstellen. Gespeichert in user://mauer_klaenge.json (siehe Sfx).
## Wird vom Werte-Menü angelegt; der Knopf „Klänge“ sitzt oben rechts neben „Werte“.
## Pausiert das Spiel, solange es offen ist.
extends Control

const ON := Color(1.0, 0.8, 0.35)     # gewählter Kandidat
const OFF := Color(0.55, 0.6, 0.7)

var touch_controls: Control
var _menu_button: Button
var _choice_buttons := {}             # Schlüssel → Array[Button] (Index 0 = Alt)
var _gain_labels := {}
var _info: Label


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)   # wird erst zur Laufzeit angelegt: Abstände mitsetzen
	mouse_filter = Control.MOUSE_FILTER_STOP
	add_to_group("touch_blockers")
	visible = false
	var bg := ColorRect.new()
	bg.color = Color(0, 0, 0, 0.92)
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_preset(Control.PRESET_FULL_RECT)
	scroll.offset_left = 24
	scroll.offset_right = -24
	UiStyle.keep_in_column(scroll, 24)
	scroll.offset_top = 40
	scroll.offset_bottom = -150
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 6)
	scroll.add_child(box)
	box.add_child(UiStyle.label("Klänge", 40, Color(1, 0.8, 0.45)))
	box.add_child(UiStyle.label("Antippen = auswählen und anhören. „Alt“ = bisheriger Platzhalter, 1–3 = Klänge von Splice. − / + = Lautstärke.", 20, Color(1, 1, 1, 0.6)))
	for e in Sfx.SOUNDS:
		box.add_child(_sound_row(e))
	var all_row := HBoxContainer.new()
	all_row.add_theme_constant_override("separation", 8)
	var copy := UiStyle.button("Auswahl kopieren (für Claude)", Color(0.5, 0.7, 1.0), 22, Vector2(0, 70))
	copy.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	copy.pressed.connect(_copy)
	all_row.add_child(copy)
	var reset := UiStyle.button("Alles auf Standard", Color(0.7, 0.7, 0.7), 22, Vector2(0, 70))
	reset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reset.pressed.connect(_reset_all)
	all_row.add_child(reset)
	box.add_child(all_row)
	_info = UiStyle.label("", 20, Color(0.8, 0.9, 1.0))
	box.add_child(_info)
	UiStyle.pass_touch(box)
	var done := UiStyle.button("Weiter", Color(0.5, 0.9, 0.5), 32, Vector2(0, 100))
	done.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	done.offset_left = 24
	done.offset_right = -24
	UiStyle.keep_in_column(done, 24)
	done.offset_top = -130
	done.offset_bottom = -30
	done.pressed.connect(close)
	add_child(done)
	_menu_button = UiStyle.button("Klänge", Color(0.7, 0.8, 0.7), 15, Vector2(76, 28))
	_menu_button.add_to_group("touch_blockers")
	_menu_button.pressed.connect(open)
	add_sibling.call_deferred(_menu_button)


func _process(_delta: float) -> void:
	if _menu_button.is_inside_tree():
		var vp := get_viewport_rect().size
		_menu_button.size = _menu_button.custom_minimum_size
		# links neben „Werte“ (oben rechts)
		_menu_button.position = Vector2(UiStyle.column(vp).end.x - _menu_button.size.x * 2.0 - 12.0,
				1.0 + UiStyle.safe_top(get_viewport()))
		var show := not get_tree().paused
		if _menu_button.visible != show:
			_menu_button.visible = show


func _sound_row(e: Array) -> Control:
	var key: String = e[0]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 4)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	var name := UiStyle.label("%s  –  %s" % [e[1], e[2]], 21, Color(1, 0.85, 0.55))
	name.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(name)
	var minus := UiStyle.button("−", Color(1, 0.6, 0.4), 28, Vector2(62, 56))
	minus.pressed.connect(_step_gain.bind(key, -2.0))
	top.add_child(minus)
	var val := UiStyle.label("", 22, Color(1, 0.9, 0.6))
	val.custom_minimum_size = Vector2(84, 0)
	top.add_child(val)
	_gain_labels[key] = val
	var plus := UiStyle.button("+", Color(0.5, 0.9, 0.5), 28, Vector2(62, 56))
	plus.pressed.connect(_step_gain.bind(key, 2.0))
	top.add_child(plus)
	v.add_child(top)
	var choices := HBoxContainer.new()
	choices.add_theme_constant_override("separation", 6)
	var buttons: Array[Button] = []
	for i in Sfx.candidate_count(key) + 1:
		var b := UiStyle.button("Alt" if i == 0 else str(i), OFF, 24, Vector2(0, 60))
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(_choose.bind(key, i))
		choices.add_child(b)
		buttons.append(b)
	var play := UiStyle.button("▶", Color(0.5, 0.9, 0.5), 24, Vector2(80, 60))
	play.pressed.connect(Sfx.preview.bind(key))
	choices.add_child(play)
	v.add_child(choices)
	_choice_buttons[key] = buttons
	var sep := HSeparator.new()
	sep.modulate = Color(1, 1, 1, 0.25)
	v.add_child(sep)
	_refresh(key)
	return v


func _refresh(key: String) -> void:
	var buttons: Array = _choice_buttons.get(key, [])
	for i in buttons.size():
		var col := ON if i == Sfx.picked(key) else OFF
		var b: Button = buttons[i]
		b.add_theme_stylebox_override("normal", UiStyle.box(Color(col, 0.55 if col == ON else 0.25), Color(col, 0.9), 3 if col == ON else 2))
		b.add_theme_stylebox_override("hover", UiStyle.box(Color(col, 0.6), Color(col, 1.0), 3 if col == ON else 2, "hover"))
	if _gain_labels.has(key):
		_gain_labels[key].text = "%+d dB" % roundi(Sfx.gain(key))


func _choose(key: String, i: int) -> void:
	Sfx.choose(key, i)
	_refresh(key)
	Sfx.preview(key)
	_info.text = ""


func _step_gain(key: String, d: float) -> void:
	Sfx.set_gain(key, clampf(Sfx.gain(key) + d, -30.0, 12.0))
	_refresh(key)
	Sfx.preview(key)
	_info.text = ""


func _copy() -> void:
	var text := Sfx.choices_text()
	DisplayServer.clipboard_set("Aschen Klänge:\n" + text)
	_info.text = text + "\n(in die Zwischenablage kopiert)"


func _reset_all() -> void:
	for e in Sfx.SOUNDS:
		Sfx.reset_choice(e[0])
		_refresh(e[0])
	_info.text = "Auf Standard zurückgesetzt."


func open() -> void:
	if touch_controls:
		touch_controls.reset()
	get_tree().paused = true
	visible = true
	for e in Sfx.SOUNDS:
		_refresh(e[0])


func close() -> void:
	visible = false
	get_tree().paused = false
	Sfx.save_choices()   # im Browser merken
